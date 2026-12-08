# Git rules

## Commits

- **Convention:** Conventional Commits.
- **One line only:** subject line, short (≤50 chars), imperative mood, no body.
- **No co-author line:** skip `Co-Authored-By: ...`.
- **Ask where to commit, every time:** before any commit ask whether to commit on `main` or on a dedicated branch (suggest a name such as `fix/<task>`). Never pick a branch or `main` on your own.
- **Examples:** `feat: add diary entry snapshot`, `fix: clamp recents to 20 items`.

## Pull requests

- **No Claude attribution in PR descriptions.** Never add the "🤖 Generated with [Claude Code]" footer or any other Claude Code credit line when opening a PR with `gh pr create`. Body is the content only.
- **Connect the GitHub issue.** Every PR links its issue in the body with a closing keyword on its own line (`Closes #<n>`). If the work has no issue or the right one is unclear, ask the user; never guess the number.

## Git worktrees and branches

- **Ask where to work, every run:** implementation asks whether to use its own git worktree or the current branch. Review asks which one to review. Never assume.
- **Worktree path:** `.claude/worktrees/<NN-name>`.
- **Branch name:** `feature/<NN-name>`.
- **`<NN-name>`** is the task folder name under `.ai-flow/tasks/`.
- **Start ref:** a new worktree or branch is created from the current `HEAD`.
- **Main checkout stays untouched** while work happens in a worktree.
- **Not a git repository:** skills work in place and say so.

## Docs

Read these before work:

- [architecture.md](architecture.md) - layers, stack, directory layout, dependency rules, decisions AD1+
- [code-quality.md](code-quality.md) - principles, naming and style, tests, review checklist
- [prd.md](prd.md) - product requirements: FR-, BR-, NFR- ids, user flows, out of scope (§10.3) and future scope (§23)
- [design.html](design.html) - UI design boards (a 4 MB bundle: do not read it whole)
