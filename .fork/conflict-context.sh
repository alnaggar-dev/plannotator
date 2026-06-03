#!/usr/bin/env bash
# .fork/conflict-context.sh — everything needed to resolve one conflict by hand
# (see Fork Maintenance in your CLAUDE.md/AGENTS.md).
#
#   ./.fork/conflict-context.sh <file>
#
# Shows the conflict hunks, why the file changed on BOTH sides (git log --merge -p
# shows your custom commits and upstream's), and the matching .fork/CHANGES.md
# entries + their Verify: commands.
# It makes no decisions; it gathers context.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

# Shared parsing/matching helpers (split_field, symbol_path, glob_match, …) —
# one copy for all scripts, see .fork/lib.sh.
# shellcheck source=/dev/null
. .fork/lib.sh

[ "$#" -eq 1 ] || { echo "usage: ./.fork/conflict-context.sh <file>" >&2; exit 2; }
file="$1"

# --- conflict hunks ----------------------------------------------------------
printf '== conflict hunks: %s ==\n' "$file"
if [ ! -f "$file" ]; then
  printf '(file does not exist in the working tree)\n'
elif grep -q '^<<<<<<<' -- "$file"; then
  awk '
    /^<<<<<<</ {inc=1}
    inc {printf "%6d  %s\n", NR, $0}
    /^>>>>>>>/ {inc=0}
  ' "$file"
else
  printf '(no conflict markers in this file)\n'
fi

# --- upstream intent ---------------------------------------------------------
printf '\n== why this file changed (both sides; git log --merge -p) ==\n'
if git rev-parse --quiet --verify MERGE_HEAD >/dev/null 2>&1; then
  git log --merge -p -- "$file" || true
else
  printf '(not in a merge; run this during a paused merge to see upstream intent)\n'
fi

# --- matching CHANGES.md entries ---------------------------------------------
printf '\n== matching CHANGES.md entries ==\n'
changes=".fork/CHANGES.md"
heading=""; touches=""; symbols=""; verify=""; any=0
print_entry() {
  [ -z "$heading" ] && return 0
  hit=0
  # Glob-aware so a "src/icons/*.svg" anchor matches the file being resolved,
  # consistent with brief.sh/audit.sh/verify.sh.
  while IFS= read -r tok; do glob_match "$tok" "$file" && hit=1; done < <(split_field "$touches")
  while IFS= read -r tok; do
    sp="$(symbol_path "$tok")"
    [ -n "$sp" ] && glob_match "$sp" "$file" && hit=1
  done < <(split_field "$symbols")
  if [ "$hit" -eq 1 ]; then
    any=1
    printf '\n* %s\n' "$heading"
    [ -n "$touches" ] && printf '    touches:%s\n' "$touches"
    [ -n "$symbols" ] && printf '    symbols:%s\n' "$symbols"
    [ -n "$verify" ]  && printf '    verify:%s\n' "$verify"
  fi
  heading=""; touches=""; symbols=""; verify=""
}
if [ ! -f "$changes" ]; then
  printf '(no %s)\n' "$changes"
else
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in
      "## "*)        print_entry; heading="${line#"## "}" ;;
      # Only capture fields once a heading is open, so a stray field before the first
      # "## " heading is ignored rather than attached to the first entry.
      [Tt]ouches:*)  [ -n "$heading" ] && touches="${line#*:}" ;;
      [Ss]ymbols:*)  [ -n "$heading" ] && symbols="${line#*:}" ;;
      [Vv]erify:*)   [ -n "$heading" ] && verify="${line#*:}" ;;
    esac
  done < "$changes"
  print_entry
  [ "$any" -eq 0 ] && printf '(no entries reference %s)\n' "$file"
fi

exit 0
