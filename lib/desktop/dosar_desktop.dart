import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/dosar_model.dart';
import '../utils/instante.dart';
import '../services/biblioteca_service.dart';
import '../services/client_service.dart';
import '../services/monitorizare_service.dart';
import '../services/raport_service.dart' show caiAtacUnice, numeSolutieDetaliat;
import '../utils/ruta.dart';
import '../widgets/parcurs_dosar.dart';
import '../widgets/fisa_dosar_actiune.dart';
import '../widgets/partea_mea.dart';
import 'date_desktop.dart';
import 'notificari_desktop.dart' show descompuneSchimbarea, culoriTip, TipNotificare;
import 'stil.dart';

/// Detaliul unui dosar pe calculator (macheta 18d): etapele dosarului (fond,
/// căi de atac, cu același număr), patru casete cu ce contează, apoi părțile,
/// detaliile și schimbările în stânga și ședințele în dreapta.
class DosarDesktop extends StatefulWidget {
  final Dosar dosar;
  final DateTime? acum;

  /// Unde te întoarce butonul de sus („Statistici”, „dosarul 1234/299/2026”).
  final String? inapoi;
  const DosarDesktop({super.key, required this.dosar, this.acum, this.inapoi});

  @override
  State<DosarDesktop> createState() => _DosarDesktopState();
}

enum _Fila { sedinte, caiAtac }

const _zileLungi = ['Luni', 'Marți', 'Miercuri', 'Joi', 'Vineri', 'Sâmbătă', 'Duminică'];
const _luniScurte = [
  'ian.',
  'feb.',
  'mar.',
  'apr.',
  'mai',
  'iun.',
  'iul.',
  'aug.',
  'sept.',
  'oct.',
  'nov.',
  'dec.',
];

/// Etapele unui dosar: dosarele urmărite cu același număr (fond, apel,
/// recurs), de la instanța de fond în sus. Dosarul dat e mereu inclus.
List<Dosar> etapeDosar(Dosar d, Iterable<DosarSalvat> salvate) {
  final l = <Dosar>[];
  var areDosarul = false;
  for (final s in salvate) {
    if (s.dosar.numar != d.numar) continue;
    if (s.dosar.cheie == d.cheie) areDosarul = true;
    l.add(s.dosar);
  }
  if (!areDosarul) l.add(d);
  return ParcursDosar.ordoneaza(l);
}

/// „Fond”, „Apel”, „Recurs” pentru eticheta unei etape.
String numeEtapa(Dosar d) {
  final s = d.stadiuProcesual.trim();
  if (s.isEmpty) return 'Fond';
  return '${s[0].toUpperCase()}${s.substring(1).toLowerCase()}';
}

(Color, Color) _culoriEtapa(Dosar d) {
  final s = d.stadiuProcesual.toLowerCase();
  if (s.contains('apel')) return culoriTip(TipNotificare.caleAtac);
  if (s.contains('recurs') || s.contains('contest')) return culoriTip(TipNotificare.document);
  return culoriTip(TipNotificare.termen);
}

String dataLunga(DateTime d) => '${_zileLungi[d.weekday - 1]}, ${dataScurta(d)}';

String _faraDiacritice(String x) => x
    .toLowerCase()
    .replaceAll(RegExp('[ăâ]'), 'a')
    .replaceAll('î', 'i')
    .replaceAll(RegExp('[șş]'), 's')
    .replaceAll(RegExp('[țţ]'), 't')
    .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
    .trim();

/// „EXEMPLU CONSTRUCT SRL” → „Exemplu Construct SRL”.
String numeFrumos(String nume) {
  const pastrate = {'SRL', 'SA', 'SCA', 'SNC', 'PFA', 'II', 'IF', 'RA', 'ONG', 'SCS', 'SPRL'};
  if (nume != nume.toUpperCase()) return nume;
  final cuv = nume.split(' ');
  return [
    for (final (i, c) in cuv.indexed)
      () {
        final curat = c.replaceAll(RegExp(r'[^A-ZĂÂÎȘŞȚŢ]'), '');
        if (pastrate.contains(curat) || c.length <= 1) return c;
        if (RegExp(r'^[IVX]+$').hasMatch(curat)) return c;
        final mic = c.toLowerCase();
        if (i > 0 && _cuvinteMici.contains(mic)) return mic;
        return mic
            .split('-')
            .map((p) => p.isEmpty ? p : '${p[0].toUpperCase()}${p.substring(1)}')
            .join('-');
      }(),
  ].join(' ');
}

const _cuvinteMici = {
  'de',
  'din',
  'pentru',
  'și',
  'şi',
  'la',
  'al',
  'a',
  'ai',
  'ale',
  'în',
  'cu',
  'pe',
  'prin',
  'sau',
};

class _DosarDesktopState extends State<DosarDesktop> {
  bool _verifica = false;
  _Fila _fila = _Fila.sedinte;
  String? _cheie;
  bool _toateSedintele = false;
  final _stanga = GlobalKey();
  double? _inaltimeStanga;
  final _lista = GlobalKey();
  double? _inaltimeLista;

  @override
  void initState() {
    super.initState();
    ClientService.instance.incarca();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      BibliotecaService.instance.marcheazaCitit(widget.dosar.cheie);
    });
  }

  void _masoara() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final h = (_stanga.currentContext?.findRenderObject() as RenderBox?)?.size.height;
      final l = (_lista.currentContext?.findRenderObject() as RenderBox?)?.size.height;
      if ((h != null && (h - (_inaltimeStanga ?? 0)).abs() > 1) ||
          (l != null && (l - (_inaltimeLista ?? 0)).abs() > 1)) {
        setState(() {
          _inaltimeStanga = h ?? _inaltimeStanga;
          _inaltimeLista = l ?? _inaltimeLista;
        });
      }
    });
  }

  Future<void> _verificaAcum(List<Dosar> etape) async {
    if (_verifica) return;
    setState(() => _verifica = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      var noi = 0;
      for (final d in etape) {
        if (BibliotecaService.instance.dosare.every((s) => s.dosar.cheie != d.cheie)) continue;
        noi += (await MonitorizareService.instance.verificaDosar(d)).length;
        BibliotecaService.instance.marcheazaCitit(d.cheie);
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            noi == 0
                ? 'Nicio modificare pe portal.'
                : noi == 1
                ? 'O modificare nouă.'
                : '$noi modificări noi.',
          ),
        ),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Portalul nu răspunde acum. Încearcă din nou.')),
      );
    } finally {
      if (mounted) setState(() => _verifica = false);
    }
  }

  Future<void> _comutaUrmarire(Dosar dosar, List<Dosar> etape, bool urmarit) async {
    final messenger = ScaffoldMessenger.of(context);
    if (urmarit) {
      for (final d in etape) {
        await BibliotecaService.instance.sterge(d.cheie);
      }
      messenger.showSnackBar(SnackBar(content: Text('Nu mai urmărești dosarul ${dosar.numar}.')));
    } else {
      await BibliotecaService.instance.adauga(dosar);
      messenger.showSnackBar(SnackBar(content: Text('Urmărești dosarul ${dosar.numar}.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([BibliotecaService.instance, ClientService.instance]),
      builder: (context, _) {
        final acum = widget.acum ?? DateTime.now();
        final salvate = BibliotecaService.instance.dosare;
        final etape = etapeDosar(widget.dosar, salvate);
        final dosar = etape.firstWhere(
          (d) => d.cheie == (_cheie ?? widget.dosar.cheie),
          orElse: () =>
              etape.firstWhere((d) => d.cheie == widget.dosar.cheie, orElse: () => etape.last),
        );
        final salvatePeEtape = [
          for (final s in salvate)
            if (etape.any((d) => d.cheie == s.dosar.cheie)) s,
        ];
        final urmarit = salvatePeEtape.isNotEmpty;
        _masoara();

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(32, 20, 32, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _antet(context, dosar, etape, urmarit, salvatePeEtape),
              if (etape.length > 1) ...[
                const SizedBox(height: 20),
                _Etape(
                  etape: etape,
                  aleasa: dosar,
                  acum: acum,
                  onAlege: (d) => setState(() {
                    _cheie = d.cheie;
                    _inaltimeStanga = null;
                    _inaltimeLista = null;
                  }),
                ),
              ],
              const SizedBox(height: 16),
              _Casete(dosar: dosar, etape: etape, acum: acum),
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      key: _stanga,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Parti(dosar: dosar, etape: etape),
                        const SizedBox(height: 18),
                        _Detalii(dosar: dosar, etape: etape, acum: acum),
                        if (salvatePeEtape.any((s) => s.modificari.isNotEmpty)) ...[
                          const SizedBox(height: 18),
                          _Schimbari(salvate: salvatePeEtape, acum: acum),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(child: _dreapta(etape, acum, salvatePeEtape)),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  /// „Scos de pe portal · 18.12.2026” (sau „Fond scos…” dacă doar o etapă).
  static String? _scos(List<DosarSalvat> salvate) {
    final scoase = [
      for (final s in salvate)
        if (s.scosDePePortal != null) s,
    ];
    if (scoase.isEmpty) return null;
    final cand = dataScurta(
      scoase.map((s) => s.scosDePePortal!).reduce((a, b) => a.isBefore(b) ? a : b),
    );
    if (scoase.length == salvate.length) return 'Scos de pe portal · $cand';
    return '${scoase.map((s) => numeEtapa(s.dosar)).join(', ')} scos de pe portal · $cand';
  }

  Widget _antet(
    BuildContext context,
    Dosar dosar,
    List<Dosar> etape,
    bool urmarit,
    List<DosarSalvat> salvate,
  ) {
    final scos = _scos(salvate);
    final parti = dosar.parti;
    final sub = [
      if (dosar.obiect.isNotEmpty) '${dosar.obiect[0].toUpperCase()}${dosar.obiect.substring(1)}',
      if (parti.length >= 2)
        '${numeFrumos(parti[0].nume)} c. ${numeFrumos(parti[1].nume)}${parti.length > 2 ? ' și alții' : ''}'
      else if (parti.length == 1)
        numeFrumos(parti[0].nume),
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (Navigator.of(context).canPop())
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: D.navy,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back, size: 18),
                label: Text(widget.inapoi == null ? 'Înapoi' : 'Înapoi la ${widget.inapoi}'),
              ),
            if (Navigator.of(context).canPop())
              Text('  ›  ', style: stilMic.copyWith(fontSize: 13)),
            Text(dosar.numar, style: TextStyle(fontSize: 13, color: D.textMediu)),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SelectableText(dosar.numar, style: stilTitlu.copyWith(fontSize: 28)),
                      _Tag(numeEtapa(etape.last), _culoriEtapa(etape.last), mare: true),
                      if (urmarit) const Eticheta('✓ Urmărit', tip: TipEticheta.verde),
                      if (scos != null) Eticheta(scos, tip: TipEticheta.gri),
                    ],
                  ),
                  if (sub.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(sub, style: stilSub.copyWith(fontSize: 14.5)),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 16),
            Buton(
              'Traseu',
              icon: Icons.place_outlined,
              onPressed: () =>
                  launchUrl(rutaGoogleMaps(dosar.instanta), mode: LaunchMode.externalApplication),
            ),
            const SizedBox(width: 10),
            Buton(
              'Fișa PDF',
              icon: Icons.download_outlined,
              onPressed: () => descarcaFise(context, [dosar]),
            ),
            const SizedBox(width: 10),
            Buton(
              urmarit ? 'Nu mai urmări' : 'Urmărește',
              icon: urmarit ? Icons.bookmark_remove_outlined : Icons.bookmark_add_outlined,
              principal: !urmarit,
              onPressed: () => _comutaUrmarire(dosar, etape, urmarit),
            ),
            if (urmarit) ...[
              const SizedBox(width: 10),
              Buton(
                _verifica ? 'Se verifică…' : 'Verifică acum',
                icon: Icons.refresh,
                principal: true,
                onPressed: _verifica ? null : () => _verificaAcum(etape),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _dreapta(List<Dosar> etape, DateTime acum, List<DosarSalvat> salvate) {
    final sterse = {for (final s in salvate) s.dosar.cheie: s.sedinteSterse};
    final sedinte =
        <(Sedinta, Dosar, SedintaStearsa?)>[
          for (final d in etape) ...[
            for (final s in d.sedinte) (s, d, null),
            for (final x in sterse[d.cheie] ?? const <SedintaStearsa>[]) (x.sedinta, d, x),
          ],
        ]..sort((a, b) {
          final da = a.$1.data, db = b.$1.data;
          if (da == null || db == null) return da == null ? (db == null ? 0 : 1) : -1;
          return db.compareTo(da);
        });
    final caiAtac = caiAtacUnice(
      [
        for (final d in etape)
          for (final c in d.caiAtac) (c, d),
      ],
      (r) => r.$2,
      (r) => r.$1,
    );
    final lista = switch (_fila) {
      _Fila.sedinte => KeyedSubtree(
        key: _lista,
        child: _Sedinte(sedinte: sedinte, maiMulteEtape: etape.length > 1, acum: acum),
      ),
      _Fila.caiAtac => _CaiAtac(caiAtac),
    };
    // Coloana din dreapta are înălțimea celei din stânga doar când ședințele
    // nu încap; atunci apare „Toate ședințele”. Altfel, cât îi trebuie.
    const antetFile = 54.0;
    final stanga = _inaltimeStanga == null
        ? null
        : (_inaltimeStanga! < 480 ? 480.0 : _inaltimeStanga!);
    final nuIncap =
        stanga != null && _inaltimeLista != null && _inaltimeLista! + antetFile > stanga + 1;
    final limitat = !_toateSedintele && _fila == _Fila.sedinte && nuIncap;
    final inaltime = limitat ? stanga : null;
    return Panou(
      child: SizedBox(
        height: inaltime,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: D.linie)),
              ),
              child: Row(
                children: [
                  _FilaBtn(
                    'Ședințe',
                    sedinte.length,
                    _fila == _Fila.sedinte,
                    () => setState(() => _fila = _Fila.sedinte),
                  ),
                  const SizedBox(width: 26),
                  _FilaBtn(
                    'Căi de atac',
                    caiAtac.length,
                    _fila == _Fila.caiAtac,
                    () => setState(() => _fila = _Fila.caiAtac),
                  ),
                ],
              ),
            ),
            if (inaltime != null) ...[
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: SingleChildScrollView(
                        physics: const NeverScrollableScrollPhysics(),
                        child: lista,
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 60,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [D.panou.withValues(alpha: 0), D.panou],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              _Subsol(
                'Toate ședințele (${sedinte.length}) ›',
                () => setState(() => _toateSedintele = true),
              ),
            ] else ...[
              lista,
              if (_toateSedintele && _fila == _Fila.sedinte && nuIncap)
                _Subsol('Arată mai puține', () => setState(() => _toateSedintele = false)),
            ],
          ],
        ),
      ),
    );
  }
}

class _Subsol extends StatelessWidget {
  final String text;
  final VoidCallback onTap;
  const _Subsol(this.text, this.onTap);

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 13),
      decoration: BoxDecoration(
        color: D.antetTabel,
        border: Border(top: BorderSide(color: D.linieFina)),
      ),
      alignment: Alignment.center,
      child: Text(
        text,
        style: TextStyle(fontSize: 13, color: D.navy, fontWeight: FontWeight.w600),
      ),
    ),
  );
}

class _FilaBtn extends StatelessWidget {
  final String text;
  final int numar;
  final bool activa;
  final VoidCallback onTap;
  const _FilaBtn(this.text, this.numar, this.activa, this.onTap);

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.fromLTRB(0, 15, 0, 13),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: activa ? D.navy : Colors.transparent, width: 2)),
      ),
      child: Row(
        children: [
          Text(
            text,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: activa ? D.text : D.textSecundar,
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
            decoration: BoxDecoration(
              color: activa ? D.soft : D.hover,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '$numar',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: activa ? D.navy : D.textSecundar,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Tag extends StatelessWidget {
  final String text;
  final (Color, Color) culori;
  final bool mare;
  const _Tag(this.text, this.culori, {this.mare = false});

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: mare ? 10 : 9, vertical: mare ? 4 : 3),
    decoration: BoxDecoration(color: culori.$1, borderRadius: BorderRadius.circular(mare ? 20 : 6)),
    child: Text(
      mare ? text : text.toUpperCase(),
      style: TextStyle(
        fontSize: mare ? 12 : 11,
        fontWeight: FontWeight.w700,
        letterSpacing: mare ? 0 : 0.6,
        color: culori.$2,
      ),
    ),
  );
}

/// Cardurile etapelor: Fond › Apel › Recurs; clic pe una o deschide.
class _Etape extends StatelessWidget {
  final List<Dosar> etape;
  final Dosar aleasa;
  final DateTime acum;
  final ValueChanged<Dosar> onAlege;
  const _Etape({
    required this.etape,
    required this.aleasa,
    required this.acum,
    required this.onAlege,
  });

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, d) in etape.indexed) ...[
            if (i > 0)
              SizedBox(
                width: 36,
                child: Icon(Icons.chevron_right, color: D.textSecundar, size: 20),
              ),
            Expanded(child: _card(d)),
          ],
        ],
      ),
    );
  }

  Widget _card(Dosar d) {
    final activ = d.cheie == aleasa.cheie;
    final culori = _culoriEtapa(d);
    Sedinta? hotarare;
    for (final s in d.sedinteSortate) {
      if (s.data != null && !s.data!.isAfter(acum) && esteHotarare(s)) {
        hotarare = s;
        break;
      }
    }
    final sedinte = d.sedinte.length;
    final nrSed = sedinte == 1 ? '1 ședință' : '$sedinte ședințe';
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => onAlege(d),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: activ ? culori.$2 : D.linie, width: activ ? 1.6 : 1),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.alphaBlend(culori.$1.withValues(alpha: activ ? 0.9 : 0.45), D.panou),
                D.panou,
              ],
            ),
            boxShadow: activ
                ? [
                    BoxShadow(
                      color: culori.$2.withValues(alpha: 0.15),
                      blurRadius: 20,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              _Tag(numeEtapa(d), culori),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      [d.instanta, d.sectie].where((x) => x.isNotEmpty).join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 3),
                    Text.rich(
                      TextSpan(
                        style: stilMic,
                        children: hotarare == null
                            ? [TextSpan(text: 'În curs · $nrSed')]
                            : [
                                TextSpan(text: 'Soluție ${dataScurta(hotarare.data)} · '),
                                TextSpan(
                                  text: numeSolutieDetaliat(hotarare),
                                  style: TextStyle(
                                    color: _culoareSolutie(hotarare),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                TextSpan(text: ' · $nrSed'),
                              ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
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

bool esteHotarare(Sedinta s) {
  final t = '${s.document} ${s.solutie}'.toLowerCase();
  return t.contains('hot') || t.contains('sentin') || t.contains('decizi');
}

Color _culoareSolutie(Sedinta s) {
  final t = _faraDiacritice('${s.solutie} ${s.solutieSumar}');
  if (t.startsWith('admite') || t.startsWith('admis')) return D.verde;
  if (t.startsWith('respin')) return D.rosu;
  if (t.startsWith('aman')) return D.portocaliu;
  return D.textMediu;
}

TipEticheta _tipSolutie(Sedinta s) {
  final t = _faraDiacritice('${s.solutie} ${s.solutieSumar}');
  if (t.startsWith('admite') || t.startsWith('admis')) return TipEticheta.verde;
  if (t.startsWith('respin')) return TipEticheta.rosu;
  if (t.startsWith('aman') || t.startsWith('suspend')) return TipEticheta.galben;
  return TipEticheta.gri;
}

/// Următorul termen, ultima soluție, instanța, data înregistrării.
class _Casete extends StatelessWidget {
  final Dosar dosar;
  final List<Dosar> etape;
  final DateTime acum;
  const _Casete({required this.dosar, required this.etape, required this.acum});

  @override
  Widget build(BuildContext context) {
    Sedinta? urm;
    for (final d in etape) {
      final s = urmatorulTermen(d, acum);
      if (s != null && (urm == null || s.data!.isBefore(urm.data!))) urm = s;
    }
    Sedinta? ultima;
    for (final d in etape) {
      for (final s in d.sedinte) {
        if (s.data == null || s.data!.isAfter(acum) || s.solutie.isEmpty) continue;
        if (ultima == null || s.data!.isAfter(ultima.data!)) ultima = s;
      }
    }
    final azi = DateTime(acum.year, acum.month, acum.day);
    final zile = urm == null
        ? 0
        : DateTime(urm.data!.year, urm.data!.month, urm.data!.day).difference(azi).inDays;
    final peste = zile == 0
        ? 'azi'
        : zile == 1
        ? 'mâine'
        : 'peste $zile zile';
    String scurt(String x) {
      final t = x.replaceAll(RegExp(r'\s+'), ' ').trim();
      return t.length > 48 ? '${t.substring(0, 47)}…' : t;
    }

    final auriu = D.auriu;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _Caseta(
              eticheta: 'Următorul termen',
              culoare: auriu,
              evidentiata: urm != null,
              valoare: urm == null
                  ? 'Niciun termen'
                  : '${dataLunga(urm.data!)}${urm.ora.isEmpty ? '' : ' · ${urm.ora}'}',
              culoareValoare: urm == null ? null : auriu,
              sub: urm == null
                  ? 'Portalul nu are termene viitoare'
                  : [peste, if (urm.complet.isNotEmpty) completCuEticheta(urm.complet)].join(' · '),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: _Caseta(
              eticheta: 'Ultima soluție',
              culoare: D.portocaliu,
              valoare: ultima == null ? '—' : numeSolutieDetaliat(ultima),
              sub: ultima == null
                  ? 'Nicio soluție încă'
                  : [
                      dataScurta(ultima.data),
                      if (ultima.solutieSumar.isNotEmpty) scurt(ultima.solutieSumar),
                    ].join(' · '),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: _Caseta(
              eticheta: 'Instanța',
              culoare: culoriTip(TipNotificare.caleAtac).$2,
              valoare: dosar.instanta,
              sub: dosar.sectie.isEmpty ? '—' : dosar.sectie,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: _Caseta(
              eticheta: 'Înregistrat',
              culoare: D.navy,
              valoare: dataScurta(dosar.data),
              sub: [dosar.categorie, dosar.sursaPortal].where((x) => x.isNotEmpty).join(' · '),
            ),
          ),
        ],
      ),
    );
  }
}

class _Caseta extends StatelessWidget {
  final String eticheta, valoare, sub;
  final Color culoare;
  final Color? culoareValoare;
  final bool evidentiata;
  const _Caseta({
    required this.eticheta,
    required this.valoare,
    required this.sub,
    required this.culoare,
    this.culoareValoare,
    this.evidentiata = false,
  });

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: D.linie),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          evidentiata ? Color.alphaBlend(culoare.withValues(alpha: 0.12), D.panou) : D.panou,
          D.panou,
        ],
      ),
    ),
    clipBehavior: Clip.antiAlias,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(width: 4, color: culoare),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 15, 16, 15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  eticheta.toUpperCase(),
                  style: stilAntetTabel.copyWith(fontSize: 11, letterSpacing: 0.8),
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    valoare,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w600,
                      color: culoareValoare ?? D.text,
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: stilMic),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

/// Părțile, câte două pe rând, cu calitatea din etapa aleasă și de la fond.
class _Parti extends StatelessWidget {
  final Dosar dosar;
  final List<Dosar> etape;
  const _Parti({required this.dosar, required this.etape});

  @override
  Widget build(BuildContext context) {
    final clienti = ClientService.instance;
    final fond = etape.first;
    String? laFond(Parte p) {
      if (identical(fond, dosar) || fond.cheie == dosar.cheie) return null;
      final n = _faraDiacritice(p.nume);
      for (final q in fond.parti) {
        if (_faraDiacritice(q.nume) == n && q.calitate.isNotEmpty) return '${q.calitate} la fond';
      }
      return null;
    }

    final mele = clienti.partileMele(dosar).length;
    final areMea = mele > 0;
    return Panou(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AntetPanou(
            'Părți',
            dreapta: areMea
                ? Text(
                    mele == 1 ? '★ Partea mea' : '★ Părțile mele · $mele',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: D.auriu),
                  )
                : Text('${dosar.parti.length}', style: stilMic),
          ),
          if (dosar.parti.isEmpty)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text('Portalul nu dă părțile acestui dosar.', style: stilSub),
            )
          else
            Padding(
              padding: const EdgeInsets.all(16),
              child: () {
                final carduri = <Widget>[
                  for (final p in dosar.parti)
                    _CardParte(
                      parte: p,
                      mea: clienti.esteClient(dosar, p),
                      laFond: laFond(p),
                      onStea: () => comutaParteaMea(context, dosar, p),
                    ),
                  if (!areMea && dosar.parti.length.isOdd)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: D.linie),
                      ),
                      child: Center(child: Text('Marchează partea ta cu ★', style: stilMic)),
                    ),
                ];
                return Column(
                  children: [
                    for (var i = 0; i < carduri.length; i += 2) ...[
                      if (i > 0) const SizedBox(height: 12),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: carduri[i]),
                            const SizedBox(width: 12),
                            Expanded(
                              child: i + 1 < carduri.length ? carduri[i + 1] : const SizedBox(),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                );
              }(),
            ),
        ],
      ),
    );
  }
}

class _CardParte extends StatelessWidget {
  final Parte parte;
  final bool mea;
  final String? laFond;
  final VoidCallback onStea;
  const _CardParte({
    required this.parte,
    required this.mea,
    required this.laFond,
    required this.onStea,
  });

  @override
  Widget build(BuildContext context) {
    final auriu = D.auriu;
    final (fundalRol, textRol) = mea
        ? (Color.alphaBlend(auriu.withValues(alpha: 0.18), D.panou), auriu)
        : _culoriRol(parte.calitate);
    return Container(
      constraints: const BoxConstraints(minHeight: 92),
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: mea ? auriu.withValues(alpha: 0.45) : D.linie),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            mea ? Color.alphaBlend(auriu.withValues(alpha: 0.12), D.panou) : D.antetTabel,
            mea ? D.panou : D.antetTabel,
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (parte.calitate.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: fundalRol,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    parte.calitate,
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: textRol),
                  ),
                ),
              const Spacer(),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: mea ? 'Nu mai e partea mea' : 'Marchează drept partea mea',
                icon: Icon(
                  mea ? Icons.star : Icons.star_border,
                  size: 19,
                  color: mea ? auriu : D.textSecundar,
                ),
                onPressed: onStea,
              ),
            ],
          ),
          const SizedBox(height: 2),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: SelectableText(
              numeFrumos(parte.nume),
              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
            ),
          ),
          if (laFond != null && !mea) ...[
            const SizedBox(height: 2),
            Text(laFond!, style: stilMic.copyWith(fontSize: 12)),
          ],
          if (mea) ...[
            const SizedBox(height: 2),
            Text(
              'Partea mea',
              style: TextStyle(fontSize: 12, color: auriu, fontWeight: FontWeight.w500),
            ),
          ],
        ],
      ),
    );
  }
}

(Color, Color) _culoriRol(String calitate) {
  final c = _faraDiacritice(calitate);
  if (RegExp(r'^(apelant|recurent|contestator|petent|reclamant|creditor)').hasMatch(c)) {
    return culoriTip(TipNotificare.termen);
  }
  if (RegExp(r'^(intimat|parat|debitor)').hasMatch(c)) return culoriTip(TipNotificare.caleAtac);
  return culoriTip(TipNotificare.alta);
}

/// Detaliile într-o grilă de 3 × 2.
class _Detalii extends StatelessWidget {
  final Dosar dosar;
  final List<Dosar> etape;
  final DateTime acum;
  const _Detalii({required this.dosar, required this.etape, required this.acum});

  @override
  Widget build(BuildContext context) {
    final complet = (urmatorulTermen(dosar, acum) ?? ultimaSedinta(dosar, acum))?.complet ?? '';
    final fond = etape.first;
    final campuri = [
      (
        'Obiect',
        dosar.obiect.isEmpty ? '' : '${dosar.obiect[0].toUpperCase()}${dosar.obiect.substring(1)}',
      ),
      ('Materie', dosar.categorie),
      ('Complet', complet),
      ('Secție', dosar.sectie),
      (etape.length > 1 ? 'Înregistrat la fond' : 'Înregistrat', dataScurta(fond.data)),
      ('Sursa', dosar.sursaPortal),
    ];
    Widget celula(int i) {
      final (k, v) = campuri[i];
      return Expanded(
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 13, 16, 13),
          decoration: BoxDecoration(
            border: Border(
              right: i % 3 == 2 ? BorderSide.none : BorderSide(color: D.linieFina),
              bottom: i < 3 ? BorderSide(color: D.linieFina) : BorderSide.none,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                k.toUpperCase(),
                style: stilAntetTabel.copyWith(fontSize: 11, letterSpacing: 0.7),
              ),
              const SizedBox(height: 5),
              SelectableText(
                v.isEmpty ? '—' : v,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
      );
    }

    return Panou(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AntetPanou('Detalii'),
          for (final r in [0, 3])
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [celula(r), celula(r + 1), celula(r + 2)],
              ),
            ),
        ],
      ),
    );
  }
}

/// Schimbările recente, ca listă cronologică cu pictograme.
class _Schimbari extends StatelessWidget {
  final List<DosarSalvat> salvate;
  final DateTime acum;
  const _Schimbari({required this.salvate, required this.acum});

  @override
  Widget build(BuildContext context) {
    final toate = [for (final s in salvate) ...s.modificari]
      ..sort((a, b) => b.detectataLa.compareTo(a.detectataLa));
    final arata = toate.take(4).toList();
    DateTime? verificat;
    for (final s in salvate) {
      final v = s.ultimaVerificare;
      if (v != null && (verificat == null || v.isAfter(verificat))) verificat = v;
    }
    return Panou(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AntetPanou(
            'Schimbări recente',
            dreapta: verificat == null
                ? null
                : Text('ultima verificare: ${candRelativ(verificat, acum: acum)}', style: stilMic),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
            child: Column(
              children: [for (final (i, m) in arata.indexed) _rand(m, i == arata.length - 1)],
            ),
          ),
        ],
      ),
    );
  }

  Widget _rand(Modificare m, bool ultimul) {
    final s = descompuneSchimbarea(m.text);
    final (fundal, culoare) = culoriTip(s.tip);
    final icon = switch (s.tip) {
      TipNotificare.termen => Icons.schedule,
      TipNotificare.solutie => Icons.gavel,
      TipNotificare.document => Icons.description_outlined,
      TipNotificare.caleAtac => Icons.north_east,
      TipNotificare.parti => Icons.people_outline,
      TipNotificare.instanta => Icons.account_balance_outlined,
      TipNotificare.alta => Icons.edit_note,
    };
    final text = s.text.isEmpty ? s.text : '${s.text[0].toUpperCase()}${s.text.substring(1)}';
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 34,
            child: Column(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(color: fundal, borderRadius: BorderRadius.circular(10)),
                  child: Icon(icon, size: 17, color: culoare),
                ),
                if (!ultimul) Expanded(child: Container(width: 2, color: D.linie)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.eticheta,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [text, if (s.detaliu != null && s.detaliu!.isNotEmpty) s.detaliu!].join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: stilMic,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              candRelativ(m.detectataLa, acum: acum),
              style: stilMic.copyWith(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ședințele tuturor etapelor, cele mai noi primele.
class _Sedinte extends StatefulWidget {
  final List<(Sedinta, Dosar, SedintaStearsa?)> sedinte;
  final bool maiMulteEtape;
  final DateTime acum;
  const _Sedinte({required this.sedinte, required this.maiMulteEtape, required this.acum});

  @override
  State<_Sedinte> createState() => _SedinteState();
}

class _SedinteState extends State<_Sedinte> {
  final _deschise = <int>{};

  @override
  Widget build(BuildContext context) {
    final acum = widget.acum;
    final azi = DateTime(acum.year, acum.month, acum.day);
    if (widget.sedinte.isEmpty) {
      return const PanouGol(
        icon: Icons.event_busy_outlined,
        titlu: 'Nicio ședință',
        text: 'Portalul nu are încă ședințe pentru acest dosar.',
      );
    }
    Sedinta? urmator;
    bool viitoare(Sedinta s) =>
        s.data != null && !s.data!.isBefore(azi) && s.solutie.isEmpty && s.solutieSumar.isEmpty;
    for (final (s, _, st) in widget.sedinte) {
      if (st == null && viitoare(s)) urmator = s;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, (s, d, st)) in widget.sedinte.indexed)
          _rand(i, s, d, identical(s, urmator), st == null && viitoare(s), st),
      ],
    );
  }

  Widget _rand(int i, Sedinta s, Dosar d, bool urmator, bool viitoare, [SedintaStearsa? st]) {
    final taiat = st == null ? null : TextDecoration.lineThrough;
    final z = s.data;
    final lung = s.solutieSumar.length > 600;
    final deschis = _deschise.contains(i);
    final meta = [
      if (s.complet.isNotEmpty) completCuEticheta(s.complet),
      if (widget.maiMulteEtape) numeEtapa(d),
    ].join(' · ');
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: D.linieFina)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 68,
            height: 60,
            decoration: BoxDecoration(
              color: urmator ? D.soft : D.antetTabel,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: urmator ? D.navy : D.linie, width: urmator ? 1.4 : 1),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  z == null ? '—' : z.day.toString().padLeft(2, '0'),
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    height: 1.1,
                    color: D.text,
                  ),
                ),
                Text(
                  z == null
                      ? ''
                      : '${_luniScurte[z.month - 1].toUpperCase()}${z.year != widget.acum.year ? ' ${z.year % 100}' : ''}',
                  style: stilMic.copyWith(fontSize: 11, letterSpacing: 0.6),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text:
                                  [if (z != null) _zileLungi[z.weekday - 1]].join() +
                                  (s.ora.isEmpty ? '' : ', ${s.ora}'),
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: st == null ? D.text : D.gri,
                                decoration: taiat,
                              ),
                            ),
                            if (meta.isNotEmpty)
                              TextSpan(
                                text: ' · $meta',
                                style: stilMic.copyWith(fontSize: 13, decoration: taiat),
                              ),
                          ],
                        ),
                        style: const TextStyle(fontSize: 13),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 10),
                    if (st != null)
                      Eticheta(
                        st.doarSolutia ? 'Soluție scoasă de pe portal' : 'Șters de pe portal',
                        tip: TipEticheta.gri,
                      )
                    else if (viitoare)
                      Eticheta(urmator ? 'Termen viitor' : 'Termen')
                    else if (s.solutie.isNotEmpty || s.solutieSumar.isNotEmpty)
                      Eticheta(etichetaSolutie(s), tip: _tipSolutie(s)),
                  ],
                ),
                if (s.solutieSumar.isNotEmpty) ...[
                  const SizedBox(height: 7),
                  SelectableText(
                    lung && !deschis ? scurteazaLaFraza(s.solutieSumar, 520) : s.solutieSumar,
                    style: TextStyle(
                      color: st == null ? D.textMediu : D.gri,
                      height: 1.5,
                      fontSize: 13.5,
                      decoration: taiat,
                    ),
                  ),
                  if (lung)
                    InkWell(
                      onTap: () => setState(() => deschis ? _deschise.remove(i) : _deschise.add(i)),
                      child: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          deschis ? 'Arată mai puțin' : 'Arată tot textul',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: D.navy,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                ],
                if (st != null) ...[
                  const SizedBox(height: 5),
                  Text(
                    'Apărea pe portal până la ${dataScurta(st.stearsaLa)}',
                    style: stilMic.copyWith(fontSize: 12),
                  ),
                ] else if (s.document.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    [
                      numeDocument(s.document),
                      if (s.numarDocument.isNotEmpty) 'nr. ${s.numarDocument}',
                      if (s.dataDocument != null) dataScurta(s.dataDocument),
                    ].join(' · '),
                    style: stilMic.copyWith(fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CaiAtac extends StatelessWidget {
  final List<(CaleAtac, Dosar)> cai;
  const _CaiAtac(this.cai);

  @override
  Widget build(BuildContext context) {
    if (cai.isEmpty) {
      return const PanouGol(
        icon: Icons.gavel_outlined,
        titlu: 'Nicio cale de atac',
        text: 'Portalul nu arată căi de atac declarate.',
      );
    }
    return Tabel(
      coloane: const ['Data', 'Tip', 'Declarată de', 'Etapa'],
      flex: const [18, 24, 40, 18],
      randuri: [
        for (final (c, d) in cai)
          [
            textRand(dataScurta(c.dataDeclarare)),
            textRand(c.tip),
            textRand(numeFrumos(c.parteDeclaratoare)),
            textRand(numeEtapa(d)),
          ],
      ],
    );
  }
}

/// Un rând de etapă în lista de dosare: „FOND Judecătoria Sector 1 · Admite”.
class EtapaRand extends StatelessWidget {
  final Dosar dosar;
  final DateTime acum;
  const EtapaRand(this.dosar, {super.key, required this.acum});

  @override
  Widget build(BuildContext context) {
    Sedinta? hotarare;
    for (final s in dosar.sedinteSortate) {
      if (s.data != null && !s.data!.isAfter(acum) && esteHotarare(s)) {
        hotarare = s;
        break;
      }
    }
    return Row(
      children: [
        SizedBox(
          width: 62,
          child: Align(
            alignment: Alignment.centerLeft,
            child: _Tag(numeEtapa(dosar), _culoriEtapa(dosar)),
          ),
        ),
        Flexible(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: dosar.instanta,
                  style: TextStyle(color: D.text),
                ),
                hotarare == null
                    ? TextSpan(text: ' · în curs', style: stilMic)
                    : TextSpan(
                        text: ' · ${numeSolutieDetaliat(hotarare)}',
                        style: TextStyle(color: _culoareSolutie(hotarare)),
                      ),
              ],
            ),
            style: const TextStyle(fontSize: 13),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// „Complet 16” rămâne așa; „C3” devine „Complet C3”.
String completCuEticheta(String c) => c.toLowerCase().startsWith('complet') ? c : 'Complet $c';

/// Textul tăiat la sfârșitul unei fraze, nu în mijlocul unui cuvânt.
String scurteazaLaFraza(String t, int max) {
  if (t.length <= max) return t;
  final bucata = t.substring(0, max);
  final p = bucata.lastIndexOf(RegExp(r'[.;]\s'));
  if (p > max ~/ 2) return '${bucata.substring(0, p + 1)} …';
  final sp = bucata.lastIndexOf(' ');
  return '${bucata.substring(0, sp > 0 ? sp : max).trimRight()}…';
}

/// Eticheta scurtă și întreagă a soluției unei ședințe: „Respinge”,
/// „Admite excepția”, „Declină competența” (nu „Respinge cererea de”).
String etichetaSolutie(Sedinta s) {
  final t = _faraDiacritice('${s.solutie} ${s.solutieSumar}');
  for (final (re, nume) in _eticheteSolutii) {
    if (RegExp(re).hasMatch(t)) return nume;
  }
  return numeSolutieDetaliat(s);
}

const _eticheteSolutii = [
  (r'declina competenta', 'Declină competența'),
  (r'^admite (in )?exceptia', 'Admite excepția'),
  (r'^respinge (in )?exceptia', 'Respinge excepția'),
  (r'^admite in parte', 'Admite în parte'),
  (r'^admite', 'Admite'),
  (r'^admis', 'Admite'),
  (r'^respinge', 'Respinge'),
  (r'^respins', 'Respinge'),
  (r'^declin', 'Declină competența'),
  (r'^aman(a)? pronuntarea', 'Amână pronunțarea'),
  (r'^aman', 'Amână cauza'),
  (r'^suspend', 'Suspendă'),
  (r'^repune', 'Repune pe rol'),
  (r'^anuleaza', 'Anulează'),
  (r'^constata', 'Constată'),
  (r'^ia act', 'Ia act'),
  (r'^inchide', 'Închide'),
  (r'^perim', 'Perimare'),
  (r'^disjunge', 'Disjunge'),
  (r'^conexeaza', 'Conexează'),
  (r'^trimite', 'Trimite'),
  (r'^inceteaza', 'Încetează'),
];
