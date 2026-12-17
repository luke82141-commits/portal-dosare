import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../web/cont.dart';

/// Clientul HTTP folosit de servicii. Pe telefon e cel obișnuit; pe site,
/// cererile către portaluri trec prin serverul nostru ([ClientPrinServer]),
/// pentru că browserul nu le poate face direct.
http.Client clientRetea() =>
    kIsWeb ? ClientPrinServer(http.Client()) : http.Client();

/// Pe site: trimite cererea la `/api/x/<portal>/<cale>` pe același server,
/// cu tokenul contului Google. Serverul o duce mai departe doar către
/// portalurile de mai jos.
///
/// Noul portal (portal-be.csm1909.ro) nu e aici: blochează serverele din
/// afara României, dar acceptă cereri direct din browser (CORS), deci
/// browserul utilizatorului îl întreabă singur, ca aplicația de telefon.
class ClientPrinServer extends http.BaseClient {
  static const Map<String, String> portaluri = {
    'portalquery.just.ro': 'portalquery',
    'legislatie.just.ro': 'legislatie',
    'api.scj.ro': 'iccj',
  };

  /// Antete pe care browserul nu le lasă setate (sau care n-au rost aici).
  static const _interzise = {
    'user-agent', 'origin', 'referer', 'cookie', 'host', 'accept-encoding',
    'connection', 'content-length',
  };

  final http.Client _interior;
  final Uri _baza;
  final Future<String?> Function({bool reinnoit}) _token;

  /// legislatie.just.ro taie conexiunile de la serverele din afara României
  /// și nu acceptă cereri din browser, deci merge printr-un releu Cloudflare
  /// (tool/portal_web/cloudflare/worker.js), care rulează lângă utilizator
  /// și verifică același token. Fără releu, merge prin serverul nostru.
  final Uri? _releuLegislatie;

  ClientPrinServer(
    this._interior, {
    Uri? baza,
    Future<String?> Function({bool reinnoit})? token,
    Uri? releuLegislatie,
    bool folosesteReleu = true,
  }) : _baza = baza ?? Uri.base,
       _token = token ?? ContWeb.token,
       _releuLegislatie = folosesteReleu ? (releuLegislatie ?? ContWeb.releuLegislatie) : null;

  /// Adresa de pe serverul nostru pentru o adresă de portal (sau null).
  Uri? adresaPrinServer(Uri url) {
    final prefix = portaluri[url.host];
    if (prefix == null) return null;
    final releu = _releuLegislatie;
    if (prefix == 'legislatie' && releu != null) {
      return releu.replace(path: url.path, query: url.hasQuery ? url.query : null, fragment: null);
    }
    return _baza.replace(
      path: '/api/x/$prefix${url.path}',
      query: url.hasQuery ? url.query : null,
      fragment: null,
    );
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final tinta = adresaPrinServer(request.url);
    if (tinta == null) return _interior.send(request);
    final corp = await request.finalize().toBytes();

    Future<http.StreamedResponse> trimite({bool reinnoit = false}) async {
      final r = http.Request(request.method, tinta)
        ..followRedirects = request.followRedirects
        ..bodyBytes = corp;
      request.headers.forEach((k, v) {
        if (!_interzise.contains(k.toLowerCase())) r.headers[k] = v;
      });
      final t = await _token(reinnoit: reinnoit);
      if (t != null) r.headers['Authorization'] = 'Bearer $t';
      return _interior.send(r);
    }

    final raspuns = await trimite();
    if (raspuns.statusCode != 401) return raspuns;
    // Tokenul tocmai a expirat: îl cerem din nou o singură dată.
    await raspuns.stream.drain<void>();
    return trimite(reinnoit: true);
  }

  @override
  void close() => _interior.close();
}
