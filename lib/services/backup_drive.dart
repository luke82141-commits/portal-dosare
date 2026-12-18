import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// O copie de backup din Google Drive.
class CopieDrive {
  final String id;
  final String nume;
  final DateTime creata;
  final int? dosare;
  final int? etape;

  const CopieDrive({
    required this.id,
    required this.nume,
    required this.creata,
    this.dosare,
    this.etape,
  });
}

class DriveException implements Exception {
  final String mesaj;
  const DriveException(this.mesaj);
  @override
  String toString() => mesaj;
}

/// Backup-ul în Google Drive-ul utilizatorului (doar pe site). Lucrează cu
/// permisiunea drive.file: vede doar fișierele create de aplicație, puse în
/// folderul „Portal Dosare – backup”. Păstrează ultimele [pastrate] copii.
class BackupDrive {
  final http.Client _client;
  final String _token;
  BackupDrive(this._token, {http.Client? client})
    : _client = client ?? http.Client();

  static const numeFolder = 'Portal Dosare – backup';
  static const pastrate = 8;
  static const _api = 'https://www.googleapis.com/drive/v3/files';
  static const _upload = 'https://www.googleapis.com/upload/drive/v3/files';
  static const _tipFolder = 'application/vnd.google-apps.folder';
  static const tipExcel =
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

  Map<String, String> get _antet => {'Authorization': 'Bearer $_token'};

  Future<Map<String, dynamic>> _json(http.Response r) async {
    if (r.statusCode == 403 && r.body.contains('storageQuotaExceeded')) {
      throw const DriveException('Drive-ul tău e plin.');
    }
    if (r.statusCode == 401) {
      throw const DriveException(
        'Accesul la Drive a expirat. Încearcă din nou.',
      );
    }
    if (r.statusCode >= 300) {
      throw DriveException(
        'Google Drive a răspuns cu eroarea ${r.statusCode}.',
      );
    }
    return r.body.isEmpty ? {} : jsonDecode(r.body) as Map<String, dynamic>;
  }

  static String _q(String s) =>
      s.replaceAll(r'\', r'\\').replaceAll("'", r"\'");

  /// Folderul de backup; îl creează dacă nu există.
  Future<String> folder() async {
    final r = await _client.get(
      Uri.parse(_api).replace(
        queryParameters: {
          'q':
              "name = '${_q(numeFolder)}' and mimeType = '$_tipFolder' and trashed = false",
          'fields': 'files(id)',
          'spaces': 'drive',
        },
      ),
      headers: _antet,
    );
    final f = (await _json(r))['files'] as List? ?? const [];
    if (f.isNotEmpty) return (f.first as Map)['id'] as String;
    final c = await _client.post(
      Uri.parse('$_api?fields=id'),
      headers: {..._antet, 'Content-Type': 'application/json'},
      body: jsonEncode({'name': numeFolder, 'mimeType': _tipFolder}),
    );
    return (await _json(c))['id'] as String;
  }

  static String linkFolder(String id) =>
      'https://drive.google.com/drive/folders/$id';

  Future<String> _incarca(
    String folderId,
    String nume,
    String tip,
    Uint8List date,
    Map<String, String> proprietati,
  ) async {
    const granita = 'portal-dosare-granita';
    final meta = jsonEncode({
      'name': nume,
      'parents': [folderId],
      'appProperties': proprietati,
    });
    final corp = BytesBuilder()
      ..add(
        utf8.encode(
          '--$granita\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n$meta\r\n',
        ),
      )
      ..add(utf8.encode('--$granita\r\nContent-Type: $tip\r\n\r\n'))
      ..add(date)
      ..add(utf8.encode('\r\n--$granita--'));
    final r = await _client.post(
      Uri.parse('$_upload?uploadType=multipart&fields=id'),
      headers: {
        ..._antet,
        'Content-Type': 'multipart/related; boundary=$granita',
      },
      body: corp.takeBytes(),
    );
    return (await _json(r))['id'] as String;
  }

  /// Pune o copie (și, dacă e dat, Excelul lângă ea), apoi șterge copiile
  /// mai vechi de ultimele [pastrate]. Întoarce id-ul folderului.
  Future<String> salveaza({
    required String json,
    required String numeFisier,
    required int dosare,
    required int etape,
    Uint8List? excel,
    String? numeExcel,
  }) async {
    final f = await folder();
    final cheie = DateTime.now().millisecondsSinceEpoch.toString();
    final prop = {
      'tip': 'backup',
      'copie': cheie,
      'dosare': '$dosare',
      'etape': '$etape',
    };
    await _incarca(
      f,
      numeFisier,
      'application/json',
      Uint8List.fromList(utf8.encode(json)),
      prop,
    );
    if (excel != null) {
      await _incarca(
        f,
        numeExcel ?? 'Situatia dosarelor.xlsx',
        tipExcel,
        excel,
        {'tip': 'excel', 'copie': cheie},
      );
    }
    await _curata(f);
    return f;
  }

  Future<List<Map<String, dynamic>>> _fisiere(String folderId) async {
    final r = await _client.get(
      Uri.parse(_api).replace(
        queryParameters: {
          'q': "'${_q(folderId)}' in parents and trashed = false",
          'orderBy': 'createdTime desc',
          'fields': 'files(id,name,createdTime,appProperties)',
          'pageSize': '200',
        },
      ),
      headers: _antet,
    );
    return [
      for (final x in (await _json(r))['files'] as List? ?? const [])
        Map<String, dynamic>.from(x as Map),
    ];
  }

  static CopieDrive? _copie(Map<String, dynamic> f) {
    final p = Map<String, dynamic>.from(f['appProperties'] as Map? ?? const {});
    if (p['tip'] != 'backup') return null;
    return CopieDrive(
      id: f['id'] as String,
      nume: f['name'] as String? ?? '',
      creata:
          DateTime.tryParse('${f['createdTime']}')?.toLocal() ?? DateTime(2000),
      dosare: int.tryParse('${p['dosare']}'),
      etape: int.tryParse('${p['etape']}'),
    );
  }

  /// Copiile de backup, cele mai noi primele.
  Future<List<CopieDrive>> copii() async {
    final l = [for (final f in await _fisiere(await folder())) ?_copie(f)];
    l.sort((a, b) => b.creata.compareTo(a.creata));
    return l;
  }

  Future<void> _curata(String folderId) async {
    final toate = await _fisiere(folderId);
    final copii = [for (final f in toate) ?_copie(f)]
      ..sort((a, b) => b.creata.compareTo(a.creata));
    if (copii.length <= pastrate) return;
    final vechi = copii.sublist(pastrate);
    final chei = <String>{};
    for (final c in vechi) {
      final f = toate.firstWhere((f) => f['id'] == c.id);
      chei.add('${(f['appProperties'] as Map?)?['copie']}');
    }
    for (final f in toate) {
      final copie = '${(f['appProperties'] as Map?)?['copie']}';
      if (vechi.any((c) => c.id == f['id']) ||
          ((f['appProperties'] as Map?)?['tip'] == 'excel' &&
              chei.contains(copie))) {
        await _client.delete(Uri.parse('$_api/${f['id']}'), headers: _antet);
      }
    }
  }

  /// Conținutul unei copii, ca text JSON.
  Future<String> descarca(String id) async {
    final r = await _client.get(
      Uri.parse('$_api/$id?alt=media'),
      headers: _antet,
    );
    if (r.statusCode >= 300) {
      throw DriveException('Copia nu a putut fi descărcată (${r.statusCode}).');
    }
    return utf8.decode(r.bodyBytes);
  }
}

/// Când s-a făcut ultimul backup (în Drive sau ca fișier) și memento-ul.
class MementoBackup {
  MementoBackup._();

  static const cheieUltimDrive = 'backup_drive_ultim_v1';
  static const cheieUltim = 'backup_ultim_v1';
  static const cheieAmanat = 'backup_memento_amanat_v1';
  static const cheieExcel = 'backup_drive_excel_v1';
  static const zile = 7;

  static Future<void> marcheaza({bool drive = false, DateTime? acum}) async {
    final p = await SharedPreferences.getInstance();
    final z = (acum ?? DateTime.now()).toIso8601String();
    await p.setString(cheieUltim, z);
    if (drive) await p.setString(cheieUltimDrive, z);
  }

  static Future<DateTime?> ultim({bool drive = false}) async {
    final p = await SharedPreferences.getInstance();
    return DateTime.tryParse(
      p.getString(drive ? cheieUltimDrive : cheieUltim) ?? '',
    );
  }

  /// „Închide” memento-ul pentru [zile] zile.
  static Future<void> amana({DateTime? acum}) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(cheieAmanat, (acum ?? DateTime.now()).toIso8601String());
  }

  /// Arată memento-ul? Da, dacă sunt dosare și ultimul backup e mai vechi de
  /// [zile] zile (sau un dosar a fost scos de pe portal după el), iar
  /// memento-ul n-a fost închis în ultimele [zile] zile.
  static bool trebuie({
    required DateTime acum,
    required bool areDosare,
    DateTime? ultimBackup,
    DateTime? amanatLa,
    DateTime? ultimScos,
  }) {
    if (!areDosare) return false;
    if (amanatLa != null && acum.difference(amanatLa).inDays < zile)
      return false;
    if (ultimBackup == null) return true;
    if (ultimScos != null && ultimScos.isAfter(ultimBackup)) return true;
    return acum.difference(ultimBackup).inDays >= zile;
  }
}
