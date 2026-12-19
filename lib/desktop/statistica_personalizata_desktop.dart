import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/dosar_model.dart';
import '../services/biblioteca_service.dart';
import '../services/client_service.dart';
import '../services/excel_service.dart' show Foaie, xlsx, ultimaHotarare;
import '../services/statistica_personalizata.dart';
import '../services/statistici_service.dart' show etichetaAni;
import '../services/statistici_salvate_service.dart';
import '../web/descarca.dart';
import 'date_desktop.dart' show partiDouaRanduri;
import 'dosar_desktop.dart' show numeFrumos;
import 'filtre_urmarite.dart';
import 'statistici_desktop.dart' show AlegeAni;
import 'shell_desktop.dart';
import 'stil.dart';

/// Culoarea fiecărei categorii, aceeași în bare, plăcinte și legendă.
Color culoareCategorie(String c) => switch (c) {
  catFavorabil => const Color(0xFF1BAF7A),
  catPartial => const Color(0xFFEDA100),
  catNefavorabil => const Color(0xFFEB6834),
  catNeclar => const Color(0xFF8B93A7),
  catInCurs => _gri,
  catAdmite => const Color(0xFF2A78D6),
  catAdmiteInParte => const Color(0xFFEB6834),
  catRespinge => const Color(0xFF1BAF7A),
  catAlte => const Color(0xFFEDA100),
  catAmanari => const Color(0xFFEB6834),
  catHotarari => const Color(0xFF2A78D6),
  catAlteTermene => const Color(0xFF8B93A7),
  catViitoare => _gri,
  catSub6Luni => const Color(0xFF9EC5F0),
  cat6la12 => const Color(0xFF5C9DE6),
  cat1la2Ani => const Color(0xFF2A78D6),
  catPeste2Ani => const Color(0xFF1F3A93),
  // Soluțiile desfăcute din „Alte soluții”: culori fixe după nume, din
  // paleta de mai jos (diferite de admite/respinge).
  'Declinare competență' => const Color(0xFF8E5CD9),
  'Suspendare' => const Color(0xFF14A3B8),
  'Anulare cerere' => const Color(0xFFD9488F),
  'Perimare' => const Color(0xFF8D6E63),
  'Renunțare la judecată' => const Color(0xFF7C8DB5),
  _ => _culoriAlte[c.codeUnits.fold(0, (a, b) => (a * 31 + b) & 0xFFFF) % _culoriAlte.length],
};

const _culoriAlte = [
  Color(0xFFB07CE8),
  Color(0xFF3FC1C9),
  Color(0xFFF08BB4),
  Color(0xFFB5895B),
  Color(0xFF9AA8C9),
  Color(0xFFC6B21E),
];

Color get _gri => temaNoapte ? const Color(0xFF4A5263) : const Color(0xFFC9CDD6);

/// Culorile rândurilor, la „Numărul de dosare” în plăcintă.
const _paleta = [
  Color(0xFF2A78D6),
  Color(0xFF1BAF7A),
  Color(0xFFEDA100),
  Color(0xFFEB6834),
  Color(0xFF8E5CD9),
  Color(0xFF2BB3C0),
  Color(0xFFD6456A),
  Color(0xFF8B93A7),
];

String _procent(num v) => '${v.round()}%';

String _durata(double zile) {
  if (zile < 60) return '${zile.round()} zile';
  final luni = zile / 30.44;
  if (luni < 24) return '${luni.toStringAsFixed(luni < 10 ? 1 : 0).replaceAll('.', ',')} luni';
  return '${(zile / 365.25).toStringAsFixed(1).replaceAll('.', ',')} ani';
}

/// Fila „Statistică personalizată” (macheta 11): din perspectiva cui, ce
/// măsori și pe ce împarți; cifre, bare sau plăcintă și tabel.
class StatisticaPersonalizata extends StatefulWidget {
  const StatisticaPersonalizata({super.key});

  @override
  State<StatisticaPersonalizata> createState() => _StatisticaPersonalizataState();
}

class _StatisticaPersonalizataState extends State<StatisticaPersonalizata> {
  Configurare _c = const Configurare();
  final _filtre = FiltreUrmarite();
  final _ev = _Evidentiere();
  bool _placinta = false;

  @override
  void dispose() {
    _ev.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    StatisticiSalvateService.instance.incarca();
  }

  void _seteaza(Configurare c) => setState(() {
    _c = c;
    _ev.sterge();
  });

  Future<void> _alegeParti(List<(String, int)> parti) async {
    final alese = await showDialog<List<String>>(
      context: context,
      builder: (_) => _AlegeParti(parti: parti, alese: _c.parti),
    );
    if (alese != null) _seteaza(_c.copie(perspectiva: Perspectiva.parte, parti: alese));
  }

  Future<void> _salveaza() async {
    final ctrl = TextEditingController(text: _c.numeImplicit);
    final nume = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Salvează statistica'),
        content: SizedBox(
          width: 420,
          child: TextField(
            controller: ctrl,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Nume'),
            onSubmitted: (v) => Navigator.pop(context, v),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Renunță')),
          FilledButton(
            onPressed: () => Navigator.pop(context, ctrl.text),
            child: const Text('Salvează'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (nume == null || nume.trim().isEmpty) return;
    await StatisticiSalvateService.instance.adauga(nume.trim(), _c);
  }

  void _exportExcel(RezultatStatistica r, String titlu) {
    final masura = r.config.masuraEfectiva;
    final foaie = Foaie(
      'Statistică',
      [
        r.config.impartireEfectiva.eticheta,
        'Total ${r.unitate}',
        ...r.categorii,
        if (masura == Masura.rezultat) '% favorabil',
        if (masura == Masura.durata) 'Durata medie (zile)',
      ],
      [
        for (final x in [...r.randuri, r.total])
          [
            x.eticheta,
            x.total,
            for (final c in r.categorii) x.n(c),
            if (masura == Masura.rezultat)
              x.procentFavorabil == null ? null : '${x.procentFavorabil!.round()}%',
            if (masura == Masura.durata) x.medieZile?.round(),
          ],
      ],
      [36, 12, for (final _ in r.categorii) 14, if (masura != Masura.dosare) 16],
    );
    descarcaFisier(
      'statistica.xlsx',
      xlsx([foaie]),
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    );
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text('Am descărcat „$titlu” în Excel.')));
  }

  void _arataDosare(RandStatistica rand, String titlu, {String? categorie}) {
    final nav = NavigareDesktop.of(context);
    showDialog<void>(
      context: context,
      builder: (context) => _DosareDinRand(
        rand: rand,
        titlu: titlu,
        categorie: categorie ?? _ev.activ,
        cuParte: _c.cuParte,
        laDosar: (d) {
          Navigator.pop(context);
          nav.deschideDosar(d);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        BibliotecaService.instance,
        ClientService.instance,
        StatisticiSalvateService.instance,
      ]),
      builder: (context, _) {
        final acum = DateTime.now();
        final toate = BibliotecaService.instance.dosare;
        final clienti = ClientService.instance;
        final toateCriteriile = criterii(
          [for (final s in toate) ?anulDosarului(s.dosar)],
          clienti,
          acum: acum,
        );
        final alese = [
          for (final t in ['Instanța', 'Stadiu', 'Materie', 'Secție', 'Complet', 'Data dosarului'])
            toateCriteriile.firstWhere((c) => c.titlu == t),
        ];
        _filtre.curata(alese, toate);
        final filtrate = [
          for (final s in toate)
            if (_filtre.potriveste(s, alese)) s,
        ];
        final r = calculeazaStatistica(
          _c,
          filtrate,
          clienti: clienti,
          acum: acum,
          completul: (d) {
            final k = completulDosarului(d, acum);
            return k == null ? null : etichetaComplet(k);
          },
        );
        // Părțile din dosarele rămase după filtre.
        final parti = _c.perspectiva == Perspectiva.toate
            ? const <(String, int)>[]
            : partiDinDosare(filtrate);
        final ani = {
          for (final s in toate) ...[
            ?s.dosar.data?.year,
            for (final t in s.dosar.sedinte) ?t.data?.year,
          ],
        }.toList()..sort((a, b) => b.compareTo(a));
        final cine = switch (_c.perspectiva) {
          Perspectiva.parteaMea || Perspectiva.parte => _numeParti(_c.parti),
          Perspectiva.toate => 'toate dosarele',
        };
        final titlu =
            '${r.config.masuraEfectiva.eticheta} · $cine'
            '${r.config.impartireEfectiva == Impartire.nimic ? '' : ', pe ${r.config.impartireEfectiva.eticheta.toLowerCase()}'}';
        final salvate = StatisticiSalvateService.instance.lista;
        _ev.deschide = (c) => _arataDosare(r.total, titlu, categorie: c);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('Salvate:', style: stilMic),
                for (final (nume, c) in salvate)
                  InputChip(
                    label: Text(nume),
                    labelStyle: TextStyle(fontSize: 13, color: D.textMediu),
                    backgroundColor: D.panou,
                    side: BorderSide(color: D.linie),
                    shape: const StadiumBorder(),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _seteaza(c),
                    deleteIcon: const Icon(Icons.close, size: 15),
                    deleteButtonTooltipMessage: 'Șterge statistica salvată',
                    onDeleted: () => StatisticiSalvateService.instance.sterge(nume),
                  ),
                ActionChip(
                  label: const Text('+ Salvează aceasta'),
                  labelStyle: TextStyle(fontSize: 13, color: D.navy, fontWeight: FontWeight.w600),
                  backgroundColor: D.panou,
                  side: BorderSide(color: D.linie),
                  shape: const StadiumBorder(),
                  visualDensity: VisualDensity.compact,
                  onPressed: _salveaza,
                ),
              ],
            ),
            const SizedBox(height: 14),
            _constructor(r, parti, ani, alese, toate),
            const SizedBox(height: 18),
            _Cifre(
              r: r,
              titluParte: _c.cuParte,
              laClic: (c) => _arataDosare(r.total, titlu, categorie: c),
            ),
            const SizedBox(height: 18),
            if (r.total.total == 0)
              Panou(
                child: PanouGol(
                  icon: Icons.query_stats,
                  titlu: _c.cuParte && _c.parti.isEmpty
                      ? 'Nicio parte a mea marcată'
                      : 'Nimic de numărat',
                  text: _c.cuParte && _c.parti.isEmpty
                      ? 'Marchează-le în Dosare urmărite → Părțile mele, sau alege altele aici.'
                      : 'Schimbă perioada sau filtrele.',
                ),
              )
            else if (r.categorii.where((c) => r.total.n(c) > 0).length > 5)
              // Multe soluții: graficul și tabelul pe toată lățimea, unul sub
              // altul, ca numele soluțiilor să se citească întregi.
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Grafic(
                    r: r,
                    ev: _ev,
                    titlu: titlu,
                    placinta: _placinta,
                    laComutare: (p) => setState(() => _placinta = p),
                    laRand: (x) => _arataDosare(x, titlu),
                  ),
                  const SizedBox(height: 18),
                  _TabelCifre(r: r, ev: _ev, laRand: (x) => _arataDosare(x, titlu)),
                ],
              )
            else
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 11,
                      child: _Grafic(
                        r: r,
                        ev: _ev,
                        titlu: titlu,
                        placinta: _placinta,
                        laComutare: (p) => setState(() => _placinta = p),
                        laRand: (x) => _arataDosare(x, titlu),
                      ),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      flex: 9,
                      child: _TabelCifre(r: r, ev: _ev, laRand: (x) => _arataDosare(x, titlu)),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _constructor(
    RezultatStatistica r,
    List<(String, int)> parti,
    List<int> ani,
    List<Criteriu> alese,
    List<DosarSalvat> toate,
  ) {
    Widget pas(int nr, String titlu, List<Widget> copii, {bool ultim = false}) => Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        decoration: BoxDecoration(
          border: ultim ? null : Border(right: BorderSide(color: D.linieFina)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 20,
                  height: 20,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: D.buton, shape: BoxShape.circle),
                  child: Text(
                    '$nr',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  titlu,
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: D.text),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...copii,
          ],
        ),
      ),
    );

    final calitati = r.calitati.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final descriereParte = calitati.isEmpty
        ? ''
        : 'apare în ${r.calitati.values.fold(0, (a, b) => a + b)} dosare · '
              '${calitati.take(3).map((e) => '${e.key.toLowerCase()} în ${e.value}').join(', ')}';

    return Panou(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                pas(1, 'Din perspectiva cui?', [
                  SegmentedButton<Perspectiva>(
                    showSelectedIcon: false,
                    style: _stilSegmente,
                    segments: [
                      for (final (p, t) in [
                        (Perspectiva.parte, 'Părțile alese'),
                        (Perspectiva.toate, 'Toate dosarele'),
                      ])
                        ButtonSegment(value: p, label: Text(t, maxLines: 1, softWrap: false)),
                    ],
                    selected: {_c.cuParte ? Perspectiva.parte : Perspectiva.toate},
                    onSelectionChanged: (s) => _seteaza(_c.copie(perspectiva: s.first)),
                  ),
                  const SizedBox(height: 10),
                  if (_c.cuParte)
                    _Alegere(
                      text: _c.parti.isEmpty ? '★ Părțile mele' : _numeParti(_c.parti),
                      sub: _c.parti.isEmpty ? 'marcate în dosare · alege altele' : descriereParte,
                      onTap: () => _alegeParti(parti),
                    )
                  else
                    Text(
                      'Fără o parte anume: rezultatul favorabil nu se poate calcula, '
                      'dar vezi soluțiile, termenele și durata.',
                      style: stilMic,
                    ),
                ]),
                pas(2, 'Ce măsor?', [
                  _Meniu<Masura>(
                    valoare: r.config.masuraEfectiva,
                    valori: [
                      for (final m in Masura.values)
                        if (_c.cuParte || m != Masura.rezultat) m,
                    ],
                    text: (m) => m.eticheta,
                    sub: (m) => m.detaliu,
                    laAlegere: (m) => _seteaza(_c.copie(masura: m)),
                  ),
                ]),
                pas(3, 'Împart pe', [
                  _Meniu<Impartire>(
                    valoare: r.config.impartireEfectiva,
                    valori: [
                      for (final i in Impartire.values)
                        if (_c.cuParte || i != Impartire.calitate) i,
                    ],
                    text: (i) => i.eticheta,
                    sub: (i) => i == Impartire.nimic
                        ? 'un singur total'
                        : 'câte un rând pentru fiecare ${i.eticheta.toLowerCase()}',
                    laAlegere: (i) => _seteaza(_c.copie(impartire: i)),
                  ),
                ], ultim: true),
              ],
            ),
          ),
          Divider(height: 1, color: D.linieFina),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Row(
              children: [
                Text(
                  'FILTRE',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: .5,
                    color: D.textSecundar,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      AlegeAni(
                        alesi: _c.ani.toSet(),
                        ani: ani,
                        permiteGol: true,
                        onAles: (a) => _seteaza(_c.copie(ani: a.toList()..sort())),
                      ),
                      for (final c in alese)
                        ButonCriteriu(
                          criteriu: c,
                          filtre: _filtre,
                          dosare: toate,
                          laSchimbare: () => setState(() {}),
                        ),
                      if (!_filtre.gol)
                        TextButton(
                          onPressed: () => setState(_filtre.sterge),
                          child: const Text('Resetează'),
                        ),
                    ],
                  ),
                ),
                Buton(
                  'Export Excel',
                  icon: Icons.download_outlined,
                  mic: true,
                  onPressed: r.total.total == 0 ? null : () => _exportExcel(r, _c.numeImplicit),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

ButtonStyle get _stilSegmente => ButtonStyle(
  visualDensity: VisualDensity.compact,
  side: WidgetStatePropertyAll(BorderSide(color: D.linie)),
  backgroundColor: WidgetStateProperty.resolveWith(
    (s) => s.contains(WidgetState.selected) ? D.soft : D.panou,
  ),
  foregroundColor: WidgetStateProperty.resolveWith(
    (s) => s.contains(WidgetState.selected) ? D.navy : D.textMediu,
  ),
);

class _Alegere extends StatelessWidget {
  final String text;
  final String sub;
  final VoidCallback? onTap;
  const _Alegere({required this.text, required this.sub, this.onTap});

  @override
  Widget build(BuildContext context) => Material(
    color: D.panou,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(9),
      side: BorderSide(color: D.navy, width: 1.5),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 9, 8, 9),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: D.text),
                  ),
                  if (sub.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(sub, style: stilMic, maxLines: 2, overflow: TextOverflow.ellipsis),
                  ],
                ],
              ),
            ),
            Icon(Icons.arrow_drop_down, color: D.textSecundar),
          ],
        ),
      ),
    ),
  );
}

class _Meniu<T> extends StatelessWidget {
  final T valoare;
  final List<T> valori;
  final String Function(T) text;
  final String Function(T) sub;
  final ValueChanged<T> laAlegere;
  const _Meniu({
    required this.valoare,
    required this.valori,
    required this.text,
    required this.sub,
    required this.laAlegere,
  });

  @override
  Widget build(BuildContext context) => PopupMenuButton<T>(
    tooltip: '',
    position: PopupMenuPosition.under,
    initialValue: valoare,
    onSelected: laAlegere,
    itemBuilder: (_) => [
      for (final v in valori)
        PopupMenuItem(
          value: v,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(text(v), style: const TextStyle(fontWeight: FontWeight.w600)),
              Text(sub(v), style: stilMic),
            ],
          ),
        ),
    ],
    child: IgnorePointer(
      child: _Alegere(text: text(valoare), sub: sub(valoare), onTap: () {}),
    ),
  );
}

/// „Exemplu Construct SRL”, „Exemplu Construct SRL și Alfa SRL”, „… și încă 2”.
String _numeParti(List<String> parti) => switch (parti) {
  [] => 'părțile mele',
  [final a] => numeFrumos(a),
  [final a, final b] => '${numeFrumos(a)} și ${numeFrumos(b)}',
  [final a, ...] => '${numeFrumos(a)} și încă ${parti.length - 1}',
};

/// Bifarea părților dintre cele din dosarele filtrate.
class _AlegeParti extends StatefulWidget {
  final List<(String, int)> parti;
  final List<String> alese;
  const _AlegeParti({required this.parti, required this.alese});

  @override
  State<_AlegeParti> createState() => _AlegePartiState();
}

class _AlegePartiState extends State<_AlegeParti> {
  String _t = '';

  /// Cheie (fără diacritice/semne) → numele de afișat.
  late final Map<String, String> _bifate = {
    for (final p in widget.alese) ClientService.numeParte(p): p,
  };

  void _comuta(String nume) => setState(() {
    final k = ClientService.numeParte(nume);
    if (_bifate.remove(k) == null) _bifate[k] = nume;
  });

  @override
  Widget build(BuildContext context) {
    final t = ClientService.numeParte(_t);
    // Cele bifate sus, apoi restul în ordinea numărului de dosare.
    final lista = [
      for (final p in widget.parti)
        if (_bifate.containsKey(ClientService.numeParte(p.$1))) p,
      for (final p in widget.parti)
        if (!_bifate.containsKey(ClientService.numeParte(p.$1)) &&
            (t.isEmpty || ClientService.numeParte(p.$1).contains(t)))
          p,
    ];
    // „Bifează toate” ia doar părțile găsite de căutare (sau toate, fără căutare).
    final gasite = [
      for (final p in widget.parti)
        if (t.isEmpty || ClientService.numeParte(p.$1).contains(t)) p.$1,
    ];
    final toateBifate = gasite.every((n) => _bifate.containsKey(ClientService.numeParte(n)));
    return AlertDialog(
      backgroundColor: D.panou,
      titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 6),
      title: Row(
        children: [
          Text('Alege părțile', style: stilTitlu),
          const Spacer(),
          if (_bifate.isNotEmpty) Eticheta('${_bifate.length} bifate', tip: TipEticheta.albastru),
        ],
      ),
      content: SizedBox(
        width: 600,
        height: 500,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${widget.parti.length} părți în dosarele care trec de filtrele alese. '
              'Fără nicio bifă se folosesc părțile mele.',
              style: stilMic,
            ),
            const SizedBox(height: 10),
            TextField(
              autofocus: true,
              decoration: const InputDecoration(
                isDense: true,
                prefixIcon: Icon(Icons.search, size: 20),
                hintText: 'Caută după nume',
                border: OutlineInputBorder(),
              ),
              onChanged: (v) => setState(() => _t = v),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: lista.isEmpty
                  ? Center(child: Text('Nicio parte cu acest nume.', style: stilSub))
                  : ListView.builder(
                      itemCount: math.min(lista.length, 300),
                      itemBuilder: (context, i) {
                        final (nume, n) = lista[i];
                        final bifat = _bifate.containsKey(ClientService.numeParte(nume));
                        return Material(
                          color: bifat ? D.soft : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => _comuta(nume),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              child: Row(
                                children: [
                                  Checkbox(value: bifat, onChanged: (_) => _comuta(nume)),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: TextTaiat(
                                      numeFrumos(nume),
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: D.text,
                                        fontWeight: bifat ? FontWeight.w600 : FontWeight.w400,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Text('$n ${n == 1 ? 'dosar' : 'dosare'}', style: stilMic),
                                  const SizedBox(width: 8),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        if (gasite.isNotEmpty)
          OutlinedButton(
            onPressed: toateBifate
                ? null
                : () => setState(() {
                    for (final n in gasite) {
                      _bifate.putIfAbsent(ClientService.numeParte(n), () => n);
                    }
                  }),
            child: Text('Bifează toate (${gasite.length})'),
          ),
        if (_bifate.isNotEmpty)
          TextButton(onPressed: () => setState(_bifate.clear), child: const Text('Debifează tot')),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Renunță')),
        FilledButton(
          onPressed: () => Navigator.pop(context, _bifate.values.toList()),
          child: const Text('Aplică'),
        ),
      ],
    );
  }
}

/// Cifrele mari de sus.
class _Cifre extends StatelessWidget {
  final RezultatStatistica r;
  final bool titluParte;

  /// Clic pe un card: dosarele lui (categoria cardului; null = toate).
  final void Function(String? categorie) laClic;
  const _Cifre({required this.r, required this.titluParte, required this.laClic});

  @override
  Widget build(BuildContext context) {
    final t = r.total;
    final m = r.config.masuraEfectiva;
    final tile = <(String, String, String, Color?, String?)>[
      (
        m == Masura.termene
            ? 'Termene'
            : titluParte
            ? (r.config.parti.length > 1 ? 'Dosare cu părțile alese' : 'Dosare cu această parte')
            : 'Dosare',
        '${t.total}',
        r.config.ani.isEmpty ? 'după filtrele alese' : 'în ${etichetaAni(r.config.ani)}',
        null,
        null,
      ),
    ];
    switch (m) {
      case Masura.rezultat:
        final cu = t.cuRezultat;
        tile.add((
          'Cu hotărâre',
          '${cu + t.n(catNeclar)}',
          '${t.n(catInCurs)} încă în curs',
          null,
          null,
        ));
        for (final c in [catFavorabil, catPartial, catNefavorabil]) {
          tile.add((
            c == catPartial ? 'Parțial favorabile' : '${c}e',
            '${t.n(c)}',
            cu == 0 ? '' : '${_procent(t.n(c) * 100 / cu)} din cele cu hotărâre',
            culoareCategorie(c),
            c,
          ));
        }
      case Masura.durata:
        tile.add((
          'Durata medie',
          t.medieZile == null ? '—' : _durata(t.medieZile!),
          'de la înregistrare',
          null,
          null,
        ));
        for (final c in r.categorii.take(3)) {
          tile.add((
            c,
            '${t.n(c)}',
            t.total == 0 ? '' : _procent(t.n(c) * 100 / t.total),
            culoareCategorie(c),
            c,
          ));
        }
      case Masura.dosare:
        tile.add((
          'Rânduri',
          '${r.randuri.length}',
          r.config.impartireEfectiva.eticheta.toLowerCase(),
          null,
          null,
        ));
        if (r.randuri.isNotEmpty) {
          final x = r.randuri.first;
          tile.add(('Cele mai multe', '${x.total}', x.eticheta, null, null));
        }
      case Masura.solutii:
        for (final c in [catAdmite, catAdmiteInParte, catRespinge]) {
          tile.add((
            c,
            '${t.n(c)}',
            t.total == 0 ? '' : _procent(t.n(c) * 100 / t.total),
            culoareCategorie(c),
            c,
          ));
        }
        final alte = [
          for (final c in r.categorii)
            if (![catAdmite, catAdmiteInParte, catRespinge, catInCurs].contains(c) && t.n(c) > 0) c,
        ];
        final nAlte = alte.fold(0, (a, c) => a + t.n(c));
        tile.add((
          'Alte soluții',
          '$nAlte',
          alte.isEmpty ? '0%' : alte.map((c) => c.split(' ').first).join(' · '),
          culoareCategorie(catAlte),
          alte.length == 1 ? alte.first : null,
        ));
      default:
        for (final c in r.categorii.take(4)) {
          tile.add((
            c,
            '${t.n(c)}',
            t.total == 0 ? '' : _procent(t.n(c) * 100 / t.total),
            culoareCategorie(c),
            c,
          ));
        }
    }
    return Row(
      children: [
        for (final (i, (titlu, valoare, sub, culoare, categorie)) in tile.indexed) ...[
          if (i > 0) const SizedBox(width: 14),
          Expanded(
            child: Panou(
              padding: EdgeInsets.zero,
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: titlu == 'Rânduri' || titlu == 'Durata medie'
                      ? null
                      : () => laClic(categorie),
                  hoverColor: D.hover,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(titlu, style: TextStyle(fontSize: 13, color: D.textSecundar)),
                        const SizedBox(height: 4),
                        Text(
                          valoare,
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            color: culoare == null || culoare == _gri ? D.text : culoare,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          sub.isEmpty ? ' ' : sub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12.5, color: D.textSecundar),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Categoria evidențiată: cea de sub mouse sau cea aleasă cu clic.
class _Evidentiere extends ChangeNotifier {
  String? _hover;
  String? _fixat;

  String? get activ => _hover ?? _fixat;
  String? get fixat => _fixat;

  /// Cât de stinse sunt celelalte categorii când una e evidențiată.
  double opacitate(String c) => activ == null || activ == c ? 1 : 0.18;

  void hover(String? c) {
    if (_hover == c) return;
    _hover = c;
    notifyListeners();
  }

  /// Clic pe o categorie (legendă, antet): lista dosarelor ei.
  void Function(String categorie)? deschide;

  void comuta(String c) {
    _fixat = _fixat == c ? null : c;
    notifyListeners();
  }

  void sterge() {
    if (_hover == null && _fixat == null) return;
    _hover = null;
    _fixat = null;
    notifyListeners();
  }
}

/// Zona unei categorii: mouse-ul o evidențiază, clicul o fixează.
class _ZonaCategorie extends StatelessWidget {
  final _Evidentiere ev;
  final String categorie;
  final Widget child;

  /// Fals la segmentele barelor: clicul deschide dosarele rândului, doar
  /// din categoria de sub mouse.
  final bool clic;
  const _ZonaCategorie({
    required this.ev,
    required this.categorie,
    required this.child,
    this.clic = true,
  });

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: SystemMouseCursors.click,
    onEnter: (_) => ev.hover(categorie),
    onExit: (_) => ev.hover(null),
    child: clic
        ? GestureDetector(
            onTap: () => ev.deschide != null ? ev.deschide!(categorie) : ev.comuta(categorie),
            child: child,
          )
        : child,
  );
}

/// Ce intră într-o categorie (pentru banda de sub titlul graficului).
String? ceCuprinde(String c) => switch (c) {
  catAdmite => 'cererea admisă în întregime',
  catAdmiteInParte => 'admisă în parte (parțial)',
  catRespinge => 'respinsă, inclusiv nefondată, neîntemeiată sau inadmisibilă',
  catInCurs => 'încă fără hotărâre',
  catFavorabil => 'câștigat de partea aleasă',
  catPartial => 'câștigat în parte',
  catNefavorabil => 'pierdut de partea aleasă',
  catNeclar => 'soluția nu arată clar cine a câștigat',
  catAmanari => 'termene amânate',
  catHotarari => 'termene la care s-a dat hotărârea',
  catViitoare => 'termene care urmează',
  _ => null,
};

class _Legenda extends StatelessWidget {
  final List<String> categorii;
  final RandStatistica total;
  final _Evidentiere ev;
  const _Legenda(this.categorii, {required this.total, required this.ev});

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final c in categorii)
        _ZonaCategorie(
          ev: ev,
          categorie: c,
          child: Opacity(
            opacity: ev.activ == null || ev.activ == c ? 1 : 0.45,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: ev.activ == c ? culoareCategorie(c).withValues(alpha: 0.12) : D.panou,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: ev.activ == c ? culoareCategorie(c) : D.linieFina,
                  width: ev.fixat == c ? 1.6 : 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: culoareCategorie(c),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    c,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: ev.activ == c ? D.text : D.textMediu,
                      fontWeight: ev.activ == c ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${total.n(c)}',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: D.text),
                  ),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}

/// Categoria evidențiată, pe un rând (aceeași înălțime ca explicația, ca
/// graficul să nu sară sub mouse): câte, cât la sută și ce cuprinde.
class _LinieCategorie extends StatelessWidget {
  final RezultatStatistica r;
  final _Evidentiere ev;
  const _LinieCategorie({required this.r, required this.ev});

  @override
  Widget build(BuildContext context) {
    final c = ev.activ!;
    final t = r.total;
    final n = t.n(c);
    final culoare = culoareCategorie(c);
    final ce = ceCuprinde(c);
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: culoare, borderRadius: BorderRadius.circular(3)),
        ),
        const SizedBox(width: 7),
        Flexible(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: c,
                  style: TextStyle(fontWeight: FontWeight.w700, color: D.text),
                ),
                TextSpan(
                  text:
                      '  $n ${r.unitate}'
                      '${t.total == 0 ? '' : ' · ${_procent(n * 100 / t.total)} din ${t.total}'}',
                  style: TextStyle(fontWeight: FontWeight.w600, color: culoare),
                ),
                if (ce != null) TextSpan(text: '  ·  $ce'),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, color: D.textSecundar),
          ),
        ),
        if (ev.fixat == c) ...[
          const SizedBox(width: 6),
          InkWell(
            onTap: () => ev.comuta(c),
            borderRadius: BorderRadius.circular(10),
            child: Tooltip(
              message: 'Fără evidențiere',
              child: Icon(Icons.close, size: 16, color: D.textSecundar),
            ),
          ),
        ],
      ],
    );
  }
}

/// Graficul: bare cu procente pe fiecare rând sau plăcinte.
class _Grafic extends StatelessWidget {
  final RezultatStatistica r;
  final _Evidentiere ev;
  final String titlu;
  final bool placinta;
  final ValueChanged<bool> laComutare;
  final ValueChanged<RandStatistica> laRand;
  const _Grafic({
    required this.r,
    required this.ev,
    required this.titlu,
    required this.placinta,
    required this.laComutare,
    required this.laRand,
  });

  bool get _doarNumar => r.config.masuraEfectiva == Masura.dosare;

  /// „Ponderea fiecărei soluții, în total și pe fiecare instanță”.
  String get _explicatie {
    final i = r.config.impartireEfectiva;
    final rand = switch (i) {
      Impartire.instanta => 'instanță',
      Impartire.complet => 'complet',
      Impartire.materie => 'materie',
      Impartire.obiect => 'obiect',
      Impartire.stadiu => 'stadiu',
      Impartire.calitate => 'calitate',
      Impartire.anDosar => 'an',
      Impartire.luna => 'lună',
      Impartire.nimic => '',
    };
    if (_doarNumar) {
      return rand.isEmpty ? 'Numărul de dosare' : 'Câte dosare are fiecare $rand, din total';
    }
    final ce = switch (r.config.masuraEfectiva) {
      Masura.rezultat => 'fiecărui rezultat',
      Masura.solutii => 'fiecărei soluții',
      Masura.termene => 'fiecărui fel de termen',
      Masura.durata => 'fiecărei durate',
      Masura.dosare => '',
    };
    if (rand.isEmpty) return 'Ponderea $ce';
    return placinta
        ? 'Ponderea $ce, în total și pe fiecare $rand'
        : 'Ponderea $ce pe fiecare $rand';
  }

  @override
  Widget build(BuildContext context) {
    final categorii = [
      for (final c in r.categorii)
        if (r.total.n(c) > 0) c,
    ];
    return ListenableBuilder(
      listenable: ev,
      builder: (context, _) => Panou(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        titlu,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: D.text,
                        ),
                      ),
                      const SizedBox(height: 3),
                      SizedBox(
                        height: 20,
                        child: ev.activ == null || _doarNumar
                            ? Align(
                                alignment: Alignment.centerLeft,
                                child: Text(_explicatie, style: stilMic),
                              )
                            : _LinieCategorie(r: r, ev: ev),
                      ),
                    ],
                  ),
                ),
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  style: _stilSegmente,
                  segments: const [
                    ButtonSegment(
                      value: false,
                      icon: Icon(Icons.bar_chart, size: 18),
                      label: Text('Bare'),
                    ),
                    ButtonSegment(
                      value: true,
                      icon: Icon(Icons.pie_chart_outline, size: 18),
                      label: Text('Cerc'),
                    ),
                  ],
                  selected: {placinta},
                  onSelectionChanged: (s) => laComutare(s.first),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (placinta) _placinte(categorii) else _bare(categorii),
            if (r.config.masuraEfectiva == Masura.rezultat) ...[
              const SizedBox(height: 10),
              Text(
                'Favorabil = din perspectiva părții alese: reclamant (apelant, recurent…) și '
                'cererea admisă, sau pârât (intimat…) și cererea respinsă.',
                style: stilMic,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _bare(List<String> categorii) {
    final randuri = randuriDeAratat(r.randuri, cate: 10);
    final maxim = randuri.fold(1, (a, x) => math.max(a, x.total));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!_doarNumar) ...[
          _Legenda(categorii, total: r.total, ev: ev),
          const SizedBox(height: 12),
        ],
        for (final x in randuri)
          InkWell(
            onTap: () => laRand(x),
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  SizedBox(
                    width: 190,
                    child: Text(
                      x.eticheta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13.5, color: D.text),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _doarNumar
                        ? Row(
                            children: [
                              Expanded(
                                flex: x.total,
                                child: Container(
                                  height: 22,
                                  decoration: BoxDecoration(
                                    color: culoareCategorie(catDosare),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                ),
                              ),
                              if (maxim > x.total) Spacer(flex: maxim - x.total),
                            ],
                          )
                        : _BaraSegmente(
                            [for (final c in r.categorii) (c, x.n(c))],
                            unitate: r.unitate,
                            ev: ev,
                          ),
                  ),
                  SizedBox(
                    width: 44,
                    child: Text(
                      // Cu o categorie evidențiată: câte sunt din ea, pe rând.
                      ev.activ == null || _doarNumar ? '${x.total}' : '${x.n(ev.activ!)}',
                      textAlign: TextAlign.right,
                      style: ev.activ == null || _doarNumar
                          ? TextStyle(fontSize: 13, color: D.textSecundar)
                          : TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: culoareCategorie(ev.activ!),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _placinte(List<String> categorii) {
    if (_doarNumar) {
      final randuri = randuriDeAratat(r.randuri, cate: 7);
      final felii = [for (final (i, x) in randuri.indexed) (x.total, _paleta[i % _paleta.length])];
      return Row(
        children: [
          _Placinta(felii, marime: 230, grosime: 34, sus: '${r.total.total}', jos: r.unitate),
          const SizedBox(width: 26),
          Expanded(
            child: Column(
              children: [
                for (final (i, x) in randuri.indexed)
                  _RandLegenda(
                    culoare: _paleta[i % _paleta.length],
                    text: x.eticheta,
                    n: x.total,
                    procent: x.total * 100 / r.total.total,
                    onTap: () => laRand(x),
                  ),
              ],
            ),
          ),
        ],
      );
    }
    final t = r.total;
    final rezultat = r.config.masuraEfectiva == Masura.rezultat;
    final a = ev.activ;
    final (sus, jos) = a != null && t.total > 0
        ? (_procent(t.n(a) * 100 / t.total), a.toLowerCase())
        : rezultat && t.procentFavorabil != null
        ? (_procent(t.procentFavorabil!), 'favorabil din hotărâri')
        : r.config.masuraEfectiva == Masura.durata && t.medieZile != null
        ? (_durata(t.medieZile!), 'în medie')
        : ('${t.total}', r.unitate);
    final mici = randuriDeAratat(r.randuri, cate: 8);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _Placinta(
              [
                for (final c in r.categorii)
                  (t.n(c), culoareCategorie(c).withValues(alpha: ev.opacitate(c))),
              ],
              marime: 230,
              grosime: 34,
              sus: sus,
              jos: jos,
            ),
            const SizedBox(width: 26),
            Expanded(
              child: Column(
                children: [
                  for (final c in categorii)
                    _ZonaCategorie(
                      ev: ev,
                      categorie: c,
                      child: _RandLegenda(
                        culoare: culoareCategorie(c),
                        text: c,
                        n: t.n(c),
                        procent: t.n(c) * 100 / t.total,
                        activ: ev.activ == c,
                        stins: ev.activ != null && ev.activ != c,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        if (r.randuri.length > 1) ...[
          const SizedBox(height: 16),
          // Fără LayoutBuilder: graficul stă într-un IntrinsicHeight, iar
          // LayoutBuilder nu-și poate raporta înălțimea, deci rândul tăia cercurile mici.
          Builder(
            builder: (context) {
              const latime = 158.0;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final x in mici)
                    SizedBox(
                      width: latime,
                      child: Material(
                        color: D.panou,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: D.linieFina),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => laRand(x),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(6, 10, 6, 10),
                            child: Column(
                              children: [
                                _Placinta(
                                  [
                                    for (final c in r.categorii)
                                      (
                                        x.n(c),
                                        culoareCategorie(c).withValues(alpha: ev.opacitate(c)),
                                      ),
                                  ],
                                  marime: 84,
                                  grosime: 13,
                                  sus: a != null
                                      ? (x.total == 0 ? '—' : _procent(x.n(a) * 100 / x.total))
                                      : rezultat
                                      ? (x.procentFavorabil == null
                                            ? '—'
                                            : _procent(x.procentFavorabil!))
                                      : '${x.total}',
                                  jos: a != null
                                      ? ''
                                      : rezultat
                                      ? 'fav.'
                                      : '',
                                  mic: true,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  x.eticheta,
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12.5, color: D.text),
                                ),
                                Text(
                                  '${x.total} ${r.unitate}',
                                  style: TextStyle(fontSize: 12, color: D.textSecundar),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ],
    );
  }
}

class _RandLegenda extends StatelessWidget {
  final Color culoare;
  final String text;
  final int n;
  final double procent;
  final VoidCallback? onTap;
  final bool activ;
  final bool stins;
  const _RandLegenda({
    required this.culoare,
    required this.text,
    required this.n,
    required this.procent,
    this.onTap,
    this.activ = false,
    this.stins = false,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.fromLTRB(8, 7, 4, 7),
      foregroundDecoration: stins ? BoxDecoration(color: D.panou.withValues(alpha: 0.55)) : null,
      decoration: BoxDecoration(
        color: activ ? culoare.withValues(alpha: 0.12) : null,
        border: Border(
          left: BorderSide(color: activ ? culoare : Colors.transparent, width: 3),
          bottom: BorderSide(color: D.linieFina),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: culoare, shape: BoxShape.circle),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                color: D.text,
                fontWeight: activ ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
          Text(
            '$n',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: D.text),
          ),
          SizedBox(
            width: 48,
            child: Text(
              _procent(procent),
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 13, color: D.textSecundar),
            ),
          ),
        ],
      ),
    ),
  );
}

class _BaraSegmente extends StatelessWidget {
  final List<(String, int)> segmente;
  final String unitate;
  final _Evidentiere ev;
  const _BaraSegmente(this.segmente, {required this.unitate, required this.ev});

  @override
  Widget build(BuildContext context) {
    final total = segmente.fold(0, (a, s) => a + s.$2);
    final vizibile = [
      for (final s in segmente)
        if (s.$2 > 0) s,
    ];
    if (total == 0) return const SizedBox(height: 22);
    return ClipRRect(
      borderRadius: BorderRadius.circular(5),
      child: SizedBox(
        height: 22,
        child: Row(
          children: [
            for (final (i, (c, n)) in vizibile.indexed) ...[
              if (i > 0) Container(width: 2, color: D.panou),
              Expanded(
                flex: n,
                child: _ZonaCategorie(
                  ev: ev,
                  categorie: c,
                  clic: false,
                  child: Tooltip(
                    message: '$c: $n $unitate (${_procent(n * 100 / total)})',
                    child: Container(
                      color: culoareCategorie(c).withValues(alpha: ev.opacitate(c)),
                      alignment: Alignment.center,
                      child: n * 100 / total >= 11 || ev.activ == c
                          ? FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                _procent(n * 100 / total),
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: ev.opacitate(c) < 1
                                      ? Colors.transparent
                                      : c == catInCurs || c == catViitoare || c == catSub6Luni
                                      ? D.textMediu
                                      : Colors.white,
                                ),
                              ),
                            )
                          : null,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// O plăcintă (inel), cu felii despărțite și text în mijloc.
class _Placinta extends StatelessWidget {
  final List<(int, Color)> felii;
  final double marime;
  final double grosime;
  final String sus;
  final String jos;
  final bool mic;
  const _Placinta(
    this.felii, {
    required this.marime,
    required this.grosime,
    required this.sus,
    required this.jos,
    this.mic = false,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: marime,
    height: marime,
    child: CustomPaint(
      painter: _PictorPlacinta(felii, grosime, D.hover, D.panou),
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(grosime + 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                child: Text(
                  sus,
                  style: TextStyle(
                    fontSize: mic ? 17 : 30,
                    fontWeight: FontWeight.w700,
                    color: D.text,
                  ),
                ),
              ),
              if (jos.isNotEmpty)
                Text(
                  jos,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: mic ? 9.5 : 12.5, color: D.textSecundar),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _PictorPlacinta extends CustomPainter {
  final List<(int, Color)> felii;
  final double grosime;
  final Color gol;
  final Color fundal;
  _PictorPlacinta(this.felii, this.grosime, this.gol, this.fundal);

  @override
  void paint(Canvas canvas, Size size) {
    final total = felii.fold(0, (a, f) => a + f.$1);
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: (size.shortestSide - grosime) / 2,
    );
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = grosime;
    if (total == 0) {
      canvas.drawArc(rect, 0, 2 * math.pi, false, p..color = gol);
      return;
    }
    final vizibile = [
      for (final f in felii)
        if (f.$1 > 0) f,
    ];
    // O despărțitură de ~2 px între felii.
    final pauza = vizibile.length > 1 ? 2 / rect.width * 2 : 0.0;
    var unghi = -math.pi / 2;
    for (final (n, c) in vizibile) {
      final arc = 2 * math.pi * n / total;
      canvas.drawArc(rect, unghi + pauza / 2, math.max(0.001, arc - pauza), false, p..color = c);
      unghi += arc;
    }
  }

  @override
  bool shouldRepaint(_PictorPlacinta v) =>
      v.felii.length != felii.length ||
      v.grosime != grosime ||
      v.gol != gol ||
      [for (var i = 0; i < felii.length; i++) felii[i] != v.felii[i]].any((x) => x);
}

/// Tabelul „În cifre”; clic pe un rând arată dosarele.
class _TabelCifre extends StatelessWidget {
  final RezultatStatistica r;
  final _Evidentiere ev;
  final ValueChanged<RandStatistica> laRand;
  const _TabelCifre({required this.r, required this.ev, required this.laRand});

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: ev, builder: (context, _) => _construieste(context));

  Widget _construieste(BuildContext context) {
    final m = r.config.masuraEfectiva;
    final categorii = [
      for (final c in r.categorii)
        if (r.total.n(c) > 0 || m == Masura.rezultat && c != catNeclar) c,
    ];
    String scurt(String c) => switch (c) {
      catFavorabil => 'Fav.',
      catPartial => 'Parț.',
      catNefavorabil => 'Nefav.',
      catNeclar => 'Neclar',
      catAdmiteInParte => 'Adm. parț.',
      catAlteTermene => 'Alte',
      catAlte => 'Alte',
      catAmanari => 'Amânări',
      catHotarari => 'Hotărâri',
      catViitoare => 'Viitoare',
      catAdmite => 'Admite',
      catRespinge => 'Respinge',
      catInCurs => 'În curs',
      _ when c.length > 11 => c.split(' ').first,
      _ => c,
    };
    // Cu multe coloane, antetul folosește abrevieri (numele întreg apare la
    // trecerea cu mouse-ul), ca să nu se micșoreze până devine ilizibil.
    final multe = categorii.length == 5;
    String abreviat(String c) {
      final x = scurt(c);
      if (!multe) return x;
      return switch (c) {
        catAdmite => 'Adm.',
        catAdmiteInParte => 'Parț.',
        catRespinge => 'Resp.',
        catInCurs => 'Curs',
        catAlte => 'Alte',
        _ when x.length > 6 => '${x.substring(0, 4)}.',
        _ => x,
      };
    }

    final extra = switch (m) {
      Masura.rezultat => '% fav.',
      Masura.durata => 'Medie',
      _ => null,
    };
    String? valoareExtra(RandStatistica x) => switch (m) {
      Masura.rezultat => x.procentFavorabil == null ? '—' : _procent(x.procentFavorabil!),
      Masura.durata => x.medieZile == null ? '—' : _durata(x.medieZile!),
      _ => null,
    };
    final coloane = [
      r.config.impartireEfectiva == Impartire.nimic ? '' : r.config.impartireEfectiva.eticheta,
      r.unitate == 'termene' ? 'Termene' : 'Dosare',
      if (m != Masura.dosare) ...categorii.map(abreviat),
      ?extra,
    ];
    final complete = [coloane[0], coloane[1], if (m != Masura.dosare) ...categorii, ?extra];
    final randuri = [...r.randuri, r.total];
    TextStyle stil(bool total, {bool verde = false}) => TextStyle(
      fontSize: 13.5,
      fontWeight: total || verde ? FontWeight.w700 : FontWeight.w400,
      color: verde ? D.verde : D.text,
    );
    return Panou(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'În cifre',
            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: D.text),
          ),
          const SizedBox(height: 3),
          Text('Clic pe un rând arată dosarele', style: stilMic),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final (i, c) in coloane.indexed)
                Expanded(
                  flex: i == 0 ? 3 : 1,
                  child: _celula(
                    i,
                    complete[i],
                    Padding(
                      padding: EdgeInsets.fromLTRB(i == 0 ? 0 : 6, 8, 4, 8),
                      // Un singur rând; dacă nu încape, se micșorează, nu se rupe.
                      child: Align(
                        alignment: i == 0 ? Alignment.centerLeft : Alignment.centerRight,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: i == 0 ? Alignment.centerLeft : Alignment.centerRight,
                          child: Tooltip(
                            message: complete[i],
                            child: Text(
                              c.toUpperCase(),
                              maxLines: 1,
                              softWrap: false,
                              style: stilAntetTabel.copyWith(
                                letterSpacing: 0.3,
                                color: ev.activ == complete[i]
                                    ? culoareCategorie(complete[i])
                                    : null,
                                fontWeight: ev.activ == complete[i] ? FontWeight.w800 : null,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          Divider(height: 1, color: D.linie),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  for (final x in randuri)
                    InkWell(
                      onTap: () => laRand(x),
                      hoverColor: D.hover,
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(
                          border: Border(bottom: BorderSide(color: D.linieFina)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: Text(
                                x.eticheta,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: stil(identical(x, r.total)),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                '${x.total}',
                                textAlign: TextAlign.right,
                                style: stil(identical(x, r.total)),
                              ),
                            ),
                            if (m != Masura.dosare)
                              for (final c in categorii)
                                Expanded(
                                  child: _celula(
                                    -1,
                                    c,
                                    Padding(
                                      padding: const EdgeInsets.only(right: 4),
                                      child: Text(
                                        '${x.n(c)}',
                                        textAlign: TextAlign.right,
                                        style: ev.activ == c
                                            ? stil(true).copyWith(color: culoareCategorie(c))
                                            : stil(identical(x, r.total)),
                                      ),
                                    ),
                                  ),
                                ),
                            if (extra != null)
                              Expanded(
                                child: Text(
                                  valoareExtra(x)!,
                                  textAlign: TextAlign.right,
                                  style: stil(identical(x, r.total), verde: m == Masura.rezultat),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// O celulă dintr-o coloană de categorie: nuanțată când e evidențiată;
  /// în antet, mouse-ul și clicul aleg categoria.
  Widget _celula(int i, String categorie, Widget copil) {
    if (!r.categorii.contains(categorie)) return copil;
    final activ = ev.activ == categorie;
    final c = Container(
      color: activ ? culoareCategorie(categorie).withValues(alpha: 0.10) : Colors.transparent,
      child: copil,
    );
    // În rânduri, mouse-ul evidențiază coloana; clicul e al rândului (dosarele
    // rândului din categoria de sub mouse).
    return i < 0
        ? MouseRegion(onEnter: (_) => ev.hover(categorie), onExit: (_) => ev.hover(null), child: c)
        : _ZonaCategorie(ev: ev, categorie: categorie, child: c);
  }
}

/// Fereastra cu dosarele unui rând din statistică: sumar pe categorii și
/// tabel cu detalii (părți, instanță, stadiu, ce s-a numărat, ultima hotărâre).
class _DosareDinRand extends StatefulWidget {
  final RandStatistica rand;
  final String titlu;
  final String? categorie;
  final bool cuParte;
  final ValueChanged<Dosar> laDosar;
  const _DosareDinRand({
    required this.rand,
    required this.titlu,
    this.categorie,
    required this.cuParte,
    required this.laDosar,
  });

  @override
  State<_DosareDinRand> createState() => _DosareDinRandState();
}

class _DosareDinRandState extends State<_DosareDinRand> {
  late String? _categorie = widget.rand.n(widget.categorie ?? '') > 0 ? widget.categorie : null;

  @override
  Widget build(BuildContext context) {
    final r = widget.rand;
    final categorii = [
      for (final e in r.numar.entries)
        if (e.value > 0) e.key,
    ]..sort((a, b) => r.n(b).compareTo(r.n(a)));
    int scor(DosarSalvat s) => (r.peDosar[s] ?? const {}).values.fold(0, (a, b) => a + b);
    final dosare =
        [
          for (final s in r.dosare)
            if (_categorie == null || (r.peDosar[s]?[_categorie] ?? 0) > 0) s,
        ]..sort((a, b) {
          final x = scor(b).compareTo(scor(a));
          return x != 0 ? x : a.dosar.numar.compareTo(b.dosar.numar);
        });

    Widget filtru(String? c, String text, int n) {
      final ales = _categorie == c;
      return InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => setState(() => _categorie = c),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: ales ? D.soft : D.panou,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: ales ? D.navy : D.linie),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (c != null) ...[
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(color: culoareCategorie(c), shape: BoxShape.circle),
                ),
                const SizedBox(width: 7),
              ],
              Text(
                text,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: ales ? FontWeight.w600 : FontWeight.w500,
                  color: ales ? D.navy : D.textMediu,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '$n',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: D.text),
              ),
            ],
          ),
        ),
      );
    }

    return Dialog(
      backgroundColor: D.panou,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(32),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120, maxHeight: 720),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(26, 22, 14, 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.titlu,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: stilMic,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${r.eticheta} · ${r.dosare.length} '
                          '${r.dosare.length == 1 ? 'dosar' : 'dosare'}',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: D.text,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Închide',
                    icon: Icon(Icons.close, color: D.textSecundar),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(26, 8, 26, 16),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  filtru(null, 'Toate', r.dosare.length),
                  for (final c in categorii) filtru(c, c, r.n(c)),
                ],
              ),
            ),
            Divider(height: 1, color: D.linie),
            Flexible(
              child: SingleChildScrollView(
                child: Tabel(
                  coloane: [
                    'Dosar',
                    widget.cuParte ? 'Partea · calitatea' : 'Părți',
                    'Instanța',
                    'Stadiu',
                    'Numărat',
                    'Ultima hotărâre',
                  ],
                  flex: const [19, 22, 19, 9, 15, 18],
                  onRand: (i) => widget.laDosar(dosare[i].dosar),
                  randuri: [
                    for (final s in dosare)
                      () {
                        final d = s.dosar;
                        final p = r.parti[s];
                        final (p1, p2) = partiDouaRanduri(d);
                        final h = ultimaHotarare(d);
                        final m = r.peDosar[s] ?? const <String, int>{};
                        return <Widget>[
                          DouaRanduri(Text(d.numar, style: stilNumar), d.obiect),
                          widget.cuParte && p != null
                              ? DouaRanduri(
                                  textRand(p.nume),
                                  p.calitate.trim().isEmpty ? null : p.calitate.trim(),
                                )
                              : DouaRanduri(textRand(p1), p2),
                          DouaRanduri(textRand(d.instanta), d.sectie),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: etichetaStadiu(d.stadiuProcesual),
                          ),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              for (final e in m.entries)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: culoareCategorie(e.key),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      e.value == 1 ? e.key : '${e.key} ×${e.value}',
                                      style: TextStyle(fontSize: 12.5, color: D.textMediu),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                          h == null
                              ? DouaRanduri(textRand('În curs'), 'fără hotărâre')
                              : DouaRanduri(
                                  textRand(
                                    h.solutie.trim().isEmpty ? 'Hotărâre' : h.solutie.trim(),
                                    ingrosat: true,
                                  ),
                                  [
                                    dataScurta(h.dataPronuntare ?? h.data),
                                    if (h.solutieSumar.trim().isNotEmpty) h.solutieSumar.trim(),
                                  ].join(' · '),
                                ),
                        ];
                      }(),
                  ],
                ),
              ),
            ),
            Divider(height: 1, color: D.linie),
            Padding(
              padding: const EdgeInsets.fromLTRB(26, 12, 26, 14),
              child: Text(
                'Clic pe un dosar îl deschide. Ordonate după câte au fost numărate.',
                style: stilMic,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
