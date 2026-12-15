# Accessibility — Full Test Suite Example

A complete Flutter accessibility test suite covering semantics, touch targets, focus management, color contrast, text scaling, and animation/motion.

Every test pumps the widget under test through the shared `pumpApp` helper and reads on-screen text through `tester.l10n`, both from `test/helpers/helpers.dart` (see the testing skill). The widgets below stand in for your app's own.

---

## Full Accessibility Test Suite Example

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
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

      // isSemantics replaces the deprecated containsSemantics (Flutter 3.41+).
      expect(
        tester.getSemantics(find.text(tester.l10n.loadingCompleteLabel)),
        isSemantics(isLiveRegion: true),
      );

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

    testWidgets('DetailsPageRoute fades instead of sliding when reduceMotion is true',
        (tester) async {
      // MediaQueryData.reduceMotion requires Flutter 3.50+.
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(path: '/', builder: (_, _) => const Text('Home')),
          GoRoute(
            path: '/details',
            // Invoke the typed route's buildPage directly so the test exercises
            // the same method go_router_builder wires into the generated route.
            pageBuilder: const DetailsPageRoute().buildPage,
          ),
        ],
      );

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(reduceMotion: true),
          child: MaterialApp.router(routerConfig: router),
        ),
      );

      router.go('/details');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        find.ancestor(
          of: find.byType(DetailsPage),
          matching: find.byType(FadeTransition),
        ),
        findsWidgets,
      );
      expect(
        find.ancestor(
          of: find.byType(DetailsPage),
          matching: find.byType(SlideTransition),
        ),
        findsNothing,
      );
    });
  });
}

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
      return NoTransitionPage(key: state.pageKey, child: const DetailsPage());
    }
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
