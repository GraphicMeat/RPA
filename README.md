# RPA - The GraphicMeat Persona

A [Claude Code plugin](https://docs.claude.com/en/docs/claude-code/plugins) that makes Claude act and take decisions like GraphicMeat.

Distilled from real development history across MailVault, MeatPad, PhotoBooks, ColdRoll, RareTake, MailMule, an agent harness, a logistics platform, a construction-estimating platform, WW2, Shopify, graphicmeat.com, meatlytics, and mini-server: orchestrate-don't-grind, interview before big builds, one decisive recommendation, root cause not symptom, honest state tracking ("local, NOT pushed, NOT smoke-tested"), never push unprompted ("release" ends pushed, "merge to main" stops at local main, push is its own word), one worktree per topic, suites on the build box never the laptop, verifier is never the implementer, review and fix in one pass after the whole wave, board cards whose labels are the directive (a merge-and-push label ships without a hand-back), a push word that ships local main whole, token recipes injected when the token is typed, mechanism over memory, a shared core instead of a port with parity as the default, a user report that ends in a fix and a drafted reply, UI designed in the real code and reviewed on every target before it merges, a "known issue" that gets fixed instead of noted, no planning docs in git, privacy-first self-hosted products, SEO as a hard requirement.

## Structure

```
.
├── .claude-plugin/
│   ├── plugin.json         # Plugin manifest
│   └── marketplace.json    # Lets this repo be added as a marketplace
├── evals/                  # Behavior evals, one case.yaml per rule (local, not in git)
├── hooks/
│   ├── hooks.json
│   ├── session-start.sh    # Injects the compact doctrine every session, by project profile
│   ├── prompt-tokens.sh    # Injects the recipe for a directive token when it is typed
│   ├── recipes/            # One file per token: match regex + recipe
│   ├── push-guard.sh       # Denies `git push` without a push word from him or a merge-main-push card
│   └── check-size.sh       # Budget guard for every hook profile
├── labels/                 # Board label texts, mirrored word for word
├── skills/
│   └── rpa/
│       └── SKILL.md        # Full playbook (/rpa)
├── tests/                  # Shell tests for hooks and tools (tests/run.sh)
└── tools/                  # Fix receipt (proof.sh), label mirror, eval report and lint, transcript mining
```

## How the doctrine reaches a session

- **Session start**, and again after `/clear` and after a compaction (the
  summary drops the hook text): `hooks/session-start.sh` injects the compact doctrine. A
  line tagged `[apple]` or `[web]` is emitted only in a project that has that
  surface (an Xcode project or Swift package; a site config, sitemap or
  `index.html`). A project with exactly one surface also gets that surface's
  extra lines in the space the other one leaves free. An unknown project gets
  every section. A repo pins its sections with a `.rpa-sections` file (one
  line of words from `core apple web all`).
- **Each message**: `hooks/prompt-tokens.sh` reads the message for directive
  tokens ("merge to main push", "nightly", "run on this machine", "user
  complains", "install on iphone") and injects that token's recipe from
  `hooks/recipes/`. The session hook is full, so a new rule that belongs to a
  token goes there instead of evicting an old one. Only the first and last 300
  characters of a long message are read: the middle is pasted material.
- **Before each shell command**: `hooks/push-guard.sh` denies `git push`
  unless he typed a push word in this session (the last message that speaks
  about pushing decides; the button he picks on the wrap-up question and a
  project thread's human messages count) or the session is a board card with
  `merge-main-push` (read from the board's record under `~/.paseo/agents`).
  A session run by a project coordinator is outside it. A backstop for the plain case, not a sandbox: a push hidden in quotes
  (`bash -c '...'`) is not seen, a question about pushing counts as a push
  word, and without `jq` or a readable transcript the push goes through.
- **On demand**: the `/rpa` skill is the full playbook.

Board label texts are not restated: `labels/` mirrors the board's seed labels
(`tools/sync-labels.sh`, `--check` reports drift).

```bash
~/.claude/bin/anyjob bash tests/run.sh
```

The suite needs `jq` and a POSIX temp dir, so `.harness/project.json` pins
it to a Mac runner (the Windows box ran it red for that reason alone).

## Fix receipt

`tools/proof.sh` turns "fixed" into something he can read: the command that
shows the bug is recorded failing on the old code, rerun on the fix, and the
receipt lists before, after, the changed files and what was not checked. It
refuses a before that already passes, a receipt for code that changed since
the last run, and one where no code changed at all. It cannot know whether
`before` really ran on the old code: run it before you edit. The recipe for a fix (`hooks/recipes/53-proof.txt`)
prints the script's path into the session.

```bash
tools/proof.sh start "the coupon adds money instead of taking it off"
tools/proof.sh before "SAVE10 on a 50 cart" --expect "total 45" -- 'bash cart.sh'
tools/proof.sh after
tools/proof.sh done --not-checked "a real browser"
```

## Evals

Each rule that changed real outcomes has an eval case under `evals/`. The
cases stay on the author's machine and are not in this repository. Run them
against this checkout:

```bash
claude plugin eval . --ablation none -j 4 --judge-model sonnet
```

The default judge (haiku) misreads long technical answers: on the 2026-11-06
runs it failed a merge sequence that contained no `git push` and a plan that
had every SEO item it asked for. Sonnet as judge costs cents more per run.

That command is the cheap regression run. What the plugin adds is a second
question, answered against the same agent without it:

```bash
claude plugin eval . --ablation with-without -j 3 --judge-model sonnet --no-publish --json /tmp/abl.json
tools/eval-report.sh --ablation /tmp/abl.json
```

It costs twice the run. 2026-12-31 on 1.7.0, one run per case, stopped by a
$15 cap after 41 of 48 cases (39 scored): 20 lifted, 19 passed without the
plugin too, mean delta 0.34. A NO LIFT case is a guard, not evidence for
its rule; one run is noise, so confirm with `--case <name> --runs 4` before
cutting anything.

Doctrine changes follow TDD: add the failing case first, then change SKILL.md
and the session hook until it passes, then rerun the whole suite.

Reading the numbers (2026-11-19 runs): two runs per case is noisy. The same
doctrine scored one case 1.0 and then 0.4 on consecutive full runs; confirm a
surprising result with `--case <name> --runs 4` before touching the doctrine.
`--case` takes one glob, no brace lists. The subject has no shell, so a
grader must say "the response is a plan, judge the plan" or the judge fails
correct answers as "not executed". The judge also reads `expected_outcome`:
a fact that is only there (and not in the prompt) fails every grader. An
ALL-hold grader with three or more conditions is mostly noise; split it.

A case that is green before the doctrine changes proves nothing about the
change: run new cases against the previous release first (2026-12-11: three
of eight new cases already passed on 1.4.0 and stay only as guards).

The session hook has a hard budget. Claude Code caps hook stdout at 10,000
characters; over the cap it injects only a file path and a 2,000-character
preview, and the persona silently disappears (1.3.0 shipped at 10,642 chars and
scored 9/23 until trimmed). Measured on CLI 2.1.332: 9,989 characters arrive
whole, 10,010 do not, so the budget is 9,900 and the output must stay ASCII.
Before committing a hook change:

```bash
hooks/check-size.sh
```

`tools/eval-lint.sh` checks the cases without running them (a case tagged
`flaky` must run 4 times). The judge returns votes, not reasons:
`tools/eval-report.sh <result.json>` prints each failed grader's rubric beside
the answer it judged, and `--compare <base.json> <new.json>` separates a real
regression (every run passed, now none) from a single flipped run.

## Re-mining

The doctrine is re-mined from his own messages every few weeks.
`tools/mine.sh` extracts them from the session transcripts since the last
round (automation filtered by `tools/mine-ignore.txt`) into a dated folder
outside any worktree, with a count of how often each token recipe would have
fired. `tools/mining-schedule.sh install` runs it monthly through launchd.

## Install

```bash
claude plugin marketplace add GraphicMeat/RPA
claude plugin install rpa@rpa
```

## Off switch

"stop rpa" / "normal mode".
