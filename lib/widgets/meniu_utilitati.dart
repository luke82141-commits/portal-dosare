import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../cont/cont_mobil.dart';
import '../screens/backup_screen.dart';
import '../screens/calculator_termene_screen.dart';
import '../screens/excel_screen.dart';
import '../screens/instante_screen.dart';
import '../screens/lexsnap_screen.dart';
import '../screens/monitor_oficial_screen.dart';
import '../screens/parti_urmarite_screen.dart';
import '../screens/rapoarte_screen.dart';
import '../screens/rezumat_zilnic_screen.dart';
import '../screens/setari_notificari_screen.dart';
import '../screens/statistici_screen.dart';
import '../screens/sugestie_screen.dart';
import '../screens/widgeturi_screen.dart';
import '../theme/app_theme.dart';
import '../web/cont.dart';
import 'comutator_tema.dart';
import 'dosar_iccj.dart';

/// Foaia „Utilități” din bara de jos: unelte folosite mai rar, ținute în afara
/// ecranelor principale. Cele de sub „PRO” vor veni cu abonamentul;
/// în perioada de lansare sunt gratuite pentru toți.
///
/// Foaia acoperă tot ecranul (și bara); unealta aleasă se deschide în
/// [navigator] (cel de deasupra barei, ca bara să rămână vizibilă), în locul
/// ecranului deschis acum.
Future<void> deschideUtilitati(
  BuildContext context, {
  NavigatorState? navigator,
}) => showModalBottomSheet<void>(
  context: context,
  useRootNavigator: true,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (_) => _MeniuUtilitati(navigator ?? Navigator.of(context)),
);

/// Numele (prefixul) rutelor deschise din Utilități, după care bara știe să
/// arate fila „Utilități” aleasă.
const rutaUtilitati = 'utilitati/';

class _MeniuUtilitati extends StatelessWidget {
  final NavigatorState navigator;

  const _MeniuUtilitati(this.navigator);

  void _deschide(BuildContext context, Widget ecran) {
    Navigator.of(context).pop();
    navigator.popUntil((r) => r.isFirst);
    navigator.push(
      MaterialPageRoute(
        settings: RouteSettings(name: '$rutaUtilitati${ecran.runtimeType}'),
        builder: (_) => ecran,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Foaia ocupă aproape tot ecranul: „X” o închide la vedere
            // (pe lângă tragerea în jos și „Înapoi”).
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 4, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Utilități',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Închide',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            if (ContWeb.activ) const _ContulMeu(),
            if (!kIsWeb) const _ContGoogleTelefon(),
            ListTile(
              leading: Icon(
                temaNoapte
                    ? Icons.dark_mode_outlined
                    : Icons.light_mode_outlined,
                color: AppColors.primary,
              ),
              title: const Text('Temă de zi / de noapte'),
              subtitle: const Text('Culori închise, mai odihnitoare seara'),
              trailing: const ComutatorTema(),
            ),
            _Unealta(
              icon: Icons.account_balance,
              titlu: 'Dosar la Înalta Curte',
              text: 'Urmărește un dosar ÎCCJ după număr (actualizat noaptea)',
              onTap: () {
                final messenger = ScaffoldMessenger.of(context);
                Navigator.of(context).pop();
                adaugaDosarIccj(navigator.context).then((m) {
                  if (m == null) return;
                  messenger.hideCurrentSnackBar();
                  messenger.showSnackBar(SnackBar(content: Text(m)));
                });
              },
            ),
            _Unealta(
              icon: Icons.account_balance_outlined,
              titlu: 'Instanțe',
              text: 'Toate instanțele din țară, cu contact și programul serviciilor',
              onTap: () => _deschide(context, const InstanteScreen()),
            ),
            _Unealta(
              icon: Icons.person_search,
              titlu: 'Părți urmărite',
              text: 'Alertă când apare un dosar nou pe numele unei părți',
              onTap: () => _deschide(context, const PartiUrmariteScreen()),
            ),
            // Doar pe telefon.
            if (!kIsWeb)
              _Unealta(
                icon: Icons.bedtime_outlined,
                titlu: 'Ore de liniște',
                text: 'Fără sunet noaptea; dosarele importante sună oricând',
                onTap: () => _deschide(context, const SetariNotificariScreen()),
              ),
            _Unealta(
              icon: Icons.save_alt,
              titlu: 'Backup',
              text: kIsWeb
                  ? 'Adaugă pe site dosarele din backup-ul de pe telefon'
                  : 'Salvează datele într-un fișier și mută-le pe alt telefon',
              onTap: () => _deschide(context, const BackupScreen()),
            ),
            _Unealta(
              icon: Icons.lightbulb_outline,
              titlu: 'Trimite o sugestie',
              text: 'Spune-ne ce îți lipsește sau ce nu merge',
              onTap: () => _deschide(context, const SugestieScreen()),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text.rich(
                TextSpan(
                  text: 'PRO',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                    color: AppColors.accent,
                  ),
                  children: [
                    TextSpan(
                      text: '  ·  gratuit în perioada de lansare',
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Doar pe telefon.
            if (!kIsWeb)
              _Unealta(
                icon: Icons.document_scanner_outlined,
                titlu: 'LexSnap',
                text: 'Fotografiezi o hârtie și vezi legile și articolele care o privesc',
                onTap: () => _deschide(context, const LexSnapScreen()),
              ),
            _Unealta(
              icon: Icons.wb_sunny_outlined,
              titlu: 'Rezumatul zilnic',
              text: 'Dimineața: termenele zilei, ce s-a schimbat și ce expiră',
              onTap: () => _deschide(context, const RezumatZilnicScreen()),
            ),
            _Unealta(
              icon: Icons.newspaper_outlined,
              titlu: 'Monitorul Oficial',
              text: 'Alerte pe domeniile tale și raportul de dimineață cu ce a apărut ieri',
              onTap: () => _deschide(context, const MonitorOficialScreen()),
            ),
            _Unealta(
              icon: Icons.calculate_outlined,
              titlu: 'Calculator termene',
              text: 'Ultima zi pentru apel, recurs, întâmpinare și alte acte',
              onTap: () => _deschide(context, const CalculatorTermeneScreen()),
            ),
            // Doar pe telefon.
            if (!kIsWeb)
              _Unealta(
                icon: Icons.widgets_outlined,
                titlu: 'Widgeturi pe ecran',
                text:
                    'Termenele și actualizările direct pe ecranul telefonului',
                onTap: () => _deschide(context, const WidgeturiScreen()),
              ),
            _Unealta(
              icon: Icons.summarize_outlined,
              titlu: 'Rapoarte',
              text: 'Săptămânal, lunar și anual, în PDF și Word',
              onTap: () => _deschide(context, const RapoarteScreen()),
            ),
            _Unealta(
              icon: Icons.bar_chart,
              titlu: 'Statistici',
              text:
                  'Termene, dosare și soluții pe ani, comparate cu anul trecut',
              onTap: () => _deschide(context, const StatisticiScreen()),
            ),
            _Unealta(
              icon: Icons.table_view_outlined,
              titlu: 'Situația în Excel',
              text: 'Dosarele și termenele, cu soluțiile pe faze și rezultatul pentru partea mea',
              onTap: () => _deschide(context, const ExcelScreen()),
            ),
          ],
        ),
      ),
    );
  }
}

class _Unealta extends StatelessWidget {
  final IconData icon;
  final String titlu;
  final String text;
  final VoidCallback? onTap;

  const _Unealta({
    required this.icon,
    required this.titlu,
    required this.text,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: AppColors.primary),
      title: Text(titlu),
      subtitle: Text(text),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}

/// Pe telefon: contul Google, ca dosarele să fie aceleași ca pe site.
class _ContGoogleTelefon extends StatelessWidget {
  const _ContGoogleTelefon();

  @override
  Widget build(BuildContext context) {
    final cont = ContMobil.instance;
    return ListenableBuilder(
      listenable: cont,
      builder: (context, _) {
        if (!cont.conectat) {
          return Card(
            margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: ListTile(
              leading: Icon(
                Icons.account_circle_outlined,
                color: AppColors.primary,
              ),
              title: const Text('Cont Google'),
              subtitle: const Text('Aceleași dosare pe telefon și pe site'),
              trailing: FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  try {
                    await cont.conecteaza();
                    messenger.showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Cont conectat. Dosarele sunt acum și pe site.',
                        ),
                      ),
                    );
                  } catch (e) {
                    if ('$e'.contains('CANCELED')) return;
                    messenger.showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Nu am putut intra în cont. Încearcă din nou.',
                        ),
                      ),
                    );
                  }
                },
                child: const Text('Conectează'),
              ),
            ),
          );
        }
        final stare = cont.seSincronizeaza
            ? 'Se sincronizează…'
            : cont.ultimaEroare != null
            ? 'Sincronizarea nu a mers. Verifică internetul.'
            : cont.ultimaSincronizare == null
            ? 'Aceleași dosare pe telefon și pe site'
            : 'Sincronizat la ${TimeOfDay.fromDateTime(cont.ultimaSincronizare!).format(context)}';
        return Card(
          margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: ListTile(
            leading: const Icon(Icons.account_circle_outlined),
            title: Text(
              (cont.nume ?? '').isEmpty
                  ? cont.email ?? 'Cont Google'
                  : cont.nume!,
            ),
            subtitle: Text('${cont.email ?? ''}\n$stare'),
            isThreeLine: true,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Sincronizează acum',
                  icon: const Icon(Icons.sync),
                  onPressed: cont.seSincronizeaza ? null : cont.sincronizeaza,
                ),
                TextButton(
                  onPressed: () async {
                    final sigur = await showDialog<bool>(
                      context: context,
                      builder: (c) => AlertDialog(
                        title: const Text('Ieși din cont?'),
                        content: const Text(
                          'Dosarele rămân pe telefon și pe cont, dar nu se mai sincronizează.',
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
                    if (sigur == true) await cont.iesire();
                  },
                  child: const Text('Ieși'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Pe site: contul Google cu care s-a intrat și ieșirea din cont.
class _ContulMeu extends StatelessWidget {
  const _ContulMeu();

  @override
  Widget build(BuildContext context) {
    final nume = ContWeb.nume;
    final email = ContWeb.email ?? '';
    return Card(
      margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: ListTile(
        leading: const Icon(Icons.account_circle_outlined),
        title: Text(nume == null || nume.isEmpty ? email : nume),
        subtitle: Text(
          nume == null || nume.isEmpty
              ? 'Datele tale se salvează pe cont'
              : '$email\nDatele tale se salvează pe cont',
        ),
        isThreeLine: nume != null && nume.isNotEmpty,
        trailing: TextButton(
          onPressed: () async {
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
          },
          child: const Text('Ieși'),
        ),
      ),
    );
  }
}
