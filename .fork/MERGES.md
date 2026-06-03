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

## 2026-06-04 — upstream a6fb2f54..b2b8ce80

Range: 7 commits, plannotator 0.19.26 -> 0.19.27 (merge-base a6fb2f54).
Conflicts: none — `.gitignore` and `AGENTS.md` auto-merged cleanly (3-way, no markers); opened both and verified the union. `.gitignore` keeps fork's `.claude/*` + `!.claude/skills` AND upstream's `/meta/` + `/.pi/`. `AGENTS.md` keeps upstream's new `PLANNOTATOR_GLIMPSE` env-var rows AND the appended `# Fork Maintenance` section verbatim. `bun.lock` + `package.json` taken from upstream; `bun install` synced 3 workspace version self-refs to 0.19.27.
rerere: no replays (no conflicts recorded).
Drift-check: N/A — `.fork/CHANGES.md` registry is empty (no Symbols/Drift-if entries).
merge=ours: none active (only commented examples in `.gitattributes`; brief.sh reported no merge=ours paths changed upstream).
Audit: `./.fork/audit.sh` clean — fork delta = 2 files (.gitignore, AGENTS.md = bootstrap surface), no orphaned anchors, no superseded entries. Flags `.gitignore` UNREGISTERED — pre-existing fork-flow bootstrap edit, not new from this merge; intentional, left as-is.
Verify: `./.fork/verify.sh --registry` OK (empty registry). Bun gate (authoritative — verify.sh full NOT used because its stack auto-detection predates Bun): `bun install` OK, `bun run typecheck` OK (pinned tsc 5.8.3 on PATH — root script's bare `tsc` isn't exposed by bun's isolated linker), `bun test` 1233 pass / 1 skip / 0 fail, `bun run build` OK.
