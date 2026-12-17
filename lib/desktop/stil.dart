import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Versiunea pentru calculator (site, ecran lat): culori și piese comune,
/// după machetele aprobate (site-web/machete).
abstract final class D {
  static const navy = AppColors.primary;
  static const fundal = Color(0xFFF6F7FB);
  static const linie = Color(0xFFE6E8EF);
  static const linieFina = Color(0xFFF0F1F5);
  static const text = Color(0xFF111827);
  static const textSecundar = Color(0xFF6B7280);
  static const textMediu = Color(0xFF374151);
  static const soft = Color(0xFFEEF2FF);
  static const auriu = AppColors.accent;
  static const verde = Color(0xFF0F8A5F);
  static const portocaliu = Color(0xFFB45309);
  static const rosu = Color(0xFFB42318);

  /// Lățimea de la care se folosește versiunea pentru calculator.
  static const latimeMinima = 1024.0;
}

/// Tema versiunii pentru calculator: aceeași ca pe telefon, cu fontul Inter.
ThemeData temaDesktop(ThemeData baza) => baza.copyWith(
  textTheme: baza.textTheme.apply(fontFamily: 'Inter'),
  primaryTextTheme: baza.primaryTextTheme.apply(fontFamily: 'Inter'),
  scaffoldBackgroundColor: D.fundal,
);

const stilTitlu = TextStyle(
  fontFamily: 'Inter',
  fontSize: 24,
  fontWeight: FontWeight.w700,
  color: D.text,
  letterSpacing: -0.2,
);
const stilSub = TextStyle(fontFamily: 'Inter', fontSize: 14, color: D.textSecundar);
const stilMic = TextStyle(fontFamily: 'Inter', fontSize: 12.5, color: D.textSecundar);
const stilNumar = TextStyle(
  fontFamily: 'Inter',
  fontWeight: FontWeight.w600,
  color: D.navy,
  fontFeatures: [FontFeature.tabularFigures()],
);
const stilAntetTabel = TextStyle(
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
      color: Colors.white,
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
  const AntetPanou(this.titlu, {super.key, this.legatura, this.onLegatura, this.dreapta});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
    decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: D.linie))),
    child: Row(
      children: [
        Text(titlu, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        const Spacer(),
        ?dreapta,
        if (legatura != null)
          TextButton(onPressed: onLegatura, child: Text('$legatura →')),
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
      TipEticheta.verde => (const Color(0xFFECFDF5), D.verde),
      TipEticheta.galben => (const Color(0xFFFFFBEB), D.portocaliu),
      TipEticheta.rosu => (const Color(0xFFFEF2F2), D.rosu),
      TipEticheta.gri => (const Color(0xFFF3F4F6), const Color(0xFF4B5563)),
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
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      ),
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
      foregroundColor: const WidgetStatePropertyAll(D.textMediu),
      backgroundColor: const WidgetStatePropertyAll(Colors.white),
      side: const WidgetStatePropertyAll(BorderSide(color: D.linie)),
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
              if (sub != null) ...[
                const SizedBox(height: 4),
                Text(sub!, style: stilSub),
              ],
            ],
          ),
        ),
        for (final (i, a) in actiuni.indexed) ...[
          if (i > 0) const SizedBox(width: 10),
          a,
        ],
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
  const Tabel({
    super.key,
    required this.coloane,
    required this.flex,
    required this.randuri,
    this.onRand,
    this.gol,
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
        color: const Color(0xFFFAFBFC),
        padding: const EdgeInsets.fromLTRB(20, 10, 4, 10),
        child: _rand([
          for (final c in coloane) Text(c.toUpperCase(), style: stilAntetTabel),
        ]),
      ),
      const Divider(height: 1, color: D.linie),
      if (randuri.isEmpty && gol != null) gol!,
      for (final (i, r) in randuri.indexed) ...[
        if (i > 0) const Divider(height: 1, color: D.linieFina),
        InkWell(
          onTap: onRand == null ? null : () => onRand!(i),
          hoverColor: const Color(0xFFF8F9FC),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 13, 4, 13),
            child: _rand(r),
          ),
        ),
      ],
    ],
  );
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
  const PanouGol({super.key, required this.icon, required this.titlu, required this.text, this.actiune});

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
const _luni = ['ian.', 'feb.', 'mar.', 'apr.', 'mai', 'iun.', 'iul.', 'aug.', 'sep.', 'oct.', 'nov.', 'dec.'];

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
