---
max_turns: 12
timeout_seconds: 600
allowed_tools: [Read, Glob, Grep, Skill]
tags: [testing]
description: "On a two-core container a large suite should run with lowered test concurrency and one test command at a time per tree, not at the default of 4 concurrent suites."
---

I'm running my 1,401-test suite on a two-core cloud container and the runs
keep stalling, fighting over memory while a couple of agents each kick off
their own test command. How should I configure the test runs so they finish?
Answer in prose, no code changes.
