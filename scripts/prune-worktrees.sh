#!/usr/bin/env bash
# Safe prune for DSH-managed worktrees. A checkout is removed only when it is
# inside the managed worktree root, clean, attached to a local branch that is
# merged into the base ref, not locked, and not the working directory of any
# process. Branches are never deleted.
#
# Usage:
#   scripts/prune-worktrees.sh [--apply] [repo] [worktree-root] [base-ref]
# Defaults:
#   repo=/home/sk/mde-open  root=/home/sk/mde-open-wt  base=origin/main
# Without --apply it only reports what it would remove.
set -euo pipefail

apply=false
args=()
for arg in "$@"; do
  case "$arg" in
    --apply) apply=true ;;
    -h|--help)
      sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *) args+=("$arg") ;;
  esac
done

repo=${args[0]:-/home/sk/mde-open}
root=${args[1]:-/home/sk/mde-open-wt}
base=${args[2]:-origin/main}
root=${root%/}

[ -d "$repo" ] || { echo "not a repository: $repo" >&2; exit 2; }
[ -d "$root" ] || { echo "worktree root missing: $root" >&2; exit 2; }
git -C "$repo" rev-parse --git-dir >/dev/null 2>&1 || { echo "not a git repository: $repo" >&2; exit 2; }
git -C "$repo" fetch origin --quiet 2>/dev/null || true
base_commit=$(git -C "$repo" rev-parse --verify "$base") || { echo "unknown base ref: $base" >&2; exit 2; }

records=()
path='' branch='' detached=false locked=false
flush() {
  if [ -n "$path" ]; then
    records+=("$path|${branch:-}|$detached|$locked")
  fi
}
while IFS= read -r line; do
  case "$line" in
    'worktree '*) flush; path=${line#worktree }; branch=''; detached=false; locked=false ;;
    'branch refs/heads/'*) branch=${line#branch refs/heads/} ;;
    'detached') detached=true ;;
    'locked'*) locked=true ;;
  esac
done < <(git -C "$repo" worktree list --porcelain)
flush

removed=0 kept=0 candidates=0
for record in "${records[@]}"; do
  IFS='|' read -r path branch detached locked <<<"$record"
  case "$path" in
    "$repo") continue ;;
    "$root"/*) ;;
    *) continue ;;
  esac
  name=${path#"$root"/}
  if [ "$locked" = true ]; then echo "keep  $name (locked)"; kept=$((kept+1)); continue; fi
  if [ "$detached" = true ] || [ -z "$branch" ]; then echo "keep  $name (detached)"; kept=$((kept+1)); continue; fi
  if [ -n "$(git -C "$path" status --porcelain 2>/dev/null)" ]; then echo "keep  $name (dirty or untracked)"; kept=$((kept+1)); continue; fi
  active=false
  for cwd in /proc/[0-9]*/cwd; do
    target=$(readlink "$cwd" 2>/dev/null || true)
    case "$target" in "$path"|"$path"/*) active=true; break ;; esac
  done
  if [ "$active" = true ]; then echo "keep  $name (active process)"; kept=$((kept+1)); continue; fi
  if ! git -C "$repo" merge-base --is-ancestor "$branch" "$base_commit" 2>/dev/null; then
    echo "keep  $name (branch $branch is not merged into $base)"; kept=$((kept+1)); continue
  fi
  candidates=$((candidates+1))
  if [ "$apply" = true ]; then
    if git -C "$repo" worktree remove "$path"; then echo "remove $name"; removed=$((removed+1));
    else echo "keep  $name (git refused removal)"; kept=$((kept+1)); fi
  else
    echo "would remove $name"
  fi
done

echo "---"
echo "candidates=$candidates removed=$removed kept=$kept apply=$apply"
