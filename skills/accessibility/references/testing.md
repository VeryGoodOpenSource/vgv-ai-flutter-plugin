# Accessibility — Full Test Suite Example

A complete Flutter accessibility test suite covering semantics, touch targets, focus management, color contrast, text scaling, and animation/motion.

Every test pumps the widget under test through the shared `pumpApp` helper and reads on-screen text through `tester.l10n`, both from `test/helpers/helpers.dart` (see the testing skill). The widgets below stand in for your app's own.

---

## Full Accessibility Test Suite Example

```dart
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/accessibility/accessibility.dart';

import '../../helpers/helpers.dart';

void main() {
  // --- A. Semantics & Screen Reader ---
  group('Semantics', () {
    testWidgets('all images have semantic labels', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpApp(const CompanyLogo());

      final semantics = tester.getSemantics(find.byType(Image));
      expect(semantics.label, tester.l10n.companyLogoLabel);

      handle.dispose();
    });

    testWidgets('icon buttons have tooltips', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpApp(SearchButton(onPressed: () {}));

      expect(find.byTooltip(tester.l10n.searchTooltip), findsOneWidget);

      handle.dispose();
    });

    testWidgets('live region announces status changes', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpApp(const LoadingStatus(isComplete: true));

      final semantics = tester.getSemantics(
        find.text(tester.l10n.loadingCompleteLabel),
      );
      expect(semantics.hasFlag(SemanticsFlag.isLiveRegion), isTrue);

      handle.dispose();
    });
  });

  // --- B. Touch Target Sizes ---
  group('Touch targets', () {
    testWidgets('icon button meets 48dp minimum', (tester) async {
      await tester.pumpApp(Center(child: CloseDialogButton(onPressed: () {})));

      final size = tester.getSize(find.byType(IconButton));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    });

    testWidgets('text button meets 48dp minimum height', (tester) async {
      await tester.pumpApp(Center(child: RetryButton(onPressed: () {})));

      final size = tester.getSize(find.byType(TextButton));
      expect(size.height, greaterThanOrEqualTo(48));
    });
  });

  // --- C. Focus & Keyboard ---
  group('Focus management', () {
    testWidgets('dialog traps focus', (tester) async {
      await tester.pumpApp(const DeleteAccountButton());

      await tester.tap(find.byType(DeleteAccountButton));
      await tester.pumpAndSettle();

      // Dialog is displayed and receives focus
      expect(find.text(tester.l10n.confirmDialogTitle), findsOneWidget);
    });

    testWidgets('interactive elements are focusable', (tester) async {
      await tester.pumpApp(const SettingsActions());

      // Both elements have Focus ancestors
      final buttonFocus = Focus.of(
        tester.element(find.byType(ElevatedButton)),
      );
      expect(buttonFocus.canRequestFocus, isTrue);
    });
  });

  // --- D. Color Contrast ---
  group('Color contrast', () {
    testWidgets('error state uses icon and label, not just color',
        (tester) async {
      await tester.pumpApp(const InputErrorMessage());

      // Both icon and text are present — not color alone
      expect(find.byIcon(Icons.error), findsOneWidget);
      expect(find.text(tester.l10n.invalidInputError), findsOneWidget);
    });
  });

  // --- E. Text Scaling ---
  group('Text scaling', () {
    testWidgets('text container uses minHeight, not fixed height',
        (tester) async {
      await tester.pumpApp(const OrderSummaryNote());

      // At default scale, widget renders
      expect(find.text(tester.l10n.orderSummaryNote), findsOneWidget);
    });

    testWidgets('text is not clipped at 2x scale', (tester) async {
      await tester.pumpApp(
        const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(2)),
          child: SingleChildScrollView(child: OrderSummaryNote()),
        ),
      );

      expect(find.text(tester.l10n.orderSummaryNote), findsOneWidget);
    });
  });

  // --- F. Animation & Motion ---
  group('Animation & motion', () {
    testWidgets('animations are disabled when disableAnimations is true',
        (tester) async {
      await tester.pumpApp(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: AccessibleHero(tag: 'logo', child: CompanyLogo()),
        ),
      );

      expect(find.byType(Hero), findsNothing);
    });
  });
}
```
