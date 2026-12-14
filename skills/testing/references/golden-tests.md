# Golden File Testing

How to write a golden test, from setup to scenarios, is the synced VGE standard
`development/testing/testing_golden_file.md` listed under **VGE Standards** in `SKILL.md`. Read it
before writing one. This file covers only tagging and running.

## Tagging Golden Tests

Tag each golden test with `tags: [TestTag.golden]`, as VGE `development/testing/testing_golden_file.md`
shows under "Tag golden tests". Alchemist's `tags` parameter is a `List<String>`, so wrap the
constant in a list:

```dart
goldenTest(
  'renders correctly',
  fileName: 'my_widget',
  tags: [TestTag.golden],
  builder: () => GoldenTestGroup(
    children: [
      GoldenTestScenario(
        name: 'default',
        child: const MyWidget(),
      ),
    ],
  ),
);
```

## Running and Updating Goldens

Run goldens through the `very_good_cli` MCP `test` tool — never `flutter test` via the shell (the `block-cli-workarounds` hook denies it). `update_goldens` exists only on the Flutter runner: never combine it with `dart: true`, which fails the call.

| Goal                              | MCP `test` tool parameters             |
| --------------------------------- | -------------------------------------- |
| Run only golden tests             | `tags: 'golden'`                       |
| Regenerate golden reference files | `tags: 'golden', update_goldens: true` |
| Run all tests except goldens      | `exclude_tags: 'golden'`               |
| Run all tests including goldens   | _(no parameters)_                      |
