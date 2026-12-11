# Lens: plan

Judge whether the plan will work as written against the real code, not whether it reads well.

Look for:
- **Wrong assumptions**: functions, files, flags, configs or behaviors the plan assumes that don't exist or work differently. Cite the code.
- **Missing steps**: migrations, config/fig toggles, wiring, deploy order, cleanup, docs.
- **Ordering and dependencies**: steps that can't run in the stated order; cross-repo or cross-service sequencing.
- **Backward compatibility**: proto renumber/remove, Cassandra non-additive changes, changed RPC signatures, API contract breaks.
- **Rollout safety**: new behavior behind a toggle that defaults off; rollback path.
- **Reuse**: existing utilities or patterns the plan reinvents.
- **Test strategy**: what proves it works; gaps.
- **Scope**: over-engineering, or pieces that should be split out.

## Report sections
### Risks
- ranked, with the step they affect
### Gaps and wrong assumptions
- step → what's missing / wrong → evidence
### Suggested changes to the plan
- concrete edits, in plan order
### Open questions for the author
