# Upstream Merge Journal

Short memory for the next merge — not a diary. One entry per upstream merge, newest first. See your agent memory (`CLAUDE.md` or `AGENTS.md`), Fork Maintenance section, for the format.

Each entry records: conflicts and how they were resolved, `rerere` replays checked, drift-check verdicts (`Symbols`/`Drift-if`), `merge=ours` decisions, the `verify.sh` result, and any `audit.sh` follow-ups (customizations retired or flagged).

<!-- Example:
## 2026-05-29 — upstream abc1234..def5678

Conflicts: RichInput.tsx (useLayout -> useDisplayMode), re-applied horizontal layout
rerere: package.json replay checked, still correct
Drift-check: useDisplayMode orientation kept -> safe
merge=ours: logo.svg upstream changed its logo only, kept custom logo
Audit: input-mode customization superseded by an upstream setting -> removed
Verify: ./.fork/verify.sh passed (incl. every entry's Verify)
-->

---

_No upstream merges yet._
