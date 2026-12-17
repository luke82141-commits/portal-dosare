import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/dosar_model.dart';
import 'raport_service.dart';

/// „Partea mea”: partea pe care o reprezinți, aleasă în detaliul dosarului
/// (Părți). Se ține după numărul dosarului, deci rămâne aceeași la fond,
/// apel și recurs, chiar dacă își schimbă calitatea.
///
/// O parte poate fi marcată și „în toate dosarele”: atunci e partea mea în
/// orice dosar urmărit în care apare (și în cele urmărite de acum înainte),
/// cu excepția dosarelor în care am ales altceva.
class ClientService extends ChangeNotifier {
  ClientService._();
  static final ClientService instance = ClientService._();

  static const cheie = 'clientul_meu_v1';
  static const cheieGlobale = 'partile_mele_v1';

  /// Numărul dosarului → numele părții; „” = în acest dosar nu am parte.
  Map<String, String> _clienti = {};

  /// Numele părților marcate în toate dosarele.
  Set<String> _globale = {};

  /// Numele comparat fără diacritice, ghilimele și semne: portalurile scriu
  /// aceeași parte și „ŞERBAN”, și „ȘERBAN”, cu spații sau ghilimele în plus.
  static String numeParte(String s) =>
      _fara(s).replaceAll('.', '').replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

  Future<void> incarca() async {
    final prefs = await SharedPreferences.getInstance();
    final l = prefs.getStringList(cheie) ?? const <String>[];
    _clienti = {
      for (final s in l)
        if (s.indexOf('\u0001') case final i when i > 0)
          s.substring(0, i): numeParte(s.substring(i + 1)),
    };
    _globale = {
      for (final n in prefs.getStringList(cheieGlobale) ?? const <String>[]) numeParte(n),
    };
    notifyListeners();
  }

  /// Partea mea în dosarul [d] (cu calitatea din această fază).
  Parte? parteaClientului(Dosar d) {
    final c = _clienti[d.numar];
    if (c != null) {
      if (c.isEmpty) return null;
      for (final p in d.parti) {
        if (numeParte(p.nume) == c) return p;
      }
      return null;
    }
    for (final p in d.parti) {
      if (_globale.contains(numeParte(p.nume))) return p;
    }
    return null;
  }

  bool areParteaMea(Dosar d) => parteaClientului(d) != null;

  bool esteClient(Dosar d, Parte p) {
    final c = parteaClientului(d);
    return c != null && numeParte(c.nume) == numeParte(p.nume);
  }

  /// [p] e marcată în toate dosarele.
  bool esteGlobala(Parte p) => _globale.contains(numeParte(p.nume));

  /// Celelalte dosare din [dosare] în care apare partea [p].
  List<Dosar> alteDosareCu(Parte p, Dosar d, Iterable<Dosar> dosare) {
    final n = numeParte(p.nume);
    return [
      for (final x in dosare)
        if (x.numar != d.numar && x.parti.any((q) => numeParte(q.nume) == n)) x,
    ];
  }

  /// Alege [p] drept partea mea în [d]; dacă era deja, o scoate.
  /// Cu [peste], la fel în toate dosarele în care apare.
  Future<void> comuta(Dosar d, Parte p, {bool peste = false}) async {
    final n = numeParte(p.nume);
    if (esteClient(d, p)) {
      if (peste) {
        _globale.remove(n);
        _clienti.removeWhere((_, v) => v == n);
      } else if (_globale.contains(n)) {
        _clienti[d.numar] = '';
      } else {
        _clienti.remove(d.numar);
      }
    } else {
      _clienti[d.numar] = n;
      if (peste) _globale.add(n);
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(cheie, [
      for (final e in _clienti.entries) '${e.key}\u0001${e.value}',
    ]);
    await prefs.setStringList(cheieGlobale, _globale.toList()..sort());
  }
}

String _fara(String s) => s
    .toLowerCase()
    .replaceAll(RegExp('[ăâ]'), 'a')
    .replaceAll('î', 'i')
    .replaceAll(RegExp('[șş]'), 's')
    .replaceAll(RegExp('[țţ]'), 't');

enum Pozitie { initiator, aparare, necunoscuta }

/// Cine a pornit cererea în faza respectivă: apelantul, recurentul,
/// contestatorul, reclamantul… Calitatea din faza curentă contează întâi
/// („Intimat-Reclamant” apără o hotărâre, deci e în apărare).
Pozitie pozitie(String calitate) {
  final c = _fara(calitate);
  if (c.isEmpty || c.contains('debitor') || c.contains('creditor')) return Pozitie.necunoscuta;
  if (RegExp(r'apelant|recurent|revizuent|contestator|petitionar').hasMatch(c)) {
    return Pozitie.initiator;
  }
  if (c.contains('intimat')) return Pozitie.aparare;
  if (RegExp(r'reclamant|petent').hasMatch(c)) return Pozitie.initiator;
  if (RegExp(r'parat|chemat in garantie').hasMatch(c)) return Pozitie.aparare;
  return Pozitie.necunoscuta;
}

/// „Favorabil”, „Nefavorabil”, „Parțial” sau gol (fără client, fără
/// hotărâre sau calitate neclară, ex. la insolvență).
String rezultatPentruClient(Parte? client, Sedinta hotarare) {
  if (client == null) return '';
  final poz = pozitie(client.calitate);
  if (poz == Pozitie.necunoscuta) return '';
  return switch (tipSolutie(hotarare)) {
    TipSolutie.admiteInParte => 'Parțial',
    TipSolutie.admite => poz == Pozitie.initiator ? 'Favorabil' : 'Nefavorabil',
    TipSolutie.respinge => poz == Pozitie.initiator ? 'Nefavorabil' : 'Favorabil',
    _ => '',
  };
}
