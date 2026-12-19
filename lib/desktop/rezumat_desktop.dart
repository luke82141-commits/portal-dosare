import 'package:flutter/material.dart';

import '../models/dosar_model.dart';
import '../screens/calculator_termene_screen.dart' show dataCuZi;
import '../screens/monitor_oficial_screen.dart' show deschideActPublicat;
import '../services/biblioteca_service.dart';
import '../services/client_service.dart';
import '../services/monitor_oficial_service.dart';
import '../services/rezumat_service.dart';
import '../services/sursa_legislatie_mo.dart';
import '../services/termene_procedurale_service.dart';
import '../web/cont.dart';
import 'dosar_desktop.dart' show numeEtapa, numeFrumos;
import 'monitor_oficial_desktop.dart'
    show FelAct, PastilaEmitent, PastilaRezultat, abreviereAct, felAct;
import 'notificari_desktop.dart' show TipNotificare, descompuneSchimbarea;
import 'shell_desktop.dart';
import 'stil.dart';

const _zileLungi = ['Luni', 'Marți', 'Miercuri', 'Joi', 'Vineri', 'Sâmbătă', 'Duminică'];
const _luniLungi = [
  'ianuarie',
  'februarie',
  'martie',
  'aprilie',
  'mai',
  'iunie',
  'iulie',
  'august',
  'septembrie',
  'octombrie',
  'noiembrie',
  'decembrie',
];
const _luniScurte = [
  'IAN',
  'FEB',
  'MAR',
  'APR',
  'MAI',
  'IUN',
  'IUL',
  'AUG',
  'SEP',
  'OCT',
  'NOI',
  'DEC',
];

/// „Vineri, 18 decembrie 2026”.
String ziLunga(DateTime z) =>
    '${_zileLungi[z.weekday - 1]}, ${z.day} ${_luniLungi[z.month - 1]} ${z.year}';

String _doua(int n) => n.toString().padLeft(2, '0');
String _dataPunct(DateTime z) => '${_doua(z.day)}.${_doua(z.month)}.${z.year}';

/// Culoarea (text, fundal) pentru tipul unei schimbări.
(Color, Color) culoareSchimbare(TipNotificare t) => switch (t) {
  TipNotificare.solutie => (
    D.verde,
    temaNoapte ? const Color(0xFF0F2E22) : const Color(0xFFE9F8F1),
  ),
  TipNotificare.termen => (D.navy, D.soft),
  TipNotificare.caleAtac || TipNotificare.instanta => (
    D.portocaliu,
    temaNoapte ? const Color(0xFF33240C) : const Color(0xFFFFF7E6),
  ),
  _ => (D.iconMeniu, temaNoapte ? const Color(0xFF222A38) : const Color(0xFFF3F4F6)),
};

IconData iconSchimbare(TipNotificare t) => switch (t) {
  TipNotificare.solutie => Icons.gavel_rounded,
  TipNotificare.termen => Icons.event_outlined,
  TipNotificare.document => Icons.description_outlined,
  TipNotificare.caleAtac => Icons.north_east_rounded,
  TipNotificare.instanta => Icons.account_balance_outlined,
  TipNotificare.parti => Icons.people_outline,
  TipNotificare.alta => Icons.edit_note_rounded,
};

Color get _crem1 => temaNoapte ? const Color(0xFF2A2412) : const Color(0xFFFFF8E8);
Color get _crem2 => temaNoapte ? const Color(0xFF2E2611) : const Color(0xFFFDF0D2);
Color get _crem3 => temaNoapte ? const Color(0xFF3A2F12) : const Color(0xFFF6E2B4);
Color get _cremMargine => temaNoapte ? const Color(0xFF4A3D18) : const Color(0xFFEFDCAE);
Color get _auriuText => temaNoapte ? const Color(0xFFF2CF7C) : const Color(0xFF9A6D12);
Color get _auriuMoale => temaNoapte ? const Color(0xFF33280F) : const Color(0xFFFBF2DC);

/// Rezumatul zilnic pe site (macheta 30): ziua cu patru cifre, termenele,
/// ce s-a schimbat, Monitorul Oficial pe domeniile tale și termenele
/// procedurale care expiră.
class RezumatDesktop extends StatefulWidget {
  final DateTime? acum;
  const RezumatDesktop({super.key, this.acum});

  @override
  State<RezumatDesktop> createState() => _RezumatDesktopState();
}

class _RezumatDesktopState extends State<RezumatDesktop> {
  final _mo = MonitorOficialService.instance;

  DateTime get _acum => widget.acum ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    RezumatService.instance.incarca();
    TermeneProceduraleService.instance.incarca();
    ClientService.instance.incarca();
    _mo.sursa ??= SursaLegislatieMO();
    _mo.incarca().then((_) async {
      final a = _acum;
      try {
        await _mo.aduce(DateTime(a.year, a.month, a.day - 1), acum: a);
      } catch (_) {}
    });
  }

  Future<void> _alegeOra() async {
    final s = RezumatService.instance;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: s.ora, minute: s.minut),
      helpText: 'Ora rezumatului',
    );
    if (t == null) return;
    s
      ..ora = t.hour
      ..minut = t.minute;
    await s.salveaza();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      RezumatService.instance,
      BibliotecaService.instance,
      TermeneProceduraleService.instance,
      ClientService.instance,
      _mo,
    ]),
    builder: (context, _) {
      final nav = NavigareDesktop.of(context);
      final acum = _acum;
      final r = construiesteRezumat(
        BibliotecaService.instance.urmarite,
        TermeneProceduraleService.instance.termene,
        acum: acum,
      );
      final peDosar = actualizariPeDosar(r.actualizari);
      final ziMo = ziMonitorRezumat(acum, _mo.acteDin);
      final acteMo = ziMo == null ? const <ActPublicat>[] : _mo.acteDin(ziMo)!;
      final gasite = potriveste(acteMo, _mo.domeniiActive);
      final setari = RezumatService.instance;
      final nume = ContWeb.nume?.split(' ').first;

      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(32, 28, 32, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RezumatBanda(
              zi: r.zi,
              salut: nume == null || nume.isEmpty ? 'Bună dimineața.' : 'Bună dimineața, $nume.',
              activ: setari.activ,
              ora: '${_doua(setari.ora)}:${_doua(setari.minut)}',
              onActiv: (v) {
                setari.activ = v;
                setari.salveaza();
              },
              onOra: _alegeOra,
              cifre: [
                (
                  Icons.balance_rounded,
                  D.navy,
                  D.soft,
                  r.azi.length,
                  r.azi.length == 1 ? 'termen azi' : 'termene azi',
                  () => nav.mergiLa(Sectiune.calendar),
                ),
                (
                  Icons.auto_awesome_rounded,
                  D.verde,
                  temaNoapte ? const Color(0xFF0F2E22) : const Color(0xFFE9F8F1),
                  peDosar.length,
                  peDosar.length == 1 ? 'dosar cu noutăți' : 'dosare cu noutăți',
                  () => nav.mergiLa(Sectiune.notificari),
                ),
                (
                  Icons.hourglass_bottom_rounded,
                  D.rosu,
                  temaNoapte ? const Color(0xFF3A1717) : const Color(0xFFFDECEB),
                  r.procedurale.length,
                  r.procedurale.length == 1
                      ? 'termen procedural expiră'
                      : 'termene procedurale expiră',
                  () => nav.mergiLa(Sectiune.calculator),
                ),
                (
                  Icons.menu_book_rounded,
                  _auriuText,
                  _auriuMoale,
                  gasite.length,
                  gasite.length == 1 ? 'act nou pe domeniile tale' : 'acte noi pe domeniile tale',
                  () => nav.mergiLa(Sectiune.monitorOficial),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      RezumatTermene(
                        r: r,
                        onDosar: nav.deschideDosar,
                        onCalendar: () => nav.mergiLa(Sectiune.calendar),
                      ),
                      const SizedBox(height: 20),
                      RezumatSchimbari(
                        grupe: peDosar,
                        acum: acum,
                        onDosar: nav.deschideDosar,
                        onToate: () => nav.mergiLa(Sectiune.notificari),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 22),
                SizedBox(
                  width: 410,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      RezumatMonitor(
                        zi: ziMo,
                        acum: acum,
                        acte: acteMo,
                        gasite: gasite,
                        areDomenii: _mo.areDomenii,
                        onToate: () => nav.mergiLa(Sectiune.monitorOficial),
                      ),
                      if (r.procedurale.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        RezumatProcedurale(
                          r.procedurale,
                          onCalculator: () => nav.mergiLa(Sectiune.calculator),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}

// ---------------------------------------------------------------------------

typedef CifraRezumat = (IconData, Color, Color, int, String, VoidCallback?);

class RezumatBanda extends StatelessWidget {
  final DateTime zi;
  final String salut;
  final bool activ;
  final String ora;
  final ValueChanged<bool> onActiv;
  final VoidCallback onOra;
  final List<CifraRezumat> cifre;
  final bool ingust;

  const RezumatBanda({
    super.key,
    this.ingust = false,
    required this.zi,
    required this.salut,
    required this.activ,
    required this.ora,
    required this.onActiv,
    required this.onOra,
    required this.cifre,
  });

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _cremMargine),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [_crem1, _crem2, _crem3],
        stops: const [0, .45, 1],
      ),
    ),
    child: Stack(
      children: [
        Positioned(
          right: 40,
          top: -70,
          child: Container(
            width: 220,
            height: 220,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  const Color(0xFFFFD77A).withValues(alpha: temaNoapte ? .25 : 1),
                  const Color(0xFFFFD77A).withValues(alpha: temaNoapte ? .08 : .35),
                  const Color(0x00FFD77A),
                ],
                stops: const [0, .4, .7],
              ),
            ),
          ),
        ),
        Padding(
          padding: ingust
              ? const EdgeInsets.fromLTRB(18, 18, 18, 18)
              : const EdgeInsets.fromLTRB(30, 26, 30, 26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'REZUMATUL ZILEI',
                          style: TextStyle(
                            fontSize: 11.5,
                            letterSpacing: 1.6,
                            fontWeight: FontWeight.w700,
                            color: temaNoapte ? const Color(0xFFE0B354) : const Color(0xFFA8761A),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          ziLunga(zi),
                          style: TextStyle(
                            fontSize: ingust ? 22 : 30,
                            fontWeight: FontWeight.w700,
                            color: D.text,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          salut,
                          style: TextStyle(
                            fontSize: 14,
                            color: temaNoapte ? const Color(0xFFD9C79C) : const Color(0xFF6B5A35),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!ingust) _Notificare(activ: activ, ora: ora, onActiv: onActiv, onOra: onOra),
                ],
              ),
              if (ingust) ...[
                const SizedBox(height: 10),
                _Notificare(activ: activ, ora: ora, onActiv: onActiv, onOra: onOra),
              ],
              SizedBox(height: ingust ? 14 : 20),
              if (ingust)
                LayoutBuilder(
                  builder: (context, c) {
                    final w = (c.maxWidth - 10) / 2;
                    return Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [for (final x in cifre) CifraRezumatBanda(x, latime: w)],
                    );
                  },
                )
              else
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [for (final c in cifre) CifraRezumatBanda(c)],
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Notificare extends StatelessWidget {
  final bool activ;
  final String ora;
  final ValueChanged<bool> onActiv;
  final VoidCallback onOra;
  const _Notificare({
    required this.activ,
    required this.ora,
    required this.onActiv,
    required this.onOra,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(12, 4, 6, 4),
    decoration: BoxDecoration(
      color: D.panou.withValues(alpha: .7),
      border: Border.all(color: _cremMargine),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Notificare la ',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: D.textMediu),
        ),
        Tooltip(
          message: 'Schimbă ora',
          child: InkWell(
            onTap: onOra,
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
              child: Text(
                ora,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: D.navy,
                  decoration: TextDecoration.underline,
                  decorationStyle: TextDecorationStyle.dotted,
                ),
              ),
            ),
          ),
        ),
        Transform.scale(
          scale: .78,
          child: Switch(value: activ, onChanged: onActiv),
        ),
      ],
    ),
  );
}

class CifraRezumatBanda extends StatelessWidget {
  final CifraRezumat c;
  final double? latime;
  const CifraRezumatBanda(this.c, {super.key, this.latime});

  @override
  Widget build(BuildContext context) {
    final (icon, culoare, fundal, numar, eticheta, onTap) = c;
    return Material(
      color: D.panou,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: _cremMargine),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: latime,
          constraints: BoxConstraints(minWidth: latime ?? 200),
          padding: latime == null
              ? const EdgeInsets.fromLTRB(14, 12, 18, 12)
              : const EdgeInsets.fromLTRB(12, 10, 10, 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: fundal, borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, size: 19, color: culoare),
              ),
              const SizedBox(width: 12),
              Flexible(
                fit: latime == null ? FlexFit.loose : FlexFit.tight,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$numar',
                      style: TextStyle(
                        fontSize: 22,
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                        color: D.text,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(eticheta, style: TextStyle(fontSize: 12.5, color: D.textSecundar)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class _AntetPanou extends StatelessWidget {
  final String titlu;
  final Widget? pastila;
  final String? legatura;
  final VoidCallback? onLegatura;
  final bool inchis;
  const _AntetPanou(
    this.titlu, {
    this.pastila,
    this.legatura,
    this.onLegatura,
    this.inchis = false,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
    decoration: BoxDecoration(
      border: inchis ? null : Border(bottom: BorderSide(color: D.linieFina)),
    ),
    child: Row(
      children: [
        Text(
          titlu,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: inchis ? Colors.white : D.text,
          ),
        ),
        if (pastila != null) ...[
          const SizedBox(width: 9),
          Expanded(
            child: Align(alignment: Alignment.centerLeft, child: pastila!),
          ),
        ] else
          const Spacer(),
        if (legatura != null && onLegatura != null)
          TextButton(
            onPressed: onLegatura,
            style: TextButton.styleFrom(
              foregroundColor: inchis ? const Color(0xFFF2CF7C) : D.navy,
              textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            child: Text('$legatura →'),
          ),
      ],
    ),
  );
}

class _Pastila extends StatelessWidget {
  final String text;
  final Color culoare;
  final Color fundal;
  const _Pastila(this.text, {required this.culoare, required this.fundal});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
    decoration: BoxDecoration(color: fundal, borderRadius: BorderRadius.circular(9)),
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: culoare),
    ),
  );
}

/// Părțile dosarului, cu partea mea aurie: „Exemplu SRL (Reclamant) · Popescu Ion (Pârât)”.
Widget partiRand(Dosar d, {int cate = 2, double marime = 13.5, int randuri = 1}) {
  final cuNume = [
    for (final p in d.parti)
      if (p.nume.trim().isNotEmpty) p,
  ];
  final mele = [
    for (final p in cuNume)
      if (ClientService.instance.esteClient(d, p)) p,
  ];
  final ordine = [...mele, ...cuNume.where((p) => !mele.contains(p))];
  final arata = ordine.take(cate).toList()
    ..sort((a, b) => cuNume.indexOf(a).compareTo(cuNume.indexOf(b)));
  final rest = cuNume.length - arata.length;
  final spans = <InlineSpan>[];
  for (final (i, p) in arata.indexed) {
    if (i > 0) spans.add(const TextSpan(text: ' · '));
    final mea = mele.contains(p);
    spans.add(
      TextSpan(
        text: numeFrumos(p.nume.trim()),
        style: mea ? TextStyle(color: _auriuText, fontWeight: FontWeight.w600) : null,
      ),
    );
    if (p.calitate.trim().isNotEmpty) spans.add(TextSpan(text: ' (${p.calitate.trim()})'));
  }
  if (rest > 0) {
    spans.add(
      TextSpan(
        text: ' +$rest',
        style: TextStyle(color: D.textSecundar),
      ),
    );
  }
  final text = Text.rich(
    TextSpan(children: spans),
    maxLines: randuri,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(fontSize: marime, color: D.textMediu),
  );
  final tot = d.partiPeScurt(cate: 20);
  return tot.isEmpty
      ? text
      : Tooltip(message: tot, waitDuration: const Duration(milliseconds: 600), child: text);
}

Eticheta _etapa(Dosar d) {
  final e = numeEtapa(d);
  final s = e.toLowerCase();
  return Eticheta(
    e,
    tip: s.contains('apel') || s.contains('recurs') || s.contains('contesta')
        ? TipEticheta.galben
        : TipEticheta.albastru,
  );
}

class RezumatTermene extends StatelessWidget {
  final Rezumat r;
  final void Function(Dosar) onDosar;
  final VoidCallback? onCalendar;
  const RezumatTermene({super.key, required this.r, required this.onDosar, this.onCalendar});

  @override
  Widget build(BuildContext context) => Panou(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _AntetPanou(
          'Azi în instanță',
          pastila: _Pastila('${r.azi.length}', culoare: D.navy, fundal: D.soft),
          legatura: 'Calendar',
          onLegatura: onCalendar,
        ),
        if (r.azi.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            child: Text(
              'Niciun termen azi.',
              style: TextStyle(fontSize: 13.5, color: D.textSecundar),
            ),
          ),
        for (final t in r.azi) _RandTermen(t, azi: true, onTap: () => onDosar(t.dosar)),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          decoration: BoxDecoration(
            color: D.antetTabel,
            border: Border(
              top: BorderSide(color: D.linieFina),
              bottom: BorderSide(color: D.linieFina),
            ),
          ),
          child: Text(
            '${_zileLungi[r.ziUrmatoare.weekday - 1]}, ${_dataPunct(r.ziUrmatoare)}'.toUpperCase(),
            style: stilAntetTabel,
          ),
        ),
        if (r.urmatoare.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Text('Niciun termen.', style: TextStyle(fontSize: 13.5, color: D.textSecundar)),
          ),
        for (final t in r.urmatoare) _RandTermen(t, azi: false, onTap: () => onDosar(t.dosar)),
      ],
    ),
  );
}

class _RandTermen extends StatefulWidget {
  final TermenZi t;
  final bool azi;
  final VoidCallback onTap;
  const _RandTermen(this.t, {required this.azi, required this.onTap});

  @override
  State<_RandTermen> createState() => _RandTermenState();
}

class _RandTermenState extends State<_RandTermen> {
  bool _peste = false;

  @override
  Widget build(BuildContext context) {
    final d = widget.t.dosar;
    final s = widget.t.sedinta;
    final detalii = [
      d.instanta,
      if (d.obiect.trim().isNotEmpty) d.obiect.trim().toLowerCase(),
    ].join(' · ');
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _peste = true),
      onExit: (_) => setState(() => _peste = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          color: _peste ? D.hover : D.panou,
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
          child: Row(
            children: [
              Container(
                width: 64,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: widget.azi ? D.buton : D.soft,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Column(
                  children: [
                    Text(
                      s.ora.trim().isEmpty ? '—' : s.ora.trim(),
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: widget.azi ? Colors.white : D.navy,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (s.complet.trim().isNotEmpty)
                      Text(
                        s.complet.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: (widget.azi ? Colors.white : D.navy).withValues(alpha: .8),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      d.numar,
                      style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: D.navy),
                    ),
                    const SizedBox(height: 3),
                    partiRand(d, randuri: MediaQuery.sizeOf(context).width < 600 ? 2 : 1),
                    const SizedBox(height: 3),
                    Text(
                      detalii,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: D.textSecundar),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _etapa(d),
            ],
          ),
        ),
      ),
    );
  }
}

class RezumatSchimbari extends StatelessWidget {
  final List<({Dosar dosar, List<Modificare> modificari})> grupe;
  final DateTime acum;
  final void Function(Dosar) onDosar;
  final VoidCallback? onToate;
  const RezumatSchimbari({
    super.key,
    required this.grupe,
    required this.acum,
    required this.onDosar,
    this.onToate,
  });

  @override
  Widget build(BuildContext context) => Panou(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _AntetPanou(
          'Ce s-a schimbat în dosare',
          pastila: _Pastila('ultimele 24 de ore', culoare: D.navy, fundal: D.soft),
          legatura: 'Toate notificările',
          onLegatura: onToate,
        ),
        if (grupe.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            child: Text(
              'Nicio schimbare în ultimele 24 de ore.',
              style: TextStyle(fontSize: 13.5, color: D.textSecundar),
            ),
          ),
        for (final (i, g) in grupe.indexed) ...[
          if (i > 0) Divider(height: 1, color: D.linieFina),
          _RandSchimbare(
            dosar: g.dosar,
            modificari: g.modificari,
            acum: acum,
            onTap: () => onDosar(g.dosar),
          ),
        ],
      ],
    ),
  );
}

class _RandSchimbare extends StatefulWidget {
  final Dosar dosar;
  final List<Modificare> modificari;
  final DateTime acum;
  final VoidCallback onTap;
  const _RandSchimbare({
    required this.dosar,
    required this.modificari,
    required this.acum,
    required this.onTap,
  });

  @override
  State<_RandSchimbare> createState() => _RandSchimbareState();
}

class _RandSchimbareState extends State<_RandSchimbare> {
  bool _peste = false;

  @override
  Widget build(BuildContext context) {
    final m = widget.modificari.first;
    final s = descompuneSchimbarea(m.text);
    final (culoare, fundal) = culoareSchimbare(s.tip);
    final alte = widget.modificari.length - 1;
    final d = widget.dosar;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _peste = true),
      onExit: (_) => setState(() => _peste = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          color: _peste ? D.hover : D.panou,
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(color: fundal, borderRadius: BorderRadius.circular(10)),
                child: Icon(iconSchimbare(s.tip), size: 18, color: culoare),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      runSpacing: 4,
                      children: [
                        Text(
                          d.numar,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: D.navy,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _Pastila(s.eticheta, culoare: culoare, fundal: fundal),
                        if (alte > 0) ...[
                          const SizedBox(width: 6),
                          Text(
                            alte == 1 ? '+1 schimbare' : '+$alte schimbări',
                            style: TextStyle(fontSize: 12, color: D.textSecundar),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [s.text, if (s.detaliu != null) s.detaliu!].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13.5, color: D.text),
                    ),
                    const SizedBox(height: 3),
                    if (MediaQuery.sizeOf(context).width < 600) ...[
                      Text(d.instanta, style: TextStyle(fontSize: 12.5, color: D.textSecundar)),
                      partiRand(d, marime: 12.5),
                    ] else
                      Row(
                        children: [
                          Text(d.instanta, style: TextStyle(fontSize: 12.5, color: D.textSecundar)),
                          Text(' · ', style: TextStyle(fontSize: 12.5, color: D.textSecundar)),
                          Expanded(child: partiRand(d, marime: 12.5)),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                candRelativ(m.detectataLa, acum: widget.acum),
                style: TextStyle(fontSize: 12, color: D.gri),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class RezumatMonitor extends StatelessWidget {
  final DateTime? zi;
  final DateTime acum;
  final List<ActPublicat> acte;
  final List<ActGasit> gasite;
  final bool areDomenii;
  final VoidCallback? onToate;

  const RezumatMonitor({
    super.key,
    required this.zi,
    required this.acum,
    required this.acte,
    required this.gasite,
    required this.areDomenii,
    this.onToate,
  });

  String get _cand {
    final z = zi;
    if (z == null) return '';
    final azi = DateTime(acum.year, acum.month, acum.day);
    final d = azi.difference(z).inDays;
    return d == 1 ? 'ieri' : _zileLungi[z.weekday - 1].toLowerCase();
  }

  @override
  Widget build(BuildContext context) {
    final peFel = <FelAct, int>{};
    for (final a in acte) {
      peFel.update(felAct(a.tip), (n) => n + 1, ifAbsent: () => 1);
    }
    final feluri = [
      for (final f in FelAct.values)
        if ((peFel[f] ?? 0) > 0) f,
    ];
    final mesaj = zi == null
        ? 'Încă nu știm ce a apărut ieri.'
        : !areDomenii
        ? 'Au apărut ${acte.length} acte. Alege domeniile tale și le vezi aici pe cele care contează.'
        : gasite.isEmpty
        ? 'Nimic pe domeniile tale. Au apărut ${acte.length} acte.'
        : null;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: D.panou,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: D.linie),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF16296B), Color(0xFF1E3A8A), Color(0xFF2C4FB8)],
                stops: [0, .6, 1],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _AntetPanou(
                  _cand.isEmpty ? 'Monitorul Oficial' : 'Monitorul Oficial · $_cand',
                  inchis: true,
                  pastila: gasite.isEmpty
                      ? null
                      : _Pastila(
                          MediaQuery.sizeOf(context).width < 600
                              ? '${gasite.length}'
                              : '${gasite.length} pe domenii',
                          culoare: const Color(0xFFF2CF7C),
                          fundal: const Color(0x40D4A843),
                        ),
                  legatura: 'Toate',
                  onLegatura: onToate,
                ),
                if (feluri.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: SizedBox(
                        height: 8,
                        child: Row(
                          children: [
                            for (final (i, f) in feluri.indexed) ...[
                              if (i > 0) const SizedBox(width: 2),
                              Expanded(
                                flex: peFel[f]!,
                                child: Tooltip(
                                  message: '${f.eticheta}: ${peFel[f]}',
                                  child: Container(color: f.pePanouInchis),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (mesaj != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              child: Text(mesaj, style: TextStyle(fontSize: 13.5, color: D.textSecundar)),
            ),
          for (final (i, g) in gasite.take(4).indexed) ...[
            if (i > 0) Divider(height: 1, color: D.linieFina),
            _RandAct(g),
          ],
          if (gasite.length > 4)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Încă ${gasite.length - 4} pe domeniile tale',
                  style: TextStyle(fontSize: 12.5, color: D.textSecundar),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RandAct extends StatefulWidget {
  final ActGasit g;
  const _RandAct(this.g);

  @override
  State<_RandAct> createState() => _RandActState();
}

class _RandActState extends State<_RandAct> {
  bool _peste = false;

  @override
  Widget build(BuildContext context) {
    final a = widget.g.act;
    final ab = abreviereAct(a);
    return MouseRegion(
      cursor: a.link.isEmpty ? MouseCursor.defer : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _peste = true),
      onExit: (_) => setState(() => _peste = false),
      child: GestureDetector(
        onTap: a.link.isEmpty ? null : () => deschideActPublicat(context, a),
        child: Container(
          color: _peste ? D.hover : D.panou,
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: felAct(a.tip).culoare,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  ab,
                  style: TextStyle(
                    fontSize: ab.length > 2 ? 9.5 : 11,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          a.denumireCuData,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: D.text,
                          ),
                        ),
                        if (a.emitent.isNotEmpty) PastilaEmitent(a.emitent),
                        if (a.rezultat != null) PastilaRezultat(a),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(a.titlu, style: TextStyle(fontSize: 13, height: 1.4, color: D.textMediu)),
                    const SizedBox(height: 6),
                    _Pastila(widget.g.domenii.join(', '), culoare: _auriuText, fundal: _auriuMoale),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RezumatProcedurale extends StatelessWidget {
  final List<TermenSalvat> termene;
  final VoidCallback? onCalculator;
  const RezumatProcedurale(this.termene, {super.key, this.onCalculator});

  @override
  Widget build(BuildContext context) => Panou(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _AntetPanou(
          'Termene procedurale',
          pastila: _Pastila(
            '${termene.length}',
            culoare: D.rosu,
            fundal: temaNoapte ? const Color(0xFF3A1717) : const Color(0xFFFDECEB),
          ),
          legatura: 'Calculator',
          onLegatura: onCalculator,
        ),
        for (final (i, t) in termene.indexed) ...[
          if (i > 0) Divider(height: 1, color: D.linieFina),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 13, 20, 13),
            child: Row(
              children: [
                Container(
                  width: 46,
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  decoration: BoxDecoration(
                    color: temaNoapte ? const Color(0xFF3A1717) : const Color(0xFFFFF5F3),
                    border: Border.all(
                      color: temaNoapte ? const Color(0xFF6B2A2A) : const Color(0xFFF3C4BD),
                      width: 1.5,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    children: [
                      Text(
                        '${t.ultimaZi.day}',
                        style: TextStyle(
                          fontSize: 17,
                          height: 1.1,
                          fontWeight: FontWeight.w700,
                          color: D.rosu,
                        ),
                      ),
                      Text(
                        _luniScurte[t.ultimaZi.month - 1],
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: .5,
                          color: D.rosu,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.act,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: D.text),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          if (t.numarDosar.isNotEmpty) 'dosar ${t.numarDosar}',
                          'ultima zi ${dataCuZi(t.ultimaZi)}',
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: D.textSecundar),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    ),
  );
}
