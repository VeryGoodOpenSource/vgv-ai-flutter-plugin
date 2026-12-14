# Accessibility — Extended Examples

Detailed Flutter code examples for every category in the skill: semantics and screen reader, touch targets and dragging alternatives, focus and keyboard navigation (including the new WCAG 2.2 focus-not-obscured rules), color contrast, text scaling, animation and motion, and forms / authentication / help.

The examples in this file cover every WCAG 2.2 criterion the skill checks. Read this file when applying a fix during Phase 4.

---

## Semantics & Screen Reader — Extended Examples

### Custom Semantics for Complex Widgets

```dart
import 'package:material_ui/material_ui.dart';

/// A rating bar that provides a single semantic description
/// instead of exposing individual star icons.
class const AccessibleRatingBar({
  required final int rating,
  required final int maxRating,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Rating: $rating out of $maxRating stars',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(maxRating, (index) {
            return Icon(
              index < rating ? Icons.star : Icons.star_border,
              color: Theme.of(context).colorScheme.tertiary,
            );
          }),
        ),
      ),
    );
  }
}
```

### Cupertino Widgets Need Explicit Semantics

Cupertino widgets ship with weaker semantic defaults than their Material equivalents. Always wrap them.

```dart
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

class const AccessibleCupertinoSwitch({
  required final String label,
  required final bool value,
  required final ValueChanged<bool> onChanged,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      toggled: value,
      enabled: true,
      child: ExcludeSemantics(
        child: CupertinoSwitch(value: value, onChanged: onChanged),
      ),
    );
  }
}

class const AccessibleCupertinoSlider({
  required final String label,
  required final double value,
  required final double min,
  required final double max,
  required final ValueChanged<double> onChanged,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      value: value.toStringAsFixed(0),
      slider: true,
      child: ExcludeSemantics(
        child: CupertinoSlider(
          value: value,
          min: min,
          max: max,
          onChanged: onChanged,
        ),
      ),
    );
  }
}
```

### ExcludeSemantics never fixes redundant stops on actionable content

```dart
// WRONG — ExcludeSemantics over a row that contains a control
// It removes the whole subtree from the semantics tree, so the button is gone from
// TalkBack and VoiceOver and the action is unreachable for screen reader users.
ExcludeSemantics(
  child: Row(
    children: [
      const Text('Total'),
      const Text('42.00 USD'),
      ElevatedButton(onPressed: _submit, child: const Text('Pay now')),
    ],
  ),
)

// CORRECT — merge the static label and value pair, leave the button focusable
Row(
  children: [
    MergeSemantics(
      child: Row(children: [const Text('Total'), const Text('42.00 USD')]),
    ),
    ElevatedButton(onPressed: _submit, child: const Text('Pay now')),
  ],
)
```

### MergeSemantics: correct and incorrect usage

```dart
// CORRECT — merge a static label/value pair into one announcement
MergeSemantics(
  child: Row(
    children: [Text(label), Text(value)],
  ),
)

// WRONG — merging an interactive child folds away its role
MergeSemantics(
  child: Row(
    children: [Text(item.name), IconButton(onPressed: _delete, icon: const Icon(Icons.delete))],
  ),
)

// CORRECT — merge only the static content, keep the button independently focusable
Row(
  children: [
    MergeSemantics(child: Row(children: [Text(item.name), Text(item.subtitle)])),
    IconButton(onPressed: _delete, icon: const Icon(Icons.delete), tooltip: 'Delete ${item.name}'),
  ],
)
```

### Live Region for Async Status Updates

```dart
import 'package:material_ui/material_ui.dart';

enum UploadStatus { idle, uploading, success, error }

class const UploadStatusIndicator({required final UploadStatus status, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final icon = switch (status) {
      UploadStatus.idle => const SizedBox.shrink(),
      UploadStatus.uploading => const SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      UploadStatus.success => Icon(Icons.check_circle, color: colorScheme.primary),
      UploadStatus.error => Icon(Icons.error, color: colorScheme.error),
    };

    final label = switch (status) {
      UploadStatus.idle => '',
      UploadStatus.uploading => 'Uploading...',
      UploadStatus.success => 'Upload complete',
      UploadStatus.error => 'Upload failed',
    };

    return Semantics(
      liveRegion: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [icon, const SizedBox(width: 8), Text(label)],
      ),
    );
  }
}
```

For one-shot announcements, use `SemanticsService.sendAnnouncement`. `SemanticsService.announce` is deprecated since Flutter 3.38, which also added `sendAnnouncement`:

```dart
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

void announceAddedToCart(BuildContext context) {
  if (!MediaQuery.supportsAnnounceOf(context)) return;
  SemanticsService.sendAnnouncement(
    View.of(context),
    'Item added to cart',
    Directionality.of(context),
  );
}
```

---

## Touch Targets & Dragging Alternatives — Extended Examples

### Expanding Small Icons to Meet Minimum Size

```dart
import 'package:material_ui/material_ui.dart';

/// Wraps any small widget in a minimum 48x48 touch target.
/// 48 is the VGV recommended minimum. The WCAG 2.2 AA floor (2.5.8) is 24.
class const AccessibleTapTarget({
  required final VoidCallback onTap,
  required final String semanticLabel,
  required final Widget child,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Center(child: child),
        ),
      ),
    );
  }
}

// Usage
AccessibleTapTarget(
  onTap: _onClose,
  semanticLabel: 'Close dialog',
  child: const Icon(Icons.close, size: 16),
)
```

### Dismissible With a Non-Drag Alternative (WCAG 2.2 2.5.7)

```dart
class const AccessibleDismissibleListItem({
  required final Item item,
  required final ValueChanged<Item> onDelete,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: ValueKey(item.id),
      direction: DismissDirection.endToStart,
      background: Container(color: Theme.of(context).colorScheme.error),
      onDismissed: (_) => onDelete(item),
      child: ListTile(
        title: Text(item.name),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline),
          tooltip: 'Delete ${item.name}',
          onPressed: () => onDelete(item),
        ),
      ),
    );
  }
}
```

### Reorderable List With Up/Down Buttons (WCAG 2.2 2.5.7)

```dart
class const AccessibleReorderableList({
  required final List<Item> items,
  required final void Function(int oldIndex, int newIndex) onReorderItem,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    // onReorderItem (Flutter 3.44+) replaces the deprecated onReorder.
    // newIndex is already corrected, so drag and buttons share one handler.
    return ReorderableListView.builder(
      itemCount: items.length,
      onReorderItem: onReorderItem,
      itemBuilder: (context, index) {
        final item = items[index];
        final isFirst = index == 0;
        final isLast = index == items.length - 1;
        return ListTile(
          key: ValueKey(item.id),
          title: Text(item.name),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_upward),
                tooltip: 'Move up',
                onPressed: isFirst ? null : () => onReorderItem(index, index - 1),
              ),
              IconButton(
                icon: const Icon(Icons.arrow_downward),
                tooltip: 'Move down',
                onPressed: isLast ? null : () => onReorderItem(index, index + 1),
              ),
              const Icon(Icons.drag_handle),
            ],
          ),
        );
      },
    );
  }
}
```

### Slider With Keyboard Stepping (WCAG 2.2 2.5.7)

Material's `Slider` already responds to arrow keys. Custom slider widgets must do the same. Give a slider drawn from scratch `Semantics(slider: true, label:, value:)`. The `slider` flag sets the slider role on every platform. On Flutter 3.50+, add `role: SemanticsRole.slider` too: web and Android map it to their native slider role. iOS, macOS, Windows and Linux ignore `role` and use the flag.

```dart
class const AccessibleSlider({
  required final String label,
  required final double value,
  required final ValueChanged<double> onChanged,
  final double min = 0,
  final double max = 100,
  final double step = 1,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          icon: const Icon(Icons.remove),
          tooltip: 'Decrease ${label.toLowerCase()}',
          onPressed: value > min ? () => onChanged((value - step).clamp(min, max)) : null,
        ),
        Expanded(
          child: Semantics(
            label: label,
            value: value.toStringAsFixed(0),
            slider: true,
            child: Slider(value: value, min: min, max: max, onChanged: onChanged),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.add),
          tooltip: 'Increase ${label.toLowerCase()}',
          onPressed: value < max ? () => onChanged((value + step).clamp(min, max)) : null,
        ),
      ],
    );
  }
}
```

---

## Focus & Keyboard — Extended Examples

### Custom Focus Traversal for a Form

```dart
import 'package:material_ui/material_ui.dart';

class AccessibleForm extends StatelessWidget {
  const AccessibleForm({super.key});

  @override
  Widget build(BuildContext context) {
    return FocusTraversalGroup(
      policy: OrderedTraversalPolicy(),
      child: Column(
        children: [
          FocusTraversalOrder(
            order: const NumericFocusOrder(1),
            child: TextFormField(
              decoration: const InputDecoration(labelText: 'Email'),
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              textInputAction: TextInputAction.next,
            ),
          ),
          const SizedBox(height: 16),
          FocusTraversalOrder(
            order: const NumericFocusOrder(2),
            child: TextFormField(
              decoration: const InputDecoration(labelText: 'Password'),
              obscureText: true,
              autofillHints: const [AutofillHints.password],
              textInputAction: TextInputAction.done,
            ),
          ),
          const SizedBox(height: 24),
          FocusTraversalOrder(
            order: const NumericFocusOrder(3),
            child: ElevatedButton(
              onPressed: () {},
              child: const Text('Sign In'),
            ),
          ),
        ],
      ),
    );
  }
}
```

### Focus Not Obscured: ensureVisible on Sticky-Header Layouts (WCAG 2.2 2.4.11)

```dart
class const FocusEnsureVisibleField({
  required final String label,
  required final double stickyHeaderHeight,
  super.key,
}) extends StatefulWidget {
  @override
  State<FocusEnsureVisibleField> createState() => _FocusEnsureVisibleFieldState();
}

class _FocusEnsureVisibleFieldState extends State<FocusEnsureVisibleField> {
  final _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_handleFocus);
  }

  void _handleFocus() {
    if (_focusNode.hasFocus) {
      Scrollable.ensureVisible(
        context,
        alignment: 0.5,
        duration: const Duration(milliseconds: 200),
      );
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocus);
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Reserve space below the sticky header so the focused field clears it.
      padding: EdgeInsets.only(top: widget.stickyHeaderHeight + 8),
      child: TextField(
        focusNode: _focusNode,
        decoration: InputDecoration(labelText: widget.label),
      ),
    );
  }
}
```

### Focus Appearance at AAA (WCAG 2.2 2.4.13)

```dart
class const FocusAppearanceWrap({
  required final VoidCallback onPressed,
  required final Widget child,
  super.key,
}) extends StatefulWidget {
  @override
  State<FocusAppearanceWrap> createState() => _FocusAppearanceWrapState();
}

class _FocusAppearanceWrapState extends State<FocusAppearanceWrap> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FocusableActionDetector(
      onFocusChange: (hasFocus) => setState(() => _focused = hasFocus),
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onPressed();
            return null;
          },
        ),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 100),
          decoration: BoxDecoration(
            border: Border.all(
              width: _focused ? 2 : 0,
              color: _focused ? scheme.primary : Colors.transparent,
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}
```

---

## Color Contrast — Extended Examples

### Contrast-Safe Theme

```dart
import 'package:material_ui/material_ui.dart';

abstract class AppColors {
  static const blue800 = Color(0xFF1565C0);
  static const teal800 = Color(0xFF00695C);
  static const red900 = Color(0xFFB71C1C);
  static const white = Color(0xFFFFFFFF);
  static const grey900 = Color(0xFF212121);
}

ThemeData buildAccessibleTheme() {
  const colorScheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.blue800,
    onPrimary: AppColors.white,     // 8.6:1 on primary
    secondary: AppColors.teal800,
    onSecondary: AppColors.white,   // 7.1:1 on secondary
    error: AppColors.red900,
    onError: AppColors.white,       // 7.8:1 on error
    surface: AppColors.white,
    onSurface: AppColors.grey900,   // 16:1 on white
  );

  return ThemeData(
    colorScheme: colorScheme,
    textTheme: const TextTheme(
      bodyLarge: TextStyle(fontSize: 16, height: 1.5),
      bodyMedium: TextStyle(fontSize: 14, height: 1.5),
    ),
  );
}
```

### Status Indicators Without Color Dependency

```dart
class const AccessibleStatusBadge({required final TaskStatus status, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final (icon, label, color) = switch (status) {
      TaskStatus.pending => (Icons.hourglass_empty, 'Pending', colorScheme.tertiary),
      TaskStatus.active => (Icons.play_circle, 'Active', colorScheme.primary),
      TaskStatus.complete => (Icons.check_circle, 'Complete', colorScheme.secondary),
      TaskStatus.error => (Icons.error, 'Error', colorScheme.error),
    };

    // Color is never the sole indicator. Icon + label always present.
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 4),
        Text(label),
      ],
    );
  }
}

enum TaskStatus { pending, active, complete, error }
```

---

## Text Scaling — Extended Examples

### Adaptive Card Layout (Holds at 2x Android, 3x iOS)

```dart
class const AdaptiveInfoCard({
  required final String title,
  required final String description,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // No fixed height. Text grows freely.
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            // ConstrainedBox with minHeight, never fixed height.
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: Text(
                description,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
```

---

## Animation & Motion — Extended Examples

### Animated Page Transition Respecting Reduced Motion

```dart
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

@TypedGoRoute<DetailsPageRoute>(
  name: 'details',
  path: '/details',
)
@immutable
class DetailsPageRoute extends GoRouteData with $DetailsPageRoute {
  const DetailsPageRoute();

  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) {
    if (MediaQuery.disableAnimationsOf(context)) {
      // Instant page change
      return NoTransitionPage(key: state.pageKey, child: const DetailsPage());
    }
    // Flutter 3.50+: Reduce Motion swaps the platform slide for a short fade.
    if (MediaQuery.reduceMotionOf(context)) {
      return CustomTransitionPage(
        key: state.pageKey,
        child: const DetailsPage(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      );
    }
    return MaterialPage(key: state.pageKey, child: const DetailsPage());
  }
}
```

### Hero Animation With Reduced-Motion Support

```dart
class const AccessibleHero({required final Object tag, required final Widget child, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    // Flutter 3.50+: iOS Reduce Motion sets reduceMotion, not disableAnimations.
    if (MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.reduceMotionOf(context)) {
      return child;
    }
    return Hero(tag: tag, child: child);
  }
}
```

---

## Forms, Authentication, and Help — Extended Examples

### Redundant Entry: Prefill From Bloc State (WCAG 2.2 3.3.7)

```dart
class CheckoutEmailField extends StatelessWidget {
  const CheckoutEmailField({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CheckoutBloc, CheckoutState>(
      buildWhen: (prev, next) => prev.email != next.email,
      builder: (context, state) {
        return TextField(
          controller: TextEditingController(text: state.email),
          decoration: const InputDecoration(labelText: 'Email'),
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          onChanged: (v) => context.read<CheckoutBloc>().add(EmailChanged(v)),
        );
      },
    );
  }
}
```

### Accessible Authentication: Allow Paste, Support Password Managers (WCAG 2.2 3.3.8)

```dart
class const AccessiblePasswordField({required final TextEditingController controller, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      obscureText: true,
      // Default is true. Do not override to false. Paste must work.
      enableInteractiveSelection: true,
      autofillHints: const [AutofillHints.password],
      decoration: const InputDecoration(labelText: 'Password'),
    );
  }
}
```

### Consistent Help: Shared Help Action (WCAG 2.2 3.2.6)

```dart
/// Use this widget on every Scaffold's appBar.actions so the help button
/// always appears in the same relative position across screens.
class ConsistentHelpAction extends StatelessWidget {
  const ConsistentHelpAction({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.help_outline),
      tooltip: 'Help',
      onPressed: () => const HelpPageRoute().go(context),
    );
  }
}
```

---

## Test Helpers

`pumpApp` and `tester.l10n` come from `test/helpers/helpers.dart` (see the testing skill).

### Asserting a Semantic Label Is Present

```dart
testWidgets('Close button announces its purpose', (tester) async {
  await tester.pumpApp(const _Subject());
  expect(find.bySemanticsLabel(tester.l10n.closeDialogLabel), findsOneWidget);
});
```

### Asserting Target Size at AA (WCAG 2.2 2.5.8)

```dart
testWidgets('Icon buttons are >= 24 dp on each axis', (tester) async {
  await tester.pumpApp(const _Subject());
  final size = tester.getSize(find.byIcon(Icons.close).hitTestable());
  expect(size.width, greaterThanOrEqualTo(24));
  expect(size.height, greaterThanOrEqualTo(24));
});
```

### Asserting Drag Operations Have Alternatives (WCAG 2.2 2.5.7)

```dart
testWidgets('Dismissible exposes a delete button', (tester) async {
  await tester.pumpApp(const _Subject());
  expect(find.byTooltip(tester.l10n.deleteItemTooltip('Item one')), findsOneWidget);
});
```

### Asserting Animations Respect disableAnimations

```dart
testWidgets('Hero is skipped when disableAnimations is true', (tester) async {
  await tester.pumpApp(
    const MediaQuery(
      data: MediaQueryData(accessibleNavigation: true, disableAnimations: true),
      child: _Subject(),
    ),
  );
  expect(find.byType(Hero), findsNothing);
});
```
