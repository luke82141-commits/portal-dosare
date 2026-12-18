import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:home_widget/home_widget.dart';

import '../cont/cont_mobil.dart';
import '../services/biblioteca_service.dart';
import '../services/calendar_sync_service.dart';
import '../services/client_service.dart';
import '../services/culori_service.dart';
import '../services/monitorizare_service.dart';
import '../services/parti_urmarite_service.dart';
import '../services/pro_service.dart';
import '../services/widget_service.dart';
import 'calendar_screen.dart';
import 'cautare_screen.dart';
import 'dosar_detaliu_screen.dart';
import 'dosare_selectie_screen.dart';
import 'legislatie_screen.dart';
import 'monitor_oficial_screen.dart';
import 'monitorizate_screen.dart';
import 'notificari_screen.dart';
import 'rezumat_zilnic_screen.dart';
import 'widgeturi_screen.dart';
import '../desktop/shell_desktop.dart';
import '../desktop/stil.dart';
import '../widgets/meniu_utilitati.dart';

/// Cadrul aplicației: Căutare, Urmărite, Calendar, Legislație și Notificări, cu bara de
/// navigare jos (Figma: „Bară navigare”). Ultima filă a barei deschide „Utilități”.
///
/// Bara nu dispare niciodată, ca utilizatorul să știe mereu unde se află:
/// - ecranele deschise din file sau din Utilități se deschid într-un navigator
///   propriu, deasupra barei, așa că bara rămâne și acolo;
/// - la derularea în jos bara doar se micșorează (rămân iconițele), iar la
///   derularea în sus își revine.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  static const _filaCautare = 0;
  static const _filaNotificari = 4;

  final _tab = ValueNotifier<int>(0);
  bool _baraStransa = false;

  /// Navigatorul din spatele barei: ecranele deschise din file și din
  /// Utilități ajung aici, deci bara rămâne vizibilă sub ele.
  final _navigator = GlobalKey<NavigatorState>();
  late final _observator = _ObservatorEcrane(_laSchimbareEcran);

  /// Este deschis (cel puțin) un ecran peste file.
  bool _ecranDeschis = false;

  /// Ecranul deschis a pornit din Utilități: fila „Utilități” apare aleasă.
  bool _dinUtilitati = false;

  void _laSchimbareEcran(Route<dynamic> ruta, {required bool adaugata}) {
    if (adaugata && (ruta.settings.name?.startsWith(rutaUtilitati) ?? false)) {
      _dinUtilitati = true;
    }
    // Observatorul e chemat chiar în timpul navigării; starea barei se
    // actualizează după cadrul curent.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final deschis = _navigator.currentState?.canPop() ?? false;
      setState(() {
        _ecranDeschis = deschis;
        if (!deschis) _dinUtilitati = false;
        // Un ecran nou pornește cu bara întreagă.
        _baraStransa = false;
      });
    });
  }

  /// Închide ecranele deschise peste file.
  void _inapoiLaFile() => _navigator.currentState?.popUntil((r) => r.isFirst);

  /// Deschide un ecran deasupra barei, în locul celui deschis acum.
  void _deschideEcran(Widget ecran) {
    final navigator = _navigator.currentState;
    if (navigator == null) return;
    navigator.popUntil((r) => r.isFirst);
    navigator.push(MaterialPageRoute(builder: (_) => ecran));
  }

  void _strangeBara(bool strans) {
    if (_baraStransa != strans) setState(() => _baraStransa = strans);
  }

  bool _laDerulare(UserScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    if (n.direction == ScrollDirection.reverse && n.metrics.extentAfter > 0) {
      _strangeBara(true);
    } else if (n.direction == ScrollDirection.forward) {
      _strangeBara(false);
    }
    return false;
  }

  void _alegeFila(int i) {
    _inapoiLaFile();
    _tab.value = i;
    setState(() => _baraStransa = false);
  }

  /// Ecranele filelor, create o singură dată (își păstrează starea).
  late final List<Widget> _ecraneFile = [
    CautareScreen(
      cereriCautare: _cereriCautare,
    ),
    const MonitorizateScreen(),
    const CalendarScreen(),
    const LegislatieScreen(),
    const NotificariScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    MonitorizareService.instance.deschideBiblioteca.addListener(_laNotificare);
    MonitorizareService.instance.deschideRezumat.addListener(_laRezumat);
    MonitorizareService.instance.deschideMonitorOficial.addListener(
      _laMonitorOficial,
    );
    _laNotificare();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _laRezumat();
      _laMonitorOficial();
    });
    _actualizeaza();
    BibliotecaService.instance.addListener(_programeazaWidgeturi);
    ProService.instance.addListener(_programeazaWidgeturi);
    if (!kIsWeb && Platform.isAndroid) {
      HomeWidget.initiallyLaunchedFromHomeWidget().then(_dinWidget);
      _clicuriWidget = HomeWidget.widgetClicked.listen(_dinWidget);
    }
  }

  StreamSubscription<Uri?>? _clicuriWidget;
  Timer? _temporizatorWidgeturi;

  /// Orice schimbare în bibliotecă (citit, adăugat, șters) ajunge și pe
  /// widgeturi, adunată într-o singură actualizare.
  void _programeazaWidgeturi() {
    _temporizatorWidgeturi?.cancel();
    _temporizatorWidgeturi = Timer(
      const Duration(seconds: 2),
      actualizeazaWidgeturi,
    );
  }

  /// Atingerea unui widget: portaldosare://termene, ://actualizari,
  /// ://dosar?cheie=… sau ://widgeturi (widgetul blocat).
  Future<void> _dinWidget(Uri? uri) async {
    if (uri == null) return;
    // La pornirea din widget biblioteca poate fi încă necitită.
    if (uri.host == 'dosar') await BibliotecaService.instance.incarca();
    if (!mounted) return;
    final Widget? ecran = switch (uri.host) {
      'termene' => const DosareSelectieScreen(selectie: SelectieDosare.termene),
      'actualizari' => const DosareSelectieScreen(
        selectie: SelectieDosare.actualizari,
      ),
      'widgeturi' => const WidgeturiScreen(),
      'dosar' => () {
        final cheie = uri.queryParameters['cheie'];
        for (final s in BibliotecaService.instance.dosare) {
          if (s.dosar.cheie == cheie) return DosarDetaliuScreen(dosar: s.dosar);
        }
        return null;
      }(),
      _ => null,
    };
    if (ecran == null) return;
    _deschideEcran(ecran);
  }

  /// Apăsările lupei rotunde, ascultate de ecranul Căutare.
  final _cereriCautare = ValueNotifier<int>(0);

  @override
  void dispose() {
    _cereriCautare.dispose();
    _tab.dispose();
    _clicuriWidget?.cancel();
    _temporizatorWidgeturi?.cancel();
    BibliotecaService.instance.removeListener(_programeazaWidgeturi);
    ProService.instance.removeListener(_programeazaWidgeturi);
    WidgetsBinding.instance.removeObserver(this);
    MonitorizareService.instance.deschideBiblioteca.removeListener(
      _laNotificare,
    );
    MonitorizareService.instance.deschideRezumat.removeListener(_laRezumat);
    MonitorizareService.instance.deschideMonitorOficial.removeListener(
      _laMonitorOficial,
    );
    super.dispose();
  }

  // Verificarea din fundal scrie direct pe disc, deci la revenirea în
  // aplicație biblioteca trebuie recitită.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _actualizeaza();
  }

  Future<void> _actualizeaza() async {
    try {
      await BibliotecaService.instance.incarca();
      await CuloriDosareService.instance.incarca();
      await CalendarSyncService.instance.incarca();
      await PartiUrmariteService.instance.incarca();
      await ProService.instance.incarca();
      await ClientService.instance.incarca();
      // Pe telefon, cu cont Google: întâi aducem ce s-a schimbat pe site.
      await ContMobil.instance.sincronizeaza();
      final monitorizare = MonitorizareService.instance;
      // Cu foarte multe dosare, o deschidere la 15 minute ar trimite sute de
      // cereri: peste plafon verificăm la deschidere cel mult o dată pe oră.
      final multe = BibliotecaService.instance.numereUrmarite.length > plafonDosare;
      if (await monitorizare.eTimpulPentruVerificare(
        interval: multe
            ? const Duration(hours: 1)
            : const Duration(minutes: 15),
      )) {
        await monitorizare.verificaToate();
      }
      // Termenele noi apărute pe portal ajung și în calendarul ales.
      final sync = CalendarSyncService.instance;
      if (sync.configurat) {
        await sync.trimite([
          for (final s in BibliotecaService.instance.dosare) s.dosar,
        ]);
      }
    } catch (e) {
      // Fără rețea la pornire: rămân datele salvate, iar verificarea din
      // fundal reîncearcă.
      debugPrint('Verificarea la pornire a eșuat: $e');
    }
  }

  /// Aplicația deschisă dintr-o notificare sare direct la Notificări.
  /// Atingerea rezumatului zilnic deschide ecranul lui.
  void _laRezumat() {
    final semnal = MonitorizareService.instance.deschideRezumat;
    if (!semnal.value || !mounted) return;
    semnal.value = false;
    _deschideEcran(const RezumatZilnicScreen());
  }

  /// O alertă din Monitorul Oficial deschide ecranul lui.
  void _laMonitorOficial() {
    final semnal = MonitorizareService.instance.deschideMonitorOficial;
    if (!semnal.value || !mounted) return;
    semnal.value = false;
    _deschideEcran(const MonitorOficialScreen());
  }

  void _laNotificare() {
    final semnal = MonitorizareService.instance.deschideBiblioteca;
    if (!semnal.value) return;
    semnal.value = false;
    if (mounted) _alegeFila(_filaNotificari);
  }

  static const _inaltimeMare = 80.0;
  static const _inaltimeMica = 56.0;

  static const _file = [
    (Icons.search, Icons.search, 'Căutare'),
    // „Monitorizate” nu încape pe o filă din șase și se rupea în două.
    (Icons.bookmark_border, Icons.bookmark, 'Urmărite'),
    (Icons.calendar_month_outlined, Icons.calendar_month, 'Calendar'),
    (Icons.menu_book_outlined, Icons.menu_book, 'Legislație'),
    (Icons.notifications_none, Icons.notifications, 'Notificări'),
  ];

  @override
  Widget build(BuildContext context) {
    // Pe site, la un ecran lat: aspectul de site (meniu lateral, tabele).
    if (kIsWeb && MediaQuery.sizeOf(context).width >= D.latimeMinima) {
      return const ShellDesktop();
    }
    return ListenableBuilder(
      listenable: BibliotecaService.instance,
      builder: (context, _) {
        final necitite = BibliotecaService.instance.totalNecitite;
        Widget iconita(IconData icon, int fila) => fila == _filaNotificari
            ? Badge(
                isLabelVisible: necitite > 0,
                label: Text('$necitite'),
                child: Icon(icon),
              )
            : Icon(icon);

        final tab = _tab.value;
        // Pe un ecran deschis din Utilități e aleasă fila „Utilități”.
        final aleasa = _ecranDeschis && _dinUtilitati ? _file.length : tab;
        final lupa = _baraStransa && !_ecranDeschis && tab == _filaCautare;

        return Scaffold(
          body: NotificationListener<UserScrollNotification>(
            onNotification: _laDerulare,
            // „Înapoi” (Android) închide întâi ecranul deschis peste file.
            child: PopScope(
              canPop: !_ecranDeschis,
              onPopInvokedWithResult: (closed, _) {
                if (!closed) _navigator.currentState?.maybePop();
              },
              child: Navigator(
                key: _navigator,
                observers: [_observator],
                onGenerateRoute: (_) => MaterialPageRoute(
                  builder: (_) => ValueListenableBuilder<int>(
                    valueListenable: _tab,
                    builder: (_, tab, _) =>
                        IndexedStack(index: tab, children: _ecraneFile),
                  ),
                ),
              ),
            ),
          ),
          // Pe Căutare, cu bara micșorată, lupa rotundă pornește căutarea
          // (butonul „Caută” al formularului rămâne mai sus, ascuns).
          floatingActionButton: AnimatedScale(
            scale: lupa ? 1 : 0,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutBack,
            child: FloatingActionButton(
              tooltip: 'Caută',
              onPressed: lupa ? () => _cereriCautare.value++ : null,
              child: const Icon(Icons.search),
            ),
          ),
          // Micșorată, bara păstrează doar iconițele; nu dispare niciodată.
          bottomNavigationBar: TweenAnimationBuilder<double>(
            tween: Tween(end: _baraStransa ? _inaltimeMica : _inaltimeMare),
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            builder: (context, inaltime, _) => NavigationBar(
              height: inaltime,
              selectedIndex: aleasa,
              labelBehavior: _baraStransa
                  ? NavigationDestinationLabelBehavior.alwaysHide
                  : NavigationDestinationLabelBehavior.onlyShowSelected,
              onDestinationSelected: (i) {
                if (i == _file.length) {
                  final navigator = _navigator.currentState;
                  if (navigator != null) {
                    deschideUtilitati(context, navigator: navigator);
                  }
                } else if (i == tab && _ecranDeschis && !_dinUtilitati) {
                  // Atingerea filei curente închide ecranul deschis din ea.
                  _inapoiLaFile();
                } else {
                  _alegeFila(i);
                }
              },
              destinations: [
                for (final (i, f) in _file.indexed)
                  NavigationDestination(
                    icon: iconita(f.$1, i),
                    selectedIcon: iconita(f.$2, i),
                    label: f.$3,
                  ),
                const NavigationDestination(
                  icon: Icon(Icons.widgets_outlined),
                  selectedIcon: Icon(Icons.widgets),
                  label: 'Utilități',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Anunță cadrul aplicației când se deschide sau se închide un ecran peste file.
class _ObservatorEcrane extends NavigatorObserver {
  final void Function(Route<dynamic> ruta, {required bool adaugata})
  laSchimbare;

  _ObservatorEcrane(this.laSchimbare);

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      laSchimbare(route, adaugata: true);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      laSchimbare(route, adaugata: false);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      laSchimbare(route, adaugata: false);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (newRoute != null) laSchimbare(newRoute, adaugata: true);
  }
}
