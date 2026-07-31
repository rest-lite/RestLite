use std::panic::{self, AssertUnwindSafe};
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{Arc, Mutex};

use rustic_backend::BackendOptions;
use tokio::sync::mpsc;

use rustic_core::{
    jiff::{Span, Zoned},
    Credentials, Progress, ProgressBars, ProgressType, Repository, RepositoryOptions,
    RusticProgress,
};

use super::GLOBAL_RUNTIME;
use crate::frb_generated::StreamSink;

/// 删除+清理进度 / 结果（流式上报给 Dart）。
/// 中间进度事件只有 stage/bytes；最终事件 stage 为 "done"/"error"/"cancelled"，
/// 其中 "done" 携带 removed_snapshots 与 message。
pub struct ForgetProgress {
    pub stage: String,
    pub bytes_done: u64,
    pub total_bytes: u64,
    pub removed_snapshots: Vec<String>,
    pub kept_snapshots: Vec<String>,
    pub message: String,
}

/// 进度转发：RusticProgress → mpsc channel（与 backup.rs 的 ChannelProgress 模式一致）。
/// delete_snapshots / prune 内部创建的进度点（removing snapshots / reading index / repacking…）
/// 会回调本实现，从而成为取消检查点。
#[derive(Debug)]
struct ForgetChannelProgress {
    tx: mpsc::UnboundedSender<ForgetProgress>,
    total: Arc<AtomicU64>,
    current: Arc<AtomicU64>,
    stage: Arc<Mutex<String>>,
}

/// 取消信号：仅当 Dart 端取消订阅导致 channel 发送失败时抛出。
/// 使用自定义类型（而非字符串）作为 panic payload，
/// 便于外层 catch_unwind 按类型区分“取消”与真实 panic。
struct ForgetCancelled;

impl ForgetChannelProgress {
    /// 发送进度；若接收端已 drop（Dart 取消订阅 → 转发任务 break → rx drop），
    /// 视为取消，panic 中断当前 forget+prune 线程，由外层 catch_unwind 兜住。
    fn send_or_panic(&self, stage: &str, bytes_done: u64, total_bytes: u64) {
        if self
            .tx
            .send(ForgetProgress {
                stage: stage.into(),
                bytes_done,
                total_bytes,
                removed_snapshots: Vec::new(),
                kept_snapshots: Vec::new(),
                message: String::new(),
            })
            .is_err()
        {
            panic::panic_any(ForgetCancelled);
        }
    }
}

impl RusticProgress for ForgetChannelProgress {
    fn is_hidden(&self) -> bool {
        false
    }

    fn set_length(&self, len: u64) {
        self.total.store(len, Ordering::Relaxed);
        let stage = self.stage.lock().unwrap().clone();
        self.send_or_panic(&stage, self.current.load(Ordering::Relaxed), len);
    }

    fn set_title(&self, title: &str) {
        *self.stage.lock().unwrap() = title.to_string();
        self.send_or_panic(
            title,
            self.current.load(Ordering::Relaxed),
            self.total.load(Ordering::Relaxed),
        );
    }

    fn inc(&self, inc: u64) {
        let cur = self.current.fetch_add(inc, Ordering::Relaxed) + inc;
        let stage = self.stage.lock().unwrap().clone();
        self.send_or_panic(&stage, cur, self.total.load(Ordering::Relaxed));
    }

    fn finish(&self) {
        // 最终状态由主线程统一发送，避免与后面的 "done"/"error" 消息重复。
    }
}

/// ProgressBars 工厂 trait 实现，供给 Repository::new_with_progress 使用
#[derive(Debug, Clone)]
struct ForgetChannelProgressBars {
    tx: mpsc::UnboundedSender<ForgetProgress>,
}

impl ProgressBars for ForgetChannelProgressBars {
    fn progress(&self, _progress_type: ProgressType, prefix: &str) -> Progress {
        Progress::new(ForgetChannelProgress {
            tx: self.tx.clone(),
            total: Arc::new(AtomicU64::new(0)),
            current: Arc::new(AtomicU64::new(0)),
            stage: Arc::new(Mutex::new(prefix.to_string())),
        })
    }
}

/// 启动快照保留策略删除 + 仓库清理。返回 Stream<ForgetProgress> 到 Dart 端。
pub fn start_forget_and_prune(
    repo_path: String,
    password: String,
    keep_days: i32,
    sink: StreamSink<ForgetProgress>,
) {
    let (tx, mut rx) = mpsc::unbounded_channel::<ForgetProgress>();

    // 转发 channel → StreamSink（异步任务）
    GLOBAL_RUNTIME.spawn(async move {
        while let Some(p) = rx.recv().await {
            if sink.add(p).is_err() {
                break; // Dart 端取消订阅
            }
        }
    });

    // forget+prune 是阻塞操作，在独立线程运行。
    // catch_unwind 兜住进度回调中因取消触发的 panic（ForgetCancelled → cancelled），
    // 其它真实 panic 不拦截，resume_unwind 放行（panic hook 已打印，线程正常终止）。
    std::thread::spawn(move || {
        let result = panic::catch_unwind(AssertUnwindSafe(|| {
            run_forget_and_prune(&repo_path, &password, keep_days, &tx)
        }));

        match result {
            Ok(Ok((removed_ids, message))) => {
                tx.send(ForgetProgress {
                    stage: "done".into(),
                    bytes_done: 0,
                    total_bytes: 0,
                    removed_snapshots: removed_ids,
                    kept_snapshots: Vec::new(),
                    message,
                })
                .ok();
            }
            Ok(Err(e)) => {
                tx.send(ForgetProgress {
                    stage: "error".into(),
                    bytes_done: 0,
                    total_bytes: 0,
                    removed_snapshots: Vec::new(),
                    kept_snapshots: Vec::new(),
                    message: e,
                })
                .ok();
            }
            Err(payload) => {
                // 仅当 panic payload 是 ForgetCancelled（即取消信号）时才映射为 cancelled。
                if payload.downcast_ref::<ForgetCancelled>().is_some() {
                    // Dart 端取消订阅 → tx.send 失败 → panic。此时 rx 已 drop，此 send 也会失败，属预期。
                    tx.send(ForgetProgress {
                        stage: "cancelled".into(),
                        bytes_done: 0,
                        total_bytes: 0,
                        removed_snapshots: Vec::new(),
                        kept_snapshots: Vec::new(),
                        message: String::new(),
                    })
                    .ok();
                } else {
                    // 其它真实 panic：不拦截，resume_unwind 放行让线程按正常 panic 终止。
                    std::panic::resume_unwind(payload);
                }
            }
        }
    });
}

/// 执行 forget+prune。返回 (removed_ids, message)。
fn run_forget_and_prune(
    repo_path: &str,
    password: &str,
    keep_days: i32,
    tx: &mpsc::UnboundedSender<ForgetProgress>,
) -> Result<(Vec<String>, String), String> {
    use rustic_core::{ForgetGroups, Grouped, KeepOptions, PruneOptions, SnapshotGroupCriterion};

    let backends = BackendOptions::default()
        .repository(repo_path)
        .to_backends()
        .map_err(|e| format!("{}", e.display_log()))?;

    let repo_opts = RepositoryOptions::default();
    let credentials = Credentials::password(password);

    // 用 new_with_progress 注入带取消检测的进度实现：
    // delete_snapshots / prune 内部会推进进度（removing snapshots / reading index / repacking 等），
    // 这些进度点即成为取消检查点（方案 A 扩展）。
    let pb = ForgetChannelProgressBars { tx: tx.clone() };
    let repo = Repository::new_with_progress(&repo_opts, &backends, pb)
        .map_err(|e| format!("{}", e.display_log()))?
        .open(&credentials)
        .map_err(|e| format!("{}", e.display_log()))?;

    // 1. 获取所有快照
    let snaps = repo
        .get_all_snapshots()
        .map_err(|e| format!("{}", e.display_log()))?;
    let total_count = snaps.len();

    // 2. 构建保留策略
    let keep = KeepOptions::default().keep_within_daily(Span::new().days(keep_days as i64));

    // 3. 分组计算
    let group_by = SnapshotGroupCriterion::default();
    let grouped = Grouped::from_items(snaps, group_by);
    let forget_groups =
        ForgetGroups::from_grouped_snapshots_with_retention(grouped, &keep, &Zoned::now())
            .map_err(|e| format!("{}", e.display_log()))?;

    // 4. 获取待删除的快照 ID（into_forget_ids 消费 self）
    let forget_ids = forget_groups.into_forget_ids();
    let removed_ids: Vec<String> = forget_ids.iter().map(|id| id.to_string()).collect();
    let removed_count = removed_ids.len();
    let kept_count = total_count - removed_count;

    // 显式阶段事件 + 取消检查点（覆盖进度回调之间的空隙）
    if tx
        .send(ForgetProgress {
            stage: "deleting snapshots...".into(),
            bytes_done: 0,
            total_bytes: removed_count as u64,
            removed_snapshots: Vec::new(),
            kept_snapshots: Vec::new(),
            message: String::new(),
        })
        .is_err()
    {
        panic!("forget cancelled");
    }

    // 5. 执行删除（内部 progress_counter("removing snapshots...")，inc 会检测取消）
    repo.delete_snapshots(&forget_ids)
        .map_err(|e| format!("{}", e.display_log()))?;

    // 6. 执行清理 (prune)
    let prune_opts = PruneOptions::default();
    let prune_plan = repo
        .prune_plan(&prune_opts)
        .map_err(|e| format!("{}", e.display_log()))?;

    repo.prune(&prune_opts, prune_plan)
        .map_err(|e| format!("{}", e.display_log()))?;

    let message = format!("removed: {removed_count}, kept: {kept_count}");

    Ok((removed_ids, message))
}
