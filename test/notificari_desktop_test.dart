import 'package:flutter_test/flutter_test.dart';
import 'package:legal_management_app/desktop/notificari_desktop.dart';

void main() {
  test('schimbările se descompun pe tipuri', () {
    var s = descompuneSchimbarea('Parte nouă: EXEMPLU SRL (Apelant Pârât)');
    expect(s.tip, TipNotificare.parti);
    expect(s.eticheta, 'Parte nouă');
    expect(s.text, 'EXEMPLU SRL');
    expect(s.detaliu, 'Apelant Pârât');

    s = descompuneSchimbarea('Parte eliminată: EXEMPLU SA (Intimat)');
    expect(s.eticheta, 'Parte scoasă');

    s = descompuneSchimbarea('Cale de atac declarată: Apel (EXEMPLU SRL, 07.12.2026)');
    expect(s.tip, TipNotificare.caleAtac);
    expect(s.text, 'Apel declarat');
    expect(s.detaliu, 'EXEMPLU SRL, 07.12.2026');

    s = descompuneSchimbarea(
      'Dosarul a fost înregistrat la o nouă instanță: Curtea de Apel București (Fond)',
    );
    expect(s.tip, TipNotificare.instanta);
    expect(s.text, 'Înregistrat la Curtea de Apel București');
    expect(s.detaliu, 'Fond');

    s = descompuneSchimbarea('Termenul din 17.12.2026: Schimbat total — Admite apelul');
    expect(s.tip, TipNotificare.solutie);
    expect(s.text, 'Schimbat total — Admite apelul');
    expect(s.detaliu, 'Termenul din 17.12.2026');
  });
}
