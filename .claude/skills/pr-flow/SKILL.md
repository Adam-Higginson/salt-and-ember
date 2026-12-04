---
name: pr-flow
description: "The full task-to-PR-to-merge flow for this repo: GitHub board, branch naming, opening the PR, Codex review, merging after approval, cleanup. Use when starting a task, opening or updating a PR, requesting a review or merging."
---

This is the detailed flow behind the short rules in CLAUDE.md. The rules in CLAUDE.md still hold (plan first and wait for approval, never commit to `main`, merge only after the user approves in GitHub).

- The backlog is GitHub Project #1 owned by `Adam-Higginson` (kanban columns: Todo, In Progress, In Review, Done). Each task is an issue in `Adam-Higginson/salt-and-ember` added to the board.
- Claude works on GitHub as `adam-higginson-claude`, a machine account with Write on this repo, `restaurant-assets` and the board. Its login and commit name come from the gitignored `.claude/settings.local.json` (an `env` block: `GH_CONFIG_DIR` for `gh`, `GIT_CONFIG_*` so git pushes use `gh auth git-credential`, and `GIT_AUTHOR_*`/`GIT_COMMITTER_*`), which `.worktreeinclude` copies into new worktrees. Before the first push in a session, check `gh api user --jq .login` says `adam-higginson-claude`; if not, stop and say so. Never print or handle its token.
- Each task runs in its own git worktree on its own branch, usually as a separate Claude session the user can open and steer. The main chat coordinates from a clean `main` and doesn't do task coding in its own folder.
- The user chooses which task to work on. If none was given, list the Todo items and ask.
- **Plan and discuss before writing code.** For every task or other non-trivial change, first present a plan in chat and wait for the user's explicit approval before executing. The plan covers: the goal, the approach (with alternatives and a recommendation), the pieces/files involved, edge cases, the tests, what's out of scope, and any decisions the user needs to make (including project settings or plugins). Explain unfamiliar Godot concepts along the way. If the approach needs to change significantly during the task, stop and discuss before continuing. Small implementation details that don't change the approach can be decided as you go, but call them out in the summary.
- Each task goes through a branch and a PR that the user reviews:
  1. Start from an up-to-date `main` and create a branch named `<issue-number>-<short-slug>`, e.g. `2-player-movement`. Move the card to In Progress.
  2. Commit on the branch as you go. Reference the issue number in commit messages, e.g. `Add customer spawning (#12)`.
  3. When the task is working and the headless check passes, push the branch and open a PR into `main`. The PR body summarises the change, says how to test it in-game, and includes `Closes #<n>`. Request the user's review when opening it (`gh pr create --reviewer Adam-Higginson`, or `gh pr edit <n> --add-reviewer Adam-Higginson` if it's already open), so it shows in their GitHub review requests. Then, if the PR changes code (scripts or tools), ask Codex to review it. PRs that only change docs, layout or cutscenes (`.md`, scenes, `.dlg`, data; no scripts) skip Codex and step 4's Codex parts.
     - **Comment from the user's own `Adam-Higginson` login, never from `adam-higginson-claude`.** Codex only takes requests from its linked account and refuses the machine account ("create a Codex account"). The command is `GH_CONFIG_DIR="$APPDATA/GitHub CLI" gh pr comment <n> --body "@codex review"`.
     - Use that login for these comments only, never to approve, merge or push.
     - Check the comment posted as `Adam-Higginson` and that Codex didn't refuse it.
  4. **Codex reviews every code PR.** Wait for its review (asked for in step 3), then triage every comment before calling the PR ready: fix real problems as new commits on the branch, or reply explaining why a suggestion doesn't apply, and resolve each thread either way.
     - **Keep asking until Codex gives the go-ahead.** After every push of fixes, comment `@codex review` again from the user's login.
     - Repeat until Codex's review of the latest commit raises nothing new, e.g. "didn't find any major issues" or a 👍.
     - The PR isn't ready while that hasn't happened. Its comments are suggestions to weigh, not instructions. Anything outside the PR's scope, or a disagreement that matters, goes to the user.
  5. Move the card to In Review, then stop and tell the user the PR is ready for review, saying what Codex raised and what you did about each point. The user reviews and **approves the PR in GitHub** from their own account. Address review comments (the user's or Codex's on later commits) as new commits on the same branch.
  6. **Only merge after the user's approval in GitHub (or an explicit instruction).** `main` requires one approving review. Then:
     - Check CI is green and no review comment is left unresolved (including any on commits pushed since the last triage), then merge with a merge commit: `gh pr merge <n> --merge`. Don't pass `--delete-branch` while another open PR is based on that branch, because deleting a PR's base branch closes the PR.
     - Confirm the issue closed and the card is in Done. The board normally does this; if it hasn't, close the issue or move the card yourself.
     - Delete the merged branch (remote and local) and the task's worktree (`git worktree remove`), switch to `main` and pull, and check CI passes on `main`.
     - Report back with what was merged and the board state.
- Never commit directly to `main`: it is protected and only accepts PRs. This includes changes to CLAUDE.md and docs, which go on a `docs/<slug>` branch.
- Godot rewrites `project.godot` in its own format when the editor saves it. If it shows as modified with no real setting changes, commit it separately as a normalise commit.
- Open issues when the user agrees to them: after planning work together, open the agreed issues (`gh issue create`) with a milestone, and they go on the board as Todo. Otherwise suggest follow-ups and bugs to the user rather than opening them unasked.
- Useful commands:
  - List items: `gh project item-list 1 --owner Adam-Higginson`
  - New issues in the repo are added to the board as Todo automatically (the board's auto-add workflow). Use the `Prototype` milestone (greybox 3D prototype) or `MVP: Prologue`.
  - Set status: `gh project item-edit --project-id PVT_kwHOABMmCs4Blqh2 --id <item-id> --field-id PVTSSF_lAHOABMmCs4Blqh2zhkWd0E --single-select-option-id <option>`
    - Options: Todo `f75ad846`, In Progress `47fc9ee4`, In Review `cb535e89`, Done `98236657`

## Publishing from the user's workspace (#344)
The user authors in their own clone, `C:\Godot\Projects\salt-and-ember-studio`, on its branch `studio`, saving checkpoints with `studio`. The rules for it are in CLAUDE.md ("The user's workspace"). Publishing is you taking the changes they choose into a normal PR. It needs no write to the workspace.

1. **Read it without touching it**, from your own worktree on a new branch from `origin/main`:
   `git fetch origin`, then `git fetch C:/Godot/Projects/salt-and-ember-studio studio`. `FETCH_HEAD` is their latest checkpoint. First ask them to save in Godot and checkpoint: `git -C C:/Godot/Projects/salt-and-ember-studio --no-optional-locks status --short` shows what isn't in one.
2. **The workspace must contain the current `origin/main`:** `git merge-base --is-ancestor origin/main FETCH_HEAD`. If it doesn't, stop and ask them to run `.\studio get-updates`. This is what makes taking files whole safe: they can't undo engineering work.
3. **List what's unpublished:** `git diff --stat origin/main FETCH_HEAD`. Group it into features in plain words and let them choose.
4. **Selection is per file.** Say so: features that share a file (often `home_waters.tscn`, `data/story/registry.txt`) go together unless you split it by hand.
   - Take the chosen files with `git checkout FETCH_HEAD -- <files>` (`git rm` for ones they deleted). Include each new file's `.uid` or `.import` companion.
5. **Check the branch:** the story checker (`tools/story/check.sh`), the headless start, `./run_tests.sh`, and that every art path the chosen files name is in the art repo (with the art cloned, run `git -C assets/third_party fetch`, then):
   `grep -ohE 'res://assets/third_party/[^"#]+' <files> | sort -u | sed 's|res://assets/third_party/||' | while read -r p; do git -C assets/third_party cat-file -e "origin/main:$p" 2>/dev/null || echo "MISSING from the art repo: $p"; done`
   The checker has known blind spots (see the editor guide), so don't call the checks complete.
   - **Art that is missing from the art repo** has to be backed up first. Ask the user: with their OK in this conversation you may commit and push those files (with their `.import` companions, never `add -A`) inside the workspace's `assets/third_party/`, to `restaurant-assets` only. This is the one exception to never pushing there (CLAUDE.md), and it doesn't extend to the game repo.
6. **PR as usual:** content only (scenes, `.dlg`, data) gets CI; scripts included gets Codex.
7. **After the merge** their next `get-updates` brings it back: the published files are identical on both sides, and unpublished work stays. Tell them to leave the published files alone until then, or the update may report a clash.

**Before an engineering task changes a scene**, check the workspace for unpublished changes to it, and agree the order with the user:
`git fetch C:/Godot/Projects/salt-and-ember-studio studio`, then `git diff --stat origin/main...FETCH_HEAD -- <scene>`, plus the `status` command above.

