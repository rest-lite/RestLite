use tokio::sync::mpsc;

use rustic_core::RestoreOptions;

use super::progress::{
    open_repo_with_progress, start_progress_task, Cancelled, ChannelProgressBars, ProgressPayload,
    StageSource,
};
use crate::frb_generated::StreamSink;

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

impl ProgressPayload for RestoreProgress {
    fn progress_event(stage: &str, bytes_done: u64, total_bytes: u64) -> Self {
        RestoreProgress {
            bytes_done,
            total_bytes,
            stage: stage.into(),
            files_restored: 0,
            files_unchanged: 0,
            files_verified: 0,
            files_modified: 0,
            files_additional: 0,
        }
    }

    fn error_event(error: String) -> Self {
        RestoreProgress {
            bytes_done: 0,
            total_bytes: 0,
            stage: format!("error: {error}"),
            files_restored: 0,
            files_unchanged: 0,
            files_verified: 0,
            files_modified: 0,
            files_additional: 0,
        }
    }

    fn cancelled_event() -> Self {
        RestoreProgress {
            bytes_done: 0,
            total_bytes: 0,
            stage: "cancelled".into(),
            files_restored: 0,
            files_unchanged: 0,
            files_verified: 0,
            files_modified: 0,
            files_additional: 0,
        }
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
    start_progress_task(
        sink,
        Some(RestoreProgress {
            bytes_done: 0,
            total_bytes: 0,
            stage: "preparing".into(),
            files_restored: 0,
            files_unchanged: 0,
            files_verified: 0,
            files_modified: 0,
            files_additional: 0,
        }),
        move |tx| {
            run_restore(
                &repo_path,
                &password,
                &snapshot_id,
                &target_path,
                &restore_path,
                tx,
            )
        },
    );
}

fn run_restore(
    repo_path: &str,
    password: &str,
    snapshot_id: &str,
    target_path: &str,
    restore_path: &str,
    tx: &mpsc::UnboundedSender<RestoreProgress>,
) -> Result<RestoreProgress, String> {
    use rustic_core::{LocalDestination, LsOptions};

    let pb = ChannelProgressBars::new(tx.clone(), StageSource::Fixed("restoring"));
    let repo = open_repo_with_progress(repo_path, password, pb)?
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
        // 与 send_or_panic 协议一致：使用自定义类型而非字符串，便于按类型区分取消与真实 panic。
        std::panic::panic_any(Cancelled);
    }

    repo.restore(restore_plan, &opts, ls, &dest)
        .map_err(|e| format!("{}", e.display_log()))?;

    Ok(RestoreProgress {
        bytes_done: total_bytes,
        total_bytes,
        stage: "done".into(),
        files_restored: stats.files.restore,
        files_unchanged: stats.files.unchanged,
        files_verified: stats.files.verified,
        files_modified: stats.files.modify,
        files_additional: stats.files.additional,
    })
}
