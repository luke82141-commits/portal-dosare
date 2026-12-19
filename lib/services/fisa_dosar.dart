import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/dosar_model.dart';
import '../utils/formatare.dart';

/// Tot ce intră în fișa PDF a unui dosar (macheta 26): etapele de la fond în
/// sus, ședințele scoase de pe portal și starea dosarului în aplicație.
class FisaDosar {
  /// Etapele, de la fond la ultima.
  final List<Dosar> etape;

  /// Ședințele scoase de pe portal, după cheia etapei.
  final Map<String, List<SedintaStearsa>> sterse;

  /// „Clasat la 15.12.2026”, „În urmărire” etc.
  final String stare;

  /// Partea mea, după etapă și parte.
  final bool Function(Dosar etapa, Parte parte) esteMea;

  const FisaDosar({
    required this.etape,
    required this.stare,
    required this.esteMea,
    this.sterse = const {},
  });

  String get numar => etape.last.numar;
}

class FonturiFisa {
  final pw.Font normal;
  final pw.Font semibold;
  final pw.Font bold;
  const FonturiFisa(this.normal, this.semibold, this.bold);
}

/// Numele fișierului: „Fisa 1234-299-2026.pdf” sau „Fise dosare (3).pdf”.
String numeFisierFisa(List<FisaDosar> fise) => fise.length == 1
    ? 'Fisa ${fise.single.numar.replaceAll('/', '-')}.pdf'
    : 'Fise dosare (${fise.length}).pdf';

String _etapa(Dosar d) {
  final s = d.stadiuProcesual.trim();
  if (s.isEmpty) return 'Fond';
  return '${s[0].toUpperCase()}${s.substring(1).toLowerCase()}';
}

/// O ședință din fișă; [stearsa] e nenul pentru cele scoase de pe portal.
typedef RandSedinta = ({Sedinta sedinta, Dosar etapa, SedintaStearsa? stearsa});

/// Ședințele tuturor etapelor, cele mai noi primele, cu cele scoase de pe
/// portal puse la data lor.
List<RandSedinta> sedinteFisa(FisaDosar f) {
  final l = <RandSedinta>[
    for (final d in f.etape) ...[
      for (final s in d.sedinte) (sedinta: s, etapa: d, stearsa: null),
      for (final x in f.sterse[d.cheie] ?? const <SedintaStearsa>[])
        (sedinta: x.sedinta, etapa: d, stearsa: x),
    ],
  ];
  final zero = DateTime(1900);
  l.sort((a, b) => (b.sedinta.data ?? zero).compareTo(a.sedinta.data ?? zero));
  return l;
}

/// Soluția ultimei ședințe cu soluție a etapei: „Admite în parte · 12.06.2026”.
String solutieEtapa(Dosar d) {
  final cu = [
    for (final s in d.sedinte)
      if (s.solutie.trim().isNotEmpty) s,
  ];
  if (cu.isEmpty) return 'În curs';
  final zero = DateTime(1900);
  cu.sort((a, b) => (b.data ?? zero).compareTo(a.data ?? zero));
  final s = cu.first;
  final data = formateazaData(s.dataPronuntare ?? s.data);
  return data.isEmpty ? s.solutie.trim() : '${s.solutie.trim()} · $data';
}

const _primar = PdfColor.fromInt(0xFF1E3A8A);
const _auriu = PdfColor.fromInt(0xFFC5952B);
const _fundalAuriu = PdfColor.fromInt(0xFFFBF5E4);
const _gri = PdfColor.fromInt(0xFF667085);
const _griDeschis = PdfColor.fromInt(0xFF9AA0AC);
const _linie = PdfColor.fromInt(0xFFE3E6EE);
const _text = PdfColor.fromInt(0xFF1B2236);

/// Fișele, câte una sau mai multe în același PDF (fiecare de la pagină nouă).
Future<Uint8List> fisaDosarPdf(
  List<FisaDosar> fise,
  FonturiFisa f, {
  required DateTime acum,
}) {
  final doc = pw.Document(
    title: fise.length == 1
        ? 'Fișa dosarului ${fise.single.numar}'
        : 'Fișe dosare',
    author: 'Portal Dosare',
  );
  const cm = PdfPageFormat.cm;

  pw.TextStyle st(
    double m, {
    pw.Font? font,
    PdfColor culoare = _text,
    bool taiat = false,
  }) => pw.TextStyle(
    font: font ?? f.normal,
    fontSize: m,
    color: culoare,
    decoration: taiat ? pw.TextDecoration.lineThrough : null,
    decorationColor: _griDeschis,
  );

  pw.Widget titlu(String t) => pw.Container(
    margin: const pw.EdgeInsets.only(top: 16, bottom: 4),
    padding: const pw.EdgeInsets.only(bottom: 3),
    decoration: const pw.BoxDecoration(
      border: pw.Border(bottom: pw.BorderSide(color: _linie, width: 0.8)),
    ),
    child: pw.Row(
      children: [
        pw.Expanded(
          child: pw.Text(
            t.toUpperCase(),
            style: st(
              8.5,
              font: f.bold,
              culoare: _primar,
            ).copyWith(letterSpacing: 0.8),
          ),
        ),
      ],
    ),
  );

  pw.Widget cel(String t, {pw.TextStyle? stil}) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
    child: pw.Text(t, style: stil ?? st(9)),
  );

  pw.TableRow antet(List<String> h) => pw.TableRow(
    children: [
      for (final x in h)
        cel(
          x.toUpperCase(),
          stil: st(7, font: f.semibold, culoare: _gri),
        ),
    ],
  );

  const sub = pw.BoxDecoration(
    border: pw.Border(bottom: pw.BorderSide(color: _linie, width: 0.5)),
  );

  List<pw.Widget> fisa(FisaDosar x) {
    final ultima = x.etape.last;
    final fond = x.etape.first;
    final mea = [
      for (final p in ultima.parti)
        if (x.esteMea(ultima, p)) p.nume,
    ];
    final altele = [
      for (final p in ultima.parti)
        if (!x.esteMea(ultima, p)) p.nume,
    ];
    final subtitlu = [
      if (ultima.obiect.trim().isNotEmpty) _majuscula(ultima.obiect.trim()),
      if (ultima.categorie.trim().isNotEmpty) ultima.categorie.trim(),
      if (mea.isNotEmpty && altele.isNotEmpty)
        '${mea.first} c. ${altele.first}',
    ].join(' · ');

    String calitateLaFond(Parte p) {
      if (identical(fond, ultima)) return '';
      for (final q in fond.parti) {
        if (q.nume.trim().toLowerCase() == p.nume.trim().toLowerCase())
          return q.calitate;
      }
      return '';
    }

    final sedinte = sedinteFisa(x);
    return [
      pw.Container(
        padding: const pw.EdgeInsets.only(bottom: 8),
        decoration: const pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: _primar, width: 2.2)),
        ),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Text(
                'Portal Dosare · Fișa dosarului',
                style: st(9.5, font: f.bold, culoare: _primar),
              ),
            ),
            pw.Text(
              'Generată ${formateazaDataOra(acum)}\n'
              'Sursa: ${ultima.sursa.isEmpty ? 'portal.just.ro' : ultima.sursa}',
              textAlign: pw.TextAlign.right,
              style: st(8, culoare: _gri),
            ),
          ],
        ),
      ),
      pw.SizedBox(height: 12),
      pw.Text(x.numar, style: st(20, font: f.bold)),
      if (subtitlu.isNotEmpty) ...[
        pw.SizedBox(height: 2),
        pw.Text(subtitlu, style: st(10, culoare: _gri)),
      ],
      pw.SizedBox(height: 7),
      pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
        decoration: pw.BoxDecoration(
          color: const PdfColor.fromInt(0xFFEEF0F4),
          borderRadius: pw.BorderRadius.circular(8),
        ),
        child: pw.Text(
          x.stare,
          style: st(8, font: f.semibold, culoare: _gri),
        ),
      ),
      titlu('Etape'),
      pw.Table(
        columnWidths: const {
          0: pw.FixedColumnWidth(1.4 * cm),
          1: pw.FlexColumnWidth(3),
          2: pw.FlexColumnWidth(2.2),
          3: pw.FixedColumnWidth(2 * cm),
          4: pw.FlexColumnWidth(3.4),
        },
        children: [
          antet([
            'Etapa',
            'Instanța',
            'Secția / Complet',
            'Înregistrat',
            'Soluție',
          ]),
          for (final d in x.etape)
            pw.TableRow(
              decoration: sub,
              children: [
                cel(
                  _etapa(d),
                  stil: st(9, font: f.bold, culoare: _primar),
                ),
                cel(d.instanta),
                cel(
                  [
                    if (d.sectie.trim().isNotEmpty) d.sectie.trim(),
                    if (_complet(d).isNotEmpty) _complet(d),
                  ].join(' · '),
                ),
                cel(formateazaData(d.data)),
                cel(solutieEtapa(d), stil: st(9, font: f.semibold)),
              ],
            ),
        ],
      ),
      titlu('Părți'),
      pw.Table(
        columnWidths: const {
          0: pw.FlexColumnWidth(4),
          1: pw.FlexColumnWidth(2.2),
          2: pw.FlexColumnWidth(2),
        },
        children: [
          antet(['Nume', 'Calitate (etapa curentă)', 'La fond']),
          for (final p in ultima.parti)
            if (x.esteMea(ultima, p))
              pw.TableRow(
                decoration: const pw.BoxDecoration(
                  color: _fundalAuriu,
                  border: pw.Border(
                    left: pw.BorderSide(color: _auriu, width: 2.5),
                    bottom: pw.BorderSide(color: _linie, width: 0.5),
                  ),
                ),
                children: [
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 4,
                    ),
                    child: pw.RichText(
                      text: pw.TextSpan(
                        children: [
                          pw.TextSpan(
                            text: p.nume,
                            style: st(9, font: f.bold),
                          ),
                          pw.TextSpan(text: ' · partea mea', style: st(9)),
                        ],
                      ),
                    ),
                  ),
                  cel(p.calitate),
                  cel(calitateLaFond(p)),
                ],
              )
            else
              pw.TableRow(
                decoration: sub,
                children: [
                  cel(p.nume),
                  cel(p.calitate),
                  cel(calitateLaFond(p)),
                ],
              ),
        ],
      ),
      titlu('Ședințe'),
      if (sedinte.isEmpty)
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 4),
          child: pw.Text(
            'Nicio ședință pe portal.',
            style: st(9, culoare: _gri),
          ),
        )
      else
        pw.Table(
          columnWidths: const {
            0: pw.FixedColumnWidth(3.1 * cm),
            1: pw.FixedColumnWidth(1.4 * cm),
            2: pw.FixedColumnWidth(1.9 * cm),
            3: pw.FlexColumnWidth(1),
          },
          children: [
            antet(['Data', 'Etapa', 'Complet', 'Soluție']),
            for (final r in sedinte) ..._randSedinta(r, f, st, cel, sub),
          ],
        ),
    ];
  }

  for (final x in fise) {
    doc.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4.copyWith(
            marginLeft: 1.8 * cm,
            marginRight: 1.8 * cm,
            marginTop: 1.6 * cm,
            marginBottom: 1.6 * cm,
          ),
          theme: pw.ThemeData.withFont(base: f.normal, bold: f.bold),
        ),
        footer: (context) => pw.Container(
          margin: const pw.EdgeInsets.only(top: 10),
          padding: const pw.EdgeInsets.only(top: 5),
          decoration: const pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: _linie, width: 0.6)),
          ),
          child: pw.Row(
            children: [
              pw.Expanded(
                child: pw.Text(
                  'Date preluate de pe portalul instanțelor; nu au valoare oficială.',
                  style: st(7.5, culoare: _griDeschis),
                ),
              ),
              pw.Text(
                '${x.numar} · Pagina ${context.pageNumber} din ${context.pagesCount}',
                style: st(7.5, culoare: _griDeschis),
              ),
            ],
          ),
        ),
        build: (context) => fisa(x),
      ),
    );
  }
  return doc.save();
}

List<pw.TableRow> _randSedinta(
  RandSedinta r,
  FonturiFisa f,
  pw.TextStyle Function(double, {pw.Font? font, PdfColor culoare, bool taiat})
  st,
  pw.Widget Function(String, {pw.TextStyle? stil}) cel,
  pw.BoxDecoration sub,
) {
  final s = r.sedinta;
  final x = r.stearsa;
  final taiatTot = x != null && !x.doarSolutia;
  final taiatSol = x != null;
  final data = [
    formateazaData(s.data),
    if (s.ora.trim().isNotEmpty) s.ora.trim(),
  ].join(', ');
  final document = [
    if (s.document.trim().isNotEmpty) s.document.trim(),
    if (s.numarDocument.trim().isNotEmpty) s.numarDocument.trim(),
  ].join(' ');
  final solutie = pw.Padding(
    padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        if (s.solutie.trim().isNotEmpty)
          pw.Text(
            textPentruPdf(s.solutie).trim(),
            style: taiatSol
                ? st(9, culoare: _griDeschis, taiat: true)
                : st(9, font: f.semibold),
          ),
        if (s.solutieSumar.trim().isNotEmpty)
          pw.Text(
            textPentruPdf(s.solutieSumar).trim(),
            style: taiatSol
                ? st(8.5, culoare: _griDeschis, taiat: true)
                : st(8.5),
          ),
        if (s.solutie.trim().isEmpty && s.solutieSumar.trim().isEmpty)
          pw.Text(
            (s.data?.isAfter(DateTime.now()) ?? false) ? 'Termen' : '—',
            style: st(9, culoare: _gri),
          ),
        if (document.isNotEmpty && !taiatSol)
          pw.Text(
            '$document${s.dataDocument == null ? '' : ' din ${formateazaData(s.dataDocument)}'}',
            style: st(8, culoare: _gri),
          ),
        if (x != null)
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 2),
            child: pw.Text(
              '${x.doarSolutia ? 'Soluție scoasă' : 'Șters'} de pe portal · '
              'apărea până la ${formateazaData(x.stearsaLa)}',
              style: st(7.5, font: f.semibold, culoare: _gri),
            ),
          ),
      ],
    ),
  );
  final stilCel = taiatTot ? st(9, culoare: _griDeschis, taiat: true) : st(9);
  return [
    pw.TableRow(
      decoration: sub,
      children: [
        cel(data, stil: stilCel),
        cel(_etapa(r.etapa), stil: stilCel),
        cel(s.complet.trim(), stil: stilCel),
        solutie,
      ],
    ),
  ];
}

String _complet(Dosar d) {
  for (final s in d.sedinte.reversed) {
    if (s.complet.trim().isNotEmpty) return s.complet.trim();
  }
  return '';
}

String _majuscula(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';
