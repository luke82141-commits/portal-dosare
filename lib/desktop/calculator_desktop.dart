import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../screens/calculator_termene_screen.dart';
import '../services/biblioteca_service.dart';
import '../services/calendar_sync_service.dart';
import '../services/pro_service.dart';
import '../services/termene_procedurale_service.dart';
import '../utils/calendar.dart' show lunileAnului, zileleSaptamanii;
import 'stil.dart';

/// Actele care apar ca butoane „termene frecvente”; restul sunt în meniul
/// „Toate actele”.
const _frecvente = [
  'Apel (civil)',
  'Recurs (civil)',
  'Întâmpinare',
  'Răspuns la întâmpinare',
  'Contestație în anulare',
  'Apel (penal)',
  'Plângere contravențională',
];

/// „Apel (civil)” → „Apel civil”, pentru butoane.
String numeScurtAct(String nume) =>
    nume.replaceAllMapped(RegExp(r' \(([^)]*)\)$'), (m) => ' ${m[1]}');

/// „Vineri, 8 ianuarie 2027”.
String dataLunga(DateTime d) =>
    '${zileleSaptamanii[d.weekday - 1]}, ${d.day} ${lunileAnului[d.month - 1].toLowerCase()} ${d.year}';

/// Cum arată o zi în calendarul calculatorului.
enum FelZi { normala, start, numarata, implinireMutata, ultima }

/// Felul zilei [zi] pentru termenul care curge de la [start].
FelZi felZi(DateTime zi, DateTime? start, CalculTermen? c) {
  if (start == null || c == null) return FelZi.normala;
  if (DateUtils.isSameDay(zi, c.ultimaZi)) return FelZi.ultima;
  if (DateUtils.isSameDay(zi, start)) return FelZi.start;
  if (!zi.isBefore(c.implinire) && zi.isBefore(c.ultimaZi)) return FelZi.implinireMutata;
  if (zi.isAfter(start) && zi.isBefore(c.implinire)) return FelZi.numarata;
  return FelZi.normala;
}

/// Calculatorul de termene pe calculator (macheta 10): termene frecvente,
/// durata mare cu − / +, calendarul mereu deschis pe două luni și rezultatul
/// afișat imediat.
class CalculatorDesktop extends StatefulWidget {
  const CalculatorDesktop({super.key});

  @override
  State<CalculatorDesktop> createState() => _CalculatorDesktopState();
}

class _CalculatorDesktopState extends State<CalculatorDesktop> {
  ActProcedural? _act = actePrecompletate.first;
  int _durata = actePrecompletate.first.durata;
  UnitateTermen _unitate = actePrecompletate.first.unitate;
  late final _campDurata = TextEditingController(text: '$_durata');
  DateTime? _start;
  String _dosar = '';

  /// Prima lună afișată, dacă a fost aleasă cu săgețile.
  DateTime? _luna;

  @override
  void initState() {
    super.initState();
    ProService.instance.incarca();
    TermeneProceduraleService.instance.incarca();
    CalendarSyncService.instance.incarca();
  }

  @override
  void dispose() {
    _campDurata.dispose();
    super.dispose();
  }

  String get _numeAct => _act == null ? 'Termen procedural' : numeScurtAct(_act!.nume);

  void _alegeAct(ActProcedural? a) => setState(() {
    _act = a;
    if (a != null) {
      _durata = a.durata;
      _unitate = a.unitate;
      _campDurata.text = '$_durata';
    }
    _luna = null;
  });

  /// O durată schimbată de mână nu mai e a actului ales.
  void _schimbaDurata(int n, UnitateTermen u) => setState(() {
    _durata = n.clamp(1, 3650);
    _unitate = u;
    if (_campDurata.text != '$_durata') _campDurata.text = '$_durata';
    if (_act != null && (_act!.durata != _durata || _act!.unitate != _unitate)) _act = null;
    _luna = null;
  });

  void _alegeStart(DateTime d) => setState(() {
    _start = DateUtils.dateOnly(d);
    _luna = null;
  });

  Future<void> _alegeData() async {
    final azi = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _start ?? azi,
      firstDate: DateTime(azi.year - 5),
      lastDate: DateTime(azi.year + 2),
      helpText: 'Data de la care curge termenul',
    );
    if (d != null) _alegeStart(d);
  }

  Future<void> _salveaza(CalculTermen c) async {
    final messenger = ScaffoldMessenger.of(context);
    await TermeneProceduraleService.instance.adauga(
      TermenSalvat(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        act: _numeAct,
        numarDosar: _dosar,
        start: _start!,
        ultimaZi: c.ultimaZi,
      ),
    );
    messenger.showSnackBar(
      const SnackBar(content: Text('Termen salvat. Îl vei vedea și în rezumatul zilnic.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        ProService.instance,
        TermeneProceduraleService.instance,
        BibliotecaService.instance,
      ]),
      builder: (context, _) {
        if (!ProService.instance.activ) {
          return const Center(child: SizedBox(width: 760, child: CalculatorTermeneScreen()));
        }
        final start = _start;
        final calcul = start == null ? null : calculeazaTermen(start, _durata, _unitate);
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(32, 28, 32, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const AntetPagina(
                'Calculator termene',
                sub:
                    'Alegi actul și data de la care curge termenul. Ultima zi apare imediat, '
                    'marcată în calendar.',
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 460, child: _formular()),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Rezultat(act: _act, numeAct: _numeAct, calcul: calcul),
                        const SizedBox(height: 16),
                        _calendar(calcul),
                        const SizedBox(height: 16),
                        _TermeneSalvate(TermeneProceduraleService.instance.termene),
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
  }

  Widget _eticheta(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      t.toUpperCase(),
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: .5,
        color: D.textSecundar,
      ),
    ),
  );

  Widget _sectiune(List<Widget> copii, {bool ultima = false}) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      border: ultima ? null : Border(bottom: BorderSide(color: D.linieFina)),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: copii),
  );

  Widget _pastila(String text, {String? sub, bool activ = false, VoidCallback? onTap}) {
    return Material(
      color: activ ? D.buton : D.panou,
      shape: StadiumBorder(side: BorderSide(color: activ ? D.buton : D.linie)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: text,
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    color: activ ? Colors.white : D.text,
                  ),
                ),
                if (sub != null)
                  TextSpan(
                    text: '  $sub',
                    style: TextStyle(color: activ ? Colors.white70 : D.textSecundar),
                  ),
              ],
            ),
            style: const TextStyle(fontSize: 13.5),
          ),
        ),
      ),
    );
  }

  Widget _formular() {
    final frecvente = [for (final n in _frecvente) ...actePrecompletate.where((a) => a.nume == n)];
    final altul = _act != null && !frecvente.contains(_act);
    final numere = {for (final s in BibliotecaService.instance.dosare) s.dosar.numar}.toList()
      ..sort();
    final azi = DateUtils.dateOnly(DateTime.now());
    return Panou(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectiune([
            _eticheta('Termene frecvente'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final a in frecvente)
                  _pastila(
                    numeScurtAct(a.nume),
                    sub: durataText(a.durata, a.unitate),
                    activ: a == _act,
                    onTap: () => _alegeAct(a),
                  ),
                if (altul)
                  _pastila(
                    numeScurtAct(_act!.nume),
                    sub: durataText(_act!.durata, _act!.unitate),
                    activ: true,
                  ),
                PopupMenuButton<ActProcedural?>(
                  tooltip: 'Toate actele',
                  onSelected: _alegeAct,
                  itemBuilder: (_) => [
                    for (final a in actePrecompletate)
                      PopupMenuItem(
                        value: a,
                        child: Text('${a.nume} · ${durataText(a.durata, a.unitate)}'),
                      ),
                    const PopupMenuItem(value: null, child: Text('Alt termen (îl scriu eu)')),
                  ],
                  child: IgnorePointer(
                    child: _pastila('Toate actele (${actePrecompletate.length}) ▾', onTap: () {}),
                  ),
                ),
              ],
            ),
          ]),
          _sectiune([
            _eticheta('Durata'),
            Row(
              children: [
                _ButonPlusMinus(
                  icon: Icons.remove,
                  onPressed: _durata > 1 ? () => _schimbaDurata(_durata - 1, _unitate) : null,
                ),
                SizedBox(
                  width: 96,
                  child: TextField(
                    controller: _campDurata,
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(4),
                    ],
                    style: TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w700,
                      color: D.text,
                      letterSpacing: -1,
                    ),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      isDense: true,
                    ),
                    onChanged: (t) {
                      final n = int.tryParse(t);
                      if (n != null && n > 0) _schimbaDurata(n, _unitate);
                    },
                  ),
                ),
                _ButonPlusMinus(
                  icon: Icons.add,
                  onPressed: () => _schimbaDurata(_durata + 1, _unitate),
                ),
                const Spacer(),
                SegmentedButton<UnitateTermen>(
                  showSelectedIcon: false,
                  style: ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    side: WidgetStatePropertyAll(BorderSide(color: D.linie)),
                    backgroundColor: WidgetStateProperty.resolveWith(
                      (s) => s.contains(WidgetState.selected) ? D.soft : D.panou,
                    ),
                    foregroundColor: WidgetStateProperty.resolveWith(
                      (s) => s.contains(WidgetState.selected) ? D.navy : D.textMediu,
                    ),
                  ),
                  segments: const [
                    ButtonSegment(value: UnitateTermen.zile, label: Text('zile')),
                    ButtonSegment(value: UnitateTermen.luni, label: Text('luni')),
                    ButtonSegment(value: UnitateTermen.ani, label: Text('ani')),
                  ],
                  selected: {_unitate},
                  onSelectionChanged: (s) => _schimbaDurata(_durata, s.first),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              _unitate == UnitateTermen.zile
                  ? 'Termen pe zile libere: nu se socotesc ziua de start și ziua împlinirii.'
                  : 'Se împlinește în ziua corespunzătoare a lunii (sau în ultima zi a lunii).',
              style: stilMic,
            ),
          ]),
          _sectiune([
            _eticheta('Curge de la'),
            Material(
              color: D.panou,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: D.linie),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: _alegeData,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  child: Row(
                    children: [
                      Icon(Icons.event_outlined, size: 20, color: D.navy),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _start == null ? 'Alege data' : dataLunga(_start!),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: _start == null ? FontWeight.w400 : FontWeight.w600,
                            color: _start == null ? D.textSecundar : D.text,
                          ),
                        ),
                      ),
                      Text('sau alege în calendar →', style: stilMic),
                    ],
                  ),
                ),
              ),
            ),
            if (_act != null) ...[
              const SizedBox(height: 7),
              Text(
                'Pentru ${numeScurtAct(_act!.nume).toLowerCase()}: ${_act!.deLa}.',
                style: stilMic,
              ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                for (final (t, zile) in [('Azi', 0), ('Ieri', 1), ('Acum o săptămână', 7)])
                  ActionChip(
                    label: Text(t),
                    visualDensity: VisualDensity.compact,
                    labelStyle: TextStyle(fontSize: 12.5, color: D.textMediu),
                    side: BorderSide(color: D.linie),
                    backgroundColor: D.panou,
                    shape: const StadiumBorder(),
                    onPressed: () => _alegeStart(azi.subtract(Duration(days: zile))),
                  ),
              ],
            ),
          ]),
          _sectiune(ultima: true, [
            _eticheta('Dosarul (opțional)'),
            DropdownButtonFormField<String>(
              initialValue: _dosar,
              isExpanded: true,
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: D.panou,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: D.linie),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: D.linie),
                ),
              ),
              items: [
                const DropdownMenuItem(value: '', child: Text('Fără dosar')),
                for (final nr in numere) DropdownMenuItem(value: nr, child: Text(nr)),
              ],
              onChanged: (v) => setState(() => _dosar = v ?? ''),
            ),
          ]),
        ],
      ),
    );
  }

  Widget _calendar(CalculTermen? calcul) {
    final start = _start;
    final azi = DateUtils.dateOnly(DateTime.now());
    final baza = start ?? azi;
    var stanga = _luna ?? DateTime(baza.year, baza.month);
    var dreapta = DateTime(stanga.year, stanga.month + 1);
    // Fără săgeți: a doua lună e cea cu ultima zi, dacă e mai departe.
    if (_luna == null && calcul != null) {
      final ultima = DateTime(calcul.ultimaZi.year, calcul.ultimaZi.month);
      if (ultima.isAfter(dreapta)) dreapta = ultima;
    }
    void muta(int luni) => setState(() => _luna = DateTime(stanga.year, stanga.month + luni));

    final explicatie = calcul == null
        ? const <String>[]
        : explicatieCalcul(start!, _durata, _unitate, calcul);
    return Panou(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _Luna(
                  luna: stanga,
                  start: start,
                  calcul: calcul,
                  azi: azi,
                  onZi: _alegeStart,
                  inainte: () => muta(-1),
                ),
              ),
              const SizedBox(width: 26),
              Expanded(
                child: _Luna(
                  luna: dreapta,
                  start: start,
                  calcul: calcul,
                  azi: azi,
                  onZi: _alegeStart,
                  dupa: () => muta(1),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 14,
            runSpacing: 8,
            children: [
              _Legenda(
                decor: BoxDecoration(
                  border: Border.all(color: D.navy, width: 2),
                  borderRadius: BorderRadius.circular(5),
                ),
                text: 'Ziua de start',
              ),
              _Legenda(
                decor: BoxDecoration(
                  color: _Culoare.numarata,
                  borderRadius: BorderRadius.circular(5),
                ),
                text: calcul == null || _unitate != UnitateTermen.zile
                    ? 'Zile numărate'
                    : 'Zile numărate ($_durata)',
              ),
              _Legenda(
                decor: BoxDecoration(
                  color: _Culoare.weekend,
                  borderRadius: BorderRadius.circular(5),
                ),
                text: 'Weekend',
              ),
              _Legenda(
                decor: BoxDecoration(
                  color: _Culoare.sarbatoare,
                  borderRadius: BorderRadius.circular(5),
                ),
                text: 'Sărbătoare legală',
              ),
              _Legenda(
                decor: BoxDecoration(color: D.buton, borderRadius: BorderRadius.circular(5)),
                text: 'Ultima zi',
              ),
            ],
          ),
          if (calcul == null) ...[
            const SizedBox(height: 14),
            Text(
              'Apasă pe ziua de la care curge termenul (de exemplu, ziua comunicării).',
              style: stilSub,
            ),
          ] else ...[
            if (calcul.prelungiri.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: _Culoare.notaFundal,
                  border: Border.all(color: _Culoare.notaMargine),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Termenul s-ar fi împlinit ${dataLunga(calcul.implinire).toLowerCase()} '
                  '(${calcul.prelungiri.first.$2}), așa că se prelungește până '
                  '${dataLunga(calcul.ultimaZi).toLowerCase()} (art. 181 alin. (2) CPC).',
                  style: TextStyle(fontSize: 13.5, color: _Culoare.notaText),
                ),
              ),
            ],
            const SizedBox(height: 10),
            Text(explicatie.last, style: stilMic),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                Buton(
                  'Salvează termenul',
                  icon: Icons.bookmark_add_outlined,
                  principal: true,
                  onPressed: () => _salveaza(calcul),
                ),
                Buton(
                  'Adaugă în calendar',
                  icon: Icons.event_available_outlined,
                  onPressed: () => adaugaTermenInCalendar(
                    context,
                    numeAct: _numeAct,
                    dosar: _dosar,
                    start: start!,
                    durata: _durata,
                    unitate: _unitate,
                    temei: _act?.temei,
                    calcul: calcul,
                  ),
                ),
                Buton(
                  'Copiază explicația',
                  icon: Icons.content_copy_outlined,
                  onPressed: () {
                    Clipboard.setData(
                      ClipboardData(
                        text: [
                          '$_numeAct${_dosar.isEmpty ? '' : ' · dosar $_dosar'}',
                          'Ultima zi: ${dataLunga(calcul.ultimaZi)}'
                              '${_act == null ? '' : ' (${_act!.temei})'}',
                          ...explicatie,
                        ].join('\n'),
                      ),
                    );
                    ScaffoldMessenger.of(context)
                        .showSnackBar(const SnackBar(content: Text('Explicația a fost copiată.')));
                  },
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Culorile zilelor; zi și noapte.
abstract final class _Culoare {
  static Color get weekend => temaNoapte ? const Color(0xFF1A2130) : const Color(0xFFF3F4F7);
  static Color get sarbatoare => temaNoapte ? const Color(0xFF3A2A14) : const Color(0xFFFDF1E3);
  static Color get sarbatoareText => temaNoapte ? const Color(0xFFF5B454) : const Color(0xFFB4610E);
  static Color get numarata => temaNoapte ? const Color(0xFF1E2A4A) : const Color(0xFFEAF0FD);
  static Color get numarataWeekend =>
      temaNoapte ? const Color(0xFF26345A) : const Color(0xFFDCE4F8);
  static Color get notaFundal => temaNoapte ? const Color(0xFF2E2414) : const Color(0xFFFDF6EC);
  static Color get notaMargine => temaNoapte ? const Color(0xFF5A4020) : const Color(0xFFF5DFC0);
  static Color get notaText => temaNoapte ? const Color(0xFFF5D7A8) : const Color(0xFF7A4A10);
}

class _ButonPlusMinus extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  const _ButonPlusMinus({required this.icon, this.onPressed});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 44,
    height: 44,
    child: OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        padding: EdgeInsets.zero,
        foregroundColor: D.navy,
        backgroundColor: D.panou,
        side: BorderSide(color: D.linie),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Icon(icon, size: 22),
    ),
  );
}

class _Legenda extends StatelessWidget {
  final BoxDecoration decor;
  final String text;
  const _Legenda({required this.decor, required this.text});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(width: 16, height: 16, decoration: decor),
      const SizedBox(width: 7),
      Text(text, style: TextStyle(fontSize: 13, color: D.textMediu)),
    ],
  );
}

/// O lună din calendar, cu zilele colorate după felul lor.
class _Luna extends StatelessWidget {
  final DateTime luna;
  final DateTime? start;
  final CalculTermen? calcul;
  final DateTime azi;
  final ValueChanged<DateTime> onZi;
  final VoidCallback? inainte;
  final VoidCallback? dupa;
  const _Luna({
    required this.luna,
    required this.start,
    required this.calcul,
    required this.azi,
    required this.onZi,
    this.inainte,
    this.dupa,
  });

  @override
  Widget build(BuildContext context) {
    final goale = DateTime(luna.year, luna.month).weekday - 1;
    final zile = DateUtils.getDaysInMonth(luna.year, luna.month);
    Widget sageata(IconData i, VoidCallback? f, String tip) => SizedBox(
      width: 32,
      height: 32,
      child: f == null
          ? null
          : IconButton(
              tooltip: tip,
              padding: EdgeInsets.zero,
              iconSize: 20,
              color: D.textSecundar,
              onPressed: f,
              icon: Icon(i),
            ),
    );
    return Column(
      children: [
        Row(
          children: [
            sageata(Icons.chevron_left, inainte, 'Luna dinainte'),
            Expanded(
              child: Text(
                '${lunileAnului[luna.month - 1]} ${luna.year}',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: D.text),
              ),
            ),
            sageata(Icons.chevron_right, dupa, 'Luna următoare'),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final z in ['L', 'Ma', 'Mi', 'J', 'V', 'S', 'D'])
              Expanded(
                child: Text(
                  z,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: D.textSecundar,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
          childAspectRatio: 0.92,
          children: [
            for (var i = 0; i < goale; i++) const SizedBox(),
            for (var d = 1; d <= zile; d++) _zi(DateTime(luna.year, luna.month, d)),
          ],
        ),
      ],
    );
  }

  Widget _zi(DateTime zi) {
    final fel = felZi(zi, start, calcul);
    final weekend = zi.weekday >= DateTime.saturday;
    final sarbatoare = sarbatoriLegale(zi.year)[zi];

    Color? fundal;
    Color text = D.text;
    Border? margine;
    var ingrosat = false;
    var taiat = false;
    switch (fel) {
      case FelZi.ultima:
        fundal = D.buton;
        text = Colors.white;
        ingrosat = true;
      case FelZi.start:
        fundal = D.panou;
        margine = Border.all(color: D.navy, width: 2);
        text = D.navy;
        ingrosat = true;
      case FelZi.implinireMutata:
        fundal = _Culoare.sarbatoare;
        text = _Culoare.sarbatoareText;
        taiat = true;
      case FelZi.numarata:
        fundal = sarbatoare != null
            ? _Culoare.sarbatoare
            : (weekend ? _Culoare.numarataWeekend : _Culoare.numarata);
        text = sarbatoare != null ? _Culoare.sarbatoareText : D.navy;
      case FelZi.normala:
        if (sarbatoare != null) {
          fundal = _Culoare.sarbatoare;
          text = _Culoare.sarbatoareText;
        } else if (weekend) {
          fundal = _Culoare.weekend;
          text = D.textSecundar;
        }
    }
    final esteAzi = DateUtils.isSameDay(zi, azi);
    final celula = Material(
      color: fundal ?? Colors.transparent,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: () => onZi(zi),
        child: Container(
          decoration: BoxDecoration(border: margine, borderRadius: BorderRadius.circular(9)),
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (esteAzi)
                Positioned(
                  top: 2,
                  child: Text(
                    'azi',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                      color: fel == FelZi.ultima ? Colors.white70 : D.navy,
                    ),
                  ),
                ),
              Text(
                '${zi.day}',
                style: TextStyle(
                  fontSize: 14.5,
                  color: text,
                  fontWeight: ingrosat ? FontWeight.w700 : FontWeight.w400,
                  decoration: taiat ? TextDecoration.lineThrough : null,
                  decorationColor: text,
                ),
              ),
              if (sarbatoare != null && fel != FelZi.ultima)
                Positioned(
                  bottom: 4,
                  child: Container(
                    width: 5,
                    height: 5,
                    decoration: const BoxDecoration(
                      color: Color(0xFFE08A2E),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    return sarbatoare != null ? Tooltip(message: sarbatoare, child: celula) : celula;
  }
}

/// Banda de sus: ultima zi și câte zile mai sunt.
class _Rezultat extends StatelessWidget {
  final ActProcedural? act;
  final String numeAct;
  final CalculTermen? calcul;
  const _Rezultat({required this.act, required this.numeAct, required this.calcul});

  @override
  Widget build(BuildContext context) {
    final c = calcul;
    final ramase = c?.ultimaZi.difference(DateUtils.dateOnly(DateTime.now())).inDays;
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 20, 20, 20),
      decoration: BoxDecoration(color: D.buton, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ULTIMA ZI${act == null ? '' : ' PENTRU ${numeAct.toUpperCase()}'}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: .5,
                    color: Color(0xFFC9D3F5),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  c == null ? 'Alege data de la care curge' : dataLunga(c.ultimaZi),
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [if (c != null) 'inclusiv', if (act != null) act!.temei].join(' · '),
                  style: const TextStyle(fontSize: 14, color: Color(0xFFE3E8FA)),
                ),
              ],
            ),
          ),
          if (ramase != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Text(
                    ramase < 0 ? '—' : '$ramase',
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  Text(switch (ramase) {
                    < 0 => 'termen expirat',
                    0 => 'azi e ultima zi',
                    1 => 'zi rămasă',
                    _ => 'zile rămase',
                  }, style: const TextStyle(fontSize: 12.5, color: Color(0xFFC9D3F5))),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _TermeneSalvate extends StatelessWidget {
  final List<TermenSalvat> termene;
  const _TermeneSalvate(this.termene);

  @override
  Widget build(BuildContext context) {
    if (termene.isEmpty) return const SizedBox.shrink();
    final azi = DateUtils.dateOnly(DateTime.now());
    Widget pastila(TermenSalvat t) {
      final n = t.ultimaZi.difference(azi).inDays;
      final (text, urgent) = switch (n) {
        < 0 => ('expirat', false),
        0 => ('azi', true),
        1 => ('mâine', true),
        _ => ('peste $n zile', n <= 7),
      };
      return Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
          decoration: BoxDecoration(
            color: n < 0 ? D.hover : (urgent ? D.rosu.withValues(alpha: .12) : D.soft),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: n < 0 ? D.textSecundar : (urgent ? D.rosu : D.navy),
            ),
          ),
        ),
      );
    }

    return Panou(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
            child: Text(
              'Termene salvate',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: D.text),
            ),
          ),
          Tabel(
            coloane: const ['Act', 'Dosar', 'Ultima zi', '', ''],
            flex: const [4, 3, 5, 3, 1],
            randuri: [
              for (final t in termene)
                [
                  Text(t.act, style: TextStyle(color: D.text)),
                  Text(
                    t.numarDosar.isEmpty ? '—' : t.numarDosar,
                    style: TextStyle(color: D.textMediu),
                  ),
                  Text(dataLunga(t.ultimaZi), style: TextStyle(color: D.text)),
                  pastila(t),
                  Align(
                    alignment: Alignment.centerRight,
                    child: IconButton(
                      tooltip: 'Șterge',
                      visualDensity: VisualDensity.compact,
                      iconSize: 19,
                      color: D.textSecundar,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => TermeneProceduraleService.instance.sterge(t.id),
                    ),
                  ),
                ],
            ],
          ),
        ],
      ),
    );
  }
}
