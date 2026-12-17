import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_management_app/theme/app_theme.dart';
import 'package:legal_management_app/theme/tema_service.dart';
import 'package:legal_management_app/widgets/comutator_tema.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() => TemaService.instance.alege(false));

  test('alegerea se salvează și se citește la pornire', () async {
    SharedPreferences.setMockInitialValues({});
    await TemaService.instance.incarca();
    expect(temaNoapte, isFalse);
    await TemaService.instance.comuta();
    expect(temaNoapte, isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('tema_v1'), 'noapte');

    SharedPreferences.setMockInitialValues({'tema_v1': 'zi'});
    await TemaService.instance.incarca();
    expect(temaNoapte, isFalse);
  });

  test('culorile se schimbă cu tema', () async {
    await TemaService.instance.alege(false);
    final zi = AppColors.surface;
    await TemaService.instance.alege(true);
    expect(AppColors.surface, isNot(zi));
    expect(construiesteTema().colorScheme.brightness, Brightness.dark);
  });

  testWidgets('butonul soare/lună comută tema și redesenează ecranul', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await TemaService.instance.alege(false);
    await tester.pumpWidget(
      ReconstruiesteLaTema(
        child: Builder(
          builder: (_) => MaterialApp(
            theme: construiesteTema(),
            home: Scaffold(
              body: Column(
                children: [
                  const ComutatorTema(),
                  Container(key: const Key('c'), color: AppColors.card, width: 10, height: 10),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    Color culoare() => (tester.widget<Container>(find.byKey(const Key('c'))).color)!;
    final zi = culoare();
    await tester.tap(find.byTooltip('Temă de noapte'));
    await tester.pumpAndSettle();
    expect(temaNoapte, isTrue);
    expect(culoare(), isNot(zi));
    await tester.tap(find.byTooltip('Temă de zi'));
    await tester.pumpAndSettle();
    expect(culoare(), zi);
  });
}
