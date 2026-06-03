---
name: fork-change
description: Make a personal fork customization safely and document it — or backfill .fork/CHANGES.md for changes you already made without it.
---

You are working on a personal fork. Follow the Fork Maintenance section of your agent memory (CLAUDE.md or AGENTS.md).

Before touching code: read .fork/CHANGES.md. Never edit on upstream/main.

Rules:
- Pick the lowest-risk integration point that works: extension point, then net-new file, then small in-place edit, then merge=ours as last resort.
- Make the smallest reasonable change.
- In the commit that lands on custom/main, add or update one .fork/CHANGES.md entry with Reason, Touches, and Verify. Start the entry with a `## <slug>` heading (exactly two `#` and a space, non-empty slug): verify.sh lints the registry and FAILS the gate on a malformed/empty entry heading so a typo can't silently drop the next entry's Verify.
- For risky code changes, also add Symbols and Drift-if. Derive Symbols with LSP references from what the code actually uses.
- ./.fork/verify.sh runs the Verify of EVERY entry with stdin closed (</dev/null, so a cat/grep/read-style Verify can't swallow the rest of the registry): anything not marked "manual:" is run as a command (non-zero fails the gate); a human check must be written as "manual: <what to look at>" so it is listed instead of run (an unmarked prose Verify will run and fail). When an entry has a Drift-if, its Verify MUST be a runnable command (an automated test) — that is your tripwire for a no-conflict upstream break; a manual or missing Verify there is a hard error. In AI-driven forks, prefer a runnable Verify even for visible changes, so the gate can prove the customization survived without a human looking.
- PROVE THE TRIPWIRE. A Verify you have never watched FAIL is not protection. After writing it, make the Drift-if condition true once (stub the upstream symbol to its broken shape, e.g. have it return the renamed field), run the Verify, confirm it FAILS, then revert. Assert the actual value/shape the Drift-if names — not a surface string that survives the break. Example: assert the orientation equals "vertical"/"horizontal", not merely that the label startsWith "Layout: " (that passes even when the value becomes undefined).
- Write a test when breakage would be silent and hard to notice. A manual check is fine for visible UI or asset changes.
- Use the custom: prefix for the final registered commit (a commit-msg hook warns if the commit forgets .fork/CHANGES.md — it warns even without the prefix, when a commit changes a registrable file but does not update the registry, which is your cue to backfill).

Backfill (you already made the changes and skipped this skill — register them from the diff; do NOT hand-write blind and do NOT mechanically scrape file names into entries):
- Find the gap: for committed work run ./.fork/audit.sh and take its UNREGISTERED list; for uncommitted work use git diff, git diff --staged, and git status.
- READ each change before writing anything: git diff "$(git merge-base HEAD <upstream-ref>)"..HEAD -- <file> for committed work (<upstream-ref> is your upstream branch, default upstream/main), or git diff -- <file> for uncommitted. Group related files into ONE customization (one entry per feature, never per file).
- Author each entry to the SAME bar as a fresh change — the Reason/Touches/Verify/Symbols/Drift-if rules above apply unchanged. The only thing different about backfill: you derive Reason from the diff, not from memory. If the diff does not tell you why a change exists, say so and ask — describe what you actually built; do not invent intent.
- Re-run ./.fork/audit.sh and ./.fork/verify.sh: the registry is now accurate and every entry (the new ones included) passes. A clean audit is the side effect of a truthful entry, never the goal — a rubber-stamped Verify (prose, or manual: slapped on silent breakage) weakens the gate for every future merge.

Run ./.fork/verify.sh and report what changed, why, files touched, checks run, and any risks.
