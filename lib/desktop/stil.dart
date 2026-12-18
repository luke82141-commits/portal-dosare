import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

export '../theme/app_theme.dart' show temaNoapte;

/// Versiunea pentru calculator (site, ecran lat): culori și piese comune,
/// după machetele aprobate (site-web/machete).
abstract final class D {
  static Color get navy => AppColors.primary;
  static Color get buton => AppColors.butonPlin;
  static Color get panou => temaNoapte ? const Color(0xFF151B27) : Colors.white;
  static Color get antetTabel => temaNoapte ? const Color(0xFF121824) : const Color(0xFFFAFBFC);
  static Color get hover => temaNoapte ? const Color(0xFF1A2130) : const Color(0xFFF8F9FC);
  static Color get gri => temaNoapte ? const Color(0xFF6B7487) : const Color(0xFF9CA3AF);
  static Color get iconMeniu => temaNoapte ? const Color(0xFFC3C9D6) : const Color(0xFF4B5563);
  static Color get fundal => temaNoapte ? const Color(0xFF0E131D) : const Color(0xFFF6F7FB);
  static Color get linie => temaNoapte ? const Color(0xFF273042) : const Color(0xFFE6E8EF);
  static Color get linieFina => temaNoapte ? const Color(0xFF1F2735) : const Color(0xFFF0F1F5);
  static Color get text => temaNoapte ? const Color(0xFFE5E8EF) : const Color(0xFF111827);
  static Color get textSecundar => temaNoapte ? const Color(0xFF98A1B3) : const Color(0xFF6B7280);
  static Color get textMediu => temaNoapte ? const Color(0xFFC3C9D6) : const Color(0xFF374151);
  static Color get soft => temaNoapte ? const Color(0xFF1E2A4A) : const Color(0xFFEEF2FF);
  static Color get auriu => AppColors.accent;
  static Color get verde => temaNoapte ? const Color(0xFF4ADE9B) : const Color(0xFF0F8A5F);
  static Color get portocaliu => temaNoapte ? const Color(0xFFF5B454) : const Color(0xFFB45309);
  static Color get rosu => temaNoapte ? const Color(0xFFF87171) : const Color(0xFFB42318);

  /// Lățimea de la care se folosește versiunea pentru calculator.
  static const latimeMinima = 1024.0;
}

/// Tema versiunii pentru calculator: aceeași ca pe telefon, cu fontul Inter.
ThemeData temaDesktop(ThemeData baza) => baza.copyWith(
  textTheme: baza.textTheme.apply(fontFamily: 'Inter'),
  primaryTextTheme: baza.primaryTextTheme.apply(fontFamily: 'Inter'),
  scaffoldBackgroundColor: D.fundal,
);

TextStyle get stilTitlu => TextStyle(
  fontFamily: 'Inter',
  fontSize: 24,
  fontWeight: FontWeight.w700,
  color: D.text,
  letterSpacing: -0.2,
);
TextStyle get stilSub => TextStyle(fontFamily: 'Inter', fontSize: 14, color: D.textSecundar);
TextStyle get stilMic => TextStyle(fontFamily: 'Inter', fontSize: 12.5, color: D.textSecundar);
TextStyle get stilNumar => TextStyle(
  fontFamily: 'Inter',
  fontWeight: FontWeight.w600,
  color: D.navy,
  fontFeatures: [FontFeature.tabularFigures()],
);
TextStyle get stilAntetTabel => TextStyle(
  fontFamily: 'Inter',
  fontSize: 11.5,
  fontWeight: FontWeight.w600,
  letterSpacing: 0.6,
  color: D.textSecundar,
);

/// Panou alb cu margine fină.
class Panou extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  const Panou({super.key, required this.child, this.padding});

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: D.panou,
      border: Border.all(color: D.linie),
      borderRadius: BorderRadius.circular(14),
    ),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

/// Antetul unui panou: titlu și, opțional, o legătură în dreapta.
class AntetPanou extends StatelessWidget {
  final String titlu;
  final String? legatura;
  final VoidCallback? onLegatura;
  final Widget? dreapta;

  /// Lângă titlu (ex. „● 2 actualizate azi”).
  final Widget? langa;
  const AntetPanou(
    this.titlu, {
    super.key,
    this.legatura,
    this.onLegatura,
    this.dreapta,
    this.langa,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: D.linie)),
    ),
    child: Row(
      children: [
        Text(titlu, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        if (langa != null) ...[const SizedBox(width: 12), langa!],
        const Spacer(),
        ?dreapta,
        if (legatura != null) TextButton(onPressed: onLegatura, child: Text('$legatura →')),
      ],
    ),
  );
}

enum TipEticheta { albastru, verde, galben, rosu, gri }

/// Pastilă colorată (stadiu, tip de schimbare).
class Eticheta extends StatelessWidget {
  final String text;
  final TipEticheta tip;
  final double? latime;
  const Eticheta(this.text, {super.key, this.tip = TipEticheta.albastru, this.latime});

  @override
  Widget build(BuildContext context) {
    final (fundal, culoare) = switch (tip) {
      TipEticheta.albastru => (D.soft, D.navy),
      TipEticheta.verde => (
        temaNoapte ? const Color(0xFF0F2E22) : const Color(0xFFECFDF5),
        D.verde,
      ),
      TipEticheta.galben => (
        temaNoapte ? const Color(0xFF33240C) : const Color(0xFFFFFBEB),
        D.portocaliu,
      ),
      TipEticheta.rosu => (temaNoapte ? const Color(0xFF3A1717) : const Color(0xFFFEF2F2), D.rosu),
      TipEticheta.gri => (
        temaNoapte ? const Color(0xFF222A38) : const Color(0xFFF3F4F6),
        D.iconMeniu,
      ),
    };
    return Container(
      width: latime,
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: fundal, borderRadius: BorderRadius.circular(20)),
      child: Text(
        text,
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: culoare),
      ),
    );
  }
}

/// Eticheta stadiului procesual al unui dosar.
Eticheta etichetaStadiu(String stadiu) {
  final s = stadiu.toLowerCase();
  final tip = s.contains('apel') || s.contains('recurs') || s.contains('contesta')
      ? TipEticheta.galben
      : s.isEmpty
      ? TipEticheta.gri
      : TipEticheta.albastru;
  return Eticheta(stadiu.isEmpty ? '—' : stadiu, tip: tip);
}

/// Buton principal (albastru) sau secundar (alb, cu margine).
class Buton extends StatelessWidget {
  final String text;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool principal;
  final bool mic;
  const Buton(
    this.text, {
    super.key,
    this.icon,
    this.onPressed,
    this.principal = false,
    this.mic = false,
  });

  @override
  Widget build(BuildContext context) {
    final stil = ButtonStyle(
      padding: WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: mic ? 12 : 16, vertical: mic ? 10 : 16),
      ),
      shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(9))),
      textStyle: const WidgetStatePropertyAll(
        TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600, fontSize: 13.5),
      ),
      visualDensity: VisualDensity.compact,
    );
    // Textul butonului nu se rupe pe două rânduri („Urmăre/ște”).
    final eticheta = Text(text, maxLines: 1, softWrap: false, overflow: TextOverflow.fade);
    if (principal) {
      return icon == null
          ? FilledButton(onPressed: onPressed, style: stil, child: eticheta)
          : FilledButton.icon(
              onPressed: onPressed,
              style: stil,
              icon: Icon(icon, size: 18),
              label: eticheta,
            );
    }
    final secundar = stil.copyWith(
      foregroundColor: WidgetStatePropertyAll(D.textMediu),
      backgroundColor: WidgetStatePropertyAll(D.panou),
      side: WidgetStatePropertyAll(BorderSide(color: D.linie)),
    );
    return icon == null
        ? OutlinedButton(onPressed: onPressed, style: secundar, child: eticheta)
        : OutlinedButton.icon(
            onPressed: onPressed,
            style: secundar,
            icon: Icon(icon, size: 18),
            label: eticheta,
          );
  }
}

/// Antetul unei pagini: titlu, subtitlu și butoane în dreapta.
class AntetPagina extends StatelessWidget {
  final String titlu;
  final String? sub;
  final List<Widget> actiuni;
  final Widget? deasupra;
  const AntetPagina(this.titlu, {super.key, this.sub, this.actiuni = const [], this.deasupra});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ?deasupra,
              Text(titlu, style: stilTitlu),
              if (sub != null) ...[const SizedBox(height: 4), Text(sub!, style: stilSub)],
            ],
          ),
        ),
        for (final (i, a) in actiuni.indexed) ...[if (i > 0) const SizedBox(width: 10), a],
      ],
    ),
  );
}

/// Tabel simplu: antet gri și rânduri cu linii fine, cu clic pe rând.
class Tabel extends StatelessWidget {
  final List<String> coloane;
  final List<int> flex;
  final List<List<Widget>> randuri;
  final void Function(int)? onRand;
  final Widget? gol;

  /// Rândurile schimbate de curând: bară aurie și fundal cald (macheta 12).
  /// true = în ultimele 24 h, false = în ultimele 3 zile, null = nimic.
  final bool? Function(int)? proaspat;

  /// Celule de antet care înlocuiesc textul primelor coloane (ex. o bifă).
  final List<Widget> antet;
  const Tabel({
    super.key,
    this.antet = const [],
    required this.coloane,
    required this.flex,
    required this.randuri,
    this.onRand,
    this.gol,
    this.proaspat,
  });

  Widget _rand(List<Widget> celule) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final (i, c) in celule.indexed)
        Expanded(
          flex: flex[i],
          child: Padding(padding: const EdgeInsets.only(right: 16), child: c),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Container(
        color: D.antetTabel,
        padding: const EdgeInsets.fromLTRB(20, 10, 4, 10),
        child: _rand([
          for (final (i, c) in coloane.indexed)
            i < antet.length ? antet[i] : Text(c.toUpperCase(), style: stilAntetTabel),
        ]),
      ),
      Divider(height: 1, color: D.linie),
      if (randuri.isEmpty && gol != null) gol!,
      for (final (i, r) in randuri.indexed) ...[
        if (i > 0) Divider(height: 1, color: D.linieFina),
        RandProaspat(
          nivel: proaspat?.call(i),
          child: InkWell(
            onTap: onRand == null ? null : () => onRand!(i),
            hoverColor: D.hover,
            child: Padding(padding: const EdgeInsets.fromLTRB(20, 13, 4, 13), child: _rand(r)),
          ),
        ),
      ],
    ],
  );
}

/// Culorile evidențierii „schimbat de curând” (macheta 12).
Color get culoareProaspat => temaNoapte ? const Color(0xFFF5B454) : const Color(0xFFD97706);

/// Fundal cald + bară în stânga pentru un rând schimbat de curând.
/// [nivel]: true = ultimele 24 h, false = ultimele 3 zile (doar bară stinsă).
class RandProaspat extends StatelessWidget {
  final bool? nivel;
  final Widget child;
  const RandProaspat({super.key, required this.nivel, required this.child});

  @override
  Widget build(BuildContext context) {
    final n = nivel;
    if (n == null) return child;
    final c = culoareProaspat;
    return Stack(
      children: [
        if (n)
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    c.withValues(alpha: temaNoapte ? 0.085 : 0.09),
                    c.withValues(alpha: 0.035),
                    c.withValues(alpha: 0),
                  ],
                  stops: const [0, 0.6, 1],
                ),
              ),
            ),
          ),
        child,
        Positioned(
          left: 0,
          top: 8,
          bottom: 8,
          child: Container(
            width: 3,
            decoration: BoxDecoration(
              color: n ? c : c.withValues(alpha: 0.35),
              borderRadius: const BorderRadius.horizontal(right: Radius.circular(3)),
            ),
          ),
        ),
      ],
    );
  }
}

/// Pastila „Soluție nouă · acum 25 min” (caldă) sau „Document nou · ieri” (gri).
class PastilaProaspata extends StatelessWidget {
  final String text;
  final bool azi;
  const PastilaProaspata(this.text, {super.key, required this.azi});

  @override
  Widget build(BuildContext context) {
    final fundal = azi
        ? (temaNoapte ? const Color(0xFF33240C) : const Color(0xFFFFF4DC))
        : (temaNoapte ? const Color(0xFF222A38) : const Color(0xFFF3F4F6));
    final scris = azi
        ? (temaNoapte ? const Color(0xFFF5B454) : const Color(0xFF9A5B05))
        : (temaNoapte ? const Color(0xFFC3C9D6) : const Color(0xFF4B5563));
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 3, 9, 3),
      decoration: BoxDecoration(color: fundal, borderRadius: BorderRadius.circular(11)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (azi) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: culoareProaspat, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: scris),
            ),
          ),
        ],
      ),
    );
  }
}

/// Două rânduri: text principal și unul secundar, mai mic.
class DouaRanduri extends StatelessWidget {
  final Widget sus;
  final String? jos;
  const DouaRanduri(this.sus, this.jos, {super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      sus,
      if (jos != null && jos!.isNotEmpty) ...[
        const SizedBox(height: 2),
        Text(jos!, style: stilMic, maxLines: 2, overflow: TextOverflow.ellipsis),
      ],
    ],
  );
}

Widget textRand(String t, {bool ingrosat = false}) => Text(
  t,
  maxLines: 2,
  overflow: TextOverflow.ellipsis,
  style: TextStyle(
    fontSize: 14,
    fontWeight: ingrosat ? FontWeight.w600 : FontWeight.w400,
    color: D.text,
  ),
);

/// Mesaj în mijlocul unui panou gol.
class PanouGol extends StatelessWidget {
  final IconData icon;
  final String titlu;
  final String text;
  final Widget? actiune;
  const PanouGol({
    super.key,
    required this.icon,
    required this.titlu,
    required this.text,
    this.actiune,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
    child: Column(
      children: [
        Icon(icon, size: 36, color: D.textSecundar),
        const SizedBox(height: 12),
        Text(titlu, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(text, style: stilSub, textAlign: TextAlign.center),
        if (actiune != null) ...[const SizedBox(height: 16), actiune!],
      ],
    ),
  );
}

const _zile = ['Lun', 'Mar', 'Mie', 'Joi', 'Vin', 'Sâm', 'Dum'];
const _luni = [
  'ian.',
  'feb.',
  'mar.',
  'apr.',
  'mai',
  'iun.',
  'iul.',
  'aug.',
  'sep.',
  'oct.',
  'nov.',
  'dec.',
];

/// „Azi”, „Mâine”, „Vin 18 dec.”.
String ziScurta(DateTime d, {DateTime? acum}) {
  final azi = DateUtils.dateOnly(acum ?? DateTime.now());
  final zi = DateUtils.dateOnly(d);
  final dif = zi.difference(azi).inDays;
  if (dif == 0) return 'Azi';
  if (dif == 1) return 'Mâine';
  return '${_zile[zi.weekday - 1]} ${zi.day} ${_luni[zi.month - 1]}';
}

String dataScurta(DateTime? d) => d == null
    ? '—'
    : '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

/// „acum 2 ore”, „ieri”, „12.11.2026”.
String candRelativ(DateTime d, {DateTime? acum}) {
  final a = acum ?? DateTime.now();
  final dif = a.difference(d);
  if (dif.inMinutes < 1) return 'acum';
  if (dif.inMinutes < 60) return 'acum ${dif.inMinutes} min';
  if (dif.inHours < 24 && DateUtils.isSameDay(a, d)) {
    return dif.inHours == 1 ? 'acum o oră' : 'acum ${dif.inHours} ore';
  }
  if (DateUtils.isSameDay(a.subtract(const Duration(days: 1)), d)) return 'ieri';
  return dataScurta(d);
}

/// Text pe un rând; dacă nu încape, arată textul întreg la hover.
class TextTaiat extends StatelessWidget {
  final String text;
  final TextStyle? style;
  const TextTaiat(this.text, {super.key, this.style});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final stil = DefaultTextStyle.of(context).style.merge(style);
      final p = TextPainter(
        text: TextSpan(text: text, style: stil),
        maxLines: 1,
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: c.maxWidth);
      final taiat = p.didExceedMaxLines;
      p.dispose();
      final t = Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: style);
      return taiat
          ? Tooltip(message: text, waitDuration: const Duration(milliseconds: 300), child: t)
          : t;
    },
  );
}
