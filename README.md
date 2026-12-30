# id_vscript

Code mode for agents. The agent writes one short [Voltaic](https://crates.io/crates/voltaic-driver)
script that calls vctx, vrun, git and gh as functions; vscript compiles and runs it and returns
only what the script emits. Ten tool calls and their outputs become one call and a few lines.

```sh
vscript warm                       # build the prelude once (about 8 s, cold)
vscript -e 'top 3 (per_file (&search "TODO" "src"))'
vscript run script.vlt             # or - for stdin
vscript mcp                        # MCP server on stdio, one tool: run
vscript reference                  # what the run tool's description tells the agent
```

## How it works

- **Warm session.** `$VSCRIPT_CACHE` (default `$XDG_CACHE_HOME/vscript`) holds one Cargo
  session per prelude version: the prelude crate (`prelude/*.vlt`, as the Rust Voltaic made
  of it, embedded in the binary) and a binary crate for the script. The dependencies build
  once (`vscript warm`, or the first script); a script after that is transpiled in-process
  with voltaic-driver and rebuilt incrementally at opt-level 0: about 0.5 s end to end.
- **The script** is the body of `main`; its last top-level expression is shown last.
  Voltaic and rustc errors come back at script lines, one line each.
- **Tools are brokered.** The script cannot reach the machine: each prelude call is a line on
  its stdout, which vscript decides (`src/broker.vlt`: vctx read tools, read-only git and gh,
  vrun after vctx's credential guard) and answers on its stdin.
- **Sandbox.** The script's first act is to confine itself (`prelude/sandbox.vlt`): Landlock
  with read access to the system roots only (Nix store, /usr, /lib, /bin; no home, no /proc),
  writes only to its scratch directory, TCP refused, abstract sockets and signals scoped;
  seccomp refuses `socket`. No environment, CPU limit 60 s. A machine without Landlock is
  refused, not run open. Files in /etc that link into the Nix store are readable, as the
  store is.
- **Output** is capped at 8,000 bytes; the whole of it goes to a private file named in the
  last line.

## Measurements (drakkar, 2026-12-30)

| | |
|---|---|
| Cold first run (fresh cache, deps from the local registry) | 7.5 s |
| Warm run, 3 prelude calls, new script each run, 20 runs | p50 0.53 s, p90 0.54 s |
| id_vctx: per-file lines, tests and pub definitions, top 3 (glob + 2 searches + 18 reads) | 0.79 s, one call |

## Development

```sh
devenv shell -- check       # fmt, clippy -D warnings, tests, cargo package
devenv shell -- check-nix   # alejandra, nix flake check
devenv shell -- coverage    # cargo llvm-cov, then id_vcov check against coverage.toml
devenv test                 # check and check-nix: the CI gate
```

## License

MIT
