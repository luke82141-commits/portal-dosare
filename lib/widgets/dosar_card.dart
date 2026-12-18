import 'package:flutter/material.dart';

import '../desktop/dosar_desktop.dart'
    show esteHotarare, etichetaSolutie, numeEtapa;
import '../models/dosar_model.dart';
import '../screens/dosar_detaliu_screen.dart';
import '../services/biblioteca_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatare.dart';
import '../utils/termene.dart';
import 'alege_culoare.dart';
import 'comutare_monitorizare.dart';
import 'elemente.dart';

/// Cardul compact al unui dosar în liste (Figma: „Card dosar”): număr,
/// stadiu, instanță, părțile pe scurt, obiect și următorul termen. Tap deschide detaliul.
///
/// Dacă primește [salvat] cu modificări necitite, arată chip-ul „Nou” și
/// ultima modificare.
///
/// Cu [cuBiblioteca] (în rezultatele căutării) arată dacă dosarul e deja în
/// bibliotecă, cu un buton care îl adaugă sau îl scoate direct din listă.
class DosarCardWidget extends StatelessWidget {
  final Dosar dosar;
  final DosarSalvat? salvat;
  final bool cuBiblioteca;

  /// Apăsarea lungă (pe Monitorizate deschide selecția mai multor dosare).
  final VoidCallback? onLongPress;

  /// Fondul și căile de atac urmărite cu același număr, de la fond în sus.
  /// Cu mai mult de una, cardul arată etapele în locul instanței.
  final List<Dosar> etape;

  const DosarCardWidget({
    super.key,
    required this.dosar,
    this.salvat,
    this.cuBiblioteca = false,
    this.onLongPress,
    this.etape = const [],
  });

  @override
  Widget build(BuildContext context) {
    final necitite = salvat?.necitite ?? 0;
    final ultimaModificare = necitite > 0 && salvat!.modificari.isNotEmpty
        ? salvat!.modificari.first
        : null;
    final instanta = [
      dosar.instanta,
      dosar.sectie,
    ].where((e) => e.isNotEmpty).join(' · ');
    final parti = dosar.partiPeScurt();

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => DosarDetaliuScreen(dosar: dosar)),
        ),
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (salvat != null)
                    Transform.translate(
                      offset: const Offset(-8, 0),
                      child: BulinaCuloare(dosar),
                    ),
                  Expanded(
                    child: Text(
                      dosar.numar,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  necitite > 0
                      ? StadiuChip.nou(necitite)
                      : etape.length > 1
                      ? StadiuChip.etape(etape.length)
                      : StadiuChip.stadiu(dosar.stadiuProcesual),
                ],
              ),
              if (etape.length <= 1) ...[
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(top: 1),
                      child: Icon(
                        Icons.account_balance,
                        size: 16,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        instanta,
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              if (salvat?.scosDePePortal != null) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(Icons.cloud_off_outlined, size: 16, color: AppColors.onSurfaceVariant),
                    const SizedBox(width: 6),
                    Text(
                      'Scos de pe portal · ${formateazaData(salvat!.scosDePePortal)}',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
              if (parti.isNotEmpty) ...[
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(top: 1),
                      child: Icon(
                        Icons.people_outline,
                        size: 16,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        parti,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              Text(
                dosar.obiect.isEmpty ? '—' : dosar.obiect,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.33,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (etape.length > 1) ...[
                const SizedBox(height: 10),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < etape.length; i++) ...[
                        if (i > 0) const SizedBox(width: 6),
                        Expanded(
                          child: _Etapa(
                            etape[i],
                            curenta: i == etape.length - 1,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              if (ultimaModificare != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.successContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.notifications_active,
                        size: 16,
                        color: AppColors.success,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          scurteaza(ultimaModificare.text, 140),
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.success,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              const Divider(),
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(Icons.event, size: 16, color: AppColors.accent),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      rezumatTermen(dosar),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (cuBiblioteca)
                    _ButonBiblioteca(dosar)
                  else
                    Icon(
                      Icons.chevron_right,
                      size: 20,
                      color: AppColors.onSurfaceVariant,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// O etapă în card: „Apel”, instanța și soluția sau următorul termen.
class _Etapa extends StatelessWidget {
  final Dosar dosar;
  final bool curenta;

  const _Etapa(this.dosar, {required this.curenta});

  @override
  Widget build(BuildContext context) {
    final acum = DateTime.now();
    Sedinta? hotarare;
    for (final s in dosar.sedinteSortate) {
      if (s.data != null && !s.data!.isAfter(acum) && esteHotarare(s)) {
        hotarare = s;
        break;
      }
    }
    final termen = urmatorulTermen(dosar, acum: acum);
    final (String text, Color fundal, Color culoare) = switch (hotarare) {
      final h? => () {
        final e = etichetaSolutie(h);
        final t = e.toLowerCase();
        if (t.startsWith('admite în parte')) {
          return (e, AppColors.warningContainer, AppColors.warning);
        }
        if (t.startsWith('admite')) {
          return (e, AppColors.successContainer, AppColors.success);
        }
        return (e, AppColors.surfaceVariant, AppColors.onSurfaceVariant);
      }(),
      null when termen?.data != null => (
        'Termen ${dataZiLuna(termen!.data!)}',
        AppColors.accentContainer,
        AppColors.accent,
      ),
      null => ('În curs', AppColors.surfaceVariant, AppColors.onSurfaceVariant),
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 7, 8, 8),
      decoration: BoxDecoration(
        color: curenta
            ? AppColors.primaryContainer.withValues(alpha: .45)
            : null,
        border: Border.all(
          color: curenta ? AppColors.primary : AppColors.outline,
        ),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            numeEtapa(dosar),
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Expanded(
            child: Text(
              dosar.instanta,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
            ),
          ),
          const SizedBox(height: 5),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: fundal,
              borderRadius: BorderRadius.circular(7),
            ),
            child: Text(
              text,
              maxLines: 2,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: culoare,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// „+ Bibliotecă” / „În bibliotecă”, comutat direct din card.
class _ButonBiblioteca extends StatelessWidget {
  final Dosar dosar;

  const _ButonBiblioteca(this.dosar);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: BibliotecaService.instance,
      builder: (context, _) {
        final salvat = BibliotecaService.instance.contine(dosar.cheie);
        final culoare = salvat ? AppColors.success : AppColors.primary;
        return Tooltip(
          message: salvat ? 'Scoate din bibliotecă' : 'Adaugă în bibliotecă',
          child: Material(
            color: salvat ? AppColors.successContainer : AppColors.card,
            shape: StadiumBorder(
              side: salvat
                  ? BorderSide.none
                  : BorderSide(color: AppColors.outline),
            ),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: () => comutaMonitorizare(context, dosar),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      salvat
                          ? Icons.bookmark_added
                          : Icons.bookmark_add_outlined,
                      size: 16,
                      color: culoare,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      salvat ? 'În bibliotecă' : 'Adaugă',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: culoare,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
