import '../models/dosar_model.dart';
import 'excel_service.dart' show ultimaHotarare;

/// După câte verificări la rând fără dosar îl socotim scos de pe portal
/// (una singură poate fi o sincopă a portalului).
const pragScosDePePortal = 3;

/// Dosarul e încă în curs: fără hotărâre sau cu termen viitor.
bool dosarInCurs(Dosar d, DateTime acum) =>
    ultimaHotarare(d) == null ||
    d.sedinte.any((s) => s.data != null && s.data!.isAfter(acum));

String _zi(Sedinta s) => s.data?.toIso8601String() ?? '';

bool _aceeasi(SedintaStearsa a, SedintaStearsa b) =>
    a.doarSolutia == b.doarSolutia &&
    _zi(a.sedinta) == _zi(b.sedinta) &&
    a.sedinta.ora == b.sedinta.ora &&
    a.sedinta.complet == b.sedinta.complet &&
    a.sedinta.solutie == b.sedinta.solutie;

/// Lista nouă de ședințe șterse: adaugă ce era în [vechi] și lipsește din
/// [noi] (termene dispărute, soluții retrase) și scoate ce a reapărut.
/// Ședințele se potrivesc după zi, în ordine, ca la anunțarea schimbărilor.
List<SedintaStearsa> actualizeazaSterse(
  List<SedintaStearsa> sterse,
  List<Sedinta> vechi,
  List<Sedinta> noi,
  DateTime acum,
) {
  Map<String, List<Sedinta>> grupeaza(List<Sedinta> l) {
    final m = <String, List<Sedinta>>{};
    for (final s in l) {
      m.putIfAbsent(_zi(s), () => []).add(s);
    }
    return m;
  }

  final gNoi = grupeaza(noi);
  final rezultat = [
    for (final x in sterse)
      if (!(gNoi[_zi(x.sedinta)] ?? const <Sedinta>[]).any(
        (n) => x.doarSolutia
            ? n.arePronuntare
            : n.ora == x.sedinta.ora && n.complet == x.sedinta.complet,
      ))
        x,
  ];
  for (final e in grupeaza(vechi).entries) {
    final perechi = gNoi[e.key] ?? const <Sedinta>[];
    for (var i = 0; i < e.value.length; i++) {
      final v = e.value[i];
      final SedintaStearsa? nou;
      if (i >= perechi.length) {
        nou = SedintaStearsa(sedinta: v, stearsaLa: acum);
      } else if (v.arePronuntare && !perechi[i].arePronuntare) {
        nou = SedintaStearsa(sedinta: v, stearsaLa: acum, doarSolutia: true);
      } else {
        nou = null;
      }
      if (nou != null && !rezultat.any((x) => _aceeasi(x, nou!))) rezultat.add(nou);
    }
  }
  return rezultat;
}
