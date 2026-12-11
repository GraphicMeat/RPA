Ship every change in this conversation, without asking. This covers the first task and every follow-up request: whenever a round of work is done and its tests pass, commit it, merge it and push it. The operator approved this in advance, for the whole conversation. Never ask for "push" words, never hand the steps back.
Let MAIN be the main checkout (the first path in `git worktree list`) and BRANCH your branch. Run each step as its own command with literal paths: no shell variables, no `&&` or `;` chains, no pipes, so the operator's permission rules match.
1. `git add <files>` naming the files, then `git commit -m "<message>"` (repeat -m for body lines).
2. `git rebase main` (in your worktree; local main may hold commits that are not on origin yet).
3. `git -C "MAIN" merge --ff-only BRANCH`. Uncommitted changes in MAIN are fine: git refuses on its own if they touch the same files, and then you report and stop.
4. `git -C "MAIN" push origin main`. This also ships any other commits already on local main; that is expected, because local main is what the operator ships.
If the push is rejected: `git -C "MAIN" fetch origin`, `git -C "MAIN" rebase origin/main` only when MAIN has no uncommitted changes, then push once more. If a command is blocked by a permission check, report the exact command and stop.
Report the pushed sha.
