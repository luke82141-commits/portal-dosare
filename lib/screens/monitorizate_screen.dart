import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../widgets/memento_backup.dart';
import '../widgets/partile_mele.dart';
import '../models/dosar_model.dart';
import '../services/biblioteca_service.dart';
import '../services/monitorizare_service.dart';
import '../services/parti_urmarite_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatare.dart';
import '../utils/termene.dart';
import '../widgets/dosar_card.dart';
import '../widgets/parcurs_dosar.dart';
import '../widgets/elemente.dart';
import 'dosare_filtrate_screen.dart';
import 'dosare_selectie_screen.dart';
import 'parti_urmarite_screen.dart';
import 'selecteaza_monitorizate_screen.dart';
import 'sincronizare_calendar_screen.dart';

/// Dosarele monitorizate (Figma: „04 · Dosare monitorizate”).
class MonitorizateScreen extends StatefulWidget {
  const MonitorizateScreen({super.key});

  @override
  State<MonitorizateScreen> createState() => _MonitorizateScreenState();
}

class _MonitorizateScreenState extends State<MonitorizateScreen> {
  final _derulare = ScrollController();

  /// Căutarea în dosarele urmărite, după număr: doar în ce e salvat pe
  /// telefon, fără nicio cerere la portal.
  final _cautare = TextEditingController();
  String _filtru = '';

  @override
  void dispose() {
    _derulare.dispose();
    _cautare.dispose();
    super.dispose();
  }

  /// Numărul de dosare la care utilizatorul a închis avertizarea de plafon.
  /// Ea reapare doar dacă urmărește și mai multe dosare de atât.
  int? _plafonAscunsLa;
  static const _cheiePlafonAscuns = 'avertizare_plafon_ascunsa_la';

  /// Ordinea aleasă din butonul „Sortează”, ținută minte între deschideri.
  SortareUrmarite _sortare = SortareUrmarite.noutati;
  static const _cheieSortare = 'urmarite_sortare';

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() {
        _plafonAscunsLa = p.getInt(_cheiePlafonAscuns);
        _sortare =
            SortareUrmarite.values.asNameMap()[p.getString(_cheieSortare)] ??
            SortareUrmarite.noutati;
      });
    });
  }

  Future<void> _alegeSortare(SortareUrmarite s) async {
    setState(() => _sortare = s);
    final p = await SharedPreferences.getInstance();
    await p.setString(_cheieSortare, s.name);
  }

  Future<void> _ascundePlafon(int dosare) async {
    setState(() => _plafonAscunsLa = dosare);
    final p = await SharedPreferences.getInstance();
    await p.setInt(_cheiePlafonAscuns, dosare);
  }

  bool _aratPlafon(int dosare) =>
      dosare > plafonDosare &&
      (_plafonAscunsLa == null || dosare > _plafonAscunsLa!);

  /// Trasul în jos pornește verificarea, dar nu ține rotița de sus până la
  /// capăt: cu multe dosare durează minute întregi. Cât a ajuns se vede sub
  /// titlu și în butonul de verificare.
  Future<void> _laTragere() async {
    _verificaAcum();
  }

  Future<void> _verificaAcum() async {
    final messenger = ScaffoldMessenger.of(context);
    final monitorizare = MonitorizareService.instance;
    if (monitorizare.progres.value != null) {
      // Rulează deja una (de ex. cea de la deschiderea aplicației): nu
      // pornim încă una, doar spunem cât a ajuns.
      final p = monitorizare.progres.value!;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Verificarea e deja în curs: ${p.gata} din ${p.total} etape (fond și căi de atac).',
          ),
        ),
      );
      return;
    }
    try {
      final rezultate = await monitorizare.verificaToate();
      final noi = monitorizare.dosareNoiParti.fold(
        0,
        (s, r) => s + r.dosareNoi.length,
      );
      final mesaje = [
        if (rezultate.length == 1) 'Un dosar are modificări.',
        if (rezultate.length > 1) '${rezultate.length} dosare au modificări.',
        if (noi == 1) 'Un dosar nou pe numele părților urmărite.',
        if (noi > 1) '$noi dosare noi pe numele părților urmărite.',
      ];
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            mesaje.isEmpty ? 'Nicio modificare pe portal.' : mesaje.join(' '),
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Verificarea a eșuat: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListenableBuilder(
        listenable: Listenable.merge([
          BibliotecaService.instance,
          MonitorizareService.instance.progres,
        ]),
        builder: (context, _) {
          final biblioteca = BibliotecaService.instance;
          final dosare = ordineUrmarite(biblioteca.urmarite, sortare: _sortare);
          final potrivite = _filtru.isEmpty
              ? dosare
              : [
                  for (final d in dosare)
                    if (potrivesteNumar(d.dosar.numar, _filtru)) d,
                ];
          // Fondul și căile de atac (același număr) sunt un singur card, cu etape.
          final peNumar = <String, List<DosarSalvat>>{};
          for (final d in dosare) {
            (peNumar[d.dosar.numar] ??= []).add(d);
          }
          final vazute = <String>{};
          final afisate = <List<DosarSalvat>>[
            for (final d in potrivite)
              if (vazute.add(d.dosar.numar))
                _ordoneazaEtape(peNumar[d.dosar.numar]!),
          ];
          final verificari = [
            for (final d in dosare)
              if (d.ultimaVerificare != null) d.ultimaVerificare!,
          ]..sort();
          // Numărate după numărul dosarului: fondul și apelul sunt un singur dosar.
          final peSaptamana = {
            for (final s in dosareCuTermenInSaptamana(dosare)) s.dosar.numar,
          }.length;
          final numere = {for (final d in dosare) d.dosar.numar}.length;
          final progres = MonitorizareService.instance.progres.value;

          final sus = <Widget>[
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        // Pe ecrane înguste titlul se micșorează în loc să
                        // se rupă pe două rânduri lângă butoane.
                        const Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Monitorizate',
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        if (dosare.isNotEmpty) ...[
                          _butonRotund(
                            tooltip: kIsWeb
                                ? 'Google Calendar și fișier .ics'
                                : 'Sincronizare Google / iCloud Calendar',
                            icon: Icons.event_repeat,
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    const SincronizareCalendarScreen(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _butonRotund(
                            tooltip: 'Filtrează dosarele',
                            icon: Icons.tune,
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const DosareFiltrateScreen(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        _butonParti(),
                        const SizedBox(width: 8),
                        _butonVerificare(),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      progres != null && progres.total > 0
                          ? 'Se verifică pe portal: ${progres.gata} din ${progres.total} dosare…'
                          : descriereProgramVerificare(numere) +
                                '${verificari.isEmpty ? '' : ' · ultima: ${formateazaDataOra(verificari.last)}'}',
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.38,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
              child: dosare.isEmpty
                  ? StareMesaj(
                      icon: Icons.bookmark_border,
                      titlu: 'Niciun dosar monitorizat',
                      text:
                          'Deschide un dosar și pornește „Monitorizează dosarul”. '
                          'Vei primi o notificare la fiecare schimbare apărută pe portal.',
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _Sumar(
                                '$numere',
                                numere == 1
                                    ? 'dosar urmărit'
                                    : 'dosare urmărite',
                              ),
                              const SizedBox(width: 10),
                              _Sumar(
                                '${biblioteca.totalNecitite}',
                                biblioteca.totalNecitite == 1
                                    ? 'actualizare nouă'
                                    : 'actualizări noi',
                                fundal: AppColors.successContainer,
                                culoare: AppColors.success,
                                onTap: () =>
                                    _deschide(SelectieDosare.actualizari),
                              ),
                              const SizedBox(width: 10),
                              _Sumar(
                                '$peSaptamana',
                                'termene în 7 zile',
                                fundal: AppColors.accentContainer,
                                culoare: AppColors.accent,
                                onTap: () => _deschide(SelectieDosare.termene),
                              ),
                            ],
                          ),
                        ),
                        if (_aratPlafon(numere)) ...[
                          const SizedBox(height: 12),
                          AvertizarePlafon(
                            dosare: numere,
                            onAlege: () => _selecteaza(),
                            onInchide: () => _ascundePlafon(numere),
                          ),
                        ],
                        const MementoBackupBara(margine: EdgeInsets.only(top: 12)),
                        const BandaPartileMele(
                          margine: EdgeInsets.only(top: 12),
                          ingust: true,
                        ),
                        if (dosare.length > 1) ...[
                          const SizedBox(height: 12),
                          TextField(
                            controller: _cautare,
                            onChanged: (t) => setState(() => _filtru = t),
                            keyboardType: TextInputType.text,
                            textInputAction: TextInputAction.search,
                            decoration: InputDecoration(
                              hintText: 'Caută după numărul dosarului',
                              prefixIcon: const Icon(Icons.search),
                              isDense: true,
                              suffixIcon: _filtru.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: 'Șterge',
                                      icon: const Icon(Icons.close),
                                      onPressed: () => setState(() {
                                        _cautare.clear();
                                        _filtru = '';
                                      }),
                                    ),
                            ),
                          ),
                        ],
                        if (dosare.length > 1)
                          Row(
                            children: [
                              PopupMenuButton<SortareUrmarite>(
                                tooltip: 'Sortează',
                                initialValue: _sortare,
                                onSelected: _alegeSortare,
                                itemBuilder: (_) => [
                                  for (final s in SortareUrmarite.values)
                                    CheckedPopupMenuItem(
                                      value: s,
                                      checked: s == _sortare,
                                      child: Text(s.eticheta),
                                    ),
                                ],
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 12,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.sort,
                                        size: 18,
                                        color: AppColors.primary,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        _sortare.scurt,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                      Icon(
                                        Icons.arrow_drop_down,
                                        color: AppColors.primary,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const Spacer(),
                              TextButton.icon(
                                onPressed: () => deschidePartileMele(context),
                                icon: const Icon(Icons.star_outline_rounded, size: 18),
                                label: const Text('Părțile mele'),
                              ),
                              TextButton.icon(
                                onPressed: () => _selecteaza(),
                                icon: const Icon(Icons.checklist, size: 18),
                                label: const Text('Selectează'),
                              ),
                            ],
                          )
                        else
                          const SizedBox(height: 12),
                      ],
                    ),
            ),
          ];

          // Cardurile se construiesc doar când apar pe ecran: cu sute de
          // dosare, o listă construită dintr-odată ar merge greu. Bara din
          // dreapta se trage cu degetul ca să ajungi repede sus sau jos.
          return RefreshIndicator.adaptive(
            onRefresh: _laTragere,
            child: Scrollbar(
              controller: _derulare,
              interactive: true,
              thickness: 8,
              radius: const Radius.circular(4),
              child: ListView.builder(
                controller: _derulare,
                padding: const EdgeInsets.only(bottom: 24),
                itemCount:
                    sus.length +
                    afisate.length +
                    (afisate.isEmpty && _filtru.isNotEmpty ? 1 : 0),
                itemBuilder: (context, i) {
                  if (i < sus.length) return sus[i];
                  if (afisate.isEmpty) {
                    return Padding(
                      padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
                      child: Text(
                        'Niciun dosar urmărit cu acest număr.',
                        style: TextStyle(color: AppColors.onSurfaceVariant),
                      ),
                    );
                  }
                  final g = afisate[i - sus.length];
                  // Cardul e etapa cea mai înaltă; noutățile din oricare etapă îl marchează.
                  final s = g.firstWhere(
                    (e) => e.necitite > 0,
                    orElse: () => g.last,
                  );
                  return Padding(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      i == sus.length ? 0 : 12,
                      16,
                      0,
                    ),
                    child: DosarCardWidget(
                      key: ValueKey(g.last.dosar.cheie),
                      dosar: g.last.dosar,
                      salvat: s,
                      etape: [for (final e in g) e.dosar],
                      onLongPress: () => _selecteaza(g.last.dosar.cheie),
                    ),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }

  static List<DosarSalvat> _ordoneazaEtape(List<DosarSalvat> g) {
    if (g.length == 1) return g;
    final ordine = ParcursDosar.ordoneaza([for (final s in g) s.dosar]);
    return [for (final d in ordine) g.firstWhere((s) => identical(s.dosar, d))];
  }

  void _selecteaza([String? cheie]) => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => SelecteazaMonitorizateScreen(cheieInitiala: cheie),
    ),
  );

  void _deschide(SelectieDosare selectie) => Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => DosareSelectieScreen(selectie: selectie)),
  );

  Widget _butonRotund({
    required String tooltip,
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    return Material(
      color: AppColors.card,
      shape: CircleBorder(side: BorderSide(color: AppColors.outline)),
      child: SizedBox(
        width: 40,
        height: 40,
        child: IconButton(
          tooltip: tooltip,
          padding: EdgeInsets.zero,
          iconSize: 20,
          color: AppColors.primary,
          onPressed: onPressed,
          icon: Icon(icon),
        ),
      ),
    );
  }

  /// Deschide părțile urmărite; bulina arată câte dosare noi n-au fost văzute.
  Widget _butonParti() {
    return ListenableBuilder(
      listenable: PartiUrmariteService.instance,
      builder: (context, _) {
        final necitite = PartiUrmariteService.instance.totalNecitite;
        return Badge(
          isLabelVisible: necitite > 0,
          label: Text('$necitite'),
          backgroundColor: AppColors.success,
          child: _butonRotund(
            tooltip: 'Părți urmărite',
            icon: Icons.person_search,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const PartiUrmariteScreen()),
            ),
          ),
        );
      },
    );
  }

  Widget _butonVerificare() {
    return Material(
      color: AppColors.card,
      shape: CircleBorder(side: BorderSide(color: AppColors.outline)),
      child: SizedBox(
        width: 40,
        height: 40,
        child: MonitorizareService.instance.progres.value != null
            ? const Padding(
                padding: EdgeInsets.all(11),
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : IconButton(
                tooltip: 'Verifică acum pe portal',
                padding: EdgeInsets.zero,
                iconSize: 20,
                color: AppColors.primary,
                onPressed: _verificaAcum,
                icon: const Icon(Icons.refresh),
              ),
      ),
    );
  }
}

class _Sumar extends StatelessWidget {
  final String valoare;
  final String eticheta;
  final Color? fundal;
  final Color culoare;
  final VoidCallback? onTap;

  _Sumar(this.valoare, this.eticheta, {this.fundal, Color? culoare, this.onTap})
    : culoare = culoare ?? AppColors.onSurface;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: fundal ?? AppColors.card,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: fundal == null
                  ? Border.all(color: AppColors.outline)
                  : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  valoare,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: culoare,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  eticheta,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.25,
                    color: fundal == null
                        ? AppColors.onSurfaceVariant
                        : culoare,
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

/// Ordinile posibile în Urmărite (butonul „Sortează”).
enum SortareUrmarite {
  noutati('Noutățile întâi, apoi după termen', 'Noutățile întâi'),
  termen('După termen', 'După termen'),
  adaugate('Adăugate recent', 'Adăugate recent'),
  instanta('După instanță', 'După instanță');

  final String eticheta;
  final String scurt;
  const SortareUrmarite(this.eticheta, this.scurt);
}

/// Ordinea din Urmărite. Implicit ([SortareUrmarite.noutati]): întâi dosarele
/// cu noutăți necitite, apoi cele cu termenul cel mai apropiat; cele fără
/// termen viitor rămân la final. La egalitate rămâne ordinea adăugării (cel
/// mai nou primul).
List<DosarSalvat> ordineUrmarite(
  List<DosarSalvat> dosare, {
  SortareUrmarite sortare = SortareUrmarite.noutati,
  DateTime? acum,
}) {
  if (sortare == SortareUrmarite.adaugate) return dosare;
  final cuPozitie = [
    for (final (i, s) in dosare.indexed)
      (i, s, urmatorulTermen(s.dosar, acum: acum)?.data),
  ];
  cuPozitie.sort((a, b) {
    if (sortare == SortareUrmarite.instanta) {
      final c = a.$2.dosar.instanta.compareTo(b.$2.dosar.instanta);
      if (c != 0) return c;
    } else if (sortare == SortareUrmarite.noutati) {
      final nouA = a.$2.necitite > 0, nouB = b.$2.necitite > 0;
      if (nouA != nouB) return nouA ? -1 : 1;
    }
    final ta = a.$3, tb = b.$3;
    if (ta != null && tb != null && ta != tb) return ta.compareTo(tb);
    if ((ta == null) != (tb == null)) return ta == null ? 1 : -1;
    return a.$1.compareTo(b.$1);
  });
  return [for (final (_, s, _) in cuPozitie) s];
}

/// Dacă numărul unui dosar conține ce s-a scris în căutare. Nu contează
/// spațiile, majusculele sau separatorul („14993/299/2026”, „14993 299”,
/// „299/2026”).
bool potrivesteNumar(String numar, String cautat) {
  String curat(String t) =>
      t.toLowerCase().replaceAll(RegExp(r'[\s\-_.\\]+'), '/');
  final c = curat(cautat.trim());
  if (c.isEmpty) return true;
  return curat(numar).contains(c);
}
