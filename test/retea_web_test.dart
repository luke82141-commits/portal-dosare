import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:legal_management_app/services/retea.dart';

void main() {
  final baza = Uri.parse('https://site.exemplu.ro/');

  test('cererile către portaluri merg prin server, cu tokenul contului', () async {
    late http.Request primita;
    final client = ClientPrinServer(
      MockClient((r) async {
        primita = r;
        return http.Response('<ok/>', 200);
      }),
      baza: baza,
      token: ({bool reinnoit = false}) async => 'tok',
    );
    await client.post(
      Uri.parse('http://portalquery.just.ro/query.asmx'),
      headers: {
        'Content-Type': 'text/xml; charset=utf-8',
        'SOAPAction': '"x"',
        'User-Agent': 'Mozilla',
      },
      body: '<a/>',
    );
    expect(primita.url.toString(), 'https://site.exemplu.ro/api/x/portalquery/query.asmx');
    expect(primita.headers['Authorization'], 'Bearer tok');
    expect(primita.headers['SOAPAction'], '"x"');
    expect(primita.headers.containsKey('User-Agent'), isFalse);
    expect(primita.body, '<a/>');
  });

  test('păstrează parametrii (ÎCCJ); portalul nou merge direct', () {
    final c = ClientPrinServer(MockClient((_) async => http.Response('', 200)), baza: baza);
    expect(
      c.adresaPrinServer(Uri.parse('http://api.scj.ro:97/api/CautareDosare?nr=1%2F2%2F2025'))
          .toString(),
      'https://site.exemplu.ro/api/x/iccj/api/CautareDosare?nr=1%2F2%2F2025',
    );
    // Noul portal se întreabă direct din browser (blochează serverele străine).
    expect(c.adresaPrinServer(Uri.parse('https://portal-be.csm1909.ro/api/dosare')), isNull);
    expect(c.adresaPrinServer(Uri.parse('https://exemplu.com/x')), isNull);
  });

  test('legislatie.just.ro merge prin releul Cloudflare, dacă există', () {
    final cuReleu = ClientPrinServer(
      MockClient((_) async => http.Response('', 200)),
      baza: baza,
      releuLegislatie: Uri.parse('https://releu.exemplu.workers.dev'),
    );
    expect(
      cuReleu.adresaPrinServer(Uri.parse('https://legislatie.just.ro/Public/DetaliiDocument/73657')).toString(),
      'https://releu.exemplu.workers.dev/Public/DetaliiDocument/73657',
    );
    final faraReleu = ClientPrinServer(MockClient((_) async => http.Response('', 200)), baza: baza);
    expect(
      faraReleu.adresaPrinServer(Uri.parse('https://legislatie.just.ro/apiws/FreeWebService.svc/SOAP')).toString(),
      'https://site.exemplu.ro/api/x/legislatie/apiws/FreeWebService.svc/SOAP',
    );
  });

  test('la 401 cere un token nou o singură dată', () async {
    final tokenuri = <bool>[];
    var cereri = 0;
    final client = ClientPrinServer(
      MockClient((r) async {
        cereri++;
        return r.headers['Authorization'] == 'Bearer nou'
            ? http.Response('ok', 200)
            : http.Response('', 401);
      }),
      baza: baza,
      token: ({bool reinnoit = false}) async {
        tokenuri.add(reinnoit);
        return reinnoit ? 'nou' : 'vechi';
      },
    );
    final r = await client.get(Uri.parse('https://legislatie.just.ro/Public/x'));
    expect(r.statusCode, 200);
    expect(cereri, 2);
    expect(tokenuri, [false, true]);
  });
}
