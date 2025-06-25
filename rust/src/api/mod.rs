use std::sync::Arc;

use flutter_rust_bridge::frb;
use once_cell::sync::Lazy;
use tokio::runtime::Runtime;

pub mod rustic;

static GLOBAL_RUNTIME: Lazy<Arc<Runtime>> =
    Lazy::new(|| Arc::new(Runtime::new().expect("Failed to create Tokio runtime")));

#[frb(init)]
fn init_app() {
    flutter_rust_bridge::setup_default_user_utils();
}
