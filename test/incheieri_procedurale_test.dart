import 'package:flutter_test/flutter_test.dart';
import 'package:legal_management_app/models/dosar_model.dart';
import 'package:legal_management_app/services/raport_service.dart';

Sedinta _s(String solutie, String sumar, {String document = 'Încheiere'}) => Sedinta(
  complet: 'C1',
  data: DateTime(2026, 5, 4),
  ora: '09:00',
  solutie: solutie,
  solutieSumar: sumar,
  document: document,
  dataPronuntare: DateTime(2026, 5, 4),
);

void main() {
  test('preschimbarea termenului nu e hotărâre', () {
    final s = _s(
      'Admite',
      'Admite sesizarea din oficiu privind preschimbarea termenului de judecată.',
    );
    expect(tipSolutie(s), TipSolutie.alta);
    expect(esteHotarare(s), isFalse);
    expect(numeSolutieDetaliat(s), 'Preschimbarea termenului');
  });

  test('cererea de recuzare respinsă nu e hotărâre', () {
    final s = _s('', 'Respinge cererea de recuzare formulată de petentă.');
    expect(esteHotarare(s), isFalse);
    expect(numeSolutieDetaliat(s), 'Recuzare');
  });

  test('soluția pe fond rămâne hotărâre chiar dacă pomenește ajutorul public la final', () {
    final s = _s(
      'Admite',
      'Admite acțiunea formulată de reclamantă în contradictoriu cu pârâta Exemplu Construct SRL. '
          'Obligă pârâta la plată. Respinge cererea de ajutor public judiciar.',
      document: 'Hotarâre',
    );
    expect(tipSolutie(s), TipSolutie.admite);
    expect(esteHotarare(s), isTrue);
  });

  test('apelul admis rămâne admitere', () {
    final s = _s('Admite', 'Admite apelul. Schimbă în tot sentința apelată.', document: 'Decizie');
    expect(tipSolutie(s), TipSolutie.admite);
  });
}
