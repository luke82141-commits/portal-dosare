import 'package:flutter/material.dart';

import '../models/dosar_model.dart';
import '../services/client_service.dart';
import 'date_desktop.dart' show urmatorulTermen, ultimaSedinta;
import 'dosar_desktop.dart' show numeFrumos;
import 'stil.dart';

/// Un criteriu de filtrare din bara de la Dosare urmărite (macheta 9): o
/// listă de valori cu bife, fiecare cu numărul de dosare.
class Criteriu {
  final String titlu;

  /// Cum apare în etichetele active („Instanța: …”).
  final String scurt;
  final String cauta;

  /// Valorile (cheile) unui dosar pentru acest criteriu.
  final List<String> Function(DosarSalvat s) chei;
  final String Function(String cheie) eticheta;

  /// Ordinea valorilor în listă (implicit: după numărul de dosare).
  final int Function(String a, String b)? ordine;

  /// Criteriile de care depinde lista: ex. la Complet se văd doar
  /// completurile instanțelor bifate.
  final List<Criteriu> depinde;

  const Criteriu({
    required this.titlu,
    required this.scurt,
    required this.cauta,
    required this.chei,
    this.eticheta = _identic,
    this.ordine,
    this.depinde = const [],
  });

  static String _identic(String s) => s;
}

/// Anul din numărul dosarului (ex. 1234/299/2026), altfel din data
/// înregistrării.
int? anulDosarului(Dosar d) {
  final m = RegExp(r'/(\d{4})(?:\D|$)').allMatches(d.numar).lastOrNull;
  return m == null ? d.data?.year : int.parse(m.group(1)!);
}

/// Completul dosarului: al următorului termen, altfel al ultimei ședințe.
/// Cheia ține și instanța, pentru că „C9” există la multe instanțe.
String? completulDosarului(Dosar d, DateTime acum) {
  for (final s in [urmatorulTermen(d, acum), ultimaSedinta(d, acum)]) {
    final c = s?.complet.trim() ?? '';
    if (c.isNotEmpty) return '$c\u0001${d.instanta}';
  }
  return null;
}

String etichetaComplet(String cheie) => cheie.replaceFirst('\u0001', ' · ');

/// Peste atâția ani distincți, cei vechi se strâng într-o singură bifă.
const _aniSeparat = 5;

/// Criteriile barei, în ordinea din machetă. [aniDosare] = anii tuturor
/// dosarelor, ca să știm de unde începe „… și mai vechi”.
List<Criteriu> criterii(Iterable<int> aniDosare, ClientService clienti, {DateTime? acum}) {
  final azi = acum ?? DateTime.now();
  final ani = aniDosare.toSet().toList()..sort((a, b) => b.compareTo(a));
  final prag = ani.length > _aniSeparat + 1 ? ani[_aniSeparat - 1] : null;
  String cheieAn(int an) => prag != null && an < prag ? 'vechi' : '$an';
  final instanta = Criteriu(
    titlu: 'Instanța',
    scurt: 'Instanța',
    cauta: 'Caută instanța…',
    chei: (s) => [if (s.dosar.instanta.trim().isNotEmpty) s.dosar.instanta],
  );
  // Numele părților: cheia fără diacritice/semne → cum se afișează.
  final numeParti = <String, String>{};
  final altele = <Criteriu>[];
  final parti = Criteriu(
    titlu: 'Părți',
    scurt: 'Părți',
    cauta: 'Caută partea…',
    chei: (s) {
      final chei = <String>[];
      for (final p in s.dosar.parti) {
        final k = ClientService.numeParte(p.nume);
        if (k.isEmpty) continue;
        numeParti.putIfAbsent(k, () => p.nume);
        chei.add(k);
      }
      return chei;
    },
    eticheta: (k) => numeFrumos(numeParti[k] ?? k),
    // Doar părțile din dosarele care trec de celelalte filtre.
    depinde: altele,
  );
  final lista = [
    instanta,
    Criteriu(
      titlu: 'Stadiu',
      scurt: 'Stadiu',
      cauta: 'Caută stadiul…',
      chei: (s) => [if (s.dosar.stadiuProcesual.trim().isNotEmpty) s.dosar.stadiuProcesual],
    ),
    Criteriu(
      titlu: 'Materie',
      scurt: 'Materie',
      cauta: 'Caută materia…',
      chei: (s) => [if (s.dosar.categorie.trim().isNotEmpty) s.dosar.categorie],
    ),
    Criteriu(
      titlu: 'Secție',
      scurt: 'Secție',
      cauta: 'Caută secția…',
      chei: (s) => [if (s.dosar.sectie.trim().isNotEmpty) s.dosar.sectie],
      depinde: [instanta],
    ),
    Criteriu(
      titlu: 'Complet',
      scurt: 'Complet',
      cauta: 'Caută completul (ex. C9)…',
      chei: (s) => [?completulDosarului(s.dosar, azi)],
      eticheta: etichetaComplet,
      depinde: [instanta],
    ),
    Criteriu(
      titlu: 'Data dosarului',
      scurt: 'Anul',
      cauta: 'Caută anul…',
      chei: (s) => [if (anulDosarului(s.dosar) case final a?) cheieAn(a)],
      eticheta: (c) => c == 'vechi' ? '${prag! - 1} și mai vechi' : c,
      ordine: (a, b) => a == 'vechi'
          ? 1
          : b == 'vechi'
          ? -1
          : b.compareTo(a),
    ),
  ];
  altele.addAll(lista);
  return [...lista.take(5), parti, ...lista.skip(5)];
}

/// Ce e bifat în bară.
class FiltreUrmarite {
  final Map<String, Set<String>> alese = {};

  /// „Altă perioadă…” la Data dosarului (data înregistrării).
  DateTimeRange? perioada;

  Set<String> din(Criteriu c) => alese.putIfAbsent(c.titlu, () => {});

  bool get gol => perioada == null && alese.values.every((s) => s.isEmpty);

  void sterge() {
    alese.clear();
    perioada = null;
  }

  /// Dosarele care trec de criteriile de care depinde [c] (ex. instanțele
  /// bifate, pentru lista de completuri).
  List<DosarSalvat> pentruLista(Criteriu c, List<DosarSalvat> dosare) {
    final dep = [
      for (final d in c.depinde)
        if (alese[d.titlu] case final a? when a.isNotEmpty) (d, a),
    ];
    if (dep.isEmpty) return dosare;
    return [
      for (final s in dosare)
        if (dep.every((x) => x.$1.chei(s).any(x.$2.contains))) s,
    ];
  }

  /// Scoate bifele rămase fără sens după o schimbare (ex. un complet de la
  /// o instanță care nu mai e bifată).
  void curata(List<Criteriu> criterii, List<DosarSalvat> dosare) {
    for (final c in criterii) {
      final a = alese[c.titlu];
      if (c.depinde.isEmpty || a == null || a.isEmpty) continue;
      final valide = {for (final s in pentruLista(c, dosare)) ...c.chei(s)};
      a.removeWhere((k) => !valide.contains(k));
    }
  }

  bool potriveste(DosarSalvat s, List<Criteriu> criterii) {
    for (final c in criterii) {
      final a = alese[c.titlu];
      if (a == null || a.isEmpty) continue;
      if (!c.chei(s).any(a.contains)) return false;
    }
    final p = perioada;
    if (p != null) {
      final d = s.dosar.data;
      if (d == null) return false;
      final zi = DateTime(d.year, d.month, d.day);
      if (zi.isBefore(p.start) || zi.isAfter(p.end)) return false;
    }
    return true;
  }
}

/// Butonul unui criteriu (ex. „Instanța 2 ▾”); deschide lista cu bife.
class ButonCriteriu extends StatelessWidget {
  final Criteriu criteriu;
  final FiltreUrmarite filtre;
  final List<DosarSalvat> dosare;
  final VoidCallback laSchimbare;

  /// Doar la Data dosarului: „Altă perioadă…”.
  final bool cuPerioada;

  const ButonCriteriu({
    super.key,
    required this.criteriu,
    required this.filtre,
    required this.dosare,
    required this.laSchimbare,
    this.cuPerioada = false,
  });

  @override
  Widget build(BuildContext context) {
    final n = filtre.din(criteriu).length + (cuPerioada && filtre.perioada != null ? 1 : 0);
    final activ = n > 0;
    return PopupMenuButton<void>(
      tooltip: criteriu.titlu,
      position: PopupMenuPosition.under,
      offset: const Offset(0, 6),
      color: D.panou,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: D.linie),
      ),
      // Numele părților sunt lungi: lista lor e mai lată.
      constraints: criteriu.titlu == 'Părți'
          ? const BoxConstraints(minWidth: 500, maxWidth: 500)
          : const BoxConstraints(minWidth: 320, maxWidth: 380),
      itemBuilder: (_) => [
        _ListaBife(
          criteriu: criteriu,
          filtre: filtre,
          dosare: dosare,
          laSchimbare: laSchimbare,
          cuPerioada: cuPerioada,
        ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: activ ? D.soft : D.panou,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: activ ? D.navy : D.linie),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              criteriu.titlu,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: activ ? D.navy : D.textMediu,
              ),
            ),
            if (activ) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(color: D.buton, borderRadius: BorderRadius.circular(10)),
                child: Text(
                  '$n',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            const SizedBox(width: 4),
            Icon(Icons.arrow_drop_down, size: 20, color: activ ? D.navy : D.textSecundar),
          ],
        ),
      ),
    );
  }
}

class _ListaBife extends PopupMenuEntry<void> {
  final Criteriu criteriu;
  final FiltreUrmarite filtre;
  final List<DosarSalvat> dosare;
  final VoidCallback laSchimbare;
  final bool cuPerioada;

  const _ListaBife({
    required this.criteriu,
    required this.filtre,
    required this.dosare,
    required this.laSchimbare,
    required this.cuPerioada,
  });

  @override
  double get height => 300;

  @override
  bool represents(void value) => false;

  @override
  State<_ListaBife> createState() => _ListaBifeState();
}

class _ListaBifeState extends State<_ListaBife> {
  String _cauta = '';

  static String _simplu(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[ăâ]'), 'a')
      .replaceAll('î', 'i')
      .replaceAll(RegExp('[șş]'), 's')
      .replaceAll(RegExp('[țţ]'), 't');

  void _schimba(VoidCallback f) {
    setState(f);
    widget.laSchimbare();
  }

  Future<void> _alegePerioada() async {
    final p = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1990),
      lastDate: DateTime(DateTime.now().year + 1, 12, 31),
      initialDateRange: widget.filtre.perioada,
      helpText: 'Data dosarului',
    );
    if (p != null) _schimba(() => widget.filtre.perioada = p);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.criteriu;
    final alese = widget.filtre.din(c);
    // Câte dosare are fiecare valoare, numărate după numărul dosarului
    // (fondul și apelul cu același număr sunt un singur dosar).
    final numere = <String, Set<String>>{};
    for (final s in widget.filtre.pentruLista(c, widget.dosare)) {
      for (final k in c.chei(s).toSet()) {
        (numere[k] ??= {}).add(s.dosar.numar);
      }
    }
    final numar = {for (final e in numere.entries) e.key: e.value.length};
    for (final k in alese) {
      numar.putIfAbsent(k, () => 0);
    }
    final chei = numar.keys.toList()..sort(c.ordine ?? (a, b) => numar[b]!.compareTo(numar[a]!));
    final t = _simplu(_cauta.trim());
    final vizibile = [
      for (final k in chei)
        if (t.isEmpty || _simplu(c.eticheta(k)).contains(t)) k,
    ];
    final cuCautare = chei.length > 7;
    final p = widget.filtre.perioada;

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (cuCautare)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: TextField(
                autofocus: true,
                onChanged: (v) => setState(() => _cauta = v),
                style: const TextStyle(fontSize: 13.5),
                decoration: InputDecoration(
                  hintText: c.cauta,
                  isDense: true,
                  prefixIcon: const Icon(Icons.search, size: 18),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ),
          if (widget.cuPerioada)
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
              child: Text(
                'ANUL DOSARULUI',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: .5,
                  color: D.textSecundar,
                ),
              ),
            ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 320),
            child: vizibile.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text('Nimic de ales.', style: TextStyle(color: D.textSecundar)),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: vizibile.length,
                    itemBuilder: (context, i) {
                      final k = vizibile[i];
                      return InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: () =>
                            _schimba(() => alese.contains(k) ? alese.remove(k) : alese.add(k)),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
                          child: Row(
                            children: [
                              Checkbox(
                                value: alese.contains(k),
                                visualDensity: VisualDensity.compact,
                                onChanged: (_) => _schimba(
                                  () => alese.contains(k) ? alese.remove(k) : alese.add(k),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  c.eticheta(k),
                                  style: TextStyle(fontSize: 14, color: D.text),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text('${numar[k]}', style: TextStyle(fontSize: 13, color: D.gri)),
                              const SizedBox(width: 6),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          if (widget.cuPerioada) ...[
            Divider(height: 12, color: D.linieFina),
            InkWell(
              onTap: _alegePerioada,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                child: Row(
                  children: [
                    Icon(Icons.date_range, size: 18, color: D.navy),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        p == null
                            ? 'Altă perioadă… (de la – până la)'
                            : 'Perioada: ${textPerioada(p)}',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: D.navy,
                        ),
                      ),
                    ),
                    if (p != null)
                      IconButton(
                        tooltip: 'Scoate perioada',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(Icons.close, size: 16, color: D.textSecundar),
                        onPressed: () => _schimba(() => widget.filtre.perioada = null),
                      ),
                  ],
                ),
              ),
            ),
          ],
          Divider(height: 12, color: D.linieFina),
          Row(
            children: [
              if (vizibile.isNotEmpty)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    foregroundColor: D.navy,
                    side: BorderSide(color: D.navy),
                  ),
                  onPressed: alese.containsAll(vizibile)
                      ? null
                      : () => _schimba(() => alese.addAll(vizibile)),
                  child: Text('Bifează toate (${vizibile.length})'),
                ),
              TextButton(
                onPressed: alese.isEmpty && !(widget.cuPerioada && p != null)
                    ? null
                    : () => _schimba(() {
                        alese.clear();
                        if (widget.cuPerioada) widget.filtre.perioada = null;
                      }),
                child: const Text('Debifează tot'),
              ),
              const Spacer(),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: D.buton,
                  minimumSize: const Size(0, 36),
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Aplică'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String textPerioada(DateTimeRange p) {
  String z(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
  return p.start == p.end ? z(p.start) : '${z(p.start)} – ${z(p.end)}';
}
