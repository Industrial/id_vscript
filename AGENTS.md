# Agent instructions

id_vscript is one small tool in its own repository: a crate (`id_vscript`,
binary `vscript`) and a flake (package, overlay, checks). It is part of a set of
`id_v*` tools kept on each other's latest releases by
[equilibrium](https://github.com/Industrial/equilibrium).

## Layout

| Path | What |
|------|------|
| `prelude/*.vlt` | What a script is written over: the functions (`api`), the link to vscript (`ports`, `live`, `wire`), `Render`, the sandbox. Compiled into the library and embedded in the binary |
| `prelude/reference.txt` | The `run` tool's description: keep it under ~600 tokens |
| `session/` | The warm session's manifests and the prelude crate's lib.rs, written under the cache |
| `src/cli.vlt` | Pure: the command line |
| `src/forgive.vlt` | Pure: a script's usual slips, forgiven before it is compiled; each rewrite stays on its line |
| `src/program.vlt` | Pure: the program a script becomes, the session's files and its name |
| `src/diag.vlt` | Pure: Voltaic and rustc errors, and stops, at script lines |
| `src/broker.vlt` | Pure: which requests a script may make, and whether the session's Bash rules (id_vrun's `perms`) let each run |
| `src/mcp.vlt` | Pure: the MCP wire |
| `src/ports.vlt` | The capabilities: every way the program touches the world |
| `src/runner.vlt` | Compile, run and serve a script, over the capabilities |
| `src/app.vlt` | The command line and the MCP server, over the capabilities |
| `src/live.vlt` | The real capabilities and the entry point; the only file that touches the machine |
| `src/fake.vlt` | In-memory capabilities for the tests |
| `src/lib.rs`, `src/main.rs`, `tests/suite.rs` | `include!`s of the generated Rust, and the entry point |
| `tests/vlt` | Tests of the binary itself |
| `coverage.toml` | `min = N`, the coverage gate's minimum; nothing else is allowed in it |
| `bench/` | The first-try compile benchmark: `run.sh` (live `claude -p` sessions, on demand, never in CI), `recheck.sh` (saved scripts against a new build), `tasks.tsv` |
| `nix/package.nix` | The package, from `Cargo.lock` alone (no generated Cargo.nix) |
| `devenv.nix` | The development environment; `flake.nix` never imports it |
| `bin/onboard` | GitHub settings, topic and the `main` ruleset (`.github/rulesets/main.json`) |

## Commands

Run everything through devenv; nothing else is assumed on PATH.

```sh
devenv shell -- check       # fmt, clippy -D warnings, tests, cargo package
devenv shell -- check-nix   # alejandra, nix flake check
devenv shell -- coverage    # cargo llvm-cov, then id_vcov check against coverage.toml
devenv test                 # both: the CI gate
```

## Coverage

Line coverage of the `.vlt` source is gated in CI (the `coverage` job, run by
[id_vcov](https://github.com/Industrial/id_vcov) at the pin of flake.nix's
`id_vcov` input) at the ratchet value in `coverage.toml` (`min = N`, nothing else).
There are no exclusions and none may be added: no ignore comments, no exclude list,
no path filter. A path without a test seam gets a capability with a live and an
in-memory implementation, not an exception. The value may only rise.

## Rules

- Source is Voltaic (`.vlt`) on id_effect. Hand-written Rust only in `rust` blocks
  where a system call needs it. No hand-rolled loops, timers or retries around
  effects: `Stream`, `Queue` and `Schedule` have them.
- Decisions are plain functions; effects only read and write, through the
  capabilities in `ports.vlt`.
- In Voltaic, `|` rows on adjacent lines are one if/else chain. Two separate
  conditions need a blank line between them. A constructor applied to a call
  needs parentheses: `Greet (name.to_string ())`.
- Voltaic and id_effect are pinned exactly (`=x.y.z`).
- `Cargo.lock` is committed and is what Nix builds from. Never hand-edit it.
- Commits are conventional (`feat:`, `fix:`, `chore:` …): equilibrium picks the
  next release version from them.

## Releases

A tag `vX.Y.Z` is a release. `publish.yml` checks the tag against Cargo.toml's
version, creates the GitHub Release, attaches the binary, .crate, SBOM and build
provenance, and publishes to crates.io (`CARGO_REGISTRY_TOKEN` for the first
publish, Trusted Publishing after). Tags are not signed. Flake consumers pin the
tag (`github:Industrial/id_vscript/vX.Y.Z`), and equilibrium moves that pin.
