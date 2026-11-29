# git-hooks-global

Checks set up as global config-based git hooks (`hook.<name>.command` / `hook.<name>.event`, git 2.54+) for
every repository on a machine. What the checks do and how to install them is in the [README](README.md).

## Commands

**Every command runs through [Task](https://taskfile.dev).** shellcheck and markdownlint run in Docker with the
versions pinned in the Taskfiles, which are the versions CI runs.

| Command          | What it does                                                         |
|------------------|----------------------------------------------------------------------|
| `task checkall`  | Every check CI runs: shellcheck, the tests, markdownlint             |
| `task lint`      | shellcheck over the checks and tests                                 |
| `task test`      | The tests (`tests/run.sh`), in throwaway repositories                |
| `task md:check`  | markdownlint over every Markdown file                                |
| `task md:fix`    | Align Markdown tables, then apply autofixable rules                  |
| `task install`   | Set `hook.no-ai-credit` and `hook.gitleaks` in the global git config |
| `task uninstall` | Remove both from the global git config                               |

Run `task checkall` before pushing; it mirrors CI. The tests need gitleaks installed.

## Conventions

- **The checks are POSIX `sh`.** They run on macOS (BSD userland) and Linux (GNU), and CI tests both; avoid
  bashisms and GNU-only flags.
- **A check is one script in `checks/`, set up as a config-based hook.** It only checks: git runs a
  repository's own hook itself, so a check never calls it. A new check needs an entry in `task install` and
  `task uninstall`, the README (including the chezmoi snippet), `SHELL_FILES` in `Taskfile.dist.yml` and the
  shellcheck step in `.github/workflows/ci.yml`.
- **The tests never touch the real git config.** They set the hooks up in a throwaway `GIT_CONFIG_GLOBAL`.
- **No literal secrets, not even in tests.** Build fake tokens at runtime, so gitleaks and GitHub push
  protection don't flag the repository itself.
- **Behaviour changes come with tests** in `tests/run.sh` and, when user-facing, a README update.
- **Releases are tags (`vX.Y.Z`).** Consumers pin one, so a breaking change means a new major version.
