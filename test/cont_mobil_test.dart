import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:legal_management_app/cont/cont_mobil.dart';
import 'package:legal_management_app/cont/imbinare.dart';
import 'package:shared_preferences/shared_preferences.dart';

String biblioteca(List<String> numere) => jsonEncode(jsonEncode([
      for (final n in numere)
        {
          'dosar': {'numar': n, 'institutie': 'TribunalulPRAHOVA'},
          'citit': true,
        },
    ]));

List<String> numere(String? v) => [
      for (final e in jsonDecode(jsonDecode(v!) as String) as List) (e as Map)['dosar']['numar'] as String,
    ];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('îmbinare', () {
    test('schimbat doar pe o parte: câștigă schimbarea', () {
      expect(imbina('"a"', '"a"', '"b"'), '"b"');
      expect(imbina('"a"', '"c"', '"a"'), '"c"');
      expect(imbina('"a"', null, '"a"'), isNull); // șters pe telefon
    });

    test('dosare adăugate pe ambele părți rămân toate', () {
      final r = imbina(
        biblioteca(['1/299/2026']),
        biblioteca(['1/299/2026', '2/299/2026']),
        biblioteca(['1/299/2026', '3/299/2026']),
      );
      expect(numere(r), ['1/299/2026', '2/299/2026', '3/299/2026']);
    });

    test('un dosar șters pe site și neatins pe telefon se șterge', () {
      final r = imbina(
        biblioteca(['1/299/2026', '2/299/2026']),
        biblioteca(['1/299/2026', '2/299/2026', '4/299/2026']),
        biblioteca(['2/299/2026']),
      );
      expect(numere(r), ['2/299/2026', '4/299/2026']);
    });

    test('la prima legare nu se pierde nimic', () {
      final r = imbina(null, biblioteca(['1/299/2026']), biblioteca(['5/299/2026']));
      expect(numere(r), ['1/299/2026', '5/299/2026']);
    });

    test('liste de texte și culori cheie=valoare', () {
      expect(
        jsonDecode(imbina('["a"]', '["a","b"]', '["c"]')!),
        ['b', 'c'],
      );
      expect(
        jsonDecode(imbina('["x=1"]', '["x=2"]', '["x=1","y=3"]')!),
        ['x=2', 'y=3'],
      );
    });
  });

  test('decriptează contul trimis de site (AES-GCM, iv + text)', () async {
    final cheie = List<int>.generate(32, (i) => i);
    final alg = AesGcm.with256bits();
    final cutie = await alg.encrypt(
      utf8.encode('{"r":"rt","u":"uid1"}'),
      secretKey: SecretKey(cheie),
      nonce: List<int>.filled(12, 7),
    );
    final d = base64Url.encode(cutie.concatenation()).replaceAll('=', '');
    expect(await ContMobil.decripteaza(d, cheie), '{"r":"rt","u":"uid1"}');
  });

  test('sincronizarea aduce de pe site și trimite de pe telefon', () async {
    SharedPreferences.setMockInitialValues({
      'cont_mobil_v1': jsonEncode({'r': 'rt', 'u': 'uid1', 'e': 'luke@exemplu.ro'}),
      'biblioteca_dosare_v1': jsonDecode(biblioteca(['1/299/2026'])) as String,
      'tema_v1': 'noapte',
    });
    final scrieri = <Map>[];
    final client = MockClient((r) async {
      if (r.url.host == 'securetoken.googleapis.com') {
        return http.Response(jsonEncode({'id_token': 'id', 'expires_in': '3600'}), 200);
      }
      expect(r.headers['Authorization'], 'Bearer id');
      if (r.method == 'GET') {
        expect(r.url.path, contains('/documents/users/uid1/prefs'));
        return http.Response(
          jsonEncode({
            'documents': [
              {
                'fields': {
                  'cheie': {'stringValue': 'biblioteca_dosare_v1'},
                  'v': {'stringValue': biblioteca(['7/105/2026'])},
                },
              },
              {
                'fields': {
                  'cheie': {'stringValue': 'parti_urmarite_v1'},
                  'v': {'stringValue': jsonEncode('[]')},
                },
              },
            ],
          }),
          200,
        );
      }
      expect(r.url.path, endsWith(':commit'));
      scrieri.addAll([for (final w in (jsonDecode(r.body)['writes'] as List)) w as Map]);
      return http.Response('{}', 200);
    });
    final cont = ContMobil(client: client);
    await cont.incarca();
    expect(cont.conectat, isTrue);
    await cont.sincronizeaza();
    expect(cont.ultimaEroare, isNull);

    final prefs = await SharedPreferences.getInstance();
    expect(numere(ContMobil.valoareLocala(prefs, 'biblioteca_dosare_v1')), ['1/299/2026', '7/105/2026']);
    expect(prefs.getString('parti_urmarite_v1'), '[]');
    final trimise = {
      for (final w in scrieri) (w['update']['fields']['cheie']['stringValue'] as String): w['update']['fields']['v']['stringValue'],
    };
    expect(trimise.keys, containsAll(['biblioteca_dosare_v1', 'tema_v1']));
    expect(trimise['tema_v1'], '"noapte"');
    expect(numere(trimise['biblioteca_dosare_v1'] as String), ['1/299/2026', '7/105/2026']);
  });

  test('dosare peste 1 MB: se trimit în bucăți, într-o singură tranzacție', () async {
    final multe = [for (var i = 1; i <= 2000; i++) '$i/299/2026'];
    final mare = jsonEncode([
      for (final n in multe)
        {
          'dosar': {'numar': n, 'institutie': 'TribunalulPRAHOVA', 'obiect': 'pretenții ' * 60},
          'citit': true,
        },
    ]);
    expect(mare.length, greaterThan(1024 * 1024));
    SharedPreferences.setMockInitialValues({
      'cont_mobil_v1': jsonEncode({'r': 'rt', 'u': 'uid1'}),
      'biblioteca_dosare_v1': mare,
    });
    final documente = <String, String>{
      'biblioteca_dosare_v1': biblioteca(['1/299/2026']),
    };
    var tranzactii = 0;
    final client = MockClient((r) async {
      if (r.url.host == 'securetoken.googleapis.com') {
        return http.Response(jsonEncode({'id_token': 'id', 'expires_in': '3600'}), 200);
      }
      if (r.method == 'GET') {
        return http.Response(
          jsonEncode({
            'documents': [
              for (final e in documente.entries)
                {
                  'fields': {
                    'cheie': {'stringValue': e.key},
                    'v': {'stringValue': e.value},
                  },
                },
            ],
          }),
          200,
        );
      }
      tranzactii++;
      for (final w in (jsonDecode(r.body)['writes'] as List).cast<Map>()) {
        if (w['delete'] != null) {
          documente.removeWhere((k, _) => (w['delete'] as String).endsWith(ContMobil.idDocument(k)));
        } else {
          final f = w['update']['fields'];
          final v = f['v']['stringValue'] as String;
          expect(v.length, lessThan(950000));
          documente[f['cheie']['stringValue'] as String] = v;
        }
      }
      return http.Response('{}', 200);
    });
    final cont = ContMobil(client: client);
    await cont.incarca();
    await cont.sincronizeaza();
    expect(cont.ultimaEroare, isNull);
    expect(tranzactii, 1);
    expect(documente.keys.where((k) => k.contains(ContMobil.marcajBucata)), isNotEmpty);
    // Alt dispozitiv citește contul: primește toate dosarele.
    final citit = ContMobil.asambleaza(documente)['biblioteca_dosare_v1'];
    expect(numere(citit), multe);
  });
}
