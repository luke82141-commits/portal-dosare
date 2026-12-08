import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:legal_management_app/models/dosar_model.dart';
import 'package:legal_management_app/services/biblioteca_service.dart';
import 'package:legal_management_app/services/portal_nou_service.dart';
import 'package:legal_management_app/services/soap_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Răspunsuri reale de pe portal.csm1909.ro (05.12.2026), scurtate.
const _instante = [
  {'id': 27, 'denumire': 'Curtea de Apel TIMIŞOARA'},
  {'id': 688, 'denumire': 'Tribunalul TIMIŞ'},
  {'id': 113, 'denumire': 'Judecătoria Darabani'},
];

const _lista = [
  {
    'dosarId': 27003000196741,
    'numarDosar': '5234/30/2025',
    'dataInregistrare': '2026-11-05T00:00:00',
    'institutieId': 27,
    'numeDepartament': 'Secţia Litigii de Muncă şi Asigurări Sociale',
    'parti': 'KUI POPESCU VALERIA, CASA JUDETEANA DE PENSII TIMI',
    'denumireInstitutie': 'Curtea de Apel TIMIŞOARA',
    'materieJuridica': 'Asigurări sociale',
    'stadiuProcesual': 'Apel',
    'obiectDosar': 'recalculare/revizuire pensie',
  },
  {
    'dosarId': 688003000196741,
    'numarDosar': '5234/30/2025',
    'dataInregistrare': '2025-11-19T00:00:00',
    'institutieId': 688,
    'numeDepartament': 'SECŢIA I-a CIVILĂ',
    'parti': 'KUI POPESCU VALERIA, CASA JUDETEANA DE PENSII TIMI',
    'denumireInstitutie': 'Tribunalul TIMIŞ',
    'materieJuridica': 'Asigurări sociale',
    'stadiuProcesual': 'Fond',
    'obiectDosar': 'obligaţie de a face',
  },
];

const _detaliu = {
  'dosarId': 27003000196741,
  'institutieId': 27,
  'numarUnic': '5234/30/2025',
  'dataInregistrare': '2026-11-05T00:00:00',
  'dataUltimaModificare': '2026-11-27T00:00:00',
  'sectie': 'Secţia Litigii de Muncă şi Asigurări Sociale',
  'denumireMaterieJuridica': 'Asigurări sociale',
  'obiectDosar': 'recalculare/revizuire pensie',
  'denumireStadiuProcesual': 'Apel',
  'parti': [
    {'numeParte': 'KUI POPESCU VALERIA', 'calitateParte': 'Intimat'},
    {'numeParte': 'CASA JUDETEANA DE PENSII TIMIS', 'calitateParte': 'Apelant'},
  ],
  'sedinte': [
    {
      'dataSedinta': '2026-12-14T00:00:00',
      'oraEstimata': '09:00',
      'complet': 'LA3',
      'tipSolutie': null,
      'solutiePeScurt': '',
      'documente': null,
    },
  ],
  'caiAtac': [
    {'dataDeclarare': '2026-07-20T21:00:00Z', 'partiDeclaratoare': null, 'denumireTipCaleAtac': 'Apel'},
  ],
};

String _soap(List<(String, String)> dosare) =>
    '<?xml version="1.0" encoding="utf-8"?>'
    '<soap:Envelope xmlns:soap="http://schemas.xmlsoap.org/soap/envelope/"><soap:Body>'
    '<CautareDosareResponse xmlns="portalquery.just.ro"><CautareDosareResult>'
    '${[for (final (n, i) in dosare) '<Dosar><numar>$n</numar><institutie>$i</institutie><obiect>vechi</obiect></Dosar>'].join()}'
    '</CautareDosareResult></CautareDosareResponse></soap:Body></soap:Envelope>';

http.Response _json(Object o) =>
    http.Response.bytes(utf8.encode(jsonEncode(o)), 200, headers: {'content-type': 'application/json'});

/// Noul portal, simulat. Ține minte corpurile cererilor de căutare.
MockClient _portalNou(List<Map<String, dynamic>> cautari, {bool cade = false}) => MockClient((r) async {
      if (cade) return http.Response('eroare', 500);
      final cale = r.url.path;
      if (cale.endsWith('/instances')) return _json(_instante);
      if (cale.endsWith('/Cautare/CautaDosare')) {
        final corp = jsonDecode(r.body) as Map<String, dynamic>;
        cautari.add(corp);
        if (corp['numarDosar'] == '5234/30/2025') return _json(_lista);
        if (corp['numeParte'] != null && corp['institutie_id'] == null) return http.Response('x', 400);
        if (corp['institutie_id'] == 27) return _json([_lista.first]);
        return _json([]);
      }
      if (cale.endsWith('/Dosar')) {
        final id = (jsonDecode(r.body) as Map)['dosarId'];
        if (id == 27003000196741) return _json(_detaliu);
        return http.Response('x', 500);
      }
      return http.Response('x', 404);
    });

void main() {
  setUp(() {
    PortalNouService.golesteCache();
    SoapService.reseteazaLimita();
    SoapService.pauzaIntreCereri = Duration.zero;
    PortalNouService.pauzaReincercare = Duration.zero;
  });

  test('Denumirea de pe noul portal devine codul de pe portal.just.ro', () {
    expect(codInstantaDinDenumire('Tribunalul TIMIŞ'), 'TribunalulTIMIS');
    expect(codInstantaDinDenumire('Curtea de Apel TIMIŞOARA'), 'CurteadeApelTIMISOARA');
    expect(codInstantaDinDenumire('Judecătoria Darabani'), 'JudecatoriaDarabani');
    expect(codInstantaDinDenumire('Judecătoria PIATRA-NEAMT'), 'JudecatoriaPIATRANEAMT');
    expect(codInstantaDinDenumire('Tribunalul pentru minori şi familie BRAŞOV'),
        'TribunalulpentruminorisifamilieBRASOV');
    expect(codInstantaDinDenumire('Curtea Militara de Apel BUCUREŞTI'), 'CurteaMilitaradeApelBUCURESTI');
  });

  test('Căutare după număr: toate instanțele, cu detalii unde le avem', () async {
    final cautari = <Map<String, dynamic>>[];
    final r = await PortalNouService(client: _portalNou(cautari)).cautaDosare(numarDosar: '5234/30/2025');
    expect(cautari.single['institutie_id'], isNull);
    expect(r.dosare.length, 2);

    final apel = r.dosare.first;
    expect(apel.institutie, 'CurteadeApelTIMISOARA');
    expect(apel.instanta, 'Curtea de Apel Timișoara');
    expect(apel.stadiuProcesual, 'Apel');
    expect(apel.sectie, 'Secţia Litigii de Muncă şi Asigurări Sociale');
    expect(apel.dataModificare, DateTime(2026, 11, 27));
    expect([for (final p in apel.parti) '${p.nume}/${p.calitate}'],
        ['KUI POPESCU VALERIA/Intimat', 'CASA JUDETEANA DE PENSII TIMIS/Apelant']);
    expect(apel.sedinte.single.data, DateTime(2026, 12, 14));
    expect(apel.sedinte.single.ora, '09:00');
    expect(apel.sedinte.single.complet, 'LA3');
    expect(apel.sedinte.single.arePronuntare, isFalse);
    expect(apel.caiAtac.single.tip, 'Apel');
    expect(apel.caiAtac.single.dataDeclarare, DateTime(2026, 7, 21));
    expect(apel.sursaPortal, 'portal.csm1909.ro');

    // Detaliile fondului nu au venit: rămân datele din listă.
    final fond = r.dosare.last;
    expect(fond.institutie, 'TribunalulTIMIS');
    expect(fond.stadiuProcesual, 'Fond');
    expect(fond.parti.first.nume, 'KUI POPESCU VALERIA');
  });

  test('Căutare după parte: instanța aleasă sau, fără instanță, fiecare instanță', () async {
    final cautari = <Map<String, dynamic>>[];
    final s = PortalNouService(client: _portalNou(cautari));

    var r = await s.cautaDosare(numeParte: 'Popescu', institutie: 'CurteadeApelTIMISOARA');
    expect([for (final c in cautari) c['institutie_id']], [27]);
    expect(r.dosare.single.numar, '5234/30/2025');

    cautari.clear();
    r = await s.cautaDosare(numeParte: 'Popescu');
    expect([for (final c in cautari) c['institutie_id']]..sort(), [27, 113, 688]);
    expect(r.dosare.length, 1);

    // Instanță care nu e (încă) pe noul portal: nicio cerere de căutare.
    cautari.clear();
    r = await s.cautaDosare(numeParte: 'Popescu', institutie: 'TribunalulPRAHOVA');
    expect(cautari, isEmpty);
    expect(r.dosare, isEmpty);
  });

  test('Ambele portaluri: rezultatele se unesc, dublurile rămân cu datele noi', () async {
    final cautari = <Map<String, dynamic>>[];
    final soap = MockClient((r) async => http.Response(
          _soap([('5234/30/2025', 'TribunalulTIMIS'), ('5234/30/2025', 'JudecatoriaTIMISOARA')]),
          200,
        ));
    final r = await SoapService(client: soap, portalNou: PortalNouService(client: _portalNou(cautari)))
        .cautaDosare(numarDosar: '5234/30/2025');

    expect([for (final d in r.dosare) '${d.institutie}:${d.sursaPortal}'], [
      'TribunalulTIMIS:portal.csm1909.ro',
      'JudecatoriaTIMISOARA:portal.just.ro',
      'CurteadeApelTIMISOARA:portal.csm1909.ro',
    ]);
  });

  test('Dacă un portal nu răspunde, rămân rezultatele celuilalt', () async {
    final soapCade = MockClient((r) async => http.Response('', 500));
    var r = await SoapService(client: soapCade, portalNou: PortalNouService(client: _portalNou([])))
        .cautaDosare(numarDosar: '5234/30/2025');
    expect(r.dosare.length, 2);

    final soap = MockClient((r) async => http.Response(_soap([('1/2026', 'TribunalulPRAHOVA')]), 200));
    r = await SoapService(client: soap, portalNou: PortalNouService(client: _portalNou([], cade: true)))
        .cautaDosare(numarDosar: '1/2026');
    expect(r.dosare.single.institutie, 'TribunalulPRAHOVA');

    // Niciun rezultat și portal.just.ro căzut: eroarea se vede.
    expect(
      SoapService(client: soapCade, portalNou: PortalNouService(client: _portalNou([])))
          .cautaDosare(numarDosar: '9/2026'),
      throwsA(isA<SoapException>()),
    );
  });

  test('Sursa se păstrează la salvare', () {
    const d = Dosar(
      numar: '1/2026',
      data: null,
      institutie: 'TribunalulTIMIS',
      obiect: '',
      stadiuProcesual: '',
      sectie: '',
      categorie: '',
      parti: [],
      sedinte: [],
      sursa: 'portal.csm1909.ro',
    );
    expect(Dosar.fromJson(d.toJson()).sursa, 'portal.csm1909.ro');
    expect(Dosar.fromJson({'numar': '1/2026'}).sursaPortal, 'portal.just.ro');
  });

  test('Mutarea pe noul portal dă o singură modificare, nu câte una pe câmp', () async {
    SharedPreferences.setMockInitialValues({});
    final b = BibliotecaService.instance;
    await b.incarca();
    const vechi = Dosar(
      numar: '1/2026',
      data: null,
      institutie: 'TribunalulTIMIS',
      obiect: 'pretenții',
      stadiuProcesual: 'Fond',
      sectie: 'Secția I civilă',
      categorie: 'Civil',
      parti: [Parte(nume: 'A', calitate: 'Reclamant')],
      sedinte: [],
    );
    await b.adauga(vechi);
    final nou = Dosar(
      numar: '1/2026',
      data: null,
      institutie: 'TribunalulTIMIS',
      obiect: 'pretentii',
      stadiuProcesual: 'Fond',
      sectie: 'SECŢIA I-a CIVILĂ',
      categorie: 'Civil',
      parti: const [Parte(nume: 'A', calitate: 'Reclamant')],
      sedinte: [Sedinta(complet: 'C1', data: DateTime(2026, 12, 14), ora: '09:00', solutie: '', solutieSumar: '')],
      sursa: 'portal.csm1909.ro',
    );
    final r = await b.aplicaActualizari([nou], numereVerificate: {'1/2026'});
    expect(r.single.schimbari, [
      'Dosarul se urmărește acum pe noul portal al instanțelor (portal.csm1909.ro)',
      'Termen nou: 14.12.2026, ora 09:00, complet C1',
    ]);
    expect(b.dosare.single.dosar.sursa, 'portal.csm1909.ro');
  });

  Dosar dosarCu(List<Sedinta> sedinte, {String sursa = '', String institutie = 'TribunalulTIMIS', bool faraDetalii = false}) =>
      Dosar(
        numar: '1/2026',
        data: null,
        institutie: institutie,
        obiect: 'pretenții',
        stadiuProcesual: 'Fond',
        sectie: 'Secția I civilă',
        categorie: 'Civil',
        parti: const [Parte(nume: 'A', calitate: 'Reclamant')],
        sedinte: sedinte,
        sursa: sursa,
        faraDetalii: faraDetalii,
      );

  Sedinta sed(int zi, {String solutie = '', String sumar = '', String complet = 'C1'}) =>
      Sedinta(complet: complet, data: DateTime(2026, 12, zi), ora: '09:00', solutie: solutie, solutieSumar: sumar);

  test('La mutarea pe noul portal, soluția pronunțată între timp e anunțată', () async {
    SharedPreferences.setMockInitialValues({});
    final b = BibliotecaService.instance;
    await b.incarca();
    await b.adauga(dosarCu([sed(3)]));
    // Pe noul portal completul se numește altfel: nu e o schimbare de anunțat.
    final nou = dosarCu([
      sed(3, solutie: 'Amână pronunțarea', sumar: 'Amână pronunțarea la 10.12.2026', complet: 'Complet 1'),
    ], sursa: 'portal.csm1909.ro');
    final r = await b.aplicaActualizari([nou], numereVerificate: {'1/2026'});
    expect(r.single.schimbari, [
      'Dosarul se urmărește acum pe noul portal al instanțelor (portal.csm1909.ro)',
      'Pronunțare la termenul din 03.12.2026: Amână pronunțarea — Amână pronunțarea la 10.12.2026',
    ]);
  });

  test('După mutare, soluțiile de pe noul portal se compară ca de obicei', () async {
    SharedPreferences.setMockInitialValues({});
    final b = BibliotecaService.instance;
    await b.incarca();
    await b.adauga(dosarCu([sed(10)], sursa: 'portal.csm1909.ro'));
    final r = await b.aplicaActualizari([
      dosarCu([sed(10, solutie: 'Admite', sumar: 'Admite cererea.'), sed(20)], sursa: 'portal.csm1909.ro'),
    ], numereVerificate: {'1/2026'});
    expect(r.single.schimbari.single,
        'Pronunțare la termenul din 10.12.2026: Admite — Admite cererea. → termen nou: 20.12.2026, ora 09:00, complet C1');
  });

  test('Fără detalii de pe noul portal, termenele salvate rămân', () async {
    SharedPreferences.setMockInitialValues({});
    final b = BibliotecaService.instance;
    await b.incarca();
    await b.adauga(dosarCu([sed(10)], sursa: 'portal.csm1909.ro'));
    final r = await b.aplicaActualizari([
      dosarCu(const [], sursa: 'portal.csm1909.ro', faraDetalii: true),
    ], numereVerificate: {'1/2026'});
    expect(r, isEmpty);
    expect(b.dosare.single.dosar.sedinte.length, 1);
    expect(b.dosare.length, 1);
  });

  test('Instanța scrisă cu alte majuscule e același dosar, cu cheia păstrată', () async {
    SharedPreferences.setMockInitialValues({});
    final b = BibliotecaService.instance;
    await b.incarca();
    await b.adauga(dosarCu([sed(10)], institutie: 'JudecatoriaDARABANI'));
    final r = await b.aplicaActualizari([
      dosarCu([sed(10, solutie: 'Admite')], institutie: 'JudecatoriaDarabani', sursa: 'portal.csm1909.ro'),
    ], numereVerificate: {'1/2026'});
    expect(b.dosare.length, 1);
    expect(b.dosare.single.dosar.institutie, 'JudecatoriaDARABANI');
    expect(r.single.schimbari.last, 'Pronunțare la termenul din 10.12.2026: Admite');
  });

  test('Detaliile se cer din nou o dată când prima cerere eșuează', () async {
    var cereriDetalii = 0;
    final client = MockClient((r) async {
      if (r.url.path.endsWith('/Cautare/CautaDosare')) return _json([_lista.first]);
      if (r.url.path.endsWith('/Dosar')) {
        cereriDetalii++;
        return cereriDetalii == 1 ? http.Response('ocupat', 503) : _json(_detaliu);
      }
      return _json(_instante);
    });
    final r = await PortalNouService(client: client).cautaDosare(numarDosar: '5234/30/2025');
    expect(cereriDetalii, 2);
    expect(r.dosare.single.faraDetalii, isFalse);
    expect(r.dosare.single.sedinte, hasLength(1));
  });

  test('Soluția din ședința de pe noul portal ajunge în dosar', () {
    final d = dosarDinDetalii({
      ..._detaliu,
      'sedinte': [
        {
          'dataSedinta': '2026-11-20T00:00:00',
          'complet': 'LA3',
          'tipSolutie': 'Admite',
          'solutiePeScurt': 'Admite apelul.',
        },
      ],
    });
    expect(d.sedinte.single.arePronuntare, isTrue);
    expect(d.sedinte.single.solutie, 'Admite');
    expect(d.sedinte.single.solutieSumar, 'Admite apelul.');
  });
}
