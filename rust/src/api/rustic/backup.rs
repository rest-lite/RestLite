use tokio::sync::mpsc;

use rustic_core::{BackupOptions, PathList, SnapshotOptions};

use super::progress::{
    open_repo_with_progress, start_progress_task, ChannelProgressBars, ProgressPayload, StageSource,
};
use crate::frb_generated::StreamSink;

/// 备份进度数据，通过 StreamSink 发送到 Dart
pub struct BackupProgress {
    pub bytes_done: u64,
    pub total_bytes: u64,
    pub stage: String,
}

impl ProgressPayload for BackupProgress {
    fn progress_event(stage: &str, bytes_done: u64, total_bytes: u64) -> Self {
        BackupProgress {
            bytes_done,
            total_bytes,
            stage: stage.into(),
        }
    }

    fn error_event(error: String) -> Self {
        BackupProgress {
            bytes_done: 0,
            total_bytes: 0,
            stage: format!("error: {error}"),
        }
    }

    fn cancelled_event() -> Self {
        BackupProgress {
            bytes_done: 0,
            total_bytes: 0,
            stage: "cancelled".into(),
        }
    }
}

/// 启动备份。返回 Stream<BackupProgress> 到 Dart 端。
pub fn start_backup(
    repo_path: String,
    password: String,
    paths: Vec<String>,
    sink: StreamSink<BackupProgress>,
) {
    start_progress_task(
        sink,
        Some(BackupProgress {
            bytes_done: 0,
            total_bytes: 0,
            stage: "scanning".into(),
        }),
        move |tx| run_backup(&repo_path, &password, &paths, tx),
    );
}

fn run_backup(
    repo_path: &str,
    password: &str,
    paths: &[String],
    tx: &mpsc::UnboundedSender<BackupProgress>,
) -> Result<BackupProgress, String> {
    let pb = ChannelProgressBars::new(tx.clone(), StageSource::Fixed("backing_up"));
    let repo = open_repo_with_progress(repo_path, password, pb)?
        .to_indexed_ids()
        .map_err(|e| format!("{}", e.display_log()))?;

    // PathList 支持逗号分隔多个路径
    let source = PathList::from_string(&paths.join(","))
        .map_err(|e| format!("{e}"))?
        .sanitize()
        .map_err(|e| format!("{e}"))?;

    let backup_opts = BackupOptions::default();
    let snap = SnapshotOptions::default()
        .to_snapshot()
        .map_err(|e| format!("{e}"))?;

    let snap = repo
        .backup(&backup_opts, &source, snap)
        .map_err(|e| format!("{}", e.display_log()))?;

    let summary = snap.summary.as_ref();
    Ok(BackupProgress {
        bytes_done: summary.map(|s| s.total_bytes_processed).unwrap_or(0),
        total_bytes: summary.map(|s| s.total_bytes_processed).unwrap_or(0),
        stage: "done".into(),
    })
}
