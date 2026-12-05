# Checks menu

Read when a wrong result would cost more than extra rigour. Choose each check by the cost of a wrong result against the cost of the check, record what you adopted in `CONTEXT.md`, and record an omission only where it limits a claim. Provenance machinery scales with the stakes and the cost of rerunning; it never substitutes for search breadth. Uncertainty on metrics, optimizer noise and trivial baselines are covered in `TIPS.md`; this menu adds to them.

## Setup
- **Decision rule read back** on a known reference before the search; a later change of the rule is a new protocol version, with earlier candidates rescored.
- **Data provenance:** what each inherited parameter or preprocessing statistic was fitted on; anything fitted on validation or test data makes those scores partly in-sample.
- **Shared versus group-specific parameters** for grouped data: what is shared, what is refitted per group, what the final check freezes.
- **Score noise:** measure it as in `TIPS.md` (for time series, over a rolling origin), and set tie tolerances against it before the search.
- **Generated targets:** check inputs, units and conventions on reference cases; distinguish numerical error, disagreement between reference models, observation noise and residuals of fixed components. Do not search where the target is less certain than the residual being chased.
- **Independent review of the setup** before expensive data generation or a large search.

## Baseline
- **Evaluator tests:** known passes and failures, finite values, named populations and denominators; one implementation of the score and of each requirement, used for references and candidates alike.
- **Where the baseline fails:** residuals by region, group, limit or regime, and the error share of fixed components. Test fixed components on their own, since learned parts can compensate for their errors.
- **Loss shares:** which rows dominate the objective, and whether a subsample objective transfers to the full data.
- **Constraints analytically** (singular arguments, bounds) where sampling can miss them; a constant penalty for infeasible candidates creates plateaus where optimizers stop and report success.
- **References:** besides the trivial baselines of `TIPS.md`, a strong alternative from another model family, on the same domain and target, reproduced at its declared settings.

## Iterate
- **Screens** (fewer starts, a data subset, one component) go through the shared evaluation; refit a small declared sample of rejected candidates to check for false eliminations.
- **Components:** fit new parts on their own targets first, then jointly. Before importing another agent's component, check its inputs, units and null cases against the shared evaluator.
- **Requirements as well as the score:** a candidate failing a hard requirement cannot become the incumbent; keep it only as a labelled exploratory alternative. Carry runtime or size ceilings into every direction.
- **Runtime measurements:** fixed hardware, workload and warm or cold state; repeats and spread; interleave comparisons with the reference.
- **Cross-validation warm starts:** start each fold's fit only from parameters fitted without that fold.
- **Fixed components' assumptions:** when candidates leave a class that a fixed component assumes (locality, smoothness, sign), check that the assumption still holds before scoring them.
- **Conditioning:** parameterise new terms so their coefficients are of order one on the training data, so bounds, starts and step sizes mean the same across candidates.
- **Identifiability:** flag parameters at bounds, running away or trading off; report them for finalists.
- **Structure or flexibility:** compare a gain with the gain from recalibrating the parent alone and with its uncertainty; label convergence, recalibration and execution gains as such, not as structural discoveries.
- **Surroundings:** test every finalist on the agreed surrounding domain and limits; flexible parts can blow up just outside the fitted domain.

## Finalize
- **Stress the claims** with a fresh sample and targeted boundary, endpoint and singularity checks; label sampled accuracy as such.
- **Interpretations are hypotheses** until evidence beyond goodness of fit tests the mechanism.
- **Number audit:** check reported quantities against identified records, units, populations and rounding.
- **Independent audit** for high-stakes results: a fresh agent reimplements the evaluation; reproduce its findings before applying them.
