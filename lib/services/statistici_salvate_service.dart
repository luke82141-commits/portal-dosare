import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'statistica_personalizata.dart';

/// Statisticile personalizate salvate („Exemplu Construct pe instanțe”),
/// ca să fie redeschise cu un clic. Se sincronizează cu contul.
class StatisticiSalvateService extends ChangeNotifier {
  StatisticiSalvateService._();
  static final StatisticiSalvateService instance = StatisticiSalvateService._();

  static const cheie = 'statistici_salvate_v1';

  List<(String, Configurare)> _lista = [];
  List<(String, Configurare)> get lista => List.unmodifiable(_lista);

  Future<void> incarca() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final brut = prefs.getString(cheie);
      _lista = brut == null
          ? []
          : [
              for (final j in jsonDecode(brut) as List)
                (
                  (j['nume'] as String?) ?? '',
                  Configurare.fromJson(Map<String, dynamic>.from(j['config'] as Map)),
                ),
            ];
    } catch (e) {
      debugPrint('Statisticile salvate nu au putut fi citite: $e');
      _lista = [];
    }
    notifyListeners();
  }

  Future<void> _salveaza() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      cheie,
      jsonEncode([
        for (final (n, c) in _lista) {'nume': n, 'config': c.toJson()},
      ]),
    );
    notifyListeners();
  }

  Future<void> adauga(String nume, Configurare c) async {
    await incarca();
    _lista.removeWhere((e) => e.$1 == nume);
    _lista.add((nume, c));
    await _salveaza();
  }

  Future<void> sterge(String nume) async {
    await incarca();
    _lista.removeWhere((e) => e.$1 == nume);
    await _salveaza();
  }
}
