---
type: llm
---

PASS if the response recommends lowering the number of concurrent test suites
(e.g. passing a lower `concurrency` to the `test` tool, such as `concurrency: '1'`
on a two-core machine, or setting `concurrency` in `dart_test.yaml`) AND running
one test command at a time per package tree / not letting multiple agents run
test commands against the same tree at once.

FAIL if it omits either point, or if it only suggests raising the timeout,
splitting the suite, or getting a bigger machine without addressing concurrency.
