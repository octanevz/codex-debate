#!/usr/bin/env bash
# Git for a worktree that holds a commit nobody has reviewed yet: without the
# programs that Git would run for it outside every sandbox. A repository can keep
# its hooks in a tracked folder, and a filter or a file system monitor in the
# user's configuration can have a relative path; Git would then run the copy of
# the commit, also at a later `status`.
# Usage: review-git.sh [-C <folder>] <command> [argument]...   as with git
# Files that a filter fills in, such as those of Git LFS, stay as committed.
set -u
# Without empty and relative entries, which find programs in the current folder.
clean=""
rest="${PATH:-}:"
while [ -n "$rest" ]; do
    case "$rest" in /*) clean="$clean${clean:+:}${rest%%:*}" ;; esac
    rest="${rest#*:}"
done
PATH="${clean:-/usr/bin:/bin}"
export PATH GIT_NO_REPLACE_OBJECTS=1 GIT_GRAFT_FILE=''

at=()
if [ "${1:-}" = -C ] && [ $# -ge 2 ]; then
    at=(-C "$2")
    shift 2
fi
[ $# -gt 0 ] || {
    echo "usage: review-git.sh [-C <folder>] <command> [argument]..." >&2
    exit 2
}
off=(-c core.hooksPath=/dev/null -c core.fsmonitor=false)
while IFS= read -r -d '' key; do
    name="${key%.*}"
    case "$name" in
        *=*) # -c would end the name there
            echo "review-git.sh: this filter cannot be switched off: $name" >&2
            exit 2
            ;;
    esac
    off+=(-c "$name.smudge=" -c "$name.clean=" -c "$name.process=" -c "$name.required=false")
done < <(git ${at[@]+"${at[@]}"} config --null --name-only --get-regexp '^filter\.' 2> /dev/null)
exec git ${at[@]+"${at[@]}"} "${off[@]}" "$@"
