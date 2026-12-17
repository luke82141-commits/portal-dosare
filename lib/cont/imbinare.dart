import 'dart:convert';

/// Îmbinarea în trei a unei valori salvate, între telefon și cont.
///
/// Valorile sunt textele JSON pe care le pune și site-ul în cont (exact ce
/// scrie shared_preferences pe web: `jsonEncode(valoare)`). [baza] e ultima
/// valoare comună (de la sincronizarea trecută); null = nu exista.
///
/// - schimbată doar pe o parte: câștigă schimbarea;
/// - schimbată pe ambele: listele și obiectele JSON se îmbină element cu
///   element (un dosar adăugat pe site și altul pe telefon rămân amândouă;
///   unul șters pe o parte și neatins pe cealaltă se șterge); altfel
///   câștigă telefonul.
String? imbina(String? baza, String? local, String? cont) {
  if (local == cont) return local;
  if (local == baza) return cont;
  if (cont == baza) return local;
  if (local == null || cont == null) return local ?? cont;
  try {
    final l = jsonDecode(local), c = jsonDecode(cont);
    final b = baza == null ? null : jsonDecode(baza);
    // Text care conține el însuși JSON (dosarele, părțile urmărite...).
    if (l is String && c is String) {
      final interior = _imbinaJson(
        b is String ? _incearca(b) : null,
        _incearca(l),
        _incearca(c),
      );
      return interior == null ? local : jsonEncode(jsonEncode(interior));
    }
    final rezultat = _imbinaJson(b, l, c);
    return rezultat == null ? local : jsonEncode(rezultat);
  } catch (_) {
    return local;
  }
}

Object? _incearca(String t) {
  try {
    return jsonDecode(t);
  } catch (_) {
    return null;
  }
}

/// null = nu se pot îmbina (tipuri diferite).
Object? _imbinaJson(Object? b, Object? l, Object? c) {
  if (l is List && c is List) {
    return _imbinaListe(b is List ? b : const [], l, c);
  }
  if (l is Map && c is Map) {
    final bm = b is Map ? b : const {};
    final rezultat = <String, Object?>{};
    for (final k in {...l.keys, ...c.keys}.cast<String>()) {
      final v = _alege(
        bm.containsKey(k) ? jsonEncode(bm[k]) : null,
        l.containsKey(k) ? jsonEncode(l[k]) : null,
        c.containsKey(k) ? jsonEncode(c[k]) : null,
      );
      if (v != null) rezultat[k] = jsonDecode(v);
    }
    return rezultat;
  }
  return null;
}

String? _alege(String? b, String? l, String? c) {
  if (l == c) return l;
  if (l == b) return c;
  if (c == b) return l;
  return l ?? c;
}

/// Cheia unui element de listă: dosarul (număr|instanță), partea, textul.
String cheieElement(Object? e) {
  if (e is Map) {
    final d = e['dosar'];
    if (d is Map && d['numar'] != null) return 'd:${d['numar']}|${d['institutie']}';
    if (e['numar'] != null && e['institutie'] != null) return 'd:${e['numar']}|${e['institutie']}';
    for (final k in const ['cheie', 'id', 'nume', 'text']) {
      if (e[k] is String) return '$k:${e[k]}';
    }
  }
  if (e is String) {
    // Liste „cheie=valoare” (culorile dosarelor): o cheie, o valoare.
    final i = e.indexOf('=');
    if (i > 0 && !e.contains(' ')) return 's:${e.substring(0, i)}';
    return 's:$e';
  }
  return jsonEncode(e);
}

List<Object?> _imbinaListe(List b, List l, List c) {
  Map<String, String> peChei(List x) => {for (final e in x) cheieElement(e): jsonEncode(e)};
  final bm = peChei(b), lm = peChei(l), cm = peChei(c);
  final ordine = [...lm.keys, ...cm.keys.where((k) => !lm.containsKey(k))];
  return [
    for (final k in ordine)
      if (_alege(bm[k], lm[k], cm[k]) case final v?) jsonDecode(v),
  ];
}
