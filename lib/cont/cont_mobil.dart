import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../services/backup_service.dart';
import '../services/biblioteca_service.dart';
import '../services/clasare_service.dart';
import '../services/cautari_recente_service.dart';
import '../services/client_service.dart';
import '../services/culori_service.dart';
import '../services/legislatie_service.dart';
import '../services/monitor_oficial_service.dart';
import '../services/parti_urmarite_service.dart';
import '../services/setari_notificari_service.dart';
import '../services/termene_procedurale_service.dart';
import '../theme/tema_service.dart';
import '../web/cont.dart';
import 'imbinare.dart';

/// Contul Google în aplicația de pe telefon: aceleași date ca pe site.
///
/// Intrarea trece prin site (fereastra Google a site-ului, deschisă de
/// aplicație), care trimite înapoi contul Firebase criptat. Datele stau în
/// Firestore exact ca pe site: users/{uid}/prefs/{cheie} = {cheie, v, t}.
class ContMobil extends ChangeNotifier {
  ContMobil({http.Client? client}) : _http = client ?? http.Client();
  static final ContMobil instance = ContMobil();

  static const site = 'https://portal-dosare.ro';
  static const _apiKey = 'AIzaSyDJiekKAYTyGc93looEfNi3qLedvp3_O18';
  static const _proiect = 'portal-dosare';
  static const _schema = 'portaldosare';

  static const _cheieCont = 'cont_mobil_v1';
  static const _cheieBaza = 'cont_mobil_baza_v1';

  // Pe site, baza stă în memorie: pagina o aduce de pe cont la fiecare
  // deschidere, iar în localStorage (Safari: ~2,5 milioane de caractere) nu
  // mai încăpea lângă date.
  static String? _bazaWeb;
  static bool _bazaWebLuata = false;

  String? _citesteBaza(SharedPreferences prefs) {
    if (!kIsWeb) return prefs.getString(_cheieBaza);
    if (!_bazaWebLuata) {
      _bazaWebLuata = true;
      _bazaWeb = ContWeb.bazaInitiala();
    }
    return _bazaWeb;
  }

  // Baza are cât toate datele (peste 1 milion de caractere): o decodăm o
  // singură dată, nu la fiecare verificare din 5 în 5 secunde (sacada).
  String? _bazaText;
  Map<String, String>? _bazaMap;

  Map<String, String>? _bazaDecodata(String? text) {
    if (text == null) return null;
    if (identical(text, _bazaText) && _bazaMap != null) return _bazaMap;
    _bazaText = text;
    return _bazaMap = Map<String, String>.from(jsonDecode(text) as Map);
  }

  Future<void> _scrieBaza(SharedPreferences prefs, String? text) async {
    if (kIsWeb) {
      _bazaWeb = text;
      _bazaWebLuata = true;
      return;
    }
    if (text == null) {
      await prefs.remove(_cheieBaza);
    } else {
      await prefs.setString(_cheieBaza, text);
    }
  }

  /// Ce se sincronizează: datele utilizatorului (ca în backup), nu și
  /// setările legate de telefon (calendarul ales, notificările din sistem).
  static const chei = [
    ...BackupService.chei,
    'clientul_meu_v1',
    'partile_mele_v1',
    'statistici_salvate_v1',
    'dosare_clasate_v1',
    'termene_procedurale_v1',
    'legislatie_acte_salvate',
    'tema_v1',
  ];

  final http.Client _http;

  String? _uid, _email, _nume, _refresh, _idToken;
  DateTime _expira = DateTime(2000);
  DateTime? ultimaSincronizare;
  bool seSincronizeaza = false;
  Object? ultimaEroare;

  /// Pe site, contul e cel cu care s-a intrat pe pagină.
  bool get conectat => kIsWeb ? ContWeb.uid != null : _refresh != null && _uid != null;
  String? get email => kIsWeb ? ContWeb.email : _email;
  String? get nume => kIsWeb ? ContWeb.nume : _nume;

  Future<void> incarca() async {
    final prefs = await SharedPreferences.getInstance();
    final t = prefs.getString(_cheieCont);
    if (t == null) return;
    try {
      final m = jsonDecode(t) as Map<String, dynamic>;
      _refresh = m['r'] as String?;
      _uid = m['u'] as String?;
      _email = m['e'] as String?;
      _nume = m['n'] as String?;
      final u = m['s'] as String?;
      ultimaSincronizare = u == null ? null : DateTime.tryParse(u);
    } catch (_) {}
    notifyListeners();
  }

  Future<void> _salveazaCont() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _cheieCont,
      jsonEncode({
        'r': _refresh,
        'u': _uid,
        'e': _email,
        'n': _nume,
        's': ultimaSincronizare?.toIso8601String(),
      }),
    );
  }

  /// Deschide fereastra site-ului pentru login Google și primește contul.
  Future<void> conecteaza() async {
    final aleator = Random.secure();
    final cheie = List<int>.generate(32, (_) => aleator.nextInt(256));
    final stare = base64Url
        .encode(List<int>.generate(16, (_) => aleator.nextInt(256)))
        .replaceAll('=', '');
    final k = base64Url.encode(cheie).replaceAll('=', '');
    final raspuns = await FlutterWebAuth2.authenticate(
      url: '$site/#app=1&k=$k&s=$stare',
      callbackUrlScheme: _schema,
    );
    final uri = Uri.parse(raspuns);
    if (uri.queryParameters['s'] != stare) {
      throw Exception('Răspunsul nu vine de la fereastra deschisă de aplicație.');
    }
    final date = await decripteaza(uri.queryParameters['d'] ?? '', cheie);
    final m = jsonDecode(date) as Map<String, dynamic>;
    _refresh = m['r'] as String;
    _uid = m['u'] as String;
    _email = m['e'] as String?;
    _nume = m['n'] as String?;
    _idToken = null;
    // Prima legare: îmbinăm ce e pe telefon cu ce e pe cont.
    final prefs = await SharedPreferences.getInstance();
    await _scrieBaza(prefs, null);
    await _salveazaCont();
    notifyListeners();
    await sincronizeaza();
  }

  /// Datele trimise de site: iv (12 octeți) + text criptat AES-GCM.
  static Future<String> decripteaza(String d, List<int> cheie) async {
    final octeti = base64Url.decode(base64Url.normalize(d));
    final alg = AesGcm.with256bits();
    final cutie = SecretBox.fromConcatenation(octeti, nonceLength: 12, macLength: 16);
    final clar = await alg.decrypt(cutie, secretKey: SecretKey(cheie));
    return utf8.decode(clar);
  }

  Future<void> iesire() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_cheieCont);
    await _scrieBaza(prefs, null);
    _refresh = _uid = _email = _nume = _idToken = null;
    ultimaSincronizare = null;
    notifyListeners();
  }

  Future<String> _token() async {
    if (kIsWeb) {
      final t = await ContWeb.token();
      if (t == null) throw Exception('Intră din nou în cont.');
      return t;
    }
    if (_idToken != null && DateTime.now().isBefore(_expira)) return _idToken!;
    final r = await _http.post(
      Uri.parse('https://securetoken.googleapis.com/v1/token?key=$_apiKey'),
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      body: {'grant_type': 'refresh_token', 'refresh_token': _refresh ?? ''},
    );
    if (r.statusCode == 400 || r.statusCode == 401 || r.statusCode == 403) {
      // Contul a fost scos sau dezactivat: trebuie intrat din nou.
      await iesire();
      throw Exception('Intră din nou în cont.');
    }
    if (r.statusCode != 200) throw Exception('Serverul de conturi a răspuns ${r.statusCode}.');
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    _idToken = j['id_token'] as String;
    _refresh = (j['refresh_token'] as String?) ?? _refresh;
    final secunde = int.tryParse('${j['expires_in']}') ?? 3600;
    _expira = DateTime.now().add(Duration(seconds: secunde - 120));
    return _idToken!;
  }

  String get _baza =>
      'https://firestore.googleapis.com/v1/projects/$_proiect/databases/(default)/documents';

  static String idDocument(String cheie) => Uri.encodeComponent(cheie).replaceAll('.', '%2E');

  /// Un document Firestore are cel mult 1 MB (și regulile cer v < 950.000
  /// de caractere): valorile mai mari (dosarele urmărite) se pun în mai multe
  /// documente „cheie~bucata~N~i”, scrise și șterse împreună, într-o singură
  /// tranzacție. Aplicațiile vechi nu cunosc aceste chei și le ignoră.
  static const marcajBucata = '~bucata~';

  /// Câte caractere intră într-o bucată (≤ 900 KB chiar cu diacritice).
  static const marimeBucata = 300000;

  /// Documentele brute de pe cont (cheie → text), cu bucățile lipite la loc.
  /// O valoare în bucăți complete are întâietate față de documentul vechi
  /// cu aceeași cheie (rămas neatins pentru aplicațiile vechi).
  static Map<String, String> asambleaza(Map<String, String> brut) {
    final rezultat = <String, String>{};
    final bucati = <String, Map<int, Map<int, String>>>{};
    for (final e in brut.entries) {
      final j = e.key.indexOf(marcajBucata);
      if (j < 0) {
        rezultat[e.key] = e.value;
        continue;
      }
      final p = e.key.substring(j + marcajBucata.length).split('~');
      final n = p.isNotEmpty ? int.tryParse(p[0]) : null;
      final i = p.length > 1 ? int.tryParse(p[1]) : null;
      if (n == null || i == null) continue;
      ((bucati[e.key.substring(0, j)] ??= {})[n] ??= {})[i] = e.value;
    }
    for (final e in bucati.entries) {
      for (final pen in e.value.entries) {
        final n = pen.key;
        if (n > 0 && List.generate(n, (i) => i).every(pen.value.containsKey)) {
          rezultat[e.key] = [for (var i = 0; i < n; i++) pen.value[i]!].join();
          break;
        }
      }
    }
    return rezultat;
  }

  /// Documentele de scris (text) sau de șters (null) pentru o schimbare a
  /// cheii [cheie]; [existente] = cheile documentelor aflate acum pe cont.
  static Map<String, String?> documente(String cheie, String? valoare, Iterable<String> existente) {
    final rezultat = <String, String?>{};
    final bucatiVechi = [
      for (final k in existente)
        if (k.startsWith('$cheie$marcajBucata')) k,
    ];
    if (valoare == null) {
      rezultat[cheie] = null;
      for (final k in bucatiVechi) {
        rezultat[k] = null;
      }
      return rezultat;
    }
    if (valoare.length <= marimeBucata) {
      rezultat[cheie] = valoare;
      for (final k in bucatiVechi) {
        rezultat[k] = null;
      }
      return rezultat;
    }
    final n = (valoare.length / marimeBucata).ceil();
    for (final k in bucatiVechi) {
      rezultat[k] = null;
    }
    for (var i = 0; i < n; i++) {
      rezultat['$cheie$marcajBucata$n~$i'] = valoare.substring(
        i * marimeBucata,
        min((i + 1) * marimeBucata, valoare.length),
      );
    }
    return rezultat;
  }

  /// Tot ce e pe cont, document cu document: cheie → text JSON.
  Future<Map<String, String>> citesteBrut() async {
    final rezultat = <String, String>{};
    String? pagina;
    do {
      final r = await _http.get(
        Uri.parse('$_baza/users/$_uid/prefs')
            .replace(queryParameters: {'pageSize': '300', 'pageToken': ?pagina}),
        headers: {'Authorization': 'Bearer ${await _token()}'},
      );
      if (r.statusCode != 200) throw Exception('Contul a răspuns ${r.statusCode}.');
      final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      for (final d in (j['documents'] as List? ?? const [])) {
        final f = (d as Map)['fields'] as Map? ?? const {};
        final cheie = (f['cheie'] as Map?)?['stringValue'];
        final v = (f['v'] as Map?)?['stringValue'];
        if (cheie is String && v is String) rezultat[cheie] = v;
      }
      pagina = j['nextPageToken'] as String?;
    } while (pagina != null);
    return rezultat;
  }

  /// Tot ce e pe cont: cheie → text JSON (bucățile lipite la loc).
  Future<Map<String, String>> citesteCont() async => asambleaza(await citesteBrut());

  Future<void> _scrie(Map<String, String?> schimbari) async {
    if (schimbari.isEmpty) return;
    final nume = 'projects/$_proiect/databases/(default)/documents/users/$_uid/prefs';
    final scrieri = [
      for (final e in schimbari.entries)
        if (e.value == null)
          {'delete': '$nume/${idDocument(e.key)}'}
        else
          {
            'update': {
              'name': '$nume/${idDocument(e.key)}',
              'fields': {
                'cheie': {'stringValue': e.key},
                'v': {'stringValue': e.value},
              },
            },
            'updateTransforms': [
              {'fieldPath': 't', 'setToServerValue': 'REQUEST_TIME'},
            ],
          },
    ];
    final r = await _http.post(
      Uri.parse('$_baza:commit'),
      headers: {'Authorization': 'Bearer ${await _token()}', 'Content-Type': 'application/json'},
      body: jsonEncode({'writes': scrieri}),
    );
    if (r.statusCode != 200) throw Exception('Salvarea pe cont a eșuat (${r.statusCode}).');
  }

  /// Ce e pe telefon, ca text JSON (ca pe site).
  static String? valoareLocala(SharedPreferences prefs, String cheie) {
    final v = prefs.get(cheie);
    if (v == null) return null;
    // Valoarea nu s-a schimbat (același obiect): nu o mai codăm din nou.
    final c = _codate[cheie];
    if (c != null && identical(c.$1, v)) return c.$2;
    final text = jsonEncode(v is List ? List<String>.from(v) : v);
    _codate[cheie] = (v, text);
    return text;
  }

  static final _codate = <String, (Object, String)>{};

  static Future<void> scrieLocal(SharedPreferences prefs, String cheie, String? text) async {
    if (text == null) {
      await prefs.remove(cheie);
      return;
    }
    final v = jsonDecode(text);
    switch (v) {
      case final String s:
        await prefs.setString(cheie, s);
      case final bool b:
        await prefs.setBool(cheie, b);
      case final int i:
        await prefs.setInt(cheie, i);
      case final double d:
        await prefs.setDouble(cheie, d);
      case final List l:
        await prefs.setStringList(cheie, [for (final e in l) '$e']);
    }
  }

  Future<void>? _inCurs;

  /// Aduce schimbările de pe site și trimite schimbările de pe telefon.
  Future<void> sincronizeaza() {
    if (!conectat) return Future.value();
    return _inCurs ??= _sincronizeaza().whenComplete(() => _inCurs = null);
  }

  Future<void> _sincronizeaza() async {
    seSincronizeaza = true;
    ultimaEroare = null;
    notifyListeners();
    try {
      if (kIsWeb) _uid = ContWeb.uid;
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final brut = await citesteBrut();
      final cont = asambleaza(brut);
      final bazaText = _citesteBaza(prefs);
      final baza = _bazaDecodata(bazaText) ?? const <String, String>{};
      final primaData = bazaText == null;

      final deTrimis = <String, String?>{};
      var schimbatLocal = false;
      final nouaBaza = <String, String>{};
      for (final cheie in chei) {
        final local = valoareLocala(prefs, cheie);
        final peCont = cont[cheie];
        // La prima legare nu știm ce s-a șters: nimic nu se pierde.
        final rezultat = primaData && local != null && peCont != null
            ? imbina(null, local, peCont)
            : primaData
            ? local ?? peCont
            : imbina(baza[cheie], local, peCont);
        if (rezultat != local) {
          await scrieLocal(prefs, cheie, rezultat);
          schimbatLocal = true;
        }
        if (rezultat != peCont) {
          deTrimis.addAll(documente(cheie, rezultat, brut.keys));
        }
        if (rezultat != null) nouaBaza[cheie] = rezultat;
      }
      // O tranzacție are cel mult 500 de scrieri; aici sunt câteva zeci.
      // Bucățile unei valori se scriu împreună, deci contul nu rămâne
      // niciodată cu o valoare pe jumătate.
      await _scrie(deTrimis);
      final textNou = jsonEncode(nouaBaza);
      await _scrieBaza(prefs, textNou);
      _bazaText = _citesteBaza(prefs);
      _bazaMap = nouaBaza;
      ultimaSincronizare = DateTime.now();
      if (!kIsWeb) await _salveazaCont();
      if (schimbatLocal) await _reincarcaEcranele();
    } catch (e) {
      ultimaEroare = e;
      debugPrint('Sincronizarea contului a eșuat: $e');
    } finally {
      seSincronizeaza = false;
      notifyListeners();
    }
  }

  Future<void> _reincarcaEcranele() async {
    await ClasareService.instance.incarca();
    await BibliotecaService.instance.incarca();
    await CuloriDosareService.instance.incarca();
    await PartiUrmariteService.instance.incarca();
    await CautariRecenteService.instance.incarca();
    await SetariNotificariService.instance.incarca();
    await ClientService.instance.incarca();
    await TermeneProceduraleService.instance.incarca();
    await ActeSalvateService.instance.incarca();
    await MonitorOficialService.instance.incarca();
    await TemaService.instance.incarca();
  }

  Timer? _ceas;

  Timer? _ceasSchimbari;

  /// Sincronizare la pornire, la revenirea în aplicație și la câteva minute
  /// cât e deschisă. Pe site, în plus, la câteva secunde după ce schimbi
  /// ceva (pagina nu mai scrie singură aceste date peste cont).
  void pornesteAutomat() {
    if (kIsWeb) {
      if (!conectat) return;
      ContWeb.predaChei(chei, sincronizeaza);
      _ceasSchimbari ??= Timer.periodic(const Duration(seconds: 5), (_) async {
        if (_inCurs == null && await schimbatLocal()) sincronizeaza();
      });
    }
    _ceas ??= Timer.periodic(const Duration(minutes: 2), (_) => sincronizeaza());
    sincronizeaza();
  }

  /// Dacă ceva s-a schimbat aici de la ultima sincronizare.
  Future<bool> schimbatLocal() async {
    final prefs = await SharedPreferences.getInstance();
    final baza = _bazaDecodata(_citesteBaza(prefs));
    if (baza == null) return true;
    for (final cheie in chei) {
      if (valoareLocala(prefs, cheie) != baza[cheie]) return true;
    }
    return false;
  }
}
