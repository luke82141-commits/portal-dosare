// Serverul intermediar al site-ului Portal Dosare (serverul OVH).
//
// Browserul nu poate interoga direct portalurile instanțelor (nu trimit
// antetele CORS, iar portalquery.just.ro e doar pe HTTP). Site-ul trimite
// cererile aici, iar serverul le duce mai departe, NUMAI către adresele din
// [gazde] și NUMAI pentru utilizatorii logați cu Google (token Firebase
// verificat la fiecare cerere).
//
// Nu salvează și nu scrie în jurnal conținutul cererilor sau răspunsurilor:
// jurnalul are doar ora, portalul, codul și durata.
//
// Pornire și instalare: vezi README.md din acest dosar.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Portalurile la care poate ajunge site-ul. Cheia e prefixul din adresa
/// `/api/x/<prefix>/...`; nimic altceva nu e permis (nu e un proxy deschis).
const Map<String, String> gazde = {
  'portalquery': 'http://portalquery.just.ro',
  'csm': 'https://portal-be.csm1909.ro',
  'legislatie': 'https://legislatie.just.ro',
  'iccj': 'http://api.scj.ro:97',
};

/// Antete suplimentare cerute de unele portaluri.
const Map<String, Map<String, String>> _anteteGazda = {
  'csm': {
    'Origin': 'https://portal.csm1909.ro',
    'Referer': 'https://portal.csm1909.ro/',
  },
};

const _userAgent =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/131.0 Safari/537.36';

/// Antetele din cererea site-ului care merg mai departe la portal.
const _antetePermise = {'content-type', 'soapaction', 'accept'};

class Configurare {
  /// ID-ul proiectului Firebase (ex. „portal-dosare”).
  final String proiect;

  /// Dacă nu e goală, doar aceste adrese de email pot folosi site-ul.
  final Set<String> emailuriPermise;
  final String adresa;
  final int port;
  final int maxPeMinut;

  const Configurare({
    required this.proiect,
    this.emailuriPermise = const {},
    this.adresa = '127.0.0.1',
    this.port = 8788,
    this.maxPeMinut = 120,
  });

  factory Configurare.dinMediu(Map<String, String> env) => Configurare(
    proiect: env['PORTAL_FIREBASE_PROJECT'] ?? '',
    emailuriPermise: (env['PORTAL_EMAILURI'] ?? '')
        .split(',')
        .map((e) => e.trim().toLowerCase())
        .where((e) => e.isNotEmpty)
        .toSet(),
    adresa: env['PORTAL_ADRESA'] ?? '127.0.0.1',
    port: int.tryParse(env['PORTAL_PORT'] ?? '') ?? 8788,
    maxPeMinut: int.tryParse(env['PORTAL_MAX_MINUT'] ?? '') ?? 120,
  );
}

// ---------------------------------------------------------------------------
// Verificarea tokenului Firebase (JWT RS256)

/// Cheile publice Google cu care sunt semnate tokenurile Firebase.
typedef SursaChei = Future<Map<String, CheieRsa>> Function();

class CheieRsa {
  final BigInt n;
  final BigInt e;
  const CheieRsa(this.n, this.e);
}

class Utilizator {
  final String uid;
  final String email;
  const Utilizator(this.uid, this.email);
}

class TokenInvalid implements Exception {
  final String motiv;
  TokenInvalid(this.motiv);
  @override
  String toString() => 'Token invalid: $motiv';
}

Uint8List _base64Url(String s) =>
    base64Url.decode(s.padRight((s.length + 3) ~/ 4 * 4, '='));

BigInt _bigInt(Uint8List b) {
  var r = BigInt.zero;
  for (final x in b) {
    r = (r << 8) | BigInt.from(x);
  }
  return r;
}

/// Prefixul DigestInfo pentru SHA-256 (PKCS#1 v1.5).
const _digestInfoSha256 = [
  0x30, 0x31, 0x30, 0x0d, 0x06, 0x09, 0x60, 0x86, 0x48, 0x01, //
  0x65, 0x03, 0x04, 0x02, 0x01, 0x05, 0x00, 0x04, 0x20,
];

/// Verifică o semnătură RSASSA-PKCS1-v1_5 cu SHA-256.
bool verificaRs256(CheieRsa cheie, List<int> mesaj, Uint8List semnatura) {
  final k = (cheie.n.bitLength + 7) ~/ 8;
  if (semnatura.length != k) return false;
  final s = _bigInt(semnatura);
  if (s >= cheie.n) return false;
  var m = s.modPow(cheie.e, cheie.n);
  final em = Uint8List(k);
  for (var i = k - 1; i >= 0; i--) {
    em[i] = (m & BigInt.from(0xff)).toInt();
    m = m >> 8;
  }
  final hash = sha256.convert(mesaj).bytes;
  final t = [..._digestInfoSha256, ...hash];
  final ps = k - t.length - 3;
  if (ps < 8) return false;
  final asteptat = [0x00, 0x01, ...List.filled(ps, 0xff), 0x00, ...t];
  var dif = 0;
  for (var i = 0; i < k; i++) {
    dif |= em[i] ^ asteptat[i];
  }
  return dif == 0;
}

/// Verifică un token Firebase după regulile din documentația Firebase
/// („Verify ID tokens using a third-party JWT library”).
Future<Utilizator> verificaToken(
  String token,
  String proiect,
  SursaChei chei, {
  DateTime? acum,
}) async {
  final parti = token.split('.');
  if (parti.length != 3) throw TokenInvalid('format');
  final Map<String, dynamic> antet;
  final Map<String, dynamic> date;
  try {
    antet = jsonDecode(utf8.decode(_base64Url(parti[0])));
    date = jsonDecode(utf8.decode(_base64Url(parti[1])));
  } catch (_) {
    throw TokenInvalid('format');
  }
  if (antet['alg'] != 'RS256') throw TokenInvalid('alg');
  final cheie = (await chei())[antet['kid']];
  if (cheie == null) throw TokenInvalid('kid');
  final semnatura = _base64Url(parti[2]);
  if (!verificaRs256(cheie, ascii.encode('${parti[0]}.${parti[1]}'), semnatura)) {
    throw TokenInvalid('semnătură');
  }
  final secunde = (acum ?? DateTime.now()).millisecondsSinceEpoch ~/ 1000;
  final exp = date['exp'], iat = date['iat'], authTime = date['auth_time'];
  if (exp is! int || exp <= secunde) throw TokenInvalid('expirat');
  if (iat is! int || iat > secunde + 300) throw TokenInvalid('iat');
  if (authTime is! int || authTime > secunde + 300) {
    throw TokenInvalid('auth_time');
  }
  if (date['aud'] != proiect) throw TokenInvalid('aud');
  if (date['iss'] != 'https://securetoken.google.com/$proiect') {
    throw TokenInvalid('iss');
  }
  final uid = date['sub'];
  if (uid is! String || uid.isEmpty || uid.length > 128) {
    throw TokenInvalid('sub');
  }
  final email = (date['email'] as String? ?? '').toLowerCase();
  if (email.isEmpty || date['email_verified'] != true) {
    throw TokenInvalid('email');
  }
  return Utilizator(uid, email);
}

/// Cheile publice de la Google, ținute în memorie cât spune Cache-Control.
SursaChei cheiGoogle(HttpClient client) {
  Map<String, CheieRsa>? cache;
  DateTime expira = DateTime(2000);
  Future<Map<String, CheieRsa>>? inCurs;

  Future<Map<String, CheieRsa>> descarca() async {
    final req = await client
        .getUrl(Uri.parse(
          'https://www.googleapis.com/service_accounts/v1/jwk/'
          'securetoken@system.gserviceaccount.com',
        ))
        .timeout(const Duration(seconds: 10));
    final r = await req.close().timeout(const Duration(seconds: 10));
    final text = await r.transform(utf8.decoder).join();
    if (r.statusCode != 200) {
      throw HttpException('Cheile Google: ${r.statusCode}');
    }
    final rezultat = <String, CheieRsa>{};
    for (final k in (jsonDecode(text)['keys'] as List)) {
      if (k['kty'] != 'RSA') continue;
      rezultat[k['kid'] as String] = CheieRsa(
        _bigInt(_base64Url(k['n'] as String)),
        _bigInt(_base64Url(k['e'] as String)),
      );
    }
    final maxAge = RegExp(r'max-age=(\d+)')
        .firstMatch(r.headers.value('cache-control') ?? '');
    final secunde = int.tryParse(maxAge?.group(1) ?? '') ?? 3600;
    expira = DateTime.now().add(Duration(seconds: secunde));
    return cache = rezultat;
  }

  return () async {
    if (cache != null && DateTime.now().isBefore(expira)) return cache!;
    try {
      return await (inCurs ??= descarca());
    } catch (_) {
      // Google nu răspunde: folosim cheile vechi, dacă le avem.
      if (cache != null) return cache!;
      rethrow;
    } finally {
      inCurs = null;
    }
  };
}

// ---------------------------------------------------------------------------
// Serverul

class _Limita {
  final int max;
  final Map<String, List<DateTime>> _cereri = {};
  _Limita(this.max);

  bool permite(String uid) {
    final acum = DateTime.now();
    final lista = _cereri.putIfAbsent(uid, () => []);
    lista.removeWhere((t) => acum.difference(t) > const Duration(minutes: 1));
    if (lista.length >= max) return false;
    lista.add(acum);
    if (_cereri.length > 5000) {
      _cereri.removeWhere((_, l) => l.isEmpty);
    }
    return true;
  }
}

const _maxCorpCerere = 512 * 1024;
const _maxCorpRaspuns = 16 * 1024 * 1024;

Future<Uint8List> _citeste(Stream<List<int>> s, int max) async {
  final b = BytesBuilder(copy: false);
  await for (final bucata in s) {
    b.add(bucata);
    if (b.length > max) throw const _PreaMare();
  }
  return b.takeBytes();
}

class _PreaMare implements Exception {
  const _PreaMare();
}

void _raspunde(HttpRequest req, int cod, Map<String, Object?> json) {
  req.response
    ..statusCode = cod
    ..headers.contentType = ContentType.json
    ..headers.set('Cache-Control', 'no-store')
    ..write(jsonEncode(json));
  req.response.close();
}

Future<HttpServer> porneste(
  Configurare config, {
  SursaChei? chei,
  HttpClient? client,
  Map<String, String> gazdeFolosite = gazde,
  DateTime Function() ceas = DateTime.now,
}) async {
  if (config.proiect.isEmpty) {
    throw StateError('Lipsește PORTAL_FIREBASE_PROJECT.');
  }
  final http = client ?? (HttpClient()..connectionTimeout = const Duration(seconds: 15));
  http.userAgent = _userAgent;
  final sursaChei = chei ?? cheiGoogle(http);
  final limita = _Limita(config.maxPeMinut);
  final server = await HttpServer.bind(config.adresa, config.port);

  server.listen((req) async {
    final start = DateTime.now();
    final segmente = req.uri.pathSegments;
    try {
      if (req.uri.path == '/api/sanatate') {
        return _raspunde(req, 200, {'ok': true});
      }
      if (segmente.length < 3 || segmente[0] != 'api' || segmente[1] != 'x') {
        return _raspunde(req, 404, {'eroare': 'Adresă necunoscută.'});
      }
      final baza = gazdeFolosite[segmente[2]];
      if (baza == null) {
        return _raspunde(req, 404, {'eroare': 'Portal necunoscut.'});
      }
      if (req.method != 'GET' && req.method != 'POST') {
        return _raspunde(req, 405, {'eroare': 'Metodă nepermisă.'});
      }

      // 1. Cine întreabă.
      final antet = req.headers.value(HttpHeaders.authorizationHeader) ?? '';
      if (!antet.startsWith('Bearer ')) {
        return _raspunde(req, 401, {'eroare': 'Intră în cont.'});
      }
      final Utilizator utilizator;
      try {
        utilizator = await verificaToken(
          antet.substring(7),
          config.proiect,
          sursaChei,
          acum: ceas(),
        );
      } on TokenInvalid {
        return _raspunde(req, 401, {'eroare': 'Sesiunea a expirat.'});
      }
      if (config.emailuriPermise.isNotEmpty &&
          !config.emailuriPermise.contains(utilizator.email)) {
        return _raspunde(req, 403, {'eroare': 'Contul nu are acces.'});
      }
      if (!limita.permite(utilizator.uid)) {
        req.response.headers.set('Retry-After', '60');
        return _raspunde(req, 429, {'eroare': 'Prea multe cereri.'});
      }

      // 2. Cererea către portal: aceeași cale și aceiași parametri.
      final cale = segmente.skip(3).map(Uri.encodeComponent).join('/');
      final tinta = Uri.parse('$baza/$cale').replace(
        query: req.uri.hasQuery ? req.uri.query : null,
      );
      final corp = await _citeste(req, _maxCorpCerere);
      final cerere = await http
          .openUrl(req.method, tinta)
          .timeout(const Duration(seconds: 20));
      cerere.followRedirects = false;
      req.headers.forEach((nume, valori) {
        if (_antetePermise.contains(nume)) {
          cerere.headers.set(nume, valori.join(', '));
        }
      });
      _anteteGazda[segmente[2]]?.forEach(cerere.headers.set);
      cerere.headers.set('Accept-Language', 'ro-RO,ro;q=0.9');
      if (corp.isNotEmpty) cerere.add(corp);
      final raspuns = await cerere.close().timeout(const Duration(seconds: 60));
      final date = await _citeste(raspuns, _maxCorpRaspuns)
          .timeout(const Duration(seconds: 60));

      req.response.statusCode = raspuns.statusCode;
      final tip = raspuns.headers.value(HttpHeaders.contentTypeHeader);
      if (tip != null) req.response.headers.set('Content-Type', tip);
      final retry = raspuns.headers.value('retry-after');
      if (retry != null) req.response.headers.set('Retry-After', retry);
      req.response.headers.set('Cache-Control', 'no-store');
      req.response.add(date);
      await req.response.close();
      stdout.writeln(
        '${start.toIso8601String()} ${segmente[2]} ${raspuns.statusCode} '
        '${DateTime.now().difference(start).inMilliseconds}ms',
      );
    } on _PreaMare {
      _raspunde(req, 413, {'eroare': 'Prea mare.'});
    } on TimeoutException {
      _raspunde(req, 504, {'eroare': 'Portalul nu răspunde.'});
    } on SocketException {
      _raspunde(req, 502, {'eroare': 'Portalul nu poate fi contactat.'});
    } catch (e) {
      stderr.writeln('${start.toIso8601String()} eroare ${e.runtimeType}');
      try {
        _raspunde(req, 500, {'eroare': 'Eroare internă.'});
      } catch (_) {}
    }
  });
  return server;
}

Future<void> main() async {
  final config = Configurare.dinMediu(Platform.environment);
  final server = await porneste(config);
  stdout.writeln(
    'Portal Dosare web: http://${server.address.address}:${server.port} '
    '(proiect Firebase ${config.proiect}'
    '${config.emailuriPermise.isEmpty ? '' : ', ${config.emailuriPermise.length} conturi permise'})',
  );
}
