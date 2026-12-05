# Codex (CLI checked on 0.167–0.170)

Re-check flags and limits with `--help` and the exposed tools when planning, and record what you confirmed in `CONTEXT.md`.

## In-session agents
- Spawn search workers with the written brief and no forked history, as new agents each meta-iteration: full-history forks carry the orchestrator's context into every worker, which costs input and couples directions. Spawned agents receive the personal and project `AGENTS.md`.
- Waiting: tools discourage blocking waits over about a minute, and workers keep short sleeps whatever the prompt says; almost all repeated input is cached. An orchestrator waiting for its agents uses `wait_agent` timeouts near the maximum.

## Detached workers (`../long_runs.md`)
- **Command:** `codex exec -m <model> -c 'model_reasoning_effort="<effort>"' -C <project> -o <reply> "<prompt>" < /dev/null`. With `-s workspace-write` (the launcher's default) the network is off and background processes die with their command: fine for evaluations run in the foreground; scheduler submission needs the wider permissions the user approves (`AM_CODEX_FLAGS`).
- **Residual context:** a session loads `$CODEX_HOME/AGENTS.md`, every `AGENTS.md` from the git root down, the user's `config.toml` and the skills in `$CODEX_HOME`. The launcher turns off the user config, memories and project instruction files; a separate `CODEX_HOME` also drops the personal file and skills.
- **Login on another machine:** the user runs `codex login --device-auth` with `CODEX_HOME` set to the worker home, in a terminal.
- **Usage:** `python3 <skill>/extras/scripts/usage_report.py codex --cwd <project> --since <start> [--home <worker CODEX_HOME>]`.
