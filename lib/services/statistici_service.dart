import '../models/dosar_model.dart';
import 'raport_service.dart';

/// Statisticile Pro pe un an, comparate cu anul dinainte. Calcul pur, din
/// dosarele urmărite.
class Statistici {
  /// Cel mai recent an ales.
  final int an;

  /// Anii alesiSet (crescător). Comparația se face cu tot atâția ani dinainte.
  final List<int> ani;

  /// Dosare înregistrate (după data înregistrării) pe luni, ian.–dec.
  final List<int> dosareInregistrate;
  final List<int> dosareInregistrateAnTrecut;

  /// Termene de judecată pe luni.
  final List<int> termene;
  final List<int> termeneAnTrecut;

  final int amanari;
  final int amanariAnTrecut;

  /// Hotărâri pe felul soluției.
  final Map<TipSolutie, int> solutii;

  /// Hotărâri pe stadiul procesual (Fond, Apel, Recurs…), fiecare cu
  /// împărțirea pe felul soluției.
  final Map<String, Map<TipSolutie, int>> solutiiPeFaze;

  /// Instanțele cu cele mai multe termene în an.
  final List<(String, int)> instante;

  const Statistici({
    required this.an,
    required this.ani,
    required this.dosareInregistrate,
    required this.dosareInregistrateAnTrecut,
    required this.termene,
    required this.termeneAnTrecut,
    required this.amanari,
    required this.amanariAnTrecut,
    required this.solutii,
    required this.solutiiPeFaze,
    required this.instante,
  });

  int get totalDosare => dosareInregistrate.fold(0, (a, b) => a + b);
  int get totalDosareAnTrecut => dosareInregistrateAnTrecut.fold(0, (a, b) => a + b);
  int get totalTermene => termene.fold(0, (a, b) => a + b);
  int get totalTermeneAnTrecut => termeneAnTrecut.fold(0, (a, b) => a + b);
  int get totalHotarari => solutii.values.fold(0, (a, b) => a + b);

  /// „2026”, „2025–2026” sau „2022, 2024”.
  String get perioada => etichetaAni(ani);

  /// Perioada de comparat: tot atâția ani, imediat dinainte.
  List<int> get aniTrecuti => [for (final a in ani) a - ani.length];
  String get perioadaTrecuta => etichetaAni(aniTrecuti);

  bool get gol => totalDosare == 0 && totalTermene == 0 && totalHotarari == 0;
}

/// „2026”, „2024–2026” (ani la rând) sau „2022, 2024”.
String etichetaAni(List<int> ani) {
  final l = [...ani]..sort();
  if (l.isEmpty) return '';
  if (l.length == 1) return '${l.first}';
  final laRand = l.last - l.first == l.length - 1;
  return laRand ? '${l.first}–${l.last}' : l.join(', ');
}

/// Ordinea în care apar felurile soluțiilor în grafice și legende.
const ordineSolutii = [
  TipSolutie.admite,
  TipSolutie.admiteInParte,
  TipSolutie.respinge,
  TipSolutie.alta,
];

String numeSolutie(TipSolutie t) => switch (t) {
  TipSolutie.admite => 'Admite',
  TipSolutie.admiteInParte => 'Admite în parte',
  TipSolutie.respinge => 'Respinge',
  TipSolutie.amanare => 'Amânare',
  TipSolutie.alta => 'Alte soluții',
};

/// „+25% față de 2025”, „−10% față de 2025”; gol dacă anul trecut e 0.
String variatie(int acum, int inainte, Object anTrecut) {
  if (inainte == 0) return '';
  final p = ((acum - inainte) * 100 / inainte).round();
  if (p == 0) return 'la fel ca în $anTrecut';
  return '${p > 0 ? '+' : '−'}${p.abs()}% față de $anTrecut';
}

/// [an] sau, dacă e dat, mai mulți [ani] (însumați pe luni).
Statistici calculeazaStatistici(List<DosarSalvat> salvate, int an, {Iterable<int>? ani}) {
  final alesi = (ani == null || ani.isEmpty ? [an] : ani.toSet().toList())..sort();
  an = alesi.last;
  final alesiSet = alesi.toSet();
  final trecuti = {for (final a in alesi) a - alesi.length};
  final dosare = [for (final s in salvate) s.dosar];
  List<int> luni() => List.filled(12, 0);

  final inregistrate = luni(), inregistrateTrecut = luni();
  final termene = luni(), termeneTrecut = luni();
  var amanari = 0, amanariTrecut = 0;
  final solutii = {for (final t in ordineSolutii) t: 0};
  final peFaze = <String, Map<TipSolutie, int>>{};
  final peInstante = <String, int>{};

  // Un dosar = un număr: îl numărăm o dată, la înregistrarea primei etape
  // (fondul); apelul și recursul sunt etape, nu dosare noi.
  final primaInregistrare = <String, DateTime?>{};
  for (final d in dosare) {
    final p = primaInregistrare[d.numar];
    if (!primaInregistrare.containsKey(d.numar) ||
        (d.data != null && (p == null || d.data!.isBefore(p)))) {
      primaInregistrare[d.numar] = d.data;
    }
  }
  for (final z in primaInregistrare.values) {
    if (alesiSet.contains(z?.year)) inregistrate[z!.month - 1]++;
    if (trecuti.contains(z?.year)) inregistrateTrecut[z!.month - 1]++;
  }

  for (final d in dosare) {

    for (final s in d.sedinte) {
      final zi = s.data;
      if (zi == null) continue;
      final amanare = tipSolutie(s) == TipSolutie.amanare;
      if (alesiSet.contains(zi.year)) {
        termene[zi.month - 1]++;
        peInstante[d.instanta] = (peInstante[d.instanta] ?? 0) + 1;
        if (amanare) amanari++;
      } else if (trecuti.contains(zi.year)) {
        termeneTrecut[zi.month - 1]++;
        if (amanare) amanariTrecut++;
      }

      if (esteHotarare(s) && alesiSet.contains((s.dataPronuntare ?? zi).year)) {
        final tip = tipSolutie(s);
        solutii[tip] = (solutii[tip] ?? 0) + 1;
        final faza = d.stadiuProcesual.isEmpty ? 'Nespecificat' : d.stadiuProcesual;
        final f = peFaze.putIfAbsent(faza, () => {for (final t in ordineSolutii) t: 0});
        f[tip] = (f[tip] ?? 0) + 1;
      }
    }
  }

  final instante = [for (final e in peInstante.entries) (e.key, e.value)]
    ..sort((a, b) => b.$2 != a.$2 ? b.$2.compareTo(a.$2) : a.$1.compareTo(b.$1));

  return Statistici(
    an: an,
    ani: alesi,
    dosareInregistrate: inregistrate,
    dosareInregistrateAnTrecut: inregistrateTrecut,
    termene: termene,
    termeneAnTrecut: termeneTrecut,
    amanari: amanari,
    amanariAnTrecut: amanariTrecut,
    solutii: solutii,
    solutiiPeFaze: peFaze,
    instante: instante.take(5).toList(),
  );
}
