import 'package:flutter/material.dart';

import '../models/dosar_model.dart';
import '../screens/sincronizare_calendar_screen.dart';
import '../services/biblioteca_service.dart';
import '../services/client_service.dart';
import '../services/culori_service.dart';
import '../widgets/parcurs_dosar.dart';
import '../widgets/partile_mele.dart';
import 'date_desktop.dart';
import 'dosar_desktop.dart' show EtapaRand;
import 'filtre_urmarite.dart';
import 'shell_desktop.dart';
import 'stil.dart';

enum _Filtru { toate, termen7, necitite, faraTermen }

enum _Ordine { termen, numar, adaugat }

/// Dosarele urmărite pe calculator (macheta 5-urmarite): tabel cu filtre
/// rapide, căutare în listă și ordonare.
class UrmariteDesktop extends StatefulWidget {
  final DateTime? acum;
  const UrmariteDesktop({super.key, this.acum});

  @override
  State<UrmariteDesktop> createState() => _UrmariteDesktopState();
}

class _UrmariteDesktopState extends State<UrmariteDesktop> {
  _Filtru _filtru = _Filtru.toate;
  _Ordine _ordine = _Ordine.termen;
  String _text = '';
  final _filtre = FiltreUrmarite();
  final _textCtrl = TextEditingController();
  List<Criteriu> _criterii = const [];
  final _scroll = ScrollController();

  /// Paginile tabelului: cu sute de dosare, desenăm doar o pagină.
  int _pagina = 0;
  int _peP = 25;
  String _semn = '';

  /// Următorul termen al fiecărui dosar, calculat o dată pe desenare.
  Map<DosarSalvat, Sedinta?> _urm = const {};

  @override
  void initState() {
    super.initState();
    ClientService.instance.incarca();
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  static const _numeOrdine = {
    _Ordine.termen: 'După următorul termen',
    _Ordine.numar: 'După număr',
    _Ordine.adaugat: 'Adăugate recent',
  };

  static String _simplu(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[ăâ]'), 'a')
      .replaceAll('î', 'i')
      .replaceAll(RegExp('[șş]'), 's')
      .replaceAll(RegExp('[țţ]'), 't');

  bool _trece(DosarSalvat s, DateTime acum) {
    final urm = _urm.containsKey(s) ? _urm[s] : urmatorulTermen(s.dosar, acum);
    final ok = switch (_filtru) {
      _Filtru.toate => true,
      _Filtru.termen7 => urm != null && urm.data!.difference(acum).inDays < 7,
      _Filtru.necitite => s.necitite > 0,
      _Filtru.faraTermen => urm == null,
    };
    if (!ok) return false;
    if (!_filtre.potriveste(s, _criterii)) return false;
    final t = _simplu(_text.trim());
    if (t.isEmpty) return true;
    final d = s.dosar;
    return _simplu('${d.numar} ${d.obiect} ${d.instanta} ${d.parti.map((p) => p.nume).join(' ')}')
        .contains(t);
  }

  int _compara(DosarSalvat a, DosarSalvat b, DateTime acum) => switch (_ordine) {
    _Ordine.termen => () {
      final x = _urm[a]?.data, y = _urm[b]?.data;
      if (x == null && y == null) return 0;
      if (x == null) return 1;
      if (y == null) return -1;
      return x.compareTo(y);
    }(),
    _Ordine.numar => a.dosar.numar.compareTo(b.dosar.numar),
    _Ordine.adaugat => b.adaugatLa.compareTo(a.adaugatLa),
  };

  Future<void> _nuMaiUrmariGrup(List<DosarSalvat> g) async {
    final messenger = ScaffoldMessenger.of(context);
    for (final s in g) {
      await BibliotecaService.instance.sterge(s.dosar.cheie);
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text('Nu mai urmărești ${g.first.dosar.numar}.'),
        action: SnackBarAction(
          label: 'Anulează',
          onPressed: () => BibliotecaService.instance.restaureaza(g),
        ),
      ),
    );
  }

  static List<DosarSalvat> _ordoneazaEtape(List<DosarSalvat> g) {
    if (g.length == 1) return g;
    final ordine = ParcursDosar.ordoneaza([for (final s in g) s.dosar]);
    return [for (final d in ordine) g.firstWhere((s) => identical(s.dosar, d))];
  }

  static Widget _eticheta(String t) => SizedBox(
    width: 64,
    child: Text(
      t,
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        letterSpacing: .5,
        color: D.textSecundar,
      ),
    ),
  );

  Widget _baraFiltre(
    List<DosarSalvat> toate,
    Map<_Filtru, int> numar,
    int afisate,
    int total,
  ) {
    final active = <(String, VoidCallback)>[
      for (final c in _criterii)
        for (final k in _filtre.din(c))
          ('${c.scurt}: ${c.eticheta(k)}', () => _filtre.din(c).remove(k)),
      if (_filtre.perioada case final p?)
        ('Perioada: ${textPerioada(p)}', () => _filtre.perioada = null),
    ];
    final cuText = _text.trim().isNotEmpty;
    return Panou(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _eticheta('ARATĂ'),
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final f in _Filtru.values)
                      _Chip(
                        switch (f) {
                          _Filtru.toate => 'Toate',
                          _Filtru.termen7 => 'Termen în 7 zile',
                          _Filtru.necitite => 'Cu noutăți',
                          _Filtru.faraTermen => 'Fără termen viitor',
                        },
                        numar[f]!,
                        ales: _filtru == f,
                        onTap: () => setState(() => _filtru = f),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 180,
                child: TextField(
                  controller: _textCtrl,
                  onChanged: (v) => setState(() => _text = v),
                  style: const TextStyle(fontSize: 14),
                  decoration: InputDecoration(
                    hintText: 'Număr, parte, obiect…',
                    hintStyle: TextStyle(color: D.gri, fontSize: 13.5),
                    prefixIcon: const Icon(Icons.search, size: 18),
                    suffixIcon: cuText
                        ? IconButton(
                            tooltip: 'Șterge textul',
                            icon: const Icon(Icons.close, size: 16),
                            onPressed: () => setState(() {
                              _textCtrl.clear();
                              _text = '';
                            }),
                          )
                        : null,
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
              const SizedBox(width: 10),
              PopupMenuButton<_Ordine>(
                tooltip: 'Ordonează',
                initialValue: _ordine,
                position: PopupMenuPosition.under,
                onSelected: (o) => setState(() => _ordine = o),
                itemBuilder: (_) => [
                  for (final o in _Ordine.values)
                    PopupMenuItem(value: o, child: Text(_numeOrdine[o]!)),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: D.panou,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: D.linie),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.sort, size: 17, color: D.textSecundar),
                      const SizedBox(width: 6),
                      Text(
                        _numeOrdine[_ordine]!,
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
            ],
          ),
          Divider(height: 24, color: D.linieFina),
          Row(
            children: [
              _eticheta('FILTRE'),
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final c in _criterii)
                      ButonCriteriu(
                        criteriu: c,
                        filtre: _filtre,
                        dosare: toate,
                        cuPerioada: c.titlu == 'Data dosarului',
                        laSchimbare: () => setState(() {}),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (active.isNotEmpty || cuText) ...[
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(padding: const EdgeInsets.only(top: 6), child: _eticheta('ACTIVE')),
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (final (t, scoate) in active)
                        InputChip(
                          label: Text(t, style: TextStyle(fontSize: 13, color: D.text)),
                          backgroundColor: D.hover,
                          side: BorderSide(color: D.linie),
                          visualDensity: VisualDensity.compact,
                          deleteIcon: const Icon(Icons.close, size: 15),
                          onDeleted: () => setState(scoate),
                        ),
                      TextButton(
                        onPressed: () => setState(() {
                          _filtre.sterge();
                          _textCtrl.clear();
                          _text = '';
                        }),
                        child: const Text('Șterge filtrele'),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 8, left: 12),
                  child: Text(
                    'Afișez $afisate din $total dosare',
                    style: TextStyle(fontSize: 13.5, color: D.textSecundar),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nav = NavigareDesktop.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        BibliotecaService.instance,
        CuloriDosareService.instance,
        ClientService.instance,
      ]),
      builder: (context, _) {
        final acum = widget.acum ?? DateTime.now();
        final toate = BibliotecaService.instance.urmarite;
        _urm = {for (final s in toate) s: urmatorulTermen(s.dosar, acum)};
        _criterii = criterii(
          [for (final s in toate) ?anulDosarului(s.dosar)],
          ClientService.instance,
          acum: acum,
        );
        _filtre.curata(_criterii, toate);
        final numar = {
          for (final f in _Filtru.values)
            f: () {
              final vechi = _filtru;
              _filtru = f;
              // Numărat pe număr de dosar: fondul și apelul sunt un singur dosar.
              final n = {
                for (final s in toate)
                  if (_trece(s, acum)) s.dosar.numar,
              }.length;
              _filtru = vechi;
              return n;
            }(),
        };
        final filtrate = toate.where((s) => _trece(s, acum)).toList()
          ..sort((a, b) => _compara(a, b, acum));
        // Fondul și căile de atac (același număr) sunt un singur dosar, cu etape.
        final peNumar = <String, List<DosarSalvat>>{};
        for (final s in toate) {
          (peNumar[s.dosar.numar] ??= []).add(s);
        }
        final vazute = <String>{};
        final dosare = <List<DosarSalvat>>[
          for (final s in filtrate)
            if (vazute.add(s.dosar.numar)) _ordoneazaEtape(peNumar[s.dosar.numar]!),
        ];

        // Alt filtru, altă ordine sau alt text: înapoi la prima pagină.
        final semn =
            '$_filtru|$_ordine|$_text|${_filtre.alese}|${_filtre.perioada}|${toate.length}';
        if (semn != _semn) {
          _semn = semn;
          _pagina = 0;
        }
        final pagini = (dosare.length / _peP).ceil().clamp(1, 1 << 20);
        if (_pagina >= pagini) _pagina = pagini - 1;
        final deLa = _pagina * _peP;
        final peAceasta = dosare.sublist(deLa, (deLa + _peP).clamp(0, dosare.length));
        final proaspete = [
          for (final g in peAceasta)
            () {
              (Modificare, Prospetime)? best;
              for (final s in g) {
                final p = schimbareProaspata(s, acum);
                if (p == null) continue;
                if (best == null ||
                    (p.$2 == Prospetime.azi && best.$2 != Prospetime.azi) ||
                    (p.$2 == best.$2 && p.$1.detectataLa.isAfter(best.$1.detectataLa))) {
                  best = p;
                }
              }
              return best;
            }(),
        ];

        return SingleChildScrollView(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(32, 28, 32, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AntetPagina(
                'Dosare urmărite',
                sub: toate.isEmpty
                    ? 'Nu urmărești încă niciun dosar.'
                    : '${peNumar.length} ${peNumar.length == 1 ? 'dosar' : 'dosare'} · verificate automat pe portaluri',
                actiuni: [
                  Buton(
                    switch (dosareFaraParteaMea(toate, ClientService.instance).length) {
                      0 => 'Părțile mele',
                      final n => 'Părțile mele ($n)',
                    },
                    icon: Icons.star_outline_rounded,
                    onPressed: () => deschidePartileMele(context),
                  ),
                  Buton(
                    'Google Calendar',
                    icon: Icons.event_repeat,
                    onPressed: () => Navigator.of(
                      context,
                    ).push(MaterialPageRoute(builder: (_) => const SincronizareCalendarScreen())),
                  ),
                  Buton(
                    'Export Excel',
                    icon: Icons.download_outlined,
                    onPressed: () => nav.mergiLa(Sectiune.excel),
                  ),
                  Buton(
                    'Adaugă dosar',
                    icon: Icons.add,
                    principal: true,
                    onPressed: () => nav.mergiLa(Sectiune.cautare),
                  ),
                ],
              ),
              const BandaPartileMele(margine: EdgeInsets.only(bottom: 14)),
              _baraFiltre(toate, numar, dosare.length, peNumar.length),
              const SizedBox(height: 14),
              if (dosare.length > 25) ...[
                BaraPagini(
                  pagina: _pagina,
                  pagini: pagini,
                  peP: _peP,
                  total: dosare.length,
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
                child: Tabel(
                  coloane: const ['Dosar', 'Părți', 'Instanța', 'Stadiu', 'Următorul termen', ''],
                  flex: const [25, 25, 22, 12, 16, 6],
                  gol: PanouGol(
                    icon: Icons.folder_open_outlined,
                    titlu: toate.isEmpty
                        ? 'Niciun dosar urmărit'
                        : 'Niciun dosar pentru acest filtru',
                    text: toate.isEmpty
                        ? 'Caută un dosar și apasă „Urmărește”. Îl verificăm automat pe portaluri.'
                        : 'Debifează din filtre sau șterge textul căutat.',
                    actiune: toate.isEmpty
                        ? Buton(
                            'Caută dosar',
                            icon: Icons.search,
                            principal: true,
                            onPressed: () => nav.mergiLa(Sectiune.cautare),
                          )
                        : null,
                  ),
                  onRand: (i) => nav.deschideDosar(peAceasta[i].last.dosar),
                  proaspat: (i) => switch (proaspete[i]?.$2) {
                    Prospetime.azi => true,
                    Prospetime.recent => false,
                    null => null,
                  },
                  randuri: [
                    for (final (i, g) in peAceasta.indexed)
                      () {
                        final s = g.last;
                        final d = s.dosar;
                        final pr = proaspete[i];
                        final (p1, p2) = partiDouaRanduri(d);
                        Sedinta? urm;
                        for (final e in g) {
                          final u = _urm[e];
                          if (u != null && (urm == null || u.data!.isBefore(urm.data!))) urm = u;
                        }
                        final necitite = g.fold<int>(0, (a, e) => a + e.necitite);
                        return <Widget>[
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              DouaRanduri(
                                Row(
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      margin: const EdgeInsets.only(right: 8),
                                      decoration: BoxDecoration(
                                        color: CuloriDosareService.instance.culoare(d),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    Flexible(
                                      child: Text(
                                        d.numar,
                                        style: stilNumar,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (necitite > 0) ...[
                                      const SizedBox(width: 8),
                                      Eticheta(
                                        '$necitite nou${necitite == 1 ? '' : 'e'}',
                                        tip: TipEticheta.verde,
                                      ),
                                    ],

                                  ],
                                ),
                                d.obiect,
                              ),
                              if (pr != null) ...[
                                const SizedBox(height: 6),
                                Tooltip(
                                  message: pr.$1.text,
                                  child: PastilaProaspata(
                                    etichetaProaspata(pr.$1, acum),
                                    azi: pr.$2 == Prospetime.azi,
                                  ),
                                ),
                              ],
                              if (g.every((e) => e.scosDePePortal != null)) ...[
                                const SizedBox(height: 6),
                                const Eticheta('Scos de pe portal', tip: TipEticheta.gri),
                              ],
                            ],
                          ),
                          DouaRanduri(textRand(p1), p2),
                          if (g.length == 1)
                            DouaRanduri(textRand(d.instanta), d.sectie)
                          else
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (final (j, e) in g.indexed) ...[
                                  if (j > 0) const SizedBox(height: 5),
                                  EtapaRand(e.dosar, acum: acum),
                                ],
                              ],
                            ),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: etichetaStadiu(d.stadiuProcesual),
                          ),
                          DouaRanduri(
                            textRand(
                              urm == null ? '—' : ziScurta(urm.data!, acum: acum),
                              ingrosat: urm != null,
                            ),
                            urm?.ora.isNotEmpty == true ? 'ora ${urm!.ora}' : null,
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: IconButton(
                              tooltip: 'Nu mai urmări',
                              icon: Icon(
                                Icons.bookmark_remove_outlined,
                                size: 20,
                                color: D.textSecundar,
                              ),
                              onPressed: () => _nuMaiUrmariGrup(g),
                            ),
                          ),
                        ];
                      }(),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Numerele paginilor de afișat: prima, ultima și vecinele paginii curente,
/// cu null în locul golurilor („1 … 4 5 6 … 8”). Paginile încep de la 0.
List<int?> numerePagini(int pagina, int pagini) {
  if (pagini <= 7) return [for (var i = 0; i < pagini; i++) i];
  final r = <int?>[];
  for (var i = 0; i < pagini; i++) {
    final aproape =
        (i - pagina).abs() <= 1 ||
        i == 0 ||
        i == pagini - 1 ||
        (pagina <= 2 && i <= 4) ||
        (pagina >= pagini - 3 && i >= pagini - 5);
    if (aproape) {
      r.add(i);
    } else if (r.isNotEmpty && r.last != null) {
      r.add(null);
    }
  }
  return r;
}

/// Bara de sub tabel: „Afișez 1–50 din 390”, câte pe pagină și paginile.
class BaraPagini extends StatelessWidget {
  final int pagina, pagini, peP, total;
  final ValueChanged<int> laPagina;
  final ValueChanged<int> laPeP;
  const BaraPagini({
    super.key,
    required this.pagina,
    required this.pagini,
    required this.peP,
    required this.total,
    required this.laPagina,
    required this.laPeP,
  });

  @override
  Widget build(BuildContext context) {
    final de = pagina * peP + 1;
    final pana = ((pagina + 1) * peP).clamp(0, total);
    Widget buton(Widget copil, {VoidCallback? onTap, bool ales = false, String? tooltip}) {
      final b = Material(
        color: ales ? D.buton : D.panou,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: ales ? D.buton : D.linie),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: SizedBox(
            height: 36,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Center(
                widthFactor: 1,
                child: DefaultTextStyle.merge(
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: ales
                        ? Colors.white
                        : (onTap == null ? D.textSecundar.withValues(alpha: .5) : D.textMediu),
                  ),
                  child: IconTheme.merge(
                    data: IconThemeData(
                      size: 20,
                      color: onTap == null ? D.textSecundar.withValues(alpha: .5) : D.textMediu,
                    ),
                    child: copil,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      return Padding(
        padding: const EdgeInsets.only(left: 6),
        child: tooltip == null ? b : Tooltip(message: tooltip, child: b),
      );
    }

    return Row(
      children: [
        Text('Afișez $de–$pana din $total', style: stilSub),
        const SizedBox(width: 18),
        Text('Pe pagină:', style: stilMic),
        const SizedBox(width: 2),
        for (final n in const [25, 50, 100])
          buton(Text('$n'), ales: n == peP, onTap: n == peP ? null : () => laPeP(n)),
        const Spacer(),
        buton(
          const Icon(Icons.chevron_left),
          tooltip: 'Pagina dinainte',
          onTap: pagina == 0 ? null : () => laPagina(pagina - 1),
        ),
        for (final p in numerePagini(pagina, pagini))
          p == null
              ? Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Text('…', style: stilSub),
                )
              : buton(
                  Text('${p + 1}'),
                  ales: p == pagina,
                  onTap: p == pagina ? null : () => laPagina(p),
                ),
        buton(
          const Icon(Icons.chevron_right),
          tooltip: 'Pagina următoare',
          onTap: pagina >= pagini - 1 ? null : () => laPagina(pagina + 1),
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  final String text;
  final int numar;
  final bool ales;
  final VoidCallback onTap;
  const _Chip(this.text, this.numar, {required this.ales, required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(20),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: ales ? D.buton : D.panou,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ales ? D.buton : D.linie),
      ),
      child: Text(
        '$text  $numar',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: ales ? Colors.white : D.textMediu,
        ),
      ),
    ),
  );
}
