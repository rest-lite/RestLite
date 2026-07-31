use std::panic::{self, AssertUnwindSafe};
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::Arc;

use rustic_backend::BackendOptions;
use tokio::sync::mpsc;

use rustic_core::{
    Credentials, Progress, ProgressBars, ProgressType, Repository, RepositoryOptions,
    RestoreOptions, RusticProgress,
};

use super::GLOBAL_RUNTIME;
use crate::frb_generated::StreamSink;

/// 内部返回类型：携带还原统计
struct RestoreOutput {
    total_bytes: u64,
    files_restored: u64,
    files_unchanged: u64,
    files_verified: u64,
    files_modified: u64,
    files_additional: u64,
}

/// 还原进度
pub struct RestoreProgress {
    pub bytes_done: u64,
    pub total_bytes: u64,
    pub stage: String,
    pub files_restored: u64,
    pub files_unchanged: u64,
    pub files_verified: u64,
    pub files_modified: u64,
    pub files_additional: u64,
}

/// 还原进度转发：RusticProgress → mpsc channel
#[derive(Debug)]
struct RestoreChannelProgress {
    tx: mpsc::UnboundedSender<RestoreProgress>,
    total: Arc<AtomicU64>,
    current: Arc<AtomicU64>,
}

/// 取消信号：仅当 Dart 端取消订阅导致 channel 发送失败时抛出。
/// 使用自定义类型（而非字符串）作为 panic payload，
/// 便于外层 catch_unwind 按类型区分“取消”与真实 panic。
struct RestoreCancelled;

impl RestoreChannelProgress {
    /// 发送进度；若接收端已 drop（Dart 取消订阅），视为取消并 panic，由外层 catch_unwind 兜住。
    fn send_or_panic(&self, p: RestoreProgress) {
        if self.tx.send(p).is_err() {
            panic::panic_any(RestoreCancelled);
        }
    }
}

impl RusticProgress for RestoreChannelProgress {
    fn is_hidden(&self) -> bool {
        false
    }

    fn set_length(&self, len: u64) {
        self.total.store(len, Ordering::Relaxed);
        self.send_or_panic(RestoreProgress {
            bytes_done: 0,
            total_bytes: len,
            stage: "restoring".into(),
            files_restored: 0,
            files_unchanged: 0,
            files_verified: 0,
            files_modified: 0,
            files_additional: 0,
        });
    }

    fn set_title(&self, _title: &str) {}

    fn inc(&self, inc: u64) {
        let cur = self.current.fetch_add(inc, Ordering::Relaxed) + inc;
        self.send_or_panic(RestoreProgress {
            bytes_done: cur,
            total_bytes: self.total.load(Ordering::Relaxed),
            stage: "restoring".into(),
            files_restored: 0,
            files_unchanged: 0,
            files_verified: 0,
            files_modified: 0,
            files_additional: 0,
        });
    }

    fn finish(&self) {
        // finish 由 rustic_core 内部调用，但最终状态由主线程统一发送，
        // 避免与后面的 "done" 或 "error" 消息重复。
    }
}

#[derive(Debug, Clone)]
struct RestoreChannelProgressBars {
    tx: mpsc::UnboundedSender<RestoreProgress>,
}

impl ProgressBars for RestoreChannelProgressBars {
    fn progress(&self, _progress_type: ProgressType, _prefix: &str) -> Progress {
        Progress::new(RestoreChannelProgress {
            tx: self.tx.clone(),
            total: Arc::new(AtomicU64::new(0)),
            current: Arc::new(AtomicU64::new(0)),
        })
    }
}

/// 启动还原。返回 Stream<RestoreProgress>。
pub fn start_restore(
    repo_path: String,
    password: String,
    snapshot_id: String,
    target_path: String,
    restore_path: String,
    sink: StreamSink<RestoreProgress>,
) {
    let (tx, mut rx) = mpsc::unbounded_channel::<RestoreProgress>();

    // 转发 channel → StreamSink（异步任务）
    GLOBAL_RUNTIME.spawn(async move {
        while let Some(p) = rx.recv().await {
            if sink.add(p).is_err() {
                break; // Dart 端取消订阅
            }
        }
    });

    // 还原是阻塞操作，在独立线程运行。
    // catch_unwind 兜住进度回调中因取消触发的 panic（RestoreCancelled → cancelled），
    // 其它真实 panic 不拦截，resume_unwind 放行（panic hook 已打印，线程正常终止）。
    std::thread::spawn(move || {
        // 先发送初始 preparing，让 UI 立即响应
        tx.send(RestoreProgress {
            bytes_done: 0,
            total_bytes: 0,
            stage: "preparing".into(),
            files_restored: 0,
            files_unchanged: 0,
            files_verified: 0,
            files_modified: 0,
            files_additional: 0,
        })
        .ok();

        let result = panic::catch_unwind(AssertUnwindSafe(|| {
            let pb = RestoreChannelProgressBars { tx: tx.clone() };
            run_restore(
                &repo_path,
                &password,
                &snapshot_id,
                &target_path,
                &restore_path,
                pb,
                &tx,
            )
        }));

        match result {
            Ok(Ok(out)) => {
                tx.send(RestoreProgress {
                    bytes_done: out.total_bytes,
                    total_bytes: out.total_bytes,
                    stage: "done".into(),
                    files_restored: out.files_restored,
                    files_unchanged: out.files_unchanged,
                    files_verified: out.files_verified,
                    files_modified: out.files_modified,
                    files_additional: out.files_additional,
                })
                .ok();
            }
            Ok(Err(e)) => {
                tx.send(RestoreProgress {
                    bytes_done: 0,
                    total_bytes: 0,
                    stage: format!("error: {e}"),
                    files_restored: 0,
                    files_unchanged: 0,
                    files_verified: 0,
                    files_modified: 0,
                    files_additional: 0,
                })
                .ok();
            }
            Err(payload) => {
                // 仅当 panic payload 是 RestoreCancelled（即取消信号）时才映射为 cancelled。
                if payload.downcast_ref::<RestoreCancelled>().is_some() {
                    // Dart 端取消订阅 → tx.send 失败 → panic。此时 rx 已 drop，此 send 也会失败，属预期。
                    tx.send(RestoreProgress {
                        bytes_done: 0,
                        total_bytes: 0,
                        stage: "cancelled".into(),
                        files_restored: 0,
                        files_unchanged: 0,
                        files_verified: 0,
                        files_modified: 0,
                        files_additional: 0,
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

fn run_restore<P: ProgressBars>(
    repo_path: &str,
    password: &str,
    snapshot_id: &str,
    target_path: &str,
    restore_path: &str,
    pb: P,
    tx: &mpsc::UnboundedSender<RestoreProgress>,
) -> Result<RestoreOutput, String> {
    use rustic_core::{LocalDestination, LsOptions};

    let backends = BackendOptions::default()
        .repository(repo_path)
        .to_backends()
        .map_err(|e| format!("{}", e.display_log()))?;

    let repo_opts = RepositoryOptions::default();
    let credentials = Credentials::password(password);

    let repo = Repository::new_with_progress(&repo_opts, &backends, pb)
        .map_err(|e| format!("{}", e.display_log()))?
        .open(&credentials)
        .map_err(|e| format!("{}", e.display_log()))?
        .to_indexed()
        .map_err(|e| format!("{}", e.display_log()))?;

    // 获取要还原的节点
    let path_str = format!("{snapshot_id}:{restore_path}");
    let node = repo
        .node_from_snapshot_path(&path_str, |_| true)
        .map_err(|e| format!("{}", e.display_log()))?;

    let ls_opts = LsOptions::default();
    let ls = repo
        .ls(&node, &ls_opts)
        .map_err(|e| format!("{}", e.display_log()))?;

    let dest = LocalDestination::new(target_path, true, !node.is_dir())
        .map_err(|e| format!("{}", e.display_log()))?;

    let opts = RestoreOptions::default();
    let dry_run = false;
    let restore_plan = repo
        .prepare_restore(&opts, ls.clone(), &dest, dry_run)
        .map_err(|e| format!("{}", e.display_log()))?;

    let total_bytes = restore_plan.restore_size;
    let stats = restore_plan.stats;

    // 发送准备阶段进度：包含文件统计信息。
    // 这是进入真正还原前的最后一个检查点，若此时已取消则中断。
    if tx
        .send(RestoreProgress {
            bytes_done: 0,
            total_bytes,
            stage: "preparing".into(),
            files_restored: stats.files.restore,
            files_unchanged: stats.files.unchanged,
            files_verified: stats.files.verified,
            files_modified: stats.files.modify,
            files_additional: stats.files.additional,
        })
        .is_err()
    {
        panic!("restore cancelled");
    }

    repo.restore(restore_plan, &opts, ls, &dest)
        .map_err(|e| format!("{}", e.display_log()))?;

    Ok(RestoreOutput {
        total_bytes,
        files_restored: stats.files.restore,
        files_unchanged: stats.files.unchanged,
        files_verified: stats.files.verified,
        files_modified: stats.files.modify,
        files_additional: stats.files.additional,
    })
}
