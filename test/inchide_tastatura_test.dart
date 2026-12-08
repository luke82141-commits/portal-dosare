import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_management_app/widgets/inchide_tastatura.dart';

void main() {
  Widget ecran() => MaterialApp(
        builder: (context, child) => InchideTastatura(child: child!),
        home: Scaffold(
          body: ListView(
            children: [
              const TextField(),
              for (var i = 0; i < 40; i++) SizedBox(height: 60, child: Text('rând $i')),
            ],
          ),
        ),
      );

  bool areFocus(WidgetTester tester) =>
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus;

  testWidgets('O atingere în afara câmpului închide tastatura', (tester) async {
    await tester.pumpWidget(ecran());
    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(areFocus(tester), isTrue);
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.tap(find.text('rând 3'));
    await tester.pump();
    expect(areFocus(tester), isFalse);
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('Atingerea câmpului nu închide tastatura', (tester) async {
    await tester.pumpWidget(ecran());
    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(areFocus(tester), isTrue);
  });

  testWidgets('Derularea cu degetul închide tastatura', (tester) async {
    await tester.pumpWidget(ecran());
    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.context?.widget, isNot(isA<EditableText>()));
    expect(tester.testTextInput.isVisible, isFalse);
  });
}
