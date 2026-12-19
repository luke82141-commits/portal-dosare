import 'package:flutter_test/flutter_test.dart';
import 'package:legal_management_app/models/dosar_model.dart';
import 'package:legal_management_app/services/client_service.dart';
import 'package:legal_management_app/services/statistica_personalizata.dart';
import 'package:legal_management_app/services/raport_service.dart'
    show numeSolutieDetaliat, tipSolutie, TipSolutie;
import 'package:shared_preferences/shared_preferences.dart';

Sedinta _t(DateTime d, [String sol = '']) =>
    Sedinta(complet: 'C1', data: d, ora: '09:00', solutie: sol, solutieSumar: '');

DosarSalvat _s(String nr, String inst, List<Parte> parti, List<Sedinta> sed, {DateTime? data}) =>
    DosarSalvat(
      dosar: Dosar(
        numar: nr,
        data: data ?? DateTime(2025, 1, 10),
        institutie: inst,
        obiect: 'pretenții',
        stadiuProcesual: 'Fond',
        sectie: '',
        categorie: 'Civil',
        parti: parti,
        sedinte: sed,
      ),
      adaugatLa: DateTime(2026, 1, 1),
      ultimaVerificare: DateTime(2026, 1, 1),
    );

const _ex = 'Exemplu Construct SRL';

void main() {
  test('„Alte soluții” se desface pe soluțiile date efectiv', () {
    Sedinta h(String sol) =>
        Sedinta(complet: 'C1', data: DateTime(2026), ora: '', solutie: sol, solutieSumar: '');
    expect(numeSolutieDetaliat(h('Declină competenţa')), 'Declinare competență');
    expect(numeSolutieDetaliat(h('Suspendă judecata')), 'Suspendare');
    expect(numeSolutieDetaliat(h('Anulează cererea')), 'Anulare cerere');
    expect(numeSolutieDetaliat(h('Ia act de renunţare')), 'Renunțare la judecată');
    expect(numeSolutieDetaliat(h('ADMITE EXCEPŢIA ALTCEVA ceva')), 'Admite excepția');
    expect(numeSolutieDetaliat(h('Ridică excepția ceva')), 'Ridică excepția ceva');
    expect(
      numeSolutieDetaliat(h('Admite excepţia necompetenţei. Declină competenţa în favoarea X.')),
      'Declinare competență',
    );
    expect(tipSolutie(h('Admite, în parte, cererea')), TipSolutie.admiteInParte);
    expect(tipSolutie(h('Nefondat')), TipSolutie.respinge);
    expect(tipSolutie(h('Admite excepţia necompetenţei')), TipSolutie.alta);
    Sedinta d(String sol, String sum) =>
        Sedinta(complet: 'C1', data: DateTime(2026), ora: '', solutie: sol, solutieSumar: sum);
    expect(
      tipSolutie(d('Schimbat total', 'Admite cererea de apel formulată de pârâtă.')),
      TipSolutie.admite,
    );
    expect(tipSolutie(d('Schimbat total', '')), TipSolutie.admite);
    expect(tipSolutie(d('Schimbat în parte', '')), TipSolutie.admiteInParte);
    expect(tipSolutie(d('Menţinut', 'Respinge apelul ca nefondat.')), TipSolutie.respinge);
    expect(tipSolutie(d('Altceva', 'Respinge apelul.')), TipSolutie.respinge);
    expect(
      rezultatPentruClient(const Parte(nume: 'X', calitate: 'Intimat'), d('Schimbat total', '')),
      'Nefavorabil',
    );
    expect(
      rezultatPentruClient(
        const Parte(nume: 'X', calitate: 'Apelant Pârât'),
        d('Schimbat total', ''),
      ),
      'Favorabil',
    );
  });

  final acum = DateTime(2026, 12, 17);
  late List<DosarSalvat> dosare;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ClientService.instance.incarca();
    dosare = [
      // Reclamant, admis → favorabil.
      _s(
        '1/1/2025',
        'JudecatoriaPLOIESTI',
        [
          const Parte(nume: _ex, calitate: 'Reclamant'),
          const Parte(nume: 'Popescu Ion', calitate: 'Pârât'),
        ],
        [_t(DateTime(2025, 3, 1), 'Amână judecarea'), _t(DateTime(2025, 9, 1), 'Admite cererea')],
      ),
      // Pârât, admis → nefavorabil.
      _s(
        '2/1/2025',
        'JudecatoriaPLOIESTI',
        [
          const Parte(nume: 'Ionescu Maria', calitate: 'Reclamant'),
          const Parte(nume: 'EXEMPLU  CONSTRUCT S.R.L', calitate: 'Pârât'),
        ],
        [_t(DateTime(2026, 2, 1), 'Admite')],
      ),
      // Pârât, respins → favorabil, altă instanță, 2026.
      _s(
        '3/2/2025',
        'TribunalulPRAHOVA',
        [
          const Parte(nume: 'Alfa SRL', calitate: 'Reclamant'),
          const Parte(nume: _ex, calitate: 'Pârât'),
        ],
        [_t(DateTime(2026, 5, 1), 'Respinge acțiunea')],
      ),
      // În curs, termen viitor.
      _s(
        '4/2/2025',
        'TribunalulPRAHOVA',
        [const Parte(nume: _ex, calitate: 'Reclamant')],
        [_t(DateTime(2027, 1, 20))],
      ),
      // Fără această parte.
      _s(
        '5/2/2025',
        'TribunalulPRAHOVA',
        [const Parte(nume: 'Beta SA', calitate: 'Reclamant')],
        [_t(DateTime(2026, 4, 1), 'Admite')],
      ),
    ];
  });

  RezultatStatistica calc(Configurare c) =>
      calculeazaStatistica(c, dosare, clienti: ClientService.instance, acum: acum);

  test('fără părți alese: se folosesc părțile mele marcate', () async {
    await ClientService.instance.seteazaGlobala(_ex, true);
    final r = calc(const Configurare(perspectiva: Perspectiva.parte));
    expect(r.total.total, 4);
    expect(r.total.n(catFavorabil), 2);
    expect(r.total.n(catNefavorabil), 1);
  });

  test('rezultatul din perspectiva unei părți, pe instanțe', () {
    final r = calc(const Configurare(perspectiva: Perspectiva.parte, parti: [_ex]));
    expect(r.total.total, 4);
    expect(r.total.n(catFavorabil), 2);
    expect(r.total.n(catNefavorabil), 1);
    expect(r.total.n(catInCurs), 1);
    expect(r.total.procentFavorabil!.round(), 67);
    expect(r.calitati, {'Reclamant': 2, 'Pârât': 2});
    final pl = r.randuri.firstWhere((x) => x.eticheta == 'Judecătoria Ploiești');
    expect((pl.n(catFavorabil), pl.n(catNefavorabil)), (1, 1));
  });

  test('anul și calitatea', () {
    final r = calc(
      const Configurare(
        perspectiva: Perspectiva.parte,
        parti: [_ex],
        impartire: Impartire.calitate,
        ani: [2026],
      ),
    );
    // Doar hotărârile din 2026 (dosarele 2 și 3) și dosarul în curs cu termen în 2026? nu are.
    expect(r.total.total, 2);
    expect(r.randuri.map((x) => x.eticheta), ['Pârât']);
  });

  test('toate dosarele: soluții, termene, durată, număr', () {
    final sol = calc(const Configurare(perspectiva: Perspectiva.toate));
    expect(sol.config.masuraEfectiva, Masura.solutii);
    expect(sol.total.n(catAdmite), 3);
    expect(sol.total.n(catRespinge), 1);
    expect(sol.total.n(catInCurs), 1);

    final t = calc(const Configurare(perspectiva: Perspectiva.toate, masura: Masura.termene));
    expect(t.unitate, 'termene');
    expect(t.total.n(catAmanari), 1);
    expect(t.total.n(catViitoare), 1);
    expect(t.total.n(catHotarari), 4);

    final d = calc(
      const Configurare(
        perspectiva: Perspectiva.toate,
        masura: Masura.durata,
        impartire: Impartire.nimic,
      ),
    );
    expect(d.total.total, 4);
    expect(d.total.n(cat6la12), 1); // 10.01.2025 → 01.09.2025
    expect(d.total.n(cat1la2Ani), 3);

    final n = calc(const Configurare(perspectiva: Perspectiva.toate, masura: Masura.dosare));
    expect(n.total.total, 5);
  });

  test('părțile din dosare și salvarea configurării', () {
    final p = partiDinDosare(dosare);
    expect(p.first, (_ex, 4));
    const c = Configurare(perspectiva: Perspectiva.parte, parti: [_ex], ani: [2026]);
    final j = Configurare.fromJson(c.toJson());
    expect((j.perspectiva, j.parti.join(), j.ani.toString()), (Perspectiva.parte, _ex, "[2026]"));
    expect(c.numeImplicit, 'Exemplu Construct SRL · rezultatul hotărârilor pe instanță · 2026');
  });

  test('mai multe părți alese și salvările vechi', () {
    final r = calc(const Configurare(perspectiva: Perspectiva.parte, parti: [_ex, 'Beta SA']));
    expect(r.total.total, 5);
    expect(Configurare.fromJson({'perspectiva': 'parteaMea'}).perspectiva, Perspectiva.parte);
    final vechi = Configurare.fromJson({'perspectiva': 'parte', 'parte': _ex});
    expect(vechi.parti, [_ex]);
    expect(
      const Configurare(perspectiva: Perspectiva.parte, parti: [_ex, 'Beta SA']).numeImplicit,
      startsWith('Exemplu Construct SRL +1'),
    );
  });

  test('Fondul și apelul cu același număr se numără ca un singur dosar', () async {
    SharedPreferences.setMockInitialValues({});
    await ClientService.instance.incarca();
    const p = [Parte(nume: _ex, calitate: 'Reclamant')];
    final fond = _s('1234/299/2026', 'JudecatoriaSECTORUL2BUCURESTI', p, [
      _t(DateTime(2026, 3, 1), 'Admite'),
    ], data: DateTime(2026, 1, 5));
    final apel = _s('1234/299/2026', 'TribunalulBUCURESTI', p, [
      _t(DateTime(2026, 6, 1), 'Menţinut'),
    ], data: DateTime(2026, 4, 1));
    final altul = _s('55/299/2026', 'JudecatoriaSECTORUL2BUCURESTI', p, []);
    final r = calculeazaStatistica(
      const Configurare(
        perspectiva: Perspectiva.toate,
        masura: Masura.dosare,
        impartire: Impartire.nimic,
      ),
      [apel, fond, altul],
      clienti: ClientService.instance,
      acum: DateTime(2026, 7, 1),
    );
    expect(r.total.total, 2);
    expect(partiDinDosare([fond, apel, altul]).single.$2, 2);
    final s = calculeazaStatistica(
      const Configurare(
        perspectiva: Perspectiva.toate,
        masura: Masura.solutii,
        impartire: Impartire.instanta,
      ),
      [fond, apel],
      clienti: ClientService.instance,
      acum: DateTime(2026, 7, 1),
    );
    // Contează etapa cea mai avansată: apelul de la tribunal.
    expect(s.total.total, 1);
    expect(s.randuri.single.eticheta, apel.dosar.instanta);
  });
}
