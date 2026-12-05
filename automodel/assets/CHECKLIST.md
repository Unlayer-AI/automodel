# Checklist for automodel

Progress tracker — copy to project root and update as you complete each step. Tick an item marked "with user" only after the user has answered or has delegated that choice in writing (record it as delegated); otherwise record your proposal and ask.

## Phase 1 — Setup
- [ ] Goal, data, metrics, and optimization routine reviewed with user
- [ ] Selection score agreed with user; splits created accordingly
- [ ] `CONTEXT.md` created; suggest compacting if this phase left bulky output

## Phase 2 — Baseline Model
- [ ] Mock model implemented (an inherited model refitted first); end-to-end pipeline verified by a sub-agent
- [ ] `CONTEXT.md` updated with baseline metrics; suggest compacting if this phase left bulky output

## Phase 3 — Iterate
- [ ] M, S, I chosen with user
- [ ] Meta-iteration 1 complete; shortlist refitted, compatible components recombined; `CONTEXT.md` updated; suggest compacting if this phase left bulky output
- [ ] *(repeat for each subsequent meta-iteration)*
- [ ] Headroom checked where feasible; progress reviewed with user; `CONTEXT.md` updated with best model pointer; suggest compacting if this phase left bulky output

## Phase 4 — Finalize
- [ ] Final model(s), baseline, delivery rule and claim rule (margin above the check's noise) recorded before the check
- [ ] Best model and baseline evaluated in the external check agreed in Phase 1
- [ ] Delivered structure refitted on all data (unless the user wants the checked parameters)
- [ ] Final decision, test metrics, and limitations recorded in `CONTEXT.md`
