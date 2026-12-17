import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../utils/formatare.dart';
import 'raport_service.dart' show TipSolutie;
import 'statistici_service.dart';

// Exportul paginii Statistici într-un PDF de o pagină A4: aceleași cifre și
// grafice ca pe ecran, plus numerele din grafice, ca să se poată citi și
// tipărit alb-negru.

const _primar = PdfColor.fromInt(0xFF1F3A93);
const _auriu = PdfColor.fromInt(0xFFB8892F);
const _text = PdfColor.fromInt(0xFF1A1F36);
const _secundar = PdfColor.fromInt(0xFF6B7185);
const _linie = PdfColor.fromInt(0xFFE6E8EF);
const _fundal = PdfColor.fromInt(0xFFF5F6FA);
const _albastru = PdfColor.fromInt(0xFF2A78D6);
const _gri = PdfColor.fromInt(0xFFC9CDD6);
const _verde = PdfColor.fromInt(0xFF1BAF7A);
const _rosu = PdfColor.fromInt(0xFFD64545);

const culoriSolutiiPdf = {
  TipSolutie.admite: PdfColor.fromInt(0xFF2A78D6),
  TipSolutie.admiteInParte: PdfColor.fromInt(0xFFEB6834),
  TipSolutie.respinge: PdfColor.fromInt(0xFF1BAF7A),
  TipSolutie.alta: PdfColor.fromInt(0xFFEDA100),
};

/// Rândurile „rezultatul pentru partea mea”: cheie, nume afișat, culoare.
const randuriRezultatPdf = [
  ('Favorabil', 'Favorabil', PdfColor.fromInt(0xFF1BAF7A)),
  ('Parțial', 'Parțial favorabil', PdfColor.fromInt(0xFFEDA100)),
  ('Nefavorabil', 'Nefavorabil', PdfColor.fromInt(0xFFEB6834)),
  ('În curs', 'În curs (fără hotărâre)', PdfColor.fromInt(0xFFC9CDD6)),
];

const _luni = ['Ian', 'Feb', 'Mar', 'Apr', 'Mai', 'Iun', 'Iul', 'Aug', 'Sep', 'Oct', 'Noi', 'Dec'];

/// O cifră din rândul de sus: titlu, valoare, explicație și dacă e o
/// creștere (true), o scădere (false) sau nimic de comparat (null).
typedef CifraStatistica = (String titlu, String valoare, String sub, bool? crestere);

/// Cele patru cifre de sus, aceleași pe ecran și în PDF.
List<CifraStatistica> cifreStatistici(Statistici st, int dinAn, Map<String, int> rezultate) {
  final anTrecut = st.perioadaTrecuta;
  final dif = st.totalDosare - st.totalDosareAnTrecut;
  final fav = rezultate['Favorabil'] ?? 0;
  final incheiate = fav + (rezultate['Parțial'] ?? 0) + (rezultate['Nefavorabil'] ?? 0);
  final faraComparatie = st.totalDosareAnTrecut == 0 && dif == 0;
  final varTermene = variatie(st.totalTermene, st.totalTermeneAnTrecut, anTrecut);
  return [
    (
      'Dosare înregistrate în ${st.perioada}',
      '${st.totalDosare}',
      faraComparatie
          ? '$dinAn dosare cu activitate în ${st.perioada}'
          : '${dif.abs()} ${dif >= 0 ? 'mai multe' : 'mai puține'} decât în $anTrecut',
      faraComparatie ? null : dif >= 0,
    ),
    (
      'Termene',
      '${st.totalTermene}',
      varTermene,
      varTermene.isEmpty || varTermene.startsWith('la fel')
          ? null
          : st.totalTermene >= st.totalTermeneAnTrecut,
    ),
    (
      'Amânări',
      '${st.amanari}',
      st.totalTermene == 0 ? '' : '${(st.amanari * 100 / st.totalTermene).round()}% din termene',
      null,
    ),
    (
      'Rezultat favorabil părții mele',
      incheiate == 0 ? '—' : '${(fav * 100 / incheiate).round()}%',
      incheiate == 0
          ? 'Marchează „partea mea” în dosare'
          : '$fav din $incheiate dosare cu hotărâre',
      null,
    ),
  ];
}

/// Instanțele ordonate descrescător; după primele 5 (sau 6, dacă sunt
/// exact 6) restul se adună într-un rând „Alte N instanțe”.
(List<MapEntry<String, int>>, int restul, int alte) instanteDeAratat(Map<String, int> numar) {
  final lista = numar.entries.toList()
    ..sort((a, b) => b.value != a.value ? b.value.compareTo(a.value) : a.key.compareTo(b.key));
  final cate = lista.length == 6 ? 6 : 5;
  final restul = lista.skip(cate).toList();
  return (lista.take(cate).toList(), restul.length, restul.fold(0, (a, e) => a + e.value));
}

/// Fazele procesuale în ordinea Fond, Apel, Recurs, apoi celelalte.
List<MapEntry<String, Map<TipSolutie, int>>> fazeOrdonate(Statistici st) =>
    st.solutiiPeFaze.entries.toList()..sort((a, b) {
      int r(String f) {
        final i = ['Fond', 'Apel', 'Recurs'].indexOf(f);
        return i < 0 ? 9 : i;
      }

      return r(a.key).compareTo(r(b.key));
    });

/// Valoarea de sus a axei: 4, 5, 10, 20, 25, 50, 100…
double maxRotund(int m) {
  if (m <= 4) return 4;
  final pas = math.pow(10, (math.log(m) / math.ln10).floor()).toDouble();
  for (final k in [1, 2, 2.5, 5, 10]) {
    if (k * pas >= m) return k * pas;
  }
  return 10 * pas;
}

Future<Uint8List> statisticiPdf({
  required Statistici st,
  required int dinAn,
  required Map<String, int> rezultate,
  required Map<String, int> peInstante,
  required String filtre,
  required pw.Font normal,
  required pw.Font bold,
  DateTime? intocmitLa,
}) {
  final acum = intocmitLa ?? DateTime.now();
  final doc = pw.Document(title: 'Statistici ${st.perioada}', author: 'Portal Dosare');

  pw.TextStyle t(double marime, {bool ingrosat = false, PdfColor culoare = _text}) =>
      pw.TextStyle(font: ingrosat ? bold : normal, fontSize: marime, color: culoare);

  pw.Widget card(String titlu, String sub, pw.Widget continut) => pw.Container(
    padding: const pw.EdgeInsets.all(12),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: _linie, width: 0.8),
      borderRadius: pw.BorderRadius.circular(6),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(titlu, style: t(11.5, ingrosat: true)),
        if (sub.isNotEmpty) ...[
          pw.SizedBox(height: 2),
          pw.Text(sub, style: t(8.5, culoare: _secundar)),
        ],
        pw.SizedBox(height: 10),
        continut,
      ],
    ),
  );

  pw.Widget legenda(PdfColor c, String text) => pw.Row(
    mainAxisSize: pw.MainAxisSize.min,
    children: [
      pw.Container(
        width: 8,
        height: 8,
        decoration: pw.BoxDecoration(color: c, borderRadius: pw.BorderRadius.circular(2)),
      ),
      pw.SizedBox(width: 4),
      pw.Text(text, style: t(8.5)),
    ],
  );

  pw.Widget baraSegmente(
    List<(int, PdfColor)> segmente, {
    double inaltime = 16,
    bool procente = false,
  }) {
    final total = segmente.fold(0, (a, s) => a + s.$1);
    if (total == 0) {
      return pw.Container(
        height: inaltime,
        decoration: pw.BoxDecoration(color: _fundal, borderRadius: pw.BorderRadius.circular(3)),
      );
    }
    final vizibile = [
      for (final s in segmente)
        if (s.$1 > 0) s,
    ];
    return pw.ClipRRect(
      horizontalRadius: 3,
      verticalRadius: 3,
      child: pw.SizedBox(
        height: inaltime,
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            for (final (i, (n, c)) in vizibile.indexed) ...[
              if (i > 0) pw.Container(width: 1.2, color: PdfColors.white),
              pw.Expanded(
                flex: n,
                child: pw.Container(
                  color: c,
                  alignment: pw.Alignment.center,
                  child: procente && n * 100 / total >= 9
                      ? pw.Text(
                          '${(n * 100 / total).round()}%',
                          style: t(7.5, ingrosat: true, culoare: PdfColors.white),
                        )
                      : null,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // Rândul de cifre.
  final cifre = pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      for (final (i, (titlu, valoare, sub, crestere)) in cifreStatistici(
        st,
        dinAn,
        rezultate,
      ).indexed) ...[
        if (i > 0) pw.SizedBox(width: 8),
        pw.Expanded(
          child: pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(color: _fundal, borderRadius: pw.BorderRadius.circular(6)),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(titlu, style: t(8.5, culoare: _secundar)),
                pw.SizedBox(height: 4),
                pw.Text(valoare, style: t(20, ingrosat: true)),
                pw.SizedBox(height: 3),
                pw.Text(
                  crestere == null || sub.isEmpty ? sub : '${crestere ? '↑' : '↓'} $sub',
                  style: t(8, culoare: crestere == null ? _secundar : (crestere ? _verde : _rosu)),
                ),
              ],
            ),
          ),
        ),
      ],
    ],
  );

  // Termene pe lună: bare grupate, anul ales albastru, anul trecut gri.
  final maxim = maxRotund([...st.termene, ...st.termeneAnTrecut].fold(0, math.max));
  const inaltime = 84.0;
  pw.Widget bara(int v, PdfColor c) => pw.Container(
    width: 9,
    height: v == 0 ? 0.6 : v / maxim * inaltime,
    decoration: pw.BoxDecoration(
      color: v == 0 ? _linie : c,
      borderRadius: const pw.BorderRadius.vertical(top: pw.Radius.circular(2)),
    ),
  );
  final termene = card(
    'Termene pe lună',
    '${st.perioada} comparat cu ${st.perioadaTrecuta}',
    pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          children: [
            legenda(_albastru, '${st.perioada}'),
            pw.SizedBox(width: 12),
            legenda(_gri, '${st.perioadaTrecuta}'),
          ],
        ),
        pw.SizedBox(height: 8),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.SizedBox(
              width: 22,
              height: inaltime,
              child: pw.Column(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  for (final v in [maxim, maxim / 2, 0.0])
                    pw.Text(
                      v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1),
                      style: t(7, culoare: _secundar),
                    ),
                ],
              ),
            ),
            pw.SizedBox(width: 6),
            pw.Expanded(
              child: pw.Container(
                height: inaltime,
                decoration: const pw.BoxDecoration(
                  border: pw.Border(bottom: pw.BorderSide(color: _secundar, width: 0.6)),
                ),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < 12; i++)
                      pw.Expanded(
                        child: pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.center,
                          crossAxisAlignment: pw.CrossAxisAlignment.end,
                          children: [
                            bara(st.termeneAnTrecut[i], _gri),
                            pw.SizedBox(width: 1.5),
                            bara(st.termene[i], _albastru),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 4),
        // Numerele sub fiecare lună: aici stă și „tabelul” graficului.
        for (final (eticheta, valori, stil) in [
          ('', _luni, t(7.5, culoare: _secundar)),
          ('${st.perioada}', [for (final v in st.termene) '$v'], t(7.5, ingrosat: true)),
          ('${st.perioadaTrecuta}', [for (final v in st.termeneAnTrecut) '$v'], t(7.5, culoare: _secundar)),
        ])
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 2),
            child: pw.Row(
              children: [
                pw.SizedBox(
                  width: 28,
                  child: pw.Text(eticheta, style: t(7.5, culoare: _secundar)),
                ),
                for (final v in valori)
                  pw.Expanded(
                    child: pw.Center(child: pw.Text(v, style: stil)),
                  ),
              ],
            ),
          ),
      ],
    ),
  );

  // Rezultatul pentru partea mea.
  final totalRez = rezultate.values.fold(0, (a, b) => a + b);
  final rezultat = card(
    'Rezultatul pentru partea mea',
    totalRez == 0
        ? 'Niciun dosar cu „partea mea” marcată'
        : 'din $totalRez ${totalRez == 1 ? 'dosar' : 'dosare'} cu „partea mea” marcată',
    pw.Column(
      children: [
        baraSegmente([
          for (final (k, _, c) in randuriRezultatPdf) (rezultate[k] ?? 0, c),
        ], inaltime: 18),
        pw.SizedBox(height: 8),
        for (final (k, nume, c) in randuriRezultatPdf)
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(vertical: 4),
            decoration: const pw.BoxDecoration(
              border: pw.Border(bottom: pw.BorderSide(color: _linie, width: 0.6)),
            ),
            child: pw.Row(
              children: [
                pw.Container(
                  width: 7,
                  height: 7,
                  decoration: pw.BoxDecoration(
                    color: c,
                    borderRadius: pw.BorderRadius.circular(3.5),
                  ),
                ),
                pw.SizedBox(width: 6),
                pw.Expanded(child: pw.Text(nume, style: t(9))),
                pw.Text('${rezultate[k] ?? 0}', style: t(9, ingrosat: true)),
                pw.SizedBox(
                  width: 34,
                  child: pw.Text(
                    totalRez == 0 ? '' : '${((rezultate[k] ?? 0) * 100 / totalRez).round()}%',
                    textAlign: pw.TextAlign.right,
                    style: t(8.5, culoare: _secundar),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );

  // Soluții pe faze.
  final faze = fazeOrdonate(st);
  final solutii = card(
    'Soluții pe faze procesuale',
    'Hotărârile pronunțate în ${st.perioada}',
    pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Wrap(
          spacing: 10,
          runSpacing: 4,
          children: [for (final s in ordineSolutii) legenda(culoriSolutiiPdf[s]!, numeSolutie(s))],
        ),
        pw.SizedBox(height: 8),
        if (faze.isEmpty)
          pw.Text(
            'Nicio hotărâre în ${st.perioada} pentru filtrele alese.',
            style: t(9, culoare: _secundar),
          ),
        for (final f in faze) ...[
          pw.Row(
            children: [
              pw.SizedBox(width: 60, child: pw.Text(f.key, style: t(9))),
              pw.Expanded(
                child: baraSegmente([
                  for (final s in ordineSolutii) (f.value[s] ?? 0, culoriSolutiiPdf[s]!),
                ], procente: true),
              ),
              pw.SizedBox(
                width: 28,
                child: pw.Text(
                  '${f.value.values.fold(0, (a, b) => a + b)}',
                  textAlign: pw.TextAlign.right,
                  style: t(8.5, culoare: _secundar),
                ),
              ),
            ],
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.only(left: 60, top: 2, bottom: 7),
            child: pw.Text(
              [for (final s in ordineSolutii) '${numeSolutie(s)}: ${f.value[s] ?? 0}'].join(' · '),
              style: t(7.5, culoare: _secundar),
            ),
          ),
        ],
      ],
    ),
  );

  // Dosare pe instanțe.
  final (primele, restul, alte) = instanteDeAratat(peInstante);
  final maximInst = [for (final e in primele) e.value, alte].fold(1, math.max);
  pw.Widget randInstanta(String nume, int n, PdfColor c) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 6),
    child: pw.Row(
      children: [
        pw.Expanded(flex: 6, child: pw.Text(nume, style: t(9), maxLines: 1)),
        pw.SizedBox(width: 6),
        pw.Expanded(
          flex: 3,
          child: pw.ClipRRect(
            horizontalRadius: 2,
            verticalRadius: 2,
            child: pw.SizedBox(
              height: 9,
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  if (n > 0)
                    pw.Expanded(
                      flex: n,
                      child: pw.Container(color: c),
                    ),
                  if (maximInst - n > 0)
                    pw.Expanded(
                      flex: maximInst - n,
                      child: pw.Container(color: _fundal),
                    ),
                ],
              ),
            ),
          ),
        ),
        pw.SizedBox(
          width: 26,
          child: pw.Text('$n', textAlign: pw.TextAlign.right, style: t(9, ingrosat: true)),
        ),
      ],
    ),
  );
  final instante = card(
    'Dosare pe instanțe',
    'Dosarele cu activitate în perioada aleasă',
    pw.Column(
      children: [
        if (primele.isEmpty) pw.Text('Niciun dosar.', style: t(9, culoare: _secundar)),
        for (final e in primele) randInstanta(e.key, e.value, _albastru),
        if (restul > 0)
          randInstanta('Alte $restul ${restul == 1 ? 'instanță' : 'instanțe'}', alte, _gri),
      ],
    ),
  );

  final ora = '${acum.hour.toString().padLeft(2, '0')}:${acum.minute.toString().padLeft(2, '0')}';
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4.copyWith(
        marginLeft: 1.6 * PdfPageFormat.cm,
        marginRight: 1.6 * PdfPageFormat.cm,
        marginTop: 1.2 * PdfPageFormat.cm,
        marginBottom: 1.2 * PdfPageFormat.cm,
      ),
      theme: pw.ThemeData.withFont(base: normal, bold: bold),
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      footer: (context) => pw.Row(
        children: [
          pw.Expanded(
            child: pw.Text(
              'Portal Dosare · cifrele provin din dosarele urmărite în aplicație și pot fi incomplete.',
              style: t(7.5, culoare: _secundar),
            ),
          ),
          pw.Text('pagina ${context.pageNumber}', style: t(7.5, culoare: _secundar)),
        ],
      ),
      build: (context) => [
        pw.Text('PORTAL DOSARE', style: t(8, ingrosat: true, culoare: _auriu)),
        pw.SizedBox(height: 2),
        pw.Text('Statistici ${st.perioada}', style: t(20, ingrosat: true, culoare: _primar)),
        pw.SizedBox(height: 4),
        pw.Text(
          'Dosarele urmărite · ${filtre.isEmpty ? 'fără filtre' : 'filtre: $filtre'}',
          style: t(9, culoare: _secundar),
        ),
        pw.Text('Întocmit la ${formateazaData(acum)}, ora $ora', style: t(9, culoare: _secundar)),
        pw.SizedBox(height: 12),
        cifre,
        pw.SizedBox(height: 10),
        termene,
        pw.SizedBox(height: 10),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(child: rezultat),
            pw.SizedBox(width: 10),
            pw.Expanded(child: instante),
          ],
        ),
        pw.SizedBox(height: 10),
        solutii,
      ],
    ),
  );
  return doc.save();
}
