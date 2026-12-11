Test-driven, with one test pass at the end.
- Write each failing test before its code. Confirm the red only by running that one new test file against the old code; it must fail for the expected reason (an assertion, not a typo or missing import). A test that already passes, or a fallback that already returns the asserted value, is vacuous.
- Then write the minimum code to pass it. Do not run the full suite here.
- No per-task test runs and no per-task reviews, also not in subagents or plan steps: finish the whole implementation first.
- Then run the full suite once and review the whole change once. Fix every failure and every real review finding together, then rerun the suite. Repeat fix-and-rerun until it passes.
- Diagnostic-output classifier (matches log, stderr, exit code or launcher text): before editing it, copy each exact incident line, exit code and launcher command from the task or operator feedback into its own test case. Each must fail against the old classifier for the right reason, then pass after. Shortened or paraphrased fixtures do not count.
