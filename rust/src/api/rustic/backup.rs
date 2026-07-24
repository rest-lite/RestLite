use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::Arc;

use rustic_backend::BackendOptions;
use tokio::sync::mpsc;

use rustic_core::{
    repofile::SnapshotFile,
    BackupOptions, Credentials, PathList, Progress, ProgressBars, ProgressType,
    Repository, RepositoryOptions, RusticProgress, SnapshotOptions,
};

use super::GLOBAL_RUNTIME;
use crate::frb_generated::StreamSink;

/// 备份进度数据，通过 StreamSink 发送到 Dart
pub struct BackupProgress {
    pub bytes_done: u64,
    pub total_bytes: u64,
    pub stage: String,
}

/// 自定义进度实现，将 rustic_core 的进度转发到 mpsc channel
#[derive(Debug)]
struct ChannelProgress {
    tx: mpsc::UnboundedSender<BackupProgress>,
    total: Arc<AtomicU64>,
    current: Arc<AtomicU64>,
}

impl RusticProgress for ChannelProgress {
    fn is_hidden(&self) -> bool {
        false
    }

    fn set_length(&self, len: u64) {
        self.total.store(len, Ordering::Relaxed);
        self.tx
            .send(BackupProgress {
                bytes_done: 0,
                total_bytes: len,
                stage: "backing_up".into(),
            })
            .ok();
    }

    fn set_title(&self, _title: &str) {}

    fn inc(&self, inc: u64) {
        let cur = self.current.fetch_add(inc, Ordering::Relaxed) + inc;
        self.tx
            .send(BackupProgress {
                bytes_done: cur,
                total_bytes: self.total.load(Ordering::Relaxed),
                stage: "backing_up".into(),
            })
            .ok();
    }

    fn finish(&self) {
        // finish 由 rustic_core 内部调用，但最终状态由主线程统一发送，
        // 避免与后面的 "done" 或 "error" 消息重复。
    }
}

/// ProgressBars 工厂 trait 实现，供给 Repository::new_with_progress 使用
#[derive(Debug, Clone)]
struct ChannelProgressBars {
    tx: mpsc::UnboundedSender<BackupProgress>,
}

impl ProgressBars for ChannelProgressBars {
    fn progress(&self, _progress_type: ProgressType, _prefix: &str) -> Progress {
        Progress::new(ChannelProgress {
            tx: self.tx.clone(),
            total: Arc::new(AtomicU64::new(0)),
            current: Arc::new(AtomicU64::new(0)),
        })
    }
}

/// 启动备份。返回 Stream<BackupProgress> 到 Dart 端。
pub fn start_backup(
    repo_path: String,
    password: String,
    paths: Vec<String>,
    sink: StreamSink<BackupProgress>,
) {
    let (tx, mut rx) = mpsc::unbounded_channel::<BackupProgress>();

    // 转发 channel → StreamSink（异步任务）
    GLOBAL_RUNTIME.spawn(async move {
        while let Some(p) = rx.recv().await {
            if sink.add(p).is_err() {
                break; // Dart 端取消订阅
            }
        }
    });

    // 备份是阻塞操作，在独立线程运行
    std::thread::spawn(move || {
        tx.send(BackupProgress {
            bytes_done: 0,
            total_bytes: 0,
            stage: "scanning".into(),
        })
        .ok();

        match run_backup(&repo_path, &password, &paths, &tx) {
            Ok(snap) => {
                let summary = snap.summary.as_ref();
                tx.send(BackupProgress {
                    bytes_done: summary.map(|s| s.total_bytes_processed).unwrap_or(0),
                    total_bytes: summary.map(|s| s.total_bytes_processed).unwrap_or(0),
                    stage: "done".into(),
                })
                .ok();
            }
            Err(e) => {
                tx.send(BackupProgress {
                    bytes_done: 0,
                    total_bytes: 0,
                    stage: format!("error: {e}"),
                })
                .ok();
            }
        }
    });
}

fn run_backup(
    repo_path: &str,
    password: &str,
    paths: &[String],
    tx: &mpsc::UnboundedSender<BackupProgress>,
) -> Result<SnapshotFile, String> {
    let backends = BackendOptions::default()
        .repository(repo_path)
        .to_backends()
        .map_err(|e| format!("{}", e.display_log()))?;

    let repo_opts = RepositoryOptions::default();
    let credentials = Credentials::password(password);

    let pb = ChannelProgressBars { tx: tx.clone() };
    let repo = Repository::new_with_progress(&repo_opts, &backends, pb)
        .map_err(|e| format!("{}", e.display_log()))?
        .open(&credentials)
        .map_err(|e| format!("{}", e.display_log()))?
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

    repo.backup(&backup_opts, &source, snap)
        .map_err(|e| format!("{}", e.display_log()))
}
