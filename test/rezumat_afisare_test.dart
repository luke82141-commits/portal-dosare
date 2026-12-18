import 'package:flutter_test/flutter_test.dart';
import 'package:legal_management_app/models/dosar_model.dart';
import 'package:legal_management_app/services/rezumat_service.dart';

Dosar _dosar(String numar) => Dosar(
  numar: numar,
  data: null,
  institutie: 'TribunalulPRAHOVA',
  obiect: 'pretenții',
  stadiuProcesual: 'Fond',
  sectie: '',
  categorie: '',
  dataModificare: null,
  parti: const [],
  sedinte: const [],
  caiAtac: const [],
);

void main() {
  test('actualizările se grupează pe dosar (după număr)', () {
    final a = _dosar('1234/299/2026');
    final b = _dosar('5678/105/2025');
    Modificare m(int ora, String t) =>
        Modificare(detectataLa: DateTime(2026, 12, 18, ora), text: t);
    final grupe = actualizariPeDosar([
      (dosar: a, modificare: m(10, 'Soluție nouă: Admite')),
      (dosar: b, modificare: m(9, 'Termen nou')),
      (dosar: a, modificare: m(8, 'Document nou')),
    ]);
    expect(grupe.length, 2);
    expect(grupe.first.dosar.numar, '1234/299/2026');
    expect(grupe.first.modificari.length, 2);
  });

  test('ziua Monitorului: ieri sau ultima zi știută din ultimele 3', () {
    final acum = DateTime(2026, 12, 21, 8); // luni
    final stiute = {
      DateTime(2026, 12, 19): <Object>[1],
    };
    expect(ziMonitorRezumat(acum, (z) => stiute[z]), DateTime(2026, 12, 19));
    expect(ziMonitorRezumat(acum, (_) => null), isNull);
  });
}
