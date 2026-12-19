import 'dart:js_interop';

@JS('portalCont')
external _PortalCont? get _cont;

@JS('portalSincronizeaza')
external set _portalSincronizeaza(JSFunction f);

@JS('PORTAL_RELEU_LEGISLATIE')
external JSString? get _releuLegislatie;

extension type _PortalCont._(JSObject _) implements JSObject {
  external JSString? get email;
  external JSString? get nume;
  external JSString? get uid;
  external JSString? bazaInitiala();
  external void predaChei(JSArray<JSString> chei);
  external JSPromise<JSString?> token(JSBoolean reinnoit);
  external JSPromise<JSAny?> iesire();
  external JSPromise<JSString?> tokenCalendar(JSBoolean interactiv);
  external JSPromise<JSString?> tokenDrive(JSBoolean interactiv);
}

/// Contul Google cu care s-a intrat pe site (vezi web/portal_cont.js).
class ContWeb {
  ContWeb._();

  static bool get activ => _cont != null;
  static String? get email => _cont?.email?.toDart;
  static String? get nume => _cont?.nume?.toDart;
  static String? get uid => _cont?.uid?.toDart;

  /// Ce era pe cont la intrare (text JSON), punctul de plecare al îmbinării.
  /// Pagina îl dă o singură dată.
  static String? bazaInitiala() => _cont?.bazaInitiala()?.toDart;

  /// Spune paginii că aceste chei le sincronizează aplicația (cu îmbinare),
  /// iar [sincronizeaza] e chemată de pagină la revenire și la ieșire.
  static void predaChei(List<String> chei, Future<void> Function() sincronizeaza) {
    final c = _cont;
    if (c == null) return;
    c.predaChei([for (final k in chei) k.toJS].toJS);
    _portalSincronizeaza = (() => sincronizeaza().toJS).toJS;
  }

  /// Releul Cloudflare pentru legislatie.just.ro (web/firebase_config.js),
  /// sau null dacă nu e configurat.
  static Uri? get releuLegislatie {
    final u = _releuLegislatie?.toDart ?? '';
    return u.startsWith('https://') ? Uri.parse(u) : null;
  }

  /// Tokenul Firebase pentru serverul intermediar (valabil o oră; pagina îl
  /// reînnoiește singură).
  static Future<String?> token({bool reinnoit = false}) async {
    final c = _cont;
    if (c == null) return null;
    return (await c.token(reinnoit.toJS).toDart)?.toDart;
  }

  /// Tokenul pentru Google Calendar (doar calendarele create de site). Cu
  /// [interactiv], deschide fereastra Google dacă nu e deja dat accesul;
  /// trebuie chemat direct din apăsarea unui buton.
  static Future<String?> tokenCalendar({bool interactiv = false}) async {
    final c = _cont;
    if (c == null) return null;
    return (await c.tokenCalendar(interactiv.toJS).toDart)?.toDart;
  }

  /// Tokenul pentru Google Drive (doar fișierele create de site), pentru
  /// backup. Cu [interactiv], deschide fereastra Google; din clic.
  static Future<String?> tokenDrive({bool interactiv = false}) async {
    final c = _cont;
    if (c == null) return null;
    return (await c.tokenDrive(interactiv.toJS).toDart)?.toDart;
  }

  /// Salvează ultimele modificări pe cont, șterge datele din browser și
  /// revine la pagina de login.
  static Future<void> iesire() async {
    await _cont?.iesire().toDart;
  }
}
