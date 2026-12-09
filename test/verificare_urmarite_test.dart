import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:legal_management_app/models/dosar_model.dart';
import 'package:legal_management_app/services/biblioteca_service.dart';
import 'package:legal_management_app/services/monitorizare_service.dart';
import 'package:legal_management_app/services/soap_service.dart';
import 'package:legal_management_app/screens/monitorizate_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Dosar _dosar(String numar, {String obiect = 'pretenții'}) => Dosar(
  numar: numar,
  data: DateTime(2026, 1, 5),
  institutie: 'TribunalulPRAHOVA',
  obiect: obiect,
  stadiuProcesual: 'Fond',
  sectie: '',
  categorie: 'Civil',
  parti: const [Parte(nume: 'ALFA SRL', calitate: 'Pârât')],
  sedinte: const [],
);

/// Portal fals: răspunde cu obiectul schimbat și numără cererile. Poate fi
/// ținut în loc (ca un portal lent) și poate cere pauză după câteva cereri.
class _SoapFals extends SoapService {
  final numere = <String>[];
  Completer<void>? tine;
  int? ocupatDupa;

  @override
  Future<RezultatCautare> cautaDosare({
    String numarDosar = '',
    String obiectDosar = '',
    String numeParte = '',
    String institutie = '',
    DateTime? dataStart,
    DateTime? dataStop,
  }) async {
    if (ocupatDupa != null && numere.length >= ocupatDupa!) {
      throw PortalOcupatException(DateTime(2030));
    }
    numere.add(numarDosar);
    await tine?.future;
    return RezultatCautare([_dosar(numarDosar, obiect: 'obiect nou')], false);
  }
}

Future<void> _urmareste(int cate) async {
  await BibliotecaService.instance.adaugaToate([
    for (var i = 1; i <= cate; i++) _dosar('$i/105/2026'),
  ]);
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await BibliotecaService.instance.incarca();
  });

  test('Două verificări pornite deodată devin una singură', () async {
    await _urmareste(3);
    final soap = _SoapFals()..tine = Completer<void>();
    final monitor = MonitorizareService.instance;

    // Ca la deschiderea aplicației urmată de trasul în jos pe Monitorizate.
    final prima = monitor.verificaToate(soap: soap);
    final aDoua = monitor.verificaToate(soap: _SoapFals());
    expect(identical(prima, aDoua), isTrue);
    expect(monitor.progres.value, isNotNull);

    soap.tine!.complete();
    await prima;

    expect(soap.numere.length, 3, reason: 'fiecare dosar întrebat o singură dată');
    expect(monitor.progres.value, isNull);

    // După ce s-a terminat, o verificare nouă pornește normal.
    final soap2 = _SoapFals();
    await monitor.verificaToate(soap: soap2);
    expect(soap2.numere.length, 3);
  });

  test('Ce s-a verificat se salvează pe parcurs, nu doar la final', () async {
    MonitorizareService.dosarePeLot = 10;
    await _urmareste(25);
    // Portalul cere pauză după 12 dosare: primele 12 trebuie să rămână
    // actualizate, iar verificarea nu se termină cu eroare.
    final soap = _SoapFals()..ocupatDupa = 12;

    final rezultate = await MonitorizareService.instance.verificaToate(soap: soap);

    expect(rezultate.length, 12);
    await BibliotecaService.instance.incarca();
    final actualizate = BibliotecaService.instance.dosare
        .where((s) => s.dosar.obiect == 'obiect nou')
        .length;
    expect(actualizate, 12);
  });

  test('Se verifică întâi dosarele neverificate de cel mai mult timp', () {
    DosarSalvat s(String numar, DateTime? v) =>
        DosarSalvat(dosar: _dosar(numar), adaugatLa: DateTime(2026), ultimaVerificare: v);
    final ordine = ordineVerificare(
      [
        s('1/1/2026', DateTime(2026, 12, 8, 9)),
        s('2/1/2026', DateTime(2026, 12, 1)),
        s('3/1/2026', null),
        s('4/1/2026', DateTime(2026, 12, 5)),
      ],
      {'1/1/2026', '2/1/2026', '3/1/2026', '4/1/2026'},
      acum: DateTime(2026, 12, 9, 9),
    );
    expect(ordine, ['3/1/2026', '2/1/2026', '4/1/2026', '1/1/2026']);
  });

  test('Întâi termenele recente fără soluție, apoi cele din zilele următoare', () {
    final acum = DateTime(2026, 12, 9, 9);
    DosarSalvat s(String numar, List<Sedinta> sedinte) => DosarSalvat(
      dosar: Dosar(
        numar: numar,
        data: DateTime(2026),
        institutie: 'TribunalulPRAHOVA',
        obiect: '',
        stadiuProcesual: 'Fond',
        sectie: '',
        categorie: 'Civil',
        parti: const [],
        sedinte: sedinte,
      ),
      adaugatLa: DateTime(2026),
      // Cel mai vechi verificat ar fi primul fără prioritate.
      ultimaVerificare: DateTime(2026, 12, int.parse(numar.split('/').first)),
    );
    Sedinta t(DateTime data, {String solutie = ''}) => Sedinta(
      complet: 'C1',
      data: data,
      ora: '09:00',
      solutie: solutie,
      solutieSumar: '',
      document: '',
      numarDocument: '',
    );

    final ordine = ordineVerificare(
      [
        s('1/1/2026', [t(DateTime(2027, 2, 1))]), // termen îndepărtat
        s('2/1/2026', [t(DateTime(2026, 12, 5), solutie: 'Amână')]), // are deja soluție
        s('3/1/2026', [t(DateTime(2026, 12, 11))]), // termen poimâine
        s('4/1/2026', [t(DateTime(2026, 12, 9))]), // termen azi
        s('5/1/2026', [t(DateTime(2026, 12, 4))]), // termen trecut, fără soluție
      ],
      {'1/1/2026', '2/1/2026', '3/1/2026', '4/1/2026', '5/1/2026'},
      acum: acum,
    );
    expect(ordine, ['4/1/2026', '5/1/2026', '3/1/2026', '1/1/2026', '2/1/2026']);
  });

  test('Un singur dosar se poate verifica pe loc', () async {
    await _urmareste(3);
    final soap = _SoapFals();
    final dosar = BibliotecaService.instance.dosare.first.dosar;

    final schimbari = await MonitorizareService.instance.verificaDosar(dosar, soap: soap);

    expect(soap.numere, [dosar.numar], reason: 'doar acest dosar, nu toate');
    expect(schimbari, isNotEmpty);
    final salvat = BibliotecaService.instance.dosare.firstWhere(
      (s) => s.dosar.numar == dosar.numar,
    );
    expect(salvat.dosar.obiect, 'obiect nou');
  });

  test('Căutarea în Urmărite după număr ignoră spațiile și separatorii', () {
    expect(potrivesteNumar('14993/299/2026', '14993/299/2026'), isTrue);
    expect(potrivesteNumar('14993/299/2026', '14993 299'), isTrue);
    expect(potrivesteNumar('14993/299/2026', '299/2026'), isTrue);
    expect(potrivesteNumar('14993/299/2026', ' 14993-299 '), isTrue);
    expect(potrivesteNumar('2129/105/2024*', '2129/105'), isTrue);
    expect(potrivesteNumar('14993/299/2026', '2799'), isFalse);
    expect(potrivesteNumar('14993/299/2026', ''), isTrue);
  });
}
