import 'package:flutter/material.dart';

import '../models/dosar_model.dart';
import '../services/biblioteca_service.dart';
import '../services/clasare_service.dart';
import '../services/client_service.dart';
import '../services/excel_service.dart' show ultimaHotarare;
import '../services/statistica_personalizata.dart' show etapePeNumar;
import '../widgets/fisa_dosar_actiune.dart';
import 'dosar_desktop.dart' show numeEtapa, numeFrumos;
import 'filtre_urmarite.dart';
import 'shell_desktop.dart';
import 'stil.dart';
import 'urmarite_desktop.dart' show BaraPagini;

enum _Fila { propuse, asteapta, clasate }

/// Clasarea dosarelor (macheta 23): aplicația propune, omul clasează.
class ClasareDesktop extends StatefulWidget {
  final DateTime? acum;
  const ClasareDesktop({super.key, this.acum});

  @override
  State<ClasareDesktop> createState() => _ClasareDesktopState();
}

class _ClasareDesktopState extends State<ClasareDesktop> {
  _Fila _fila = _Fila.propuse;
  final _bifate = <String>{};
  final _filtre = FiltreUrmarite();
  List<Criteriu> _criterii = const [];
  String _text = '';
  final _textCtrl = TextEditingController();
  final _scroll = ScrollController();
  int _pagina = 0;
  int _peP = 25;
  String _semn = '';

  /// Ordinea pe fiecare filă: criteriul și sensul (true = cele mai vechi / A→Z întâi).
  final Map<_Fila, (OrdineClasare, bool)> _ordine = {
    _Fila.propuse: (OrdineClasare.dataDosar, true),
    _Fila.asteapta: (OrdineClasare.definitiva, true),
    _Fila.clasate: (OrdineClasare.dataClasare, false),
  };

  /// Calculele grele (propunerile, criteriile) se refac doar când se schimbă
  /// dosarele sau clasarea, nu la fiecare bifă.
  List<PropunereClasare>? _propuneri;
  Map<String, List<DosarSalvat>> _peNumar = const {};
  List<DosarSalvat> _toate = const [];

  void _invalideaza() => _propuneri = null;

  @override
  void initState() {
    super.initState();
    BibliotecaService.instance.addListener(_invalideaza);
    ClasareService.instance.addListener(_invalideaza);
    ClientService.instance.addListener(_invalideaza);
    ClasareService.instance.incarca();
    ClientService.instance.incarca();
  }

  @override
  void dispose() {
    BibliotecaService.instance.removeListener(_invalideaza);
    ClasareService.instance.removeListener(_invalideaza);
    ClientService.instance.removeListener(_invalideaza);
    _textCtrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  static String _simplu(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[ăâ]'), 'a')
      .replaceAll('î', 'i')
      .replaceAll(RegExp('[șş]'), 's')
      .replaceAll(RegExp('[țţ]'), 't');

  /// Un dosar trece dacă măcar o etapă trece de filtre și de textul căutat.
  bool _trece(List<DosarSalvat> etape) {
    if (!etape.any((s) => _filtre.potriveste(s, _criterii))) return false;
    final t = _simplu(_text.trim());
    if (t.isEmpty) return true;
    return etape.any((s) {
      final d = s.dosar;
      return _simplu(
        '${d.numar} ${d.obiect} ${d.instanta} ${d.parti.map((p) => p.nume).join(' ')}',
      ).contains(t);
    });
  }

  Future<void> _claseaza(Iterable<String> numere) async {
    final l = numere.toList();
    if (l.isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);
    await ClasareService.instance.claseaza(l);
    setState(() => _bifate.removeAll(l));
    messenger.showSnackBar(
      SnackBar(
        content: Text(l.length == 1 ? 'Am clasat ${l.first}.' : 'Am clasat ${l.length} dosare.'),
        action: SnackBarAction(
          label: 'Anulează',
          onPressed: () => ClasareService.instance.readu(l),
        ),
      ),
    );
  }

  Future<void> _readu(String numar) async {
    final messenger = ScaffoldMessenger.of(context);
    await ClasareService.instance.readu([numar]);
    messenger.showSnackBar(SnackBar(content: Text('$numar e din nou la Urmărite.')));
  }

  @override
  Widget build(BuildContext context) {
    final nav = NavigareDesktop.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        BibliotecaService.instance,
        ClasareService.instance,
        ClientService.instance,
      ]),
      builder: (context, _) {
        final acum = widget.acum ?? DateTime.now();
        final clasare = ClasareService.instance;
        if (_propuneri == null) {
          _toate = BibliotecaService.instance.dosare;
          _criterii = criterii(
            [for (final s in _toate) ?anulDosarului(s.dosar)],
            ClientService.instance,
            acum: acum,
          );
          _peNumar = etapePeNumar(_toate);
          _propuneri = propuneriClasare(_toate, clasare.numere, acum);
        }
        final toate = _toate;
        _filtre.curata(_criterii, toate);
        final peNumar = _peNumar;
        final propuneri = _propuneri!;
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

        final semn = '$_fila|${_ordine[_fila]}|$_text|${_filtre.alese}|${_filtre.perioada}|${toate.length}';
        if (semn != _semn) {
          _semn = semn;
          _pagina = 0;
        }
        final pagini = (total / _peP).ceil().clamp(1, 1 << 20);
        if (_pagina >= pagini) _pagina = pagini - 1;
        final deLa = _pagina * _peP;
        final panaLa = (deLa + _peP).clamp(0, total);
        final dinFila = switch (_fila) {
          _Fila.propuse => [for (final p in propuse) p.numar],
          _Fila.asteapta => [for (final p in asteapta) p.numar],
          _Fila.clasate => [for (final c in clasate) c.$1],
        };
        _bifate.retainAll(dinFila);

        return SingleChildScrollView(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(32, 28, 32, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AntetPagina(
                'Clasare',
                actiuni: [
                  if (_bifate.isNotEmpty)
                    Buton(
                      'Fișe PDF (${_bifate.length})',
                      icon: Icons.download_outlined,
                      onPressed: () => descarcaFise(context, [
                        for (final n in dinFila)
                          if (_bifate.contains(n))
                            if (_peNumar[n] case final g?) g.last.dosar,
                      ]),
                    ),
                  if (_fila == _Fila.propuse)
                    Buton(
                      _bifate.isEmpty ? 'Clasează' : 'Clasează (${_bifate.length})',
                      icon: Icons.inventory_2_outlined,
                      principal: true,
                      onPressed: _bifate.isEmpty ? null : () => _claseaza({..._bifate}),
                    ),
                ],
              ),
              _File(
                aleasa: _fila,
                numar: numar,
                onAlege: (f) => setState(() => _fila = f),
                dreapta: _butonOrdine(),
              ),
              const SizedBox(height: 14),
              _baraFiltre(toate),
              const SizedBox(height: 14),
              if (total > 25) ...[
                BaraPagini(
                  pagina: _pagina,
                  pagini: pagini,
                  peP: _peP,
                  total: total,
                  laPagina: (p) {
                    setState(() => _pagina = p);
                    _scroll.jumpTo(0);
                  },
                  laPeP: (n) => setState(() {
                    _peP = n;
                    _pagina = 0;
                  }),
                ),
                const SizedBox(height: 14),
              ],
              Panou(
                child: switch (_fila) {
                  _Fila.propuse => _tabelPropuse(propuse.sublist(deLa, panaLa), propuse, nav),
                  _Fila.asteapta => _tabelAsteapta(asteapta.sublist(deLa, panaLa), dinFila, nav),
                  _Fila.clasate => _tabelClasate(clasate.sublist(deLa, panaLa), dinFila, nav),
                },
              ),
              if (_fila != _Fila.clasate) ...[
                const SizedBox(height: 12),
                Text(
                  'Estimare: hotărârea se redactează în ~$zileRedactare de zile și se comunică în '
                  '~$zileComunicare, apoi curge termenul scris în soluție (dacă nu e scris, '
                  '$zileCaleAtacImplicit de zile). Verifică înainte de clasare.',
                  style: stilMic,
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _baraFiltre(List<DosarSalvat> toate) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Expanded(
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in _criterii)
              ButonCriteriu(
                criteriu: c,
                filtre: _filtre,
                dosare: toate,
                cuPerioada: c.titlu == 'Data dosarului',
                laSchimbare: () => setState(() {}),
              ),
            if (!_filtre.gol)
              TextButton(
                onPressed: () => setState(_filtre.sterge),
                child: const Text('Șterge filtrele'),
              ),
          ],
        ),
      ),
      const SizedBox(width: 12),
      SizedBox(
        width: 220,
        child: TextField(
          controller: _textCtrl,
          onChanged: (v) => setState(() => _text = v),
          style: const TextStyle(fontSize: 14),
          decoration: InputDecoration(
            hintText: 'Număr, parte, obiect…',
            hintStyle: TextStyle(color: D.gri, fontSize: 13.5),
            prefixIcon: const Icon(Icons.search, size: 18),
            isDense: true,
            filled: true,
            fillColor: D.panou,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: BorderSide(color: D.linie),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(9),
              borderSide: BorderSide(color: D.linie),
            ),
          ),
        ),
      ),
    ],
  );

  Widget _butonOrdine() {
    final (o, cresc) = _ordine[_fila]!;
    final text = ordineDupaText(o);
    final chenar = BoxDecoration(
      color: D.panou,
      borderRadius: BorderRadius.circular(9),
      border: Border.all(color: D.linie),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PopupMenuButton<OrdineClasare>(
          tooltip: 'Ordonează',
          initialValue: o,
          position: PopupMenuPosition.under,
          onSelected: (n) => setState(
            () => _ordine[_fila] = (n, n == OrdineClasare.dataClasare ? false : true),
          ),
          itemBuilder: (_) => [
            for (final n in ordiniClasare(clasate: _fila == _Fila.clasate))
              PopupMenuItem(value: n, child: Text(numeOrdineClasare[n]!)),
          ],
          child: Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: chenar,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.sort, size: 17, color: D.textSecundar),
                const SizedBox(width: 6),
                Text(
                  numeOrdineClasare[o]!,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: D.textMediu,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(Icons.arrow_drop_down, size: 20, color: D.textSecundar),
              ],
            ),
          ),
        ),
        const SizedBox(width: 6),
        Tooltip(
          message: 'Inversează ordinea',
          child: InkWell(
            borderRadius: BorderRadius.circular(9),
            onTap: () => setState(() => _ordine[_fila] = (o, !cresc)),
            child: Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: chenar,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    cresc ? Icons.arrow_upward : Icons.arrow_downward,
                    size: 16,
                    color: D.textSecundar,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    text
                        ? (cresc ? 'A → Z' : 'Z → A')
                        : (cresc ? 'Cele mai vechi' : 'Cele mai noi'),
                    style: TextStyle(fontSize: 13.5, color: D.textMediu),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Două rânduri, fiecare pe o singură linie (rândurile tabelului rămân aliniate).
  static Widget _doua(String sus, String jos, {TextStyle? stilSus}) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        sus,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: stilSus ?? TextStyle(fontSize: 14, color: D.text),
      ),
      if (jos.isNotEmpty) ...[
        const SizedBox(height: 2),
        Text(jos, style: stilMic, maxLines: 1, overflow: TextOverflow.ellipsis),
      ],
    ],
  );

  static Widget _dosar(List<DosarSalvat> etape) => _doua(
    etape.first.dosar.numar,
    [for (final e in etape) numeEtapa(e.dosar)].join(' → '),
    stilSus: TextStyle(fontWeight: FontWeight.w700, color: D.navy, fontSize: 14),
  );

  static Widget _parti(Dosar d) {
    final p = [for (final x in d.parti) if (x.nume.trim().isNotEmpty) numeFrumos(x.nume)];
    return _doua(
      p.isEmpty ? '—' : p.first,
      p.length < 2 ? '' : 'c. ${p[1]}${p.length > 2 ? ' +${p.length - 2}' : ''}',
    );
  }

  static Widget _etapa(Dosar d, Sedinta? h) {
    final z = h?.dataPronuntare ?? h?.data;
    return _doua(
      d.instanta,
      [numeEtapa(d), if (z != null) dataScurta(z)].join(' · '),
    );
  }

  static Widget _deCe(PropunereClasare p, TipEticheta tip) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Eticheta(p.titlu, tip: tip),
      const SizedBox(height: 4),
      Text(p.detaliu, style: stilMic, maxLines: 1, overflow: TextOverflow.ellipsis),
    ],
  );

  Widget _bifaToate(List<String> toate) {
    final toateBifate = toate.isNotEmpty && toate.every(_bifate.contains);
    return Checkbox(
      value: toateBifate,
      visualDensity: VisualDensity.compact,
      onChanged: toate.isEmpty
          ? null
          : (_) => setState(() => toateBifate ? _bifate.clear() : _bifate.addAll(toate)),
    );
  }

  Widget _bifa(String numar) => Checkbox(
    value: _bifate.contains(numar),
    visualDensity: VisualDensity.compact,
    onChanged: (_) =>
        setState(() => _bifate.contains(numar) ? _bifate.remove(numar) : _bifate.add(numar)),
  );

  Widget _tabelPropuse(
    List<PropunereClasare> pagina,
    List<PropunereClasare> toate,
    NavigareDesktop nav,
  ) {
    final toateBifate = toate.isNotEmpty && toate.every((p) => _bifate.contains(p.numar));
    return Tabel(
      coloane: const ['', 'Dosar', 'Părți', 'Ultima etapă', 'De ce', ''],
      flex: const [3, 16, 22, 20, 24, 11],
      antet: [
        Checkbox(
          value: toateBifate,
          visualDensity: VisualDensity.compact,
          onChanged: toate.isEmpty
              ? null
              : (_) => setState(() {
                  if (toateBifate) {
                    _bifate.clear();
                  } else {
                    _bifate.addAll(toate.map((p) => p.numar));
                  }
                }),
        ),
      ],
      gol: const PanouGol(
        icon: Icons.inventory_2_outlined,
        titlu: 'Nicio propunere de clasare',
        text: 'Aici apar dosarele cu hotărâre definitivă sau la care a expirat termenul pentru calea de atac.',
      ),
      onRand: (i) => nav.deschideDosar(pagina[i].ultima.dosar),
      randuri: [
        for (final p in pagina)
          [
            Checkbox(
              value: _bifate.contains(p.numar),
              visualDensity: VisualDensity.compact,
              onChanged: (_) => setState(
                () => _bifate.contains(p.numar) ? _bifate.remove(p.numar) : _bifate.add(p.numar),
              ),
            ),
            _dosar(p.etape),
            _parti(p.ultima.dosar),
            _etapa(p.ultima.dosar, p.hotarare),
            _deCe(p, TipEticheta.verde),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton(
                onPressed: () => _claseaza([p.numar]),
                child: const Text('Clasează'),
              ),
            ),
          ],
      ],
    );
  }

  Widget _tabelAsteapta(
    List<PropunereClasare> pagina,
    List<String> toate,
    NavigareDesktop nav,
  ) => Tabel(
    coloane: const ['', 'Dosar', 'Părți', 'Ultima etapă', 'Rămâne definitivă'],
    flex: const [3, 18, 26, 24, 30],
    antet: [_bifaToate(toate)],
    gol: const PanouGol(
      icon: Icons.hourglass_empty,
      titlu: 'Niciun dosar în termenul căii de atac',
      text: 'Aici apar dosarele cu hotărâre care încă poate fi atacată.',
    ),
    onRand: (i) => nav.deschideDosar(pagina[i].ultima.dosar),
    randuri: [
      for (final p in pagina)
        [
          _bifa(p.numar),
          _dosar(p.etape),
          _parti(p.ultima.dosar),
          _etapa(p.ultima.dosar, p.hotarare),
          _deCe(p, TipEticheta.galben),
        ],
    ],
  );

  Widget _tabelClasate(
    List<(String, DateTime, List<DosarSalvat>)> pagina,
    List<String> toate,
    NavigareDesktop nav,
  ) => Tabel(
    coloane: const ['', 'Dosar', 'Părți', 'Ultima etapă', 'Clasat', ''],
    flex: const [3, 18, 26, 24, 14, 16],
    antet: [_bifaToate(toate)],
    gol: const PanouGol(
      icon: Icons.inventory_2_outlined,
      titlu: 'Niciun dosar clasat',
      text: 'Dosarele clasate nu mai apar la Urmărite și nu se mai verifică pe portal.',
    ),
    onRand: (i) => nav.deschideDosar(pagina[i].$3.last.dosar),
    randuri: [
      for (final (numar, la, etape) in pagina)
        [
          _bifa(numar),
          _dosar(etape),
          _parti(etape.last.dosar),
          _etapa(etape.last.dosar, null),
          Eticheta(dataScurta(la), tip: TipEticheta.gri),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton(
              onPressed: () => _readu(numar),
              child: const Text('Readu la urmărite'),
            ),
          ),
        ],
    ],
  );
}

class _File extends StatelessWidget {
  final _Fila aleasa;
  final Map<_Fila, int> numar;
  final ValueChanged<_Fila> onAlege;
  final Widget? dreapta;
  const _File({
    required this.aleasa,
    required this.numar,
    required this.onAlege,
    this.dreapta,
  });

  static const _nume = {
    _Fila.propuse: 'Propuse pentru clasare',
    _Fila.asteapta: 'Așteaptă să rămână definitive',
    _Fila.clasate: 'Clasate',
  };

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(border: Border(bottom: BorderSide(color: D.linie))),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final f in _Fila.values)
          Padding(
            padding: const EdgeInsets.only(right: 26),
            child: InkWell(
              onTap: () => onAlege(f),
              child: Container(
                padding: const EdgeInsets.only(bottom: 10, top: 4),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: f == aleasa ? D.navy : Colors.transparent,
                      width: 2.5,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Text(
                      _nume[f]!,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: f == aleasa ? D.navy : D.textSecundar,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                      decoration: BoxDecoration(
                        color: f == aleasa ? D.navy : D.hover,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${numar[f]}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: f == aleasa ? Colors.white : D.textMediu,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        const Spacer(),
        if (dreapta != null)
          Padding(padding: const EdgeInsets.only(bottom: 8), child: dreapta),
      ],
    ),
  );
}
