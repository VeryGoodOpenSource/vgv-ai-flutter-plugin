# UI Package — Reference

Concrete examples and step-by-step workflows for the UI Package skill.

---

## ThemeExtension Key Classes

| Class                                           | Purpose                                                                                           |
| ----------------------------------------------- | ------------------------------------------------------------------------------------------------- |
| `AppColors extends ThemeExtension<AppColors>`   | Custom color tokens beyond `ColorScheme` (success, warning, info + on-variants)                   |
| `AppSpacing extends ThemeExtension<AppSpacing>` | Spacing scale (xxs through xxlg) with `copyWith` and `lerp`                                       |
| `AppTheme`                                      | Composes `ThemeData` with `ColorScheme.fromSeed` + custom extensions, for light and dark variants |
| `AppThemeBuildContext` extension                | Shorthand `context.appColors` and `context.appSpacing`                                            |

Every `ThemeExtension` must implement `copyWith` and `lerp` for theme animation support. These are `ThemeExtension`s rather than the app-level `abstract class` statics in VGE
`development/ui/theming.md` on purpose: a reusable UI package needs tokens that swap per theme and lerp.

An extension that is not registered on `ThemeData.extensions` is invisible to
`Theme.of(context)`, so registration and the accessor are one step, not two:

```dart
abstract class AppTheme {
  static ThemeData get light => ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: _seedColor),
        extensions: const <ThemeExtension<dynamic>>[
          AppColors.light,
          AppSpacing(),
        ],
      );

  static ThemeData get dark => ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: _seedColor,
          brightness: Brightness.dark,
        ),
        extensions: const <ThemeExtension<dynamic>>[
          AppColors.dark,
          AppSpacing(),
        ],
      );

  static const _seedColor = Color(0xFF6750A4);
}

extension AppThemeBuildContext on BuildContext {
  /// Custom color tokens Material's [ColorScheme] does not provide.
  AppColors get appColors => Theme.of(this).extension<AppColors>()!;

  /// The package's spacing scale.
  AppSpacing get appSpacing => Theme.of(this).extension<AppSpacing>()!;
}
```

Widgets read `primary`, `onPrimary`, `surface` and `onSurface` from
`Theme.of(context).colorScheme` — never from a custom token class, which would give
those roles two sources of truth.

## Test Helper

```dart
extension PumpApp on WidgetTester {
  Future<void> pumpApp(
    Widget widget, {
    ThemeData? theme,
  }) {
    return pumpWidget(
      MaterialApp(
        theme: theme ?? AppTheme.light,
        home: Scaffold(body: widget),
      ),
    );
  }
}
```

## Barrel File Example

```dart
/// My UI — a custom Flutter widget library built on Material.
library;

export 'package:material_ui/material_ui.dart';

export 'src/extensions/extensions.dart';
export 'src/theme/theme.dart';
export 'src/widgets/widgets.dart';
```

Each folder has its own barrel, for example `lib/src/widgets/widgets.dart`:

```dart
export 'app_button.dart';
export 'app_card.dart';
export 'app_text_field.dart';
```

## Migrating an Existing Package to `material_ui`

Switching the barrel from `package:flutter/material.dart` to `package:material_ui/material_ui.dart`
is a breaking change for consumers. Class names stay the same, but the types come from a different
library, so a `ColorScheme` or `TextTheme` from one is not assignable to the other.

1. Run `dart fix --apply --code=migrate_design_widgets` in the package
2. Add `material_ui: ^1.11.1` to `pubspec.yaml` if the fix did not (`flutter pub add material_ui`).
   It requires Flutter 3.47 or newer, so raise the `environment` bound to
   `flutter: ">=3.47.0"` and `sdk: ^3.13.0` at least
3. Release the change as a new major version of the package
4. Consuming apps that still have unmigrated dependencies wrap their tree in
   `MaterialUiCompatibilityBridge` inside `MaterialApp.builder`; it passes `Theme` and
   `MaterialLocalizations` down but cannot fix type mismatches in a dependency's public API.
   The bridge is itself `@Deprecated` as a temporary migration utility, so remove it once every
   dependency imports `package:material_ui`

## Widgetbook Catalog

### Key Concepts

- **Use cases**: top-level functions annotated with `@widgetbook.UseCase(name:, type:)`, one file per widget in `use_cases/`
- **Use-case decorator**: a `UseCaseDecorator` widget that wraps every use case with a consistent background
- **App builder**: a custom `appBuilder` on the default `Widgetbook` constructor that returns `material_ui`'s `MaterialApp`. Never use `Widgetbook.material`: its default app builder creates a `package:flutter/material.dart` `MaterialApp`, so use cases such as a text field find no `material_ui` `MaterialLocalizations` and fail `debugCheckHasMaterialLocalizations`
- **Theme addon**: the generic `ThemeAddon<ThemeData>` wired to `AppTheme.light` and `AppTheme.dark`, with a `themeBuilder` that wraps the child in `material_ui`'s `Theme`. Never use `MaterialThemeAddon`: it expects `ThemeData` from `package:flutter/material.dart`, which is a different type
- **Code generation**: Widgetbook uses `build_runner` to scan annotations and generate `widgetbook.directories.g.dart`

```dart
import 'package:my_ui/my_ui.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import 'widgetbook.directories.g.dart';

void main() => runApp(const WidgetbookApp());

@widgetbook.App()
class WidgetbookApp extends StatelessWidget {
  const WidgetbookApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Widgetbook(
      directories: directories,
      appBuilder: (context, child) => MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Material(child: child),
      ),
      addons: [
        ThemeAddon<ThemeData>(
          themes: [
            WidgetbookTheme(name: 'Light', data: AppTheme.light),
            WidgetbookTheme(name: 'Dark', data: AppTheme.dark),
          ],
          themeBuilder: (context, theme, child) =>
              Theme(data: theme, child: child),
        ),
      ],
    );
  }
}
```

### Commands

| Command                                         | Purpose                                                          |
| ----------------------------------------------- | ---------------------------------------------------------------- |
| `cd widgetbook && dart run build_runner build`  | Regenerate use-case directories after adding/modifying use cases |
| `cd widgetbook && flutter run -d chrome`        | Run the catalog locally                                          |

## Common Workflows

### Adding a New Widget

1. Create `lib/src/widgets/app_<name>.dart` with a `const` constructor and documentation
2. Compose Material widgets internally; read custom tokens via `context.appColors` / `context.appSpacing`
3. Export the file from the folder barrel (`lib/src/widgets/widgets.dart`)
4. Create `test/src/widgets/app_<name>_test.dart` with widget tests
5. Add use cases in `widgetbook/lib/widgetbook/use_cases/app_<name>.dart` covering all variants
6. Re-run `dart run build_runner build` in `widgetbook/`

### Adding a New Custom Token

1. Add the token to the appropriate `ThemeExtension` class (`AppColors` or `AppSpacing`)
2. Update `copyWith` and `lerp` methods
3. Update `AppTheme.light` and `AppTheme.dark` to include the new token value
4. Update existing tests that construct the extension directly
5. Use the new token in widgets via the `BuildContext` extension
