use std::panic::{self, AssertUnwindSafe};
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{Arc, Mutex};

use rustic_backend::BackendOptions;
use tokio::sync::mpsc;

use rustic_core::{
    Credentials, OpenStatus, Progress, ProgressBars, ProgressType, Repository, RepositoryOptions,
    RusticProgress,
};

use super::GLOBAL_RUNTIME;
use crate::frb_generated::{SseEncode, StreamSink};

/// 进度事件载荷：由各业务进度结构体（BackupProgress / RestoreProgress / ForgetProgress）实现，
/// 用于构造流式进度事件与三种终态事件（done / error / cancelled）。
pub(crate) trait ProgressPayload: Send + 'static {
    /// 构造一条流式进度事件（stage + 字节数）。
    fn progress_event(stage: &str, bytes_done: u64, total_bytes: u64) -> Self;
    /// 构造错误终态事件。
    fn error_event(error: String) -> Self;
    /// 构造取消终态事件。
    fn cancelled_event() -> Self;
}

/// stage 来源策略：
/// - `Fixed`：固定阶段名（backup/restore），忽略 rustic 内部的 title，`set_title` 不发事件。
/// - `FromTitle`：跟随进度条 title（forget），`set_title` 会更新 stage 并发一条事件。
#[derive(Clone, Copy, Debug)]
pub(crate) enum StageSource {
    Fixed(&'static str),
    FromTitle,
}

/// 取消信号：仅当 Dart 端取消订阅导致 channel 发送失败时抛出。
/// 使用自定义类型（而非字符串）作为 panic payload，
/// 便于外层 catch_unwind 按类型区分“取消”与真实 panic。
pub(crate) struct Cancelled;

/// 通用进度实现：将 rustic_core 的进度转发到 mpsc channel，
/// 统一 backup / restore / forget 三处重复的 RusticProgress 实现。
pub(crate) struct ChannelProgress<P: ProgressPayload> {
    tx: mpsc::UnboundedSender<P>,
    total: Arc<AtomicU64>,
    current: Arc<AtomicU64>,
    stage: Arc<Mutex<String>>,
    from_title: bool,
}

impl<P: ProgressPayload> ChannelProgress<P> {
    fn new(tx: mpsc::UnboundedSender<P>, source: StageSource, prefix: &str) -> Self {
        let initial_stage = match source {
            StageSource::Fixed(s) => s.to_string(),
            StageSource::FromTitle => prefix.to_string(),
        };
        ChannelProgress {
            tx,
            total: Arc::new(AtomicU64::new(0)),
            current: Arc::new(AtomicU64::new(0)),
            stage: Arc::new(Mutex::new(initial_stage)),
            from_title: matches!(source, StageSource::FromTitle),
        }
    }

    /// 发送进度；若接收端已 drop（Dart 取消订阅 → 转发任务 break → rx drop），
    /// 视为取消，panic 中断当前业务线程，由外层 catch_unwind 兜住。
    fn send_or_panic(&self, stage: &str, bytes_done: u64, total_bytes: u64) {
        if self
            .tx
            .send(P::progress_event(stage, bytes_done, total_bytes))
            .is_err()
        {
            panic::panic_any(Cancelled);
        }
    }
}

// RusticProgress 要求 Debug，但泛型 P（公共 FRB 结构体）无需实现 Debug，
// 故手写 Debug（字段 UnboundedSender<P> 等恒可实现 Debug）。
impl<P: ProgressPayload> std::fmt::Debug for ChannelProgress<P> {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("ChannelProgress")
            .field("tx", &self.tx)
            .field("total", &self.total)
            .field("current", &self.current)
            .field("stage", &self.stage)
            .field("from_title", &self.from_title)
            .finish()
    }
}

impl<P: ProgressPayload> RusticProgress for ChannelProgress<P> {
    fn is_hidden(&self) -> bool {
        false
    }

    fn set_length(&self, len: u64) {
        self.total.store(len, Ordering::Relaxed);
        let stage = self.stage.lock().unwrap().clone();
        self.send_or_panic(&stage, self.current.load(Ordering::Relaxed), len);
    }

    fn set_title(&self, title: &str) {
        // Fixed 模式与 backup/restore 原实现一致：忽略 title，不发事件。
        if !self.from_title {
            return;
        }
        *self.stage.lock().unwrap() = title.to_string();
        let stage = self.stage.lock().unwrap().clone();
        self.send_or_panic(
            &stage,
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
        // finish 由 rustic_core 内部调用，但最终状态由主线程统一发送，
        // 避免与后面的 "done" / "error" 消息重复。
    }
}

/// ProgressBars 工厂 trait 实现，供给 Repository::new_with_progress 使用。
#[derive(Clone)]
pub(crate) struct ChannelProgressBars<P: ProgressPayload> {
    tx: mpsc::UnboundedSender<P>,
    stage_source: StageSource,
}

impl<P: ProgressPayload> ChannelProgressBars<P> {
    pub(crate) fn new(tx: mpsc::UnboundedSender<P>, stage_source: StageSource) -> Self {
        ChannelProgressBars { tx, stage_source }
    }
}

impl<P: ProgressPayload> std::fmt::Debug for ChannelProgressBars<P> {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("ChannelProgressBars")
            .field("tx", &self.tx)
            .field("stage_source", &self.stage_source)
            .finish()
    }
}

impl<P: ProgressPayload> ProgressBars for ChannelProgressBars<P> {
    fn progress(&self, _progress_type: ProgressType, prefix: &str) -> Progress {
        Progress::new(ChannelProgress::new(
            self.tx.clone(),
            self.stage_source,
            prefix,
        ))
    }
}

/// 通用编排外壳：mpsc channel → tokio 转发(rx → StreamSink) → 独立线程跑阻塞业务 →
/// catch_unwind 把取消 / 错误 / 成功映射为对应终态事件。
///
/// `run` 返回 `Ok(P)` 即视为成功终态（done payload）。
pub(crate) fn start_progress_task<P, F>(sink: StreamSink<P>, initial: Option<P>, run: F)
where
    P: ProgressPayload + SseEncode,
    F: FnOnce(&mpsc::UnboundedSender<P>) -> Result<P, String> + Send + 'static,
{
    let (tx, mut rx) = mpsc::unbounded_channel::<P>();

    // 转发 channel → StreamSink（异步任务）
    GLOBAL_RUNTIME.spawn(async move {
        while let Some(p) = rx.recv().await {
            if sink.add(p).is_err() {
                break; // Dart 端取消订阅
            }
        }
    });

    // 业务是阻塞操作，在独立线程运行。
    // catch_unwind 兜住进度回调中因取消触发的 panic（Cancelled → cancelled），
    // 其它真实 panic 不拦截，resume_unwind 放行（panic hook 已打印，线程正常终止）。
    std::thread::spawn(move || {
        if let Some(initial) = initial {
            tx.send(initial).ok();
        }

        let result = panic::catch_unwind(AssertUnwindSafe(|| run(&tx)));

        match result {
            Ok(Ok(done)) => {
                tx.send(done).ok();
            }
            Ok(Err(e)) => {
                tx.send(P::error_event(e)).ok();
            }
            Err(payload) => {
                // 仅当 panic payload 是 Cancelled（即取消信号）时才映射为 cancelled。
                if payload.downcast_ref::<Cancelled>().is_some() {
                    // Dart 端取消订阅 → tx.send 失败 → panic。此时 rx 已 drop，此 send 也会失败，属预期。
                    tx.send(P::cancelled_event()).ok();
                } else {
                    // 其它真实 panic：不拦截，resume_unwind 放行让线程按正常 panic 终止。
                    std::panic::resume_unwind(payload);
                }
            }
        }
    });
}

/// 打开仓库（带进度注入）。返回 `Repository<OpenStatus>`，供各业务继续链式调用。
pub(crate) fn open_repo_with_progress<P: ProgressBars>(
    repo_path: &str,
    password: &str,
    pb: P,
) -> Result<Repository<OpenStatus>, String> {
    let backends = BackendOptions::default()
        .repository(repo_path)
        .to_backends()
        .map_err(|e| format!("{}", e.display_log()))?;

    let repo_opts = RepositoryOptions::default();
    let credentials = Credentials::password(password);

    Repository::new_with_progress(&repo_opts, &backends, pb)
        .map_err(|e| format!("{}", e.display_log()))?
        .open(&credentials)
        .map_err(|e| format!("{}", e.display_log()))
}

/// 打开仓库（无进度注入），供 repo_ops 等只读/无进度场景使用。
pub(crate) fn open_repo_no_progress(
    repo_path: &str,
    password: &str,
) -> Result<Repository<OpenStatus>, String> {
    let backends = BackendOptions::default()
        .repository(repo_path)
        .to_backends()
        .map_err(|e| format!("{}", e.display_log()))?;

    let repo_opts = RepositoryOptions::default();
    let credentials = Credentials::password(password);

    Repository::new(&repo_opts, &backends)
        .map_err(|e| format!("{}", e.display_log()))?
        .open(&credentials)
        .map_err(|e| format!("{}", e.display_log()))
}
