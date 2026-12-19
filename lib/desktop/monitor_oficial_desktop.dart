import 'package:flutter/material.dart';

import '../screens/monitor_oficial_screen.dart'
    show DomeniuPropriuScreen, deschideActPublicat, descriereDomeniu;
import '../services/legislatie_service.dart' show etichetaTip, fataDiacritice;
import '../services/monitor_oficial_service.dart';
import '../services/sursa_legislatie_mo.dart';
import 'stil.dart';

/// Felul actului, pentru culori, numărători și pătrățelul din rând.
enum FelAct {
  legi('Legi'),
  ordonante('Ordonanțe'),
  hotarari('Hotărâri'),
  ordine('Ordine'),
  decrete('Decrete'),
  decizii('Decizii'),
  altele('Altele');

  final String eticheta;
  const FelAct(this.eticheta);

  /// Culorile categoriale validate (pe alb); [pePanouInchis] pe banda albastră.
  Color get culoare => switch (this) {
    legi => const Color(0xFF257DE0),
    ordonante => const Color(0xFFF47230),
    hotarari => const Color(0xFF00B894),
    ordine => const Color(0xFFF2A600),
    decrete => const Color(0xFFEE7FAC),
    decizii => const Color(0xFF008A17),
    altele => const Color(0xFF94A3B8),
  };

  Color get pePanouInchis => switch (this) {
    legi => const Color(0xFF338CED),
    ordonante => const Color(0xFFE76624),
    hotarari => const Color(0xFF00A888),
    ordine => const Color(0xFFD28E05),
    decrete => const Color(0xFFE24D8B),
    decizii => const Color(0xFF0AAC23),
    altele => const Color(0xFFCBD5E1),
  };
}

String _tipCurat(String tip) => fataDiacritice(tip).toUpperCase().trim();

FelAct felAct(String tip) {
  final t = _tipCurat(tip);
  if (t == 'LEGE') return FelAct.legi;
  if (t.startsWith('ORDONANTA')) return FelAct.ordonante;
  if (t.startsWith('HOTARARE')) return FelAct.hotarari;
  if (t == 'ORDIN') return FelAct.ordine;
  if (t == 'DECRET') return FelAct.decrete;
  if (t == 'DECIZIE') return FelAct.decizii;
  return FelAct.altele;
}

/// „L”, „OUG”, „HG”, „O”... în pătrățelul colorat.
String abreviereAct(ActPublicat a) {
  final t = _tipCurat(a.tip);
  if (t == 'LEGE') return 'L';
  if (t == 'ORDONANTA DE URGENTA') return 'OUG';
  if (t == 'ORDONANTA') return 'OG';
  if (t.startsWith('HOTARARE')) {
    return fataDiacritice(a.emitent).toLowerCase().contains('guvern') ? 'HG' : 'H';
  }
  if (t == 'ORDIN') return 'O';
  if (t == 'DECRET') return 'DC';
  if (t == 'DECIZIE') return 'D';
  final cuvinte = t.split(RegExp(r'\s+')).where((c) => c.isNotEmpty).toList();
  if (cuvinte.isEmpty) return '?';
  return cuvinte.take(2).map((c) => c[0]).join();
}

int _nrMonitor(String m) => int.tryParse(m.replaceAll(RegExp(r'\D'), '')) ?? 0;

/// „1028, 1029 și 1030”.
String listaNumere(Iterable<String> numere) {
  final l = numere.toList();
  if (l.length <= 1) return l.join();
  return '${l.sublist(0, l.length - 1).join(', ')} și ${l.last}';
}

const _zile = ['Luni', 'Marți', 'Miercuri', 'Joi', 'Vineri', 'Sâmbătă', 'Duminică'];
const _luni = [
  'Ianuarie',
  'Februarie',
  'Martie',
  'Aprilie',
  'Mai',
  'Iunie',
  'Iulie',
  'August',
  'Septembrie',
  'Octombrie',
  'Noiembrie',
  'Decembrie',
];

/// Felul instituției care a emis actul: nume scurt și culoare (pe fond
/// deschis și pe fond închis).
typedef FamilieEmitent = ({String nume, Color deschis, Color inchis});

const _familii = <FamilieEmitent>[
  (nume: 'Parlamentul', deschis: Color(0xFF6D3FD1), inchis: Color(0xFFC4A7FF)),
  (nume: 'Președintele', deschis: Color(0xFFC0264B), inchis: Color(0xFFFF8FA3)),
  (nume: 'Guvernul', deschis: Color(0xFF0B8A78), inchis: Color(0xFF4FD8C4)),
  (nume: 'Ministere', deschis: Color(0xFF1D5FD1), inchis: Color(0xFF7DB4FF)),
  (nume: 'Curtea Constituțională', deschis: Color(0xFF15803D), inchis: Color(0xFF6EE29A)),
  (nume: 'Instanțe', deschis: Color(0xFFB45309), inchis: Color(0xFFFFB86B)),
  (nume: 'BNR și ASF', deschis: Color(0xFF9A6D12), inchis: Color(0xFFF2CF7C)),
  (nume: 'Autorități și agenții', deschis: Color(0xFFC2410C), inchis: Color(0xFFFF9E7A)),
  (nume: 'Alții', deschis: Color(0xFF4B5563), inchis: Color(0xFFB4BCCB)),
];

FamilieEmitent familieEmitent(String emitent) {
  final e = fataDiacritice(emitent.toLowerCase());
  bool are(List<String> l) => l.any(e.contains);
  if (are(['parlament', 'camera deputatilor', 'senat'])) return _familii[0];
  if (are(['presedinte'])) return _familii[1];
  if (are(['guvern', 'prim-ministr', 'prim ministr'])) return _familii[2];
  if (are(['minister'])) return _familii[3];
  if (are(['curtea constitutional'])) return _familii[4];
  if (are(['inalta curte', 'curtea de apel', 'tribunal'])) return _familii[5];
  if (are(['banca nationala', 'supraveghere financiara'])) return _familii[6];
  if (are([
    'autoritat',
    'agenti',
    'oficiul',
    'casa nationala',
    'consiliul',
    'comisi',
    'institut',
  ])) {
    return _familii[7];
  }
  return _familii[8];
}

/// Culoarea emitentului, după felul instituției, ca să se vadă dintr-o privire
/// cine a dat actul.
Color culoareEmitent(String emitent, {bool? inchis}) {
  final f = familieEmitent(emitent);
  return (inchis ?? temaNoapte) ? f.inchis : f.deschis;
}

/// „Sesizare admisă”, „Excepție respinsă ca inadmisibilă”...
String etichetaRezultat(ActPublicat a) {
  final f = fataDiacritice(a.dispozitiv.toLowerCase());
  final (obiect, feminin) = f.contains('recursul in interesul legii')
      ? ('Recurs în interesul legii', false)
      : f.contains('sesizar')
      ? ('Sesizare', true)
      : f.contains('exceptia')
      ? ('Excepție', true)
      : f.contains('obiecti')
      ? ('Obiecție', true)
      : f.contains('contestati')
      ? ('Contestație', true)
      : ('', true);
  final admis = feminin ? 'admisă' : 'admis';
  final respins = feminin ? 'respinsă' : 'respins';
  final cum = switch (a.rezultat) {
    RezultatDecizie.admis => f.contains('admite in parte') ? '$admis în parte' : admis,
    RezultatDecizie.inadmisibil => '$respins ca ${feminin ? 'inadmisibilă' : 'inadmisibil'}',
    RezultatDecizie.respins when f.contains('neintemeiat') =>
      '$respins ca ${feminin ? 'neîntemeiată' : 'neîntemeiat'}',
    _ => respins,
  };
  if (obiect.isEmpty) return cum[0].toUpperCase() + cum.substring(1);
  return '$obiect $cum';
}

Color culoareRezultat(RezultatDecizie r) => switch (r) {
  RezultatDecizie.admis => D.verde,
  RezultatDecizie.respins => D.portocaliu,
  RezultatDecizie.inadmisibil => D.gri,
};

/// Rezultatul unei decizii CCR/ÎCCJ: verde plin la admitere, gri la
/// inadmisibil.
class PastilaRezultat extends StatelessWidget {
  final ActPublicat act;
  const PastilaRezultat(this.act, {super.key});

  @override
  Widget build(BuildContext context) {
    final r = act.rezultat!;
    final c = culoareRezultat(r);
    final admis = r == RezultatDecizie.admis;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: admis ? c : c.withValues(alpha: temaNoapte ? .16 : .10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: admis ? c : c.withValues(alpha: .45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            admis
                ? Icons.check_circle
                : r == RezultatDecizie.inadmisibil
                ? Icons.block
                : Icons.cancel_outlined,
            size: 13,
            color: admis ? (temaNoapte ? const Color(0xFF0E131D) : Colors.white) : c,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              etichetaRezultat(act),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: admis ? (temaNoapte ? const Color(0xFF0E131D) : Colors.white) : c,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Prima frază a dispozitivului, sub titlu, cu o bară în culoarea rezultatului.
class DispozitivDecizie extends StatelessWidget {
  final ActPublicat act;
  const DispozitivDecizie(this.act, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = act.rezultat == null ? D.gri : culoareRezultat(act.rezultat!);
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
      decoration: BoxDecoration(
        color: c.withValues(alpha: temaNoapte ? .08 : .05),
        border: Border(left: BorderSide(color: c, width: 3)),
        borderRadius: const BorderRadius.horizontal(right: Radius.circular(6)),
      ),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: 'Dispozitiv: ',
              style: TextStyle(fontWeight: FontWeight.w700, color: c),
            ),
            TextSpan(text: act.dispozitiv),
          ],
        ),
        style: TextStyle(fontSize: 13, height: 1.4, color: D.textMediu),
      ),
    );
  }
}

/// Emitentul ca pastilă colorată.
class PastilaEmitent extends StatelessWidget {
  final String emitent;
  const PastilaEmitent(this.emitent, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = culoareEmitent(emitent);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: temaNoapte ? .16 : .10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.withValues(alpha: .45)),
      ),
      child: Text(
        emitent,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c),
      ),
    );
  }
}

Color get _auriuMoale => temaNoapte ? const Color(0xFF33280F) : const Color(0xFFFBF2DC);
Color get _auriuText => temaNoapte ? const Color(0xFFF2CF7C) : const Color(0xFF9A6D12);
Color get _auriuRand => temaNoapte ? const Color(0xFF221D10) : const Color(0xFFFFFAF0);
Color get _auriuMargine => temaNoapte ? const Color(0xFF5A4718) : const Color(0xFFECDCB2);

/// Monitorul Oficial pe site (macheta 29b): ziua în bandă albastră, actele
/// pe domeniile tale ca fișe aurii, tabelul pe numere de Monitor, iar în
/// dreapta calendarul, domeniile și alertele.
class MonitorOficialDesktop extends StatefulWidget {
  final DateTime? acum;
  const MonitorOficialDesktop({super.key, this.acum});

  @override
  State<MonitorOficialDesktop> createState() => _MonitorOficialDesktopState();
}

class _MonitorOficialDesktopState extends State<MonitorOficialDesktop> {
  final _mo = MonitorOficialService.instance;
  final _cauta = TextEditingController();
  late DateTime _zi;
  late DateTime _luna;
  bool _doarMele = false;
  FelAct? _fel;
  String? _emitent;
  bool _totiEmitentii = false;
  bool _seIncarca = false;
  int? _aduse;
  String? _eroare;

  DateTime get _acum => widget.acum ?? DateTime.now();
  DateTime get _azi => DateTime(_acum.year, _acum.month, _acum.day);

  @override
  void initState() {
    super.initState();
    _zi = DateTime(_azi.year, _azi.month, _azi.day - 1);
    _luna = DateTime(_zi.year, _zi.month);
    _mo.sursa ??= SursaLegislatieMO();
    _mo.incarca().then((_) => _aduce());
  }

  @override
  void dispose() {
    _cauta.dispose();
    super.dispose();
  }

  bool _permisa(DateTime z) => !z.isAfter(_azi) && _azi.difference(z).inDays <= 13;

  Future<void> _aduce({bool fortat = false}) async {
    if (!mounted) return;
    setState(() {
      _seIncarca = true;
      _eroare = null;
      _aduse = null;
    });
    try {
      await _mo.aduce(
        _zi,
        acum: _acum,
        fortat: fortat,
        progres: (n) {
          if (mounted) setState(() => _aduse = n);
        },
      );
    } catch (e) {
      _eroare = e is MonitorOficialException
          ? e.mesaj
          : 'Nu am putut afla ce a apărut în Monitorul Oficial. Reîncearcă.';
    }
    if (mounted) setState(() => _seIncarca = false);
  }

  void _alege(DateTime z) {
    if (!_permisa(z)) return;
    setState(() {
      _zi = z;
      _luna = DateTime(z.year, z.month);
      _fel = null;
      _emitent = null;
    });
    _aduce();
  }

  Future<void> _alegeOra() async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _mo.ora, minute: _mo.minut),
      helpText: 'Ora raportului',
    );
    if (t == null) return;
    _mo
      ..ora = t.hour
      ..minut = t.minute;
    await _mo.salveaza();
  }

  Future<void> _editeaza([DomeniuInteres? d]) async {
    final rezultat = await Navigator.of(context).push<DomeniuInteres>(
      MaterialPageRoute(
        builder: (_) => DomeniuPropriuScreen(domeniu: d, acum: _acum),
      ),
    );
    if (rezultat != null) await _mo.salveazaPropriu(rezultat);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _mo,
    builder: (context, _) {
      final domenii = _mo.domeniiActive;
      final acte = _mo.acteDin(_zi);
      final gasite = acte == null ? const <ActGasit>[] : potriveste(acte, domenii);
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(32, 28, 32, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Banda(
              zi: _zi,
              azi: _azi,
              acte: acte,
              peDomenii: gasite.length,
              verificatLa: _mo.verificatLa(_zi),
              onInapoi: _permisa(_zi.subtract(const Duration(days: 1)))
                  ? () => _alege(DateTime(_zi.year, _zi.month, _zi.day - 1))
                  : null,
              onInainte: _permisa(DateTime(_zi.year, _zi.month, _zi.day + 1))
                  ? () => _alege(DateTime(_zi.year, _zi.month, _zi.day + 1))
                  : null,
              onAzi: _zi == _azi ? null : () => _alege(_azi),
            ),
            const SizedBox(height: 22),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _coloanaActe(acte, gasite, domenii)),
                const SizedBox(width: 22),
                SizedBox(
                  width: 300,
                  child: Column(
                    children: [
                      _Calendar(
                        luna: _luna,
                        zi: _zi,
                        azi: _azi,
                        permisa: _permisa,
                        cuDomenii: (z) {
                          final a = _mo.acteDin(z);
                          return a != null &&
                              domenii.isNotEmpty &&
                              potriveste(a, domenii).isNotEmpty;
                        },
                        onAlege: _alege,
                        onLuna: (l) => setState(() => _luna = l),
                      ),
                      const SizedBox(height: 16),
                      _Domenii(mo: _mo, gasite: gasite, onEditeaza: _editeaza),
                      const SizedBox(height: 16),
                      _Alerte(mo: _mo, onOra: _alegeOra),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );

  Widget _coloanaActe(
    List<ActPublicat>? acte,
    List<ActGasit> gasite,
    List<DomeniuInteres> domenii,
  ) {
    if (_seIncarca && acte == null) {
      final n = _aduse;
      return Panou(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
        child: Center(
          child: Column(
            children: [
              const SizedBox(width: 30, height: 30, child: CircularProgressIndicator()),
              const SizedBox(height: 18),
              Text(
                'Aduc actele de pe Portalul Legislativ…',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: D.text),
              ),
              const SizedBox(height: 6),
              Text(
                n == null || n == 0
                    ? 'Mă conectez la legislatie.just.ro'
                    : n == 1
                    ? '1 act adus până acum'
                    : '$n acte aduse până acum',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: D.navy),
              ),
              const SizedBox(height: 10),
              Text(
                'Prima deschidere a unei zile durează câteva secunde. Apoi ziua rămâne salvată.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: D.textSecundar),
              ),
            ],
          ),
        ),
      );
    }
    if (_eroare != null && acte == null) {
      return _gol(
        icon: Icons.cloud_off_outlined,
        titlu: 'Monitorul nu a răspuns',
        text: _eroare!,
        actiune: Buton('Reîncearcă', principal: true, onPressed: () => _aduce(fortat: true)),
      );
    }
    if (acte == null) {
      return _gol(
        icon: Icons.newspaper_outlined,
        titlu: 'Încă nimic',
        text: 'Încă nu știm ce a apărut în ziua aceasta.',
      );
    }
    if (acte.isEmpty) {
      return _gol(
        icon: Icons.newspaper_outlined,
        titlu: 'Niciun act',
        text: 'Niciun act în Monitorul Oficial, Partea I, în ziua aceasta.',
      );
    }

    final domeniiAct = {for (final g in gasite) g.act.cheie: g.domenii};
    final q = fataDiacritice(_cauta.text.trim().toLowerCase());
    final deBaza = _doarMele ? [for (final g in gasite) g.act] : acte;
    final cautate = q.isEmpty
        ? deBaza
        : deBaza.where((a) {
            final t = fataDiacritice('${a.denumire} ${a.titlu} ${a.emitent}'.toLowerCase());
            return t.contains(q);
          }).toList();
    final peEmitent = _emitent == null
        ? cautate
        : cautate.where((a) => a.emitent.trim() == _emitent).toList();
    final numarFel = <FelAct, int>{};
    for (final a in peEmitent) {
      numarFel.update(felAct(a.tip), (n) => n + 1, ifAbsent: () => 1);
    }
    final peFel = _fel == null ? cautate : cautate.where((a) => felAct(a.tip) == _fel).toList();
    final numarEmitent = <String, int>{};
    for (final a in peFel) {
      final e = a.emitent.trim();
      if (e.isNotEmpty) numarEmitent.update(e, (n) => n + 1, ifAbsent: () => 1);
    }
    final emitenti = numarEmitent.keys.toList()
      ..sort((x, y) {
        final c = numarEmitent[y]!.compareTo(numarEmitent[x]!);
        return c != 0 ? c : x.compareTo(y);
      });
    if (_emitent != null && !emitenti.contains(_emitent)) emitenti.insert(0, _emitent!);
    const maxEmitenti = 8;
    final arataEmitenti = _totiEmitentii || emitenti.length <= maxEmitenti + 1
        ? emitenti
        : [
            ...emitenti.take(maxEmitenti),
            if (_emitent != null && !emitenti.take(maxEmitenti).contains(_emitent)) _emitent!,
          ];
    final vizibile = _emitent == null
        ? peFel
        : peFel.where((a) => a.emitent.trim() == _emitent).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (gasite.isNotEmpty) ...[
          Row(
            children: [
              const Text(
                'Pe domeniile tale',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(width: 8),
              _PastilaAurie(gasite.length == 1 ? '1 act' : '${gasite.length} acte'),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, c) {
              const spatiu = 14.0;
              final w = (c.maxWidth - 2 * spatiu) / 3;
              final arata = gasite.take(6).toList();
              return Wrap(
                spacing: spatiu,
                runSpacing: spatiu,
                children: [
                  for (final g in arata)
                    SizedBox(
                      width: w,
                      child: _FisaAurie(
                        gasit: g,
                        onDeschide: () => deschideActPublicat(context, g.act),
                      ),
                    ),
                ],
              );
            },
          ),
          if (gasite.length > 6)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => setState(() => _doarMele = true),
                  child: Text('Încă ${gasite.length - 6} pe domeniile tale →'),
                ),
              ),
            ),
          const SizedBox(height: 24),
        ] else if (domenii.isEmpty) ...[
          _Indemn(),
          const SizedBox(height: 20),
        ],
        Row(
          children: [
            _Fila(
              'Toate actele',
              acte.length,
              selectat: !_doarMele,
              onTap: () => setState(() {
                _doarMele = false;
                _fel = null;
                _emitent = null;
              }),
            ),
            const SizedBox(width: 10),
            _Fila(
              'Doar domeniile mele',
              gasite.length,
              selectat: _doarMele,
              onTap: () => setState(() {
                _doarMele = true;
                _fel = null;
                _emitent = null;
              }),
            ),
            const Spacer(),
            SizedBox(
              width: 280,
              height: 38,
              child: TextField(
                controller: _cauta,
                onChanged: (_) => setState(() {}),
                style: const TextStyle(fontSize: 13.5),
                decoration: InputDecoration(
                  hintText: 'Caută în titlu sau emitent…',
                  prefixIcon: const Icon(Icons.search, size: 18),
                  suffixIcon: _cauta.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Șterge',
                          icon: const Icon(Icons.close, size: 16),
                          onPressed: () => setState(_cauta.clear),
                        ),
                  isDense: true,
                  filled: true,
                  fillColor: D.panou,
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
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
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          runSpacing: 8,
          children: [
            _ChipFel(
              null,
              peEmitent.length,
              selectat: _fel == null,
              onTap: () => setState(() => _fel = null),
            ),
            for (final f in FelAct.values)
              if ((numarFel[f] ?? 0) > 0)
                _ChipFel(
                  f,
                  numarFel[f]!,
                  selectat: _fel == f,
                  onTap: () => setState(() => _fel = _fel == f ? null : f),
                ),
          ],
        ),
        if (emitenti.length > 1 || _emitent != null) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _ChipEmitent(
                null,
                peFel.length,
                selectat: _emitent == null,
                onTap: () => setState(() => _emitent = null),
              ),
              for (final e in arataEmitenti)
                _ChipEmitent(
                  e,
                  numarEmitent[e] ?? 0,
                  selectat: _emitent == e,
                  onTap: () => setState(() => _emitent = _emitent == e ? null : e),
                ),
              if (arataEmitenti.length < emitenti.length || _totiEmitentii)
                TextButton(
                  onPressed: () => setState(() => _totiEmitentii = !_totiEmitentii),
                  child: Text(
                    _totiEmitentii
                        ? 'Mai puțini'
                        : 'Încă ${emitenti.length - arataEmitenti.length} emitenți',
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        if (vizibile.isEmpty)
          _gol(
            icon: Icons.search_off,
            titlu: 'Niciun act',
            text: _doarMele && gasite.isEmpty
                ? 'Nimic pe domeniile tale în ziua aceasta.'
                : 'Niciun act nu se potrivește.',
          )
        else
          _TabelActe(
            acte: vizibile,
            domenii: domeniiAct,
            onDeschide: (a) => deschideActPublicat(context, a),
          ),
        const SizedBox(height: 12),
        Text('Sursa: ${_mo.sursa?.nume ?? '-'} · Partea I a Monitorului Oficial', style: stilMic),
      ],
    );
  }
}

Widget _gol({
  required IconData icon,
  required String titlu,
  required String text,
  Widget? actiune,
}) => Panou(
  child: PanouGol(icon: icon, titlu: titlu, text: text, actiune: actiune),
);

// ---------------------------------------------------------------------------

class _Banda extends StatelessWidget {
  final DateTime zi;
  final DateTime azi;
  final List<ActPublicat>? acte;
  final int peDomenii;
  final DateTime? verificatLa;
  final VoidCallback? onInapoi;
  final VoidCallback? onInainte;
  final VoidCallback? onAzi;

  const _Banda({
    required this.zi,
    required this.azi,
    required this.acte,
    required this.peDomenii,
    required this.verificatLa,
    this.onInapoi,
    this.onInainte,
    this.onAzi,
  });

  String get _sub {
    final a = acte;
    final parti = <String>[];
    if (a != null && a.isNotEmpty) {
      final numere = {for (final x in a) x.monitor}.where((m) => m.isNotEmpty).toList()
        ..sort((x, y) => _nrMonitor(x).compareTo(_nrMonitor(y)));
      if (numere.isNotEmpty) {
        parti.add('${numere.length == 1 ? 'Numărul' : 'Numerele'} ${listaNumere(numere)}');
      }
    }
    final v = verificatLa;
    if (v != null) {
      final zile = azi.difference(DateTime(v.year, v.month, v.day)).inDays;
      final ora = '${v.hour.toString().padLeft(2, '0')}:${v.minute.toString().padLeft(2, '0')}';
      parti.add(
        zile == 0
            ? 'verificat azi la $ora'
            : zile == 1
            ? 'verificat ieri la $ora'
            : 'verificat pe ${v.day}.${v.month.toString().padLeft(2, '0')} la $ora',
      );
    }
    return parti.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final a = acte ?? const <ActPublicat>[];
    final numere = {for (final x in a) x.monitor}.where((m) => m.isNotEmpty).length;
    final peFel = <FelAct, int>{};
    for (final x in a) {
      peFel.update(felAct(x.tip), (n) => n + 1, ifAbsent: () => 1);
    }
    final d = azi.difference(zi).inDays;
    final titlu = '${_zile[zi.weekday - 1]}, ${dataLunga(zi)}';
    const albMoale = Color(0xFFC7D2F3);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF16296B), Color(0xFF1E3A8A), Color(0xFF2C4FB8)],
          stops: [0, .55, 1],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -60,
            top: -80,
            child: Container(
              width: 340,
              height: 340,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [Color(0x59D4A843), Color(0x00D4A843)],
                  stops: [0, .65],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            d == 0
                                ? 'MONITORUL OFICIAL · PARTEA I · AZI'
                                : d == 1
                                ? 'MONITORUL OFICIAL · PARTEA I · IERI'
                                : 'MONITORUL OFICIAL · PARTEA I',
                            style: const TextStyle(
                              fontSize: 11.5,
                              letterSpacing: 1.6,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFD4A843),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            titlu,
                            style: const TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              letterSpacing: -0.3,
                            ),
                          ),
                          if (_sub.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(_sub, style: const TextStyle(fontSize: 13.5, color: albMoale)),
                          ],
                        ],
                      ),
                    ),
                    _ButonBanda('‹ Ziua dinainte', onInapoi),
                    const SizedBox(width: 8),
                    _ButonBanda('Ziua următoare ›', onInainte),
                    const SizedBox(width: 8),
                    _ButonBanda('Azi', onAzi, auriu: true),
                  ],
                ),
                const SizedBox(height: 20),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Kpi(
                        acte == null ? '–' : '${a.length}',
                        a.length == 1 ? 'act publicat' : 'acte publicate',
                      ),
                      const SizedBox(width: 14),
                      _Kpi(acte == null ? '–' : '$peDomenii', 'pe domeniile tale', auriu: true),
                      const SizedBox(width: 14),
                      _Kpi(
                        acte == null ? '–' : '$numere',
                        numere == 1 ? 'număr de Monitor' : 'numere de Monitor',
                      ),
                      const SizedBox(width: 14),
                      Expanded(child: _BaraFeluri(peFel)),
                      const SizedBox(width: 14),
                      Expanded(child: _BaraEmitenti(a)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ButonBanda extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  final bool auriu;
  const _ButonBanda(this.text, this.onTap, {this.auriu = false});

  @override
  Widget build(BuildContext context) {
    final activ = onTap != null;
    return Opacity(
      opacity: activ ? 1 : .45,
      child: Material(
        color: auriu ? const Color(0xFFD4A843) : Colors.white.withValues(alpha: .12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(9),
          side: BorderSide(
            color: auriu ? const Color(0xFFD4A843) : Colors.white.withValues(alpha: .22),
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(9),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: auriu ? const Color(0xFF1B2236) : Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Kpi extends StatelessWidget {
  final String valoare;
  final String eticheta;
  final bool auriu;
  const _Kpi(this.valoare, this.eticheta, {this.auriu = false});

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 150),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    decoration: BoxDecoration(
      color: auriu ? const Color(0x33D4A843) : Colors.white.withValues(alpha: .09),
      border: Border.all(
        color: auriu ? const Color(0x8CD4A843) : Colors.white.withValues(alpha: .16),
      ),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          valoare,
          style: TextStyle(
            fontSize: 26,
            height: 1.1,
            fontWeight: FontWeight.w700,
            color: auriu ? const Color(0xFFF2CF7C) : Colors.white,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        Text(eticheta, style: const TextStyle(fontSize: 12, color: Color(0xFFC7D2F3))),
      ],
    ),
  );
}

/// „Cine a emis”: actele zilei pe felul instituției.
class _BaraEmitenti extends StatelessWidget {
  final List<ActPublicat> acte;
  const _BaraEmitenti(this.acte);

  @override
  Widget build(BuildContext context) {
    final pe = <FamilieEmitent, int>{};
    for (final a in acte) {
      pe.update(familieEmitent(a.emitent), (n) => n + 1, ifAbsent: () => 1);
    }
    final familii = [
      for (final f in _familii)
        if ((pe[f] ?? 0) > 0) f,
    ]..sort((x, y) => pe[y]!.compareTo(pe[x]!));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .09),
        border: Border.all(color: Colors.white.withValues(alpha: .16)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('Cine a emis', style: TextStyle(fontSize: 12, color: Color(0xFFC7D2F3))),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: SizedBox(
              height: 10,
              child: familii.isEmpty
                  ? Container(color: Colors.white.withValues(alpha: .12))
                  : Row(
                      children: [
                        for (final (i, f) in familii.indexed) ...[
                          if (i > 0) const SizedBox(width: 2),
                          Expanded(
                            flex: pe[f]!,
                            child: Tooltip(
                              message: '${f.nume}: ${pe[f]}',
                              child: Container(color: f.inchis),
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              for (final f in familii)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: f.inchis,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${f.nume} ${pe[f]}',
                      style: const TextStyle(fontSize: 11.5, color: Color(0xFFDFE6FA)),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BaraFeluri extends StatelessWidget {
  final Map<FelAct, int> peFel;
  const _BaraFeluri(this.peFel);

  @override
  Widget build(BuildContext context) {
    final feluri = [
      for (final f in FelAct.values)
        if ((peFel[f] ?? 0) > 0) f,
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .09),
        border: Border.all(color: Colors.white.withValues(alpha: .16)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('Ce a apărut', style: TextStyle(fontSize: 12, color: Color(0xFFC7D2F3))),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: SizedBox(
              height: 10,
              child: feluri.isEmpty
                  ? Container(color: Colors.white.withValues(alpha: .12))
                  : Row(
                      children: [
                        for (final (i, f) in feluri.indexed) ...[
                          if (i > 0) const SizedBox(width: 2),
                          Expanded(
                            flex: peFel[f]!,
                            child: Tooltip(
                              message: '${f.eticheta}: ${peFel[f]}',
                              child: Container(color: f.pePanouInchis),
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              for (final f in feluri)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: f.pePanouInchis,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${f.eticheta} ${peFel[f]}',
                      style: const TextStyle(fontSize: 11.5, color: Color(0xFFDFE6FA)),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class _PastilaAurie extends StatelessWidget {
  final String text;
  const _PastilaAurie(this.text);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
    decoration: BoxDecoration(color: _auriuMoale, borderRadius: BorderRadius.circular(9)),
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: _auriuText),
    ),
  );
}

class _FisaAurie extends StatefulWidget {
  final ActGasit gasit;
  final VoidCallback onDeschide;
  const _FisaAurie({required this.gasit, required this.onDeschide});

  @override
  State<_FisaAurie> createState() => _FisaAurieState();
}

class _FisaAurieState extends State<_FisaAurie> {
  bool _peste = false;

  @override
  Widget build(BuildContext context) {
    final a = widget.gasit.act;
    final f = felAct(a.tip);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _peste = true),
      onExit: (_) => setState(() => _peste = false),
      child: GestureDetector(
        onTap: widget.onDeschide,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(
            color: D.panou,
            border: Border(
              top: BorderSide(color: D.auriu, width: 4),
              left: BorderSide(color: _auriuMargine),
              right: BorderSide(color: _auriuMargine),
              bottom: BorderSide(color: _auriuMargine),
            ),
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFB48C28).withValues(alpha: _peste ? .2 : .08),
                blurRadius: _peste ? 16 : 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: f.culoare,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      a.tip.trim().isEmpty ? 'ACT' : etichetaTip(a.tip).toUpperCase(),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: _PastilaAurie(widget.gasit.domenii.join(', ')),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                a.denumireCuData,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              SizedBox(
                height: 38,
                child: Text(
                  a.titlu,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, height: 1.45, color: D.textMediu),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                [
                  if (a.emitent.isNotEmpty) a.emitent,
                  if (a.monitor.isNotEmpty) 'MO ${a.monitor}',
                ].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: D.textSecundar),
              ),
              if (a.rezultat != null) ...[const SizedBox(height: 8), PastilaRezultat(a)],
              const SizedBox(height: 10),
              Text(
                'Deschide actul →',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: D.navy),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Indemn extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
    decoration: BoxDecoration(
      color: _auriuRand,
      border: Border.all(color: _auriuMargine),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        Icon(Icons.auto_awesome_outlined, color: D.auriu, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            'Bifează în dreapta domeniile care te interesează și actele lor apar aici, evidențiate.',
            style: TextStyle(fontSize: 13.5, color: D.textMediu),
          ),
        ),
      ],
    ),
  );
}

class _Fila extends StatelessWidget {
  final String text;
  final int numar;
  final bool selectat;
  final VoidCallback onTap;
  const _Fila(this.text, this.numar, {required this.selectat, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
    color: selectat ? D.buton : D.panou,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(9),
      side: BorderSide(color: selectat ? D.buton : D.linie),
    ),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(text: text),
              TextSpan(
                text: '  $numar',
                style: TextStyle(
                  color: (selectat ? Colors.white : D.textSecundar).withValues(alpha: .8),
                ),
              ),
            ],
          ),
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: selectat ? Colors.white : D.textMediu,
          ),
        ),
      ),
    ),
  );
}

class _ChipEmitent extends StatelessWidget {
  final String? emitent;
  final int numar;
  final bool selectat;
  final VoidCallback onTap;
  const _ChipEmitent(this.emitent, this.numar, {required this.selectat, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = emitent == null ? D.navy : culoareEmitent(emitent!);
    return Material(
      color: selectat ? c.withValues(alpha: temaNoapte ? .22 : .12) : D.panou,
      shape: StadiumBorder(
        side: BorderSide(color: selectat ? c : c.withValues(alpha: .40), width: selectat ? 1.5 : 1),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 300),
                child: Text(
                  emitent ?? 'Toți emitenții',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: emitent == null ? D.text : c,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '$numar',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: D.textSecundar,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChipFel extends StatelessWidget {
  final FelAct? fel;
  final int numar;
  final bool selectat;
  final VoidCallback onTap;
  const _ChipFel(this.fel, this.numar, {required this.selectat, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
    color: selectat ? D.soft : D.panou,
    shape: StadiumBorder(
      side: BorderSide(color: selectat ? D.navy : D.linie, width: selectat ? 1.5 : 1),
    ),
    child: InkWell(
      onTap: onTap,
      customBorder: const StadiumBorder(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (fel != null) ...[
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: fel!.culoare,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 6),
            ],
            Text(fel?.eticheta ?? 'Toate', style: TextStyle(fontSize: 12.5, color: D.text)),
            const SizedBox(width: 6),
            Text(
              '$numar',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: D.textSecundar),
            ),
          ],
        ),
      ),
    ),
  );
}

class _TabelActe extends StatelessWidget {
  final List<ActPublicat> acte;
  final Map<String, List<String>> domenii;
  final void Function(ActPublicat) onDeschide;
  const _TabelActe({required this.acte, required this.domenii, required this.onDeschide});

  @override
  Widget build(BuildContext context) {
    final peMonitor = <String, List<ActPublicat>>{};
    for (final a in acte) {
      peMonitor.putIfAbsent(a.monitor, () => []).add(a);
    }
    final numere = peMonitor.keys.toList()..sort((x, y) => _nrMonitor(x).compareTo(_nrMonitor(y)));
    return Panou(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final m in numere) ...[
            _AntetMonitor(
              monitor: m,
              zi: peMonitor[m]!.first.dataPublicarii,
              numar: peMonitor[m]!.length,
            ),
            for (final a in peMonitor[m]!)
              _RandAct(act: a, domenii: domenii[a.cheie] ?? const [], onTap: () => onDeschide(a)),
          ],
        ],
      ),
    );
  }
}

class _AntetMonitor extends StatelessWidget {
  final String monitor;
  final DateTime zi;
  final int numar;
  const _AntetMonitor({required this.monitor, required this.zi, required this.numar});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: temaNoapte
            ? const [Color(0xFF1A2440), Color(0xFF151B27)]
            : const [Color(0xFFEEF2FC), Color(0xFFF7F8FB)],
      ),
      border: Border(bottom: BorderSide(color: D.linie)),
    ),
    child: Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(color: D.buton, borderRadius: BorderRadius.circular(6)),
          child: Text(
            monitor.isEmpty ? 'MO' : 'MO $monitor',
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          'Partea I · ${zi.day.toString().padLeft(2, '0')}.${zi.month.toString().padLeft(2, '0')}.${zi.year}',
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: D.navy),
        ),
        const SizedBox(width: 8),
        Text(
          '· ${numar == 1 ? '1 act' : '$numar acte'}',
          style: TextStyle(fontSize: 12.5, color: D.textSecundar),
        ),
      ],
    ),
  );
}

class _RandAct extends StatefulWidget {
  final ActPublicat act;
  final List<String> domenii;
  final VoidCallback onTap;
  const _RandAct({required this.act, required this.domenii, required this.onTap});

  @override
  State<_RandAct> createState() => _RandActState();
}

class _RandActState extends State<_RandAct> {
  bool _peste = false;

  @override
  Widget build(BuildContext context) {
    final a = widget.act;
    final f = felAct(a.tip);
    final evidentiat = widget.domenii.isNotEmpty;
    final ab = abreviereAct(a);
    return MouseRegion(
      cursor: a.link.isEmpty ? MouseCursor.defer : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _peste = true),
      onExit: (_) => setState(() => _peste = false),
      child: GestureDetector(
        onTap: a.link.isEmpty ? null : widget.onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
          decoration: BoxDecoration(
            color: _peste ? D.hover : (evidentiat ? _auriuRand : D.panou),
            border: Border(
              bottom: BorderSide(color: D.linieFina),
              left: BorderSide(color: evidentiat ? D.auriu : Colors.transparent, width: 3),
            ),
          ),
          child: Opacity(
            opacity: a.rezultat == RezultatDecizie.inadmisibil && !_peste ? .55 : 1,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: f.culoare,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    ab,
                    style: TextStyle(
                      fontSize: ab.length > 2 ? 9.5 : 11,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            a.denumireCuData,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: D.text,
                            ),
                          ),
                          if (a.emitent.isNotEmpty) PastilaEmitent(a.emitent),
                          if (a.rezultat != null) PastilaRezultat(a),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        a.titlu,
                        style: TextStyle(fontSize: 13.5, height: 1.4, color: D.textMediu),
                      ),
                      if (a.dispozitiv.isNotEmpty) DispozitivDecizie(a),
                    ],
                  ),
                ),
                if (evidentiat) ...[
                  const SizedBox(width: 16),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 170),
                    child: _PastilaAurie(widget.domenii.join(', ')),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class _Cutie extends StatelessWidget {
  final String titlu;
  final Widget? dreapta;
  final List<Widget> children;
  const _Cutie(this.titlu, {this.dreapta, required this.children});

  @override
  Widget build(BuildContext context) => Panou(
    padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                titlu,
                style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
              ),
            ),
            ?dreapta,
          ],
        ),
        const SizedBox(height: 10),
        ...children,
      ],
    ),
  );
}

class _Calendar extends StatelessWidget {
  final DateTime luna;
  final DateTime zi;
  final DateTime azi;
  final bool Function(DateTime) permisa;
  final bool Function(DateTime) cuDomenii;
  final void Function(DateTime) onAlege;
  final void Function(DateTime) onLuna;

  const _Calendar({
    required this.luna,
    required this.zi,
    required this.azi,
    required this.permisa,
    required this.cuDomenii,
    required this.onAlege,
    required this.onLuna,
  });

  @override
  Widget build(BuildContext context) {
    final prima = DateTime(luna.year, luna.month);
    final start = prima.subtract(Duration(days: prima.weekday - 1));
    final ultima = DateTime(luna.year, luna.month + 1, 0);
    final saptamani = ((ultima.difference(start).inDays + 1) / 7).ceil();
    final inapoi = DateTime(luna.year, luna.month - 1);
    final inainte = DateTime(luna.year, luna.month + 1);
    final minim = azi.subtract(const Duration(days: 13));
    final poateInapoi = !DateTime(
      luna.year,
      luna.month,
      0,
    ).isBefore(DateTime(minim.year, minim.month, minim.day));
    final poateInainte = !inainte.isAfter(azi);

    Widget sageata(IconData i, bool activ, DateTime l) => IconButton(
      visualDensity: VisualDensity.compact,
      iconSize: 18,
      onPressed: activ ? () => onLuna(l) : null,
      icon: Icon(i),
    );

    return _Cutie(
      '${_luni[luna.month - 1]} ${luna.year}',
      dreapta: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          sageata(Icons.chevron_left, poateInapoi, inapoi),
          sageata(Icons.chevron_right, poateInainte, inainte),
        ],
      ),
      children: [
        Row(
          children: [
            for (final z in const ['L', 'M', 'M', 'J', 'V', 'S', 'D'])
              Expanded(
                child: Center(
                  child: Text(
                    z,
                    style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: D.gri),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        for (var s = 0; s < saptamani; s++)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: [
                for (var k = 0; k < 7; k++)
                  Expanded(child: _zi(DateTime(start.year, start.month, start.day + s * 7 + k))),
              ],
            ),
          ),
        const SizedBox(height: 6),
        Row(
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: D.auriu, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              'zile cu acte pe domeniile tale',
              style: TextStyle(fontSize: 12, color: D.textSecundar),
            ),
          ],
        ),
      ],
    );
  }

  Widget _zi(DateTime d) {
    final inLuna = d.month == luna.month;
    final ales = d == zi;
    final eAzi = d == azi;
    final activ = permisa(d);
    final punct = activ && cuDomenii(d);
    final culoare = ales
        ? Colors.white
        : !inLuna || !activ
        ? D.gri.withValues(alpha: .7)
        : D.textMediu;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Material(
        color: ales ? D.buton : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(7),
          side: eAzi && !ales ? BorderSide(color: D.navy, width: 1.5) : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(7),
          onTap: activ ? () => onAlege(d) : null,
          child: SizedBox(
            height: 30,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text(
                  '${d.day}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: ales || (activ && inLuna) ? FontWeight.w600 : FontWeight.w400,
                    color: culoare,
                  ),
                ),
                if (punct)
                  Positioned(
                    bottom: 3,
                    child: Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(color: D.auriu, shape: BoxShape.circle),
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

class _Domenii extends StatefulWidget {
  final MonitorOficialService mo;
  final List<ActGasit> gasite;
  final Future<void> Function([DomeniuInteres?]) onEditeaza;
  const _Domenii({required this.mo, required this.gasite, required this.onEditeaza});

  @override
  State<_Domenii> createState() => _DomeniiState();
}

class _DomeniiState extends State<_Domenii> {
  bool _toate = false;

  MonitorOficialService get mo => widget.mo;
  List<ActGasit> get gasite => widget.gasite;
  Future<void> Function([DomeniuInteres?]) get onEditeaza => widget.onEditeaza;

  int _numar(String nume) => gasite.where((g) => g.domenii.contains(nume)).length;

  Widget _numarPastila(int n) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
    decoration: BoxDecoration(
      color: n > 0 ? _auriuMoale : (temaNoapte ? const Color(0xFF222A38) : const Color(0xFFEEF0F4)),
      borderRadius: BorderRadius.circular(9),
    ),
    child: Text(
      '$n',
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: n > 0 ? FontWeight.w700 : FontWeight.w500,
        color: n > 0 ? _auriuText : D.textSecundar,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => _Cutie(
    'Domeniile mele',
    children: [
      for (final d in domeniiPredefinite)
        if (_toate || mo.predefiniteAlese.contains(d.id))
          InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: () => mo.comutaPredefinit(d.id, !mo.predefiniteAlese.contains(d.id)),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  SizedBox(
                    width: 28,
                    height: 28,
                    child: Checkbox(
                      value: mo.predefiniteAlese.contains(d.id),
                      visualDensity: VisualDensity.compact,
                      onChanged: (v) => mo.comutaPredefinit(d.id, v ?? false),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(child: Text(d.nume, style: const TextStyle(fontSize: 13.5))),
                  if (mo.predefiniteAlese.contains(d.id)) _numarPastila(_numar(d.nume)),
                ],
              ),
            ),
          ),
      if (mo.predefiniteAlese.isEmpty && !_toate)
        Text('Niciun domeniu ales.', style: TextStyle(fontSize: 13, color: D.textSecundar)),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
          onPressed: () => setState(() => _toate = !_toate),
          child: Text(
            _toate ? 'Doar cele alese' : 'Alege din listă (${domeniiPredefinite.length})',
          ),
        ),
      ),
      if (mo.proprii.isNotEmpty) Divider(height: 18, color: D.linie),
      for (final d in mo.proprii)
        Tooltip(
          message: descriereDomeniu(d),
          waitDuration: const Duration(milliseconds: 500),
          child: InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: () => onEditeaza(d),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(Icons.tune, size: 18, color: D.navy),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      d.nume,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13.5),
                    ),
                  ),
                  _numarPastila(_numar(d.nume)),
                  IconButton(
                    tooltip: 'Șterge',
                    visualDensity: VisualDensity.compact,
                    iconSize: 18,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => mo.stergePropriu(d.id),
                  ),
                ],
              ),
            ),
          ),
        ),
      const SizedBox(height: 4),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Domeniu propriu'),
          onPressed: () => onEditeaza(),
        ),
      ),
    ],
  );
}

class _Alerte extends StatelessWidget {
  final MonitorOficialService mo;
  final VoidCallback onOra;
  const _Alerte({required this.mo, required this.onOra});

  Widget _rand(String text, bool valoare, ValueChanged<bool>? onChanged, {VoidCallback? onText}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Expanded(
              child: onText == null
                  ? Text(text, style: const TextStyle(fontSize: 13.5))
                  : InkWell(
                      onTap: onText,
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(text: text),
                            const TextSpan(text: ' '),
                            WidgetSpan(
                              alignment: PlaceholderAlignment.middle,
                              child: Icon(Icons.schedule, size: 14, color: D.navy),
                            ),
                          ],
                        ),
                        style: const TextStyle(fontSize: 13.5),
                      ),
                    ),
            ),
            Transform.scale(
              scale: .8,
              child: Switch(value: valoare, onChanged: onChanged),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    String doua(int n) => n.toString().padLeft(2, '0');
    return _Cutie(
      'Alerte',
      children: [
        _rand('Când apare un act', mo.alerteImediate, (v) {
          mo.alerteImediate = v;
          mo.salveaza();
        }),
        _rand('Raport la ${doua(mo.ora)}:${doua(mo.minut)}', mo.raportActiv, (v) {
          mo.raportActiv = v;
          mo.salveaza();
        }, onText: onOra),
        _rand(
          'Și când nu e nimic',
          mo.raportSiCandEGol,
          mo.raportActiv
              ? (v) {
                  mo.raportSiCandEGol = v;
                  mo.salveaza();
                }
              : null,
        ),
      ],
    );
  }
}
