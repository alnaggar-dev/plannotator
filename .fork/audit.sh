#!/usr/bin/env bash
# .fork/audit.sh — periodic fork-health check (see Fork Maintenance in your CLAUDE.md/AGENTS.md).
#
#   ./.fork/audit.sh [upstream-ref]      (default: upstream/main)
#
# A merge-based fork never replays your patches, so nothing naturally tells you a
# customization has gone stale. This surfaces five things and decides nothing:
#   0. fork delta: how many existing upstream files you edit -> conflict surface
#   1. registry anchors (Touches/Symbols paths) that no longer exist -> orphaned
#   2. files your fork's own commits changed that no entry registers  -> unregistered
#   3. each entry's Status: + a DROP CANDIDATES list             -> retirement view
#   4. a range-diff of your commits vs upstream             -> maybe upstreamed already
# Scope: 0 and 4 look at the current cycle (since the merge-base with upstream);
# 2 looks at all commits in HEAD but not in upstream (upstream..HEAD).
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

# Shared parsing/matching helpers (split_field, symbol_path, glob_match,
# registry_paths, …) — one copy for all scripts, see .fork/lib.sh.
# shellcheck source=/dev/null
. .fork/lib.sh

upstream="${1:-upstream/main}"
git rev-parse --verify --quiet "${upstream}^{commit}" >/dev/null \
  || { echo "error: not a commit: $upstream (add the upstream remote and fetch?)" >&2; exit 2; }
base="$(git merge-base HEAD "$upstream")"
changes=".fork/CHANGES.md"

# registry_paths (every Touches token + each Symbols name@path, de-duplicated)
# now lives in .fork/lib.sh; pass it "$changes" so this script has one source of
# truth for the registry path (also consumed by the Status section below).

printf '== fork audit vs %s (merge-base %s) ==\n' "$upstream" "$(git rev-parse --short "$base")"

# 0. fork delta (your conflict surface) ---------------------------------------
# Edits to files that already existed at the merge-base are what CAUSE future
# conflicts; brand-new files you own are nearly free. Watch this number shrink.
printf '\n== fork delta (edits to existing upstream files = your conflict surface) ==\n'
delta="$(git diff --diff-filter=M --shortstat "$base..HEAD" 2>/dev/null || true)"
if [ -n "$delta" ]; then
  printf '  %s\n' "${delta#"${delta%%[![:space:]]*}"}"
else
  printf '  (no modified upstream files — all your changes are additions; lowest-conflict footprint)\n'
fi

# 1. orphaned anchors ---------------------------------------------------------
printf '\n== orphaned anchors (registry path no longer tracked) ==\n'
orphan=0
while IFS= read -r p; do
  [ -z "$p" ] && continue
  git ls-files --error-unmatch -- "$p" >/dev/null 2>&1 \
    || { printf '  MISSING: %s\n' "$p"; orphan=1; }
done < <(registry_paths "$changes")
[ "$orphan" -eq 0 ] && printf '  (all anchors still present)\n'

# 2. unregistered changes -----------------------------------------------------
# Files changed by commits in "$upstream..HEAD" — everything reachable from your
# HEAD but not from upstream, i.e. your fork's own work. Full reachability (NOT
# --first-parent) means a customization committed on a feature branch and merged in
# is still seen; --no-merges drops the merge commits, which would otherwise pull in
# upstream's own files. No longer relies on the `custom:` subject prefix, so a change
# committed without it is still surfaced; the commit-msg hook stays as a reminder.
printf '\n== files your fork changed but NOT in any Touches/Symbols (registry gaps) ==\n'
reg="$(registry_paths "$changes")"
# A changed file is "registered" if any Touches/Symbols anchor matches it
# (glob-aware) and not a kit file. Both checks live in lib.sh (path_registered,
# toolkit_path) so this scan and the commit-msg reminder match identically.
unreg=0
while IFS= read -r f; do
  [ -z "$f" ] && continue
  toolkit_path "$f" && continue
  path_registered "$f" "$reg" && continue
  printf '  UNREGISTERED: %s\n' "$f"; unreg=1
done < <(git log --no-merges --name-only --format='' "$upstream..HEAD" | awk 'NF && !seen[$0]++')
[ "$unreg" -eq 0 ] && printf '  (every changed file is registered)\n'
[ "$unreg" -ne 0 ] && printf '  -> register these with the fork-change skill (backfill), or delete them\n'

# 3. status + drop candidates -------------------------------------------------
printf '\n== customization status (retire superseded / upstreamed ones) ==\n'
drops=""
emit_status() {  # reads $sheading/$sstatus; prints status line; appends to $drops
  local norm
  [ -z "$sheading" ] && return 0
  printf '  [%s] %s\n' "${sstatus:-carry?}" "$sheading"; sany=1
  # Match WHOLE status tokens, not substrings: a glob like *upstreamed* wrongly
  # caught "not-upstreamed" / "to-be-upstreamed" (the OPPOSITE of a drop). Normalize
  # in awk (no `tr` — keeps the git/awk/grep-only invariant): lower-case, collapse
  # every run of non-alphanumeric/non-hyphen to one space (so "upstreamed." and
  # "superseded, see #123" still tokenize), keep hyphens so "proposed-upstream" stays
  # one token, and pad with spaces so each pattern matches a complete token.
  norm="$(printf '%s' "$sstatus" | awk '{s=tolower($0); gsub(/[^a-z0-9-]+/," ",s); print " " s " "}')"
  case "$norm" in
    *" superseded "*|*" upstreamed "*|*" proposed-upstream "*|*" applied-upstream "*)
      drops="${drops:+$drops
}$sheading" ;;
  esac
}
if [ ! -f "$changes" ]; then
  printf '  (no %s)\n' "$changes"
else
  sheading=""; sstatus=""; sany=0
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in
      "## "*)      emit_status; sheading="${line#"## "}"; sstatus="" ;;
      [Ss]tatus:*) sstatus="${line#*:}"; sstatus="${sstatus# }" ;;
    esac
  done < "$changes"
  emit_status
  [ "$sany" -eq 0 ] && printf '  (no entries)\n'
fi
if [ -n "$drops" ]; then
  printf '\n== DROP CANDIDATES (Status says on the way out — delete to shrink the fork) ==\n'
  printf '%s\n' "$drops" | while IFS= read -r d; do [ -n "$d" ] && printf '  DROP: %s\n' "$d"; done
fi

# 4. maybe upstreamed ---------------------------------------------------------
printf '\n== range-diff: your commits vs upstream (look for features upstream now ships) ==\n'
git range-diff "$base..$upstream" "$base..HEAD" 2>/dev/null || printf '  (range-diff unavailable)\n'

exit 0
