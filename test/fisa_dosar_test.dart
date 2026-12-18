import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:legal_management_app/models/dosar_model.dart';
import 'package:legal_management_app/services/fisa_dosar.dart';

Sedinta _s(int luna, int zi, {String solutie = '', String sumar = ''}) => Sedinta(
  complet: 'C5',
  data: DateTime(2026, luna, zi),
  ora: '09:00',
  solutie: solutie,
  solutieSumar: sumar,
  dataPronuntare: null,
  document: '',
  numarDocument: '',
  dataDocument: null,
);

Dosar _d(String stadiu, String inst, List<Sedinta> sedinte) => Dosar(
  numar: '1234/299/2026',
  data: DateTime(2026, 1, 10),
  institutie: inst,
  obiect: 'pretenții',
  stadiuProcesual: stadiu,
  sectie: 'Secția civilă',
  categorie: 'Civil',
  parti: const [
    Parte(nume: 'Exemplu Construct SRL', calitate: 'Intimat'),
    Parte(nume: 'Parte Exemplu', calitate: 'Apelant'),
  ],
  sedinte: sedinte,
);

void main() {
  final fond = _d('Fond', 'JudecatoriaSECTORUL1BUCURESTI', [
    _s(3, 11, solutie: 'Amână cauza'),
    _s(6, 12, solutie: 'Admite în parte', sumar: 'Admite în parte cererea.'),
  ]);
  final apel = _d('Apel', 'TribunalulBUCURESTI', [_s(11, 10, solutie: 'Respinge apelul')]);
  final fisa = FisaDosar(
    etape: [fond, apel],
    stare: 'Clasat la 15.12.2026',
    esteMea: (d, p) => p.nume.startsWith('Exemplu'),
    sterse: {
      apel.cheie: [
        SedintaStearsa(sedinta: _s(10, 26, solutie: 'Amână cauza'), stearsaLa: DateTime(2026, 10, 30)),
      ],
    },
  );

  test('ședințele din toate etapele, cele scoase de pe portal la data lor', () {
    final l = sedinteFisa(fisa);
    expect([for (final r in l) r.sedinta.data!.month], [11, 10, 6, 3]);
    expect(l[1].stearsa, isNotNull);
    expect(l[0].etapa.stadiuProcesual, 'Apel');
    expect(solutieEtapa(fond), 'Admite în parte · 12.06.2026');
    expect(solutieEtapa(_d('Apel', 'X', const [])), 'În curs');
    expect(numeFisierFisa([fisa]), 'Fisa 1234-299-2026.pdf');
    expect(numeFisierFisa([fisa, fisa]), 'Fise dosare (2).pdf');
  });

  test('PDF-ul se creează, cu o fișă sau mai multe', () async {
    pw.Font f(int g) =>
        pw.Font.ttf(File('assets/fonts/inter/Inter-$g.ttf').readAsBytesSync().buffer.asByteData());
    final fonturi = FonturiFisa(f(400), f(600), f(700));
    final unu = await fisaDosarPdf([fisa], fonturi, acum: DateTime(2026, 12, 18, 11, 15));
    expect(String.fromCharCodes(unu.take(5)), '%PDF-');
    final doua = await fisaDosarPdf([fisa, fisa], fonturi, acum: DateTime(2026, 12, 18));
    expect(doua.length, greaterThan(unu.length));
    final out = Platform.environment['FISA_PDF'];
    if (out != null) File(out).writeAsBytesSync(unu);
  });
}
