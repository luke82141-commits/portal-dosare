import 'package:flutter/material.dart';

import '../models/dosar_model.dart';
import '../services/biblioteca_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatare.dart';
import '../desktop/notificari_desktop.dart'
    show Schimbare, TipNotificare, culoriTip, descompuneSchimbarea;
import '../widgets/elemente.dart';
import 'dosar_detaliu_screen.dart';

/// Modificările detectate la dosarele monitorizate, cele mai noi primele
/// (Figma: „05 · Notificări”).
class NotificariScreen extends StatefulWidget {
  const NotificariScreen({super.key});

  @override
  State<NotificariScreen> createState() => _NotificariScreenState();
}

class _NotificariScreenState extends State<NotificariScreen> {
  TipNotificare? _filtru;

  /// Notificările citite sunt ascunse; se pot vedea la cerere.
  bool _siCitite = false;

  Future<void> _marcheazaToate() async {
    final b = BibliotecaService.instance;
    for (final d in b.dosare.where((d) => d.necitite > 0).toList()) {
      await b.marcheazaCitit(d.dosar.cheie);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListenableBuilder(
        listenable: BibliotecaService.instance,
        builder: (context, _) {
          final biblioteca = BibliotecaService.instance;
          // Schimbările unui dosar din aceeași zi stau într-un singur card.
          final numar = <TipNotificare, int>{};
          final carduri = <_Card>[];
          var citite = 0;
          for (final s in biblioteca.dosare) {
            final peZile = <DateTime, List<_Element>>{};
            for (final (i, m) in s.modificari.indexed) {
              final necitit = i < s.necitite;
              if (!necitit) citite++;
              if (!necitit && !_siCitite) continue;
              final sch = descompuneSchimbarea(m.text);
              numar[sch.tip] = (numar[sch.tip] ?? 0) + 1;
              if (_filtru != null && sch.tip != _filtru) continue;
              peZile
                  .putIfAbsent(DateUtils.dateOnly(m.detectataLa), () => [])
                  .add(_Element(m, sch, necitit: necitit));
            }
            for (final e in peZile.values) {
              e.sort(
                (a, c) => c.modificare.detectataLa.compareTo(
                  a.modificare.detectataLa,
                ),
              );
              carduri.add(_Card(s.dosar, e));
            }
          }
          carduri.sort((a, c) => c.ultima.compareTo(a.ultima));
          final total = numar.values.fold(0, (a, c) => a + c);

          return ListView(
            padding: EdgeInsets.zero,
            children: [
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Notificări',
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (biblioteca.totalNecitite > 0)
                        TextButton(
                          onPressed: _marcheazaToate,
                          child: const Text('Marchează citite'),
                        ),
                    ],
                  ),
                ),
              ),
              if (total > 0)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Row(
                    children: [
                      _ChipTip(
                        'Toate',
                        total,
                        ales: _filtru == null,
                        onTap: () => setState(() => _filtru = null),
                      ),
                      for (final t in TipNotificare.values)
                        if ((numar[t] ?? 0) > 0)
                          _ChipTip(
                            t.filtru,
                            numar[t]!,
                            ales: _filtru == t,
                            onTap: () => setState(
                              () => _filtru = _filtru == t ? null : t,
                            ),
                          ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                child: carduri.isEmpty
                    ? StareMesaj(
                        icon: citite > 0
                            ? Icons.done_all
                            : Icons.notifications_none,
                        titlu: citite > 0
                            ? 'Nicio notificare nouă'
                            : 'Nicio notificare',
                        text: citite > 0
                            ? 'Le-ai citit pe toate. Când apare un termen nou '
                                  'sau o soluție, o vei vedea aici.'
                            : 'Când apare un termen nou sau o soluție la un '
                                  'dosar monitorizat, o vei vedea aici.',
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [for (final c in carduri) _CardDosar(c)],
                      ),
              ),
              if (citite > 0)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  child: Center(
                    child: TextButton.icon(
                      onPressed: () => setState(() => _siCitite = !_siCitite),
                      icon: Icon(
                        _siCitite ? Icons.visibility_off : Icons.history,
                        size: 18,
                      ),
                      label: Text(
                        _siCitite
                            ? 'Ascunde notificările citite'
                            : 'Vezi și notificările citite ($citite)',
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Element {
  final Modificare modificare;
  final Schimbare schimbare;
  final bool necitit;

  const _Element(this.modificare, this.schimbare, {required this.necitit});
}

class _Card {
  final Dosar dosar;
  final List<_Element> elemente;

  const _Card(this.dosar, this.elemente);

  DateTime get ultima => elemente.first.modificare.detectataLa;
  int get noi => elemente.where((e) => e.necitit).length;
}

class _ChipTip extends StatelessWidget {
  final String text;
  final int numar;
  final bool ales;
  final VoidCallback onTap;

  const _ChipTip(
    this.text,
    this.numar, {
    required this.ales,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: ales ? AppColors.butonPlin : AppColors.card,
        shape: StadiumBorder(
          side: BorderSide(
            color: ales ? AppColors.butonPlin : AppColors.outline,
          ),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(
              '$text  $numar',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: ales ? Colors.white : AppColors.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Un dosar cu schimbările lui din aceeași zi.
class _CardDosar extends StatelessWidget {
  final _Card c;

  const _CardDosar(this.c);

  @override
  Widget build(BuildContext context) {
    final noi = c.noi;
    final parti = c.dosar.partiPeScurt();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(
            color: noi > 0
                ? AppColors.primary.withValues(alpha: .35)
                : AppColors.outline,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.card),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => DosarDetaliuScreen(dosar: c.dosar),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        c.dosar.numar,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    if (noi > 0)
                      _Pastila(
                        noi == 1 ? '1 noutate' : '$noi noutăți',
                        AppColors.primaryContainer,
                        AppColors.onPrimaryContainer,
                      ),
                  ],
                ),
                if (parti.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    parti,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                for (final e in c.elemente) _NotificareRand(e),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Pastila extends StatelessWidget {
  final String text;
  final Color fundal;
  final Color culoare;

  const _Pastila(this.text, this.fundal, this.culoare);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: fundal,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: culoare,
      ),
    ),
  );
}

class _NotificareRand extends StatelessWidget {
  final _Element e;

  const _NotificareRand(this.e);

  IconData get _icon => switch (e.schimbare.tip) {
    TipNotificare.solutie => Icons.gavel,
    TipNotificare.termen => Icons.event,
    TipNotificare.document => Icons.description_outlined,
    TipNotificare.caleAtac => Icons.call_split,
    TipNotificare.parti => Icons.people_outline,
    TipNotificare.instanta => Icons.account_balance,
    TipNotificare.alta => Icons.notifications_none,
  };

  String get _ora {
    final d = e.modificare.detectataLa;
    final acum = DateTime.now();
    final azi = DateUtils.dateOnly(acum);
    final ora =
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    if (!d.isBefore(azi)) {
      final min = acum.difference(d).inMinutes;
      if (min < 60) return min < 1 ? 'acum' : 'acum $min min';
      return 'azi $ora';
    }
    if (!d.isBefore(azi.subtract(const Duration(days: 1)))) return 'ieri $ora';
    return formateazaData(d);
  }

  @override
  Widget build(BuildContext context) {
    final (fundal, culoare) = culoriTip(e.schimbare.tip);
    final sch = e.schimbare;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.outline)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: fundal,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(_icon, size: 16, color: culoare),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sch.eticheta,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: e.necitit ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  sch.detaliu == null
                      ? sch.text
                      : '${sch.text} · ${sch.detaliu}',
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _ora,
            style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
          ),
          if (e.necitit) ...[
            const SizedBox(width: 6),
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.only(top: 5),
              decoration: BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
