use std::collections::{HashMap, HashSet};
use std::path::Path;
use std::{future::Future, time::Duration};

use itertools::Itertools;
use rustic_backend::BackendOptions;

use rustic_core::{
    ConfigOptions, Credentials, FindNode, KeyOptions, LsOptions, OpenStatus, Repository,
    RepositoryOptions,
};

use tokio::{
    sync::{
        oneshot::{self},
        Mutex,
    },
    task::JoinHandle,
    time::sleep,
};

use super::*;
include!("pub_type.rs");

pub fn repo_exists(path: &str, password: &str) -> Result<RepoStatus, String> {
    let backends = match BackendOptions::default().repository(path).to_backends() {
        Ok(b) => b,
        Err(err) => {
            return Err(format!("{}", err.display_log()));
        }
    };

    let repo_opts = RepositoryOptions::default().no_cache(false);
    let credentials = Credentials::password(password);
    match Repository::new(&repo_opts, &backends) {
        Ok(repo) => match repo.open(&credentials) {
            Ok(_) => return Ok(RepoStatus::Ok),
            Err(err) => {
                if err
                    .display_log()
                    .contains("No repository config file found")
                {
                    return Ok(RepoStatus::NotExist);
                } else if err.is_incorrect_password() {
                    return Ok(RepoStatus::WrongPassword);
                } else {
                    return Err(format!("{}", err.display_log()));
                }
            }
        },
        Err(err) => Err(format!("{}", err.display_log())),
    }
}

pub fn create_repository(repo_path: String, password: String) -> Result<Handle, String> {
    let backends = BackendOptions::default()
        .repository(repo_path)
        .to_backends()
        .unwrap();

    let repo_opts = RepositoryOptions::default();
    let credentials = Credentials::password(password);
    let key_opts = KeyOptions::default();
    let config_opts = ConfigOptions::default();
    let repo = Repository::new(&repo_opts, &backends).unwrap();

    Ok(Handle::spawn(async move {
        sleep(Duration::from_secs(5)).await;
        repo.init(&credentials, &key_opts, &config_opts)
    }))
}

pub fn load_snapshots(repo_path: String, password: String) -> Vec<SnapshotMetadata> {
    let repo = open_repo(repo_path, password);

    let snaps: Vec<rustic_core::repofile::SnapshotFile> = repo.get_all_snapshots().unwrap();

    snaps.into_iter().map(|s| s.into()).collect()
}

pub fn sub_dir(
    repo_path: String,
    password: String,
    path: String,
) -> HashMap<String, HashSet<Node>> {
    let repo = open_repo(repo_path, password).to_indexed().unwrap();
    let snapshots = repo.get_all_snapshots().unwrap();
    let mut sub_dir: HashMap<String, HashSet<Node>> = HashMap::new();

    for snapshot in snapshots {
        // 获取path对应节点
        let dir_node = match repo
            .node_from_snapshot_path(format!("{}:{}", snapshot.id, path).as_str(), |_| true)
        {
            Ok(v) => v,
            Err(_) => continue,
        };
        let mut ls_opts = LsOptions::default();
        ls_opts.recursive = false;

        // 获取子目录节点
        let sub_dir_nodes = repo
            .ls(&dir_node, &ls_opts)
            .unwrap()
            .filter_map(Result::ok)
            .map(|(_, v)| v)
            .collect::<Vec<_>>();

        // 添加节点或者合并重复节点
        for sub_dir_node in sub_dir_nodes {
            sub_dir
                .entry(format!("{}/{}", path, sub_dir_node.name))
                .or_insert(HashSet::new())
                .insert(sub_dir_node.into());
        }
    }
    sub_dir
}

fn open_repo(repo_path: String, password: String) -> Repository<OpenStatus> {
    let repo_opts = RepositoryOptions::default();
    let credentials = Credentials::password(password);

    let backends = BackendOptions::default()
        .repository(repo_path)
        .to_backends()
        .unwrap();

    let repo = Repository::new(&repo_opts, &backends)
        .unwrap()
        .open(&credentials)
        .unwrap();
    repo
}

pub fn node_history(repo_path: String, password: String, path: String) -> Vec<NodeHistory> {
    let repo = open_repo(repo_path, password).to_indexed().unwrap();
    let snapshots = repo.get_all_snapshots().unwrap();
    let ids = snapshots.iter().map(|sn| sn.tree);
    let FindNode { nodes, matches } = repo.find_nodes_from_path(ids, Path::new(&path)).unwrap();

    let mut nodes: Vec<Option<Node>> = nodes.into_iter().map_into().map(|v| Some(v)).collect();
    matches
        .into_iter()
        .zip(snapshots)
        .into_group_map_by(|(idx, _)| *idx)
        .into_iter()
        .filter_map(|(idx, group)| {
            let snapshots = group.into_iter().map(|(_, v)| v.into()).collect::<Vec<_>>();
            if let Some(idx) = idx {
                return Some(NodeHistory {
                    node: nodes[idx].take().unwrap(),
                    snapshots,
                });
            } else {
                return None;
            }
        })
        .collect::<Vec<_>>()
}
