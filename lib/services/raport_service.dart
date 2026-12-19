import '../models/dosar_model.dart';
import '../utils/formatare.dart';
import 'calendar_sync_service.dart' show rezumatParti;
import 'client_service.dart';

/// Rapoartele Pro: săptămânal, lunar și anual. Tot ce e aici e calcul pur,
/// din dosarele salvate; exportul în PDF și Word e în raport_export.dart.
enum PerioadaRaport { saptamanal, lunar, anual }

const lunileAnului = [
  'ianuarie',
  'februarie',
  'martie',
  'aprilie',
  'mai',
  'iunie',
  'iulie',
  'august',
  'septembrie',
  'octombrie',
  'noiembrie',
  'decembrie',
];

/// Intervalul [inceput, sfarsit) al unei perioade de raportare.
class IntervalRaport {
  final PerioadaRaport perioada;
  final DateTime inceput;

  /// Exclusiv: prima zi de după perioadă.
  final DateTime sfarsit;

  const IntervalRaport._(this.perioada, this.inceput, this.sfarsit);

  /// Perioada care conține ziua [zi]: săptămâna de luni până duminică, luna
  /// calendaristică sau anul.
  factory IntervalRaport.pentru(PerioadaRaport perioada, DateTime zi) {
    final z = DateTime(zi.year, zi.month, zi.day);
    return switch (perioada) {
      PerioadaRaport.saptamanal => () {
        final luni = DateTime(z.year, z.month, z.day - (z.weekday - 1));
        return IntervalRaport._(perioada, luni, DateTime(luni.year, luni.month, luni.day + 7));
      }(),
      PerioadaRaport.lunar => IntervalRaport._(
        perioada,
        DateTime(z.year, z.month),
        DateTime(z.year, z.month + 1),
      ),
      PerioadaRaport.anual => IntervalRaport._(perioada, DateTime(z.year), DateTime(z.year + 1)),
    };
  }

  IntervalRaport get precedent =>
      IntervalRaport.pentru(perioada, inceput.subtract(const Duration(days: 1)));
  IntervalRaport get urmator => IntervalRaport.pentru(perioada, sfarsit);

  /// Ultima zi inclusă.
  DateTime get ultimaZi => DateTime(sfarsit.year, sfarsit.month, sfarsit.day - 1);

  bool contine(DateTime? d) => d != null && !d.isBefore(inceput) && d.isBefore(sfarsit);

  /// „01.11.2026 – 30.11.2026”.
  String get text => '${formateazaData(inceput)} – ${formateazaData(ultimaZi)}';

  /// Eticheta scurtă din ecran: „9 – 15 nov. 2026”, „Noiembrie 2026”, „Anul 2026”.
  String get eticheta => switch (perioada) {
    PerioadaRaport.saptamanal => text,
    PerioadaRaport.lunar => '${_majuscula(lunileAnului[inceput.month - 1])} ${inceput.year}',
    PerioadaRaport.anual => 'Anul ${inceput.year}',
  };

  /// Pentru titlu: „săptămânal”, „lunar”, „anual”.
  String get adjectiv => switch (perioada) {
    PerioadaRaport.saptamanal => 'săptămânal',
    PerioadaRaport.lunar => 'lunar',
    PerioadaRaport.anual => 'anual',
  };
}

String _majuscula(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

enum TipSolutie { admite, admiteInParte, respinge, amanare, alta }

String _fara(String s) => s
    .toLowerCase()
    .replaceAll('ţ', 'ț')
    .replaceAll('ş', 'ș')
    .replaceAll('ă', 'a')
    .replaceAll('â', 'a')
    .replaceAll('î', 'i')
    .replaceAll('ș', 's')
    .replaceAll('ț', 't');

/// Felul soluției, după primul cuvânt al soluției publicate de instanță.
/// „Respinge excepția… Admite acțiunea” contează ca „respinge” doar dacă
/// portalul nu a dat un tip separat; de aceea întâi se citește [Sedinta.solutie].
TipSolutie tipSolutie(Sedinta s) {
  // Portalul scrie des doar „Admite” la soluție; rezumatul spune ce s-a admis.
  if (_procedurala(s) != null) return TipSolutie.alta;
  for (final text in [s.solutie, s.solutieSumar]) {
    final t = _fara(text).replaceAll(RegExp(r'[,;:]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (t.isEmpty) continue;
    // Prima frază: „Admite excepția necompetenței… Declină competența” e o
    // declinare, nu o admitere pe fond.
    final fraza = t.split(RegExp(r'\.\s')).first;
    if (RegExp(r'^admi(te|sa|s)\w* (in )?exceptia').hasMatch(fraza) ||
        t.contains('declina competenta')) {
      return TipSolutie.alta;
    }
    if (RegExp(r'^(admi(te|sa|s)\w* in parte|partial admis|admis partial)').hasMatch(t)) {
      return TipSolutie.admiteInParte;
    }
    if (RegExp(r'^admi(te|sa|s)').hasMatch(t)) return TipSolutie.admite;
    if (RegExp(r'^(respin|nefondat|neintemeiat|inadmisibil)').hasMatch(t)) {
      return TipSolutie.respinge;
    }
    if (RegExp(r'^(amana|amanare|amanarea)').hasMatch(t)) return TipSolutie.amanare;
    // Soluțiile din căile de atac, cum le scrie portalul: hotărârea
    // schimbată sau desființată = calea de atac admisă; menținută = respinsă.
    if (RegExp(r'^(schimbat|schimba\w*|modificat|modifica\w*) (in )?(parte|partial)').hasMatch(t)) {
      return TipSolutie.admiteInParte;
    }
    if (RegExp(r'^(schimbat|schimba\w*|modificat|modifica\w*|desfiint\w*|casat|caseaza|anulat)')
        .hasMatch(t)) {
      return TipSolutie.admite;
    }
    if (RegExp(r'^(mentin\w*|mentinut|pastrat|confirmat)').hasMatch(t)) return TipSolutie.respinge;
    // Un cod scurt necunoscut (ex. din ECRIS): încearcă rezumatul.
    if (identical(text, s.solutie) &&
        t.split(' ').length <= 3 &&
        !_solutiiCunoscute.any((x) => RegExp(x.$1).hasMatch(t))) {
      continue;
    }
    return TipSolutie.alta;
  }
  return TipSolutie.alta;
}

/// Numele soluției, pentru cele care nu sunt admite / respinge: „Alte
/// soluții” se desface în soluțiile date efectiv (declinare, suspendare…).
/// Numele rândurilor din „Hotărâri pronunțate”, spus pe față.
String etichetaSolutieRaport(String categorie) => switch (categorie) {
  'Favorabil' => 'Favorabile părții mele',
  'Parțial' => 'Parțial favorabile părții mele',
  'Nefavorabil' => 'Nefavorabile părții mele',
  'Fără calitate clară' => 'Pe fond, fără partea mea marcată',
  faraEfect => 'Fără efect asupra părții mele (calea de atac a Parchetului)',
  _ => categorie,
};

String numeSolutieDetaliat(Sedinta h) {
  final procedurala = _procedurala(h);
  if (procedurala != null) return procedurala;
  String fara(String x) => x
      .toLowerCase()
      .replaceAll(RegExp('[ăâ]'), 'a')
      .replaceAll('î', 'i')
      .replaceAll(RegExp('[șş]'), 's')
      .replaceAll(RegExp('[țţ]'), 't');
  for (final text in [h.solutie, h.solutieSumar]) {
    final t = fara(text).trim();
    if (t.isEmpty) continue;
    // „Soluționare”, „Hotărâre”: portalul nu spune soluția aici, ci în rezumat.
    if (RegExp(r'^(solutionare|hotarare|pronuntare|solutie)\W*$').hasMatch(t)) continue;
    for (final (re, nume) in _solutiiCunoscute) {
      if (RegExp(re).hasMatch(t)) return nume;
    }
    // „În temeiul art. …”, „În baza …”: începutul nu spune soluția.
    if (RegExp(r'^(in temeiul|in baza|potrivit|conform)').hasMatch(t)) return 'Alte soluții';
    // Altfel, primele cuvinte ale soluției, cum le scrie instanța.
    final cuvinte = text.trim().split(RegExp(r'\s+')).take(3).join(' ');
    final scurt = cuvinte.length > 28 ? '${cuvinte.substring(0, 27)}…' : cuvinte;
    return scurt.isEmpty
        ? 'Alte soluții'
        : '${scurt[0].toUpperCase()}${scurt.substring(1).toLowerCase()}';
  }
  return 'Fără soluție publicată';
}

/// Încheierile date în timpul procesului (termen, probe, recuzare, erori
/// materiale…): numele lor, sau null dacă textul e o soluție a cauzei.
/// Se uită doar la primele cuvinte, ca „Admite acțiunea… ajutor public
/// judiciar” de la final să rămână o admitere.
String? incheiereProcedurala(String text) {
  final t = _fara(text).replaceAll(RegExp(r'[,;:]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  final inceput = t.split(' ').take(10).join(' ');
  if (!RegExp(r'^(admi|respin|ia act|dispune|incuviint|aproba|constata)').hasMatch(inceput)) {
    return null;
  }
  for (final (re, nume) in _incheieriProcedurale) {
    if (RegExp(re).hasMatch(inceput)) return nume;
  }
  return null;
}

/// „Admite sesizarea… preschimbarea termenului”, „Respinge cererea de
/// recuzare”: o încheiere în timpul procesului, nu soluția cauzei. Se citește
/// prima frază a soluției și a rezumatului.
String? _procedurala(Sedinta s) {
  for (final text in [s.solutie, s.solutieSumar]) {
    final n = incheiereProcedurala(text.split(RegExp(r'\.\s')).first);
    if (n != null) return n;
  }
  return null;
}

const _incheieriProcedurale = [
  (r'preschimb', 'Preschimbarea termenului'),
  (r'eroar\w* material|indrept\w* (a )?eror', 'Îndreptare eroare materială'),
  (r'lamurir\w* (a )?dispozitiv', 'Lămurire dispozitiv'),
  (r'recuz', 'Recuzare'),
  (r'abtiner', 'Abținere'),
  (
    r'ajutor\w* public judiciar|scutir\w* (de )?(la )?(plata )?tax|esalonar\w* (a )?(plat|tax)|reduc\w* (a )?tax|reexamin',
    'Taxă de timbru / ajutor public',
  ),
  (r'\bprob(a|e|ei|elor)\b|expertiz|martor|interogatori', 'Încuviințare probe'),
  (r'repune\w* pe rol|redeschid', 'Repunere pe rol'),
  (r'(cerer\w*|sesizar\w*) de amanare|amanar\w* (a )?(judecat|cauz)', 'Cerere de amânare'),
];

const _solutiiCunoscute = [
  (r'condamn', 'Condamnare'),
  (r'achit', 'Achitare'),
  (r'renunt\w* la aplicarea pedepsei', 'Renunțarea la aplicarea pedepsei'),
  (r'aman\w* aplicar\w* pedepsei', 'Amânarea aplicării pedepsei'),
  (r'inceteaza procesul penal|incetarea procesului penal', 'Încetarea procesului penal'),
  (r'declina competenta', 'Declinare competență'),
  (r'^admi\w* (in )?exceptia', 'Admite excepția'),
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

/// O hotărâre: soluție pe fond (admite, respinge) sau act de dispoziție
/// (sentință, decizie). Amânările și încheierile intermediare nu intră.
bool esteHotarare(Sedinta s) {
  if (!s.arePronuntare) return false;
  final tip = tipSolutie(s);
  if (tip == TipSolutie.amanare) return false;
  if (tip != TipSolutie.alta) return true;
  final doc = _fara(s.document);
  return doc.contains('hotarare') || doc.contains('sentinta') || doc.contains('decizie');
}

/// Un termen de judecată, pentru tabelele raportului.
class RandTermen {
  final Dosar dosar;
  final Sedinta sedinta;
  const RandTermen(this.dosar, this.sedinta);

  DateTime get moment {
    final p = sedinta.ora.split(':');
    return sedinta.data!.add(
      Duration(
        hours: int.tryParse(p.first) ?? 0,
        minutes: p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0,
      ),
    );
  }

  String get dataOra => sedinta.ora.isEmpty
      ? formateazaData(sedinta.data)
      : '${formateazaData(sedinta.data)}, ${sedinta.ora}';

  /// Cel mult trei părți, debitorul întâi la insolvență.
  List<String> get parti => [
    for (final r in rezumatParti(dosar, max: 3).skip(1)) r.replaceFirst('• ', ''),
  ];

  String get solutie =>
      scurteaza(sedinta.solutieSumar.isNotEmpty ? sedinta.solutieSumar : sedinta.solutie, 220);

  DateTime get dataHotarare => sedinta.dataPronuntare ?? sedinta.data!;

  /// „Hotărâre 388/2026” sau tipul documentului, dacă nu are număr.
  String get document => documentSedinta(sedinta);

  /// „Favorabil”, „Parțial”, „Nefavorabil” pentru partea mea, sau gol
  /// (partea mea nemarcată ori calitate neclară).
  String get rezultat =>
      rezultatPentruParti(ClientService.instance.partileMele(dosar), sedinta, toate: dosar.parti);
}

/// „Hotărâre 388/2026” sau tipul documentului, dacă nu are număr.
String documentSedinta(Sedinta sedinta) {
  final tip = switch (_fara(sedinta.document)) {
    final d when d.contains('hotarare') => 'Hotărâre',
    final d when d.contains('sentinta') => 'Sentință',
    final d when d.contains('decizie') => 'Decizie',
    final d when d.contains('incheiere') => 'Încheiere',
    _ => '',
  };
  if (sedinta.numarDocument.isEmpty) return tip;
  return '${tip.isEmpty ? 'Nr.' : tip} ${sedinta.numarDocument}';
}

class RandCaleAtac {
  final Dosar dosar;
  final CaleAtac cale;
  const RandCaleAtac(this.dosar, this.cale);
}

/// Judecătorie 0, tribunal 1, curte de apel 2, ÎCCJ și altele 3.
int nivelInstanta(Dosar d) {
  final i = '${d.institutie} ${d.instanta}'.toLowerCase();
  if (i.startsWith('judecatoria') || i.startsWith('judecătoria')) return 0;
  if (i.startsWith('tribunal')) return 1;
  if (i.contains('curte')) return 2;
  return 3;
}

/// Portalul arată aceeași cale de atac la fiecare etapă a dosarului (ex. apelul
/// apare și la tribunal, și la curtea de apel, cu numele părții scris puțin
/// diferit). Păstrăm o singură dată o cale (același număr, aceeași zi, același
/// tip, aceeași parte), de la instanța cea mai mică, unde a fost declarată.
/// Căile declarate de părți diferite rămân separate.
List<T> caiAtacUnice<T>(Iterable<T> randuri, Dosar Function(T) dosar, CaleAtac Function(T) cale) {
  String cheie(T r) {
    final c = cale(r), d = c.dataDeclarare;
    final zi = d == null ? '' : '${d.year}-${d.month}-${d.day}';
    return '${dosar(r).numar.trim()}|$zi|${c.tip.trim().toLowerCase()}';
  }

  final grupe = <String, List<T>>{};
  for (final r in randuri) {
    final lista = grupe[cheie(r)] ??= [];
    final i = lista.indexWhere(
      (x) => aceeasiParte(cale(x).parteDeclaratoare, cale(r).parteDeclaratoare),
    );
    if (i < 0) {
      lista.add(r);
    } else if (nivelInstanta(dosar(r)) < nivelInstanta(dosar(lista[i]))) {
      lista[i] = r;
    }
  }
  final pastrate = {for (final g in grupe.values) ...g};
  return [
    for (final r in randuri)
      if (pastrate.contains(r)) r,
  ];
}

/// „ISU «Șerban Cantacuzino» al județului Prahova” și „ISU al județului
/// Prahova” sunt aceeași parte: cuvintele unuia se regăsesc toate în celălalt.
bool aceeasiParte(String a, String b) {
  Set<String> cuvinte(String s) {
    const din = 'ăâîșşțţ', in_ = 'aaisstt';
    final t = StringBuffer();
    for (final ch in s.toLowerCase().split('')) {
      final i = din.indexOf(ch);
      t.write(i >= 0 ? in_[i] : ch);
    }
    return t.toString().split(RegExp(r'[^a-z0-9]+')).where((w) => w.length > 1).toSet();
  }

  final x = cuvinte(a), y = cuvinte(b);
  if (x.isEmpty || y.isEmpty) return x.isEmpty && y.isEmpty;
  final mic = x.length <= y.length ? x : y, mare = identical(mic, x) ? y : x;
  return mic.every(mare.contains);
}

/// Pe luni sau pe instanțe, pentru raportul anual.
class Repartizare {
  final String eticheta;
  final int dosare;
  final int termene;
  final int hotarari;
  const Repartizare(
    this.eticheta, {
    this.dosare = 0,
    required this.termene,
    required this.hotarari,
  });
}

/// Ce capitole intră în raportul descărcat (bifele „Ce include”).
enum ParteRaport {
  sinteza('Sinteză și indicatori'),
  termene('Termene din perioadă'),
  hotarari('Hotărâri pronunțate'),
  caiAtac('Căi de atac declarate'),
  urmatoare('Termene din perioada următoare');

  final String nume;
  const ParteRaport(this.nume);
}

const toateParteleRaport = {
  ParteRaport.sinteza,
  ParteRaport.termene,
  ParteRaport.hotarari,
  ParteRaport.caiAtac,
  ParteRaport.urmatoare,
};

class Raport {
  final IntervalRaport interval;
  final DateTime intocmitLa;
  final String beneficiar;
  final int dosareMonitorizate;
  final int instante;
  final List<RandTermen> termene;
  final List<RandTermen> hotarari;
  final List<RandCaleAtac> caiAtac;
  final List<RandTermen> urmatoare;
  final List<Repartizare> peLuni;
  final List<Repartizare> peInstante;
  final Set<ParteRaport> include;

  const Raport({
    required this.interval,
    required this.intocmitLa,
    required this.beneficiar,
    required this.dosareMonitorizate,
    required this.instante,
    required this.termene,
    required this.hotarari,
    required this.caiAtac,
    required this.urmatoare,
    required this.peLuni,
    required this.peInstante,
    this.include = toateParteleRaport,
  });

  Raport cuParti(Set<ParteRaport> parti) => Raport(
    interval: interval,
    intocmitLa: intocmitLa,
    beneficiar: beneficiar,
    dosareMonitorizate: dosareMonitorizate,
    instante: instante,
    termene: termene,
    hotarari: hotarari,
    caiAtac: caiAtac,
    urmatoare: urmatoare,
    peLuni: peLuni,
    peInstante: peInstante,
    include: parti,
  );

  bool get anual => interval.perioada == PerioadaRaport.anual;

  int get amanari => termene.where((t) => tipSolutie(t.sedinta) == TipSolutie.amanare).length;

  /// Hotărârile față de partea mea: favorabile, parțial, nefavorabile; apoi
  /// cele de fond la care partea mea nu e marcată (sau calitatea e neclară),
  /// apoi celelalte soluții (declinare, suspendare…), cele mai dese primele.
  List<(String, int)> get solutiiDefalcate {
    var fav = 0, partial = 0, nefav = 0, neclar = 0, faraEf = 0;
    final alte = <String, int>{};
    for (final h in hotarari) {
      switch (categorieHotarare(h)) {
        case 'Favorabil':
          fav++;
        case 'Parțial':
          partial++;
        case 'Nefavorabil':
          nefav++;
        case faraEfect:
          faraEf++;
        case 'Fără calitate clară':
          neclar++;
        case final n:
          alte[n] = (alte[n] ?? 0) + 1;
      }
    }
    final restul = alte.entries.toList()
      ..sort((a, b) => b.value != a.value ? b.value.compareTo(a.value) : a.key.compareTo(b.key));
    return [
      ('Favorabil', fav),
      ('Parțial', partial),
      ('Nefavorabil', nefav),
      if (faraEf > 0) (faraEfect, faraEf),
      if (neclar > 0) ('Fără calitate clară', neclar),
      for (final e in restul) (e.key, e.value),
    ];
  }

  /// Rândul din „Hotărâri pronunțate” în care intră hotărârea.
  static String categorieHotarare(RandTermen h) {
    final t = tipSolutie(h.sedinta);
    if (t == TipSolutie.admite || t == TipSolutie.admiteInParte || t == TipSolutie.respinge) {
      return switch (h.rezultat) {
        'Favorabil' || 'Parțial' || 'Nefavorabil' || faraEfect => h.rezultat,
        _ => 'Fără calitate clară',
      };
    }
    return numeSolutieDetaliat(h.sedinta);
  }

  /// Tabelul „Sinteză”: (indicator, valoare, subordonat).
  List<(String, String, bool)> get indicatori {
    final defalcate = solutiiDefalcate;
    return [
      ('Dosare monitorizate la data întocmirii', '$dosareMonitorizate', false),
      ('Termene de judecată în perioada de referință', '${termene.length}', false),
      ('Termene amânate', '$amanari', false),
      ('Hotărâri pronunțate', '${hotarari.length}', false),
      for (final (i, (nume, n)) in defalcate.indexed)
        if (i < 3 || n > 0) ('din care: ${etichetaSolutieRaport(nume).toLowerCase()}', '$n', true),
      ('Căi de atac declarate', '${caiAtac.length}', false),
      (_eticheteUrmatoare, '${urmatoare.length}', false),
    ];
  }

  String get _eticheteUrmatoare => switch (interval.perioada) {
    PerioadaRaport.saptamanal => 'Termene stabilite în săptămâna următoare',
    PerioadaRaport.lunar => 'Termene stabilite în luna următoare',
    PerioadaRaport.anual => 'Termene stabilite în primele 30 de zile ale anului următor',
  };

  /// Fraza de început a sintezei, în limbajul raportului.
  String get introducere {
    final d = dosareMonitorizate == 1 ? 'un dosar' : numarCu(dosareMonitorizate, 'dosare');
    final i = instante == 1 ? 'unei singure instanțe' : 'a ${numarCu(instante, 'instanțe')}';
    return 'În perioada de referință au fost monitorizate $d, aflate pe rolul $i. '
        'Situația se prezintă după cum urmează:';
  }
}

/// „3 dosare”, „42 de dosare”, „101 dosare”: după 20 (și la sute rotunde)
/// româna cere „de”.
String numarCu(int n, String plural) {
  final rest = n % 100;
  final de = n >= 20 && (rest == 0 || rest >= 20);
  return '$n ${de ? 'de ' : ''}$plural';
}

/// Construiește raportul pentru [interval] din dosarele salvate.
Raport construiesteRaport(
  List<DosarSalvat> salvate,
  IntervalRaport interval, {
  String beneficiar = '',
  DateTime? acum,
}) {
  final dosare = [for (final s in salvate) s.dosar];
  final termene = <RandTermen>[];
  final hotarari = <RandTermen>[];
  final urmatoare = <RandTermen>[];
  final caiAtac = <RandCaleAtac>[];

  final finalUrmatoare = switch (interval.perioada) {
    PerioadaRaport.anual => interval.sfarsit.add(const Duration(days: 30)),
    _ => interval.urmator.sfarsit,
  };

  for (final d in dosare) {
    for (final s in d.sedinte) {
      if (s.data == null) continue;
      if (interval.contine(s.data)) termene.add(RandTermen(d, s));
      if (!s.data!.isBefore(interval.sfarsit) && s.data!.isBefore(finalUrmatoare)) {
        urmatoare.add(RandTermen(d, s));
      }
      if (esteHotarare(s) && interval.contine(s.dataPronuntare ?? s.data)) {
        hotarari.add(RandTermen(d, s));
      }
    }
    for (final c in d.caiAtac) {
      if (interval.contine(c.dataDeclarare)) caiAtac.add(RandCaleAtac(d, c));
    }
  }
  termene.sort((a, b) => a.moment.compareTo(b.moment));
  urmatoare.sort((a, b) => a.moment.compareTo(b.moment));
  hotarari.sort((a, b) => a.dataHotarare.compareTo(b.dataHotarare));
  final unice = caiAtacUnice(caiAtac, (r) => r.dosar, (r) => r.cale);
  caiAtac
    ..clear()
    ..addAll(unice)
    ..sort((a, b) => a.cale.dataDeclarare!.compareTo(b.cale.dataDeclarare!));

  final peLuni = <Repartizare>[];
  final peInstante = <Repartizare>[];
  if (interval.perioada == PerioadaRaport.anual) {
    for (var m = 1; m <= 12; m++) {
      peLuni.add(
        Repartizare(
          _majuscula(lunileAnului[m - 1]),
          termene: termene.where((t) => t.sedinta.data!.month == m).length,
          hotarari: hotarari.where((h) => h.dataHotarare.month == m).length,
        ),
      );
    }
    final instante = {for (final d in dosare) d.instanta}.toList()..sort();
    for (final i in instante) {
      peInstante.add(
        Repartizare(
          i,
          dosare: dosare.where((d) => d.instanta == i).length,
          termene: termene.where((t) => t.dosar.instanta == i).length,
          hotarari: hotarari.where((h) => h.dosar.instanta == i).length,
        ),
      );
    }
    peInstante.sort((a, b) => b.dosare.compareTo(a.dosare));
  }

  return Raport(
    interval: interval,
    intocmitLa: acum ?? DateTime.now(),
    beneficiar: beneficiar.trim(),
    // Un dosar = un număr (fondul și căile de atac sunt etape).
    dosareMonitorizate: {for (final d in dosare) d.numar}.length,
    instante: {for (final d in dosare) d.institutie}.length,
    termene: termene,
    hotarari: hotarari,
    caiAtac: caiAtac,
    urmatoare: urmatoare,
    peLuni: peLuni,
    peInstante: peInstante,
  );
}

/// Textele fixe de la finalul raportului.
const mentiuniRaport = [
  'Prezentul raport are caracter informativ și a fost întocmit automat, pe baza informațiilor '
      'publicate pe portalurile instanțelor de judecată (portal.just.ro și portal.csm1909.ro) și pe site-ul Înaltei Curți '
      'de Casație și Justiție, disponibile la data întocmirii.',
  'Informațiile cuprinse în raport nu țin loc de comunicare a actelor de procedură și nu substituie '
      'consultarea dosarului la instanță. Pentru calculul termenelor procedurale se vor avea în '
      'vedere actele comunicate potrivit legii.',
  'Soluțiile sunt redate în forma publicată de instanță; formulările pe scurt rezumă dispozitivul și '
      'nu reproduc integral minuta.',
];

/// Numele fișierului: „Raport lunar 2026-11.pdf”.
String numeFisierRaport(Raport r, String extensie) {
  final i = r.interval.inceput;
  String d(int n) => n.toString().padLeft(2, '0');
  final perioada = switch (r.interval.perioada) {
    PerioadaRaport.saptamanal => '${i.year}-${d(i.month)}-${d(i.day)}',
    PerioadaRaport.lunar => '${i.year}-${d(i.month)}',
    PerioadaRaport.anual => '${i.year}',
  };
  return 'Raport ${r.interval.adjectiv} $perioada.$extensie';
}
