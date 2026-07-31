use tokio::sync::mpsc;

use rustic_core::jiff::{Span, Zoned};

use super::progress::{
    open_repo_with_progress, start_progress_task, Cancelled, ChannelProgressBars, ProgressPayload,
    StageSource,
};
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

impl ProgressPayload for ForgetProgress {
    fn progress_event(stage: &str, bytes_done: u64, total_bytes: u64) -> Self {
        ForgetProgress {
            stage: stage.into(),
            bytes_done,
            total_bytes,
            removed_snapshots: Vec::new(),
            kept_snapshots: Vec::new(),
            message: String::new(),
        }
    }

    fn error_event(error: String) -> Self {
        ForgetProgress {
            stage: "error".into(),
            bytes_done: 0,
            total_bytes: 0,
            removed_snapshots: Vec::new(),
            kept_snapshots: Vec::new(),
            message: error,
        }
    }

    fn cancelled_event() -> Self {
        ForgetProgress {
            stage: "cancelled".into(),
            bytes_done: 0,
            total_bytes: 0,
            removed_snapshots: Vec::new(),
            kept_snapshots: Vec::new(),
            message: String::new(),
        }
    }
}

/// 启动快照保留策略删除 + 仓库清理。返回 Stream<ForgetProgress> 到 Dart 端。
pub fn start_forget_and_prune(
    repo_path: String,
    password: String,
    keep_days: i32,
    sink: StreamSink<ForgetProgress>,
) {
    start_progress_task(
        sink,
        None,
        move |tx| run_forget_and_prune(&repo_path, &password, keep_days, tx),
    );
}

/// 执行 forget+prune。返回终态 ForgetProgress（stage="done"，携带 removed_snapshots 与 message）。
fn run_forget_and_prune(
    repo_path: &str,
    password: &str,
    keep_days: i32,
    tx: &mpsc::UnboundedSender<ForgetProgress>,
) -> Result<ForgetProgress, String> {
    use rustic_core::{ForgetGroups, Grouped, KeepOptions, PruneOptions, SnapshotGroupCriterion};

    // 用 new_with_progress 注入带取消检测的进度实现：
    // delete_snapshots / prune 内部会推进进度（removing snapshots / reading index / repacking 等），
    // 这些进度点即成为取消检查点（方案 A 扩展）。
    let pb = ChannelProgressBars::new(tx.clone(), StageSource::FromTitle);
    let repo = open_repo_with_progress(repo_path, password, pb)?;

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
        // 与 send_or_panic 协议一致：使用自定义类型而非字符串，便于按类型区分取消与真实 panic。
        std::panic::panic_any(Cancelled);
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

    Ok(ForgetProgress {
        stage: "done".into(),
        bytes_done: 0,
        total_bytes: 0,
        removed_snapshots: removed_ids,
        kept_snapshots: Vec::new(),
        message,
    })
}
