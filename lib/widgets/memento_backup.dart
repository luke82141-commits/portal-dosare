import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../screens/backup_screen.dart';
import '../services/backup_drive.dart';
import '../services/biblioteca_service.dart';
import '../theme/app_theme.dart';
import '../web/cont.dart';

/// Bara subțire care amintește de backup: după [MementoBackup.zile] zile fără
/// backup sau când un dosar a dispărut de pe portal după ultimul backup. Se
/// închide din X și nu mai apare [MementoBackup.zile] zile. Pe site salvează
/// direct în Drive; pe telefon deschide ecranul Backup.
class MementoBackupBara extends StatefulWidget {
  final EdgeInsetsGeometry margine;
  const MementoBackupBara({super.key, this.margine = EdgeInsets.zero});

  @override
  State<MementoBackupBara> createState() => _MementoBackupBaraState();
}

class _MementoBackupBaraState extends State<MementoBackupBara> {
  bool _arata = false;
  bool _scos = false;
  DateTime? _ultim;
  bool _lucreaza = false;

  @override
  void initState() {
    super.initState();
    _verifica();
  }

  Future<void> _verifica() async {
    final p = await SharedPreferences.getInstance();
    final ultim = await MementoBackup.ultim();
    final amanat = DateTime.tryParse(
      p.getString(MementoBackup.cheieAmanat) ?? '',
    );
    final dosare = BibliotecaService.instance.dosare;
    DateTime? scos;
    for (final s in dosare) {
      final x = s.scosDePePortal;
      if (x != null && (scos == null || x.isAfter(scos))) scos = x;
    }
    final arata = MementoBackup.trebuie(
      acum: DateTime.now(),
      areDosare: dosare.isNotEmpty,
      ultimBackup: ultim,
      amanatLa: amanat,
      ultimScos: scos,
    );
    if (!mounted) return;
    setState(() {
      _arata = arata;
      _ultim = ultim;
      _scos = scos != null && (ultim == null || scos.isAfter(ultim));
    });
  }

  Future<void> _inchide() async {
    setState(() => _arata = false);
    await MementoBackup.amana();
  }

  Future<void> _salveaza() async {
    if (!ContWeb.activ) {
      await Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const BackupScreen()));
      await _verifica();
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _lucreaza = true);
    try {
      final token = await ContWeb.tokenDrive(interactiv: true);
      if (token == null) throw Exception('nu am primit acces');
      await salveazaCopieDrive(token);
      if (mounted) setState(() => _arata = false);
      messenger.showSnackBar(
        const SnackBar(content: Text('Am salvat o copie în Google Drive.')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Copia în Google Drive n-a reușit: $e')),
      );
    } finally {
      if (mounted) setState(() => _lucreaza = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_arata) return const SizedBox.shrink();
    final u = _ultim;
    final zile = u == null ? null : DateTime.now().difference(u).inDays;
    final text = _scos
        ? 'Un dosar a dispărut de pe portal. Salvează o copie a dosarelor.'
        : zile == null
        ? 'N-ai făcut încă un backup al dosarelor.'
        : 'Ultimul backup: acum $zile zile.';
    return Padding(
      padding: widget.margine,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
        decoration: BoxDecoration(
          color: AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Icon(
              Icons.cloud_upload_outlined,
              size: 18,
              color: AppColors.onSurfaceVariant,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ),
            TextButton(
              onPressed: _lucreaza ? null : _salveaza,
              child: Text(ContWeb.activ ? 'Salvează în Drive' : 'Fă backup'),
            ),
            IconButton(
              tooltip: 'Închide (nu mai apare 7 zile)',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.close, size: 18),
              onPressed: _inchide,
            ),
          ],
        ),
      ),
    );
  }
}
