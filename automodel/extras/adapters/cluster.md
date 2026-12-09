# Workers on a cluster

When evaluations run on a cluster, run the launcher there too, as a long job on a compute node: workers submit and collect jobs directly, the meta-agent stays local, and nothing depends on the user's machine. If the user's instructions or an earlier project record a working unattended setup on that cluster, follow it and verify it with one short job rather than installing or logging in again. Otherwise it needs:
- The CLI on the cluster; compute nodes that reach the model API and, if workers submit, may submit jobs.
- A tree holding only what workers need (code, data, brief), with no instruction files in or above it unless intended; check it matches the local copy before each launch.
- A separate agent home (Claude `CLAUDE_CONFIG_DIR`, Codex `CODEX_HOME`) without personal instructions, memory, skills or old sessions, logged in once by the user, with the credential owner-only.
- A job script that runs the launcher in the foreground; its time limit bounds the launcher, not the jobs workers submit. Keep the credential and the launcher job's scheduler variables out of workers' jobs. A requeued job starts fresh processes, so the script removes `meta_m/.lock` on restart.
- One copy of the run state: while the launcher runs, the cluster tree's `meta_m/`, records, budget and `tools/` are authoritative; review there or copy back after it ends.
- Watching: `worker_status.sh` checks the launcher's processes, so run it inside the launcher's job (Slurm: `srun --jobid=<launcher job> --overlap <skill>/extras/scripts/worker_status.sh meta_m`), never `--wait` on a login node.
