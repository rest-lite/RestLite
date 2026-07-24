#[frb(opaque)]
pub struct Handle {
    tx: Arc<Mutex<Option<oneshot::Sender<()>>>>,
    inner: Arc<Mutex<Option<JoinHandle<bool>>>>,
}

impl Handle {
    pub fn spawn<F, T>(future: F) -> Self
    where
        F: Future<Output = T> + Send + 'static,
        T: Send + 'static,
    {
        let (tx, rx) = oneshot::channel();

        let task = async move {
            tokio::select! {
                _ = rx => {
                    return  false;
                }
                _= future => {
                    return  true;
                }
            }
        };
        let handle = GLOBAL_RUNTIME.spawn(task);
        Handle {
            tx: Arc::new(Mutex::new(Some(tx))),
            inner: Arc::new(Mutex::new(Some(handle))),
        }
    }

    pub async fn abort(&self) {
        if let Some(sender) = self.tx.lock().await.take() {
            let _ = sender.send(());
        }
    }

    pub async fn wait(&self) -> bool {
        if let Some(handle) = self.inner.lock().await.take() {
            return handle.await.unwrap();
        };
        return false;
    }
}
pub enum RepoStatus {
    Ok,
    NotExist,
    WrongPassword,
}
pub struct SnapshotMetadata {
    pub time: String,
    pub program_version: String,
    pub parent: Option<String>,
    pub tree: String,
    pub label: String,
    pub paths: HashSet<String>,
    pub hostname: String,
    pub username: String,
    pub uid: u32,
    pub gid: u32,
    pub tags: HashSet<String>,
    pub original: Option<String>,
    pub delete: DeleteOption,
    pub summary: Option<SnapshotSummary>,
    pub description: Option<String>,
    pub id: String,
}
impl From<rustic_core::repofile::SnapshotFile> for SnapshotMetadata {
    fn from(s: rustic_core::repofile::SnapshotFile) -> Self {
        SnapshotMetadata {
            time: s.time.timestamp().to_string(),
            program_version: s.program_version,
            parent: s.parent.map(|p| p.to_string()),
            tree: s.tree.to_string(),
            label: s.label,
            paths: s.paths.iter().map(|v| v.to_string()).collect(),
            hostname: s.hostname,
            username: s.username,
            uid: s.uid,
            gid: s.gid,
            tags: s.tags.iter().map(|v| v.to_string()).collect(),
            original: s.original.map(|o| o.to_string()),
            delete: s.delete.into(),
            summary: s.summary.map(|sum| sum.into()),
            description: s.description,
            id: s.id.to_string(),
        }
    }
}
pub enum DeleteOption {
    NotSet,
    Never,
    After(String),
}
impl From<rustic_core::repofile::DeleteOption> for DeleteOption {
    fn from(value: rustic_core::repofile::DeleteOption) -> Self {
        match value {
            rustic_core::repofile::DeleteOption::NotSet => DeleteOption::NotSet,
            rustic_core::repofile::DeleteOption::Never => DeleteOption::Never,
            rustic_core::repofile::DeleteOption::After(ts) => {
                DeleteOption::After(ts.timestamp().to_string())
            }
        }
    }
}

pub struct SnapshotSummary {
    pub files_new: u64,
    pub files_changed: u64,
    pub files_unmodified: u64,
    pub total_files_processed: u64,
    pub total_bytes_processed: u64,
    pub dirs_new: u64,
    pub dirs_changed: u64,
    pub dirs_unmodified: u64,
    pub total_dirs_processed: u64,
    pub total_dirsize_processed: u64,
    pub data_blobs: u64,
    pub tree_blobs: u64,
    pub data_added: u64,
    pub data_added_packed: u64,
    pub data_added_files: u64,
    pub data_added_files_packed: u64,
    pub data_added_trees: u64,
    pub data_added_trees_packed: u64,
    pub command: String,
    pub backup_start: String,
    pub backup_end: String,
    pub backup_duration: f64,
    pub total_duration: f64,
}
impl From<rustic_core::repofile::SnapshotSummary> for SnapshotSummary {
    fn from(value: rustic_core::repofile::SnapshotSummary) -> Self {
        SnapshotSummary {
            files_new: value.files_new,
            files_changed: value.files_changed,
            files_unmodified: value.files_unmodified,
            total_files_processed: value.total_files_processed,
            total_bytes_processed: value.total_bytes_processed,
            dirs_new: value.dirs_new,
            dirs_changed: value.dirs_changed,
            dirs_unmodified: value.dirs_unmodified,
            total_dirs_processed: value.total_dirs_processed,
            total_dirsize_processed: value.total_dirsize_processed,
            data_blobs: value.data_blobs,
            tree_blobs: value.tree_blobs,
            data_added: value.data_added,
            data_added_packed: value.data_added_packed,
            data_added_files: value.data_added_files,
            data_added_files_packed: value.data_added_files_packed,
            data_added_trees: value.data_added_trees,
            data_added_trees_packed: value.data_added_trees_packed,
            command: value.command,
            backup_start: value.backup_start.timestamp().to_string(),
            backup_end: value.backup_end.timestamp().to_string(),
            backup_duration: value.backup_duration,
            total_duration: value.total_duration,
        }
    }
}

#[derive(Eq, Hash, PartialEq)]
pub struct Node {
    pub name: String,
    pub node_type: NodeType,
    pub meta: Metadata,
    pub content: Option<Vec<String>>,
    pub subtree: Option<String>,
}
impl From<rustic_core::repofile::Node> for Node {
    fn from(value: rustic_core::repofile::Node) -> Self {
        Node {
            name: value.name,
            node_type: value.node_type.into(),
            meta: value.meta.into(),
            content: value
                .content
                .map(|v| v.iter().map(|s| s.to_string()).collect()),
            subtree: value.subtree.map(|s| s.to_string()),
        }
    }
}
#[derive(Eq, Hash, PartialEq)]
pub enum NodeType {
    File,
    Dir,
    SymLink {
        link_target: String,
        link_target_raw: Option<Vec<u8>>,
    },
    Dev {
        device: u64,
    },
    CharDev {
        device: u64,
    },
    Fifo,
    Socket,
}
impl From<rustic_core::repofile::NodeType> for NodeType {
    fn from(value: rustic_core::repofile::NodeType) -> Self {
        match value {
            rustic_core::repofile::NodeType::File => NodeType::File,
            rustic_core::repofile::NodeType::Dir => NodeType::Dir,
            rustic_core::repofile::NodeType::Symlink {
                linktarget,
                linktarget_raw,
            } => NodeType::SymLink {
                link_target_raw: linktarget_raw,
                link_target: linktarget,
            },
            rustic_core::repofile::NodeType::Dev { device } => NodeType::Dev { device },
            rustic_core::repofile::NodeType::Chardev { device } => NodeType::CharDev { device },
            rustic_core::repofile::NodeType::Fifo => NodeType::Fifo,
            rustic_core::repofile::NodeType::Socket => NodeType::Socket,
        }
    }
}
#[derive(Eq, Hash, PartialEq)]
pub struct Metadata {
    pub mode: Option<u32>,
    pub mtime: Option<String>,
    pub atime: Option<String>,
    pub ctime: Option<String>,
    pub uid: Option<u32>,
    pub gid: Option<u32>,
    pub user: Option<String>,
    pub group: Option<String>,
    pub inode: u64,
    pub device_id: u64,
    pub size: u64,
    pub links: u64,
    // pub extended_attributes: Vec<ExtendedAttribute>,
}
impl From<rustic_core::repofile::Metadata> for Metadata {
    fn from(value: rustic_core::repofile::Metadata) -> Self {
        Metadata {
            mode: value.mode,
            mtime: value.mtime.map(|t| t.to_string()),
            atime: value.atime.map(|t| t.to_string()),
            ctime: value.ctime.map(|t| t.to_string()),
            uid: value.uid,
            gid: value.gid,
            user: value.user,
            group: value.group,
            inode: value.inode,
            device_id: value.device_id,
            size: value.size,
            links: value.links,
        }
    }
}

pub struct NodeHistory {
    pub node: Node,
    pub snapshots: Vec<SnapshotMetadata>,
}
