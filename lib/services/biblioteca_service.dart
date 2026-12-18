import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'clasare_service.dart';
import 'istoric_portal.dart';

import '../models/dosar_model.dart';
import 'comparator_dosar.dart';
import 'iccj_service.dart';

/// Schimbările găsite la un dosar în urma unei verificări.
class RezultatVerificare {
  final Dosar dosar;
  final List<String> schimbari;

  const RezultatVerificare(this.dosar, this.schimbari);
}

/// Biblioteca de dosare salvate pe dispozitiv.
///
/// Datele stau în SharedPreferences ca JSON. Verificarea din fundal rulează în
/// alt isolate și scrie în același loc, de aceea fiecare operație recitește
/// întâi starea de pe disc.
class BibliotecaService extends ChangeNotifier {
  BibliotecaService._() {
    // Clasarea schimbă ce e la Urmărite: ecranele care ascultă biblioteca se redesenează.
    ClasareService.instance.addListener(notifyListeners);
  }
  static final BibliotecaService instance = BibliotecaService._();

  static const _cheieDosare = 'biblioteca_dosare_v1';
  static const _cheieIgnorate = 'biblioteca_ignorate_v1';
  static const _maxModificari = 50;

  List<DosarSalvat> _dosare = [];

  // Dosare șterse de utilizator; nu se readaugă automat când reapar la
  // căutarea după număr.
  Set<String> _ignorate = {};

  List<DosarSalvat> get dosare => List.unmodifiable(_dosare);
  int get totalNecitite => _dosare.fold(0, (s, d) => s + d.necitite);

  bool contine(String cheie) => _dosare.any((d) => d.dosar.cheie == cheie);

  /// Dosarele urmărite fără cele clasate (vezi [ClasareService]).
  List<DosarSalvat> get urmarite => [
    for (final d in _dosare)
      if (!ClasareService.instance.esteClasat(d.dosar.numar)) d,
  ];

  /// Numerele distincte de dosar urmărite (o interogare pe portal per număr);
  /// cele clasate nu se mai verifică.
  Set<String> get numereUrmarite => {
    for (final d in _dosare)
      if (!ClasareService.instance.esteClasat(d.dosar.numar)) d.dosar.numar,
  };

  Future<void> incarca() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final brut = prefs.getString(_cheieDosare);
    try {
      _dosare = brut == null
          ? []
          : [for (final j in jsonDecode(brut) as List) DosarSalvat.fromJson(j)];
    } catch (e) {
      debugPrint('Biblioteca nu a putut fi citită: $e');
      _dosare = [];
    }
    _ignorate = (prefs.getStringList(_cheieIgnorate) ?? []).toSet();
    notifyListeners();
  }

  Future<void> _salveaza() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cheieDosare, jsonEncode([for (final d in _dosare) d.toJson()]));
    await prefs.setStringList(_cheieIgnorate, _ignorate.toList());
    notifyListeners();
  }

  Future<void> adauga(Dosar dosar) async {
    await incarca();
    if (contine(dosar.cheie)) return;
    final acum = DateTime.now();
    _dosare.insert(0, DosarSalvat(dosar: dosar, adaugatLa: acum, ultimaVerificare: acum));
    _ignorate.remove(dosar.cheie);
    await _salveaza();
  }

  /// Adaugă dintr-o dată mai multe dosare (o singură salvare pe disc).
  /// Întoarce cheile celor noi, ca adăugarea să poată fi anulată; cele deja
  /// urmărite rămân neatinse.
  Future<List<String>> adaugaToate(List<Dosar> dosare) async {
    await incarca();
    final acum = DateTime.now();
    final noi = <String>[];
    for (final d in dosare.reversed) {
      if (contine(d.cheie)) continue;
      _dosare.insert(0, DosarSalvat(dosar: d, adaugatLa: acum, ultimaVerificare: acum));
      _ignorate.remove(d.cheie);
      noi.add(d.cheie);
    }
    if (noi.isNotEmpty) await _salveaza();
    return noi;
  }

  Future<void> sterge(String cheie) async {
    await stergeToate([cheie]);
  }

  /// Scoate dintr-o dată mai multe dosare și le întoarce, cu tot istoricul
  /// lor, ca ștergerea să poată fi anulată cu [restaureaza].
  Future<List<DosarSalvat>> stergeToate(Iterable<String> chei) async {
    await incarca();
    final de = chei.toSet();
    final scoase = [
      for (final d in _dosare)
        if (de.contains(d.dosar.cheie)) d,
    ];
    _dosare.removeWhere((d) => de.contains(d.dosar.cheie));
    _ignorate.addAll(de);
    await _salveaza();
    return scoase;
  }

  /// Pune la loc dosarele scoase cu [stergeToate], în ordinea în care erau.
  Future<void> restaureaza(List<DosarSalvat> dosare) async {
    await incarca();
    for (final d in dosare.reversed) {
      _ignorate.remove(d.dosar.cheie);
      if (!contine(d.dosar.cheie)) _dosare.insert(0, d);
    }
    await _salveaza();
  }

  Future<void> marcheazaCitit(String cheie) async {
    await incarca();
    final i = _dosare.indexWhere((d) => d.dosar.cheie == cheie);
    if (i < 0 || _dosare[i].necitite == 0) return;
    _dosare[i] = _dosare[i].copyWith(necitite: 0);
    await _salveaza();
  }

  /// Aplică datele proaspete de pe portal peste cele salvate și întoarce
  /// schimbările găsite, pe dosare.
  ///
  /// [proaspete] sunt dosarele întoarse de portal pentru numerele din
  /// [numereVerificate]. Un dosar salvat care lipsește din răspuns rămâne
  /// neatins. Un dosar cu un număr urmărit care apare la o instanță nouă
  /// (de exemplu în apel) este adăugat automat în bibliotecă.
  Future<List<RezultatVerificare>> aplicaActualizari(
    List<Dosar> proaspete, {
    required Set<String> numereVerificate,
    DateTime? acum,
    Set<String> incomplete = const {},
  }) async {
    await incarca();
    final moment = acum ?? DateTime.now();
    // Codul instanței poate avea alte majuscule pe noul portal decât pe
    // portal.just.ro: potrivim fără să ținem cont de ele.
    final dupaCheie = {for (final d in proaspete) d.cheie.toLowerCase(): d};
    final rezultate = <RezultatVerificare>[];

    for (var i = 0; i < _dosare.length; i++) {
      final salvat = _dosare[i];
      if (!numereVerificate.contains(salvat.dosar.numar)) continue;

      final gasit = dupaCheie[salvat.dosar.cheie.toLowerCase()];
      // Fără detalii (noul portal n-a dat ședințele) păstrăm datele salvate,
      // altfel termenele ar dispărea și ar reapărea ca „noi” la verificarea
      // următoare.
      if (gasit == null || gasit.faraDetalii) {
        _dosare[i] = salvat.copyWith(ultimaVerificare: moment);
        // Portalul a răspuns complet, dar fără acest dosar: după câteva
        // verificări la rând îl marcăm „scos de pe portal”. Datele rămân.
        if (gasit == null && !incomplete.contains(salvat.dosar.numar)) {
          final lipsa = salvat.lipsaLaRand + 1;
          _dosare[i] = _dosare[i].copyWith(lipsaLaRand: lipsa);
          if (lipsa >= pragScosDePePortal && salvat.scosDePePortal == null) {
            // Dosarele soluționate dispar firesc de pe portal: doar le
            // notăm. Un dosar în curs care dispare merită o notificare.
            final inCurs = dosarInCurs(salvat.dosar, moment);
            const text = 'Dosarul nu mai apare pe portal';
            _dosare[i] = _dosare[i].copyWith(
              scosDePePortal: moment,
              modificari: [
                Modificare(detectataLa: moment, text: text),
                ...salvat.modificari,
              ].take(_maxModificari).toList(),
              necitite: salvat.necitite + (inCurs ? 1 : 0),
            );
            if (inCurs) rezultate.add(RezultatVerificare(salvat.dosar, const [text]));
          }
        }
        continue;
      }
      // Cheia rămâne cea salvată: de ea țin culoarea, notificările etc.
      final nou = gasit.institutie == salvat.dosar.institutie
          ? gasit
          : gasit.cuInstitutia(salvat.dosar.institutie);

      // Un dosar ÎCCJ adăugat ziua primește datele la prima verificare de
      // noapte: o singură veste, nu câte una pentru fiecare termen.
      final schimbari = esteIccjInAsteptare(salvat.dosar)
          ? [
              'Datele dosarului au fost aduse de la ÎCCJ'
                  '${switch (nou.sedinte.length) {
                    0 => '',
                    1 => ' (1 termen)',
                    final n => ' ($n termene)',
                  }}',
            ]
          : salvat.dosar.sursa != nou.sursa
              // Instanța a trecut pe noul portal: anunțăm mutarea și soluțiile
              // sau termenele noi, nu fiecare câmp scris altfel.
              ? comparaLaMutare(salvat.dosar, nou)
              : comparaDosare(salvat.dosar, nou);
      _dosare[i] = salvat.copyWith(
        dosar: nou,
        ultimaVerificare: moment,
        lipsaLaRand: 0,
        scosDePePortal: null,
        // La mutarea pe noul portal datele se scriu altfel: nu socotim
        // ședințele vechi ca șterse.
        sedinteSterse: salvat.dosar.sursa != nou.sursa
            ? salvat.sedinteSterse
            : actualizeazaSterse(salvat.sedinteSterse, salvat.dosar.sedinte, nou.sedinte, moment),
        modificari: [
          for (final s in schimbari) Modificare(detectataLa: moment, text: s),
          ...salvat.modificari,
        ].take(_maxModificari).toList(),
        necitite: salvat.necitite + schimbari.length,
      );
      if (schimbari.isNotEmpty) rezultate.add(RezultatVerificare(nou, schimbari));
    }

    final urmarite = numereUrmarite;
    final salvate = {for (final s in _dosare) s.dosar.cheie.toLowerCase()};
    for (final d in proaspete) {
      if (!urmarite.contains(d.numar) ||
          salvate.contains(d.cheie.toLowerCase()) ||
          _ignorate.contains(d.cheie) ||
          d.faraDetalii) {
        continue;
      }
      final text =
          'Dosarul a fost înregistrat la o nouă instanță: ${d.instanta}'
          '${d.stadiuProcesual.isEmpty ? '' : ' (${d.stadiuProcesual})'}';
      _dosare.insert(
        0,
        DosarSalvat(
          dosar: d,
          adaugatLa: moment,
          ultimaVerificare: moment,
          modificari: [Modificare(detectataLa: moment, text: text)],
          necitite: 1,
        ),
      );
      rezultate.add(RezultatVerificare(d, [text]));
    }

    await _salveaza();
    return rezultate;
  }
}
