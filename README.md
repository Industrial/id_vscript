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
  Voltaic and rustc errors come back at script lines, one line each, with how to fix the
  common ones.
- **Forgiving.** Before it is compiled, a script is forgiven the slips agents make most
  (`src/forgive.vlt`), each rewrite on its own line so errors keep their lines: `f(a, b)`
  is `f (a) (b)`; `.map \x -> e` gets its brackets; `.split ("/").next ()` chains on the
  call, not the argument; `emit git (…)` and `emit xs.len ()` bracket the inner call; Rust
  closures `|a, b: T| e` become `\a b -> e`; regex escapes (`"\bTODO\s"`) are backslashes;
  `\"` inside `{…}` is `"`; JSON, `{}`, awk and `${…}` braces are text; gh's `{owner}` and
  `{repo}` stay for gh; `mut x` bound again in a loop is `x := e`; reserved words used as
  names (`with`, `type`) are renamed; `= []` is a `Vec`; an untyped `.collect ()` is a
  `Vec`, and borrowed items collected into a `Vec T` are cloned; a name or field passed to
  `read`, `emit`, `json` … is borrowed; a list mixing `"x"` and `"{n}"` is all Strings.
- **Wall-clock limit.** A script that runs past `VSCRIPT_TIMEOUT` seconds (default 30), even
  blocked without using CPU, is killed; what it printed so far comes back, then the reason.
- **Tools are brokered.** The script cannot reach the machine: each prelude call is a line on
  its stdout, which vscript decides (`src/broker.vlt`: vctx read tools, read-only git and gh,
  vrun after vctx's credential guard) and answers on its stdin.
- **The session's Bash rules apply.** Before a call runs, its command line (`git log -n 3`,
  `gh pr view 3`, the `run` command) is judged by Claude Code's `permissions` `Bash(...)`
  rules from the user, project, local and managed settings and the permission mode, as
  `vrun mcp` judges them (id_vrun's `perms`, the same code): a deny refuses it; an ask, or in
  a prompting mode a command no rule allows, refuses it with "needs the user's approval…
  run it with vrun's `run`", since vscript prompts nobody (a deny rule on the whole Bash tool,
  how vrun takes Bash over, stops nothing). vctx calls meet the deny and ask
  rules only. The rules are read once per script run (`CLAUDE_PROJECT_DIR`, else the
  working directory, names the project).
- **Sandbox.** The script's first act is to confine itself (`prelude/sandbox.vlt`): Landlock
  with read access to the system roots only (Nix store, /usr, /lib, /bin; no home, no /proc),
  writes only to its scratch directory, TCP refused, abstract sockets and signals scoped;
  seccomp refuses `socket`, `execve` and `execveat`, so a script starts no program of its own
  and every command goes through the broker and the rules above. No environment, CPU limit
  60 s. A machine without Landlock is refused, not run open. Files in /etc that link into
  the Nix store are readable, as the store is.
- **Output** is capped at 8,000 bytes; the whole of it goes to a private file named in the
  last line.

## Measurements (drakkar, 2026-12-30)

| | |
|---|---|
| Cold first run (fresh cache, deps from the local registry) | 7.5 s |
| Warm run, 3 prelude calls, new script each run, 20 runs | p50 0.52 s, p90 0.56 s |
| id_vctx: per-file lines, tests and pub definitions, top 3 (glob + 2 searches + 18 reads) | 0.79 s, one call |
| First-try compile, 25 agent tasks written cold (`bench/run.sh`), 0.1.0 | 15/25 and 18/25: 66% |
| The same, with the forgiving pass, hints and the new reference | 24/25 and 25/25 on the final build (193/200, 96.5%, over all 8 runs after the change) |

## The first-try benchmark

`bench/tasks.tsv` holds 25 tasks an agent asks of a repository (counts and searches across
files, git and gh queries, JSON shaping). `bench/run.sh LABEL REPO` gives each to a fresh
`claude -p` session whose only context is vscript's MCP server (its instructions and the
`run` tool's description) and a two-line system prompt: no built-in tools, settings, hooks
or CLAUDE.md. It keeps the first script each session sends and counts it a first-try compile
when vscript does not answer "the script does not compile". It spends tokens, so it runs on
demand, never in CI (at most 2 sessions at once, and only with 16 GB available).
`bench/recheck.sh LABEL REPO` compiles a run's saved scripts again with another build: free
and deterministic, for seeing what a change to the prelude or the forgiving pass does.

## Development

```sh
devenv shell -- check       # fmt, clippy -D warnings, tests, cargo package
devenv shell -- check-nix   # alejandra, nix flake check
devenv shell -- coverage    # cargo llvm-cov, then id_vcov check against coverage.toml
devenv test                 # check and check-nix: the CI gate
```

## License

MIT
