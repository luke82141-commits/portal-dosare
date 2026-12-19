import 'package:flutter/material.dart';

import '../desktop/dosar_desktop.dart' show numeFrumos;
import '../models/dosar_model.dart';
import '../services/biblioteca_service.dart';
import '../services/client_service.dart';
import '../services/statistica_personalizata.dart' show etapePeNumar;
import '../theme/app_theme.dart';

/// Dosarele urmărite (fond și căi de atac = un dosar, după număr) în care
/// nu e lămurit cine e partea mea: n-am ales nicio parte și nici n-am spus
/// „Nu reprezint pe nimeni”. Etapele, de la fond la ultima cale de atac.
List<List<DosarSalvat>> dosareFaraParteaMea(
  Iterable<DosarSalvat> urmarite,
  ClientService clienti,
) => [
  for (final g in etapePeNumar(urmarite).values)
    if (!g.any((s) => clienti.lamurit(s.dosar))) g,
];

/// O parte din dosarele urmărite: numele de afișat și numerele dosarelor în
/// care apare.
class ParteUrmarita {
  final String cheie;
  final String nume;
  final Set<String> numere;
  ParteUrmarita(this.cheie, this.nume, this.numere);
}

/// Toate părțile din dosarele urmărite, cele care apar în cele mai multe
/// dosare primele.
List<ParteUrmarita> partiUrmarite(Iterable<DosarSalvat> urmarite) {
  final m = <String, ParteUrmarita>{};
  for (final s in urmarite) {
    for (final p in s.dosar.parti) {
      final n = ClientService.numeParte(p.nume);
      if (n.isEmpty) continue;
      (m[n] ??= ParteUrmarita(n, numeFrumos(p.nume.trim()), {})).numere.add(s.dosar.numar);
    }
  }
  return m.values.toList()..sort((a, b) {
    final c = b.numere.length.compareTo(a.numere.length);
    return c != 0 ? c : a.nume.compareTo(b.nume);
  });
}

/// Deschide „Părțile mele”: fereastră pe ecran lat, pagină pe telefon.
Future<void> deschidePartileMele(BuildContext context) {
  final latime = MediaQuery.sizeOf(context).width;
  if (latime >= 900) {
    final inaltime = MediaQuery.sizeOf(context).height;
    return showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: AppColors.card,
        surfaceTintColor: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: SizedBox(
          width: 1000,
          height: (inaltime * 0.86).clamp(420, 760),
          child: const PartileMele(),
        ),
      ),
    );
  }
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: const Text('Părțile mele')),
        body: const PartileMele(ingust: true),
      ),
    ),
  );
}

/// „Părțile mele” (macheta 32): în stânga părțile pe care le reprezint peste
/// tot (bifă), în dreapta dosarele fără partea mea, cu părțile ca butoane
/// (oricâte). Se salvează pe loc, în cont.
class PartileMele extends StatefulWidget {
  final bool ingust;
  const PartileMele({super.key, this.ingust = false});

  @override
  State<PartileMele> createState() => _PartileMeleState();
}

class _PartileMeleState extends State<PartileMele> {
  static const _peP = 25;
  final _client = ClientService.instance;
  String _cautaParte = '';
  String _cautaDosar = '';
  int _pagina = 0;

  /// Numerele arătate în dreapta. Nu se recalculează la fiecare clic pe o
  /// parte, ca dosarul să nu dispară cât timp mai alegi părți în el.
  late List<String> _lista;

  @override
  void initState() {
    super.initState();
    _recalculeaza();
  }

  void _recalculeaza() {
    _lista = [
      for (final g in dosareFaraParteaMea(BibliotecaService.instance.urmarite, _client))
        g.first.dosar.numar,
    ];
  }

  String _fara(String s) => ClientService.numeParte(s);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_client, BibliotecaService.instance]),
    builder: (context, _) {
      final urmarite = BibliotecaService.instance.urmarite;
      final etape = etapePeNumar(urmarite);
      final ramase = dosareFaraParteaMea(urmarite, _client).length;
      final stanga = _stanga(urmarite);
      final dreapta = _dreapta(etape);
      final subsol = Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.outline)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                ramase == 0
                    ? 'Toate dosarele au partea ta aleasă'
                    : 'Mai ${ramase == 1 ? 'rămâne un dosar' : 'rămân $ramase dosare'} fără partea mea',
                style: TextStyle(color: AppColors.onSurfaceVariant, fontSize: 13.5),
              ),
            ),
            FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Gata')),
          ],
        ),
      );
      if (widget.ingust) {
        return DefaultTabController(
          length: 2,
          child: Column(
            children: [
              TabBar(
                tabs: [
                  const Tab(text: 'Peste tot'),
                  Tab(text: 'Fără parte · ${_lista.length}'),
                ],
              ),
              Expanded(child: TabBarView(children: [stanga, dreapta])),
              subsol,
            ],
          ),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(22, 16, 12, 14),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.outline)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Părțile mele',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.onSurface,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Închide',
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(width: 380, child: stanga),
                VerticalDivider(width: 1, color: AppColors.outline),
                Expanded(child: dreapta),
              ],
            ),
          ),
          subsol,
        ],
      );
    },
  );

  Widget _titlu(String text, String dreapta) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: AppColors.onSurface,
            ),
          ),
        ),
        Text(dreapta, style: TextStyle(fontSize: 12.5, color: AppColors.onSurfaceVariant)),
      ],
    ),
  );

  Widget _cautare(String hint, ValueChanged<String> onChanged) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: TextField(
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: hint,
        isDense: true,
        prefixIcon: const Icon(Icons.search, size: 18),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
  );

  Widget _stanga(List<DosarSalvat> urmarite) {
    final toate = partiUrmarite(urmarite);
    final globale = _client.globale;
    final q = _fara(_cautaParte);
    final gasite = [
      for (final p in toate)
        if (q.isEmpty || p.cheie.contains(q)) p,
    ];
    // Cele bifate întâi, apoi cele mai dese.
    gasite.sort((a, b) {
      final ga = globale.contains(a.cheie), gb = globale.contains(b.cheie);
      if (ga != gb) return ga ? -1 : 1;
      return 0;
    });
    final arata = gasite.take(150).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _titlu(
            'Părțile pe care le reprezint peste tot',
            '${toate.where((p) => globale.contains(p.cheie)).length} bifate',
          ),
          _cautare('Caută o parte…', (v) => setState(() => _cautaParte = v)),
          Expanded(
            child: ListView(
              children: [
                for (final p in arata)
                  InkWell(
                    onTap: () => _bifeaza(p, !globale.contains(p.cheie)),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: AppColors.outline.withValues(alpha: 0.5)),
                        ),
                      ),
                      child: Row(
                        children: [
                          Checkbox(
                            value: globale.contains(p.cheie),
                            activeColor: AppColors.accent,
                            onChanged: (v) => _bifeaza(p, v ?? false),
                          ),
                          Expanded(
                            child: Text(
                              p.nume,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13.5, color: AppColors.onSurface),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            p.numere.length == 1 ? '1 dosar' : '${p.numere.length} dosare',
                            style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (gasite.length > arata.length)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      'Încă ${gasite.length - arata.length} părți: caută după nume.',
                      style: TextStyle(fontSize: 12.5, color: AppColors.onSurfaceVariant),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 12, 4, 16),
                  child: Text(
                    'Bifată aici = partea mea în toate dosarele în care apare, și în cele '
                    'urmărite de acum înainte.',
                    style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _bifeaza(ParteUrmarita p, bool da) async {
    await _client.seteazaGlobala(p.cheie, da);
    if (mounted) setState(_recalculeaza);
  }

  Widget _dreapta(Map<String, List<DosarSalvat>> etape) {
    final q = _fara(_cautaDosar);
    final gasite = [
      for (final nr in _lista)
        if (etape[nr] case final g?)
          if (q.isEmpty ||
              nr.contains(_cautaDosar.trim()) ||
              g.any((s) => s.dosar.parti.any((p) => _fara(p.nume).contains(q))))
            g,
    ];
    final pagini = (gasite.length / _peP).ceil().clamp(1, 1 << 20);
    if (_pagina >= pagini) _pagina = pagini - 1;
    final pe = gasite.skip(_pagina * _peP).take(_peP).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _titlu(
            'Dosare fără partea mea · ${_lista.length}',
            widget.ingust ? '' : 'poți alege mai multe părți',
          ),
          _cautare(
            'Caută după număr sau parte…',
            (v) => setState(() {
              _cautaDosar = v;
              _pagina = 0;
            }),
          ),
          if (pagini > 1)
            Row(
              children: [
                IconButton(
                  tooltip: 'Pagina anterioară',
                  icon: const Icon(Icons.chevron_left),
                  onPressed: _pagina == 0 ? null : () => setState(() => _pagina--),
                ),
                Text(
                  'Pagina ${_pagina + 1} din $pagini',
                  style: TextStyle(fontSize: 13, color: AppColors.onSurfaceVariant),
                ),
                IconButton(
                  tooltip: 'Pagina următoare',
                  icon: const Icon(Icons.chevron_right),
                  onPressed: _pagina >= pagini - 1 ? null : () => setState(() => _pagina++),
                ),
              ],
            ),
          Expanded(
            child: gasite.isEmpty
                ? Center(
                    child: Text(
                      _lista.isEmpty
                          ? 'Toate dosarele au partea ta aleasă.'
                          : 'Niciun dosar pentru această căutare.',
                      style: TextStyle(color: AppColors.onSurfaceVariant),
                    ),
                  )
                : ListView(children: [for (final g in pe) _dosar(g)]),
          ),
        ],
      ),
    );
  }

  Widget _dosar(List<DosarSalvat> g) {
    final d = g.last.dosar;
    final nimeni = _client.nuReprezint(d);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.outline.withValues(alpha: 0.5))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: d.numar,
                  style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.onSurface),
                ),
                TextSpan(
                  text:
                      '   ${d.instanta}${d.stadiuProcesual.isEmpty ? '' : ' · ${d.stadiuProcesual.toLowerCase()}'}',
                  style: TextStyle(fontSize: 12.5, color: AppColors.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const SizedBox(height: 7),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final p in d.parti)
                if (p.nume.trim().isNotEmpty)
                  _Pastila(
                    text: numeFrumos(p.nume.trim()),
                    calitate: p.calitate,
                    aleasa: _client.esteClient(d, p),
                    onTap: () => _client.comuta(d, p),
                  ),
              _Pastila(
                text: 'Nu reprezint pe nimeni',
                aleasa: nimeni,
                onTap: () async {
                  if (nimeni) {
                    await _client.stergeAlegerea(d);
                  } else {
                    await _client.faraParti(d);
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Pastila extends StatelessWidget {
  final String text;
  final String calitate;
  final bool aleasa;
  final VoidCallback onTap;
  const _Pastila({
    required this.text,
    this.calitate = '',
    required this.aleasa,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final culoare = aleasa ? AppColors.accent : AppColors.onSurface;
    return Material(
      color: aleasa ? AppColors.accentContainer : Colors.transparent,
      shape: StadiumBorder(
        side: BorderSide(
          color: aleasa ? AppColors.accent.withValues(alpha: 0.6) : AppColors.outline,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          child: Text.rich(
            TextSpan(
              children: [
                if (aleasa)
                  TextSpan(
                    text: '★ ',
                    style: TextStyle(color: culoare),
                  ),
                TextSpan(
                  text: text,
                  style: TextStyle(
                    color: culoare,
                    fontWeight: aleasa ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
                if (calitate.isNotEmpty)
                  TextSpan(
                    text: '  $calitate',
                    style: TextStyle(fontSize: 11.5, color: AppColors.onSurfaceVariant),
                  ),
              ],
            ),
            style: const TextStyle(fontSize: 12.5),
          ),
        ),
      ),
    );
  }
}

/// Banda aurie din Urmărite / Monitorizate: „N dosare nu au partea ta
/// marcată”. „Mai târziu” o ascunde până la următoarea pornire.
class BandaPartileMele extends StatefulWidget {
  final EdgeInsetsGeometry margine;
  final bool ingust;
  const BandaPartileMele({super.key, this.margine = EdgeInsets.zero, this.ingust = false});

  static bool _amanata = false;

  @override
  State<BandaPartileMele> createState() => _BandaPartileMeleState();
}

class _BandaPartileMeleState extends State<BandaPartileMele> {
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([ClientService.instance, BibliotecaService.instance]),
    builder: (context, _) {
      if (BandaPartileMele._amanata) return const SizedBox.shrink();
      final n = dosareFaraParteaMea(
        BibliotecaService.instance.urmarite,
        ClientService.instance,
      ).length;
      if (n == 0) return const SizedBox.shrink();
      final text = Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: n == 1 ? 'Un dosar' : '$n dosare',
              style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.accent),
            ),
            TextSpan(text: n == 1 ? ' nu are partea ta marcată.' : ' nu au partea ta marcată.'),
            if (!widget.ingust)
              const TextSpan(
                text:
                    ' Fără ea, statisticile și rapoartele nu pot spune dacă o hotărâre e '
                    'favorabilă sau nu.',
              ),
          ],
        ),
        style: TextStyle(fontSize: widget.ingust ? 13 : 14, color: AppColors.onSurface),
      );
      final butoane = [
        TextButton(
          onPressed: () => setState(() => BandaPartileMele._amanata = true),
          child: const Text('Mai târziu'),
        ),
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.accent,
            side: BorderSide(color: AppColors.accent.withValues(alpha: 0.6)),
          ),
          onPressed: () => deschidePartileMele(context),
          child: const Text('Alege părțile'),
        ),
      ];
      return Container(
        margin: widget.margine,
        padding: EdgeInsets.fromLTRB(16, widget.ingust ? 10 : 12, 12, widget.ingust ? 6 : 12),
        decoration: BoxDecoration(
          color: AppColors.accentContainer,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.accent.withValues(alpha: 0.35)),
        ),
        child: widget.ingust
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  text,
                  Row(mainAxisAlignment: MainAxisAlignment.end, children: butoane),
                ],
              )
            : Row(
                children: [
                  Icon(Icons.star_rounded, color: AppColors.accent),
                  const SizedBox(width: 12),
                  Expanded(child: text),
                  const SizedBox(width: 12),
                  ...butoane,
                ],
              ),
      );
    },
  );
}
