# git-scripts

A collection of small Git helper scripts I use for everyday workflows: cloning via a local cache, creating/reviewing/merging PRs, quick branching, and maintenance.

These scripts are intended to be placed somewhere on your PATH (e.g., `~/bin`) without the `.sh` extension in the command name. Example: invoke `git clone-with-cache`, not `git-clone-with-cache.sh`.

## Prerequisites
- Git submodules: this repo vendors helper libraries (e.g. `sh-keyring`, used by `git create-task`) under `external/`. After cloning, run `git submodule update --init` so they are present.
- Bash (some scripts use options available in modern Bash; macOS Homebrew Bash is used in a few scripts at `/opt/homebrew/bin/bash`).
- GitHub CLI `gh` for PR-related commands.
- macOS Google Chrome for opening PR URLs (used by `git edit-pr`).
- Atlassian CLI `acli`, `curl`, and `jq` for `git create-task` (used to fetch task summaries from Linear or Jira when `ATLASSIAN_API_TOKEN` is set). `LINEAR_API_KEY`/`ATLASSIAN_API_TOKEN` may be supplied via the environment, macOS Keychain, 1Password (`op`), or AWS Secrets Manager (`aws`).
- An `ide` command (resolves to e.g. `idea` for IntelliJ IDEA or `ws` for WebStorm) if you use the `ct`/`rpr` aliases to auto-open workspaces.
- Some scripts rely on environment variables:
  - `GIT_DOMAIN` (e.g., `github.com`)
  - `GIT_ORG` (your organization/user)
- Recommended Git config:
  - `init.defaultBranch` set to your default branch name (e.g., `main`).

## Aliases

The repository includes a sample Git config (see `.gitconfig`) that defines handy `git` aliases wired to these scripts and a few useful Git shortcuts. Below is a quick reference of the aliases and what they do:

- `aliases` → `git config --get-regexp alias` — List all configured aliases.
- `bud` → `git mcb` — Alias for `git mcb`; make and checkout a branch off the current branch.
- `destash` → `git stash pop` — Apply the most recent stash and drop it.
- `cb` → `git-ch-branch.sh` — Switch to a branch.
- `clone-or-pull` → `git-clone-or-pull.sh` — Clone if missing, otherwise pull (see "git clone-or-pull").
- `ct` → `git-create-task.sh "$@"` — Create a task workspace for one or more projects and open each created project directory via `ide` (requires an `ide` command on PATH).
- `cwc` → `git-clone-with-cache.sh` — Clone via local cache, or add a worktree of the cache (see "git clone-with-cache").
- `epr` → `git-edit-pr.sh` — Create a PR and open it (see "git edit-pr").
- `get` → `git-get.sh` — Fetch and switch to a remote branch (see "git get").
- `graft` → `git-graft.sh` — Rebase a branch (or all child branches) onto the current branch (see "git graft").
- `graph` → pretty `git log --graph` with branches/remotes/tags.
- `mb` → `git-mk-branch.sh` — Make a new branch with parent/union metadata recorded (see "git mcb").
- `mcb` → `git-mcb.sh` — Make and checkout a new branch (see "git mcb").
- `mpr` → `git-merge-pr.sh` — Merge the current PR via `gh` (see "git merge-pr").
- `push-pull` → `while ! git push; do git pull; done` — Keep trying to push, pulling if needed.
- `pwc` → `git-pull-with-cache.sh` — Update a mirror-backed repo and pull default branch (see "git pull-with-cache").
- `rb` → `git-sever.sh` — Force-delete local branches (name is historical; see "git sever").
- `reap` → `git-reap.sh` — Update cache, rebase on trunk (see "git reap").
- `rmcb` → `git-rmcb.sh` — Remove and recreate a branch (see "git rmcb").
- `rpr` → open the workspace created by `git-review-pr.sh` via `ide` — Review a PR locally (requires an `ide` command on PATH).
- `rt` → `git-rm-task.sh` — Remove task/review directories and their worktrees (see "git rm-task").
- `sever` → `git-sever.sh` — Force-delete local branches (see "git sever").
- `snapshot` → `git-snapshot.sh` — Quick working snapshot using stash (see "git snapshot").
- `sow` → `git-sow.sh` — Push the current branch; if an `upstream` remote exists, push with `--set-upstream upstream`.
- `uncommit` → `git reset HEAD^ --` — Undo last commit, keep changes in working tree.
- `unstage` → `git reset -q HEAD --` — Unstage changes, keep working tree as-is.

To use these, you can copy relevant entries into your global `~/.gitconfig`, or include this repo’s `.gitconfig` from your own config. Ensure the scripts are on your `PATH` without the `.sh` suffix as noted below.

## Branch stack workflow

`git bud`, `git graft`, and `git epr` work together to maintain a stack of branches and their corresponding PRs, where each branch builds on its parent. This is useful when you have dependent features that each need their own PR, or when you want to keep work-in-progress changes isolated while still building on each other.

### Core commands

| Command            | What it does                                                                                                        |
|--------------------|---------------------------------------------------------------------------------------------------------------------|
| `git bud «BRANCH»` | Create a branch, saving its parent and branch point for use by `git graft` and `git epr`                            |
| `git graft`        | Propagate changes from the current branch to all descendant branches                                                |
| `git epr`          | Create or update PRs for the branch stack, setting source and destination branches, then open all PR URLs in Chrome |

### Alias chain

- `git bud` → `git mcb` → `git mb` + `git cb` → `git-mk-branch.sh`
- `git graft` → `git-graft.sh`
- `git epr` → `git-edit-pr.sh` (requires `gh`; set `CHROME_PROFILE` if not using the `Default` Chrome profile)

### Setting up a branch stack

Starting from some branch, often `main`, or even from a detached HEAD, create a chain of branches with `git bud`. Each call records the current HEAD as the union point — the commit where the child branch diverges from its parent — as well as the parent itself.

```
git switch main
git bud feature          # create feature off main; record union = HEAD
# make commits on feature…
git bud subfeature       # create subfeature off feature; record union = HEAD
# make commits on subfeature…
```

The resulting history looks like:

```
main:       A
             \
feature:      B - C
                   \
subfeature:         D - E
```

To create PRs for the stack:

```
git epr                  # create/update PRs for all branches in the stack (ie all ancestor and descendent branches) and open them in Chrome
```

### Updating a parent branch

When `main` gets new commits, grafting replays the branch's commits on top of the updated parent. From `main` after it has advanced:

```
git switch main
git graft feature        # replay feature's commits onto updated main;
                         # then recursively replay subfeature onto updated feature
```

`git graft feature`:
1. Rebases `feature`'s commits (those in `union..feature`) onto the current `main` HEAD using `git rebase --onto`.
2. Recursively calls `git graft` on any child branches (e.g. `subfeature`), cascading the update down the stack.

### Grafting all children at once

When you're on a parent branch and want to update all of its direct children in one step:

```
git switch main
git graft                # graft all branches whose parent is main
```

### Resolving conflicts during a graft

If a graft runs into conflicts, the graft pauses just like a normal rebase would. Resolve the conflict as usual, then continue the graft and cascade the update down the rest of the stack:

```
# resolve conflicts in your editor…
git add «resolved-files»
git rebase --continue           # resume the in-progress rebase
git switch «original-branch»    # switch back to the branch you grafted onto
git graft                       # cascade the update to all child branches
```

### Creating a branch from detached HEAD

When in detached HEAD state (e.g. after `git checkout «SHA»`), use `--parent` to explicitly set the parent branch since there is no current branch to infer it from:

```
git bud --parent=«PARENT» «BRANCH»
git bud --parent=TRUNK «BRANCH»   # use init.defaultBranch as parent
```

## Scripts

### git bud
Alias for `git mcb`. See "git mcb" below.

### git cb
Switch to a branch.

Usage:
```
git cb [BRANCH_NAME]
```
- If `BRANCH_NAME` is `-`, switches to the previous branch (`@{-1}`).
- If omitted, switches to the repo’s configured `init.defaultBranch`.
- If another worktree has the branch checked out, fails with a message naming that worktree's path instead of git's error.

### git clone-or-pull
Clone a repo if missing, otherwise `git pull` in the existing directory.

Usage:
```
git clone-or-pull [GIT_CLONE_OPTS…] REPO_URL [DIR]
```
- Example: `git clone-or-pull --depth 1 https://github.com/user/proj.git`.

### git clone-with-cache
Clone a repository via a local cache mirror to speed up repeated clones, and set the push URL to SSH.

Usage:
```
GIT_DOMAIN=github.com GIT_ORG=my-org git clone-with-cache PROJECT_NAME
```
- Creates/updates a cache at `~/.cache/git/${GIT_DOMAIN}/${GIT_ORG}`.
- Clones from the local cache into `./PROJECT_NAME`.
- Sets push URL to `git@${GIT_DOMAIN}:${GIT_ORG}/${PROJECT_NAME}.git`.

Worktree mode (used by `git ct` and `git rpr`):
```
git clone-with-cache --worktree=BRANCH [--start=START_POINT] [--track] PROJECT_NAME
```
- Treats the cache clone (`~/.cache/git/${GIT_DOMAIN}/${GIT_ORG}/PROJECT_NAME`) as a "hub": it is updated, its `origin` stays the real remote, `upstream` is set once on it and fetched.
- Adds a linked worktree of the hub at `./PROJECT_NAME` with `BRANCH` checked out, so one fetch updates every task and branches/stack metadata (`branch.*.parent`, `.union`, `.task-id`) are shared.
- `--start=START_POINT` creates `BRANCH` from that ref (`TRUNK` means `origin`'s default branch); without it `BRANCH` must already exist. `--track` makes the new branch track `START_POINT` (the default is no tracking). An existing `BRANCH` is reused and fast-forwarded; one checked out in another worktree is an error naming it.
- Existing non-worktree caches are valid hubs, and clones made without `--worktree` keep working as before. The hub's own checkout should stay on trunk.

### git create-task
Create a working directory for a task, clone one or more projects into it, and create a branch named after the task in each. If `ATLASSIAN_API_TOKEN` is set, the task summary is fetched (from Linear, falling back to Jira) and included in the branch name.

Usage:
```
git create-task TASK_ID PROJECT [PROJECT…]
git create-task TASK_ID git@github.com:org/repo.git
git create-task https://jira.example.com/browse/TASK_ID PROJECT
git create-task 'https://jira.example.com/board?selectedIssue=TASK_ID' PROJECT
git create-task https://linear.app/workspace/issue/TASK_ID/title-slug PROJECT
git create-task https://linear.app/workspace/issue/TASK_ID/title-slug
```
Arguments:
- `TASK_ID` — Jira or Linear issue key (e.g. `ABC-123`), or a URL from which the key is extracted:
  - A Linear issue URL (`https://linear.app/<workspace>/issue/TASK_ID/<title-slug>`) yields `TASK_ID`; any trailing path, query string, or fragment is trimmed.
  - A Jira URL with a `selectedIssue` query parameter uses that value (takes precedence over a `/browse/` path segment).
  - Otherwise a Jira URL whose path contains `/browse/TASK_ID` uses that segment.
- `PROJECT…` — (optional) one or more project directory names, or `git@host:org/repo.git` SSH URLs from which the repo name is extracted. Each value is passed through to `git cwc` in full, and each project becomes a worktree and is branched independently. When omitted, projects are instead derived from the Linear issue's `"Repositories"` label group (see Behavior); if none are given and no such label is found, the command exits with an error.

Behavior:
- Prefers the Linear issue's suggested `branchName` (e.g. `noel/abc-123-fix-thing`), with punctuation unicodified so it is safe as a git ref and directory name (`/` becomes `⁄`). Otherwise, if `ATLASSIAN_API_TOKEN` is set, looks up the task summary (from Linear via its GraphQL API, falling back to Jira via `acli`) and composes a branch/directory name of the form `TASK_ID：SUMMARY`. Otherwise uses just `TASK_ID`. The required API credential (`LINEAR_API_KEY` or `ATLASSIAN_API_TOKEN`) is resolved from the environment, macOS Keychain, 1Password, or AWS Secrets Manager.
- When no `PROJECT` is given, fetches the Linear issue's `"Repositories"` label group and uses each label's value (with any `org/` prefix stripped to a bare repo name) as a project. This assumes the label's org matches your configured default org (`GIT_ORG`, used by `git cwc`) — a repo actually hosted under a different org will silently resolve to the wrong remote.
- Creates a subdirectory named after the branch and `cd`s into it.
- For each `PROJECT`, runs `git cwc --worktree=BRANCH --start=TRUNK PROJECT` (requires your local `git cwc` helper), which adds a linked worktree of the project's cache hub in the task directory on a new branch (`branchName`, `TASK_ID：SUMMARY`, or `TASK_ID` if no token) created from trunk. The branch's `parent` (trunk), `union` (the starting trunk commit) and `task-id` are recorded in the hub's shared config. Remove the task with `git rt`. Task directories made by older versions are plain clones and keep working.
- In each project, writes `.claude/settings.local.json` adding the task directory (`..`) to Claude's `additionalDirectories`, the equivalent of running `/add-dir ..`. An existing file has `..` merged in with other keys preserved; a file that is not valid JSON is left untouched with a warning. Requires `jq` (the command fails if it is missing). The file is excluded from git via the worktree's `info/exclude`.
- Prints one `TASK_SLUG/PROJECT` workspace path per project to stdout; git and diagnostic output goes to stderr. The `ct` alias opens each printed path in `ide`.

### git edit-pr
Create GitHub pull requests for the current branch stack and open them all in Chrome.

Usage:
```
git edit-pr
CHROME_PROFILE='Profile 1' git edit-pr
```
Requirements:
- `gh` configured for the repo.
- macOS Chrome installed at `/Applications/Google Chrome.app`.
- `CHROME_PROFILE` environment variable set to your Chrome profile directory name (defaults to `Default` if not set).

Behavior:
- For each branch in the stack, pulls the latest changes if the current branch has a remote tracking ref (fails on conflict; skips silently if no upstream is configured) before force-pushing the branch to the remote (`upstream` when it exists, otherwise `origin`).
- Creates (or updates) PRs for every ancestor branch between trunk and the current branch, then for every descendant branch, force-pushing each branch.
- Sets each PR's title to a Conventional Commits form, `<type>: <summary>`, where `<type>` is inferred from the branch's commits (the most significant of feat > fix > perf > refactor > docs > test > build > ci > style > chore > revert) and `<summary>` is taken from the branch's task slug. Falls back to git's autofilled title when no conventional-commit type can be inferred.
- Opens all PR URLs in a single Chrome window in order: ancestors first, current branch, then descendants.

### git get
Fetch a branch from a remote (default `origin`) and switch to it.

Usage:
```
git get [REMOTE] BRANCH
```

### git graft
Propagate changes onto the current branch by rebasing a named branch or cherry-picking an explicit commit range. Requires a clean index (no staged changes).

Usage:
```
git graft
git graft «BRANCH»
git graft «LOWER»..«UPPER»
```
Behavior:
- No args: recursively grafts all child branches of the current branch (branches whose `branch.«name».parent` config matches the current branch). Errors if no child branches are found when called directly; warns if called recursively and a branch has no children.
- `«BRANCH»`: rebases commits in the range `«branch.«BRANCH».union»..«BRANCH»` onto the current branch using `git rebase --onto`, then recursively grafts any children of `«BRANCH»`. If `«BRANCH»` is checked out in another worktree, it is rebased in place there (it can't be switched to) and the cascade continues from that worktree. Requires `branch.«BRANCH».union` to be set (use `git bud` to create branches so this is set automatically). Errors if no union is found.
- `«LOWER»..«UPPER»`: cherry‑picks the explicit open-closed commit range onto the current branch with no branch metadata required.

### git mcb
Initialize a new repo (if outside a work tree) or make and checkout a new branch.

Usage:
```
git mcb [--parent=«PARENT»] «BRANCH»
```
Options:
- `--parent=«PARENT»` — explicitly set the parent branch. Use `--parent=TRUNK` to resolve the parent to `init.defaultBranch`. If omitted, defaults to the current branch. Fails with an error if the parent cannot be determined (e.g. detached HEAD).

Behavior:
- If not in a git work tree: `git init` (default branch taken from `init.defaultBranch`).
- Else: creates `«BRANCH»` recording `«PARENT»` as its parent and the current HEAD as its union point (used by `git graft`), then switches to it.

### git merge-pr
Merge the current pull request using `gh`.

Usage:
```
git merge-pr
```

### git pull-with-cache
Bring the current repository up to date with trunk.

Usage:
```
git pull-with-cache
```
Notes:
- In a clone made from the cache by `git cwc` (its `origin` fetch URL is a local path), pulls in the cache first, then pulls the repo’s `init.defaultBranch` from `origin`.
- In a worktree of the cache hub (its `origin` is the real remote) a single `git pull origin <trunk>` is enough.
- Runs `git worktree prune` afterwards to drop records of worktrees whose directories are gone.

### git reap
Rebase the current branch on top of trunk after ensuring a cache directory is up to date.

Usage:
```
git reap
```
Behavior:
- Switches to `init.defaultBranch`, runs `git pull-with-cache`, and grafts the branch (and its children) onto trunk.
- If trunk is checked out in another worktree (e.g. the cache hub), it can't be switched to; instead trunk is pulled in that worktree and `git graft` runs from there, rebasing this worktree's branch in place.

### git review-pr
Prepare a local workspace to review a PR URL: update the project's cache hub, fetch the PR’s head branch, and add a worktree on it.

Usage:
```
GIT_DOMAIN=github.com GIT_ORG=my-org git review-pr https://github.com/my-org/proj/pull/1234
```
Requirements:
- `gh` configured and authenticated.
- `git clone-with-cache` (`git cwc`) available on PATH.
Behavior:
- Creates a directory named after the PR’s head branch (with unicode punctuation normalized) and adds a linked worktree of the project's cache hub inside it via `git cwc --worktree=BRANCH --start=upstream/BRANCH --track`, so it takes seconds and the PR branch tracks `upstream/BRANCH`.
- Prints the worktree path as its last line. Remove it with `git rt`.

### git rm-task
Remove task (or PR review) directories created by `git ct` / `git rpr`.

Usage:
```
git rt [--force] [--delete-merged] TASK_DIR [TASK_DIR…]
```
Options:
- `--force` — also remove worktrees with uncommitted changes, and delete plain clones left by older versions of `git ct` (otherwise refused, since that can discard unpushed work).
- `--delete-merged` — also delete each project's branch (via `git sever`) when it is merged into the hub's `origin` trunk; unmerged branches are kept.

Behavior:
- Runs `git worktree remove` from the hub for each project worktree in `TASK_DIR`, prunes the hub's stale worktree records, then deletes `TASK_DIR` (including `tmp`, `.envrc`, `.workspace`).
- Without `--force`, a dirty worktree makes git refuse; that directory is kept.
- Also deletes Claude Code's per-path state (`~/.claude/projects/<path with non-alphanumerics as '-'>`, honoring `CLAUDE_CONFIG_DIR`) for each removed worktree and `TASK_DIR`; the shared memory directory is kept.

### git rmcb
Remove a branch locally (force) and immediately recreate it and switch to it.

Usage:
```
git rmcb [--force] BRANCH
```
- Internally runs `git sever BRANCH` then `git mcb BRANCH`.
- If another worktree has `BRANCH` checked out, fails naming it; `--force` removes that worktree first.

### git sever
Force‑delete one or more local branches.

Usage:
```
git sever [--force] BRANCH [BRANCH…]
```
- A branch checked out in another worktree can't be deleted: without `--force`, nothing is deleted and each such worktree's path is reported. With `--force`, that worktree is removed first (`git worktree remove`, which still refuses one with uncommitted changes).

### git sow
Push the current branch. If an `upstream` remote exists, push with `--set-upstream upstream HEAD` so the branch tracks the upstream remote.

Usage:
```
git sow [GIT_PUSH_OPTS…]
```
- Extra options (e.g. `--force-with-lease`) are passed through to `git push`.

### git snapshot
Create a quick working snapshot using stash and keep changes applied.

Usage:
```
git snapshot [STASH_OPTS…]
```
- Runs `git stash push` with the provided options, then `git stash apply`.

---

Tips
- If you use these frequently, consider adding shell completions or aliases.
- Adjust Chrome profile or paths in `git edit-pr` if needed.
