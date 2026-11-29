# git-hooks-global

A check for every repository on a machine, set up as global [config-based git hooks][git-hook] (git 2.54 or
later).

## Check

- **`no-ai-credit`** (`commit-msg`, [`checks/no-ai-credit.sh`](checks/no-ai-credit.sh)) rejects a commit
  message that credits an AI assistant: a `Co-Authored-By:` line naming Claude or Anthropic, any
  `noreply@anthropic.com` address, or a "Generated with … Claude" line. Comment lines and the diff
  `git commit -v` appends are ignored.

`git commit --no-verify` skips it. Git runs the configured hooks first and then a repository's own hook from
`.git/hooks` or its own `core.hooksPath` (husky, lefthook), so those keep working and get this check too.
`git hook list commit-msg --show-scope` shows what runs.

### Per repository

Turn the check off: `git config hook.no-ai-credit.enabled false`.

## Install

```shell
task install     # set hook.no-ai-credit globally, pointing at this checkout
task uninstall   # remove it from the global config
```

Keep the checkout: the hook runs the script in it.

## Use with chezmoi

Pin a release, so an update is a deliberate tag bump. In `.chezmoiexternal.toml`:

```toml
[".local/share/git-hooks-global"]
    type = "archive"
    url = "https://github.com/specsnl/git-hooks-global/archive/refs/tags/v2.0.0.tar.gz"
    exact = true
    stripComponents = 1
```

In `dot_gitconfig.tmpl`:

```ini
[hook "no-ai-credit"]
    event = commit-msg
    command = sh {{ .chezmoi.homeDir }}/.local/share/git-hooks-global/checks/no-ai-credit.sh
```

## Upgrading from v1

v1 set the global `core.hooksPath` to this checkout's `hooks/`, which v2 removes. Once the checkout has no
`hooks/`, git runs no hooks at all, not even a repository's own, until `core.hooksPath` is gone.

1. Find it: `git config --show-origin --get-all core.hooksPath`.
2. Remove it **before** you pull v2: `git config --global --unset core.hooksPath` (or edit the file shown).
3. `git pull`, then `task install`, or set the hooks up with chezmoi as above.
4. Check: `git config --get-all core.hooksPath` prints nothing, and `git hook list commit-msg --show-scope`
   shows `global no-ai-credit`.

## Test

```shell
task test
```

The tests set the hooks up in a throwaway global config (`GIT_CONFIG_GLOBAL`) and use throwaway repositories;
the real global config is never read or touched. They need git 2.54+.

[git-hook]: https://git-scm.com/docs/git-hook
