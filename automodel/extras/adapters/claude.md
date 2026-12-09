# Claude Code (checked on 2.1.x)

Re-check flags and limits with `--help` when planning, and record what you confirmed in `CONTEXT.md`.

## In-session agents
- The Agent tool, with each agent's `model` and `effort` as agreed for its direction; launch a meta-iteration's agents in one message, in the background, and resume a stopped one with SendMessage. Sub-agents receive the personal and project `CLAUDE.md` files whatever their brief.
- In-session agents share the orchestrator's shell access, so harness-only fitting rests on the brief: at the review, check their executed commands (`subagents/*.jsonl` in the session's folder) against the harness records.
- A usage-limit stop ends all running sub-agents at once: after the reset, collect pending jobs, then resume each with SendMessage.
- A foreground command blocks for at most 10 min, so a long wait is a harness command that blocks about 9.5 min and reports the job's state, repeated.

## Detached workers (`../long_runs.md`)
- **Command:** `claude -p "<prompt>" --model <model> --effort <level>` with the approved permission flags in `AM_CLAUDE_FLAGS`: `--permission-mode default` (a headless session is refused anything not allowed) with `--allowedTools` rules for reading, the write roots (`Edit(<dir>/**)` covers writes; the launcher turns `{agent_dir}` into each worker's folder) and the harness commands, e.g. `'Bash(python3:*)'`. Compound shell commands need every part allowed. `bypassPermissions` only with the user's explicit approval.
- **Residual context:** by default a session also loads personal and parent instruction files, auto-memory, plugins, skills and MCP listings; the launcher turns these off.
- **Limits:** a worker stopped by a usage limit is resumed by the launcher. Several accounts: one owner-only token file each, in order of preference, in `AM_CLAUDE_TOKENS`.
- **Login on another machine:** the user runs `claude setup-token` once, in a terminal; keep the token in an owner-only file and pass it as `CLAUDE_CODE_OAUTH_TOKEN` in the job script, never printed.
- **Usage:** `python3 <skill>/extras/scripts/usage_report.py claude --cwd <project> --since <start> [--home <CLAUDE_CONFIG_DIR of the workers>]`.
