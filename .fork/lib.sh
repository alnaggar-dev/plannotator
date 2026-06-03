#!/usr/bin/env bash
# .fork/lib.sh — shared helpers for the fork-flow scripts (see Fork Maintenance in your CLAUDE.md/AGENTS.md).
#
# This file is SOURCED, never executed. brief.sh, conflict-context.sh, audit.sh
# and verify.sh each `. .fork/lib.sh` (after they cd to the repo root) so the
# registry/merge=ours parsing and path-matching live in ONE place instead of
# being copy-pasted. Change the grammar here and every script follows.
#
# Depends only on git/awk/grep. Must stay bash 3.2 (macOS /bin/bash) safe:
#   - no associative arrays (bash 4+);
#   - keep every `case` INSIDE a function defined here. A `case` literally
#     written inside a $(...) mis-parses on 3.2 (it eats the pattern's ')'),
#     but a function that merely CONTAINS a `case` is safe to CALL inside $(...).
#     That is the whole reason matching is centralized as functions.

# Split a Touches/Symbols field on ';' and ',' ONLY (never whitespace, so a path
# may contain spaces) with globbing disabled (so '*'/'**' reach the caller
# verbatim). Emits one trimmed, non-empty token per line.
split_field() {
  local s="$1" tok glob_off=0
  case "$-" in *f*) glob_off=1 ;; *) set -f ;; esac
  local IFS=';,'
  for tok in $s; do
    tok="${tok#"${tok%%[![:space:]]*}"}"   # trim leading whitespace
    tok="${tok%"${tok##*[![:space:]]}"}"   # trim trailing whitespace
    [ -n "$tok" ] && printf '%s\n' "$tok"
  done
  [ "$glob_off" -eq 0 ] && set +f
}

# name@path -> path (text after the LAST '@'); prints nothing when there is no
# '@'. Uses parameter expansion, not `case`, so it is safe even inline. Always
# returns 0 so `x="$(symbol_path …)"` never trips `set -e` on a token with no '@'.
symbol_path() {
  local s="$1"
  if [ "${s#*@}" != "$s" ]; then printf '%s\n' "${s##*@}"; fi
  return 0
}

# Does anchor PATTERN ($1) match the single FILE ($2)? Literal equality first, so a
# real path that itself contains glob metacharacters (e.g. "app/[id].tsx") still
# matches; otherwise treat PATTERN as a shell glob ("src/icons/*.svg").
glob_match() {
  [ "$2" = "$1" ] && return 0
  # shellcheck disable=SC2254  # $1 is intentionally an unquoted glob pattern
  case "$2" in $1) return 0 ;; esac
  return 1
}

# Does glob PATTERN ($1) match ANY path in the newline-separated LIST ($2)?
glob_match_any() {
  local pattern="$1" f
  while IFS= read -r f; do
    [ -z "$f" ] && continue
    # shellcheck disable=SC2254  # $pattern is intentionally an unquoted glob
    case "$f" in $pattern) return 0 ;; esac
  done <<EOF
$2
EOF
  return 1
}

# Is FILE ($1) covered by ANY registry anchor in the newline-separated LIST ($2)?
# The inverse of glob_match_any: here the LIST holds glob PATTERNS (the registry's
# Touches/Symbols anchors) and FILE is one literal path. Glob matching is not
# symmetric — the pattern carries the '*' — so we test each anchor against the one
# file. A file counts as registered if it equals OR is glob-matched by an anchor,
# so a glob anchor like src/icons/*.svg covers src/icons/a.svg. Shared by audit.sh's
# unregistered scan and the commit-msg reminder so the two can never disagree.
path_registered() {
  local f="$1" reg="$2" p
  while IFS= read -r p; do
    [ -z "$p" ] && continue
    glob_match "$p" "$f" && return 0
  done <<EOF
$reg
EOF
  return 1
}

# Is PATH ($1) part of the fork-flow toolkit itself rather than the project's own
# code? These are excluded from the "unregistered customization" checks (audit.sh's
# scan and the commit-msg reminder). One list, shared by both, so what counts as a
# customization is defined in exactly one place.
toolkit_path() {
  case "$1" in
    .fork/*|.claude/*|.gitattributes|AGENTS.md|CLAUDE.md) return 0 ;;
  esac
  return 1
}

# Parse registry text from STDIN → every anchor path (each Touches token + the path
# part of each Symbols name@path), one per line, de-duplicated. The stdin form lets
# a caller match against the registry as a COMMIT will ship it — e.g. pipe in
# `git show :.fork/CHANGES.md` (the index copy) instead of the working tree, so an
# edited-but-unstaged CHANGES.md can't mask a missing entry (see the commit-msg hook).
#
# ENTRY-AWARE: a Touches/Symbols line counts only INSIDE a "## " entry, exactly like
# verify.sh/brief.sh/conflict-context.sh. Otherwise this stream parser would treat a
# stray field (e.g. one left above the first heading by a bad edit) as registered
# while the gate sees it as belonging to no entry — the two would disagree.
registry_paths_stream() {
  local line tok in_entry=0
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in
      "## "*)       in_entry=1 ;;
      [Tt]ouches:*) if [ "$in_entry" = 1 ]; then split_field "${line#*:}"; fi ;;
      [Ss]ymbols:*) if [ "$in_entry" = 1 ]; then split_field "${line#*:}" | while IFS= read -r tok; do symbol_path "$tok"; done; fi ;;
    esac
  done | awk 'NF && !seen[$0]++'
}

# Validate registry grammar (file $1, default .fork/CHANGES.md). Prints each problem
# to stderr; returns 1 on any HARD error (gate must fail), else 0. It guards ONLY the
# silent-drop traps, deliberately tolerating the rest of the Markdown so a legitimate
# human-written registry is never rejected:
#   HARD ERROR (would silently drop/mis-attribute a Verify):
#     - a malformed level-2 heading "##" with no following space ("##custom: x") —
#       its Verify: would otherwise overwrite the PREVIOUS entry's, dropping it; and
#     - an EMPTY "## " heading (no slug after trimming): check_entry() early-returns
#       on an empty heading, so that entry's Verify would never run.
#   IGNORED (valid Markdown): the "# " title, level-3+ subheadings ("### Notes"),
#   prose, and anything inside a ``` / ~~~ fenced code block (so a documented
#   "Verify: <cmd>" example does not trip the lint).
#   WARNING ONLY (not a gate failure): a Touches/Verify/etc field before the first
#   "## " heading — the entry-aware parser already ignores it, so it cannot drop a
#   check; it is surfaced as a likely-misplaced line, nothing more.
registry_lint() {
  local changes="${1:-.fork/CHANGES.md}" line lineno=0 in_entry=0 in_fence=0 rc=0 slug
  [ -f "$changes" ] || return 0
  while IFS= read -r line || [ -n "$line" ]; do
    lineno=$((lineno+1))
    case "$line" in
      '```'*|'~~~'*) [ "$in_fence" = 0 ] && in_fence=1 || in_fence=0; continue ;;
    esac
    [ "$in_fence" = 1 ] && continue
    case "$line" in
      "## "*)
        slug="${line#\#\# }"
        slug="${slug#"${slug%%[![:space:]]*}"}"   # trim leading whitespace
        slug="${slug%"${slug##*[![:space:]]}"}"   # trim trailing whitespace
        if [ -z "$slug" ]; then
          printf 'ERROR: %s:%d: empty entry heading (need "## <slug>")\n' "$changes" "$lineno" >&2; rc=1
        else in_entry=1; fi ;;
      "###"*|"# "*|"#") : ;;   # level-1 title / level-3+ subheading — valid Markdown
      "##"*)
        printf 'ERROR: %s:%d: malformed entry heading (need "## <slug>"): %s\n' "$changes" "$lineno" "$line" >&2; rc=1 ;;
      [Tt]ouches:*|[Ss]ymbols:*|[Vv]erify:*|[Dd]rift-if:*|[Ss]tatus:*)
        [ "$in_entry" = 0 ] && printf 'warning: %s:%d: "%s" field before any "## " heading — ignored\n' "$changes" "$lineno" "${line%%:*}" >&2 ;;
    esac
  done < "$changes"
  return "$rc"
}

# Every registry anchor path from the file $1 (default .fork/CHANGES.md, the working
# tree). Thin wrapper over registry_paths_stream so file and stdin callers share one
# parser. Prints nothing when the file is absent.
registry_paths() {
  local changes="${1:-.fork/CHANGES.md}"
  [ -f "$changes" ] || return 0
  registry_paths_stream < "$changes"
}

# merge=ours PATTERNS declared in .gitattributes (the path/pattern field of every
# non-comment line that sets merge=ours). We parse the DECLARED pattern — not the
# files that currently resolve to merge=ours — on purpose: the backstop
# (guard_merge_ours) must still flag a pattern whose file was deleted/renamed, which
# a `git check-attr` over tracked files could never report. The path is field 1,
# EXCEPT that git lets a path with spaces be double-quoted ("space name.txt"
# merge=ours); awk's whitespace split would truncate that to `"space`, so unquote it.
# An unclosed quote is malformed: emit the remainder verbatim so guard_merge_ours
# fails loudly on it instead of it silently vanishing. Globs pass through verbatim.
# Prints nothing when there is no .gitattributes.
merge_ours_paths() {
  [ -f .gitattributes ] || return 0
  awk '
    $0 ~ /^[[:space:]]*#/ { next }
    /merge=ours/ {
      line=$0; sub(/^[[:space:]]+/,"",line)
      if (substr(line,1,1)=="\"") {
        rest=substr(line,2); q=index(rest,"\"")
        if (q>0) print substr(rest,1,q-1); else print rest
      } else {
        n=index(line," "); t=index(line,"\t")
        if (t>0 && (t<n || n==0)) n=t
        if (n>0) print substr(line,1,n-1); else print line
      }
    }' .gitattributes
}
