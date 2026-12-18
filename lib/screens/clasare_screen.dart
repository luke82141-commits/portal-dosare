import 'package:flutter/material.dart';

import '../widgets/fisa_dosar_actiune.dart';
import '../models/dosar_model.dart';
import '../services/biblioteca_service.dart';
import '../services/clasare_service.dart';
import '../services/excel_service.dart' show ultimaHotarare;
import '../services/statistica_personalizata.dart' show etapePeNumar;
import '../theme/app_theme.dart';
import '../desktop/dosar_desktop.dart' show numeEtapa, numeFrumos;
import '../utils/formatare.dart';
import 'dosar_detaliu_screen.dart';

enum _Fila { propuse, asteapta, clasate }

/// Clasarea dosarelor pe telefon (macheta 23): aplicația propune, omul clasează.
class ClasareScreen extends StatefulWidget {
  final DateTime? acum;
  const ClasareScreen({super.key, this.acum});

  @override
  State<ClasareScreen> createState() => _ClasareScreenState();
}

class _ClasareScreenState extends State<ClasareScreen> {
  _Fila _fila = _Fila.propuse;
  String _text = '';
  int _pagina = 0;
  static const _peP = 25;
  final _scroll = ScrollController();

  /// Ordinea pe fiecare filă: criteriul și sensul (true = cele mai vechi / A→Z întâi).
  final Map<_Fila, (OrdineClasare, bool)> _ordine = {
    _Fila.propuse: (OrdineClasare.dataDosar, true),
    _Fila.asteapta: (OrdineClasare.definitiva, true),
    _Fila.clasate: (OrdineClasare.dataClasare, false),
  };

  @override
  void initState() {
    super.initState();
    ClasareService.instance.incarca();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  static String _simplu(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[ăâ]'), 'a')
      .replaceAll('î', 'i')
      .replaceAll(RegExp('[șş]'), 's')
      .replaceAll(RegExp('[țţ]'), 't');

  bool _trece(List<DosarSalvat> etape) {
    final t = _simplu(_text.trim());
    if (t.isEmpty) return true;
    return etape.any((s) {
      final d = s.dosar;
      return _simplu(
        '${d.numar} ${d.obiect} ${d.instanta} ${d.parti.map((p) => p.nume).join(' ')}',
      ).contains(t);
    });
  }

  Future<void> _claseaza(List<String> numere) async {
    if (numere.isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);
    await ClasareService.instance.claseaza(numere);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          numere.length == 1 ? 'Am clasat ${numere.first}.' : 'Am clasat ${numere.length} dosare.',
        ),
        action: SnackBarAction(
          label: 'Anulează',
          onPressed: () => ClasareService.instance.readu(numere),
        ),
      ),
    );
  }

  Future<void> _readu(String numar) async {
    final messenger = ScaffoldMessenger.of(context);
    await ClasareService.instance.readu([numar]);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text('$numar e din nou la Urmărite.')));
  }

  void _deschide(Dosar d) => Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => DosarDetaliuScreen(dosar: d)),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Clasare'),
        actions: [
          PopupMenuButton<OrdineClasare?>(
            tooltip: 'Ordonează',
            icon: const Icon(Icons.sort),
            onSelected: (n) => setState(() {
              final (o, cresc) = _ordine[_fila]!;
              _ordine[_fila] = n == null
                  ? (o, !cresc)
                  : (n, n != OrdineClasare.dataClasare);
              _pagina = 0;
            }),
            itemBuilder: (_) {
              final (o, cresc) = _ordine[_fila]!;
              final text = ordineDupaText(o);
              return [
                for (final n in ordiniClasare(clasate: _fila == _Fila.clasate))
                  CheckedPopupMenuItem(value: n, checked: n == o, child: Text(numeOrdineClasare[n]!)),
                const PopupMenuDivider(),
                PopupMenuItem<OrdineClasare?>(
                  value: null,
                  child: Row(
                    children: [
                      Icon(cresc ? Icons.arrow_downward : Icons.arrow_upward, size: 18),
                      const SizedBox(width: 10),
                      Text(
                        text
                            ? (cresc ? 'Z → A' : 'A → Z')
                            : (cresc ? 'Cele mai noi întâi' : 'Cele mai vechi întâi'),
                      ),
                    ],
                  ),
                ),
              ];
            },
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([BibliotecaService.instance, ClasareService.instance]),
        builder: (context, _) {
          final acum = widget.acum ?? DateTime.now();
          final toate = BibliotecaService.instance.dosare;
          final clasare = ClasareService.instance;
          final peNumar = etapePeNumar(toate);
          final propuneri = propuneriClasare(toate, clasare.numere, acum);
          final propuse = [
            for (final p in propuneri)
              if (p.tip == TipPropunere.deClasat && _trece(p.etape)) p,
          ];
          final asteapta = [
            for (final p in propuneri)
              if (p.tip == TipPropunere.asteapta && _trece(p.etape)) p,
          ];
          final clasate = [
            for (final e in clasare.clasate.entries)
              if (peNumar[e.key] case final g? when _trece(g)) (e.key, e.value, g),
          ];
          for (final (f, l) in [(_Fila.propuse, propuse), (_Fila.asteapta, asteapta)]) {
            final (o, cresc) = _ordine[f]!;
            ordoneazaClasare<PropunereClasare>(
              l,
              (p) => cheieOrdineClasare(
                o,
                p.etape,
                hotarare: p.hotarare,
                definitivaLa: p.definitivaLa,
              ),
              cresc,
            );
          }
          final (oc, crescC) = _ordine[_Fila.clasate]!;
          ordoneazaClasare<(String, DateTime, List<DosarSalvat>)>(
            clasate,
            (c) => cheieOrdineClasare(
              oc,
              c.$3,
              hotarare: oc == OrdineClasare.dataHotarare ? ultimaHotarare(c.$3.last.dosar) : null,
              clasatLa: c.$2,
            ),
            crescC,
          );
          final numar = {
            _Fila.propuse: propuse.length,
            _Fila.asteapta: asteapta.length,
            _Fila.clasate: clasate.length,
          };
          final total = numar[_fila]!;
          final pagini = (total / _peP).ceil().clamp(1, 1 << 20);
          if (_pagina >= pagini) _pagina = pagini - 1;
          final deLa = _pagina * _peP;
          final panaLa = (deLa + _peP).clamp(0, total);

          final carduri = switch (_fila) {
            _Fila.propuse => [
              for (final p in propuse.sublist(deLa, panaLa))
                _Card(
                  etape: p.etape,
                  pastila: p.titlu,
                  tip: _Pastila.verde,
                  jos: p.detaliu,
                  hotarare: p.hotarare,
                  buton: 'Clasează',
                  onButon: () => _claseaza([p.numar]),
                  onTap: () => _deschide(p.ultima.dosar),
                ),
            ],
            _Fila.asteapta => [
              for (final p in asteapta.sublist(deLa, panaLa))
                _Card(
                  etape: p.etape,
                  pastila: p.titlu,
                  tip: _Pastila.galben,
                  jos: p.detaliu,
                  hotarare: p.hotarare,
                  onTap: () => _deschide(p.ultima.dosar),
                ),
            ],
            _Fila.clasate => [
              for (final (n, la, g) in clasate.sublist(deLa, panaLa))
                _Card(
                  etape: g,
                  pastila: 'Clasat ${formateazaData(la)}',
                  tip: _Pastila.gri,
                  buton: 'Readu la urmărite',
                  onButon: () => _readu(n),
                  onTap: () => _deschide(g.last.dosar),
                ),
            ],
          };

          return ListView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final f in _Fila.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(
                            '${switch (f) {
                              _Fila.propuse => 'Propuse',
                              _Fila.asteapta => 'Așteaptă',
                              _Fila.clasate => 'Clasate',
                            }} ${numar[f]}',
                          ),
                          selected: _fila == f,
                          onSelected: (_) => setState(() {
                            _fila = f;
                            _pagina = 0;
                          }),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                onChanged: (v) => setState(() {
                  _text = v;
                  _pagina = 0;
                }),
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(Icons.search),
                  hintText: 'Număr, parte, instanță…',
                  filled: true,
                  fillColor: AppColors.surfaceVariant,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              if (total > _peP) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      '${deLa + 1}–$panaLa din $total',
                      style: TextStyle(color: AppColors.onSurfaceVariant),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Pagina dinainte',
                      onPressed: _pagina == 0 ? null : () => setState(() => _pagina--),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Text('${_pagina + 1} / $pagini'),
                    IconButton(
                      tooltip: 'Pagina următoare',
                      onPressed: _pagina >= pagini - 1 ? null : () => setState(() => _pagina++),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
              ],
              if (_fila == _Fila.propuse && propuse.length > 1) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.inventory_2_outlined),
                  label: Text('Clasează toate (${propuse.length})'),
                  onPressed: () => _claseaza([for (final p in propuse) p.numar]),
                ),
              ],
              if (total > 0) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: Text(total == 1 ? 'Fișa PDF' : 'Fișe PDF ($total)'),
                  onPressed: () => descarcaFise(context, switch (_fila) {
                    _Fila.propuse => [for (final p in propuse) p.ultima.dosar],
                    _Fila.asteapta => [for (final p in asteapta) p.ultima.dosar],
                    _Fila.clasate => [for (final c in clasate) c.$3.last.dosar],
                  }),
                ),
              ],
              const SizedBox(height: 4),
              if (carduri.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Text(
                    switch (_fila) {
                      _Fila.propuse => 'Nicio propunere de clasare.',
                      _Fila.asteapta => 'Niciun dosar în termenul căii de atac.',
                      _Fila.clasate => 'Niciun dosar clasat.',
                    },
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.onSurfaceVariant),
                  ),
                ),
              ...carduri,
              if (_fila != _Fila.clasate) ...[
                const SizedBox(height: 12),
                Text(
                  'Estimare: redactare ~$zileRedactare zile, comunicare ~$zileComunicare, '
                  'apoi termenul scris în soluție (altfel $zileCaleAtacImplicit de zile). '
                  'Verifică înainte de clasare.',
                  style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

enum _Pastila { verde, galben, gri }

class _Card extends StatelessWidget {
  final List<DosarSalvat> etape;
  final String pastila;
  final _Pastila tip;
  final String? jos;
  final Sedinta? hotarare;
  final String? buton;
  final VoidCallback? onButon;
  final VoidCallback onTap;
  const _Card({
    required this.etape,
    required this.pastila,
    required this.tip,
    required this.onTap,
    this.jos,
    this.hotarare,
    this.buton,
    this.onButon,
  });

  @override
  Widget build(BuildContext context) {
    final d = etape.last.dosar;
    final parti = [
      for (final p in d.parti)
        if (p.nume.trim().isNotEmpty) numeFrumos(p.nume),
    ];
    final (fundal, culoare) = switch (tip) {
      _Pastila.verde => (AppColors.successContainer, AppColors.success),
      _Pastila.galben => (AppColors.accentContainer, AppColors.accent),
      _Pastila.gri => (AppColors.surfaceVariant, AppColors.onSurfaceVariant),
    };
    final z = hotarare?.dataPronuntare ?? hotarare?.data;
    return Card(
      margin: const EdgeInsets.only(top: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      d.numar,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: fundal,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        pastila,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: culoare,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                parti.isEmpty
                    ? d.obiect
                    : parti.length == 1
                    ? parti.first
                    : '${parti[0]} c. ${parti[1]}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13.5),
              ),
              const SizedBox(height: 3),
              Text(
                [
                  d.instanta,
                  [for (final e in etape) numeEtapa(e.dosar)].join(' → '),
                  if (z != null) formateazaData(z),
                ].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, color: AppColors.onSurfaceVariant),
              ),
              if (jos != null && jos!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  jos!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: AppColors.onSurfaceVariant),
                ),
              ],
              if (buton != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: OutlinedButton(onPressed: onButon, child: Text(buton!)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
