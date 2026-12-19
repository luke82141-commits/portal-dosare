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

  /// Numărul dosarului → numele părților mele; mulțime goală = în acest
  /// dosar nu reprezint pe nimeni. Se salvează câte un rând „număr␁nume”
  /// pentru fiecare parte („număr␁” = nimeni), ca versiunile vechi ale
  /// aplicației să citească măcar una.
  Map<String, Set<String>> _clienti = {};

  /// Numele părților marcate în toate dosarele.
  Set<String> _globale = {};

  /// Numele comparat fără diacritice, ghilimele și semne: portalurile scriu
  /// aceeași parte și „ŞERBAN”, și „ȘERBAN”, cu spații sau ghilimele în plus.
  static String numeParte(String s) =>
      _fara(s).replaceAll('.', '').replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

  Future<void> incarca() async {
    final prefs = await SharedPreferences.getInstance();
    final l = prefs.getStringList(cheie) ?? const <String>[];
    final clienti = <String, Set<String>>{};
    for (final s in l) {
      final i = s.indexOf('\u0001');
      if (i <= 0) continue;
      final n = numeParte(s.substring(i + 1));
      final set = clienti[s.substring(0, i)] ??= {};
      if (n.isNotEmpty) set.add(n);
    }
    _clienti = clienti;
    _globale = {
      for (final n in prefs.getStringList(cheieGlobale) ?? const <String>[]) numeParte(n),
    };
    notifyListeners();
  }

  /// Părțile mele în dosarul [d] (cu calitatea din această fază): cele alese
  /// în dosar sau, dacă n-am ales nimic acolo, cele marcate peste tot.
  List<Parte> partileMele(Dosar d) {
    final alese = _clienti[d.numar];
    return [
      for (final p in d.parti)
        if (alese != null
            ? alese.contains(numeParte(p.nume))
            : _globale.contains(numeParte(p.nume)))
          p,
    ];
  }

  /// Prima dintre părțile mele din [d] (pentru locurile cu o singură parte).
  Parte? parteaClientului(Dosar d) {
    final l = partileMele(d);
    return l.isEmpty ? null : l.first;
  }

  bool areParteaMea(Dosar d) => partileMele(d).isNotEmpty;

  /// Am ales explicit „nu reprezint pe nimeni” în [d].
  bool nuReprezint(Dosar d) => _clienti[d.numar]?.isEmpty ?? false;

  /// Dosarul e lămurit: are partea mea sau am spus că nu reprezint pe nimeni.
  bool lamurit(Dosar d) => nuReprezint(d) || areParteaMea(d);

  bool esteClient(Dosar d, Parte p) =>
      partileMele(d).any((c) => numeParte(c.nume) == numeParte(p.nume));

  /// [p] e marcată în toate dosarele.
  bool esteGlobala(Parte p) => _globale.contains(numeParte(p.nume));

  /// Numele (normalizate) marcate peste tot.
  Set<String> get globale => Set.unmodifiable(_globale);

  /// Celelalte dosare din [dosare] în care apare partea [p].
  List<Dosar> alteDosareCu(Parte p, Dosar d, Iterable<Dosar> dosare) {
    final n = numeParte(p.nume);
    return [
      for (final x in dosare)
        if (x.numar != d.numar && x.parti.any((q) => numeParte(q.nume) == n)) x,
    ];
  }

  /// Adaugă [p] la părțile mele din [d]; dacă era deja, o scoate.
  /// Cu [peste], la fel în toate dosarele în care apare.
  Future<void> comuta(Dosar d, Parte p, {bool peste = false}) async {
    final n = numeParte(p.nume);
    final curente = {for (final c in partileMele(d)) numeParte(c.nume)};
    if (curente.contains(n)) {
      if (peste) {
        _globale.remove(n);
        for (final set in _clienti.values) {
          set.remove(n);
        }
        _clienti.removeWhere((_, v) => v.isEmpty);
      } else {
        _clienti[d.numar] = curente..remove(n);
      }
    } else {
      _clienti[d.numar] = curente..add(n);
      if (peste) _globale.add(n);
    }
    await _salveaza();
  }

  /// Bifa din „Părțile mele”: [nume] e partea mea în toate dosarele (sau nu
  /// mai e). Alegerile făcute în fiecare dosar rămân cum erau.
  Future<void> seteazaGlobala(String nume, bool da) async {
    final n = numeParte(nume);
    if (da) {
      _globale.add(n);
    } else {
      _globale.remove(n);
    }
    await _salveaza();
  }

  /// „Nu reprezint pe nimeni” în [d].
  Future<void> faraParti(Dosar d) async {
    _clienti[d.numar] = {};
    await _salveaza();
  }

  /// Uită ce am ales în [d] (rămân doar părțile de peste tot).
  Future<void> stergeAlegerea(Dosar d) async {
    _clienti.remove(d.numar);
    await _salveaza();
  }

  Future<void> _salveaza() async {
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(cheie, [
      for (final e in _clienti.entries)
        if (e.value.isEmpty)
          '${e.key}\u0001'
        else
          for (final n in e.value.toList()..sort()) '${e.key}\u0001$n',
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

/// Rezultatul pentru toate părțile mele din dosar: dacă sunt de aceeași parte
/// a baricadei (toate inițiază sau toate se apără), ca pentru una; altfel gol.
/// [toate] = părțile dosarului, ca să se vadă cine a declarat calea de atac.
String rezultatPentruParti(List<Parte> parti, Sedinta hotarare, {List<Parte> toate = const []}) {
  final cunoscute = [
    for (final p in parti)
      if (pozitie(p.calitate) != Pozitie.necunoscuta) p,
  ];
  if (cunoscute.isEmpty) return '';
  final poz = pozitie(cunoscute.first.calitate);
  if (cunoscute.any((p) => pozitie(p.calitate) != poz)) return '';
  return rezultatPentruClient(cunoscute.first, hotarare, toate: toate);
}

/// Rezultatul când partea mea e intimată ca parte civilă și calea de atac e
/// doar a Parchetului: ea privește latura penală, deci nu schimbă soluția pe
/// latura civilă (Luke, 19.12.2026).
const faraEfect = 'Fără efect';

bool _doarParchetulAtaca(Parte client, List<Parte> toate) {
  if (!_fara(client.calitate).contains('parte civil')) return false;
  final atacatori = [
    for (final p in toate)
      if (pozitie(p.calitate) == Pozitie.initiator) _fara(p.nume),
  ];
  return atacatori.isNotEmpty &&
      atacatori.every(
        (n) =>
            RegExp(r'parchet|ministerul public|diicot|\bdna\b|directia nationala anticoruptie')
                .hasMatch(n),
      );
}

/// „Favorabil”, „Nefavorabil”, „Parțial” sau gol (fără client, fără
/// hotărâre sau calitate neclară, ex. la insolvență).
String rezultatPentruClient(Parte? client, Sedinta hotarare, {List<Parte> toate = const []}) {
  if (client == null) return '';
  final poz = pozitie(client.calitate);
  if (poz == Pozitie.necunoscuta) return '';
  if (poz == Pozitie.aparare &&
      _doarParchetulAtaca(client, toate) &&
      tipSolutie(hotarare) != TipSolutie.alta &&
      tipSolutie(hotarare) != TipSolutie.amanare) {
    // Procurorul poate ataca și latura civilă (art. 409 C.proc.pen.): dacă
    // soluția din calea de atac atinge despăgubirile, nu știm în ce sens.
    final text = _fara('${hotarare.solutie} ${hotarare.solutieSumar}');
    final atingeLaturaCivila = RegExp(
      r'latur\w* civil|despagub|daune|prejudic|parte\w* civil|actiun\w* civil|cheltuieli de judecata catre',
    ).hasMatch(text);
    return atingeLaturaCivila ? '' : faraEfect;
  }
  return switch (tipSolutie(hotarare)) {
    TipSolutie.admiteInParte => 'Parțial',
    TipSolutie.admite => poz == Pozitie.initiator ? 'Favorabil' : 'Nefavorabil',
    TipSolutie.respinge => poz == Pozitie.initiator ? 'Nefavorabil' : 'Favorabil',
    _ => '',
  };
}
