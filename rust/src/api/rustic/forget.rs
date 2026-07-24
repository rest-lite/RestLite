use rustic_backend::BackendOptions;

use rustic_core::{
    jiff::{Span, Zoned},
    Credentials, OpenStatus, Repository, RepositoryOptions,
};

/// 删除+清理结果
pub struct ForgetResult {
    pub removed_snapshots: Vec<String>,
    pub kept_snapshots: Vec<String>,
    pub message: String,
}

/// 执行快照保留策略删除 + 仓库清理（阻塞操作，Dart 端为 Future）
pub fn forget_and_prune(
    repo_path: String,
    password: String,
    keep_days: i32,
) -> Result<ForgetResult, String> {
    let backends = BackendOptions::default()
        .repository(&repo_path)
        .to_backends()
        .map_err(|e| format!("{}", e.display_log()))?;

    let repo_opts = RepositoryOptions::default();
    let credentials = Credentials::password(&password);

    let repo = Repository::new(&repo_opts, &backends)
        .map_err(|e| format!("{}", e.display_log()))?
        .open(&credentials)
        .map_err(|e| format!("{}", e.display_log()))?;

    do_forget_and_prune(repo, keep_days)
}

fn do_forget_and_prune(
    repo: Repository<OpenStatus>,
    keep_days: i32,
) -> Result<ForgetResult, String> {
    use rustic_core::{ForgetGroups, Grouped, KeepOptions, PruneOptions, SnapshotGroupCriterion};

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

    // 5. 执行删除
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

    Ok(ForgetResult {
        removed_snapshots: removed_ids,
        kept_snapshots: Vec::new(), // 无法获取保留的快照 ID 列表
        message,
    })
}
