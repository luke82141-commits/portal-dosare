import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/dosar_model.dart';
import 'excel_service.dart' show ultimaHotarare;
import 'statistica_personalizata.dart' show etapePeNumar;

// Clasarea dosarelor (macheta 23). Aplicația doar PROPUNE, după estimări;
// clasează doar omul, cu „Clasează”. Un dosar clasat nu mai apare la
// Urmărite și nu se mai verifică pe portal, dar rămâne în statistici și
// rapoarte. „Readu la urmărite” îl întoarce.

/// Zilele estimate pentru redactarea hotărârii și pentru comunicarea ei.
const zileRedactare = 30;
const zileComunicare = 15;

/// Termenul de cale de atac când soluția nu-l scrie.
const zileCaleAtacImplicit = 30;

enum TipPropunere {
  /// Poate fi clasat: hotărâre definitivă sau termen de atac expirat (estimat).
  deClasat,

  /// Are hotărâre, dar e încă (estimat) în termenul de cale de atac.
  asteapta,

  /// Fără hotărâre, cu termene viitoare sau cu cale de atac declarată.
  inCurs,
}

class PropunereClasare {
  final String numar;

  /// Etapele dosarului, de la fond la ultima.
  final List<DosarSalvat> etape;
  final TipPropunere tip;

  /// Textul pastilei: „Definitivă”, „Termen de apel expirat”, „Până la ~22.01.2027”.
  final String titlu;

  /// Rândul mic de sub pastilă: „scris în soluție”, „estimat 15.10.2026 · fără apel”.
  final String detaliu;

  /// Hotărârea ultimei etape, dacă există.
  final Sedinta? hotarare;

  /// Data estimată la care hotărârea rămâne definitivă.
  final DateTime? definitivaLa;

  const PropunereClasare({
    required this.numar,
    required this.etape,
    required this.tip,
    required this.titlu,
    required this.detaliu,
    this.hotarare,
    this.definitivaLa,
  });

  DosarSalvat get ultima => etape.last;
}

String _fara(String s) => s
    .toLowerCase()
    .replaceAll(RegExp('[ăâ]'), 'a')
    .replaceAll('î', 'i')
    .replaceAll(RegExp('[șş]'), 's')
    .replaceAll(RegExp('[țţ]'), 't');

String _zi(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

/// Ce propune aplicația pentru dosarul cu etapele [etape] (același număr).
PropunereClasare propunereClasare(List<DosarSalvat> etape, DateTime acum) {
  final numar = etape.first.dosar.numar;
  final azi = DateTime(acum.year, acum.month, acum.day);
  final ultima = etape.last.dosar;

  PropunereClasare inCurs(String titlu, String detaliu, [Sedinta? h]) => PropunereClasare(
    numar: numar,
    etape: etape,
    tip: TipPropunere.inCurs,
    titlu: titlu,
    detaliu: detaliu,
    hotarare: h,
  );

  // Un termen viitor în oricare etapă: dosarul e în curs.
  final viitor = [
    for (final e in etape)
      for (final s in e.dosar.sedinte)
        if (s.data != null && !s.data!.isBefore(azi)) s.data!,
  ]..sort();
  if (viitor.isNotEmpty) return inCurs('În curs', 'termen la ${_zi(viitor.first)}');

  final h = ultimaHotarare(ultima);
  if (h == null) return inCurs('În curs', 'fără hotărâre');
  final pronuntata = h.dataPronuntare ?? h.data;
  if (pronuntata == null) return inCurs('În curs', 'hotărâre fără dată');

  // Cale de atac declarată după hotărâre, dar etapa următoare nu e urmărită.
  final declarate = [
    for (final c in ultima.caiAtac)
      if (c.dataDeclarare == null || !c.dataDeclarare!.isBefore(pronuntata)) c,
  ];
  if (declarate.isNotEmpty) {
    final tip = declarate.first.tip.trim();
    return inCurs(
      'Cale de atac declarată',
      tip.isEmpty ? 'se judecă mai departe' : tip.toLowerCase(),
      h,
    );
  }

  final text = _fara('${h.solutie} ${h.solutieSumar}');
  final stadiu = _fara('${ultima.stadiuProcesual} ${ultima.institutie}');
  final cale = text.contains('recurs')
      ? 'recurs'
      : text.contains('apel')
      ? 'apel'
      : text.contains('contestat')
      ? 'contestație'
      : 'cale de atac';

  PropunereClasare deClasat(String titlu, String detaliu, [DateTime? la]) => PropunereClasare(
    numar: numar,
    etape: etape,
    tip: TipPropunere.deClasat,
    titlu: titlu,
    detaliu: detaliu,
    hotarare: h,
    definitivaLa: la,
  );

  final scrieTermen = RegExp(r'(\d+)\s*(de\s*)?zile').firstMatch(text);
  final definitiva = RegExp(r'(^|[^e])definitiv').hasMatch(text) && !text.contains('nedefinitiv');
  if (definitiva) return deClasat('Definitivă', 'scris în soluție');
  if (scrieTermen == null && (stadiu.contains('recurs') || stadiu.contains('iccj'))) {
    return deClasat('Definitivă', 'recursul e ultima cale');
  }
  if (scrieTermen == null && stadiu.contains('apel')) {
    return deClasat('Probabil definitivă', 'apel judecat · soluția nu scrie termen');
  }

  // Estimare: redactare + comunicare, apoi termenul de cale de atac.
  final zile = int.tryParse(scrieTermen?.group(1) ?? '') ?? zileCaleAtacImplicit;
  final dePronuntare = text.contains('de la pronunt');
  final start = dePronuntare
      ? pronuntata
      : pronuntata.add(const Duration(days: zileRedactare + zileComunicare));
  final la = DateTime(start.year, start.month, start.day + zile);
  final numeCale = cale == 'cale de atac' ? 'atac' : cale;
  if (azi.isAfter(la)) {
    return deClasat(
      'Termen de $numeCale expirat',
      'estimat ${_zi(la)} · fără $cale',
      la,
    );
  }
  return PropunereClasare(
    numar: numar,
    etape: etape,
    tip: TipPropunere.asteapta,
    titlu: 'Până la ~${_zi(la)}',
    detaliu: 'pronunțată ${_zi(pronuntata)} · $cale $zile zile',
    hotarare: h,
    definitivaLa: la,
  );
}

/// Propunerile pentru toate dosarele neclasate (un dosar = un număr).
List<PropunereClasare> propuneriClasare(
  Iterable<DosarSalvat> dosare,
  Set<String> clasate,
  DateTime acum,
) => [
  for (final e in etapePeNumar(dosare).entries)
    if (!clasate.contains(e.key)) propunereClasare(e.value, acum),
];

/// Dosarele clasate de om: număr → data clasării. Se sincronizează cu contul.
class ClasareService extends ChangeNotifier {
  ClasareService._();
  static final ClasareService instance = ClasareService._();

  static const cheie = 'dosare_clasate_v1';

  Map<String, DateTime> _clasate = {};
  Map<String, DateTime> get clasate => Map.unmodifiable(_clasate);
  Set<String> get numere => _clasate.keys.toSet();
  bool esteClasat(String numar) => _clasate.containsKey(numar);

  Future<void> incarca() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final brut = prefs.getString(cheie);
      _clasate = brut == null
          ? {}
          : {
              for (final e in (jsonDecode(brut) as Map).entries)
                if (DateTime.tryParse('${e.value}') case final d?) '${e.key}': d,
            };
    } catch (e) {
      debugPrint('Dosarele clasate nu au putut fi citite: $e');
      _clasate = {};
    }
    notifyListeners();
  }

  Future<void> _salveaza() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      cheie,
      jsonEncode({for (final e in _clasate.entries) e.key: e.value.toIso8601String()}),
    );
    notifyListeners();
  }

  Future<void> claseaza(Iterable<String> numere, {DateTime? la}) async {
    final z = la ?? DateTime.now();
    for (final n in numere) {
      _clasate[n] = z;
    }
    await _salveaza();
  }

  Future<void> readu(Iterable<String> numere) async {
    for (final n in numere) {
      _clasate.remove(n);
    }
    await _salveaza();
  }
}

/// După ce se pot ordona dosarele la Clasare.
enum OrdineClasare { dataDosar, dataHotarare, definitiva, dataClasare, instanta, numar }

const numeOrdineClasare = {
  OrdineClasare.dataDosar: 'Data dosarului',
  OrdineClasare.dataHotarare: 'Data hotărârii',
  OrdineClasare.definitiva: 'Data definitivă (estimată)',
  OrdineClasare.dataClasare: 'Data clasării',
  OrdineClasare.instanta: 'Instanța',
  OrdineClasare.numar: 'Numărul dosarului',
};

/// Criteriile care au sens pe fiecare filă.
List<OrdineClasare> ordiniClasare({required bool clasate}) => clasate
    ? const [
        OrdineClasare.dataClasare,
        OrdineClasare.dataDosar,
        OrdineClasare.dataHotarare,
        OrdineClasare.instanta,
        OrdineClasare.numar,
      ]
    : const [
        OrdineClasare.dataDosar,
        OrdineClasare.dataHotarare,
        OrdineClasare.definitiva,
        OrdineClasare.instanta,
        OrdineClasare.numar,
      ];

/// Criteriile cu text (instanța, numărul) se ordonează A→Z, nu vechi/nou.
bool ordineDupaText(OrdineClasare o) =>
    o == OrdineClasare.instanta || o == OrdineClasare.numar;

String _faraDiacritice(String s) => s
    .toLowerCase()
    .replaceAll(RegExp('[ăâ]'), 'a')
    .replaceAll('î', 'i')
    .replaceAll(RegExp('[șş]'), 's')
    .replaceAll(RegExp('[țţ]'), 't');

/// „1234/299/2026” → anul întâi, apoi numărul, ca să se ordoneze firesc.
String _cheieNumar(String numar) {
  final p = numar.split('/');
  String pad(String s, int n) => (int.tryParse(s.replaceAll(RegExp(r'\D'), '')) ?? 0)
      .toString()
      .padLeft(n, '0');
  return p.length >= 3 ? '${pad(p.last, 4)}-${pad(p.first, 9)}-${pad(p[1], 5)}' : numar;
}

/// Cheia după care se ordonează un dosar; null = fără dată (merge la coadă).
Comparable<dynamic>? cheieOrdineClasare(
  OrdineClasare o,
  List<DosarSalvat> etape, {
  Sedinta? hotarare,
  DateTime? definitivaLa,
  DateTime? clasatLa,
}) {
  final h = hotarare?.dataPronuntare ?? hotarare?.data;
  return switch (o) {
    OrdineClasare.dataDosar => etape.first.dosar.data,
    OrdineClasare.dataHotarare => h,
    OrdineClasare.definitiva => definitivaLa ?? h,
    OrdineClasare.dataClasare => clasatLa,
    OrdineClasare.instanta => _faraDiacritice(etape.last.dosar.instanta),
    OrdineClasare.numar => _cheieNumar(etape.first.dosar.numar),
  };
}

/// Ordonează [l] după [cheie]; cele fără cheie rămân la coadă în ambele sensuri.
void ordoneazaClasare<T>(List<T> l, Comparable<dynamic>? Function(T) cheie, bool crescator) {
  final perechi = [for (final x in l) (x, cheie(x))];
  perechi.sort((a, b) {
    final ka = a.$2, kb = b.$2;
    if (ka == null || kb == null) return ka == null ? (kb == null ? 0 : 1) : -1;
    final c = ka.compareTo(kb);
    return crescator ? c : -c;
  });
  for (var i = 0; i < l.length; i++) {
    l[i] = perechi[i].$1;
  }
}
