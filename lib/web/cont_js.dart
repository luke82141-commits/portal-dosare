import 'dart:js_interop';

@JS('portalCont')
external _PortalCont? get _cont;

extension type _PortalCont._(JSObject _) implements JSObject {
  external JSString? get email;
  external JSString? get nume;
  external JSPromise<JSString?> token(JSBoolean reinnoit);
  external JSPromise<JSAny?> iesire();
}

/// Contul Google cu care s-a intrat pe site (vezi web/portal_cont.js).
class ContWeb {
  ContWeb._();

  static bool get activ => _cont != null;
  static String? get email => _cont?.email?.toDart;
  static String? get nume => _cont?.nume?.toDart;

  /// Tokenul Firebase pentru serverul intermediar (valabil o oră; pagina îl
  /// reînnoiește singură).
  static Future<String?> token({bool reinnoit = false}) async {
    final c = _cont;
    if (c == null) return null;
    return (await c.token(reinnoit.toJS).toDart)?.toDart;
  }

  /// Salvează ultimele modificări pe cont, șterge datele din browser și
  /// revine la pagina de login.
  static Future<void> iesire() async {
    await _cont?.iesire().toDart;
  }
}
