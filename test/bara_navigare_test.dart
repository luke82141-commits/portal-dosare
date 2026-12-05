import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_management_app/main.dart';
import 'package:legal_management_app/services/biblioteca_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

double _inaltimeBara(WidgetTester tester) =>
    tester.getSize(find.byType(NavigationBar)).height;

bool _barVizibila(WidgetTester tester) =>
    tester.getRect(find.byType(NavigationBar)).top <
    tester.getSize(find.byType(MaterialApp)).height - 1;

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await BibliotecaService.instance.incarca();
  });

  testWidgets(
    'La derulare în jos bara doar se micșorează, iar în sus își revine',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2000);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const LegalManagementApp());
      await tester.pumpAndSettle();
      final mare = _inaltimeBara(tester);
      expect(_barVizibila(tester), isTrue);

      // Legislația are o listă lungă de coduri.
      await tester.tap(find.byIcon(Icons.menu_book_outlined));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(_barVizibila(tester), isTrue);
      expect(_inaltimeBara(tester), lessThan(mare));

      await tester.drag(find.byType(Scrollable).first, const Offset(0, 200));
      await tester.pumpAndSettle();
      expect(_inaltimeBara(tester), mare);
    },
  );

  testWidgets(
    'Pe Căutare, lupa rotundă pornește căutarea și ascunde tastatura',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 1600);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const LegalManagementApp());
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'ex. Popescu Ion, Exemplu SRL'),
        'Cantacuzino',
      );
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(_barVizibila(tester), isTrue);

      await tester.tap(find.byTooltip('Caută'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Rezultate'), findsOneWidget);
      expect(
        FocusManager.instance.primaryFocus?.context?.widget,
        isNot(isA<EditableText>()),
      );
    },
  );

  testWidgets('Utilități arată uneltele gratuite și pe cele Pro', (
    tester,
  ) async {
    await tester.pumpWidget(const LegalManagementApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.widgets_outlined));
    await tester.pumpAndSettle();

    expect(find.text('Părți urmărite'), findsOneWidget);
    expect(
      find.text('PRO  ·  gratuit în perioada de lansare', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Rapoarte'), findsOneWidget);
    expect(find.text('Statistici'), findsOneWidget);

    await tester.tap(find.text('Părți urmărite'));
    await tester.pumpAndSettle();
    expect(find.text('Nicio parte urmărită'), findsOneWidget);

    // Bara rămâne pe ecranul deschis, cu „Utilități” aleasă.
    expect(_barVizibila(tester), isTrue);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      5,
    );

    // O filă din bară închide ecranul și duce la ea.
    await tester.tap(find.byIcon(Icons.calendar_month_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Nicio parte urmărită'), findsNothing);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      2,
    );
  });

  testWidgets('Butonul X închide foaia Utilități', (tester) async {
    await tester.pumpWidget(const LegalManagementApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.widgets_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Părți urmărite'), findsOneWidget);

    await tester.tap(find.byTooltip('Închide'));
    await tester.pumpAndSettle();
    expect(find.text('Părți urmărite'), findsNothing);
  });

  testWidgets('Înapoi închide ecranul deschis, iar bara rămâne', (
    tester,
  ) async {
    await tester.pumpWidget(const LegalManagementApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.widgets_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Părți urmărite'));
    await tester.pumpAndSettle();
    expect(find.text('Nicio parte urmărită'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Nicio parte urmărită'), findsNothing);
    expect(_barVizibila(tester), isTrue);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      0,
    );
  });

  testWidgets('Bara cu șase file încape pe un telefon îngust', (tester) async {
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const LegalManagementApp());
    await tester.pumpAndSettle();
    for (final icon in [
      Icons.bookmark_border,
      Icons.calendar_month_outlined,
      Icons.notifications_none,
    ]) {
      await tester.tap(find.byIcon(icon));
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
  });
}
