# Deep Shelter contributor instructions

- Read `docs/ARCHITECTURE.md`, `docs/MILESTONE_PLAN.md` and the current milestone report before changing scope. Complete one milestone at a time; do not start the next without the user's instruction.
- Use the pinned Godot version in `.godot-version`, typed GDScript and data-authored tuning. Preserve the training and stress fixtures when changing the pantry.
- Run `tools/check.sh` after meaningful changes. Run `tools/check_failure_paths.sh` when changing the harness or preparing a milestone handoff. Graphics/performance claims require graphics-backed evidence; headless checks cannot prove them.
- The user requests commits after completed work. Make focused local commits after verification, including current documentation and necessary generated/import metadata. Do not leave completed work uncommitted. Push when requested; never force-push or rewrite shared history implicitly.
- Exclude engine caches, downloaded tools, uploaded personal files and temporary artifacts. Keep selected reproducible evidence under `docs/verification/` and `docs/screens/`.
- State unresolved acceptance gates honestly, especially physical Deck/GPU/controller measurements. Preserve earlier milestone limitations until new evidence closes them.
