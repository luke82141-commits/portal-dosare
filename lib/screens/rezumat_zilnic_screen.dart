import 'package:flutter/material.dart';

import '../desktop/rezumat_desktop.dart';
import '../desktop/stil.dart' show D, temaNoapte;
import '../models/dosar_model.dart';
import '../services/biblioteca_service.dart';
import '../services/client_service.dart';
import '../services/monitor_oficial_service.dart';
import '../services/pro_service.dart';
import '../services/rezumat_service.dart';
import '../services/sursa_legislatie_mo.dart';
import '../services/termene_procedurale_service.dart';
import '../theme/app_theme.dart';
import 'calculator_termene_screen.dart' show CalculatorTermeneScreen;
import 'dosar_detaliu_screen.dart';
import 'monitor_oficial_screen.dart';

/// „Rezumatul zilnic” (Pro): ce e azi și în următoarea zi lucrătoare, ce s-a
/// schimbat și ce termene procedurale expiră, plus setările notificării.
class RezumatZilnicScreen extends StatefulWidget {
  /// Momentul pentru care se arată rezumatul (în teste).
  final DateTime? acum;

  const RezumatZilnicScreen({super.key, this.acum});

  @override
  State<RezumatZilnicScreen> createState() => _RezumatZilnicScreenState();
}

/// Rezumatul zilnic pe telefon (macheta 30, pe o coloană): ziua cu cifrele,
/// termenele, ce s-a schimbat, Monitorul Oficial și termenele procedurale.
class _RezumatZilnicScreenState extends State<RezumatZilnicScreen> {
  final _mo = MonitorOficialService.instance;

  DateTime get _acum => widget.acum ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    ProService.instance.incarca();
    RezumatService.instance.incarca();
    TermeneProceduraleService.instance.incarca();
    ClientService.instance.incarca();
    _mo.sursa ??= SursaLegislatieMO();
    _mo.incarca().then((_) async {
      final a = _acum;
      try {
        await _mo.aduce(DateTime(a.year, a.month, a.day - 1), acum: a);
      } catch (_) {}
    });
  }

  Future<void> _alegeOra() async {
    final s = RezumatService.instance;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: s.ora, minute: s.minut),
      helpText: 'Ora rezumatului',
    );
    if (t == null) return;
    s
      ..ora = t.hour
      ..minut = t.minute;
    await s.salveaza();
  }

  void _deschide(Widget ecran) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => ecran));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Rezumatul zilnic')),
      body: ListenableBuilder(
        listenable: Listenable.merge([
          ProService.instance,
          RezumatService.instance,
          BibliotecaService.instance,
          TermeneProceduraleService.instance,
          ClientService.instance,
          _mo,
        ]),
        builder: (context, _) {
          if (!ProService.instance.activ) return const _Blocat();
          final setari = RezumatService.instance;
          final acum = _acum;
          final r = construiesteRezumat(
            BibliotecaService.instance.urmarite,
            TermeneProceduraleService.instance.termene,
            acum: acum,
          );
          final peDosar = actualizariPeDosar(r.actualizari);
          final ziMo = ziMonitorRezumat(acum, _mo.acteDin);
          final acteMo = ziMo == null ? const <ActPublicat>[] : _mo.acteDin(ziMo)!;
          final gasite = potriveste(acteMo, _mo.domeniiActive);
          String doua(int n) => n.toString().padLeft(2, '0');
          void dosar(Dosar d) => _deschide(DosarDetaliuScreen(dosar: d));
          void mo() => _deschide(const MonitorOficialScreen());
          void calculator() => _deschide(const CalculatorTermeneScreen());

          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 28),
            children: [
              RezumatBanda(
                ingust: true,
                zi: r.zi,
                salut: 'Bună dimineața.',
                activ: setari.activ,
                ora: '${doua(setari.ora)}:${doua(setari.minut)}',
                onActiv: (v) {
                  setari.activ = v;
                  setari.salveaza();
                },
                onOra: _alegeOra,
                cifre: [
                  (
                    Icons.balance_rounded,
                    D.navy,
                    D.soft,
                    r.azi.length,
                    r.azi.length == 1 ? 'termen azi' : 'termene azi',
                    null,
                  ),
                  (
                    Icons.auto_awesome_rounded,
                    D.verde,
                    temaNoapte ? const Color(0xFF0F2E22) : const Color(0xFFE9F8F1),
                    peDosar.length,
                    peDosar.length == 1 ? 'dosar cu noutăți' : 'dosare cu noutăți',
                    null,
                  ),
                  (
                    Icons.hourglass_bottom_rounded,
                    D.rosu,
                    temaNoapte ? const Color(0xFF3A1717) : const Color(0xFFFDECEB),
                    r.procedurale.length,
                    r.procedurale.length == 1 ? 'termen procedural' : 'termene procedurale',
                    calculator,
                  ),
                  (
                    Icons.menu_book_rounded,
                    temaNoapte ? const Color(0xFFF2CF7C) : const Color(0xFF9A6D12),
                    temaNoapte ? const Color(0xFF33280F) : const Color(0xFFFBF2DC),
                    gasite.length,
                    gasite.length == 1 ? 'act nou pe domenii' : 'acte noi pe domenii',
                    mo,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              RezumatTermene(r: r, onDosar: dosar),
              const SizedBox(height: 14),
              RezumatSchimbari(grupe: peDosar, acum: acum, onDosar: dosar),
              const SizedBox(height: 14),
              RezumatMonitor(
                zi: ziMo,
                acum: acum,
                acte: acteMo,
                gasite: gasite,
                areDomenii: _mo.areDomenii,
                onToate: mo,
              ),
              if (r.procedurale.isNotEmpty) ...[
                const SizedBox(height: 14),
                RezumatProcedurale(r.procedurale, onCalculator: calculator),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Blocat extends StatelessWidget {
  const _Blocat();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.workspace_premium_outlined, size: 48, color: AppColors.accent),
            const SizedBox(height: 12),
            const Text(
              'Disponibil în Portal Dosare Pro',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'În fiecare dimineață, termenele zilei și ce s-a schimbat în dosare.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
