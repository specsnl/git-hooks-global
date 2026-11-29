#!/bin/sh
# Exercises the check as config-based hooks in throwaway repositories. A
# throwaway global config (GIT_CONFIG_GLOBAL) sets the hooks up, so the real
# global and system config are never read or touched.
set -u

checks_dir=$(cd "$(dirname "$0")/../checks" && pwd -P)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

failures=0

pass() { echo "ok   $1"; }
fail() {
    echo "FAIL $1"
    failures=$((failures + 1))
}

# Config-based hooks need git 2.54 or later.
if ! git --version | awk '{ split($3, v, "."); exit !(v[1] > 2 || (v[1] == 2 && v[2] >= 54)) }'; then
    echo "$(git --version): config-based hooks need git 2.54 or later" >&2
    exit 1
fi

GIT_CONFIG_GLOBAL="$tmp/gitconfig"
GIT_CONFIG_NOSYSTEM=1
export GIT_CONFIG_GLOBAL GIT_CONFIG_NOSYSTEM
git config --global user.name test
git config --global user.email test@example.com
git config --global commit.gpgsign false
git config --global init.defaultBranch main
git config --global hook.no-ai-credit.event commit-msg
git config --global hook.no-ai-credit.command "'$checks_dir/no-ai-credit.sh'"

new_repo() {
    repo="$tmp/$1"
    git init -q "$repo"
}

# commit REPO MESSAGE [ARGS...] makes a commit and returns git's exit status.
# Its stderr ends up in $tmp/stderr.
commit() {
    c_repo=$1
    c_message=$2
    shift 2
    date +%s >>"$c_repo/file"
    git -C "$c_repo" add file
    git -C "$c_repo" commit -q -m "$c_message" "$@" >/dev/null 2>"$tmp/stderr"
}

# local_hook REPO DIR NAME writes a hook to DIR that records each run in $tmp/ran.
local_hook() {
    mkdir -p "$2"
    printf '#!/bin/sh\necho "%s-ran" >>"%s/ran"\n' "$3" "$tmp" >"$2/$3"
    chmod +x "$2/$3"
}

## no-ai-credit

new_repo attribution
r="$tmp/attribution"

for message in \
    "$(printf 'Fix it\n\nCo-Authored-By: Claude <noreply@anthropic.com>')" \
    "$(printf 'Fix it\n\nco-authored-by: Claude Opus 4 <x@example.com>')" \
    "$(printf 'Fix it\n\nCo-Authored-By: Someone <noreply@anthropic.com>')" \
    "$(printf 'Fix it\n\n🤖 Generated with [Claude Code](https://claude.com/claude-code)')"; do
    if commit "$r" "$message"; then
        fail "rejects: $(echo "$message" | tail -1)"
    else
        pass "rejects: $(echo "$message" | tail -1)"
    fi
done

for message in \
    "Fix the parser" \
    "$(printf 'Fix it\n\nCo-Authored-By: Jane <jane@example.com>')" \
    "Mention Claude Shannon in the docs"; do
    if commit "$r" "$message"; then
        pass "accepts: $(echo "$message" | tail -1)"
    else
        fail "accepts: $(echo "$message" | tail -1)"
    fi
done

if commit "$r" "$(printf 'Fix it\n\nCo-Authored-By: Claude <noreply@anthropic.com>')" --no-verify; then
    pass "--no-verify bypasses the check"
else
    fail "--no-verify bypasses the check"
fi

git -C "$r" config hook.no-ai-credit.enabled false
if commit "$r" "$(printf 'Fix it\n\nCo-Authored-By: Claude <noreply@anthropic.com>')"; then
    pass "hook.no-ai-credit.enabled=false turns the check off"
else
    fail "hook.no-ai-credit.enabled=false turns the check off"
fi

## The repository's own hooks

new_repo local
r="$tmp/local"
local_hook "$r" "$r/.git/hooks" pre-commit
local_hook "$r" "$r/.git/hooks" commit-msg
# shellcheck disable=SC2016 # $1 is for the generated hook, not this script.
printf 'grep -q WIP "$1" && exit 1\nexit 0\n' >>"$r/.git/hooks/commit-msg"

rm -f "$tmp/ran"
if commit "$r" "Fix it" &&
    [ "$(grep -c '^pre-commit-ran$' "$tmp/ran")" -eq 1 ] &&
    [ "$(grep -c '^commit-msg-ran$' "$tmp/ran")" -eq 1 ]; then
    pass "runs the repository's own pre-commit and commit-msg exactly once"
else
    fail "runs the repository's own pre-commit and commit-msg exactly once"
fi

if commit "$r" "WIP"; then
    fail "the repository's own commit-msg can still reject"
else
    pass "the repository's own commit-msg can still reject"
fi

git -C "$r" worktree add -q "$tmp/wt" 2>/dev/null
rm -f "$tmp/ran"
if commit "$tmp/wt" "Fix it in a worktree" && grep -q pre-commit-ran "$tmp/ran"; then
    pass "runs the repository's hooks from a linked worktree"
else
    fail "runs the repository's hooks from a linked worktree"
fi

# A repository with its own core.hooksPath, as husky sets up.
new_repo husky
r="$tmp/husky"
git -C "$r" config core.hooksPath .husky
local_hook "$r" "$r/.husky" commit-msg
rm -f "$tmp/ran"
if commit "$r" "Fix it" && grep -q commit-msg-ran "$tmp/ran"; then
    pass "runs the hooks in a repository's own core.hooksPath"
else
    fail "runs the hooks in a repository's own core.hooksPath"
fi

if commit "$r" "$(printf 'Fix it\n\nCo-Authored-By: Claude <noreply@anthropic.com>')"; then
    fail "checks a repository with its own core.hooksPath"
else
    pass "checks a repository with its own core.hooksPath"
fi

new_repo bare
if commit "$tmp/bare" "Fix it"; then
    pass "succeeds without local hooks"
else
    fail "succeeds without local hooks"
fi

echo
if [ "$failures" -gt 0 ]; then
    echo "$failures failed"
    exit 1
fi

echo "all passed"
