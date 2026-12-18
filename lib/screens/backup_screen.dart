import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../web/salveaza_fisier.dart';
import '../services/backup_drive.dart';
import '../services/backup_service.dart';
import '../services/biblioteca_service.dart';
import '../services/client_service.dart';
import '../services/excel_service.dart';
import '../utils/formatare.dart';
import '../web/cont.dart';
import '../theme/app_theme.dart';

/// Pune o copie a tuturor datelor (și, la cerere, Excelul) în Drive și
/// notează data. Întoarce id-ul folderului de backup.
Future<String> salveazaCopieDrive(
  String token, {
  bool? excel,
  DateTime? acum,
}) async {
  final z = acum ?? DateTime.now();
  final cuExcel =
      excel ??
      (await SharedPreferences.getInstance()).getBool(
        MementoBackup.cheieExcel,
      ) ??
      true;
  final json = await BackupService.exporta(acum: z);
  final dosare = BibliotecaService.instance.dosare;
  String d(int n) => n.toString().padLeft(2, '0');
  final nume = BackupService.numeFisier(z)
      .replaceFirst('.json', '-${d(z.hour)}${d(z.minute)}.json');
  final folder = await BackupDrive(token).salveaza(
    json: json,
    numeFisier: nume,
    dosare: {for (final s in dosare) s.dosar.numar}.length,
    etape: dosare.length,
    excel: cuExcel
        ? xlsx([
            situatiaDosarelor(dosare, ClientService.instance),
            situatiaTermenelor(dosare),
          ])
        : null,
    numeExcel: nume
        .replaceFirst('portal-dosare', 'Situatia dosarelor')
        .replaceFirst('.json', '.xlsx'),
  );
  await MementoBackup.marcheaza(drive: true, acum: z);
  return folder;
}

/// Salvarea datelor într-un fișier și restaurarea lor, de pildă pe un telefon
/// nou.
class BackupScreen extends StatefulWidget {
  /// Se pot înlocui în teste.
  final Future<String?> Function()? alegeFisier;
  final Future<void> Function(String json, String nume)? trimiteFisier;

  const BackupScreen({super.key, this.alegeFisier, this.trimiteFisier});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  bool _lucreaza = false;

  // Google Drive (doar pe site).
  DateTime? _ultimDrive;
  bool _excel = true;
  String? _folder;
  List<CopieDrive>? _copii;
  bool _toateCopiile = false;

  @override
  void initState() {
    super.initState();
    if (ContWeb.activ) _citesteDrive();
  }

  Future<void> _citesteDrive() async {
    try {
      await _citesteDriveAcum();
    } catch (e) {
      debugPrint('Copiile din Drive nu au putut fi citite: $e');
    }
  }

  Future<void> _citesteDriveAcum() async {
    final p = await SharedPreferences.getInstance();
    final u = await MementoBackup.ultim(drive: true);
    if (!mounted) return;
    setState(() {
      _ultimDrive = u;
      _excel = p.getBool(MementoBackup.cheieExcel) ?? true;
    });
    // Lista copiilor doar dacă accesul e deja dat (fără fereastră Google).
    final token = await ContWeb.tokenDrive();
    if (token != null) await _listeaza(token);
  }

  Future<void> _listeaza(String token) async {
    final d = BackupDrive(token);
    final f = await d.folder();
    final l = await d.copii();
    if (mounted) {
      setState(() {
        _folder = f;
        _copii = l;
      });
    }
  }

  Future<String?> _tokenDrive(ScaffoldMessengerState messenger) async {
    try {
      final t = await ContWeb.tokenDrive(interactiv: true);
      if (t == null) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Nu am primit acces la Google Drive.')),
        );
      }
      return t;
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Nu am primit acces la Google Drive: $e')),
      );
      return null;
    }
  }

  Future<void> _salveazaDrive() async {
    final messenger = ScaffoldMessenger.of(context);
    final token = await _tokenDrive(messenger);
    if (token == null || !mounted) return;
    setState(() => _lucreaza = true);
    try {
      final acum = DateTime.now();
      _folder = await salveazaCopieDrive(token, excel: _excel, acum: acum);
      _ultimDrive = acum;
      await _listeaza(token);
      messenger.showSnackBar(
        const SnackBar(content: Text('Am salvat o copie în Google Drive.')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('Copia în Google Drive n-a reușit: $e'),
          action: SnackBarAction(
            label: 'Salvează ca fișier',
            onPressed: _salveaza,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _lucreaza = false);
    }
  }

  Future<void> _restaureazaDrive([CopieDrive? copie]) async {
    final messenger = ScaffoldMessenger.of(context);
    final token = await _tokenDrive(messenger);
    if (token == null || !mounted) return;
    var c = copie;
    if (c == null) {
      try {
        await _listeaza(token);
      } catch (e) {
        messenger.showSnackBar(SnackBar(content: Text('$e')));
        return;
      }
      final l = _copii ?? const [];
      if (l.isEmpty) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Nu ai încă nicio copie în Drive.')),
        );
        return;
      }
      c = l.first;
    }
    final aleasa = c;
    await _restaureaza(
      citeste: () => BackupDrive(token).descarca(aleasa.id),
      intrebare:
          'Datele de acum vor fi înlocuite cu copia din ${formateazaDataOra(aleasa.creata)}.',
    );
  }

  Future<void> _trimite(String json, String nume) async {
    final box = context.findRenderObject() as RenderBox?;
    await salveazaSauTrimite(
      nume,
      Uint8List.fromList(utf8.encode(json)),
      'application/json',
      subiect: 'Backup Portal Dosare',
      origine: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
    );
  }

  Future<String?> _alege() async {
    final f = await FilePicker.pickFile(dialogTitle: 'Alege backup-ul');
    return f == null ? null : await f.xFile.readAsString();
  }

  Future<void> _salveaza() async {
    setState(() => _lucreaza = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final json = await BackupService.exporta();
      await (widget.trimiteFisier ?? _trimite)(
        json,
        BackupService.numeFisier(DateTime.now()),
      );
      await MementoBackup.marcheaza();
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Backup-ul nu a putut fi creat: $e')),
      );
    } finally {
      if (mounted) setState(() => _lucreaza = false);
    }
  }

  Future<void> _restaureaza({
    bool uneste = false,
    Future<String?> Function()? citeste,
    String? intrebare,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final String? text;
    try {
      text = await (citeste ?? widget.alegeFisier ?? _alege)();
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Fișierul nu a putut fi citit: $e')),
      );
      return;
    }
    if (text == null || !mounted) return;

    if (!uneste) {
      final da = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Restaurezi backup-ul?'),
          content: Text(
            intrebare ?? 'Dosarele, părțile urmărite și setările de acum vor fi înlocuite cu cele din fișier.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Renunță'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Restaurează'),
            ),
          ],
        ),
      );
      if (da != true) return;
    }

    setState(() => _lucreaza = true);
    try {
      final r = await BackupService.restaureaza(text, uneste: uneste);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${uneste ? 'Acum ai' : 'Am restaurat'} ${r.dosare == 1 ? 'un dosar' : '${r.dosare} dosare'}'
            '${r.parti == 0 ? '' : ' și ${r.parti == 1 ? 'o parte urmărită' : '${r.parti} părți urmărite'}'}.',
          ),
        ),
      );
    } on BackupException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.mesaj)));
    } finally {
      if (mounted) setState(() => _lucreaza = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Backup')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              Text(
                kIsWeb
                    ? 'Pe site, datele sunt salvate pe contul tău. Ca să aduci aici dosarele de pe telefon, '
                          'fă pe telefon Utilități → Backup → „Salvează backup”, apoi alege fișierul la '
                          '„Adaugă din fișier”.'
                    : 'Datele aplicației stau doar pe acest telefon. Fă un backup înainte să schimbi '
                          'telefonul sau să reinstalezi aplicația și păstrează fișierul în Drive sau pe email.',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.4,
                  color: AppColors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Cuprinde dosarele monitorizate cu istoricul modificărilor, culorile, părțile '
                'urmărite, căutările recente și orele de liniște. Sincronizarea cu calendarul '
                'se alege din nou pe telefonul nou.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: AppColors.onSurfaceVariant,
                ),
              ),
              if (ContWeb.activ) ...[const SizedBox(height: 20), _drive()],
              const SizedBox(height: 24),
              if (ContWeb.activ)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Fișier pe calculator',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
              FilledButton.icon(
                onPressed: _lucreaza ? null : _salveaza,
                icon: const Icon(Icons.upload_file),
                label: const Text('Salvează backup'),
              ),
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed: _lucreaza ? null : () => _restaureaza(uneste: true),
                icon: const Icon(Icons.library_add),
                label: const Text('Adaugă din fișier (păstrează ce ai)'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _lucreaza ? null : _restaureaza,
                icon: const Icon(Icons.restore),
                label: const Text('Restaurează din fișier'),
              ),
              if (_lucreaza) ...[
                const SizedBox(height: 24),
                const Center(child: CircularProgressIndicator()),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _drive() {
    final copii = _copii;
    final arata = copii == null
        ? const <CopieDrive>[]
        : (_toateCopiile ? copii : copii.take(3).toList());
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.cloud_outlined, size: 20),
                SizedBox(width: 8),
                Text(
                  'Google Drive',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              _ultimDrive == null
                  ? 'Nicio copie încă · folderul „${BackupDrive.numeFolder}” din Drive-ul tău'
                  : 'Ultima copie: ${formateazaDataOra(_ultimDrive)} · '
                        'folderul „${BackupDrive.numeFolder}” · ultimele ${BackupDrive.pastrate} copii',
              style: TextStyle(fontSize: 13, color: AppColors.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                FilledButton.icon(
                  onPressed: _lucreaza ? null : _salveazaDrive,
                  icon: const Icon(Icons.cloud_upload_outlined),
                  label: const Text('Salvează acum în Drive'),
                ),
                OutlinedButton.icon(
                  onPressed: _lucreaza ? null : () => _restaureazaDrive(),
                  icon: const Icon(Icons.restore),
                  label: const Text('Restaurează din Drive'),
                ),
                if (_folder != null)
                  OutlinedButton(
                    onPressed: () => launchUrl(
                      Uri.parse(BackupDrive.linkFolder(_folder!)),
                      mode: LaunchMode.externalApplication,
                    ),
                    child: const Text('Deschide folderul'),
                  ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _excel,
              title: const Text(
                'Pune lângă copie și un Excel cu toate dosarele',
              ),
              onChanged: (v) async {
                setState(() => _excel = v);
                (await SharedPreferences.getInstance()).setBool(
                  MementoBackup.cheieExcel,
                  v,
                );
              },
            ),
            if (arata.isNotEmpty) ...[
              const Divider(height: 8),
              for (final c in arata)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(formateazaDataOra(c.creata)),
                  subtitle: c.dosare == null
                      ? null
                      : Text('${c.dosare} dosare · ${c.etape} etape'),
                  trailing: TextButton(
                    onPressed: _lucreaza ? null : () => _restaureazaDrive(c),
                    child: const Text('Restaurează'),
                  ),
                ),
              if (!_toateCopiile && (copii?.length ?? 0) > 3)
                TextButton(
                  onPressed: () => setState(() => _toateCopiile = true),
                  child: Text('+ încă ${copii!.length - 3} copii mai vechi'),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
