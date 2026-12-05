# Planning larger searches

Read when the search needs explicit sizing: usage or compute budgets, a model and effort per direction, or re-planning between meta-iterations. Small searches need none of this.

## 1. Size
- Size the search to converge, not to the smallest affordable run. Prefer a stop rule with M as a cap: end after a meta-iteration that fails to improve the best score by more than the tie tolerance and leaves no promising family unexplored, or when the headroom check (`assets/phases/3_iterate.md`, review) leaves little to gain.
- Justify S and I by expected gain against cost. More directions buy breadth; more attempts per direction buy depth along a promising line.
- Choose the execution from the expected work: in-session agents for short fits; detached workers (`long_runs.md`) when fits outlive a session; directions in turn, in one session, only when agents cannot be spawned (record that they shared context).

## 2. Models and effort
Recommend a model and effort for each direction from its task: a stronger model or higher effort where diagnosis is hard, a cheaper model or lower effort where the work is mechanical. Present the model choices as their own item, with estimated usage, rather than inside a general approval, and change models only at meta-iteration boundaries, so that each direction's results and usage can be attributed to one configuration. Where the answer may be published, a model trained later may already know it: say so when proposing one, and record each model's name and, where known, its training cutoff. After each review, compare each direction's usage with what it returned and offer reallocations. Effort mainly changes output tokens.

## 3. Budgets and estimates
- Distinguish what the harness enforces (a cap it refuses to exceed) from estimates. A usage allowance without a readable meter is controlled only through the work queued, and remains an estimate, since retries and resumptions draw more.
- Estimate usage as calls × typical context per attempt, times attempts, plus orchestration (often the largest term, as its own context grows during the run). Say whether an estimate counts cached input. Never convert tokens into money or a share of an allowance without the user's prices or readings.
- Wall time from the actual schedule (limited capacity runs in waves; queueing and reviews add up). Compute ≈ fits × cost per fit.
- Update the estimates after the first meta-iteration from measured usage.

## 4. Re-plan at boundaries
- Adjust directions, seeds, S, I and allocations from the results and measured costs.
- Retire a direction when the evidence contradicts its premise, not after every null round; keep a bounded share for distinct, untested hypotheses.
- Merge lineages that have converged or become compatible; keep them separate where diversity is informative.
- Diagnose wasted fits before changing allocations, and persistent failures of a requirement before proposing more search, a changed requirement or no eligible result.
- Report the next plan, its cost and the reasons, and ask the user about anything outside what they delegated.
