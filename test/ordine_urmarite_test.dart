import 'package:flutter_test/flutter_test.dart';
import 'package:legal_management_app/models/dosar_model.dart';
import 'package:legal_management_app/screens/monitorizate_screen.dart';

DosarSalvat _s(String nr, DateTime? termen, {int necitite = 0}) => DosarSalvat(
  dosar: Dosar(
    numar: nr,
    data: null,
    institutie: 'X',
    obiect: '',
    stadiuProcesual: '',
    sectie: '',
    categorie: '',
    parti: const [],
    sedinte: [
      if (termen != null)
        Sedinta(
          complet: '',
          data: termen,
          ora: '',
          solutie: '',
          solutieSumar: '',
        ),
    ],
  ),
  adaugatLa: DateTime(2026),
  necitite: necitite,
);

void main() {
  test(
    'Urmărite: noutățile sus, apoi după termen, cele fără termen la final',
    () {
      final acum = DateTime(2026, 12, 6);
      final ordine = ordineUrmarite([
        _s('fara-1', null),
        _s('termen-20', DateTime(2026, 12, 20)),
        _s('nou-termen-30', DateTime(2026, 12, 30), necitite: 2),
        _s('termen-8', DateTime(2026, 12, 8)),
        _s('fara-2', null),
        _s('trecut', DateTime(2026, 11, 1)),
      ], acum: acum);
      expect(
        [for (final s in ordine) s.dosar.numar],
        [
          'nou-termen-30',
          'termen-8',
          'termen-20',
          'fara-1',
          'fara-2',
          'trecut',
        ],
      );
    },
  );

  test('Urmărite: după instanță și adăugate recent', () {
    final acum = DateTime(2026, 12, 6);
    final lista = [
      _s('b', DateTime(2026, 12, 20)),
      _s('a', DateTime(2026, 12, 9)),
    ];
    expect(
      [
        for (final s in ordineUrmarite(
          lista,
          sortare: SortareUrmarite.adaugate,
          acum: acum,
        ))
          s.dosar.numar,
      ],
      ['b', 'a'],
    );
    expect(
      [
        for (final s in ordineUrmarite(
          lista,
          sortare: SortareUrmarite.instanta,
          acum: acum,
        ))
          s.dosar.numar,
      ],
      ['a', 'b'],
    );
    final cuNou = [_s('nou', DateTime(2026, 12, 30), necitite: 1), ...lista];
    expect(
      [
        for (final s in ordineUrmarite(
          cuNou,
          sortare: SortareUrmarite.termen,
          acum: acum,
        ))
          s.dosar.numar,
      ],
      ['a', 'b', 'nou'],
    );
  });
}
