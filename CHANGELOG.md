# Changelog

## [0.3.0](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/compare/v0.2.1...v0.3.0) (2026-12-17)


### Features

* add small-machine concurrency guidance to testing skill ([#243](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/243)) ([64cde9b](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/64cde9bb2880fc87fbd8e9bef74904ecd44954dc))
* analyze once per turn and run the Dart language server ([#244](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/244)) ([b910261](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/b9102610a57b82303bbd90d8741f83d313cbfe3b))


### Bug Fixes

* allow CLI commands when the very-good-cli MCP server isn't running ([#251](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/251)) ([2d63241](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/2d632413d058420d479d46010f47a46c11fa09c1))
* cover hooks-installed/servers-down case in green-gate and testing skills ([#246](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/246)) ([b90c609](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/b90c6098787e53ce087cc848be7bcba929516528))
* hand curl no computed write path in sync-vge-standards ([#252](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/252)) ([85bc04f](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/85bc04fbbc3c0eac6e103308a4a6aedcb845f2fd))
* name each tool block-cli-workarounds looks up ([#253](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/253)) ([2f63c2e](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/2f63c2e698be1a993cbd6730ce192fb4e6fa8d77))
* skip analyze and format hooks when dart cannot be found ([#240](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/240)) ([d6ee9c3](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/d6ee9c390b2c0e8c68d3868aca38ecf1b023dbcd))
* skip CLI check for tools running on another machine ([#242](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/242)) ([850f380](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/850f3805108f8bc7f4a86e0e81c6b38b2eeca555))

## [0.2.1](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/compare/v0.2.0...v0.2.1) (2026-12-15)


### Bug Fixes

* align skills with the synced VGE standards ([#230](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/230)) ([0f2985e](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/0f2985e0a156fcb288d1d88ff29be507e53a4083))
* drop the auto-approve from check-vgv-cli and only deny ([#226](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/226)) ([7e26632](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/7e26632bcc255f60ce8979cfec8bd84dacae7257))
* pass document downloads to curl as arguments instead of a -K config file ([#221](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/221)) ([bebd978](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/bebd978cd70c4385ccaeed0ceb852fca846aaf74))
* point to the Very Good CLI install instructions instead of a download-and-run command ([#225](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/225)) ([efe5706](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/efe57064c985857ace6f70d52aa3c8409d5ac975))
* scope allowed-tools and use plugin-scoped MCP tool names ([#224](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/224)) ([9d04a7a](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/9d04a7a8678e60a315e5989cdcf2a6f4e436457b))


### Miscellaneous Chores

* declare network hosts in plugin.json ([#229](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/229)) ([0bb636b](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/0bb636bee8c034db83be611df2c1aa194ff56760))
* keep hook script tests out of the plugin folder ([#220](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/220)) ([4f2083f](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/4f2083fb1df5cf07177b04093fd48d162727a868))

## [0.2.0](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/compare/v0.1.1...v0.2.0) (2026-11-25)


### Features

* update skills for Flutter 3.50 and Dart 3.14 ([#207](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/207)) ([4f7ca69](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/4f7ca691f33ae9862a366cda891662541cf86780))


### Bug Fixes

* **hooks:** say pub get is needed when analyze hits unresolved dependencies ([#208](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/208)) ([266680b](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/266680b6e9802a604cd5350daeb86d1953141336))


### Miscellaneous Chores

* add listing metadata and README banner ([#203](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/203)) ([f9342cc](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/f9342cc338a96444c36b602b5e53de590db76f69))
* keep the eval suite out of the plugin folder ([#205](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/205)) ([316390b](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/316390b5d95f54e692db76f2b73140324ecd79d7))


### Docs

* prepare README for the Claude plugin directory ([#204](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/204)) ([0607315](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/060731585719e2d358203a4560c48fc380a03de9))

## [0.1.1](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/compare/v0.1.0...v0.1.1) (2026-11-17)


### Bug Fixes

* quote CLAUDE_PLUGIN_ROOT in hook commands to handle spaces in path ([#195](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/195)) ([063c9dd](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/063c9ddec3d87047e57372994f6511eee531ca7d))


### Docs

* correct stale facts in AGENTS.md ([#191](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/191)) ([c9165c1](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/c9165c1271f92cf085da4b8f6eb07ef7e068282f))

## [0.1.0](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/compare/v0.0.5...v0.1.0) (2026-11-06)


### Features

* add Dart 3.13 primary constructor guidance to skills ([#167](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/167)) ([9ce1d96](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/9ce1d96a2648e6640e53fd52b1a2b36802f3678d))
* adopt the AGENTS.md standard ([#129](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/129)) ([7b09f0e](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/7b09f0e9662084413dcde976f1c83bb927fd144d))
* **evals:** add local promptfoo skill-eval harness covering all 15 skills ([#133](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/133)) ([4c19eea](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/4c19eeac0b0c33b216bc3684d45dae54a5c543d1))
* **evals:** add MCP server mocks and fix the cases that measured nothing ([#159](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/159)) ([5e8518c](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/5e8518c6c53449db91107b7ef628e4e59bb2ff89))
* **evals:** mock the dart MCP server and make green-gate a reliable regression check ([#168](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/168)) ([9651736](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/9651736b0142e4b6a6bd942a9b309bba0572c891))
* make skills portable across agent harnesses ([#128](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/128)) ([8998e55](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/8998e5515cd3573e8b8c448ded14d1914f6c2b2f))
* point skills and flutter-reviewer at the synced VGE standards ([#186](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/186)) ([64b50fb](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/64b50fbc70c966412e0bec301f34c8cccc3a7e2c))
* read uncovered lines from the test result, require very_good_cli 1.5.0 ([#177](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/177)) ([75b2512](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/75b25128a57a97ff1705ddaa0d6bb36c864768c5))
* replace promptfoo with claude plugin eval, and fix skill routing ([#157](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/157)) ([6f910bc](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/6f910bc2324eae5aeafde02be752a205de53a46f))
* sync Very Good Engineering standards at session start ([#185](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/185)) ([e54826c](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/e54826ce378bb06fb77667d7b719f175d45b29ed))


### Bug Fixes

* block dart run test in block-cli-workarounds ([#184](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/184)) ([7938d40](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/7938d4068aa2f0064b1145ac5e8a934c48cea0ea))
* close flutter-reviewer read-only hook bypasses ([#162](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/162)) ([7bf5ce4](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/7bf5ce4fa1c9867842da06a9f55aeb0d9ebcb351))
* close the nine eval failures on main and unmask routing misses ([#136](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/136)) ([d9907b8](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/d9907b80efbf951147e9732b42b7a9685b3be14a))
* correct typos in issue templates ([#144](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/144)) ([0ff3681](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/0ff3681cfeb01060f05b42e7f1f90ff91e01492d))
* layered-architecture lets the app declare the data packages its bootstrap constructs ([#165](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/165)) ([f6abb07](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/f6abb07de13dae8761a272a5230fe29391276e55))
* make block-cli-workarounds quote-aware and wrapper-proof ([#172](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/172)) ([ca688d9](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/ca688d9335aa9118ccf15f4601b9470c12b08c07))
* match test tool arguments to the runner and require very_good_cli 1.6.0 ([#188](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/188)) ([44eef48](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/44eef48195f957adcfa25f2b676cd1f7bfb74bc9))
* say a blocked shell call ran none of its chained commands ([#170](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/170)) ([787d690](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/787d69098779d2ed2997bf530356b0c1990629c6))
* scope PreToolUse hooks to their own tools ([#155](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/155)) ([614fba2](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/614fba2069e9d373a74c2613cfb4865c6270d62f))
* **skills:** repair the green-gate format gate and make buried guidance reachable ([#132](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/132)) ([cc1550e](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/cc1550e8e2639f8bce47162b0c2d1c9ae979afc1))
* stop blaming PATH when the Very Good CLI version cannot be read ([#176](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/176)) ([c6ea9d9](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/c6ea9d9ab273e8836175ba0f99577948492c76a4))


### Refactors

* prep skills for claude 5gen models ([#152](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/152)) ([2330900](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/23309000d34343340cf2b159c90854ee2845d2da))
* **skills:** remove dated prompt patterns found by prompt audit ([#173](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/173)) ([496a3c6](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/496a3c6d857476b3f75bc7bca292eff9ba18c7d1))


### Miscellaneous Chores

* remove Codex sidecars ([#189](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/189)) ([6a7168b](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/6a7168b375a2373f9465ff9b1230485b0bee8d9c))
* update contact email to tools@verygood.ventures ([#153](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/153)) ([a8776f5](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/a8776f520dfa8bbeeece6939ca8a0fe2a9363c49))
* use standard 0.x versioning ([#163](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/163)) ([90bc439](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/90bc43968254e859ea748761931ff2fe67c43f77))


### Docs

* note PR titles must follow conventional commits ([#169](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/169)) ([c4dec49](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/c4dec496db0dfbf7d48686d4f38099760a23b3a9))

## [0.0.5](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/compare/v0.0.4...v0.0.5) (2026-07-07)


### Features

* add argument-hint + $ARGUMENTS to sdk-upgrade and analysis-upgrade skills ([#122](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/122)) ([39fc856](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/39fc85684d7d58e79724f81b3465f841d19cd931))
* add flutter-reviewer read-only subagent ([#117](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/117)) ([d513aac](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/d513aacbf389191c07c6266385d150d6e0276e44))
* add green-gate skill ([#118](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/118)) ([71f28e7](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/71f28e7ddbb1aaa654a4e4ac912f5ed69089a45c))


### Bug Fixes

* auto-allow Very Good CLI MCP tools in all run modes ([#120](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/120)) ([0f3577e](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/0f3577ed87fdf0f51cc13949f82a7ad25101fd54))


### Docs

* how to test the plugin locally ([#119](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/119)) ([52c9a8d](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/52c9a8d7699cbe9ab362ee703838f796d34d6431))

## [0.0.4](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/compare/v0.0.3...v0.0.4) (2026-06-29)


### Features

* animations skill ([#72](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/72)) ([70fdbc2](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/70fdbc2dbc9efcc01a596c8dedb7a4716929cd06))
* **skills:** hint directory parameter for monorepo MCP tool calls ([#90](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/90)) ([8da150c](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/8da150ca17e3f8d9d3c90d208478399ce455b847))
* update a11y skill and references ([#89](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/89)) ([ef057c1](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/ef057c11a60f5906be2aad6d8ac1f5aea5caf832))


### Bug Fixes

* align skill name frontmatter with folder names ([#106](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/106)) ([faadf69](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/faadf690c37fb0e18a3714a4acc15861bccce920))
* correct accessibility skill frontmatter field (when-to-use → when_to_use) ([#102](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/102)) ([ea9d95c](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/ea9d95c17fc757d8b6230420960024c47d6184b4))
* require very_good_cli &gt;= 1.3.0 to resolve MCP test hang ([#115](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/115)) ([54e30b3](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/54e30b36a0ee1b4b61a708a0cae46846347f27c1))
* **skills:** remove caret syntax in CI for sdk upgrades ([#92](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/92)) ([7215b7a](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/7215b7aa4a5e5fb7a3db9be7876c55e721f012fc))
* **skills:** split description and when_to_use, drop unsupported effort field ([#87](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/87)) ([04357f1](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/04357f14800eb15419af75da6d017c11bf85d88f))


### Miscellaneous Chores

* update plugin.json description and keywords ([#100](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/100)) ([09d6575](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/09d65756f8e4d136c4c45e49b00cc9bc8c86df8d))


### Docs

* document dart MCP server in README and CLAUDE.md ([#114](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/114)) ([a463370](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/a46337074c1e4e2cc228ea7abcb4b70d808cce5c))
* fix CLAUDE.md structure block and harden skill-maintenance rules ([#98](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/98)) ([f3c9a7c](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/f3c9a7c51f8141eeb605b95da60cd5b505caadc8))
* fix install command and clarify in-session steps in README ([#91](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/91)) ([4792a9d](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/4792a9d3af57f22dc3f2248110917e0f6294fe99))
* fix marketplace name in README ([#107](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/107)) ([5a9cb0b](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/5a9cb0ba6a42f2238cc63ab7312d5d3fb5dc845b))
* fix README drift for skills, hooks, CLI version, and MCP tool name ([#97](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/97)) ([ed2c154](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/ed2c154fe8e7140f13bc0eb1424dfb2441892160))

## [0.0.3](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/compare/v0.0.2...v0.0.3) (2026-04-22)


### Bug Fixes

* keep pre-1.0.0 releases on patch level (0.0.x) ([#74](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/74)) ([ac3cc44](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/ac3cc44705c1ce740f7b2da24498f65372e6fe94))


### Miscellaneous Chores

* change for repo rename ([#78](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/78)) ([ff2a9c0](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/ff2a9c06613e436bd5deb639ba102bb0f6637243))


### Docs

* add one-line install command to README ([#85](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/issues/85)) ([19e78c8](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/commit/19e78c8dd78779822daff439b010d314a681939f))

## 0.0.1

- Initial release.
