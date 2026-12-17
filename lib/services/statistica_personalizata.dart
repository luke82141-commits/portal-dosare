import '../models/dosar_model.dart';
import 'statistici_service.dart' show etichetaAni;
import 'client_service.dart';
import 'excel_service.dart' show ultimaHotarare;
import 'raport_service.dart' show TipSolutie, tipSolutie;

// „Statistică personalizată” (macheta 11): alegi din perspectiva cui, ce
// măsori și pe ce împarți, iar aici se fac numărătorile. Fără Flutter, ca să
// poată fi testat și refolosit în aplicația de telefon.

enum Perspectiva {
  parteaMea('Partea mea'),
  parte('O parte anume'),
  toate('Toate dosarele');

  final String eticheta;
  const Perspectiva(this.eticheta);
}

enum Masura {
  rezultat('Rezultatul hotărârilor', 'favorabil · parțial · nefavorabil · în curs'),
  solutii('Soluțiile', 'admite · admite în parte · respinge · alte'),
  termene('Termene și amânări', 'amânări · hotărâri · alte termene · viitoare'),
  durata('Durata până la hotărâre', 'de la înregistrare până la ultima hotărâre'),
  dosare('Numărul de dosare', 'câte dosare are fiecare rând');

  final String eticheta;
  final String detaliu;
  const Masura(this.eticheta, this.detaliu);
}

enum Impartire {
  instanta('Instanță'),
  complet('Complet'),
  materie('Materie'),
  obiect('Obiect'),
  stadiu('Stadiu'),
  calitate('Calitatea părții'),
  anDosar('Anul dosarului'),
  luna('Luna hotărârii / termenului'),
  nimic('Fără împărțire');

  final String eticheta;
  const Impartire(this.eticheta);
}

/// O statistică aleasă; se poate salva și redeschide.
class Configurare {
  final Perspectiva perspectiva;

  /// Numele părții, la [Perspectiva.parte].
  final String parte;
  final Masura masura;
  final Impartire impartire;

  /// Anii evenimentelor numărate (hotărâre, termen, înregistrare); gol = toți.
  final List<int> ani;

  const Configurare({
    this.perspectiva = Perspectiva.parteaMea,
    this.parte = '',
    this.masura = Masura.rezultat,
    this.impartire = Impartire.instanta,
    this.ani = const [],
  });

  /// Rezultatul (favorabil…) și calitatea au sens doar pentru o parte.
  bool get cuParte => perspectiva != Perspectiva.toate;

  Masura get masuraEfectiva => !cuParte && masura == Masura.rezultat ? Masura.solutii : masura;
  Impartire get impartireEfectiva =>
      !cuParte && impartire == Impartire.calitate ? Impartire.instanta : impartire;

  Configurare copie({
    Perspectiva? perspectiva,
    String? parte,
    Masura? masura,
    Impartire? impartire,
    List<int>? ani,
  }) => Configurare(
    perspectiva: perspectiva ?? this.perspectiva,
    parte: parte ?? this.parte,
    masura: masura ?? this.masura,
    impartire: impartire ?? this.impartire,
    ani: ani ?? this.ani,
  );

  Map<String, dynamic> toJson() => {
    'perspectiva': perspectiva.name,
    'parte': parte,
    'masura': masura.name,
    'impartire': impartire.name,
    'ani': ani,
  };

  factory Configurare.fromJson(Map<String, dynamic> j) {
    T dupaNume<T extends Enum>(List<T> valori, Object? n, T implicit) =>
        valori.where((v) => v.name == n).firstOrNull ?? implicit;
    return Configurare(
      perspectiva: dupaNume(Perspectiva.values, j['perspectiva'], Perspectiva.parteaMea),
      parte: (j['parte'] as String?) ?? '',
      masura: dupaNume(Masura.values, j['masura'], Masura.rezultat),
      impartire: dupaNume(Impartire.values, j['impartire'], Impartire.instanta),
      ani: [if (j['an'] case final int a) a, if (j['ani'] case final List l) ...l.whereType<int>()]
        ..sort(),
    );
  }

  /// Un nume scurt pentru o statistică salvată.
  String get numeImplicit {
    final cine = switch (perspectiva) {
      Perspectiva.parteaMea => 'Partea mea',
      Perspectiva.parte => parte.isEmpty ? 'O parte' : _scurt(parte),
      Perspectiva.toate => 'Toate dosarele',
    };
    final pe = impartireEfectiva == Impartire.nimic
        ? ''
        : ' pe ${impartireEfectiva.eticheta.toLowerCase()}';
    return '$cine · ${masuraEfectiva.eticheta.toLowerCase()}$pe${ani.isEmpty ? '' : ' · ${etichetaAni(ani)}'}';
  }

  static String _scurt(String s) {
    final c = s.split(RegExp(r'\s+')).take(3).join(' ');
    return c.length < s.length ? '$c…' : c;
  }
}

// Categoriile, în ordinea din legendă.
const catFavorabil = 'Favorabil';
const catPartial = 'Parțial';
const catNefavorabil = 'Nefavorabil';
const catNeclar = 'Fără calitate clară';
const catInCurs = 'În curs';
const catAdmite = 'Admite';
const catAdmiteInParte = 'Admite în parte';
const catRespinge = 'Respinge';
const catAlte = 'Alte soluții';
const catAmanari = 'Amânări';
const catHotarari = 'Hotărâri';
const catAlteTermene = 'Alte termene';
const catViitoare = 'Viitoare';
const catSub6Luni = 'Sub 6 luni';
const cat6la12 = '6–12 luni';
const cat1la2Ani = '1–2 ani';
const catPeste2Ani = 'Peste 2 ani';
const catDosare = 'Dosare';

/// Un rând al rezultatului: câte unități în fiecare categorie și dosarele
/// din spatele lor.
class RandStatistica {
  final String eticheta;
  final Map<String, int> numar = {};
  final Set<DosarSalvat> dosare = {};
  final List<int> zile = [];
  RandStatistica(this.eticheta);

  int get total => numar.values.fold(0, (a, b) => a + b);
  int n(String categorie) => numar[categorie] ?? 0;

  /// Câte au hotărâre cu rezultat cunoscut (pentru procentul favorabil).
  int get cuRezultat => n(catFavorabil) + n(catPartial) + n(catNefavorabil);
  double? get procentFavorabil => cuRezultat == 0 ? null : n(catFavorabil) * 100 / cuRezultat;

  double? get medieZile => zile.isEmpty ? null : zile.fold(0, (a, b) => a + b) / zile.length;

  /// Pentru fiecare dosar: ce s-a numărat (categoria → de câte ori),
  /// partea urmărită și data cea mai recentă numărată.
  final Map<DosarSalvat, Map<String, int>> peDosar = {};
  final Map<DosarSalvat, Parte> parti = {};
  final Map<DosarSalvat, DateTime> ultimaData = {};

  void _muta(Set<String> din, String spre) {
    for (final k in din) {
      final v = numar.remove(k);
      if (v != null) numar[spre] = n(spre) + v;
    }
    for (final m in peDosar.values) {
      for (final k in din) {
        final v = m.remove(k);
        if (v != null) m[spre] = (m[spre] ?? 0) + v;
      }
    }
  }

  void _adauga(String categorie, DosarSalvat s, {int? zileDurata, Parte? parte, DateTime? data}) {
    numar[categorie] = n(categorie) + 1;
    dosare.add(s);
    final m = peDosar.putIfAbsent(s, () => {});
    m[categorie] = (m[categorie] ?? 0) + 1;
    if (parte != null) parti[s] = parte;
    final u = ultimaData[s];
    if (data != null && (u == null || data.isAfter(u))) ultimaData[s] = data;
    if (zileDurata != null) zile.add(zileDurata);
  }
}

class RezultatStatistica {
  final Configurare config;
  final List<String> categorii;

  /// „dosare” sau „termene”.
  final String unitate;
  final List<RandStatistica> randuri;
  final RandStatistica total;

  /// Calitățile părții (reclamant în 27, pârât în 16), la perspectiva unei părți.
  final Map<String, int> calitati;

  const RezultatStatistica({
    required this.config,
    required this.categorii,
    required this.unitate,
    required this.randuri,
    required this.total,
    required this.calitati,
  });
}

List<String> categoriiMasura(Masura m) => switch (m) {
  Masura.rezultat => [catFavorabil, catPartial, catNefavorabil, catNeclar, catInCurs],
  Masura.solutii => [catAdmite, catAdmiteInParte, catRespinge, catAlte, catInCurs],
  Masura.termene => [catAmanari, catHotarari, catAlteTermene, catViitoare],
  Masura.durata => [catSub6Luni, cat6la12, cat1la2Ani, catPeste2Ani],
  Masura.dosare => [catDosare],
};

/// Numele soluției, pentru cele care nu sunt admite / respinge: „Alte
/// soluții” se desface în soluțiile date efectiv (declinare, suspendare…).
String numeSolutieDetaliat(Sedinta h) {
  String fara(String x) => x
      .toLowerCase()
      .replaceAll(RegExp('[ăâ]'), 'a')
      .replaceAll('î', 'i')
      .replaceAll(RegExp('[șş]'), 's')
      .replaceAll(RegExp('[țţ]'), 't');
  for (final text in [h.solutie, h.solutieSumar]) {
    final t = fara(text).trim();
    if (t.isEmpty) continue;
    for (final (re, nume) in _solutiiCunoscute) {
      if (RegExp(re).hasMatch(t)) return nume;
    }
    // Altfel, primele cuvinte ale soluției, cum le scrie instanța.
    final cuvinte = text.trim().split(RegExp(r'\s+')).take(3).join(' ');
    final scurt = cuvinte.length > 28 ? '${cuvinte.substring(0, 27)}…' : cuvinte;
    return scurt.isEmpty ? catAlte : '${scurt[0].toUpperCase()}${scurt.substring(1).toLowerCase()}';
  }
  return 'Fără soluție publicată';
}

const _solutiiCunoscute = [
  (r'^declin', 'Declinare competență'),
  (r'^suspend', 'Suspendare'),
  (r'^anul', 'Anulare cerere'),
  (r'perim', 'Perimare'),
  (r'^(ia act|ia\s+act).*renunt', 'Renunțare la judecată'),
  (r'renunt', 'Renunțare la judecată'),
  (r'desist', 'Desistare'),
  (r'tranzact', 'Tranzacție'),
  (r'^inchide|^inchidere', 'Închidere'),
  (r'^stramut', 'Strămutare'),
  (r'^conex', 'Conexare'),
  (r'^disjung', 'Disjungere'),
  (r'^(scoate|repune).*rol', 'Repunere pe rol'),
  (r'^constat', 'Constată'),
  (r'^(inceteaza|incetare)', 'Încetare'),
  (r'^(trimite|retrimite|caseaza|casare)', 'Casare / trimitere spre rejudecare'),
  (r'^(desfiinteaza|desfiintare)', 'Desființare'),
  (r'^(schimba|modifica)', 'Schimbă / modifică'),
  (r'^(mentine|mentinere)', 'Menține'),
  (r'^(regularizare|regulariz)', 'Regularizare'),
  (r'^(lasa|las)', 'Lasă nesoluționat'),
];

const _luni = [
  'ian.',
  'feb.',
  'mar.',
  'apr.',
  'mai',
  'iun.',
  'iul.',
  'aug.',
  'sep.',
  'oct.',
  'nov.',
  'dec.',
];

/// Toate numele de părți din dosare, cu numărul de dosare în care apar, cele
/// mai frecvente întâi (pentru alegerea „O parte anume”).
List<(String, int)> partiDinDosare(Iterable<DosarSalvat> dosare) {
  final nume = <String, String>{};
  final numar = <String, int>{};
  for (final s in dosare) {
    final vazute = <String>{};
    for (final p in s.dosar.parti) {
      final k = ClientService.numeParte(p.nume);
      if (k.isEmpty || !vazute.add(k)) continue;
      nume.putIfAbsent(k, () => p.nume.trim().replaceAll(RegExp(r'\s+'), ' '));
      numar[k] = (numar[k] ?? 0) + 1;
    }
  }
  final l = [for (final e in numar.entries) (nume[e.key]!, e.value)]
    ..sort((a, b) => b.$2 != a.$2 ? b.$2.compareTo(a.$2) : a.$1.compareTo(b.$1));
  return l;
}

/// Calculează statistica [c] pe [dosare] (deja filtrate). [completul] dă
/// completul unui dosar (vezi filtrele de la Dosare urmărite).
RezultatStatistica calculeazaStatistica(
  Configurare c,
  Iterable<DosarSalvat> dosare, {
  required ClientService clienti,
  required DateTime acum,
  String? Function(Dosar d)? completul,
}) {
  final masura = c.masuraEfectiva;
  final impartire = c.impartireEfectiva;
  final cautat = ClientService.numeParte(c.parte);
  final azi = DateTime(acum.year, acum.month, acum.day);

  Parte? parteaDin(Dosar d) => switch (c.perspectiva) {
    Perspectiva.parteaMea => clienti.parteaClientului(d),
    Perspectiva.parte =>
      cautat.isEmpty
          ? null
          : d.parti.where((p) => ClientService.numeParte(p.nume) == cautat).firstOrNull,
    Perspectiva.toate => null,
  };

  final randuri = <String, RandStatistica>{};
  final total = RandStatistica('Total');
  final calitati = <String, int>{};

  String cheieRand(Dosar d, Parte? p, DateTime? data) {
    String sauNeprecizat(String s) => s.trim().isEmpty ? 'Neprecizat' : s.trim();
    return switch (impartire) {
      Impartire.instanta => sauNeprecizat(d.instanta),
      Impartire.complet => sauNeprecizat(completul?.call(d) ?? ''),
      Impartire.materie => sauNeprecizat(d.categorie),
      Impartire.obiect => sauNeprecizat(d.obiect.toLowerCase()),
      Impartire.stadiu => sauNeprecizat(d.stadiuProcesual),
      Impartire.calitate => sauNeprecizat(p?.calitate ?? ''),
      Impartire.anDosar => d.data == null ? 'Neprecizat' : '${d.data!.year}',
      Impartire.luna => data == null ? 'Fără dată' : '${_luni[data.month - 1]} ${data.year}',
      Impartire.nimic => 'Toate',
    };
  }

  void numara(DosarSalvat s, Parte? p, DateTime? data, String cat, {int? zile}) {
    final k = cheieRand(s.dosar, p, data);
    randuri
        .putIfAbsent(k, () => RandStatistica(k))
        ._adauga(cat, s, zileDurata: zile, parte: p, data: data);
    total._adauga(cat, s, zileDurata: zile, parte: p, data: data);
  }

  bool inAn(DateTime? d) => c.ani.isEmpty || c.ani.contains(d?.year);

  for (final s in dosare) {
    final d = s.dosar;
    final p = parteaDin(d);
    if (c.cuParte && p == null) continue;
    if (p != null) {
      final cal = p.calitate.trim().isEmpty ? 'Neprecizat' : p.calitate.trim();
      calitati[cal] = (calitati[cal] ?? 0) + 1;
    }
    final h = ultimaHotarare(d);
    final dataH = h?.dataPronuntare ?? h?.data;
    switch (masura) {
      case Masura.rezultat:
        if (h == null) {
          if (c.ani.isEmpty || d.sedinte.any((t) => inAn(t.data))) {
            numara(s, p, null, catInCurs);
          }
        } else if (inAn(dataH)) {
          final r = rezultatPentruClient(p, h);
          numara(s, p, dataH, switch (r) {
            'Favorabil' => catFavorabil,
            'Parțial' => catPartial,
            'Nefavorabil' => catNefavorabil,
            _ => catNeclar,
          });
        }
      case Masura.solutii:
        if (h == null) {
          if (c.ani.isEmpty || d.sedinte.any((t) => inAn(t.data))) {
            numara(s, p, null, catInCurs);
          }
        } else if (inAn(dataH)) {
          numara(s, p, dataH, switch (tipSolutie(h)) {
            TipSolutie.admite => catAdmite,
            TipSolutie.admiteInParte => catAdmiteInParte,
            TipSolutie.respinge => catRespinge,
            _ => numeSolutieDetaliat(h),
          });
        }
      case Masura.termene:
        for (final t in d.sedinte) {
          final z = t.data;
          if (z == null || !inAn(z)) continue;
          final cat = !z.isBefore(azi)
              ? catViitoare
              : tipSolutie(t) == TipSolutie.amanare
              ? catAmanari
              : identical(t, h) || (t.solutie.isNotEmpty && tipSolutie(t) != TipSolutie.alta)
              ? catHotarari
              : catAlteTermene;
          numara(s, p, z, cat);
        }
      case Masura.durata:
        final inreg = d.data;
        if (h == null || inreg == null || dataH == null || !inAn(dataH)) continue;
        final zile = dataH.difference(inreg).inDays;
        if (zile < 0) continue;
        numara(
          s,
          p,
          dataH,
          zile < 183
              ? catSub6Luni
              : zile < 365
              ? cat6la12
              : zile < 730
              ? cat1la2Ani
              : catPeste2Ani,
          zile: zile,
        );
      case Masura.dosare:
        if (!inAn(d.data)) continue;
        numara(s, p, d.data, catDosare);
    }
  }

  final lista = randuri.values.toList()
    ..sort((a, b) {
      if (impartire == Impartire.anDosar || impartire == Impartire.luna) {
        final x = a.dosare.isEmpty ? 0 : _cheieTimp(a.eticheta);
        final y = b.dosare.isEmpty ? 0 : _cheieTimp(b.eticheta);
        return y.compareTo(x);
      }
      return b.total != a.total ? b.total.compareTo(a.total) : a.eticheta.compareTo(b.eticheta);
    });
  // Soluțiile din afara listei fixe (declinare, suspendare…) apar și ele,
  // în ordinea numărului, înainte de „În curs”.
  final fixe = categoriiMasura(masura);
  var extra = [
    for (final k in total.numar.keys)
      if (!fixe.contains(k)) k,
  ]..sort((a, b) => total.n(b).compareTo(total.n(a)));
  // Cel mult 4 soluții cu nume; cele mai rare se strâng în „Alte soluții”.
  if (extra.length > 4) {
    final rare = extra.sublist(4).toSet();
    for (final x in [...lista, total]) {
      x._muta(rare, catAlte);
    }
    extra = [...extra.take(4), catAlte];
  }
  final categorii = extra.isEmpty
      ? fixe
      : [
          for (final k in fixe)
            if (k != catAlte && k != catInCurs) k,
          ...extra,
          if (fixe.contains(catInCurs)) catInCurs,
        ];
  return RezultatStatistica(
    config: c,
    categorii: categorii,
    unitate: masura == Masura.termene ? 'termene' : 'dosare',
    randuri: lista,
    total: total,
    calitati: calitati,
  );
}

/// „mar. 2026” → 202603, „2025” → 202500, ca să ordonăm cronologic.
int _cheieTimp(String e) {
  final p = e.split(' ');
  if (p.length == 2) {
    final l = _luni.indexOf(p[0]);
    return (int.tryParse(p[1]) ?? 0) * 100 + (l < 0 ? 0 : l + 1);
  }
  return (int.tryParse(e) ?? 0) * 100;
}

/// Primele [cate] rânduri, iar restul strânse în „Alte N” (dacă sunt mai
/// mult de unul în plus).
List<RandStatistica> randuriDeAratat(List<RandStatistica> r, {int cate = 8}) {
  if (r.length <= cate + 1) return r;
  final alte = RandStatistica('Alte ${r.length - cate}');
  for (final x in r.skip(cate)) {
    x.numar.forEach((k, v) => alte.numar[k] = alte.n(k) + v);
    alte.dosare.addAll(x.dosare);
    alte.zile.addAll(x.zile);
  }
  return [...r.take(cate), alte];
}
