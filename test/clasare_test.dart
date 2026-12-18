import 'package:flutter_test/flutter_test.dart';
import 'package:legal_management_app/models/dosar_model.dart';
import 'package:legal_management_app/services/clasare_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Sedinta _h(DateTime d, String sol, String sumar) => Sedinta(
  complet: 'C1',
  data: d,
  ora: '09:00',
  solutie: sol,
  solutieSumar: sumar,
  dataPronuntare: d,
  document: 'Hotarâre',
);

DosarSalvat _s(
  String inst,
  String stadiu,
  List<Sedinta> sed, {
  List<CaleAtac> cai = const [],
  String nr = '1234/299/2026',
}) => DosarSalvat(
  dosar: Dosar(
    numar: nr,
    data: DateTime(2026, 1, 5),
    institutie: inst,
    obiect: 'pretenții',
    stadiuProcesual: stadiu,
    sectie: '',
    categorie: 'Civil',
    parti: const [Parte(nume: 'Exemplu Construct SRL', calitate: 'Reclamant')],
    sedinte: sed,
    caiAtac: cai,
  ),
  adaugatLa: DateTime(2026, 1, 1),
);

void main() {
  final acum = DateTime(2026, 12, 18);

  test('„Definitivă” în soluție: propus pentru clasare', () {
    final p = propunereClasare([
      _s('TribunalulBUCURESTI', 'Apel', [
        _h(DateTime(2026, 6, 12), 'Respinge apelul', 'Respinge apelul ca nefondat. Definitivă.'),
      ]),
    ], acum);
    expect(p.tip, TipPropunere.deClasat);
    expect(p.titlu, 'Definitivă');
  });

  test('Termen de apel expirat (estimat): propus; încă în termen: așteaptă', () {
    final vechi = propunereClasare([
      _s('JudecatoriaSECTORUL2BUCURESTI', 'Fond', [
        _h(DateTime(2026, 7, 3), 'Admite', 'Admite cererea. Cu apel în 30 de zile de la comunicare.'),
      ]),
    ], acum);
    expect(vechi.tip, TipPropunere.deClasat);
    expect(vechi.titlu, 'Termenul de apel a expirat');
    // 3.07 + 45 zile (redactare+comunicare) + 30 = 16.09.2026
    expect(vechi.definitivaLa, DateTime(2026, 9, 16));

    final recent = propunereClasare([
      _s('JudecatoriaSECTORUL2BUCURESTI', 'Fond', [
        _h(DateTime(2026, 11, 10), 'Admite', 'Admite cererea. Cu apel în 30 de zile de la comunicare.'),
      ]),
    ], acum);
    expect(recent.tip, TipPropunere.asteapta);
    expect(recent.titlu, startsWith('Până la ~'));
  });

  test('Termen viitor sau cale de atac declarată: în curs', () {
    final viitor = propunereClasare([
      _s('JudecatoriaSECTORUL2BUCURESTI', 'Fond', [
        Sedinta(complet: 'C1', data: DateTime(2027, 1, 20), ora: '09:00', solutie: '', solutieSumar: ''),
      ]),
    ], acum);
    expect(viitor.tip, TipPropunere.inCurs);
    final atacat = propunereClasare([
      _s(
        'JudecatoriaSECTORUL2BUCURESTI',
        'Fond',
        [_h(DateTime(2026, 7, 3), 'Admite', 'Admite cererea. Cu apel în 30 de zile.')],
        cai: [CaleAtac(dataDeclarare: DateTime(2026, 8, 20), parteDeclaratoare: 'X', tip: 'Apel')],
      ),
    ], acum);
    expect(atacat.tip, TipPropunere.inCurs);
  });

  test('Clasatele se țin minte și se pot readuce', () async {
    SharedPreferences.setMockInitialValues({});
    final c = ClasareService.instance;
    await c.incarca();
    await c.claseaza(['1234/299/2026'], la: DateTime(2026, 12, 2));
    await c.incarca();
    expect(c.esteClasat('1234/299/2026'), isTrue);
    expect(propuneriClasare([_s('TribunalulBUCURESTI', 'Apel', [])], c.numere, acum), isEmpty);
    await c.readu(['1234/299/2026']);
    expect(c.esteClasat('1234/299/2026'), isFalse);
  });

  test('Ordonarea: numărul după an, fără dată la coadă, sens inversabil', () {
    final l = [
      [_s('TribunalulBUCURESTI', 'Fond', [], nr: '12/299/2026')],
      [_s('TribunalulBUCURESTI', 'Fond', [], nr: '9/299/2025')],
      [_s('TribunalulBUCURESTI', 'Fond', [], nr: '100/299/2026')],
    ];
    ordoneazaClasare<List<DosarSalvat>>(
      l,
      (e) => cheieOrdineClasare(OrdineClasare.numar, e),
      true,
    );
    expect([for (final e in l) e.first.dosar.numar], ['9/299/2025', '12/299/2026', '100/299/2026']);
    final date = [DateTime(2026, 3, 1), null, DateTime(2025, 1, 1)];
    ordoneazaClasare<DateTime?>(date, (d) => d, false);
    expect(date, [DateTime(2026, 3, 1), DateTime(2025, 1, 1), null]);
  });
}
