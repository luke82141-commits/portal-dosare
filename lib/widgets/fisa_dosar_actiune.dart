import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/widgets.dart' as pw;

import '../desktop/dosar_desktop.dart' show etapeDosar;
import '../models/dosar_model.dart';
import '../services/biblioteca_service.dart';
import '../services/clasare_service.dart';
import '../services/client_service.dart';
import '../services/fisa_dosar.dart';
import '../utils/formatare.dart';
import '../web/salveaza_fisier.dart';

/// Fișa unui dosar cu datele din aplicație: etapele urmărite cu același
/// număr, ședințele scoase de pe portal, starea (urmărit / clasat).
FisaDosar fisaPentru(Dosar d) {
  final b = BibliotecaService.instance;
  final etape = etapeDosar(d, b.dosare);
  final cheiEtape = {for (final e in etape) e.cheie};
  final salvate = [
    for (final s in b.dosare)
      if (cheiEtape.contains(s.dosar.cheie)) s,
  ];
  final clasatLa = ClasareService.instance.clasate[d.numar];
  final scos = [for (final s in salvate) s.scosDePePortal].nonNulls.toList();
  final stare = [
    if (clasatLa != null)
      'Clasat la ${formateazaData(clasatLa)}'
    else if (salvate.isNotEmpty)
      'În urmărire'
    else
      'Neurmărit',
    if (scos.isNotEmpty && scos.length == etape.length)
      'Scos de pe portal · ${formateazaData(scos.reduce((a, b) => a.isBefore(b) ? a : b))}',
  ].join(' · ');
  return FisaDosar(
    etape: etape,
    stare: stare,
    sterse: {for (final s in salvate) s.dosar.cheie: s.sedinteSterse},
    esteMea: ClientService.instance.esteClient,
  );
}

Future<FonturiFisa> _fonturi() async {
  Future<pw.Font> font(int g) async =>
      pw.Font.ttf(await rootBundle.load('assets/fonts/inter/Inter-$g.ttf'));
  return FonturiFisa(await font(400), await font(600), await font(700));
}

/// Creează fișa (sau fișele, într-un singur PDF) și o descarcă pe site, ori
/// o dă la partajare / salvare pe telefon.
Future<void> descarcaFise(
  BuildContext context,
  List<Dosar> dosare, {
  Rect? origine,
}) async {
  if (dosare.isEmpty) return;
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    final fise = [for (final d in dosare) fisaPentru(d)];
    final date = await fisaDosarPdf(
      fise,
      await _fonturi(),
      acum: DateTime.now(),
    );
    await salveazaSauTrimite(
      numeFisierFisa(fise),
      date,
      'application/pdf',
      subiect: fise.length == 1
          ? 'Fișa dosarului ${fise.single.numar}'
          : 'Fișe dosare',
      origine: origine,
    );
  } catch (e) {
    messenger?.showSnackBar(
      SnackBar(content: Text('Fișa nu a putut fi creată: $e')),
    );
  }
}
