import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_management_app/desktop/filtre_urmarite.dart';
import 'package:legal_management_app/models/dosar_model.dart';
import 'package:legal_management_app/services/client_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

DosarSalvat _s(String numar, String institutie, String stadiu, {DateTime? data}) => DosarSalvat(
  dosar: Dosar(
    numar: numar,
    data: data,
    institutie: institutie,
    obiect: 'pretenții',
    stadiuProcesual: stadiu,
    sectie: 'Civil',
    categorie: 'Civil',
    parti: const [
      Parte(nume: 'Exemplu Construct SRL', calitate: 'Reclamant'),
      Parte(nume: 'Popescu Ion', calitate: 'Pârât'),
    ],
    sedinte: const [],
  ),
  adaugatLa: DateTime(2026, 1, 1),
  ultimaVerificare: DateTime(2026, 1, 1),
);

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ClientService.instance.incarca();
  });

  test('anul vine din numărul dosarului', () {
    expect(anulDosarului(_s('1234/299/2026', 'J', 'Fond').dosar), 2026);
    expect(anulDosarului(_s('55/2/2019/a1', 'J', 'Fond').dosar), 2019);
    expect(anulDosarului(_s('fara-an', 'J', 'Fond', data: DateTime(2021, 5, 1)).dosar), 2021);
  });

  test('filtrele se combină: OR în același criteriu, AND între criterii', () {
    final dosare = [
      _s('1/299/2026', 'JudecatoriaSECTORUL1BUCURESTI', 'Fond'),
      _s('2/3/2025', 'TribunalulBUCURESTI', 'Apel'),
      _s('3/299/2024', 'JudecatoriaSECTORUL1BUCURESTI', 'Apel'),
    ];
    final c = criterii([for (final s in dosare) anulDosarului(s.dosar)!], ClientService.instance);
    final f = FiltreUrmarite();
    final instanta = c.firstWhere((x) => x.titlu == 'Instanța');
    final stadiu = c.firstWhere((x) => x.titlu == 'Stadiu');
    final an = c.firstWhere((x) => x.titlu == 'Data dosarului');
    List<String> rezultat() => [
      for (final s in dosare)
        if (f.potriveste(s, c)) s.dosar.numar,
    ];

    expect(rezultat(), hasLength(3));
    f.din(instanta).addAll(instanta.chei(dosare[0]) + instanta.chei(dosare[1]));
    expect(rezultat(), hasLength(3));
    f.din(stadiu).add('Apel');
    expect(rezultat(), ['2/3/2025', '3/299/2024']);
    f.din(an).addAll({'2026', '2025'});
    expect(rezultat(), ['2/3/2025']);
    f.sterge();
    f.perioada = DateTimeRange(start: DateTime(2020), end: DateTime(2020, 12, 31));
    expect(rezultat(), isEmpty, reason: 'fără dată de înregistrare nu intră în perioadă');
  });

  test('anii vechi se strâng într-o singură bifă', () {
    final ani = [2026, 2025, 2024, 2023, 2022, 2021, 2020];
    final an = criterii(ani, ClientService.instance).firstWhere((x) => x.titlu == 'Data dosarului');
    expect(an.chei(_s('1/1/2022', 'J', 'Fond')), ['2022']);
    expect(an.chei(_s('1/1/2020', 'J', 'Fond')), ['vechi']);
    expect(an.eticheta('vechi'), '2021 și mai vechi');
  });

  test('părțile: doar din dosarele care trec de celelalte filtre', () {
    final toate = criterii(const [], ClientService.instance);
    final parti = toate.firstWhere((x) => x.titlu == 'Părți');
    final s = _s('9/299/2026', 'J', 'Fond');
    final k = parti.chei(s);
    expect(k, isNotEmpty);
    expect(parti.eticheta(k.first), isNot(contains('  ')));
    expect(parti.depinde.map((x) => x.titlu), isNot(contains('Părți')));
    expect(parti.depinde.length, toate.length - 1);
  });

  test('completul: al următorului termen, altfel al ultimei ședințe', () {
    Sedinta sed(String c, DateTime d) =>
        Sedinta(complet: c, data: d, ora: '09:00', solutie: '', solutieSumar: '');
    Dosar d(List<Sedinta> s) => Dosar(
      numar: '1/299/2026',
      data: null,
      institutie: 'JudecatoriaPLOIESTI',
      obiect: '',
      stadiuProcesual: 'Fond',
      sectie: '',
      categorie: '',
      parti: const [],
      sedinte: s,
    );
    final acum = DateTime(2026, 12, 17);
    final viitor = d([sed('C3', DateTime(2026, 11, 2)), sed('C9', DateTime(2027, 1, 8))]);
    final trecut = d([sed('C3', DateTime(2026, 11, 2)), sed('C1', DateTime(2026, 6, 2))]);
    expect(etichetaComplet(completulDosarului(viitor, acum)!), startsWith('C9 · '));
    expect(etichetaComplet(completulDosarului(trecut, acum)!), startsWith('C3 · '));
    expect(completulDosarului(d(const []), acum), isNull);
  });
}
