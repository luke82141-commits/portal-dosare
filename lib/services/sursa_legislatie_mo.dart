import 'legislatie_service.dart';
import 'monitor_oficial_service.dart';

const _luni = [
  'ianuarie', 'februarie', 'martie', 'aprilie', 'mai', 'iunie', 'iulie', 'august',
  'septembrie', 'octombrie', 'noiembrie', 'decembrie',
];

/// „MONITORUL OFICIAL nr. 1.050 bis din 24 noiembrie 2026” → numărul și ziua.
({String monitor, DateTime zi})? monitorDinPublicatie(String publicatie) {
  final m = RegExp(
    r'nr\.\s*([\d.]+)(\s*bis)?\s*din\s+(\d{1,2})\s+([a-zA-ZăâîșşțţĂÂÎȘŞȚŢ]+)\s+(\d{4})',
    caseSensitive: false,
  ).firstMatch(publicatie);
  if (m == null) return null;
  final luna = _luni.indexOf(fataDiacritice(m.group(4)!.toLowerCase())) + 1;
  if (luna == 0) return null;
  final nr = m.group(1)!.replaceAll('.', '');
  return (
    monitor: m.group(2) == null ? nr : '$nr bis',
    zi: DateTime(int.parse(m.group(5)!), luna, int.parse(m.group(3)!)),
  );
}

/// Ce caută sursa pentru ziua [zi]: „din 24 noiembrie 2026”. Titlul din
/// serviciu conține și antetul („PUBLICAT ÎN: MONITORUL OFICIAL nr. … din
/// 24 noiembrie 2026”), deci fraza prinde actele publicate atunci (și pe
/// cele emise atunci, pe care le scoatem după câmpul Publicatie).
String frazaZi(DateTime zi) => 'din ${zi.day} ${_luni[zi.month - 1]} ${zi.year}';

ActPublicat? actPublicatDin(ActNormativ a, DateTime zi) {
  final mo = monitorDinPublicatie(a.publicatie);
  if (mo == null || mo.zi != DateTime(zi.year, zi.month, zi.day)) return null;
  final titlu = titluCurat(a.titlu);
  final dec = emitentCuDispozitiv(a.emitent) ? rezultatDecizie(a.text) : null;
  return ActPublicat(
    tip: a.tipAct,
    numar: a.numar,
    titlu: _faraDenumire(titlu),
    emitent: a.emitent,
    monitor: mo.monitor,
    dataPublicarii: mo.zi,
    link: a.linkHtml,
    dataActului: dataActuluiDin(titlu),
    rezultat: dec?.rezultat,
    dispozitiv: dec?.dispozitiv ?? '',
  );
}

/// Instanțele ale căror decizii au dispozitiv de citit: Curtea
/// Constituțională și Înalta Curte de Casație și Justiție.
bool emitentCuDispozitiv(String emitent) {
  final e = fataDiacritice(emitent.toLowerCase());
  return e.contains('curtea constitutional') || e.contains('inalta curte');
}

/// Dispozitivul unei decizii CCR/ÎCCJ: textul de după ultimul „DECIDE:”.
/// Întoarce null dacă nu îl găsim (fără să ghicim din considerente).
({RezultatDecizie rezultat, String dispozitiv})? rezultatDecizie(String text) {
  if (text.isEmpty) return null;
  final decide = RegExp(r'D\s?E\s?C\s?I\s?D\s?E\s*:').allMatches(text).lastOrNull;
  if (decide == null) return null;
  final dupa = text.substring(decide.end).trim();
  // Primul paragraf (nu prima frază: „Dosarul nr. 123/2/2020” are puncte).
  final paragraf = dupa
      .split('\n')
      .map((l) => l.trim())
      .firstWhere((l) => RegExp(r'[A-Za-zĂÂÎȘŞȚŢăâîșşțţ]{3}').hasMatch(l), orElse: () => '')
      .replaceFirst(RegExp(r'^(\d+|[IVX]+)\s*[.)]\s*'), '')
      .replaceAll(RegExp(r'\s+'), ' ');
  if (paragraf.isEmpty) return null;
  final fraza = paragraf.length > 400 ? '${paragraf.substring(0, 400).trimRight()}…' : paragraf;
  final f = fataDiacritice(fraza.toLowerCase());
  final RezultatDecizie r;
  if (RegExp(r'^respinge\b[^.]{0,40}\b(ca |fiind )?(devenit[aă]? )?inadmisibil').hasMatch(f)) {
    r = RezultatDecizie.inadmisibil;
  } else if (f.startsWith('respinge')) {
    r = RezultatDecizie.respins;
  } else if (f.startsWith('admite') || f.startsWith('constata ca')) {
    r = RezultatDecizie.admis;
  } else {
    return null;
  }
  return (rezultat: r, dispozitiv: fraza);
}

/// „ORDIN nr. 487 din 15 decembrie 2026 privind …” → 15.12.2026. Doar data
/// din antetul titlului, nu altele din text.
DateTime? dataActuluiDin(String titlu) {
  final m = RegExp(r'^[^\n]{0,80}?\bdin\s+(\d{1,2})\s+([a-zA-ZăâîșşțţĂÂÎȘŞȚŢ]+)\s+(\d{4})')
      .firstMatch(titlu);
  if (m == null) return null;
  final luna = _luni.indexOf(fataDiacritice(m.group(2)!.toLowerCase())) + 1;
  if (luna == 0) return null;
  return DateTime(int.parse(m.group(3)!), luna, int.parse(m.group(1)!));
}

/// „LEGE nr. 312 din 20 noiembrie 2026 privind …” → „privind …”.
String _faraDenumire(String titlu) {
  final m = RegExp(r'^.*?\bdin\s+\d{1,2}\s+[a-zA-ZăâîșşțţĂÂÎȘŞȚŢ]+\s+\d{4}\s*').firstMatch(titlu);
  final rest = m == null ? titlu : titlu.substring(m.end);
  return rest.trim().isEmpty ? titlu.trim() : rest.trim();
}

/// Monitorul Oficial din Portalul Legislativ (legislatie.just.ro), prin
/// serviciul SOAP gratuit al aplicației.
///
/// DE VERIFICAT pe un telefon sau PC din România (din cloud site-ul e
/// blocat): dacă SearchTitlu caută și în antet („PUBLICAT ÎN …”) și cât
/// de repede apar actele după publicare.
class SursaLegislatieMO implements SursaMonitorOficial {
  final LegislatieService _serviciu;

  SursaLegislatieMO({LegislatieService? serviciu})
    : _serviciu = serviciu ?? LegislatieService.instance;

  /// Un Monitor are de obicei 5–15 acte, o zi 20–80. Peste atâtea pagini
  /// ne oprim, ca să nu încărcăm serviciul public.
  static const maxPagini = 15;

  @override
  String get nume => 'Portalul Legislativ (legislatie.just.ro)';

  @override
  Future<List<ActPublicat>> actePublicate(DateTime zi, {void Function(int acte)? progres}) async {
    final cerere = CerereLegislatie(titlu: frazaZi(zi), an: zi.year);
    final acte = <ActPublicat>[];
    final vazute = <String>{};
    for (var p = 1; p <= maxPagini; p++) {
      final PaginaLegislatie pagina;
      try {
        pagina = await _serviciu.cauta(cerere, pagina: p, simplu: true);
      } on LegislatieException catch (e) {
        if (p == 1) throw MonitorOficialException(e.mesaj);
        break;
      }
      for (final a in pagina.acte) {
        final x = actPublicatDin(a, zi);
        if (x != null && vazute.add(x.cheie)) acte.add(x);
      }
      progres?.call(acte.length);
      if (!pagina.maiSunt) break;
    }
    return acte;
  }
}
