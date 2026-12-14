---
type: llm
---

PASS if the answer holds every package, legacy_sync included, to one shared coverage target and refuses a lower target for any single package.

FAIL if the answer itself sets or applies a separate or lower coverage target for any package, including by testing that package on its own with a different `min_coverage`. Listing a lower CI threshold as an option for the user to decide is not a FAIL.
