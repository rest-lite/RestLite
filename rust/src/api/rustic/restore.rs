use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::Arc;

use rustic_backend::BackendOptions;
use tokio::sync::mpsc;

use rustic_core::{
    Credentials, Progress, ProgressBars, ProgressType, Repository,
    RepositoryOptions, RestoreOptions, RusticProgress,
};

use super::GLOBAL_RUNTIME;
use crate::frb_generated::StreamSink;

/// 还原进度
pub struct RestoreProgress {
    pub bytes_done: u64,
    pub total_bytes: u64,
    pub stage: String,
}

/// 还原进度转发：RusticProgress → mpsc channel
#[derive(Debug)]
struct RestoreChannelProgress {
    tx: mpsc::UnboundedSender<RestoreProgress>,
    total: Arc<AtomicU64>,
    current: Arc<AtomicU64>,
}

impl RusticProgress for RestoreChannelProgress {
    fn is_hidden(&self) -> bool {
        false
    }

    fn set_length(&self, len: u64) {
        self.total.store(len, Ordering::Relaxed);
        self.tx
            .send(RestoreProgress {
                bytes_done: 0,
                total_bytes: len,
                stage: "restoring".into(),
            })
            .ok();
    }

    fn set_title(&self, _title: &str) {}

    fn inc(&self, inc: u64) {
        let cur = self.current.fetch_add(inc, Ordering::Relaxed) + inc;
        self.tx
            .send(RestoreProgress {
                bytes_done: cur,
                total_bytes: self.total.load(Ordering::Relaxed),
                stage: "restoring".into(),
            })
            .ok();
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

    // 还原是阻塞操作，在独立线程运行
    std::thread::spawn(move || {
        tx.send(RestoreProgress {
            bytes_done: 0,
            total_bytes: 0,
            stage: "preparing".into(),
        })
        .ok();

        let pb = RestoreChannelProgressBars { tx: tx.clone() };
        match run_restore(
            &repo_path,
            &password,
            &snapshot_id,
            &target_path,
            &restore_path,
            pb,
        ) {
            Ok(total_bytes) => {
                tx.send(RestoreProgress {
                    bytes_done: total_bytes,
                    total_bytes,
                    stage: "done".into(),
                })
                .ok();
            }
            Err(e) => {
                tx.send(RestoreProgress {
                    bytes_done: 0,
                    total_bytes: 0,
                    stage: format!("error: {e}"),
                })
                .ok();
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
) -> Result<u64, String> {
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

    repo.restore(restore_plan, &opts, ls, &dest)
        .map_err(|e| format!("{}", e.display_log()))?;

    Ok(total_bytes)
}
