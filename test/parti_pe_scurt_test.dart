import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_management_app/main.dart';
import 'package:legal_management_app/models/dosar_model.dart';
import 'package:legal_management_app/services/biblioteca_service.dart';
import 'package:legal_management_app/widgets/dosar_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

Dosar _dosar(List<Parte> parti) => Dosar(
  numar: '123/299/2026',
  data: DateTime(2026, 1, 5),
  institutie: 'JudecatoriaSECTORUL1BUCURESTI',
  obiect: 'pretenții',
  stadiuProcesual: 'Fond',
  sectie: 'Civilă',
  categorie: 'Civil',
  parti: parti,
  sedinte: const [],
);

void main() {
  test('Părțile pe scurt: primele două, cu calitatea, și câte mai sunt', () {
    expect(_dosar(const []).partiPeScurt(), '');
    expect(
      _dosar(const [Parte(nume: 'Popescu Ion', calitate: 'Reclamant')])
          .partiPeScurt(),
      'Popescu Ion (Reclamant)',
    );
    expect(
      _dosar(const [
        Parte(nume: 'Popescu Ion', calitate: 'Reclamant'),
        Parte(nume: 'Exemplu SRL', calitate: 'Pârât'),
        Parte(nume: 'Ionescu Ana', calitate: 'Intervenient'),
        Parte(nume: ' ', calitate: 'Martor'),
      ]).partiPeScurt(),
      'Popescu Ion (Reclamant), Exemplu SRL (Pârât) +1',
    );
  });

  testWidgets('Cardul dosarului arată părțile', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DosarCardWidget(
            dosar: _dosar(const [
              Parte(nume: 'Popescu Ion', calitate: 'Reclamant'),
              Parte(nume: 'Exemplu SRL', calitate: 'Pârât'),
            ]),
          ),
        ),
      ),
    );
    expect(
      find.text('Popescu Ion (Reclamant), Exemplu SRL (Pârât)'),
      findsOneWidget,
    );
  });

  testWidgets('Fără dosare urmărite, ecranul de start arată ghidul', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await BibliotecaService.instance.incarca();
    await tester.pumpWidget(const LegalManagementApp());
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Cum funcționează'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Cum funcționează'), findsOneWidget);
    expect(find.textContaining('Termene în următoarele'), findsNothing);
  });
}
