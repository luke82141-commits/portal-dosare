import 'package:flutter/material.dart';

import '../screens/sincronizare_calendar_screen.dart';
import '../services/biblioteca_service.dart';
import '../services/culori_service.dart';
import '../services/termene_procedurale_service.dart' show sarbatoriLegale;
import '../utils/calendar.dart';
import 'date_desktop.dart' show partiDouaRanduri;
import 'shell_desktop.dart';
import 'stil.dart';

enum _Vedere { zi, saptamana, luna, an }

const _zileScurte = ['LUN', 'MAR', 'MIE', 'JOI', 'VIN', 'SÂM', 'DUM'];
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

Color get _fundalSarbatoare => temaNoapte ? const Color(0xFF3A1E2C) : const Color(0xFFFDE7EF);
Color get _textSarbatoare => temaNoapte ? const Color(0xFFF2A7C3) : const Color(0xFFB4235A);
Color get _hasuraSarbatoare => temaNoapte ? const Color(0x0AF2A7C3) : const Color(0x0AB4235A);
Color get _fundalWeekend => temaNoapte ? const Color(0xFF121722) : const Color(0xFFFAFAFC);
Color get _link => temaNoapte ? const Color(0xFF8FA8FF) : D.navy;
Color get _chipTermen => temaNoapte ? const Color(0xFF1C2331) : const Color(0xFFF3F5FA);

String? _sarbatoare(DateTime zi) => sarbatoriLegale(zi.year)[DateUtils.dateOnly(zi)];

/// Calendarul termenelor pe site: lună cu sărbătorile legale marcate, plus
/// panoul zilei alese și următoarele zile nelucrătoare.
class CalendarDesktop extends StatefulWidget {
  final DateTime? azi;
  const CalendarDesktop({super.key, this.azi});

  @override
  State<CalendarDesktop> createState() => _CalendarDesktopState();
}

class _CalendarDesktopState extends State<CalendarDesktop> {
  _Vedere _vedere = _Vedere.luna;
  late DateTime _focus = _azi;
  late DateTime _ales = _azi;

  DateTime get _azi => DateUtils.dateOnly(widget.azi ?? DateTime.now());

  void _muta(int pas) => setState(() {
    final f = _focus;
    _focus = switch (_vedere) {
      _Vedere.zi => DateTime(f.year, f.month, f.day + pas),
      _Vedere.saptamana => DateTime(f.year, f.month, f.day + 7 * pas),
      _Vedere.luna => DateTime(f.year, f.month + pas),
      _Vedere.an => DateTime(f.year + pas, f.month),
    };
    if (_vedere == _Vedere.zi) _ales = _focus;
  });

  String get _titlu {
    final f = _focus;
    String luna(int m) => lunileAnului[m - 1].toLowerCase();
    String scurt(int m) => '${lunileAnului[m - 1].substring(0, 3).toLowerCase()}.';
    switch (_vedere) {
      case _Vedere.zi:
        return '${zileleSaptamanii[f.weekday - 1]}, ${f.day} ${luna(f.month)} ${f.year}';
      case _Vedere.saptamana:
        final s = inceputSaptamana(f);
        final d = DateTime(s.year, s.month, s.day + 6);
        if (s.month == d.month) return '${s.day} – ${d.day} ${scurt(s.month)} ${d.year}';
        return '${s.day} ${scurt(s.month)} – ${d.day} ${scurt(d.month)} ${d.year}';
      case _Vedere.luna:
        return '${lunileAnului[f.month - 1]} ${f.year}';
      case _Vedere.an:
        return '${f.year}';
    }
  }

  void _alege(DateTime zi) => setState(() => _ales = zi);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([BibliotecaService.instance, CuloriDosareService.instance]),
      builder: (context, _) {
        final termene = termenePeZile([
          for (final s in BibliotecaService.instance.dosare) s.dosar,
        ], culoare: CuloriDosareService.instance.culoare);
        for (final l in termene.values) {
          l.sort((a, b) => (a.minut ?? 9999).compareTo(b.minut ?? 9999));
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(32, 28, 32, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AntetPagina(
                'Calendar',
                sub: 'Termenele dosarelor urmărite',
                actiuni: [
                  Buton(
                    'Google Calendar și .ics',
                    icon: Icons.event_repeat,
                    onPressed: () => Navigator.of(
                      context,
                    ).push(MaterialPageRoute(builder: (_) => const SincronizareCalendarScreen())),
                  ),
                ],
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Panou(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _antet(),
                          Divider(height: 1, color: D.linie),
                          switch (_vedere) {
                            _Vedere.luna => _Luna(
                              luna: _focus,
                              termene: termene,
                              azi: _azi,
                              ales: _ales,
                              onZi: _alege,
                            ),
                            _Vedere.saptamana => _Saptamana(
                              start: inceputSaptamana(_focus),
                              termene: termene,
                              azi: _azi,
                              ales: _ales,
                              onZi: _alege,
                            ),
                            _Vedere.zi => _Zi(zi: _focus, termene: termene[_focus] ?? const []),
                            _Vedere.an => _An(
                              an: _focus.year,
                              termene: termene,
                              azi: _azi,
                              onLuna: (l) => setState(() {
                                _vedere = _Vedere.luna;
                                _focus = l;
                              }),
                            ),
                          },
                          if (_vedere != _Vedere.zi) _legenda(),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 20),
                  SizedBox(
                    width: 270,
                    child: _PanouZi(zi: _ales, azi: _azi, termene: termene[_ales] ?? const []),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _antet() {
    Widget sageata(IconData i, String t, int pas) => Tooltip(
      message: t,
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: () => _muta(pas),
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: D.linie),
          ),
          child: Icon(i, size: 20, color: D.textSecundar),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
      child: Row(
        children: [
          sageata(Icons.chevron_left, 'Înapoi', -1),
          const SizedBox(width: 8),
          sageata(Icons.chevron_right, 'Înainte', 1),
          const SizedBox(width: 16),
          Flexible(
            child: Text(
              _titlu,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: D.text),
            ),
          ),
          const SizedBox(width: 12),
          Buton(
            'Azi',
            mic: true,
            onPressed: () => setState(() {
              _focus = _azi;
              _ales = _azi;
            }),
          ),
          const Spacer(),
          _Comutator(
            ales: _vedere,
            onAles: (v) => setState(() {
              _vedere = v;
              if (v == _Vedere.zi || v == _Vedere.saptamana) _focus = _ales;
            }),
          ),
        ],
      ),
    );
  }

  Widget _legenda() {
    Widget patrat(Color c, {Color? margine}) => Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        color: c,
        borderRadius: BorderRadius.circular(3),
        border: margine == null ? null : Border.all(color: margine),
      ),
    );
    Widget element(Widget p, String t) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        p,
        const SizedBox(width: 7),
        Text(t, style: stilMic),
      ],
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: D.linie)),
      ),
      child: Wrap(
        spacing: 20,
        children: [
          element(patrat(_fundalSarbatoare), 'Sărbătoare legală'),
          element(patrat(_fundalWeekend, margine: D.linie), 'Weekend'),
          element(patrat(D.buton), 'Azi'),
        ],
      ),
    );
  }
}

class _Comutator extends StatelessWidget {
  final _Vedere ales;
  final ValueChanged<_Vedere> onAles;
  const _Comutator({required this.ales, required this.onAles});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: D.linie),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (v, t) in [
            (_Vedere.zi, 'Zi'),
            (_Vedere.saptamana, 'Săptămână'),
            (_Vedere.luna, 'Lună'),
            (_Vedere.an, 'An'),
          ])
            InkWell(
              onTap: () => onAles(v),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                color: v == ales ? D.soft : Colors.transparent,
                child: Text(
                  t,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: v == ales
                        ? (temaNoapte ? const Color(0xFFA9BCFF) : D.navy)
                        : D.textSecundar,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Hașură discretă pe zilele de sărbătoare.
class _Hasura extends CustomPainter {
  final Color culoare;
  const _Hasura(this.culoare);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = culoare
      ..strokeWidth = 5;
    for (double x = -size.height; x < size.width; x += 13) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), p);
    }
  }

  @override
  bool shouldRepaint(_Hasura old) => old.culoare != culoare;
}

class _PastilaSarbatoare extends StatelessWidget {
  final String text;
  const _PastilaSarbatoare(this.text);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(color: _fundalSarbatoare, borderRadius: BorderRadius.circular(8)),
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: _textSarbatoare),
    ),
  );
}

class _ChipTermen extends StatefulWidget {
  final Termen t;
  final bool cuInstanta;
  final bool cuOra;
  const _ChipTermen(this.t, {this.cuInstanta = false, this.cuOra = true});

  @override
  State<_ChipTermen> createState() => _ChipTermenState();
}

class _ChipTermenState extends State<_ChipTermen> {
  bool _peste = false;

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final ora = t.ora.trim();
    return Tooltip(
      message: '${t.dosar.numar} · ${t.dosar.instanta}${ora.isEmpty ? '' : ' · ora $ora'}',
      waitDuration: const Duration(milliseconds: 400),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _peste = true),
        onExit: (_) => setState(() => _peste = false),
        child: GestureDetector(
          onTap: () => NavigareDesktop.of(context).deschideDosar(t.dosar),
          child: Container(
            margin: const EdgeInsets.only(bottom: 3),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: _peste ? D.soft : _chipTermen,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(color: t.culoare, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 5),
                    if (ora.isNotEmpty && widget.cuOra) ...[
                      Text(
                        ora,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: D.textSecundar,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 5),
                    ],
                    Expanded(
                      child: Text(
                        t.dosar.numar,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: D.text,
                        ),
                      ),
                    ),
                  ],
                ),
                if (widget.cuInstanta)
                  Padding(
                    padding: const EdgeInsets.only(left: 12, top: 1),
                    child: Text(
                      t.dosar.instanta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: stilMic.copyWith(fontSize: 11),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// O zi din grilă (lună sau săptămână).
class _Celula extends StatelessWidget {
  final DateTime zi;
  final List<Termen> termene;
  final bool inLuna;
  final bool azi;
  final bool ales;
  final int maxim;
  final double? inaltime;
  final bool cuInstanta;
  final VoidCallback onTap;
  const _Celula({
    required this.zi,
    required this.termene,
    required this.inLuna,
    required this.azi,
    required this.ales,
    required this.maxim,
    required this.onTap,
    this.inaltime,
    this.cuInstanta = false,
  });

  @override
  Widget build(BuildContext context) {
    final sarb = _sarbatoare(zi);
    final weekend = zi.weekday >= 6;
    final rest = termene.length - maxim;
    Widget continut = Padding(
      padding: const EdgeInsets.fromLTRB(6, 7, 6, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: azi ? D.buton : null, shape: BoxShape.circle),
                child: Text(
                  '${zi.day}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: azi
                        ? Colors.white
                        : inLuna
                        ? D.textMediu
                        : D.gri.withValues(alpha: 0.6),
                  ),
                ),
              ),
              if (sarb != null) ...[
                const SizedBox(width: 5),
                Flexible(child: _PastilaSarbatoare(sarb)),
              ],
            ],
          ),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (context, c) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final t in termene.take(maxim))
                  Opacity(
                    opacity: inLuna ? 1 : 0.55,
                    child: _ChipTermen(t, cuInstanta: cuInstanta, cuOra: c.maxWidth >= 150),
                  ),
              ],
            ),
          ),
          if (rest > 0)
            Padding(
              padding: const EdgeInsets.only(left: 6, top: 1),
              child: Text(
                '+$rest ${rest == 1 ? 'dosar' : 'dosare'}',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: _link),
              ),
            ),
        ],
      ),
    );
    return InkWell(
      onTap: onTap,
      child: Container(
        height: inaltime,
        decoration: BoxDecoration(
          color: ales && !azi
              ? D.soft.withValues(alpha: 0.5)
              : weekend
              ? _fundalWeekend
              : null,
          border: Border(
            right: BorderSide(color: D.linieFina),
            bottom: BorderSide(color: D.linieFina),
          ),
        ),
        foregroundDecoration: ales
            ? BoxDecoration(border: Border.all(color: D.buton.withValues(alpha: 0.7), width: 1.5))
            : null,
        child: sarb == null
            ? continut
            : CustomPaint(painter: _Hasura(_hasuraSarbatoare), child: continut),
      ),
    );
  }
}

Widget _randZile() => Builder(
  builder: (context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 10),
    decoration: BoxDecoration(
      color: D.antetTabel,
      border: Border(bottom: BorderSide(color: D.linie)),
    ),
    child: Row(
      children: [
        for (final z in _zileScurte)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Text(z, style: stilAntetTabel),
            ),
          ),
      ],
    ),
  ),
);

class _Luna extends StatelessWidget {
  final DateTime luna;
  final Map<DateTime, List<Termen>> termene;
  final DateTime azi;
  final DateTime ales;
  final ValueChanged<DateTime> onZi;
  const _Luna({
    required this.luna,
    required this.termene,
    required this.azi,
    required this.ales,
    required this.onZi,
  });

  @override
  Widget build(BuildContext context) {
    final zile = zileGrilaLuna(luna);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _randZile(),
        for (var r = 0; r < zile.length ~/ 7; r++)
          Row(
            children: [
              for (final z in zile.sublist(r * 7, r * 7 + 7))
                Expanded(
                  child: _Celula(
                    zi: z,
                    termene: termene[z] ?? const [],
                    inLuna: z.month == luna.month,
                    azi: z == azi,
                    ales: z == ales,
                    maxim: 3,
                    inaltime: 132,
                    onTap: () => onZi(z),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _Saptamana extends StatelessWidget {
  final DateTime start;
  final Map<DateTime, List<Termen>> termene;
  final DateTime azi;
  final DateTime ales;
  final ValueChanged<DateTime> onZi;
  const _Saptamana({
    required this.start,
    required this.termene,
    required this.azi,
    required this.ales,
    required this.onZi,
  });

  @override
  Widget build(BuildContext context) {
    final zile = [for (var i = 0; i < 7; i++) DateTime(start.year, start.month, start.day + i)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _randZile(),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final z in zile)
                Expanded(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 420),
                    child: _Celula(
                      zi: z,
                      termene: termene[z] ?? const [],
                      inLuna: true,
                      azi: z == azi,
                      ales: z == ales,
                      maxim: 40,
                      cuInstanta: true,
                      onTap: () => onZi(z),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Zi extends StatelessWidget {
  final DateTime zi;
  final List<Termen> termene;
  const _Zi({required this.zi, required this.termene});

  @override
  Widget build(BuildContext context) {
    final sarb = _sarbatoare(zi);
    final nav = NavigareDesktop.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (sarb != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: Row(children: [_PastilaSarbatoare('Zi nelucrătoare · $sarb')]),
          ),
        Tabel(
          coloane: const ['Ora', 'Dosar', 'Părți', 'Instanța'],
          flex: const [10, 24, 34, 32],
          gol: const PanouGol(
            icon: Icons.event_available_outlined,
            titlu: 'Niciun termen în această zi',
            text: 'Alege altă zi din săgeți sau din vederea pe lună.',
          ),
          onRand: (i) => nav.deschideDosar(termene[i].dosar),
          randuri: [
            for (final t in termene)
              () {
                final (p1, p2) = partiDouaRanduri(t.dosar);
                return <Widget>[
                  DouaRanduri(textRand(t.ora.isEmpty ? '—' : t.ora, ingrosat: true), null),
                  DouaRanduri(Text(t.dosar.numar, style: stilNumar), t.dosar.obiect),
                  DouaRanduri(textRand(p1), p2),
                  DouaRanduri(
                    textRand(t.dosar.instanta),
                    t.sedinta.complet.isEmpty ? null : 'Complet ${t.sedinta.complet}',
                  ),
                ];
              }(),
          ],
        ),
      ],
    );
  }
}

class _An extends StatelessWidget {
  final int an;
  final Map<DateTime, List<Termen>> termene;
  final DateTime azi;
  final ValueChanged<DateTime> onLuna;
  const _An({required this.an, required this.termene, required this.azi, required this.onLuna});

  @override
  Widget build(BuildContext context) {
    Widget luna(int m) {
      final prima = DateTime(an, m);
      final zile = zileGrilaLuna(prima);
      final total = [
        for (final z in zile)
          if (z.month == m) ...(termene[z] ?? const []),
      ].length;
      return InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => onLuna(prima),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    lunileAnului[m - 1],
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: D.text),
                  ),
                  const Spacer(),
                  if (total > 0) Text('$total termene', style: stilMic.copyWith(fontSize: 11.5)),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final z in _zileScurte)
                    Expanded(
                      child: Center(
                        child: Text(z.substring(0, 1), style: stilMic.copyWith(fontSize: 10.5)),
                      ),
                    ),
                ],
              ),
              for (var r = 0; r < zile.length ~/ 7; r++)
                Row(
                  children: [
                    for (final z in zile.sublist(r * 7, r * 7 + 7))
                      Expanded(
                        child: z.month != m
                            ? const SizedBox(height: 26)
                            : Builder(
                                builder: (_) {
                                  final n = termene[z]?.length ?? 0;
                                  final s = _sarbatoare(z) != null;
                                  final eAzi = z == azi;
                                  return Tooltip(
                                    message: [
                                      if (_sarbatoare(z) case final x?) x,
                                      if (n > 0) '$n ${n == 1 ? 'termen' : 'termene'}',
                                    ].join(' · '),
                                    child: Container(
                                      height: 26,
                                      margin: const EdgeInsets.all(1),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: eAzi
                                            ? D.buton
                                            : s
                                            ? _fundalSarbatoare
                                            : n > 0
                                            ? D.soft
                                            : null,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        '${z.day}',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: n > 0 || s || eAzi
                                              ? FontWeight.w700
                                              : FontWeight.w400,
                                          color: eAzi
                                              ? Colors.white
                                              : s
                                              ? _textSarbatoare
                                              : n > 0
                                              ? _link
                                              : z.weekday >= 6
                                              ? D.gri
                                              : D.textMediu,
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          for (var r = 0; r < 3; r++)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [for (var c = 0; c < 4; c++) Expanded(child: luna(r * 4 + c + 1))],
            ),
        ],
      ),
    );
  }
}

/// Panoul din dreapta: termenele zilei alese și zilele nelucrătoare care urmează.
class _PanouZi extends StatelessWidget {
  final DateTime zi;
  final DateTime azi;
  final List<Termen> termene;
  const _PanouZi({required this.zi, required this.azi, required this.termene});

  @override
  Widget build(BuildContext context) {
    final nav = NavigareDesktop.of(context);
    final titlu =
        '${zileleSaptamanii[zi.weekday - 1]}, ${zi.day} ${lunileAnului[zi.month - 1].toLowerCase()}';
    final sarb = _sarbatoare(zi);
    final urmatoare = <(DateTime, String)>[];
    for (final a in [azi.year, azi.year + 1]) {
      for (final e in sarbatoriLegale(a).entries) {
        if (!e.key.isBefore(azi)) urmatoare.add((e.key, e.value));
      }
    }
    urmatoare.sort((a, b) => a.$1.compareTo(b.$1));

    return Panou(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titlu,
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: D.text),
                ),
                const SizedBox(height: 3),
                Text(
                  termene.isEmpty
                      ? 'Niciun termen'
                      : '${termene.length} ${termene.length == 1 ? 'termen' : 'termene'}',
                  style: stilMic,
                ),
                if (sarb != null) ...[const SizedBox(height: 8), _PastilaSarbatoare(sarb)],
              ],
            ),
          ),
          for (final t in termene)
            InkWell(
              onTap: () => nav.deschideDosar(t.dosar),
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: D.linieFina)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 50,
                      child: Text(
                        t.ora.isEmpty ? '—' : t.ora,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: D.textSecundar,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t.dosar.numar, style: stilNumar),
                          const SizedBox(height: 2),
                          Text(
                            partiDouaRanduri(t.dosar).$1,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13.5, color: D.text),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            [
                              t.dosar.instanta,
                              if (t.sedinta.complet.isNotEmpty) t.sedinta.complet,
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: stilMic,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Container(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: D.linie)),
            ),
            child: Text(
              'Zile nelucrătoare',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: D.text),
            ),
          ),
          for (final (z, nume) in urmatoare.take(4))
            Container(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: D.linieFina)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: _fundalSarbatoare,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '${z.day}',
                          style: TextStyle(
                            fontSize: 16,
                            height: 1,
                            fontWeight: FontWeight.w700,
                            color: _textSarbatoare,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _luniScurte[z.month - 1],
                          style: TextStyle(
                            fontSize: 9.5,
                            letterSpacing: 0.8,
                            fontWeight: FontWeight.w700,
                            color: _textSarbatoare.withValues(alpha: 0.8),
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
                          nume[0].toUpperCase() + nume.substring(1),
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: D.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(zileleSaptamanii[z.weekday - 1], style: stilMic),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
