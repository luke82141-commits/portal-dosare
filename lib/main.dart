import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'screens/home_screen.dart';
import 'services/clasare_service.dart';
import 'services/monitorizare_service.dart';
import 'theme/app_theme.dart';
import 'theme/tema_service.dart';
import 'cont/cont_mobil.dart';
import 'widgets/inchide_tastatura.dart';

void main() async {
  // Obligatoriu înainte de orice operație cu pluginuri.
  WidgetsFlutterBinding.ensureInitialized();

  // Notificările și verificarea periodică din fundal. O eroare aici nu
  // trebuie să împiedice pornirea aplicației.
  try {
    await MonitorizareService.instance.porneste();
  } catch (e) {
    debugPrint('Monitorizarea dosarelor nu a putut fi pornită: $e');
  }

  try {
    await TemaService.instance.incarca();
    await ClasareService.instance.incarca();
  } catch (e) {
    debugPrint('Tema nu a putut fi citită: $e');
  }

  try {
    await ContMobil.instance.incarca();
    ContMobil.instance.pornesteAutomat();
  } catch (e) {
    debugPrint('Contul nu a putut fi citit: $e');
  }

  runApp(const ReconstruiesteLaTema(child: LegalManagementApp()));
}

class LegalManagementApp extends StatelessWidget {
  const LegalManagementApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Portal Dosare',
      theme: construiesteTema(),
      scrollBehavior: const FaraIntindere(),
      home: const HomeScreen(),
      // Tastatura se închide la o atingere în afara câmpului sau la derulare.
      builder: (context, child) => InchideTastatura(child: child!),
      debugShowCheckedModeBanner: false,
      // Calendarele și dialogurile sistemului în română (zi/lună/an, luni prima).
      locale: const Locale('ro', 'RO'),
      supportedLocales: const [Locale('ro', 'RO')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    );
  }
}

/// Oprește efectul de „întindere” al Android 12+ când o listă e trasă peste
/// capăt (deforma textul). Listele se opresc pur și simplu la margine.
class FaraIntindere extends MaterialScrollBehavior {
  const FaraIntindere();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) =>
      child;
}
