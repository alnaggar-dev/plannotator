---
name: upstream-update
description: Update custom/main from upstream while preserving fork changes.
---

You are working on a personal fork. Follow the Fork Maintenance section of your agent memory (CLAUDE.md or AGENTS.md), Updating from upstream.

Refuse to start if the working tree is dirty.

Steps:
- Switch to custom/main, pull with --ff-only, fetch upstream, and create update/upstream-YYYYMMDD-HHMM.
- Inspect incoming commits and files before merging. Run ./.fork/brief.sh and compare touched files with .fork/CHANGES.md. brief.sh is rename-, delete-, and glob-aware: a moved file shows as "-> RENAMED upstream to <new path>", a removed one as "-> DELETED upstream (find its new home)", and a glob anchor like src/icons/*.svg matches incoming files.
- Merge with --no-ff --no-commit.
- Resolve manifests first, important source files next, lockfiles last. Regenerate lockfiles instead of hand-merging them. (If mergiraf is enabled, noise conflicts are already cleared — resolve what remains.)
- For important conflicts, run ./.fork/conflict-context.sh <file> before resolving.
- For conflicts in files named by .fork/CHANGES.md, re-apply the customization onto upstream's new code. Do not silently take upstream and drop the custom behavior.
- Check rerere replays for important files.
- Drift-check every touched entry with Symbols and Drift-if. Use LSP definition or hover when the symbol moved or the file is large. Record a short verdict per symbol.
- Run ./.fork/audit.sh to surface customizations upstream may have absorbed (mark Status: superseded and retire them) and registry anchors that no longer exist. It also prints the fork delta (your conflict surface) and a DROP CANDIDATES list from Status; delete those to shrink the fork. It also flags files your fork changed but never registered — backfill them with the fork-change skill, or delete them.
- On a big catch-up merge (upstream far ahead), consider `git imerge` to break one huge merge into small, bisected, individually-recoverable conflicts instead of one wall of markers. Then split drift checks across subagents: one active risky entry per subagent, no project-wide verification inside subagents.
- Audit every merge=ours path by diffing upstream's changes over the merge range.
- Update .fork/CHANGES.md in the open merge if touched files, Symbols, Drift-if, or verification commands changed.
- Run ./.fork/verify.sh --fast while resolving; use ./.fork/verify.sh --registry to confirm your customizations survived even before the merged build is green; run full ./.fork/verify.sh before committing. The full run also executes EVERY entry's Verify, so a customization broken — or silently dropped during resolution — by a no-conflict merge still fails the gate. verify.sh lints .fork/CHANGES.md before running anything and FAILS the gate on a malformed entry heading (a `## ` typo'd to `##slug`, or an empty `## `); if that fires mid-merge, fix the heading rather than bypassing. Each non-manual Verify runs with stdin closed, so it cannot consume the rest of the registry. The pre-commit/pre-merge-commit hooks run verify.sh --registry and block the merge commit if it fails (bypass: git commit --no-verify).
- Write .fork/MERGES.md with conflicts, rerere verdicts, drift-check verdicts, merge=ours decisions, audit follow-ups, and verification result.
- Commit, fast-forward custom/main to the update branch, and push.

Report commits integrated, conflicts resolved, rerere verdicts, drift-check verdicts, audit findings, merge=ours decisions, lockfiles regenerated, CHANGES.md updates, MERGES.md entry, and verification results.
