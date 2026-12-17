// Testele serverului intermediar al site-ului (tool/portal_web/server.dart).
// Cheia RSA și tokenurile sunt generate o singură dată pentru test.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../tool/portal_web/server.dart';

const _n = 'pNsaoLZYJIt8HMD2lxp_OVdfgV52Shpmr6C7b6o0lmzsUfRAS5_KJ-n93TRRqzpFZ3zSLp8zHbuW7Qcwi4vvAy_0EyZdbnmNzSEfykfOeAP_4cEGhww00DjfIhUI0FAsMEBtIHV232f5__VngI5cJv08dU38CIJV-hHWj2ZYc2H1PkZOY-7dRtB2lCkYfywmikGcNabHMHKRgPtftksYsTjAj4vy7QCo59Kxwp4NiRyNET0eYg6WrBovKEkWFOxAXx1o0kDrkZCfMG6sTFtPXOwTmxiUV5xD4qasFVdIv2tPYVHOcK6rjzHQl0YBUwCQYiJY4_Iq3VYLlTO3PmGOdw';
const _e = 'AQAB';
const _tokenBun =
    'eyJhbGciOiAiUlMyNTYiLCAia2lkIjogImsxIiwgInR5cCI6ICJKV1QifQ.eyJpc3MiOiAiaHR0cHM6Ly9zZWN1cmV0b2tlbi5nb29nbGUuY29tL3Byb2llY3QtdGVzdCIsICJhdWQiOiAicHJvaWVjdC10ZXN0IiwgImF1dGhfdGltZSI6IDE3MDAwMDAwMDAsICJpYXQiOiAxNzAwMDAwMDAwLCAiZXhwIjogMTcwMDAwMzYwMCwgInN1YiI6ICJ1aWQxMjMiLCAiZW1haWwiOiAiSW9uQEV4ZW1wbHUucm8iLCAiZW1haWxfdmVyaWZpZWQiOiB0cnVlfQ.NzhPEVzsXkRioIc9gzticG_DVwgzLuRMfk301DyiSrqaTYmlc1RtMqDFiasMHv7zvLaG243U7GX5GsQvm0DUw06LyQ7XCEZyvF6QWuOs-jEnAetMjpcv0JQWNJ84UBtWQY0IH3bsuDjuVYdup9DT2Arl-HYpSegjAm2J4_UROpJN0tsVGWsjAYomb5mVwktHWrm0bvm9UoV8ZQP2NXhYb4UC0Xq5iyehsizAdIa6AC8H6e-dgOjcUiV5XB5rwE_YsdAzr2McBX2hwHdcrlWPSPe-NNXRO5YmqCmUr5j4r7AJoy0BfiT3bHJpmFGbFUpk0HO3kDetI92jifO313XwSg';
const _tokenAltProiect =
    'eyJhbGciOiAiUlMyNTYiLCAia2lkIjogImsxIiwgInR5cCI6ICJKV1QifQ.eyJpc3MiOiAiaHR0cHM6Ly9zZWN1cmV0b2tlbi5nb29nbGUuY29tL2FsdCIsICJhdWQiOiAiYWx0IiwgImF1dGhfdGltZSI6IDE3MDAwMDAwMDAsICJpYXQiOiAxNzAwMDAwMDAwLCAiZXhwIjogMTcwMDAwMzYwMCwgInN1YiI6ICJ1aWQxMjMiLCAiZW1haWwiOiAiSW9uQEV4ZW1wbHUucm8iLCAiZW1haWxfdmVyaWZpZWQiOiB0cnVlfQ.fGqofn-6yPgaXf6IOqQZxFg5iVBr88jxf1xJRIoDO1xhLR0--jCwkuuXFQCQk6QI6-1MGUviVoagmLHe0O1NmUdo8-dKdIx43sdfJO-H8m6kWReXQ0UhSbKuX4gxfY3CvNRV-EsNjCT_u6MkpZiYGX38LD0QdgyP3kJSKWqrPs1RWrlkJNL5QZYDnfRH5KVQHE_L4EtQZ24m23NqG6b00QMK2agwxuAiBhL83WnBRpmLuFXdyp-9mjmmrj3oz6xADvn_Gu3GjDW3RV9PvNuEydreH975HXTtBcTomOym-G87pPiUK7Gx94FETXGjFHxUSuNUuRXaWTpg1sA2sjM7sw';

BigInt _bi(String s) {
  final b = base64Url.decode(s.padRight((s.length + 3) ~/ 4 * 4, '='));
  return b.fold(BigInt.zero, (r, x) => (r << 8) | BigInt.from(x));
}

Future<Map<String, CheieRsa>> _chei() async => {'k1': CheieRsa(_bi(_n), _bi(_e))};

final _acum = DateTime.fromMillisecondsSinceEpoch(1700001000 * 1000);

void main() {
  group('verificaToken', () {
    test('acceptă un token valid', () async {
      final u = await verificaToken(_tokenBun, 'proiect-test', _chei, acum: _acum);
      expect(u.uid, 'uid123');
      expect(u.email, 'ion@exemplu.ro');
    });

    test('respinge tokenul expirat', () {
      expect(
        verificaToken(_tokenBun, 'proiect-test', _chei,
            acum: DateTime.fromMillisecondsSinceEpoch(1700003601 * 1000)),
        throwsA(isA<TokenInvalid>()),
      );
    });

    test('respinge alt proiect Firebase', () {
      expect(
        verificaToken(_tokenAltProiect, 'proiect-test', _chei, acum: _acum),
        throwsA(isA<TokenInvalid>()),
      );
    });

    test('respinge semnătura modificată', () {
      final parti = _tokenBun.split('.');
      final date = jsonDecode(utf8.decode(base64Url.decode(
          parti[1].padRight((parti[1].length + 3) ~/ 4 * 4, '='))));
      date['sub'] = 'altcineva';
      final fals = '${parti[0]}.'
          '${base64Url.encode(utf8.encode(jsonEncode(date))).replaceAll('=', '')}'
          '.${parti[2]}';
      expect(
        verificaToken(fals, 'proiect-test', _chei, acum: _acum),
        throwsA(isA<TokenInvalid>()),
      );
    });

    test('respinge cheia necunoscută și alg none', () {
      final antet = base64Url
          .encode(utf8.encode('{"alg":"none","kid":"k1"}'))
          .replaceAll('=', '');
      final parti = _tokenBun.split('.');
      expect(
        verificaToken('$antet.${parti[1]}.', 'proiect-test', _chei, acum: _acum),
        throwsA(isA<TokenInvalid>()),
      );
    });
  });

  group('server', () {
    late HttpServer portal;
    late HttpServer server;
    late String ultimaCale;
    late String? ultimSoap;

    setUp(() async {
      portal = await HttpServer.bind('127.0.0.1', 0);
      portal.listen((r) async {
        ultimaCale = r.uri.toString();
        ultimSoap = r.headers.value('soapaction');
        final corp = await utf8.decodeStream(r);
        r.response
          ..headers.contentType = ContentType('text', 'xml', charset: 'utf-8')
          ..write('<ok>$corp</ok>');
        await r.response.close();
      });
      server = await porneste(
        const Configurare(proiect: 'proiect-test', port: 0),
        chei: _chei,
        gazdeFolosite: {'test': 'http://127.0.0.1:${portal.port}'},
        ceas: () => _acum,
      );
    });

    tearDown(() async {
      await server.close(force: true);
      await portal.close(force: true);
    });

    Future<HttpClientResponse> cere(String cale, {String? token, String? corp}) async {
      final c = HttpClient();
      final r = await c.postUrl(Uri.parse('http://127.0.0.1:${server.port}$cale'));
      if (token != null) r.headers.set('Authorization', 'Bearer $token');
      r.headers.set('SOAPAction', '"x/CautareDosare"');
      r.headers.set('Cookie', 'secret=1');
      if (corp != null) r.write(corp);
      return r.close();
    }

    test('fără token: 401, nu ajunge la portal', () async {
      ultimaCale = '';
      final r = await cere('/api/x/test/query.asmx');
      expect(r.statusCode, 401);
      expect(ultimaCale, '');
    });

    test('cu token: trimite cererea mai departe', () async {
      final r = await cere('/api/x/test/query.asmx?a=1', token: _tokenBun, corp: 'abc');
      expect(r.statusCode, 200);
      expect(await utf8.decodeStream(r), '<ok>abc</ok>');
      expect(ultimaCale, '/query.asmx?a=1');
      expect(ultimSoap, '"x/CautareDosare"');
    });

    test('portal necunoscut: 404', () async {
      final r = await cere('/api/x/google.com/', token: _tokenBun);
      expect(r.statusCode, 404);
    });
  });
}
