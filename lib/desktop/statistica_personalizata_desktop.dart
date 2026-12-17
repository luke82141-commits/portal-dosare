import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/dosar_model.dart';
import '../services/biblioteca_service.dart';
import '../services/client_service.dart';
import '../services/excel_service.dart' show Foaie, xlsx;
import '../services/statistica_personalizata.dart';
import '../services/statistici_salvate_service.dart';
import '../web/descarca.dart';
import 'filtre_urmarite.dart';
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
  _ => const Color(0xFF2A78D6),
};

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
  bool _placinta = false;

  @override
  void initState() {
    super.initState();
    StatisticiSalvateService.instance.incarca();
  }

  void _seteaza(Configurare c) => setState(() => _c = c);

  Future<void> _alegeParte(List<(String, int)> parti) async {
    final ales = await showDialog<String>(
      context: context,
      builder: (_) => _AlegeParte(parti: parti),
    );
    if (ales != null) _seteaza(_c.copie(perspectiva: Perspectiva.parte, parte: ales));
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

  void _arataDosare(RandStatistica rand, String titlu) {
    final nav = NavigareDesktop.of(context);
    final dosare = rand.dosare.toList()..sort((a, b) => a.dosar.numar.compareTo(b.dosar.numar));
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('$titlu: ${rand.eticheta}'),
        content: SizedBox(
          width: 640,
          height: 460,
          child: ListView.separated(
            itemCount: dosare.length,
            separatorBuilder: (_, _) => Divider(height: 1, color: D.linieFina),
            itemBuilder: (context, i) {
              final d = dosare[i].dosar;
              return ListTile(
                dense: true,
                title: Text(d.numar, style: stilNumar),
                subtitle: Text(
                  [d.instanta, if (d.obiect.isNotEmpty) d.obiect].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.pop(context);
                  nav.deschideDosar(d);
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Închide')),
        ],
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
        final parti = _c.perspectiva == Perspectiva.parte
            ? partiDinDosare(toate)
            : const <(String, int)>[];
        final ani = {
          for (final s in toate) ...[
            ?s.dosar.data?.year,
            for (final t in s.dosar.sedinte) ?t.data?.year,
          ],
        }.toList()..sort((a, b) => b.compareTo(a));
        final cine = switch (_c.perspectiva) {
          Perspectiva.parteaMea => 'partea mea',
          Perspectiva.parte => _c.parte.isEmpty ? 'partea aleasă' : _c.parte,
          Perspectiva.toate => 'toate dosarele',
        };
        final titlu =
            '${r.config.masuraEfectiva.eticheta} · $cine'
            '${r.config.impartireEfectiva == Impartire.nimic ? '' : ', pe ${r.config.impartireEfectiva.eticheta.toLowerCase()}'}';
        final salvate = StatisticiSalvateService.instance.lista;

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
            _Cifre(r: r, titluParte: _c.cuParte),
            const SizedBox(height: 18),
            if (r.total.total == 0)
              Panou(
                child: PanouGol(
                  icon: Icons.query_stats,
                  titlu: _c.perspectiva == Perspectiva.parte && _c.parte.isEmpty
                      ? 'Alege partea'
                      : 'Nimic de numărat',
                  text: switch (_c.perspectiva) {
                    Perspectiva.parteaMea =>
                      'Marchează „partea mea” cu steaua din dosare sau schimbă filtrele.',
                    Perspectiva.parte when _c.parte.isEmpty =>
                      'Apasă pe „Alege partea” și caută numele ei.',
                    _ => 'Schimbă perioada sau filtrele.',
                  },
                ),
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
                        titlu: titlu,
                        placinta: _placinta,
                        laComutare: (p) => setState(() => _placinta = p),
                        laRand: (x) => _arataDosare(x, titlu),
                      ),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      flex: 9,
                      child: _TabelCifre(r: r, laRand: (x) => _arataDosare(x, titlu)),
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
                      for (final p in Perspectiva.values)
                        ButtonSegment(
                          value: p,
                          label: Text(
                            switch (p) {
                              Perspectiva.parteaMea => 'Partea mea',
                              Perspectiva.parte => 'O parte',
                              Perspectiva.toate => 'Toate',
                            },
                            maxLines: 1,
                            softWrap: false,
                          ),
                        ),
                    ],
                    selected: {_c.perspectiva},
                    onSelectionChanged: (s) => _seteaza(_c.copie(perspectiva: s.first)),
                  ),
                  const SizedBox(height: 10),
                  if (_c.perspectiva == Perspectiva.parte)
                    _Alegere(
                      text: _c.parte.isEmpty ? 'Alege partea' : _c.parte,
                      sub: _c.parte.isEmpty ? 'caută după nume' : descriereParte,
                      onTap: () => _alegeParte(parti),
                    )
                  else if (_c.perspectiva == Perspectiva.parteaMea)
                    Text(
                      descriereParte.isEmpty
                          ? 'Partea marcată cu steaua în fiecare dosar.'
                          : 'Partea marcată cu steaua · $descriereParte',
                      style: stilMic,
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
                      PopupMenuButton<int?>(
                        tooltip: 'Perioada',
                        position: PopupMenuPosition.under,
                        onSelected: (a) => _seteaza(_c.copie(an: () => a == 0 ? null : a)),
                        itemBuilder: (_) => [
                          const PopupMenuItem(value: 0, child: Text('Toți anii')),
                          for (final a in ani) PopupMenuItem(value: a, child: Text('Anul $a')),
                        ],
                        child: _Pastila(
                          _c.an == null ? 'Perioada: toți anii' : 'Perioada: anul ${_c.an}',
                          activ: _c.an != null,
                        ),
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

class _Pastila extends StatelessWidget {
  final String text;
  final bool activ;
  const _Pastila(this.text, {this.activ = false});

  @override
  Widget build(BuildContext context) => Container(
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
          text,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: activ ? D.navy : D.textMediu,
          ),
        ),
        const SizedBox(width: 4),
        Icon(Icons.arrow_drop_down, size: 20, color: activ ? D.navy : D.textSecundar),
      ],
    ),
  );
}

/// Un câmp ales (titlu + rând mic), cu chenar albastru, ca în machetă.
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

/// Căutarea unei părți dintre toate părțile din dosarele urmărite.
class _AlegeParte extends StatefulWidget {
  final List<(String, int)> parti;
  const _AlegeParte({required this.parti});

  @override
  State<_AlegeParte> createState() => _AlegeParteState();
}

class _AlegeParteState extends State<_AlegeParte> {
  String _t = '';

  @override
  Widget build(BuildContext context) {
    final t = ClientService.numeParte(_t);
    final lista = [
      for (final p in widget.parti)
        if (t.isEmpty || ClientService.numeParte(p.$1).contains(t)) p,
    ];
    return AlertDialog(
      title: const Text('Alege partea'),
      content: SizedBox(
        width: 560,
        height: 480,
        child: Column(
          children: [
            TextField(
              autofocus: true,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Caută după nume (ex. inspectoratul)',
              ),
              onChanged: (v) => setState(() => _t = v),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                itemCount: math.min(lista.length, 200),
                itemBuilder: (context, i) {
                  final (nume, n) = lista[i];
                  return ListTile(
                    dense: true,
                    title: Text(nume),
                    trailing: Text('$n ${n == 1 ? 'dosar' : 'dosare'}', style: stilMic),
                    onTap: () => Navigator.pop(context, nume),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Renunță'))],
    );
  }
}

/// Cifrele mari de sus.
class _Cifre extends StatelessWidget {
  final RezultatStatistica r;
  final bool titluParte;
  const _Cifre({required this.r, required this.titluParte});

  @override
  Widget build(BuildContext context) {
    final t = r.total;
    final m = r.config.masuraEfectiva;
    final tile = <(String, String, String, Color?)>[
      (
        m == Masura.termene
            ? 'Termene'
            : titluParte
            ? 'Dosare cu această parte'
            : 'Dosare',
        '${t.total}',
        r.config.an == null ? 'după filtrele alese' : 'în ${r.config.an}',
        null,
      ),
    ];
    switch (m) {
      case Masura.rezultat:
        final cu = t.cuRezultat;
        tile.add(('Cu hotărâre', '${cu + t.n(catNeclar)}', '${t.n(catInCurs)} încă în curs', null));
        for (final c in [catFavorabil, catPartial, catNefavorabil]) {
          tile.add((
            c == catPartial ? 'Parțial favorabile' : '${c}e',
            '${t.n(c)}',
            cu == 0 ? '' : '${_procent(t.n(c) * 100 / cu)} din cele cu hotărâre',
            culoareCategorie(c),
          ));
        }
      case Masura.durata:
        tile.add((
          'Durata medie',
          t.medieZile == null ? '—' : _durata(t.medieZile!),
          'de la înregistrare',
          null,
        ));
        for (final c in r.categorii.take(3)) {
          tile.add((
            c,
            '${t.n(c)}',
            t.total == 0 ? '' : _procent(t.n(c) * 100 / t.total),
            culoareCategorie(c),
          ));
        }
      case Masura.dosare:
        tile.add((
          'Rânduri',
          '${r.randuri.length}',
          r.config.impartireEfectiva.eticheta.toLowerCase(),
          null,
        ));
        if (r.randuri.isNotEmpty) {
          final x = r.randuri.first;
          tile.add(('Cele mai multe', '${x.total}', x.eticheta, null));
        }
      default:
        for (final c in r.categorii.take(4)) {
          tile.add((
            c,
            '${t.n(c)}',
            t.total == 0 ? '' : _procent(t.n(c) * 100 / t.total),
            culoareCategorie(c),
          ));
        }
    }
    return Row(
      children: [
        for (final (i, (titlu, valoare, sub, culoare)) in tile.indexed) ...[
          if (i > 0) const SizedBox(width: 14),
          Expanded(
            child: Panou(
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
        ],
      ],
    );
  }
}

class _Legenda extends StatelessWidget {
  final List<String> categorii;
  const _Legenda(this.categorii);

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 14,
    runSpacing: 6,
    children: [
      for (final c in categorii)
        Row(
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
            const SizedBox(width: 5),
            Text(c, style: TextStyle(fontSize: 12.5, color: D.textMediu)),
          ],
        ),
    ],
  );
}

/// Graficul: bare cu procente pe fiecare rând sau plăcinte.
class _Grafic extends StatelessWidget {
  final RezultatStatistica r;
  final String titlu;
  final bool placinta;
  final ValueChanged<bool> laComutare;
  final ValueChanged<RandStatistica> laRand;
  const _Grafic({
    required this.r,
    required this.titlu,
    required this.placinta,
    required this.laComutare,
    required this.laRand,
  });

  bool get _doarNumar => r.config.masuraEfectiva == Masura.dosare;

  @override
  Widget build(BuildContext context) {
    final categorii = [
      for (final c in r.categorii)
        if (r.total.n(c) > 0) c,
    ];
    return Panou(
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
                      style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: D.text),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      placinta
                          ? (_doarNumar
                                ? 'Cât din total are fiecare rând'
                                : 'Toate, apoi fiecare rând')
                          : 'Procente din fiecare rând · treci cu mouse-ul pentru detalii',
                      style: stilMic,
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
                    label: Text('Plăcintă'),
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
    );
  }

  Widget _bare(List<String> categorii) {
    final randuri = randuriDeAratat(r.randuri, cate: 10);
    final maxim = randuri.fold(1, (a, x) => math.max(a, x.total));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!_doarNumar) ...[_Legenda(categorii), const SizedBox(height: 12)],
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
                        : _BaraSegmente([
                            for (final c in r.categorii) (c, x.n(c)),
                          ], unitate: r.unitate),
                  ),
                  SizedBox(
                    width: 44,
                    child: Text(
                      '${x.total}',
                      textAlign: TextAlign.right,
                      style: TextStyle(fontSize: 13, color: D.textSecundar),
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
    final (sus, jos) = rezultat && t.procentFavorabil != null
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
              [for (final c in r.categorii) (t.n(c), culoareCategorie(c))],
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
                    _RandLegenda(
                      culoare: culoareCategorie(c),
                      text: c,
                      n: t.n(c),
                      procent: t.n(c) * 100 / t.total,
                    ),
                ],
              ),
            ),
          ],
        ),
        if (r.randuri.length > 1) ...[
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, c) {
              final coloane = math.max(2, (c.maxWidth / 170).floor());
              final latime = (c.maxWidth - (coloane - 1) * 10) / coloane;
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
                                  [for (final c in r.categorii) (x.n(c), culoareCategorie(c))],
                                  marime: 84,
                                  grosime: 13,
                                  sus: rezultat
                                      ? (x.procentFavorabil == null
                                            ? '—'
                                            : _procent(x.procentFavorabil!))
                                      : '${x.total}',
                                  jos: rezultat ? 'fav.' : '',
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
  const _RandLegenda({
    required this.culoare,
    required this.text,
    required this.n,
    required this.procent,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: D.linieFina)),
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
              style: TextStyle(fontSize: 13.5, color: D.text),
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
  const _BaraSegmente(this.segmente, {required this.unitate});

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
                child: Tooltip(
                  message: '$c: $n $unitate (${_procent(n * 100 / total)})',
                  child: Container(
                    color: culoareCategorie(c),
                    alignment: Alignment.center,
                    child: n * 100 / total >= 11
                        ? Text(
                            _procent(n * 100 / total),
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: c == catInCurs || c == catViitoare || c == catSub6Luni
                                  ? D.textMediu
                                  : Colors.white,
                            ),
                          )
                        : null,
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
  final ValueChanged<RandStatistica> laRand;
  const _TabelCifre({required this.r, required this.laRand});

  @override
  Widget build(BuildContext context) {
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
      _ => c,
    };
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
      if (m != Masura.dosare) ...categorii.map(scurt),
      ?extra,
    ];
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
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      c.toUpperCase(),
                      textAlign: i == 0 ? TextAlign.left : TextAlign.right,
                      maxLines: 2,
                      style: stilAntetTabel,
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
                                  child: Text(
                                    '${x.n(c)}',
                                    textAlign: TextAlign.right,
                                    style: stil(identical(x, r.total)),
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
}
