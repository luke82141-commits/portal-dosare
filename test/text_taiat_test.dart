import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_management_app/desktop/stil.dart';

void main() {
  Future<void> pune(WidgetTester t, String text) => t.pumpWidget(
    MaterialApp(
      home: Scaffold(body: SizedBox(width: 120, child: TextTaiat(text))),
    ),
  );

  testWidgets('textul tăiat are tooltip cu textul întreg', (t) async {
    await pune(t, 'Inspectoratul pentru Situații de Urgență Crișana al Județului Bihor');
    expect(find.byType(Tooltip), findsOneWidget);
    await pune(t, 'ISU');
    expect(find.byType(Tooltip), findsNothing);
  });
}
