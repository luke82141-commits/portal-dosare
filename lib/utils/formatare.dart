String _doua(int n) => n.toString().padLeft(2, '0');

/// 04.11.2026
String formateazaData(DateTime? d) =>
    d == null ? '' : '${_doua(d.day)}.${_doua(d.month)}.${d.year}';

/// 04.11.2026, 10:32
String formateazaDataOra(DateTime? d) =>
    d == null ? '' : '${formateazaData(d)}, ${_doua(d.hour)}:${_doua(d.minute)}';

String scurteaza(String s, [int max = 140]) {
  final t = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  return t.length <= max ? t : '${t.substring(0, max - 1).trimRight()}…';
}

/// „22.12”: ziua și luna, fără an.
String dataZiLuna(DateTime d) => '${_doua(d.day)}.${_doua(d.month)}';

/// Textul de pe portal, curățat pentru PDF: portalul trimite rânduri
/// terminate cu „\r\n” și uneori caractere invizibile, pe care fontul din
/// PDF le arată ca pătrățele.
String textPentruPdf(String s) => s
    .replaceAll('\r\n', '\n')
    .replaceAll(RegExp('[\r\u2028\u2029]'), '\n')
    .replaceAll(
      RegExp('[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F\u00AD\u200B-\u200F\u2060\uFEFF]'),
      '',
    )
    .replaceAll(RegExp(r'[ \t]+\n'), '\n');
