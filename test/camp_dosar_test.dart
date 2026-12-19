import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_management_app/widgets/camp_dosar.dart';

void main() {
  const toate = [
    (numar: '1234/299/2026', parti: 'Exemplu Construct SRL (Reclamant)'),
    (numar: '5678/3/2025', parti: 'Popescu Ion (Pârât)'),
    (numar: '99/1234/2024', parti: 'Ionescu Maria (Apelant)'),
  ];

  test('numărul care începe cu textul vine primul, apoi conține, apoi părțile', () {
    expect(sugestiiDosar('1234', toate).map((d) => d.numar), ['1234/299/2026', '99/1234/2024']);
    expect(sugestiiDosar('popescu', toate).map((d) => d.numar), ['5678/3/2025']);
    expect(sugestiiDosar('', toate).length, 3);
    expect(sugestiiDosar('nimic', toate), isEmpty);
  });

  testWidgets('se poate scrie un număr care nu e în listă', (tester) async {
    var ales = '';
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: CampDosar(valoare: '', onChanged: (v) => ales = v)),
    ));
    await tester.enterText(find.byType(TextField), ' 42/2/2026 ');
    expect(ales, '42/2/2026');
  });
}
