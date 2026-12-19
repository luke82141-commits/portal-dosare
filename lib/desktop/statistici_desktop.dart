import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/widgets.dart' as pw;

import '../models/dosar_model.dart';
import '../screens/statistici_screen.dart';
import '../services/biblioteca_service.dart';
import '../services/client_service.dart';
import '../services/excel_service.dart' show ultimaHotarare;
import '../services/pro_service.dart';
import '../services/raport_service.dart' show TipSolutie;
import '../services/statistici_pdf.dart';
import '../services/statistici_service.dart';
import '../utils/formatare.dart';
import '../web/descarca.dart';
import 'dosar_desktop.dart' show numeFrumos;
import 'filtre_urmarite.dart';
import 'shell_desktop.dart';
import 'statistica_personalizata_desktop.dart';
import 'stil.dart';

const _culoriSolutii = {
  TipSolutie.admite: Color(0xFF2A78D6),
  TipSolutie.admiteInParte: Color(0xFFEB6834),
  TipSolutie.respinge: Color(0xFF1BAF7A),
  TipSolutie.alta: Color(0xFFEDA100),
};
const _albastru = Color(0xFF2A78D6);
Color get _griSerie => temaNoapte ? const Color(0xFF4A5263) : const Color(0xFFC9CDD6);

const _lunileScurt = [
  'Ian',
  'Feb',
  'Mar',
  'Apr',
  'Mai',
  'Iun',
  'Iul',
  'Aug',
  'Sep',
  'Oct',
  'Noi',
  'Dec',
];
const _lunileLung = [
  'Ianuarie',
  'Februarie',
  'Martie',
  'Aprilie',
  'Mai',
  'Iunie',
  'Iulie',
  'August',
  'Septembrie',
  'Octombrie',
  'Noiembrie',
  'Decembrie',
];

/// Rezultatul ultimei hotărâri pentru partea marcată („Favorabil”,
/// „Parțial”, „Nefavorabil”), „În curs” fără hotărâre, null dacă partea nu
/// e marcată sau calitatea e neclară.
String? rezultatParteaMea(Dosar d, ClientService clienti) {
  final p = clienti.partileMele(d);
  if (p.isEmpty) return null;
  final h = ultimaHotarare(d);
  if (h == null) return 'În curs';
  final r = rezultatPentruParti(p, h, toate: d.parti);
  return r.isEmpty || r == faraEfect ? null : r;
}

/// Statistici pe calculator (macheta 6): filtre sus, cifre, termene pe
/// lună comparate cu anul trecut, rezultatul pentru partea mea, soluții pe
/// faze și dosare pe instanțe.
class StatisticiDesktop extends StatefulWidget {
  const StatisticiDesktop({super.key});

  @override
  State<StatisticiDesktop> createState() => _StatisticiDesktopState();
}

class _StatisticiDesktopState extends State<StatisticiDesktop> {
  Set<int> _ani = {DateTime.now().year};
  final _filtre = FiltreUrmarite();
  bool _tabel = false;
  bool _exportaPdf = false;

  /// 0 = Prezentare generală, 1 = Statistică personalizată.
  int _fila = 0;

  Future<void> _pdf({
    required Statistici st,
    required int dinAn,
    required Map<String, int> rezultate,
    required Map<String, int> peInstante,
    required String filtre,
  }) async {
    setState(() => _exportaPdf = true);
    try {
      Future<pw.Font> font(String g) async =>
          pw.Font.ttf(await rootBundle.load('assets/fonts/inter/Inter-$g.ttf'));
      final octeti = await statisticiPdf(
        st: st,
        dinAn: dinAn,
        rezultate: rezultate,
        peInstante: peInstante,
        filtre: filtre,
        normal: await font('400'),
        bold: await font('700'),
      );
      descarcaFisier(
        'statistici-${st.perioada.replaceAll(', ', '-')}.pdf',
        octeti,
        'application/pdf',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(SnackBar(content: Text('Nu am putut face PDF-ul: $e')));
      }
    } finally {
      if (mounted) setState(() => _exportaPdf = false);
    }
  }

  @override
  void initState() {
    super.initState();
    ProService.instance.incarca();
    ClientService.instance.incarca();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        ProService.instance,
        BibliotecaService.instance,
        ClientService.instance,
      ]),
      builder: (context, _) {
        if (!ProService.instance.activ) {
          return const Center(child: SizedBox(width: 760, child: StatisticiScreen()));
        }
        final clienti = ClientService.instance;
        final toate = BibliotecaService.instance.dosare;
        final alese = criterii([for (final s in toate) ?anulDosarului(s.dosar)], clienti);
        _filtre.curata(alese, toate);
        final filtrate = [
          for (final s in toate)
            if (_filtre.potriveste(s, alese)) s,
        ];
        final st = calculeazaStatistici(filtrate, _ani.reduce(math.max), ani: _ani);
        final ani = {
          DateTime.now().year,
          for (final s in toate) ...[
            ?s.dosar.data?.year,
            for (final t in s.dosar.sedinte) ?t.data?.year,
          ],
        }.toList()..sort((a, b) => b.compareTo(a));

        // Dosarele „din perioadă”: cu termen sau înregistrate în anul ales.
        final dinAn = [
          for (final s in filtrate)
            if (_ani.contains(s.dosar.data?.year) ||
                s.dosar.sedinte.any((t) => _ani.contains(t.data?.year)))
              s,
        ];
        final rezultate = <String, int>{};
        final dosareRezultat = <String, List<DosarSalvat>>{};
        for (final s in dinAn) {
          final r = rezultatParteaMea(s.dosar, clienti);
          if (r != null) {
            rezultate[r] = (rezultate[r] ?? 0) + 1;
            (dosareRezultat[r] ??= []).add(s);
          }
        }
        final peInstante = <String, int>{};
        final dosareInstanta = <String, List<DosarSalvat>>{};
        for (final s in dinAn) {
          peInstante[s.dosar.instanta] = (peInstante[s.dosar.instanta] ?? 0) + 1;
          (dosareInstanta[s.dosar.instanta] ??= []).add(s);
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(32, 28, 32, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AntetPagina(
                'Statistici',
                sub: _fila == 0
                    ? 'Dosarele urmărite, după filtrele alese. Comparat cu anul dinainte.'
                    : 'Alege ce numeri, din perspectiva cui și cum împarți. Se salvează în cont.',
                actiuni: _fila == 1
                    ? const []
                    : [
                        Buton(
                          _exportaPdf ? 'Se pregătește…' : 'Export PDF',
                          icon: Icons.picture_as_pdf_outlined,
                          onPressed: _exportaPdf
                              ? null
                              : () => _pdf(
                                  st: st,
                                  dinAn: dinAn.length,
                                  rezultate: rezultate,
                                  peInstante: peInstante,
                                  filtre: [
                                    for (final c in alese)
                                      for (final k in _filtre.din(c))
                                        '${c.scurt}: ${c.eticheta(k)}',
                                  ].join(', '),
                                ),
                        ),
                        Buton(
                          _tabel ? 'Vezi ca grafic' : 'Vezi ca tabel',
                          icon: _tabel ? Icons.bar_chart : Icons.table_chart_outlined,
                          onPressed: () => setState(() => _tabel = !_tabel),
                        ),
                      ],
              ),
              _Taburi(fila: _fila, laAlegere: (f) => setState(() => _fila = f)),
              const SizedBox(height: 18),
              if (_fila == 1) const StatisticaPersonalizata(),
              if (_fila == 0) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    AlegeAni(alesi: _ani, ani: ani, onAles: (a) => setState(() => _ani = a)),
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
                    if (!_filtre.gol)
                      Text(
                        '${{for (final s in filtrate) s.dosar.numar}.length} din '
                        '${{for (final s in toate) s.dosar.numar}.length} dosare',
                        style: TextStyle(fontSize: 13.5, color: D.textSecundar),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                _Cifre(st: st, dinAn: dinAn.length, rezultate: rezultate),
                const SizedBox(height: 18),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        flex: 13,
                        child: _TermenePeLuna(st: st, tabel: _tabel),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        flex: 7,
                        child: _RezultatParteaMea(rezultate: rezultate, dosare: dosareRezultat),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        flex: 11,
                        child: _SolutiiPeFaze(st: st, tabel: _tabel),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        flex: 9,
                        child: _PeInstante(numar: peInstante, dosare: dosareInstanta),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Filele de sub titlu: „Prezentare generală” | „Statistică personalizată”.
class _Taburi extends StatelessWidget {
  final int fila;
  final ValueChanged<int> laAlegere;
  const _Taburi({required this.fila, required this.laAlegere});

  @override
  Widget build(BuildContext context) {
    Widget tab(int i, String text, IconData icon) {
      final ales = fila == i;
      return InkWell(
        onTap: () => laAlegere(i),
        child: Container(
          padding: const EdgeInsets.fromLTRB(4, 10, 4, 10),
          margin: const EdgeInsets.only(right: 24),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: ales ? D.navy : Colors.transparent, width: 2.5),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 17, color: ales ? D.navy : D.textSecundar),
              const SizedBox(width: 7),
              Text(
                text,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: ales ? FontWeight.w700 : FontWeight.w500,
                  color: ales ? D.navy : D.textMediu,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: D.linie)),
      ),
      child: Row(
        children: [
          tab(0, 'Prezentare generală', Icons.dashboard_outlined),
          tab(1, 'Statistică personalizată', Icons.tune),
        ],
      ),
    );
  }
}

/// „Perioada  Anul 2026 ▾”: bife pentru unul sau mai mulți ani.
class AlegeAni extends StatelessWidget {
  final Set<int> alesi;
  final List<int> ani;
  final ValueChanged<Set<int>> onAles;

  /// Fără nicio bifă = toți anii (la statistica personalizată).
  final bool permiteGol;
  const AlegeAni({
    super.key,
    required this.alesi,
    required this.ani,
    required this.onAles,
    this.permiteGol = false,
  });

  @override
  Widget build(BuildContext context) {
    final l = alesi.toList()..sort();
    final text = l.isEmpty
        ? 'toți anii'
        : l.length == 1
        ? 'Anul ${l.first}'
        : 'Anii ${etichetaAni(l)}';
    return PopupMenuButton<void>(
      tooltip: 'Perioada',
      position: PopupMenuPosition.under,
      offset: const Offset(0, 6),
      color: D.panou,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: D.linie),
      ),
      constraints: const BoxConstraints(minWidth: 240, maxWidth: 280),
      itemBuilder: (_) => [BifeAni(alesi: alesi, ani: ani, onAles: onAles, permiteGol: permiteGol)],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: D.soft,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: D.navy),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Perioada  ', style: TextStyle(fontSize: 13.5, color: D.textSecundar)),
            Text(
              text,
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: D.navy),
            ),
            const SizedBox(width: 4),
            Icon(Icons.arrow_drop_down, size: 20, color: D.navy),
          ],
        ),
      ),
    );
  }
}

class BifeAni extends PopupMenuEntry<void> {
  final Set<int> alesi;
  final List<int> ani;
  final ValueChanged<Set<int>> onAles;
  final bool permiteGol;
  const BifeAni({
    super.key,
    required this.alesi,
    required this.ani,
    required this.onAles,
    this.permiteGol = false,
  });

  @override
  double get height => 300;

  @override
  bool represents(void value) => false;

  @override
  State<BifeAni> createState() => BifeAniState();
}

class BifeAniState extends State<BifeAni> {
  late Set<int> _alesi = {...widget.alesi};

  void _seteaza(Set<int> a) {
    if (a.isEmpty && !widget.permiteGol) return; // măcar un an
    setState(() => _alesi = a);
    widget.onAles({...a});
  }

  @override
  Widget build(BuildContext context) {
    Widget scurt(String t, Set<int> a) => TextButton(
      onPressed: () => _seteaza(a),
      style: TextButton.styleFrom(
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
      child: Text(t, style: const TextStyle(fontSize: 12.5)),
    );
    final recenti = [...widget.ani]..sort((a, b) => b.compareTo(a));
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 2,
            children: [
              if (recenti.length >= 2) scurt('Ultimii 2', recenti.take(2).toSet()),
              if (recenti.length >= 3) scurt('Ultimii 3', recenti.take(3).toSet()),
              scurt('Toți', widget.permiteGol ? <int>{} : recenti.toSet()),
            ],
          ),
          Divider(height: 8, color: D.linieFina),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 240),
            child: SingleChildScrollView(
              child: Column(
                children: [
                  for (final a in recenti)
                    CheckboxListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      value: _alesi.contains(a),
                      title: Text('Anul $a', style: TextStyle(fontSize: 13.5, color: D.text)),
                      onChanged: (v) =>
                          _seteaza(v == true ? {..._alesi, a} : ({..._alesi}..remove(a))),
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

class _Card extends StatelessWidget {
  final String titlu;
  final String? sub;
  final Widget? dreapta;
  final Widget child;
  const _Card({required this.titlu, this.sub, this.dreapta, required this.child});

  @override
  Widget build(BuildContext context) => Panou(
    padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                titlu,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: D.text),
              ),
            ),
            ?dreapta,
          ],
        ),
        if (sub != null) ...[
          const SizedBox(height: 4),
          Text(sub!, style: TextStyle(fontSize: 13, color: D.textSecundar)),
        ],
        const SizedBox(height: 16),
        child,
      ],
    ),
  );
}

class _Legenda extends StatelessWidget {
  final Color culoare;
  final String text;
  const _Legenda(this.culoare, this.text);

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: culoare, borderRadius: BorderRadius.circular(2)),
      ),
      const SizedBox(width: 6),
      Text(text, style: TextStyle(fontSize: 13, color: D.textMediu)),
    ],
  );
}

class _Cifre extends StatelessWidget {
  final Statistici st;
  final int dinAn;
  final Map<String, int> rezultate;
  const _Cifre({required this.st, required this.dinAn, required this.rezultate});

  @override
  Widget build(BuildContext context) {
    Widget tila(String titlu, String valoare, String sub, {bool? crestere}) => Expanded(
      child: Panou(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titlu, style: TextStyle(fontSize: 13.5, color: D.textSecundar)),
            const SizedBox(height: 6),
            Text(
              valoare,
              style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: D.text),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                if (crestere != null) ...[
                  Icon(
                    crestere ? Icons.arrow_upward : Icons.arrow_downward,
                    size: 14,
                    color: crestere ? D.verde : D.rosu,
                  ),
                  const SizedBox(width: 3),
                ],
                Flexible(
                  child: Text(
                    sub.isEmpty ? ' ' : sub,
                    style: TextStyle(
                      fontSize: 13,
                      color: crestere == null ? D.textSecundar : (crestere ? D.verde : D.rosu),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    return Row(
      children: [
        for (final (i, (titlu, valoare, sub, crestere)) in cifreStatistici(
          st,
          dinAn,
          rezultate,
        ).indexed) ...[
          if (i > 0) const SizedBox(width: 16),
          tila(titlu, valoare, sub, crestere: crestere),
        ],
      ],
    );
  }
}

class _TermenePeLuna extends StatefulWidget {
  final Statistici st;
  final bool tabel;
  const _TermenePeLuna({required this.st, required this.tabel});

  @override
  State<_TermenePeLuna> createState() => _TermenePeLunaState();
}

class _TermenePeLunaState extends State<_TermenePeLuna> {
  int? _luna;

  @override
  Widget build(BuildContext context) {
    final st = widget.st;
    return _Card(
      titlu: 'Termene pe lună',
      dreapta: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Legenda(_albastru, st.perioada),
          const SizedBox(width: 14),
          _Legenda(_griSerie, st.perioadaTrecuta),
        ],
      ),
      child: widget.tabel ? _tabel(st) : _grafic(st),
    );
  }

  Widget _tabel(Statistici st) {
    TextStyle s([bool b = false]) =>
        TextStyle(fontSize: 13.5, color: D.text, fontWeight: b ? FontWeight.w600 : FontWeight.w400);
    return Table(
      columnWidths: const {0: FlexColumnWidth(2)},
      children: [
        TableRow(
          children: [
            for (final t in ['Luna', '${st.perioada}', '${st.perioadaTrecuta}'])
              Padding(
                padding: const EdgeInsets.all(6),
                child: Text(t, style: s(true)),
              ),
          ],
        ),
        for (var i = 0; i < 12; i++)
          TableRow(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: D.linieFina)),
            ),
            children: [
              Padding(
                padding: const EdgeInsets.all(6),
                child: Text(_lunileLung[i], style: s()),
              ),
              Padding(
                padding: const EdgeInsets.all(6),
                child: Text('${st.termene[i]}', style: s()),
              ),
              Padding(
                padding: const EdgeInsets.all(6),
                child: Text('${st.termeneAnTrecut[i]}', style: s()),
              ),
            ],
          ),
      ],
    );
  }

  Widget _grafic(Statistici st) {
    final maxim = maxRotund([...st.termene, ...st.termeneAnTrecut].fold(0, math.max));
    const inaltime = 240.0;
    final l = _luna;
    String? text;
    if (l != null) {
      final a = st.termene[l], b = st.termeneAnTrecut[l];
      final p = b == 0 ? '' : ' · ${a >= b ? '+' : '−'}${((a - b).abs() * 100 / b).round()}%';
      text = '${_lunileLung[l]} · ${st.perioada}: $a · ${st.perioadaTrecuta}: $b$p';
    }
    return Column(
      children: [
        SizedBox(
          height: 30,
          child: text == null
              ? null
              : Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF111827),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(text, style: const TextStyle(fontSize: 12.5, color: Colors.white)),
                  ),
                ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: inaltime + 22,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 34,
                height: inaltime,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (var k = 0; k <= 4; k++)
                      Positioned(
                        right: 6,
                        top: inaltime - inaltime * k / 4 - 8,
                        child: Text(
                          (maxim * k / 4).round().toString(),
                          style: TextStyle(fontSize: 11.5, color: D.gri),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Stack(
                  children: [
                    for (var k = 0; k <= 4; k++)
                      Positioned(
                        left: 0,
                        right: 0,
                        top: inaltime - inaltime * k / 4,
                        child: Container(height: 1, color: D.linieFina),
                      ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < 12; i++)
                          Expanded(
                            child: MouseRegion(
                              onEnter: (_) => setState(() => _luna = i),
                              onExit: (_) => setState(() => _luna = null),
                              child: Column(
                                children: [
                                  Container(
                                    height: inaltime,
                                    margin: const EdgeInsets.symmetric(horizontal: 3),
                                    decoration: BoxDecoration(
                                      color: _luna == i ? D.hover : Colors.transparent,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        _bara(st.termeneAnTrecut[i], maxim, inaltime, _griSerie),
                                        const SizedBox(width: 2),
                                        _bara(st.termene[i], maxim, inaltime, _albastru),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    _lunileScurt[i],
                                    style: TextStyle(fontSize: 11.5, color: D.textSecundar),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _bara(int v, double maxim, double inaltime, Color c) => Flexible(
    child: Container(
      constraints: const BoxConstraints(maxWidth: 16),
      height: v == 0 ? 0 : math.max(2, inaltime * v / maxim),
      decoration: BoxDecoration(
        color: c,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
      ),
    ),
  );
}

/// O bară împărțită în segmente, cu 2 px între ele.
class _BaraSegmente extends StatelessWidget {
  final List<(int, Color)> segmente;
  final double inaltime;
  final bool procente;

  /// Numele fiecărui segment, pentru eticheta de la hover („Favorabil: 66 (35%)”).
  final List<String>? etichete;

  /// Clic pe segmentul cu indicele dat (în [segmente]).
  final void Function(int)? onSegment;
  const _BaraSegmente(
    this.segmente, {
    this.inaltime = 36,
    this.procente = false,
    this.etichete,
    this.onSegment,
  });

  @override
  Widget build(BuildContext context) {
    final total = segmente.fold(0, (a, s) => a + s.$1);
    final vizibile = [
      for (final (j, s) in segmente.indexed)
        if (s.$1 > 0) (j, s),
    ];
    if (total == 0) {
      return Container(
        height: inaltime,
        decoration: BoxDecoration(color: D.hover, borderRadius: BorderRadius.circular(6)),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: inaltime,
        child: Row(
          children: [
            for (final (i, (j, (n, c))) in vizibile.indexed) ...[
              if (i > 0) Container(width: 2, color: D.panou),
              Expanded(
                flex: n,
                child: Tooltip(
                  message: etichete == null
                      ? '$n (${(n * 100 / total).round()}%)'
                      : '${etichete![j]}: $n (${(n * 100 / total).round()}%)',
                  waitDuration: Duration.zero,
                  child: MouseRegion(
                    cursor: onSegment == null ? MouseCursor.defer : SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: onSegment == null ? null : () => onSegment!(j),
                      child: Container(
                        color: c,
                        alignment: Alignment.center,
                        child: procente && n * 100 / total >= 8
                            ? Text(
                                '${(n * 100 / total).round()}%',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              )
                            : null,
                      ),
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

class _RezultatParteaMea extends StatelessWidget {
  final Map<String, int> rezultate;
  final Map<String, List<DosarSalvat>> dosare;
  const _RezultatParteaMea({required this.rezultate, required this.dosare});

  @override
  Widget build(BuildContext context) {
    final randuri = [
      ('Favorabil', 'Favorabil', const Color(0xFF1BAF7A)),
      ('Parțial', 'Parțial favorabil', const Color(0xFFEDA100)),
      ('Nefavorabil', 'Nefavorabil', const Color(0xFFEB6834)),
      ('În curs', 'În curs (fără hotărâre)', _griSerie),
    ];
    final total = rezultate.values.fold(0, (a, b) => a + b);
    return _Card(
      titlu: 'Rezultatul pentru partea mea',
      sub: total == 0
          ? 'Niciun dosar cu „partea mea” marcată'
          : 'din $total ${total == 1 ? 'dosar' : 'dosare'} cu „partea mea” marcată',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _BaraSegmente(
            [for (final (k, _, c) in randuri) (rezultate[k] ?? 0, c)],
            inaltime: 40,
            etichete: [for (final (_, nume, _) in randuri) nume],
            onSegment: (i) => _deschide(context, randuri[i].$2, randuri[i].$1),
          ),
          const SizedBox(height: 14),
          for (final (k, nume, c) in randuri)
            InkWell(
              onTap: (rezultate[k] ?? 0) == 0 ? null : () => _deschide(context, nume, k),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: D.linieFina)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(5)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(nume, style: TextStyle(fontSize: 14, color: D.text)),
                    ),
                    Text(
                      '${rezultate[k] ?? 0}',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: D.text),
                    ),
                    SizedBox(
                      width: 52,
                      child: Text(
                        total == 0 ? '' : '${((rezultate[k] ?? 0) * 100 / total).round()}%',
                        textAlign: TextAlign.right,
                        style: TextStyle(fontSize: 13, color: D.textSecundar),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      size: 18,
                      color: (rezultate[k] ?? 0) == 0 ? Colors.transparent : D.gri,
                    ),
                  ],
                ),
              ),
            ),
          if (total == 0) ...[
            const SizedBox(height: 12),
            Text(
              'Deschide un dosar, apoi Părți, și atinge steaua de lângă partea ta.',
              style: TextStyle(fontSize: 13, color: D.textSecundar),
            ),
          ],
        ],
      ),
    );
  }

  void _deschide(BuildContext context, String titlu, String cheie) {
    final l = dosare[cheie] ?? const <DosarSalvat>[];
    if (l.isEmpty) return;
    arataDosareStatistica(context, titlu: '$titlu · ${l.length}', dosare: l, cuRezultat: true);
  }
}

/// Lista dosarelor din spatele unei cifre din Statistici: număr, instanță,
/// părțile mele și ultima hotărâre. Clic pe rând = pagina dosarului.
void arataDosareStatistica(
  BuildContext context, {
  required String titlu,
  required List<DosarSalvat> dosare,
  bool cuRezultat = false,
}) {
  final nav = NavigareDesktop.of(context);
  final clienti = ClientService.instance;
  final inaltime = MediaQuery.sizeOf(context).height;
  final ordonate = [...dosare]
    ..sort((a, b) {
      final ha = ultimaHotarare(a.dosar), hb = ultimaHotarare(b.dosar);
      final da = ha?.dataPronuntare ?? ha?.data ?? a.dosar.data ?? DateTime(0);
      final db = hb?.dataPronuntare ?? hb?.data ?? b.dosar.data ?? DateTime(0);
      return db.compareTo(da);
    });
  showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: D.panou,
      surfaceTintColor: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: SizedBox(
        width: 1040,
        height: (inaltime * 0.86).clamp(360, 780),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 14, 10, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      titlu,
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: D.text),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Închide',
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                child: Tabel(
                  coloane: [
                    'Nr.',
                    'Dosar',
                    'Instanța',
                    cuRezultat ? 'Părțile mele' : 'Părți',
                    'Ultima hotărâre',
                  ],
                  flex: const [5, 18, 18, 24, 35],
                  onRand: (i) async {
                    Navigator.of(ctx).pop();
                    await nav.deschideDosar(ordonate[i].dosar);
                    // Înapoi din dosar: lista rămâne deschisă unde erai.
                    if (context.mounted) {
                      arataDosareStatistica(
                        context,
                        titlu: titlu,
                        dosare: dosare,
                        cuRezultat: cuRezultat,
                      );
                    }
                  },
                  randuri: [
                    for (final (i, s) in ordonate.indexed)
                      () {
                        final d = s.dosar;
                        final h = ultimaHotarare(d);
                        final mele = clienti.partileMele(d);
                        return <Widget>[
                          Text('${i + 1}.', style: TextStyle(fontSize: 13, color: D.textSecundar)),
                          Text(
                            d.numar,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: D.navy,
                            ),
                          ),
                          Text(d.instanta, style: TextStyle(fontSize: 13, color: D.text)),
                          Text(
                            cuRezultat && mele.isNotEmpty
                                ? [
                                    for (final p in mele)
                                      '${numeFrumos(p.nume)}${p.calitate.isEmpty ? '' : ' (${p.calitate})'}',
                                  ].join('\n')
                                : d.partiPeScurt(),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, color: D.text),
                          ),
                          Text(
                            h == null
                                ? 'Fără hotărâre încă'
                                : '${formateazaData(h.dataPronuntare ?? h.data)} · '
                                      '${scurteaza(h.solutieSumar.isNotEmpty ? h.solutieSumar : h.solutie, 160)}',
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, color: D.textMediu),
                          ),
                        ];
                      }(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _SolutiiPeFaze extends StatelessWidget {
  final Statistici st;
  final bool tabel;
  const _SolutiiPeFaze({required this.st, required this.tabel});

  @override
  Widget build(BuildContext context) {
    final faze = fazeOrdonate(st);
    return _Card(
      titlu: 'Soluții pe faze procesuale',
      sub: 'Hotărârile pronunțate în ${st.perioada}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [for (final t in ordineSolutii) _Legenda(_culoriSolutii[t]!, numeSolutie(t))],
          ),
          const SizedBox(height: 14),
          if (faze.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'Nicio hotărâre în ${st.perioada} pentru filtrele alese.',
                style: TextStyle(color: D.textSecundar),
              ),
            ),
          for (final f in faze)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  SizedBox(
                    width: 110,
                    child: Text(
                      f.key,
                      style: TextStyle(fontSize: 14, color: D.text),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Expanded(
                    child: tabel
                        ? Text(
                            [for (final t in ordineSolutii) '${numeSolutie(t)}: ${f.value[t] ?? 0}']
                                .join(' · '),
                            style: TextStyle(fontSize: 13.5, color: D.textMediu),
                          )
                        : _BaraSegmente(
                            [for (final t in ordineSolutii) (f.value[t] ?? 0, _culoriSolutii[t]!)],
                            procente: true,
                            etichete: [
                              for (final t in ordineSolutii) '${f.key} · ${numeSolutie(t)}',
                            ],
                          ),
                  ),
                  SizedBox(
                    width: 48,
                    child: Text(
                      '${f.value.values.fold(0, (a, b) => a + b)}',
                      textAlign: TextAlign.right,
                      style: TextStyle(fontSize: 13.5, color: D.textSecundar),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _PeInstante extends StatelessWidget {
  final Map<String, int> numar;
  final Map<String, List<DosarSalvat>> dosare;
  const _PeInstante({required this.numar, required this.dosare});

  @override
  Widget build(BuildContext context) {
    final (primele, nRestul, alte) = instanteDeAratat(numar);
    final maxim = [for (final e in primele) e.value, alte].fold(1, math.max);
    final principale = {for (final e in primele) e.key};
    Widget rand(String nume, int n, Color c, {String? cheie}) => Tooltip(
      message: '$nume: $n ${n == 1 ? 'dosar' : 'dosare'}',
      waitDuration: const Duration(milliseconds: 300),
      child: InkWell(
        onTap: () => arataDosareStatistica(
          context,
          titlu: '$nume · $n',
          dosare: cheie != null
              ? dosare[cheie] ?? const []
              : [
                  for (final e in dosare.entries)
                    if (!principale.contains(e.key)) ...e.value,
                ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              Expanded(
                flex: 5,
                child: Text(
                  nume,
                  style: TextStyle(fontSize: 14, color: D.text),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 5,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: n / maxim,
                    minHeight: 16,
                    color: c,
                    backgroundColor: D.hover,
                  ),
                ),
              ),
              SizedBox(
                width: 40,
                child: Text(
                  '$n',
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: D.text),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return _Card(
      titlu: 'Dosare pe instanțe',
      sub: 'Dosarele cu activitate în perioada aleasă',
      child: Column(
        children: [
          if (primele.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text('Niciun dosar.', style: TextStyle(color: D.textSecundar)),
            ),
          for (final e in primele) rand(e.key, e.value, _albastru, cheie: e.key),
          if (nRestul > 0)
            rand('Alte $nRestul ${nRestul == 1 ? 'instanță' : 'instanțe'}', alte, D.gri),
        ],
      ),
    );
  }
}
