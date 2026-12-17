import '../models/dosar_model.dart';

/// Datele afișate de paginile pentru calculator, calculate din dosarele
/// urmărite. Separate de interfață, ca să poată fi testate.

/// Un termen viitor al unui dosar urmărit.
class TermenViitor {
  final DosarSalvat salvat;
  final Sedinta sedinta;
  const TermenViitor(this.salvat, this.sedinta);
  DateTime get data => sedinta.data!;
}

/// Termenele de azi încolo, cele mai apropiate primele.
List<TermenViitor> termeneViitoare(List<DosarSalvat> dosare, DateTime acum) {
  final azi = DateTime(acum.year, acum.month, acum.day);
  final l = [
    for (final s in dosare)
      for (final t in s.dosar.sedinte)
        if (t.data != null && !t.data!.isBefore(azi)) TermenViitor(s, t),
  ];
  l.sort((a, b) {
    final c = a.data.compareTo(b.data);
    return c != 0 ? c : a.sedinta.ora.compareTo(b.sedinta.ora);
  });
  return l;
}

/// Următorul termen al unui dosar (sau null).
Sedinta? urmatorulTermen(Dosar d, DateTime acum) {
  final azi = DateTime(acum.year, acum.month, acum.day);
  Sedinta? r;
  for (final s in d.sedinte) {
    final z = s.data;
    if (z == null || z.isBefore(azi)) continue;
    if (r == null || z.isBefore(r.data!)) r = s;
  }
  return r;
}

/// Ultima ședință trecută (cu soluție, dacă are).
Sedinta? ultimaSedinta(Dosar d, DateTime acum) {
  for (final s in d.sedinteSortate) {
    if (s.data != null && !s.data!.isAfter(acum)) return s;
  }
  return null;
}

enum TipSchimbare { solutie, termen, document, alta }

/// Felul unei schimbări detectate, după textul ei (vezi comparator_dosar).
TipSchimbare tipSchimbare(String text) {
  final t = text.toLowerCase();
  if (t.startsWith('pronunțare') || t.contains('soluți')) return TipSchimbare.solutie;
  if (t.startsWith('document')) return TipSchimbare.document;
  if (t.contains('ședință nouă') || t.contains('termen')) return TipSchimbare.termen;
  return TipSchimbare.alta;
}

/// Cât de proaspătă e ultima schimbare a unui dosar (macheta 12).
enum Prospetime { azi, recent }

/// Ultima schimbare a dosarului, dacă e din ultimele 24 de ore ([Prospetime.azi])
/// sau din ultimele 3 zile ([Prospetime.recent]).
(Modificare, Prospetime)? schimbareProaspata(DosarSalvat s, DateTime acum) {
  if (s.modificari.isEmpty) return null;
  final m = s.modificari.first;
  final h = acum.difference(m.detectataLa).inMinutes / 60;
  if (h < 24) return (m, Prospetime.azi);
  if (h < 72) return (m, Prospetime.recent);
  return null;
}

/// „Soluție nouă · acum 25 min”, „Document nou · ieri”.
String etichetaProaspata(Modificare m, DateTime acum, {bool scurt = false}) {
  final ce = switch (tipSchimbare(m.text)) {
    TipSchimbare.solutie => 'Soluție nouă',
    TipSchimbare.termen => 'Termen nou',
    TipSchimbare.document => 'Document nou',
    TipSchimbare.alta => 'Modificare',
  };
  final min = acum.difference(m.detectataLa).inMinutes;
  final azi = DateTime(acum.year, acum.month, acum.day);
  final zi = DateTime(m.detectataLa.year, m.detectataLa.month, m.detectataLa.day);
  final zile = azi.difference(zi).inDays;
  final cand = min < 1
      ? 'acum'
      : min < 60
      ? (scurt ? '$min min' : 'acum $min min')
      : min < 24 * 60
      ? (scurt ? '${min ~/ 60} h' : 'acum ${min ~/ 60} h')
      : zile <= 1
      ? 'ieri'
      : (scurt ? '$zile zile' : 'acum $zile zile');
  return '$ce · $cand';
}

class SchimbareRecenta {
  final DosarSalvat salvat;
  final Modificare modificare;
  final bool necitita;
  const SchimbareRecenta(this.salvat, this.modificare, this.necitita);
  TipSchimbare get tip => tipSchimbare(modificare.text);
}

/// Cele mai recente schimbări din toate dosarele.
List<SchimbareRecenta> schimbariRecente(List<DosarSalvat> dosare) {
  final l = [
    for (final s in dosare)
      for (final (i, m) in s.modificari.indexed) SchimbareRecenta(s, m, i < s.necitite),
  ];
  l.sort((a, b) => b.modificare.detectataLa.compareTo(a.modificare.detectataLa));
  return l;
}

/// „Popescu Ion” și „c. Exemplu SRL” (primele două părți).
(String, String) partiDouaRanduri(Dosar d) {
  final p = [
    for (final x in d.parti)
      if (x.nume.trim().isNotEmpty) x.nume.trim(),
  ];
  if (p.isEmpty) return ('—', '');
  final rest = p.length > 2 ? ' +${p.length - 2}' : '';
  return (p.first, p.length > 1 ? 'c. ${p[1]}$rest' : '');
}

/// Ultima verificare a portalurilor, din toate dosarele.
DateTime? ultimaVerificare(List<DosarSalvat> dosare) {
  DateTime? r;
  for (final s in dosare) {
    final v = s.ultimaVerificare;
    if (v != null && (r == null || v.isAfter(r))) r = v;
  }
  return r;
}
