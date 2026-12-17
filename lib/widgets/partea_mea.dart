import 'package:flutter/material.dart';

import '../models/dosar_model.dart';
import '../services/biblioteca_service.dart';
import '../services/client_service.dart';

/// Steaua „partea mea” de la o parte. Dacă partea apare și în alte dosare
/// urmărite, întreabă dacă s-o marcheze (sau s-o scoată) peste tot.
Future<void> comutaParteaMea(BuildContext context, Dosar d, Parte p) async {
  final c = ClientService.instance;
  final marcata = c.esteClient(d, p);
  final alte = c.alteDosareCu(p, d, [for (final s in BibliotecaService.instance.dosare) s.dosar]);
  final numere = {for (final x in alte) x.numar}.length;

  // Fără alte dosare și fără marcaj peste tot: nu e nimic de întrebat.
  if (marcata ? !c.esteGlobala(p) : numere == 0 && !c.esteGlobala(p)) {
    await c.comuta(d, p);
    return;
  }
  final peste = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(marcata ? 'Scoți partea ta?' : 'Partea ta și în celelalte dosare?'),
      content: Text(
        marcata
            ? '„${p.nume}” e marcată drept partea ta în toate dosarele în care apare. '
                  'O scoți doar din acest dosar sau din toate?'
            : '„${p.nume}” apare și în ${numere == 1 ? 'alt dosar urmărit' : 'alte $numere dosare urmărite'}. '
                  'Dacă alegi „În toate”, va fi partea ta și în dosarele pe care le vei urmări '
                  'de acum înainte.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(marcata ? 'Doar din acesta' : 'Doar în acesta'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(
            marcata ? 'Din toate' : (numere == 0 ? 'În toate' : 'În toate (${numere + 1})'),
          ),
        ),
      ],
    ),
  );
  if (peste == null) return;
  await c.comuta(d, p, peste: peste);
}
