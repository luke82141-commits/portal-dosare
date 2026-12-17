import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart' show Rect;
import 'package:share_plus/share_plus.dart';

import 'descarca.dart';

/// Un fișier generat în aplicație (PDF, Word, Excel, backup): pe site se
/// descarcă direct pe calculator; pe telefon se deschide meniul de partajare
/// (de unde se poate și salva în Fișiere).
Future<void> salveazaSauTrimite(
  String nume,
  Uint8List date,
  String tip, {
  String? subiect,
  Rect? origine,
}) async {
  if (kIsWeb) {
    descarcaFisier(nume, date, tip);
    return;
  }
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile.fromData(date, mimeType: tip, name: nume)],
      fileNameOverrides: [nume],
      subject: subiect ?? nume,
      sharePositionOrigin: origine,
    ),
  );
}
