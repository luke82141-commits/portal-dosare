import 'package:flutter/material.dart';

import '../models/dosar_model.dart';
import '../screens/backup_screen.dart';
import '../widgets/comutator_tema.dart';
import '../screens/excel_screen.dart';
import '../screens/instante_screen.dart';
import '../screens/legislatie_screen.dart';
import '../screens/parti_urmarite_screen.dart';
import '../screens/sugestie_screen.dart';
import '../services/biblioteca_service.dart';
import '../services/cautari_recente_service.dart';
import '../services/monitorizare_service.dart';
import '../web/cont.dart';
import '../widgets/dosar_iccj.dart';
import 'acasa_desktop.dart';
import 'cautare_desktop.dart';
import 'dosar_desktop.dart';
import 'stil.dart';
import 'calculator_desktop.dart';
import 'clasare_desktop.dart';
import 'monitor_oficial_desktop.dart';
import 'calendar_desktop.dart';
import 'notificari_desktop.dart';
import 'statistici_desktop.dart';
import 'urmarite_desktop.dart';
import 'rapoarte_desktop.dart';
import 'rezumat_desktop.dart';

enum Sectiune {
  acasa('Acasă', Icons.home_outlined),
  cautare('Căutare', Icons.search),
  urmarite('Dosare urmărite', Icons.bookmark_border),
  calendar('Calendar', Icons.calendar_today_outlined),
  legislatie('Legislație', Icons.menu_book_outlined),
  notificari('Notificări', Icons.notifications_none),
  instante('Instanțe', Icons.account_balance_outlined),
  parti('Părți urmărite', Icons.person_search_outlined),
  calculator('Calculator termene', Icons.calculate_outlined),
  clasare('Clasare', Icons.inventory_2_outlined),
  iccj('Dosar la Înalta Curte', Icons.gavel_outlined),
  rezumat('Rezumatul zilnic', Icons.wb_sunny_outlined),
  monitorOficial('Monitorul Oficial', Icons.newspaper_outlined),
  rapoarte('Rapoarte', Icons.description_outlined),
  statistici('Statistici', Icons.bar_chart),
  excel('Situația în Excel', Icons.table_chart_outlined),
  sugestie('Trimite o sugestie', Icons.lightbulb_outline);

  final String eticheta;
  final IconData icon;
  const Sectiune(this.eticheta, this.icon);
}

const _principale = [
  Sectiune.acasa,
  Sectiune.cautare,
  Sectiune.urmarite,
  Sectiune.calendar,
  Sectiune.notificari,
];
const _unelte = [
  Sectiune.instante,
  Sectiune.parti,
  Sectiune.calculator,
  Sectiune.clasare,
  Sectiune.iccj,
];
// Fostele funcții „Pro”: acum toate disponibile, tot sub „Unelte”.
const _pro = [
  Sectiune.legislatie,
  Sectiune.rezumat,
  Sectiune.monitorOficial,
  Sectiune.rapoarte,
  Sectiune.statistici,
  Sectiune.excel,
];

/// Navigarea în versiunea pentru calculator, la îndemâna paginilor.
class NavigareDesktop extends InheritedWidget {
  final void Function(Sectiune s) mergiLa;
  final void Function(CautareRecenta c) cauta;
  final Future<void> Function(Dosar d) deschideDosar;

  const NavigareDesktop({
    super.key,
    required this.mergiLa,
    required this.cauta,
    required this.deschideDosar,
    required super.child,
  });

  static NavigareDesktop of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<NavigareDesktop>()!;

  static NavigareDesktop? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<NavigareDesktop>();

  @override
  bool updateShouldNotify(NavigareDesktop old) => false;
}

/// Cadrul aplicației pe ecran lat: meniu în stânga, căutare sus, pagina în
/// rest. Paginile principale sunt făcute pentru calculator; celelalte
/// (ecranele de pe telefon) se deschid centrate, fără să se lățească.
class ShellDesktop extends StatefulWidget {
  const ShellDesktop({super.key});

  @override
  State<ShellDesktop> createState() => _ShellDesktopState();
}

class _ShellDesktopState extends State<ShellDesktop> {
  final _navigator = GlobalKey<NavigatorState>();
  Sectiune _sectiune = Sectiune.acasa;
  CautareRecenta? _cautare;
  int _versiuneCautare = 0;
  bool _verifica = false;

  Widget _pagina(Sectiune s) => switch (s) {
    Sectiune.acasa => const AcasaDesktop(),
    Sectiune.cautare => CautareDesktop(key: ValueKey(_versiuneCautare), initiala: _cautare),
    Sectiune.urmarite => const UrmariteDesktop(),
    Sectiune.calendar => const CalendarDesktop(),
    Sectiune.legislatie => const _Centrat(LegislatieScreen(), latime: 1100),
    Sectiune.notificari => const NotificariDesktop(),
    Sectiune.instante => const _Centrat(InstanteScreen()),
    Sectiune.parti => const _Centrat(PartiUrmariteScreen()),
    Sectiune.calculator => const CalculatorDesktop(),
    Sectiune.clasare => const ClasareDesktop(),
    Sectiune.rezumat => const RezumatDesktop(),
    Sectiune.monitorOficial => const MonitorOficialDesktop(),
    Sectiune.rapoarte => const RapoarteDesktop(),
    Sectiune.statistici => const StatisticiDesktop(),
    Sectiune.excel => const _Centrat(ExcelScreen()),
    Sectiune.sugestie => const _Centrat(SugestieScreen()),
    Sectiune.iccj => const SizedBox(),
  };

  void _mergiLa(Sectiune s) {
    if (s == Sectiune.iccj) {
      final messenger = ScaffoldMessenger.of(context);
      adaugaDosarIccj(_navigator.currentContext ?? context).then((m) {
        if (m != null) messenger.showSnackBar(SnackBar(content: Text(m)));
      });
      return;
    }
    _deschise.clear();
    setState(() => _sectiune = s);
    _navigator.currentState?.pushAndRemoveUntil(
      PageRouteBuilder(
        settings: RouteSettings(name: s.name),
        pageBuilder: (_, _, _) => _pagina(s),
        transitionDuration: Duration.zero,
      ),
      (_) => false,
    );
  }

  void _cauta(CautareRecenta c) {
    _cautare = c;
    _versiuneCautare++;
    _mergiLa(Sectiune.cautare);
  }

  /// Dosarele deschise unul din altul, ca butonul „Înapoi” să spună unde duce.
  final _deschise = <String>[];

  Future<void> _deschideDosar(Dosar d) async {
    final nav = _navigator.currentState;
    if (nav == null) return;
    final inapoi = _deschise.isEmpty ? _sectiune.eticheta : 'dosarul ${_deschise.last}';
    _deschise.add(d.numar);
    try {
      await nav.push(
        MaterialPageRoute(
          builder: (_) => DosarDesktop(dosar: d, inapoi: inapoi),
        ),
      );
    } finally {
      if (_deschise.isNotEmpty) _deschise.removeLast();
    }
  }

  Future<void> _verificaAcum() async {
    if (_verifica) return;
    setState(() => _verifica = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final r = await MonitorizareService.instance.verificaToate();
      final cu = r.where((x) => x.schimbari.isNotEmpty).length;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            cu == 0
                ? 'Am verificat dosarele. Nicio schimbare.'
                : 'Am verificat dosarele. $cu au schimbări.',
          ),
        ),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Portalurile nu răspund acum. Încearcă din nou.')),
      );
    } finally {
      if (mounted) setState(() => _verifica = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: temaDesktop(Theme.of(context)),
      child: NavigareDesktop(
        mergiLa: _mergiLa,
        cauta: _cauta,
        deschideDosar: _deschideDosar,
        child: Scaffold(
          backgroundColor: D.fundal,
          body: Row(
            children: [
              _MeniuLateral(aleasa: _sectiune, onAlege: _mergiLa),
              VerticalDivider(width: 1, color: D.linie),
              Expanded(
                child: Column(
                  children: [
                    _BaraSus(
                      onCauta: _cauta,
                      onVerifica: _verificaAcum,
                      seVerifica: _verifica,
                      onNotificari: () => _mergiLa(Sectiune.notificari),
                    ),
                    Expanded(
                      child: Navigator(
                        key: _navigator,
                        onGenerateRoute: (_) => PageRouteBuilder(
                          pageBuilder: (_, _, _) => _pagina(_sectiune),
                          transitionDuration: Duration.zero,
                        ),
                      ),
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

/// Un ecran de pe telefon, pe calculator: centrat, cu lățime limitată.
class _Centrat extends StatelessWidget {
  final Widget ecran;
  final double latime;
  const _Centrat(this.ecran, {this.latime = 920});

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: D.fundal,
    child: Center(
      child: Container(
        constraints: BoxConstraints(maxWidth: latime),
        margin: const EdgeInsets.symmetric(vertical: 20),
        decoration: BoxDecoration(
          border: Border.all(color: D.linie),
          borderRadius: BorderRadius.circular(14),
        ),
        clipBehavior: Clip.antiAlias,
        child: ecran,
      ),
    ),
  );
}

class _MeniuLateral extends StatelessWidget {
  final Sectiune aleasa;
  final void Function(Sectiune) onAlege;
  const _MeniuLateral({required this.aleasa, required this.onAlege});

  @override
  Widget build(BuildContext context) {
    Widget sectiune(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(12, 18, 12, 6),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          letterSpacing: 0.9,
          fontWeight: FontWeight.w600,
          color: D.gri,
        ),
      ),
    );
    return Container(
      width: 248,
      color: D.panou,
      padding: const EdgeInsets.fromLTRB(14, 20, 14, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 4, 10, 20),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.asset(
                    'assets/logo.png',
                    width: 32,
                    height: 32,
                    errorBuilder: (_, _, _) => Icon(Icons.balance, color: D.navy),
                  ),
                ),
                const SizedBox(width: 10),
                const Text(
                  'Portal Dosare',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: BibliotecaService.instance,
              builder: (context, _) {
                final b = BibliotecaService.instance;
                int? numar(Sectiune s) => switch (s) {
                  Sectiune.urmarite => b.numereUrmarite.isEmpty ? null : b.numereUrmarite.length,
                  Sectiune.notificari => b.totalNecitite == 0 ? null : b.totalNecitite,
                  _ => null,
                };
                Widget element(Sectiune s) =>
                    _ElementMeniu(s, aleasa: s == aleasa, numar: numar(s), onTap: () => onAlege(s));
                return ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    ..._principale.map(element),
                    sectiune('UNELTE'),
                    ..._unelte.map(element),
                    ..._pro.map(element),
                  ],
                );
              },
            ),
          ),
          _ContulMeu(onSugestie: () => onAlege(Sectiune.sugestie)),
        ],
      ),
    );
  }
}

class _ElementMeniu extends StatelessWidget {
  final Sectiune s;
  final bool aleasa;
  final int? numar;
  final VoidCallback onTap;
  const _ElementMeniu(this.s, {required this.aleasa, this.numar, required this.onTap});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 2),
    child: Material(
      color: aleasa ? D.soft : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(
            children: [
              Icon(s.icon, size: 19, color: aleasa ? D.navy : D.iconMeniu),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  s.eticheta,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: aleasa ? D.navy : D.textMediu,
                  ),
                ),
              ),
              if (numar != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                  decoration: BoxDecoration(
                    color: D.buton,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$numar',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _ContulMeu extends StatelessWidget {
  final VoidCallback onSugestie;
  const _ContulMeu({required this.onSugestie});

  @override
  Widget build(BuildContext context) {
    final nume = ContWeb.nume;
    final email = ContWeb.email ?? '';
    final afisat = (nume == null || nume.isEmpty) ? email : nume;
    final initiale = afisat
        .split(RegExp(r'[\s@.]+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: D.linie)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: PopupMenuButton<String>(
        tooltip: 'Contul tău',
        position: PopupMenuPosition.over,
        onSelected: (v) async {
          if (v == 'sugestie') onSugestie();
          if (v == 'backup' && context.mounted) {
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BackupScreen()));
          }
          if (v == 'iesire') {
            final sigur = await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                title: const Text('Ieși din cont?'),
                content: const Text(
                  'Datele rămân salvate pe cont și le regăsești când intri din nou. '
                  'Din acest browser se șterg.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(c).pop(false),
                    child: const Text('Renunță'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.of(c).pop(true),
                    child: const Text('Ieși din cont'),
                  ),
                ],
              ),
            );
            if (sigur == true) await ContWeb.iesire();
          }
        },
        itemBuilder: (_) => [
          const PopupMenuItem(value: 'backup', child: Text('Backup și Google Drive')),
          const PopupMenuItem(value: 'sugestie', child: Text('Trimite o sugestie')),
          if (ContWeb.activ) const PopupMenuItem(value: 'iesire', child: Text('Ieși din cont')),
        ],
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: D.buton,
                child: Text(
                  initiale.isEmpty ? '?' : initiale,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      afisat.isEmpty ? 'Contul tău' : afisat,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                    ),
                    if (email.isNotEmpty && afisat != email)
                      Text(email, maxLines: 1, overflow: TextOverflow.ellipsis, style: stilMic),
                  ],
                ),
              ),
              Icon(Icons.unfold_more, size: 18, color: D.textSecundar),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sus: căutarea rapidă (număr de dosar sau nume de parte), „Verifică acum”
/// și clopoțelul cu notificări.
class _BaraSus extends StatefulWidget {
  final void Function(CautareRecenta) onCauta;
  final VoidCallback onVerifica;
  final bool seVerifica;
  final VoidCallback onNotificari;
  const _BaraSus({
    required this.onCauta,
    required this.onVerifica,
    required this.seVerifica,
    required this.onNotificari,
  });

  @override
  State<_BaraSus> createState() => _BaraSusState();
}

/// Un număr de dosar (ex. 1234/299/2026 sau 1234/3/2025/a1).
final numarDosarRegex = RegExp(r'^\d+/\d+/\d{4}(/[a-z0-9.]+)?$', caseSensitive: false);

/// Ce a scris omul în căutarea rapidă: număr de dosar sau nume de parte.
CautareRecenta interpreteazaCautare(String text) {
  final t = text.trim();
  return numarDosarRegex.hasMatch(t) ? CautareRecenta(numar: t) : CautareRecenta(parte: t);
}

class _BaraSusState extends State<_BaraSus> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _trimite() {
    if (_text.text.trim().isEmpty) return;
    widget.onCauta(interpreteazaCautare(_text.text));
    _text.clear();
  }

  @override
  Widget build(BuildContext context) => Container(
    height: 64,
    padding: const EdgeInsets.symmetric(horizontal: 32),
    decoration: BoxDecoration(
      color: D.panou,
      border: Border(bottom: BorderSide(color: D.linie)),
    ),
    child: Row(
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: TextField(
            controller: _text,
            onSubmitted: (_) => _trimite(),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Caută dosar după număr sau nume parte…',
              prefixIcon: const Icon(Icons.search, size: 20),
              filled: true,
              fillColor: D.fundal,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: D.linie),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: D.linie),
              ),
            ),
          ),
        ),
        const Spacer(),
        const ComutatorTema(),
        const SizedBox(width: 12),
        Buton(
          widget.seVerifica ? 'Se verifică…' : 'Verifică acum',
          icon: Icons.refresh,
          mic: true,
          onPressed: widget.seVerifica ? null : widget.onVerifica,
        ),
        const SizedBox(width: 8),
        ListenableBuilder(
          listenable: BibliotecaService.instance,
          builder: (_, _) {
            final n = BibliotecaService.instance.totalNecitite;
            return IconButton(
              tooltip: 'Notificări',
              onPressed: widget.onNotificari,
              icon: Badge(
                isLabelVisible: n > 0,
                smallSize: 8,
                child: const Icon(Icons.notifications_none),
              ),
            );
          },
        ),
      ],
    ),
  );
}
