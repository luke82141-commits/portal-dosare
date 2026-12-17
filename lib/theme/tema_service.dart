import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_theme.dart';

/// Tema de zi / de noapte. Alegerea se salvează (pe site, și pe cont);
/// fără alegere, urmează setarea telefonului sau a calculatorului.
class TemaService extends ChangeNotifier with WidgetsBindingObserver {
  TemaService._();
  static final TemaService instance = TemaService._();

  static const _cheie = 'tema_v1';

  /// null = ca sistemul; true = noapte; false = zi.
  bool? _alegere;
  bool? get alegere => _alegere;

  bool get noapte => temaNoapte;

  bool _ascult = false;

  Future<void> incarca() async {
    final prefs = await SharedPreferences.getInstance();
    _alegere = switch (prefs.getString(_cheie)) {
      'noapte' => true,
      'zi' => false,
      _ => null,
    };
    if (!_ascult) {
      _ascult = true;
      WidgetsBinding.instance.addObserver(this);
    }
    _aplica();
  }

  /// Butonul soare/lună: trece la tema cealaltă și ține minte alegerea.
  Future<void> comuta() => alege(!temaNoapte);

  Future<void> alege(bool? noapte) async {
    _alegere = noapte;
    _aplica();
    final prefs = await SharedPreferences.getInstance();
    if (noapte == null) {
      await prefs.remove(_cheie);
    } else {
      await prefs.setString(_cheie, noapte ? 'noapte' : 'zi');
    }
  }

  @override
  void didChangePlatformBrightness() {
    if (_alegere == null) _aplica();
  }

  void _aplica() {
    final sistem =
        SchedulerBinding.instance.platformDispatcher.platformBrightness ==
        Brightness.dark;
    final nou = _alegere ?? sistem;
    if (nou == temaNoapte) return;
    temaNoapte = nou;
    notifyListeners();
  }
}

/// Redesenează tot arborele când se schimbă tema: culorile se citesc la
/// desen, iar widgeturile rămân pe loc (ecranul deschis, textul scris).
class ReconstruiesteLaTema extends StatefulWidget {
  final Widget child;
  const ReconstruiesteLaTema({super.key, required this.child});

  @override
  State<ReconstruiesteLaTema> createState() => _ReconstruiesteLaTemaState();
}

class _ReconstruiesteLaTemaState extends State<ReconstruiesteLaTema> {
  @override
  void initState() {
    super.initState();
    TemaService.instance.addListener(_schimbat);
  }

  @override
  void dispose() {
    TemaService.instance.removeListener(_schimbat);
    super.dispose();
  }

  void _schimbat() {
    void marcheaza(Element e) {
      e.markNeedsBuild();
      e.visitChildren(marcheaza);
    }

    (context as Element).visitChildren(marcheaza);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
