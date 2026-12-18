import 'package:flutter/material.dart';

import '../desktop/dosar_desktop.dart' show numeFrumos;
import '../desktop/filtre_urmarite.dart';
import '../desktop/statistica_personalizata_desktop.dart'
    show culoareCategorie, ceCuprinde;
import '../models/dosar_model.dart';
import '../services/biblioteca_service.dart';
import '../services/client_service.dart';
import '../services/excel_service.dart' show Foaie, xlsx;
import '../services/statistica_personalizata.dart';
import '../services/statistici_service.dart' show etichetaAni;
import '../services/statistici_salvate_service.dart';
import '../theme/app_theme.dart';
import '../web/salveaza_fisier.dart';
import 'dosar_detaliu_screen.dart';

/// Criteriile de filtrare de pe telefon (anul se alege la Perioada).
const _titluriFiltre = ['Instanța', 'Stadiu', 'Materie', 'Secție', 'Complet'];

String _numeParti(List<String> parti) => switch (parti) {
  [] => 'Alege părțile',
  [final a] => numeFrumos(a),
  [final a, final b] => '${numeFrumos(a)} și ${numeFrumos(b)}',
  [final a, ...] => '${numeFrumos(a)} și încă ${parti.length - 1}',
};

String _procent(int n, int total) =>
    total == 0 ? '—' : '${(n * 100 / total).round()}%';

/// Fila „Statistică personalizată” pe telefon (macheta 21 A): aceleași
/// calcule și aceleași statistici salvate ca pe site.
class StatisticaPersonalizataMobil extends StatefulWidget {
  const StatisticaPersonalizataMobil({super.key});

  @override
  State<StatisticaPersonalizataMobil> createState() =>
      _StatisticaPersonalizataMobilState();
}

class _StatisticaPersonalizataMobilState
    extends State<StatisticaPersonalizataMobil> {
  Configurare _c = const Configurare();
  final _filtre = FiltreUrmarite();

  /// Categoria evidențiată (atinsă în legendă); restul se estompează.
  String? _activ;

  @override
  void initState() {
    super.initState();
    StatisticiSalvateService.instance.incarca();
  }

  void _seteaza(Configurare c) => setState(() {
    _c = c;
    _activ = null;
  });

  Future<T?> _foaie<T>(Widget Function(BuildContext) builder) =>
      showModalBottomSheet<T>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        backgroundColor: AppColors.card,
        builder: builder,
      );

  Future<void> _alege<T>(
    String titlu,
    List<(T, String)> optiuni,
    T ales,
    void Function(T) laAles,
  ) async {
    final v = await _foaie<T>(
      (context) => _Foaie(
        titlu: titlu,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (val, text) in optiuni)
              ListTile(
                title: Text(text),
                trailing: val == ales
                    ? Icon(Icons.check, color: AppColors.primary)
                    : null,
                onTap: () => Navigator.pop(context, val),
              ),
          ],
        ),
      ),
    );
    if (v != null) laAles(v);
  }

  Future<void> _alegeParti(List<(String, int)> parti) async {
    final alese = await _foaie<List<String>>(
      (_) => _AlegeParti(parti: parti, alese: _c.parti),
    );
    if (alese != null)
      _seteaza(_c.copie(perspectiva: Perspectiva.parte, parti: alese));
  }

  Future<void> _alegeAni(List<int> ani) async {
    final alesi = await _foaie<List<int>>(
      (_) => _Bife<int>(
        titlu: 'Perioada',
        optiuni: [for (final a in ani) (a, '$a', null)],
        alese: _c.ani.toSet(),
        golInseamna: 'Toți anii',
      ),
    );
    if (alesi != null) _seteaza(_c.copie(ani: alesi..sort()));
  }

  Future<void> _alegeFiltru(Criteriu c, List<DosarSalvat> toate) async {
    final numar = <String, int>{};
    for (final s in _filtre.pentruLista(c, toate)) {
      for (final k in c.chei(s)) {
        numar[k] = (numar[k] ?? 0) + 1;
      }
    }
    final chei = numar.keys.toList()
      ..sort(c.ordine ?? (a, b) => c.eticheta(a).compareTo(c.eticheta(b)));
    final alese = await _foaie<List<String>>(
      (_) => _Bife<String>(
        titlu: c.titlu,
        optiuni: [for (final k in chei) (k, c.eticheta(k), numar[k])],
        alese: _filtre.din(c),
        cuCautare: chei.length > 8,
      ),
    );
    if (alese == null) return;
    setState(() {
      _filtre.alese[c.titlu] = alese.toSet();
      _activ = null;
    });
  }

  Future<void> _salveaza() async {
    final ctrl = TextEditingController(text: _c.numeImplicit);
    final nume = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Salvează statistica'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Nume'),
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Renunță'),
          ),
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

  Future<void> _stergeSalvata(String nume) async {
    final da = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Ștergi „$nume”?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Renunță'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Șterge'),
          ),
        ],
      ),
    );
    if (da == true) await StatisticiSalvateService.instance.sterge(nume);
  }

  Future<void> _exportExcel(RezultatStatistica r) async {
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
              x.procentFavorabil == null
                  ? null
                  : '${x.procentFavorabil!.round()}%',
            if (masura == Masura.durata) x.medieZile?.round(),
          ],
      ],
      [
        36,
        12,
        for (final _ in r.categorii) 14,
        if (masura != Masura.dosare) 16,
      ],
    );
    await salveazaSauTrimite(
      'statistica.xlsx',
      xlsx([foaie]),
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    );
  }

  void _arataDosare(RandStatistica rand) {
    final cat = _activ;
    final dosare =
        [
          for (final s in rand.dosare)
            if (cat == null || (rand.peDosar[s]?[cat] ?? 0) > 0) s,
        ]..sort(
          (a, b) => (rand.ultimaData[b] ?? DateTime(0)).compareTo(
            rand.ultimaData[a] ?? DateTime(0),
          ),
        );
    _foaie<void>(
      (context) => _Foaie(
        titlu: cat == null ? rand.eticheta : '${rand.eticheta} · $cat',
        child: Flexible(
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: dosare.length,
            separatorBuilder: (_, _) =>
                Divider(height: 1, color: AppColors.outline),
            itemBuilder: (context, i) {
              final s = dosare[i];
              return ListTile(
                title: Text(
                  s.dosar.numar,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
                subtitle: Text(
                  s.dosar.partiPeScurt(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => DosarDetaliuScreen(dosar: s.dosar),
                  ),
                ),
              );
            },
          ),
        ),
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
          for (final t in _titluriFiltre)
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
        final ani = {
          for (final s in toate) ...[
            ?s.dosar.data?.year,
            for (final t in s.dosar.sedinte) ?t.data?.year,
          ],
        }.toList()..sort((a, b) => b.compareTo(a));
        final salvate = StatisticiSalvateService.instance.lista;
        final filtreText = [
          for (final c in alese)
            for (final k in _filtre.din(c)) c.eticheta(k),
        ];
        final categorii = [
          for (final c in r.categorii)
            if (r.total.n(c) > 0) c,
        ];
        if (_activ != null && !categorii.contains(_activ)) _activ = null;
        final masura = r.config.masuraEfectiva;

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (nume, c) in salvate)
                  GestureDetector(
                    onLongPress: () => _stergeSalvata(nume),
                    child: ChoiceChip(
                      label: Text(nume),
                      selected: c.toJson().toString() == _c.toJson().toString(),
                      showCheckmark: false,
                      onSelected: (_) => _seteaza(c),
                    ),
                  ),
                ActionChip(
                  avatar: Icon(Icons.add, size: 16, color: AppColors.primary),
                  label: Text(
                    'Salvează',
                    style: TextStyle(color: AppColors.primary),
                  ),
                  onPressed: _salveaza,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: [
                  _Rand(
                    'Măsor',
                    masura.eticheta,
                    onTap: () => _alege<Masura>(
                      'Măsor',
                      [
                        for (final m in Masura.values)
                          if (_c.cuParte || m != Masura.rezultat)
                            (m, m.eticheta),
                      ],
                      masura,
                      (m) => _seteaza(_c.copie(masura: m)),
                    ),
                  ),
                  _Rand(
                    'Pentru',
                    _c.cuParte ? 'Părțile alese' : 'Toate dosarele',
                    onTap: () => _alege<bool>(
                      'Pentru',
                      const [
                        (true, 'Părțile alese'),
                        (false, 'Toate dosarele'),
                      ],
                      _c.cuParte,
                      (p) => _seteaza(
                        _c.copie(
                          perspectiva: p
                              ? Perspectiva.parte
                              : Perspectiva.toate,
                        ),
                      ),
                    ),
                  ),
                  if (_c.cuParte)
                    _Rand(
                      'Părți',
                      _numeParti(_c.parti),
                      evidentiat: _c.parti.isEmpty,
                      onTap: () => _alegeParti(partiDinDosare(filtrate)),
                    ),
                  _Rand(
                    'Împărțit pe',
                    r.config.impartireEfectiva.eticheta,
                    onTap: () => _alege<Impartire>(
                      'Împărțit pe',
                      [
                        for (final i in Impartire.values)
                          if (_c.cuParte || i != Impartire.calitate)
                            (i, i.eticheta),
                      ],
                      r.config.impartireEfectiva,
                      (i) => _seteaza(_c.copie(impartire: i)),
                    ),
                  ),
                  _Rand(
                    'Perioada',
                    _c.ani.isEmpty ? 'Toți anii' : etichetaAni(_c.ani),
                    onTap: () => _alegeAni(ani),
                  ),
                  _Rand(
                    'Filtre',
                    filtreText.isEmpty
                        ? 'Toate dosarele urmărite'
                        : filtreText.join(' · '),
                    ultim: true,
                    onTap: () => _foaie<void>(
                      (context) => _Foaie(
                        titlu: 'Filtre',
                        child: StatefulBuilder(
                          builder: (context, refa) => Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (final c in alese)
                                ListTile(
                                  title: Text(c.titlu),
                                  subtitle: _filtre.din(c).isEmpty
                                      ? null
                                      : Text(
                                          [
                                            for (final k in _filtre.din(c))
                                              c.eticheta(k),
                                          ].join(', '),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () async {
                                    await _alegeFiltru(c, toate);
                                    refa(() {});
                                  },
                                ),
                              if (!_filtre.gol)
                                TextButton(
                                  onPressed: () {
                                    setState(_filtre.sterge);
                                    refa(() {});
                                  },
                                  child: const Text('Șterge filtrele'),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            if (r.total.total == 0)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Icon(
                        Icons.query_stats,
                        size: 36,
                        color: AppColors.onSurfaceVariant,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _c.cuParte && _c.parti.isEmpty
                            ? 'Alege părțile'
                            : 'Nimic de numărat',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '${r.total.total} ${r.unitate}'.toUpperCase(),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: .4,
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final x in [
                        if (r.config.impartireEfectiva != Impartire.nimic &&
                            r.randuri.length > 1)
                          r.total,
                        ...randuriDeAratat(r.randuri),
                      ])
                        _Bara(
                          rand: x,
                          categorii: categorii,
                          activ: _activ,
                          total: identical(x, r.total),
                          onTap: () => _arataDosare(x),
                        ),
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 34,
                        child: _activ == null
                            ? null
                            : Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: _activ,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: culoareCategorie(_activ!),
                                      ),
                                    ),
                                    TextSpan(
                                      text:
                                          ' · ${r.total.n(_activ!)} ${r.unitate} · ${_procent(r.total.n(_activ!), r.total.total)}'
                                          '${ceCuprinde(_activ!) == null ? '' : ' · ${ceCuprinde(_activ!)}'}',
                                    ),
                                  ],
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                      ),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final c in categorii)
                            _ChipLegenda(
                              c,
                              r.total.n(c),
                              ales: _activ == c,
                              estompat: _activ != null && _activ != c,
                              onTap: () => setState(
                                () => _activ = _activ == c ? null : c,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  child: Column(
                    children: [
                      for (final c in categorii)
                        _RandTabel(
                          c,
                          r.total.n(c),
                          _procent(r.total.n(c), r.total.total),
                          activ: _activ == c,
                          onTap: () =>
                              setState(() => _activ = _activ == c ? null : c),
                        ),
                      if (masura == Masura.rezultat &&
                          r.total.procentFavorabil != null)
                        _RandTabel(
                          'Favorabil din cele cu hotărâre',
                          null,
                          '${r.total.procentFavorabil!.round()}%',
                        ),
                      if (masura == Masura.durata && r.total.medieZile != null)
                        _RandTabel(
                          'Durata medie',
                          null,
                          '${r.total.medieZile!.round()} zile',
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => _exportExcel(r),
                icon: const Icon(Icons.table_view_outlined),
                label: const Text('Export Excel'),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _Foaie extends StatelessWidget {
  final String titlu;
  final Widget child;
  const _Foaie({required this.titlu, required this.child});

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(
      bottom: MediaQuery.viewInsetsOf(context).bottom + 12,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Text(
            titlu,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
          ),
        ),
        child,
      ],
    ),
  );
}

/// Un rând al configurației: „Măsor   Rezultatul ›”.
class _Rand extends StatelessWidget {
  final String eticheta;
  final String valoare;
  final VoidCallback onTap;
  final bool ultim;
  final bool evidentiat;
  const _Rand(
    this.eticheta,
    this.valoare, {
    required this.onTap,
    this.ultim = false,
    this.evidentiat = false,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.fromLTRB(14, 11, 8, 11),
      decoration: BoxDecoration(
        border: ultim
            ? null
            : Border(bottom: BorderSide(color: AppColors.outline)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 92,
            child: Text(
              eticheta,
              style: TextStyle(fontSize: 14, color: AppColors.onSurfaceVariant),
            ),
          ),
          Expanded(
            child: Text(
              valoare,
              textAlign: TextAlign.right,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: evidentiat ? AppColors.primary : AppColors.onSurface,
              ),
            ),
          ),
          Icon(
            Icons.chevron_right,
            size: 20,
            color: AppColors.onSurfaceVariant,
          ),
        ],
      ),
    ),
  );
}

/// Un rând al graficului: eticheta, totalul și bara pe categorii.
class _Bara extends StatelessWidget {
  final RandStatistica rand;
  final List<String> categorii;
  final String? activ;
  final bool total;
  final VoidCallback onTap;
  const _Bara({
    required this.rand,
    required this.categorii,
    required this.activ,
    required this.total,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final parti = [
      for (final c in categorii)
        if (rand.n(c) > 0) c,
    ];
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    total ? 'Total' : rand.eticheta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: total ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                Text(
                  activ == null
                      ? '${rand.total}'
                      : '${rand.n(activ!)} din ${rand.total}',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: SizedBox(
                height: 18,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, c) in parti.indexed) ...[
                      if (i > 0)
                        SizedBox(
                          width: 2,
                          child: ColoredBox(color: AppColors.card),
                        ),
                      Expanded(
                        flex: rand.n(c),
                        child: Opacity(
                          opacity: activ == null || activ == c ? 1 : .18,
                          child: ColoredBox(color: culoareCategorie(c)),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChipLegenda extends StatelessWidget {
  final String categorie;
  final int numar;
  final bool ales;
  final bool estompat;
  final VoidCallback onTap;
  const _ChipLegenda(
    this.categorie,
    this.numar, {
    required this.ales,
    required this.estompat,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final culoare = culoareCategorie(categorie);
    return Opacity(
      opacity: estompat ? .45 : 1,
      child: Material(
        color: ales ? culoare.withValues(alpha: .14) : AppColors.card,
        shape: StadiumBorder(
          side: BorderSide(color: ales ? culoare : AppColors.outline),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: culoare,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '$categorie $numar',
                  style: const TextStyle(fontSize: 12.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RandTabel extends StatelessWidget {
  final String eticheta;
  final int? numar;
  final String procent;
  final bool activ;
  final VoidCallback? onTap;
  const _RandTabel(
    this.eticheta,
    this.numar,
    this.procent, {
    this.activ = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Container(
      color: activ ? culoareCategorie(eticheta).withValues(alpha: .12) : null,
      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
      child: Row(
        children: [
          if (numar != null) ...[
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: culoareCategorie(eticheta),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(child: Text(eticheta, style: const TextStyle(fontSize: 14))),
          if (numar != null)
            SizedBox(
              width: 48,
              child: Text(
                '$numar',
                textAlign: TextAlign.right,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          SizedBox(
            width: 64,
            child: Text(
              procent,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 13.5,
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Bife cu căutare, în foaia de jos; întoarce lista bifată la „Aplică”.
class _Bife<T> extends StatefulWidget {
  final String titlu;
  final List<(T, String, int?)> optiuni;
  final Set<T> alese;
  final bool cuCautare;

  /// Ce înseamnă nicio bifă (ex. „Toți anii”).
  final String? golInseamna;
  const _Bife({
    super.key,
    required this.titlu,
    required this.optiuni,
    required this.alese,
    this.cuCautare = false,
    this.golInseamna,
  });

  @override
  State<_Bife<T>> createState() => _BifeState<T>();
}

class _BifeState<T> extends State<_Bife<T>> {
  late final Set<T> _alese = {...widget.alese};
  String _cauta = '';

  @override
  Widget build(BuildContext context) {
    final q = _cauta.toLowerCase();
    final vizibile = [
      for (final o in widget.optiuni)
        if (q.isEmpty || o.$2.toLowerCase().contains(q)) o,
    ];
    return _Foaie(
      titlu: widget.titlu,
      child: Flexible(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.cuCautare)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                child: TextField(
                  onChanged: (t) => setState(() => _cauta = t),
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: const Icon(Icons.search),
                    hintText: 'Caută',
                    filled: true,
                    fillColor: AppColors.surfaceVariant,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final (v, text, n) in vizibile)
                    CheckboxListTile(
                      dense: true,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _alese.contains(v),
                      title: Text(text, style: const TextStyle(fontSize: 14)),
                      secondary: n == null
                          ? null
                          : Text(
                              '$n',
                              style: TextStyle(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                      onChanged: (_) => setState(
                        () => _alese.contains(v)
                            ? _alese.remove(v)
                            : _alese.add(v),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Row(
                children: [
                  // La ani, „Toți anii” = nimic bifat, deci nu mai trebuie.
                  if (widget.golInseamna == null) ...[
                    Expanded(
                      child: OutlinedButton(
                        onPressed:
                            vizibile.isEmpty ||
                                vizibile.every((o) => _alese.contains(o.$1))
                            ? null
                            : () => setState(
                                () => _alese.addAll([
                                  for (final o in vizibile) o.$1,
                                ]),
                              ),
                        child: Text('Bifează toate (${vizibile.length})'),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _alese.isEmpty
                          ? null
                          : () => setState(_alese.clear),
                      child: Text(widget.golInseamna ?? 'Debifează tot'),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.pop(context, _alese.toList()),
                      child: Text(
                        _alese.isEmpty ? 'Aplică' : 'Aplică (${_alese.length})',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Părțile din dosarele filtrate, bifate întâi cele alese.
class _AlegeParti extends StatelessWidget {
  final List<(String, int)> parti;
  final List<String> alese;
  const _AlegeParti({required this.parti, required this.alese});

  @override
  Widget build(BuildContext context) {
    final cheiAlese = {for (final a in alese) ClientService.numeParte(a)};
    final ordonate = [
      ...parti.where((p) => cheiAlese.contains(ClientService.numeParte(p.$1))),
      ...parti.where((p) => !cheiAlese.contains(ClientService.numeParte(p.$1))),
    ];
    return _Bife<String>(
      titlu: 'Părți',
      optiuni: [for (final (nume, n) in ordonate) (nume, numeFrumos(nume), n)],
      alese: {
        for (final (nume, _) in parti)
          if (cheiAlese.contains(ClientService.numeParte(nume))) nume,
      },
      cuCautare: true,
    );
  }
}
