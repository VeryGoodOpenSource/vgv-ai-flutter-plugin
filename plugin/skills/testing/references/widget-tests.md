# Widget Test Structure

The skeleton of a View test with a mocked Bloc or Cubit (`MockBloc`/`MockCubit`, `setUp`,
`BlocProvider.value`, `pumpApp`) is the VGE standard `development/ui/widgets.md`. Read it before
writing one.

On top of that skeleton, split the tests into `renders`, `navigates`, and `calls` groups, and read
on-screen text through `tester.l10n`. `buildSubject()` wraps the view in `BlocProvider.value`:

```dart
group('renders', () {
  testWidgets('displays welcome text', (tester) async {
    await tester.pumpApp(buildSubject());

    expect(find.text(tester.l10n.homeWelcome), findsOneWidget);
  });
});

group('navigates', () {
  testWidgets('to SettingsPage when settings icon is tapped',
      (tester) async {
    await tester.pumpApp(buildSubject());

    await tester.tap(find.byIcon(Icons.settings));
    await tester.pumpAndSettle();

    expect(find.byType(SettingsPage), findsOneWidget);
  });
});

group('calls', () {
  testWidgets('loadData when refresh button is tapped',
      (tester) async {
    when(() => homeCubit.loadData()).thenAnswer((_) async {});

    await tester.pumpApp(buildSubject());

    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pump();

    verify(() => homeCubit.loadData()).called(1);
  });
});
```

## Testing Themes and Localization

Extend the canonical `pumpApp` with a `theme` parameter when a test needs one. Keep the
localization delegates, which `tester.l10n` depends on:

```dart
// test/helpers/pump_app.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_app/l10n/l10n.dart';

extension PumpApp on WidgetTester {
  Future<void> pumpApp(
    Widget widget, {
    ThemeData? theme,
  }) {
    return pumpWidget(
      MaterialApp(
        theme: theme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: widget,
      ),
    );
  }
}
```

## Pumping Methods

| Method               | When to use                                                                     |
| -------------------- | ------------------------------------------------------------------------------- |
| `pumpWidget(widget)` | Initial render — builds the widget tree for the first time                      |
| `pump()`             | Trigger a single frame rebuild (after `setState`, tap, etc.)                    |
| `pump(Duration)`     | Advance time by a specific duration (animations, debounce)                      |
| `pumpAndSettle()`    | Pump repeatedly until no pending frames — use for animations that must complete |

## Testing Images

Image decoding runs outside the test's fake-async zone, so an image test can hang. Precache
each `ImageProvider` with `precacheTestImage` (Flutter 3.50+) before pumping, instead of a
hand-rolled `tester.runAsync(() => precacheImage(...))`.

```dart
testWidgets('renders the avatar', (tester) async {
  const avatar = AssetImage('assets/avatar.png');
  await precacheTestImage(avatar);

  await tester.pumpApp(const Avatar(image: avatar));

  expect(find.byType(Image), findsOneWidget);
});
```

## Finders

| Finder                          | Use case                              | Example                                                                  |
| ------------------------------- | ------------------------------------- | ------------------------------------------------------------------------ |
| `find.text('x')`                | Find text content visible to users    | `find.text('Submit')`                                                    |
| `find.byWidget(w)`              | Find an exact widget instance         | `find.byWidget(myWidget)`                                                |
| `find.descendant(of, matching)` | Scoped search within a subtree        | `find.descendant(of: find.byType(AppBar), matching: find.text('Title'))` |

## Interactions

```dart
// Tap
await tester.tap(find.byType(ElevatedButton));
await tester.pump();

// Enter text
await tester.enterText(find.byType(TextField), 'hello@example.com');
await tester.pump();

// Drag / scroll
await tester.drag(find.byType(ListView), const Offset(0, -300));
await tester.pump();

// Long press
await tester.longPress(find.byType(ListTile));
await tester.pump();
```

Always call `pump()` (or `pumpAndSettle()`) after every interaction — widgets do not
rebuild until a frame is triggered.
