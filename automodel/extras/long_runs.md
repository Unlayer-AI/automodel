# Long runs: detached workers and scheduler jobs

Read when fits, or the search as a whole, outlive one session: evaluations that take hours, jobs on a scheduler, a run that must continue with the user's machine off, or one that must survive usage limits. The loop of `assets/phases/3_iterate.md` stays the same; what changes is how attempts run and resume. Adopt only the sections the run needs.

## 1. Harness additions
- **Submit** runs the shared evaluation (as a scheduler job where needed), charges the budget at submission, refuses work beyond a cap or once a `STOP` file exists, and leaves a receipt `attempt_i/.job` saying what was submitted and how to collect it.
- **State and collect.** A non-blocking state command (running / finished but not collected / none) and a collect command that records every result or failure in one registry. A scheduler's "completed" is not success: the collect step decides. Jobs write outputs atomically (temporary file, then rename); a missing, empty or truncated output becomes a recorded failure with its reason.
- **Completion validator** `done_attempt.sh <attempt_dir>`: exit 0 only when the attempt's required results or recorded failures exist and nothing is pending.
- **Records only through the harness.** Agents never write results by hand; a failure the harness cannot detect is recorded with its reason through a failure command.
- **Remote code.** Before each submission, check that the code on the remote machine matches the local copy.

## 2. Detached workers
Each attempt is a fresh non-interactive session started by `<skill>/extras/scripts/launch_workers.sh` (Claude Code or Codex; options, environment and recovery are in its header; `bash <skill>/extras/scripts/tests/run_tests.sh` checks it on the host without model calls). The meta-agent stays in the user's session and reviews.
- **Inputs** in `meta_m/`: `COMMON_PROMPT.md` (the worker brief, §4), `agent_s/DIRECTION.md`, `agents.conf` (one line per agent: id, CLI, model, effort, attempts), `done_attempt.sh` and, for scheduler jobs, `job_state.sh` (exit 0 running, 1 finished but not collected). Do not edit them during a meta-iteration: that changes the protocol for some attempts only.
- **Phase sessions.** With `job_state.sh`, a worker submits, writes `attempt_i/STATE.md` (pending work, how to collect it, next step) and ends its session; the launcher waits without model calls and starts a resume session when the jobs finish. Memory between attempts is the agent's `notes.md`; `exchange.md` lists components other agents may import.
- **Isolation.** The launcher hides personal and project instruction files, memory, skills and plugins from workers. Put every rule that binds them (data access, resource limits, forbidden actions) into `meta_m/WORKER_RULES.md` and show it to the user with the permissions.
- **Permissions.** The least the runtime supports, approved by the user: read access, writes only in the agent's own folder and the shared `tools/`, and the harness commands (flags in `adapters/`). Pilot one worker on a short task through the launcher first, and check that a write outside its folder is refused.
- **Usage limits.** A session stopped by a usage limit spends no retry: the agent waits and resumes by itself. With several accounts, where their terms allow one workload across them, list one token file per account in `AM_CLAUDE_TOKENS`, in order of preference: a limited account is skipped until its mark expires.
- **Launch** from the project root: `setsid nohup <skill>/extras/scripts/launch_workers.sh meta_m >> meta_m/launch.log 2>&1 < /dev/null &`, or as a cluster job (§3). `touch meta_m/STOP` lets running sessions finish and starts nothing new.
- **Watch** with `<skill>/extras/scripts/worker_status.sh meta_m` (`--wait <s>` blocks until the launcher exits, a failure is logged or the time passes). Deal with an agent's `BLOCKER.md` line when it appears.
- **Recover.** After a crash, `launch_workers.sh --reclaim meta_m`, then relaunch. First check each `.job` receipt with the scheduler; never resubmit a job whose state is uncertain.

## 3. On a cluster
Run the launcher itself as a long job on a compute node, so workers submit and collect jobs directly and nothing depends on the user's machine (`adapters/cluster.md`). It needs the CLI on the cluster and compute nodes that reach the model API; a project tree holding only what workers need; a separate agent home without personal instructions, memory or old sessions, logged in once by the user (credential owner-only, never printed); and a job script that runs the launcher in the foreground. While it runs, the cluster tree is the authoritative copy of the run state.

## 4. The worker brief (`meta_m/COMMON_PROMPT.md`)
Workers know only this, their direction and their rules. Write what they can act on, not the reasoning behind the plan, in about a page:
- the goal, the selection score and the rule the review will apply;
- the harness commands (check, submit, collect), and that every fit goes through them;
- the agent's budget and what the harness enforces;
- what an attempt is (one structural change, evaluated and recorded) and where its files go;
- the seed's diagnosis, and where to find other agents' components;
- the hand-off (write `STATE.md` and end the session after submitting) and the length of notes and summaries;
- write roots, data not to read, forbidden actions.

Leave the method to the agent.

## 5. Shared tools
When several agents would write the same analysis, provide it once in `tools/` with an index `tools/INDEX.md`. Agents add tools under new names and never edit an existing one; a fix is a new version, noted in `tools/CHANGES.md` and checked at the review.

## 6. Waiting and usage
- Never poll from a model session where a wait without model calls exists: prefer sessions that end at job boundaries, then completion notifications, then blocking waits.
- Keep bulky output in files and print compact summaries.
- At each review, `python3 <skill>/extras/scripts/usage_report.py claude|codex --cwd <project> --since <start> [--home <worker home>]` gives calls, cached and uncached input and output per session. Record a summary line in `CONTEXT.md`. The largest lever on usage is fewer calls and smaller fixed contexts, not less caching.
