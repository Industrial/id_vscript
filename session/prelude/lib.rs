//! The prelude of a vscript script: id_vscript's `prelude/*.vlt`, transpiled.
#![allow(warnings, clippy::all)]

pub mod wire {
    include!("wire.rs");
}
pub mod ports {
    include!("ports.rs");
}
pub mod live {
    include!("live.rs");
}
pub mod render {
    include!("render.rs");
}
pub mod sandbox {
    include!("sandbox.rs");
}
pub mod api {
    include!("api.rs");
}

pub use api::*;
pub use render::Render;
pub use serde_json;
pub use serde_json::Value;
