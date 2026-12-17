import 'package:flutter/material.dart';

import '../models/dosar_model.dart';
import '../screens/cautare_screen.dart' show FoaieInstante;
import '../services/biblioteca_service.dart';
import '../services/cautari_recente_service.dart';
import '../widgets/parcurs_dosar.dart';
import '../services/soap_service.dart';
import '../utils/formatare.dart';
import 'date_desktop.dart';
import 'shell_desktop.dart';
import 'stil.dart';

/// Căutarea pe calculator (macheta 3-cautare): criteriile pe un rând,
/// rezultatele într-un tabel, cu „Urmărește” pe fiecare rând.
class CautareDesktop extends StatefulWidget {
  final CautareRecenta? initiala;
  final SoapService? soap;
  const CautareDesktop({super.key, this.initiala, this.soap});

  @override
  State<CautareDesktop> createState() => _CautareDesktopState();
}

class _CautareDesktopState extends State<CautareDesktop> {
  late final SoapService _soap = widget.soap ?? SoapService();
  late final _numar = TextEditingController(text: widget.initiala?.numar ?? '');
  late final _parte = TextEditingController(text: widget.initiala?.parte ?? '');
  late final _obiect = TextEditingController(
    text: widget.initiala?.obiect ?? '',
  );
  late List<String> _institutii = widget.initiala?.institutii ?? [];
  late DateTimeRange? _interval = _intervalInitial();

  List<Dosar>? _dosare;
  bool _limita = false;
  bool _seIncarca = false;
  Object? _eroare;
  CautareRecenta? _cautata;

  DateTimeRange? _intervalInitial() {
    final c = widget.initiala;
    if (c == null || (c.dataStart == null && c.dataStop == null)) return null;
    return DateTimeRange(
      start: c.dataStart ?? DateTime(1990),
      end: c.dataStop ?? DateTime.now(),
    );
  }

  @override
  void initState() {
    super.initState();
    if (widget.initiala?.areCriteriuPrincipal ?? false) _cauta();
  }

  @override
  void dispose() {
    _numar.dispose();
    _parte.dispose();
    _obiect.dispose();
    super.dispose();
  }

  CautareRecenta get _criterii => CautareRecenta(
    numar: _numar.text.trim(),
    parte: _parte.text.trim(),
    obiect: _obiect.text.trim(),
    institutie: _institutii.join(','),
    dataStart: _interval?.start,
    dataStop: _interval?.end,
  );

  Future<void> _cauta() async {
    final c = _criterii;
    if (!c.areCriteriuPrincipal) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Scrie un număr de dosar, numele unei părți sau obiectul.',
          ),
        ),
      );
      return;
    }
    setState(() {
      _seIncarca = true;
      _eroare = null;
      _cautata = c;
    });
    CautariRecenteService.instance.adauga(c);
    try {
      final r = await _soap.cautaDosareLaInstante(
        numarDosar: c.numar,
        obiectDosar: c.obiect,
        numeParte: c.parte,
        institutii: c.institutii,
        dataStart: c.dataStart,
        dataStop: c.dataStop,
      );
      if (c.numar.isNotEmpty) ParcursDosar.memoreaza(r.dosare);
      if (!mounted) return;
      setState(() {
        _dosare = r.dosare;
        _limita = r.limitaAtinsa;
      });
    } catch (e) {
      if (mounted) setState(() => _eroare = e);
    } finally {
      if (mounted) setState(() => _seIncarca = false);
    }
  }

  Future<void> _alegeInstante() async {
    final alese = await showDialog<List<String>>(
      context: context,
      builder: (_) => Dialog(
        child: SizedBox(
          width: 520,
          height: 620,
          child: FoaieInstante(alese: _institutii),
        ),
      ),
    );
    if (alese != null) setState(() => _institutii = alese);
  }

  Future<void> _alegeInterval() async {
    final acum = DateTime.now();
    final ales = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1990),
      lastDate: DateTime(acum.year, acum.month, acum.day),
      initialDateRange: _interval,
      helpText: 'Data înregistrării dosarului',
      saveText: 'Gata',
      initialEntryMode: DatePickerEntryMode.input,
    );
    if (ales != null) setState(() => _interval = ales);
  }

  Future<void> _comutaUrmarire(Dosar d) async {
    final b = BibliotecaService.instance;
    if (b.contine(d.cheie)) {
      await b.sterge(d.cheie);
    } else {
      await b.adauga(d);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(32, 28, 32, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AntetPagina(
            'Caută dosare',
            sub: 'Pe portal.just.ro și pe noul portal al instanțelor, deodată.',
          ),
          Panou(
            padding: const EdgeInsets.all(20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  flex: 18,
                  child: _Camp('Număr dosar', _numar, '1234/299/2026', _cauta),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 24,
                  child: _Camp(
                    'Parte',
                    _parte,
                    'Exemplu Construct SRL',
                    _cauta,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 20,
                  child: _Camp('Obiect', _obiect, 'pretenții', _cauta),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 20,
                  child: _Alegere(
                    'Instanța',
                    _institutii.isEmpty
                        ? 'Toate instanțele'
                        : descrieInstante(_institutii),
                    _alegeInstante,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 18,
                  child: _Alegere(
                    'Înregistrat',
                    _interval == null
                        ? 'Oricând'
                        : '${formateazaData(_interval!.start)}–${formateazaData(_interval!.end)}',
                    _alegeInterval,
                  ),
                ),
                const SizedBox(width: 12),
                Buton(
                  'Caută',
                  icon: Icons.search,
                  principal: true,
                  onPressed: _seIncarca ? null : _cauta,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _rezultate(),
        ],
      ),
    );
  }

  Widget _rezultate() {
    if (_seIncarca) {
      return const Panou(
        child: Padding(
          padding: EdgeInsets.all(48),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }
    if (_eroare != null) {
      return Panou(
        child: PanouGol(
          icon: Icons.cloud_off_outlined,
          titlu: 'Portalurile nu au răspuns',
          text: '$_eroare',
          actiune: Buton('Încearcă din nou', onPressed: _cauta),
        ),
      );
    }
    final dosare = _dosare;
    if (dosare == null) {
      return const Panou(
        child: PanouGol(
          icon: Icons.manage_search,
          titlu: 'Caută după număr, parte sau obiect',
          text: 'Poți restrânge căutarea la anumite instanțe și la o perioadă de înregistrare.',
        ),
      );
    }
    final nav = NavigareDesktop.of(context);
    final acum = DateTime.now();
    return ListenableBuilder(
      listenable: BibliotecaService.instance,
      builder: (context, _) => Panou(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AntetPanou(
              '${dosare.length} ${dosare.length == 1 ? 'dosar găsit' : 'dosare găsite'}',
              dreapta: _cautata == null
                  ? null
                  : Text(_cautata!.eticheta, style: stilMic),
            ),
            if (_limita)
              Container(
                color: const Color(0xFFFFF7E6),
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
                child: const Text(
                  'Portalul întoarce cel mult 1.000 de dosare. Restrânge căutarea la o instanță sau o perioadă.',
                  style: TextStyle(fontSize: 13, color: D.portocaliu),
                ),
              ),
            Tabel(
              coloane: const [
                'Dosar',
                'Părți',
                'Instanța',
                'Stadiu',
                'Ultima ședință',
                '',
              ],
              flex: const [22, 25, 21, 11, 16, 17],
              gol: const PanouGol(
                icon: Icons.search_off,
                titlu: 'Niciun dosar',
                text: 'Verifică numărul sau încearcă alt criteriu.',
              ),
              onRand: (i) => nav.deschideDosar(dosare[i]),
              randuri: [
                for (final d in dosare)
                  () {
                    final (p1, p2) = partiDouaRanduri(d);
                    final ultima = ultimaSedinta(d, acum);
                    final urmarit = BibliotecaService.instance.contine(d.cheie);
                    return <Widget>[
                      DouaRanduri(Text(d.numar, style: stilNumar), d.obiect),
                      DouaRanduri(textRand(p1), p2),
                      DouaRanduri(textRand(d.instanta), d.sectie),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: etichetaStadiu(d.stadiuProcesual),
                      ),
                      DouaRanduri(
                        textRand(dataScurta(ultima?.data)),
                        ultima?.solutie.isNotEmpty == true
                            ? ultima!.solutie
                            : null,
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 16),
                          // Pe ecrane mai înguste butonul se micșorează
                          // întreg, nu se rupe textul.
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Buton(
                              urmarit ? 'Urmărit' : 'Urmărește',
                              icon: urmarit ? Icons.check : Icons.add,
                              principal: !urmarit,
                              mic: true,
                              onPressed: () => _comutaUrmarire(d),
                            ),
                          ),
                        ),
                      ),
                    ];
                  }(),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Camp extends StatelessWidget {
  final String eticheta, indiciu;
  final TextEditingController controller;
  final VoidCallback onCauta;
  const _Camp(this.eticheta, this.controller, this.indiciu, this.onCauta);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        eticheta,
        style: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: D.textMediu,
        ),
      ),
      const SizedBox(height: 6),
      TextField(
        controller: controller,
        onSubmitted: (_) => onCauta(),
        style: const TextStyle(fontSize: 14),
        decoration: _decor(indiciu),
      ),
    ],
  );
}

class _Alegere extends StatelessWidget {
  final String eticheta, valoare;
  final VoidCallback onTap;
  const _Alegere(this.eticheta, this.valoare, this.onTap);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        eticheta,
        style: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: D.textMediu,
        ),
      ),
      const SizedBox(height: 6),
      InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: InputDecorator(
          decoration: _decor(null)
              .copyWith(suffixIcon: const Icon(Icons.expand_more, size: 20)),
          child: Text(
            valoare,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14),
          ),
        ),
      ),
    ],
  );
}

InputDecoration _decor(String? indiciu) => InputDecoration(
  hintText: indiciu,
  hintStyle: const TextStyle(color: Color(0xFF9CA3AF)),
  isDense: true,
  filled: true,
  fillColor: Colors.white,
  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(9),
    borderSide: const BorderSide(color: D.linie),
  ),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(9),
    borderSide: const BorderSide(color: D.linie),
  ),
  focusedBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(9),
    borderSide: const BorderSide(color: D.navy, width: 1.5),
  ),
);
