//! id_vscript (binary `vscript`): code mode for agents. One short Voltaic script
//! calls vctx, vrun, git and gh as functions; only what it emits comes back.
//!
//! The source is Voltaic on id_effect:
//! - `prelude/*.vlt`: what a script is written over (also embedded in the binary,
//!   which writes it into the warm session): the functions, the link to vscript,
//!   the sandbox.
//! - `src/cli.vlt`: the command line (pure).
//! - `src/forgive.vlt`: a script's usual slips, forgiven before it is compiled (pure).
//! - `src/program.vlt`: the session's files and the program a script becomes (pure).
//! - `src/diag.vlt`: errors at script lines (pure).
//! - `src/broker.vlt`: which requests a script may make (pure).
//! - `src/mcp.vlt`: the MCP wire (pure).
//! - `src/ports.vlt`: the capabilities.
//! - `src/runner.vlt`: compile, run and serve a script, over the capabilities.
//! - `src/app.vlt`: the command line and the MCP server, over the capabilities.
//! - `src/live.vlt`: the real capabilities and the entry point.
//! - `src/fake.vlt`: in-memory capabilities, for the tests.
//!
//! `build.rs` compiles them into `OUT_DIR`, and these `include!`s are the only Rust in the library.

// Lints on the shape of Voltaic's emitted Rust, not on decisions in the source.
#![allow(
    clippy::collapsible_if,
    clippy::collapsible_else_if,
    clippy::manual_flatten,
    clippy::needless_borrow,
    clippy::needless_borrows_for_generic_args,
    clippy::needless_return,
    clippy::no_effect,
    clippy::question_mark,
    clippy::redundant_closure,
    clippy::redundant_pattern_matching,
    clippy::unused_unit,
    clippy::while_let_on_iterator,
    clippy::explicit_counter_loop
)]

macro_rules! voltaic {
    ($($name:ident),*) => {$(
        pub mod $name {
            include!(concat!(env!("OUT_DIR"), "/", stringify!($name), ".rs"));
        }
    )*};
}

/// The prelude, compiled here as well so its tests run with the rest.
pub mod prelude {
    macro_rules! prelude {
        ($($name:ident),*) => {$(
            pub mod $name {
                include!(concat!(env!("OUT_DIR"), "/prelude/", stringify!($name), ".rs"));
            }
        )*};
    }
    prelude!(wire, ports, live, render, sandbox, api);
}

voltaic!(
    cli, forgive, program, diag, broker, ports, runner, mcp, fake, app, live
);
