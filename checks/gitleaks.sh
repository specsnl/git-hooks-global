#!/bin/sh
# pre-commit check: scans the staged changes for secrets with gitleaks. The
# repository's own .gitleaks.toml and .gitleaksignore apply. Without gitleaks it
# warns and lets the commit through.

# GUI git clients often start without the shell's PATH.
PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
export PATH

gitleaks=${GITLEAKS:-gitleaks}

if ! command -v "$gitleaks" >/dev/null 2>&1; then
    echo "gitleaks: not found, secret scan skipped (brew install gitleaks)" >&2
    exit 0
fi

cd "$(git rev-parse --show-toplevel)" || exit 1

if ! "$gitleaks" git --pre-commit --staged --redact --no-banner --verbose; then
    {
        echo
        echo "gitleaks: possible secret in the staged changes. Move it to a secret store"
        echo "(e.g. 1Password), or allowlist a false positive with a gitleaks:allow comment,"
        echo ".gitleaksignore or .gitleaks.toml. Skip the check once: git commit --no-verify"
        echo "(global hook: $0)"
    } >&2
    exit 1
fi
