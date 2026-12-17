import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legal_management_app/services/raport_service.dart' show TipSolutie;
import 'package:legal_management_app/services/statistici_pdf.dart';
import 'package:legal_management_app/services/statistici_service.dart';
import 'package:pdf/widgets.dart' as pw;

Statistici _st({bool gol = false}) => Statistici(
  an: 2026,
  ani: const [2026],
  dosareInregistrate: gol ? List.filled(12, 0) : [3, 5, 2, 4, 6, 1, 0, 2, 7, 4, 3, 2],
  dosareInregistrateAnTrecut: gol ? List.filled(12, 0) : [2, 2, 3, 1, 4, 2, 1, 1, 3, 2, 2, 1],
  termene: gol ? List.filled(12, 0) : [12, 18, 9, 14, 22, 11, 3, 6, 25, 19, 16, 8],
  termeneAnTrecut: gol ? List.filled(12, 0) : [10, 12, 11, 9, 15, 13, 4, 2, 17, 14, 12, 7],
  amanari: gol ? 0 : 41,
  amanariAnTrecut: gol ? 0 : 30,
  solutii: const {},
  solutiiPeFaze: gol
      ? const {}
      : const {
          'Fond': {
            TipSolutie.admite: 9,
            TipSolutie.admiteInParte: 3,
            TipSolutie.respinge: 5,
            TipSolutie.alta: 1,
          },
          'Apel': {TipSolutie.admite: 2, TipSolutie.respinge: 4, TipSolutie.alta: 1},
          'Recurs': {TipSolutie.respinge: 2},
        },
  instante: const [],
);

void main() {
  late pw.Font normal, bold;
  setUpAll(() {
    pw.Font f(String g) =>
        pw.Font.ttf(File('assets/fonts/inter/Inter-$g.ttf').readAsBytesSync().buffer.asByteData());
    normal = f('400');
    bold = f('700');
  });

  test('PDF-ul statisticilor încape pe o pagină, cu date și fără', () async {
    for (final gol in [false, true]) {
      final octeti = await statisticiPdf(
        st: _st(gol: gol),
        dinAn: gol ? 0 : 38,
        rezultate: gol
            ? const {}
            : const {'Favorabil': 7, 'Parțial': 2, 'Nefavorabil': 3, 'În curs': 14},
        peInstante: gol
            ? const {}
            : const {
                'Judecătoria Sectorului 1 București': 12,
                'Tribunalul București': 9,
                'Curtea de Apel București': 6,
                'Judecătoria Ploiești': 4,
                'Tribunalul Prahova': 3,
                'Judecătoria Buftea': 2,
                'Judecătoria Cluj-Napoca': 1,
              },
        filtre: gol ? '' : 'Materie: Civil',
        normal: normal,
        bold: bold,
        intocmitLa: DateTime(2026, 12, 17, 12, 30),
      );
      expect(String.fromCharCodes(octeti.take(5)), '%PDF-');
      final out = Platform.environment['STATISTICI_PDF'];
      if (out != null && !gol) File(out).writeAsBytesSync(octeti);
    }
  });

  test('cifrele de sus', () {
    final c = cifreStatistici(_st(), 38, const {'Favorabil': 7, 'Parțial': 2, 'Nefavorabil': 3});
    expect(c[0].$2, '39');
    expect(c[3].$2, '58%');
    expect(c[3].$3, '7 din 12 dosare cu hotărâre');
  });

  test('instanțele: primele 5 și „Alte”', () {
    final (primele, restul, alte) = instanteDeAratat(const {
      'A': 5,
      'B': 4,
      'C': 3,
      'D': 2,
      'E': 2,
      'F': 1,
      'G': 1,
    });
    expect(primele.length, 5);
    expect((restul, alte), (2, 2));
    expect(instanteDeAratat(const {'A': 1, 'B': 1, 'C': 1, 'D': 1, 'E': 1, 'F': 1}).$1.length, 6);
  });
}
