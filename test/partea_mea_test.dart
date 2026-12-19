import 'package:flutter_test/flutter_test.dart';
import 'package:legal_management_app/models/dosar_model.dart';
import 'package:legal_management_app/services/client_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _isu = Parte(nume: 'INSPECTORATUL PENTRU SITUAȚII DE URGENȚĂ', calitate: 'Intimat');
const _isuAltfel = Parte(nume: 'Inspectoratul  pentru situații de urgență ', calitate: 'Pârât');

Dosar _d(String numar, List<Parte> parti) => Dosar(
  numar: numar,
  data: null,
  institutie: 'J',
  obiect: '',
  stadiuProcesual: 'Fond',
  sectie: '',
  categorie: '',
  parti: parti,
  sedinte: const [],
);

void main() {
  final a = _d('1/299/2026', [_isu, const Parte(nume: 'POPESCU ION', calitate: 'Petent')]);
  final b = _d('2/299/2026', [const Parte(nume: 'IONESCU MARIA', calitate: 'Petent'), _isuAltfel]);
  final c = _d('3/299/2026', [const Parte(nume: 'ALTA SRL', calitate: 'Reclamant')]);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ClientService.instance.incarca();
  });

  test('doar în acest dosar', () async {
    final s = ClientService.instance;
    expect(s.alteDosareCu(_isu, a, [a, b, c]).map((d) => d.numar), ['2/299/2026']);
    await s.comuta(a, _isu);
    expect(s.esteClient(a, _isu), isTrue);
    expect(s.areParteaMea(b), isFalse);
  });

  test('în toate: și în celelalte dosare și în cele noi; scoaterea doar dintr-unul', () async {
    final s = ClientService.instance;
    await s.comuta(a, _isu, peste: true);
    expect(s.parteaClientului(b)?.calitate, 'Pârât');
    expect(s.areParteaMea(c), isFalse);
    // Un dosar urmărit mai târziu, în care apare aceeași parte.
    final nou = _d('9/299/2027', [_isu]);
    expect(s.areParteaMea(nou), isTrue);

    // Se păstrează după repornire.
    await s.incarca();
    expect(s.esteClient(b, _isuAltfel), isTrue);

    // Scoasă doar din b: rămâne în a și în cele noi.
    await s.comuta(b, _isuAltfel);
    expect(s.areParteaMea(b), isFalse);
    expect(s.areParteaMea(a), isTrue);
    expect(s.areParteaMea(nou), isTrue);

    // Altă parte aleasă în dosarul nou se adaugă lângă cea de peste tot.
    final cuDoua = _d('10/299/2027', [_isu, const Parte(nume: 'X SRL', calitate: 'Petent')]);
    await s.comuta(cuDoua, cuDoua.parti[1]);
    expect(s.partileMele(cuDoua).map((p) => p.nume), [_isu.nume, 'X SRL']);

    // Scoasă din toate.
    await s.comuta(a, _isu, peste: true);
    expect(s.areParteaMea(a), isFalse);
    expect(s.areParteaMea(nou), isFalse);
    expect(s.parteaClientului(cuDoua)?.nume, 'X SRL');
  });

  test('același nume scris diferit de portaluri', () async {
    final s = ClientService.instance;
    const p1 = Parte(
      nume: 'INSPECTORATUL PENTRU SITUAŢII DE URGENŢĂ ŞERBAN CANTACUZINO',
      calitate: 'Intimat',
    );
    const p2 = Parte(
      nume: 'INSPECTORATUL PENTRU SITUAȚII DE URGENȚĂ ,,ȘERBAN CANTACUZINO"',
      calitate: 'Pârât',
    );
    final x = _d('5/299/2026', [p1]), y = _d('6/299/2026', [p2]);
    expect(s.alteDosareCu(p1, x, [x, y]), hasLength(1));
    await s.comuta(x, p1, peste: true);
    expect(s.esteClient(y, p2), isTrue);
  });

  test('mai multe părți ale mele în același dosar, păstrate după repornire', () async {
    final s = ClientService.instance;
    await s.comuta(a, _isu);
    await s.comuta(a, a.parti[1]);
    expect(s.partileMele(a).length, 2);
    await s.incarca();
    expect(s.partileMele(a).length, 2);
    await s.comuta(a, _isu);
    expect(s.partileMele(a).map((p) => p.nume), ['POPESCU ION']);
    // „Nu reprezint pe nimeni”: lămurit, dar fără parte.
    await s.faraParti(c);
    expect(s.areParteaMea(c), isFalse);
    expect(s.lamurit(c), isTrue);
    expect(s.lamurit(b), isFalse);
    // Bifa de peste tot.
    await s.seteazaGlobala(_isu.nume, true);
    expect(s.esteClient(b, _isuAltfel), isTrue);
  });

  test('rezultatul pentru mai multe părți', () {
    const h = Sedinta(complet: '', data: null, ora: '', solutie: 'Admite', solutieSumar: '');
    expect(
      rezultatPentruParti(const [
        Parte(nume: 'A', calitate: 'Reclamant'),
        Parte(nume: 'B', calitate: 'Reclamant'),
      ], h),
      'Favorabil',
    );
    expect(
      rezultatPentruParti(const [
        Parte(nume: 'A', calitate: 'Reclamant'),
        Parte(nume: 'B', calitate: 'Pârât'),
      ], h),
      '',
    );
  });

  test('parte civilă intimată, apelul doar al Parchetului: fără efect', () {
    const admis = Sedinta(complet: '', data: null, ora: '', solutie: 'Admite', solutieSumar: '');
    const isu = Parte(nume: 'ISU EXEMPLU', calitate: 'Intimat Parte civilă');
    const parchet = Parte(nume: 'PARCHETUL DE PE LÂNGĂ JUDECĂTORIA EXEMPLU', calitate: 'Apelant');
    const inculpat = Parte(nume: 'POPESCU ION', calitate: 'Intimat Inculpat');
    expect(
      rezultatPentruParti(const [isu], admis, toate: const [isu, parchet, inculpat]),
      faraEfect,
    );
    // Dacă a atacat și inculpatul, apelul poate privi și latura civilă.
    const inculpatApelant = Parte(nume: 'POPESCU ION', calitate: 'Apelant Inculpat');
    expect(
      rezultatPentruParti(const [isu], admis, toate: const [isu, parchet, inculpatApelant]),
      'Nefavorabil',
    );
    // Fără părțile dosarului, ca înainte.
    expect(rezultatPentruParti(const [isu], admis), 'Nefavorabil');
  });

  test('apelul Parchetului care atinge latura civilă nu e „fără efect”', () {
    const isu = Parte(nume: 'ISU EXEMPLU', calitate: 'Intimat Parte civilă');
    const parchet = Parte(nume: 'PARCHETUL DE PE LÂNGĂ JUDECĂTORIA EXEMPLU', calitate: 'Apelant');
    const h = Sedinta(
      complet: '',
      data: null,
      ora: '',
      solutie: 'Admite',
      solutieSumar: 'Admite apelul. Desființează în parte sentința pe latura civilă.',
    );
    expect(rezultatPentruParti(const [isu], h, toate: const [isu, parchet]), '');
  });
}
