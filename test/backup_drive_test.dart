import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:legal_management_app/services/backup_drive.dart';

void main() {
  group('memento', () {
    final acum = DateTime(2026, 12, 18, 11);
    test('fără dosare nu apare; fără backup apare', () {
      expect(MementoBackup.trebuie(acum: acum, areDosare: false), isFalse);
      expect(MementoBackup.trebuie(acum: acum, areDosare: true), isTrue);
    });
    test('după 7 zile apare, închis nu mai apare 7 zile', () {
      final b = acum.subtract(const Duration(days: 8));
      expect(MementoBackup.trebuie(acum: acum, areDosare: true, ultimBackup: b), isTrue);
      expect(
        MementoBackup.trebuie(
          acum: acum,
          areDosare: true,
          ultimBackup: b,
          amanatLa: acum.subtract(const Duration(days: 2)),
        ),
        isFalse,
      );
      expect(
        MementoBackup.trebuie(
          acum: acum,
          areDosare: true,
          ultimBackup: acum.subtract(const Duration(days: 3)),
        ),
        isFalse,
      );
    });
    test('dosar scos după ultimul backup: apare', () {
      expect(
        MementoBackup.trebuie(
          acum: acum,
          areDosare: true,
          ultimBackup: acum.subtract(const Duration(days: 2)),
          ultimScos: acum.subtract(const Duration(days: 1)),
        ),
        isTrue,
      );
    });
  });

  test('salvează în folder, păstrează ultimele 8 copii cu Excelul lor', () async {
    final fisiere = <Map<String, dynamic>>[];
    final sterse = <String>[];
    var n = 0;
    var folderCreat = 0;
    final client = MockClient((r) async {
      expect(r.headers['Authorization'], 'Bearer T');
      final u = r.url;
      if (r.method == 'GET' && u.path.endsWith('/files')) {
        final q = u.queryParameters['q']!;
        if (q.contains('mimeType')) {
          return http.Response(
            jsonEncode({'files': folderCreat > 0 ? [{'id': 'F'}] : []}),
            200,
          );
        }
        return http.Response(jsonEncode({'files': fisiere}), 200);
      }
      if (r.method == 'POST' && u.path.endsWith('/files') && !u.path.contains('upload')) {
        folderCreat++;
        return http.Response(jsonEncode({'id': 'F'}), 200);
      }
      if (r.method == 'POST' && u.path.contains('upload')) {
        final corp = utf8.decode(r.bodyBytes, allowMalformed: true);
        final meta = jsonDecode(corp.split('\r\n\r\n')[1].split('\r\n')[0]) as Map;
        expect(meta['parents'], ['F']);
        n++;
        fisiere.add({
          'id': 'f$n',
          'name': meta['name'],
          'createdTime': DateTime(2026, 12, 1).add(Duration(hours: n)).toUtc().toIso8601String(),
          'appProperties': meta['appProperties'],
        });
        return http.Response(jsonEncode({'id': 'f$n'}), 200);
      }
      if (r.method == 'DELETE') {
        final id = u.pathSegments.last;
        sterse.add(id);
        fisiere.removeWhere((f) => f['id'] == id);
        return http.Response('', 204);
      }
      return http.Response('?', 404);
    });
    final d = BackupDrive('T', client: client);
    for (var i = 0; i < 10; i++) {
      await d.salveaza(
        json: '{}',
        numeFisier: 'b$i.json',
        dosare: 3,
        etape: 5,
        excel: i.isEven ? utf8.encode('x') : null,
      );
    }
    expect(folderCreat, 1);
    final copii = await d.copii();
    expect(copii, hasLength(8));
    expect(copii.first.nume, 'b9.json');
    expect(copii.first.dosare, 3);
    expect(copii.first.etape, 5);
    // Copiile b0 și b1 au plecat, și Excelul lui b0.
    expect(fisiere.where((f) => f['name'] == 'b0.json'), isEmpty);
    expect(fisiere.where((f) => (f['appProperties'] as Map)['tip'] == 'excel'), hasLength(4));
  });
}
