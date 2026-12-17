import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Salvează [octeti] ca fișier descărcat de browser.
void descarcaFisier(String nume, Uint8List octeti, String tip) {
  final blob = web.Blob([octeti.toJS].toJS, web.BlobPropertyBag(type: tip));
  final url = web.URL.createObjectURL(blob);
  final a = web.HTMLAnchorElement()
    ..href = url
    ..download = nume
    ..style.display = 'none';
  web.document.body!.append(a);
  a.click();
  a.remove();
  web.URL.revokeObjectURL(url);
}
