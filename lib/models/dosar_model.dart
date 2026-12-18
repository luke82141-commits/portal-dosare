import '../utils/instante.dart';

DateTime? _data(Object? v) => v is String ? DateTime.tryParse(v) : null;

class Parte {
  final String nume;
  final String calitate;

  const Parte({required this.nume, required this.calitate});

  factory Parte.fromJson(Map<String, dynamic> j) =>
      Parte(nume: j['nume'] ?? '', calitate: j['calitate'] ?? '');

  Map<String, dynamic> toJson() => {'nume': nume, 'calitate': calitate};
}

class Sedinta {
  final String complet;
  final DateTime? data;
  final String ora;
  final String solutie;
  final String solutieSumar;
  final DateTime? dataPronuntare;

  /// Tipul documentului emis (valoare brută de la portal, ex. "incheieredesedinta").
  final String document;
  final String numarDocument;
  final DateTime? dataDocument;

  const Sedinta({
    required this.complet,
    required this.data,
    required this.ora,
    required this.solutie,
    required this.solutieSumar,
    this.dataPronuntare,
    this.document = '',
    this.numarDocument = '',
    this.dataDocument,
  });

  /// True dacă instanța a publicat o soluție pentru acest termen.
  bool get arePronuntare => solutie.isNotEmpty || solutieSumar.isNotEmpty;

  factory Sedinta.fromJson(Map<String, dynamic> j) => Sedinta(
        complet: j['complet'] ?? '',
        data: _data(j['data']),
        ora: j['ora'] ?? '',
        solutie: j['solutie'] ?? '',
        solutieSumar: j['solutieSumar'] ?? '',
        dataPronuntare: _data(j['dataPronuntare']),
        document: j['document'] ?? '',
        numarDocument: j['numarDocument'] ?? '',
        dataDocument: _data(j['dataDocument']),
      );

  Map<String, dynamic> toJson() => {
        'complet': complet,
        'data': data?.toIso8601String(),
        'ora': ora,
        'solutie': solutie,
        'solutieSumar': solutieSumar,
        'dataPronuntare': dataPronuntare?.toIso8601String(),
        'document': document,
        'numarDocument': numarDocument,
        'dataDocument': dataDocument?.toIso8601String(),
      };
}

class CaleAtac {
  final DateTime? dataDeclarare;
  final String parteDeclaratoare;
  final String tip;

  const CaleAtac({
    required this.dataDeclarare,
    required this.parteDeclaratoare,
    required this.tip,
  });

  factory CaleAtac.fromJson(Map<String, dynamic> j) => CaleAtac(
        dataDeclarare: _data(j['dataDeclarare']),
        parteDeclaratoare: j['parteDeclaratoare'] ?? '',
        tip: j['tip'] ?? '',
      );

  Map<String, dynamic> toJson() => {
        'dataDeclarare': dataDeclarare?.toIso8601String(),
        'parteDeclaratoare': parteDeclaratoare,
        'tip': tip,
      };
}

class Dosar {
  final String numar;
  final DateTime? data;

  /// Codul instanței așa cum îl întoarce portalul (ex. "JudecatoriaSECTORUL1BUCURESTI").
  /// Pentru afișare folosește [instanta].
  final String institutie;
  final String obiect;
  final String stadiuProcesual;
  final String sectie;
  final String categorie;
  final DateTime? dataModificare;
  final List<Parte> parti;
  final List<Sedinta> sedinte;
  final List<CaleAtac> caiAtac;

  /// De unde vin datele: gol = portal.just.ro, altfel adresa noului portal
  /// (portal.csm1909.ro), pe care trec instanțele odată cu ECRIS V.
  final String sursa;

  /// True când noul portal a dat doar rândul din lista de rezultate, fără
  /// detalii (ședințe, părți complete), de obicei pentru că cererea de
  /// detalii a eșuat. Un asemenea dosar nu înlocuiește datele salvate. Nu se
  /// salvează.
  final bool faraDetalii;

  const Dosar({
    required this.numar,
    required this.data,
    required this.institutie,
    required this.obiect,
    required this.stadiuProcesual,
    required this.sectie,
    required this.categorie,
    required this.parti,
    required this.sedinte,
    this.dataModificare,
    this.caiAtac = const [],
    this.sursa = '',
    this.faraDetalii = false,
  });

  /// Portalul de pe care sunt luate datele, pentru afișare.
  String get sursaPortal => sursa.isEmpty ? 'portal.just.ro' : sursa;

  /// Același număr de dosar poate exista la mai multe instanțe (fond, apel,
  /// recurs), deci identificarea se face după număr + instanță.
  String get cheie => '$numar|$institutie';

  /// Același dosar, cu codul instanței scris altfel (ex. aceeași instanță,
  /// cu majuscule diferite pe cele două portaluri).
  Dosar cuInstitutia(String cod) => Dosar(
        numar: numar,
        data: data,
        institutie: cod,
        obiect: obiect,
        stadiuProcesual: stadiuProcesual,
        sectie: sectie,
        categorie: categorie,
        dataModificare: dataModificare,
        parti: parti,
        sedinte: sedinte,
        caiAtac: caiAtac,
        sursa: sursa,
        faraDetalii: faraDetalii,
      );

  /// Numele instanței, lizibil: "Judecătoria Sectorul 1 București".
  String get instanta => numeInstanta(institutie);

  /// Părțile pe scurt, pentru liste: „Popescu Ion (Reclamant), Exemplu SRL
  /// (Pârât) +3”. Ajută la recunoașterea dosarului după nume, nu după număr.
  /// Gol dacă portalul nu dă părți.
  String partiPeScurt({int cate = 2}) {
    final cuNume = [for (final p in parti) if (p.nume.trim().isNotEmpty) p];
    if (cuNume.isEmpty) return '';
    final primele = [
      for (final p in cuNume.take(cate))
        p.calitate.trim().isEmpty ? p.nume.trim() : '${p.nume.trim()} (${p.calitate.trim()})',
    ].join(', ');
    final rest = cuNume.length - cate;
    return rest > 0 ? '$primele +$rest' : primele;
  }

  /// Ședințele, de la cea mai recentă la cea mai veche.
  List<Sedinta> get sedinteSortate {
    final l = [...sedinte];
    l.sort((a, b) {
      final da = a.data, db = b.data;
      if (da == null || db == null) return da == null ? (db == null ? 0 : 1) : -1;
      return db.compareTo(da);
    });
    return l;
  }

  factory Dosar.fromJson(Map<String, dynamic> j) => Dosar(
        numar: j['numar'] ?? '',
        data: _data(j['data']),
        institutie: j['institutie'] ?? '',
        obiect: j['obiect'] ?? '',
        stadiuProcesual: j['stadiuProcesual'] ?? '',
        sectie: j['sectie'] ?? '',
        categorie: j['categorie'] ?? '',
        dataModificare: _data(j['dataModificare']),
        parti: [for (final p in (j['parti'] as List? ?? [])) Parte.fromJson(p)],
        sedinte: [for (final s in (j['sedinte'] as List? ?? [])) Sedinta.fromJson(s)],
        caiAtac: [for (final c in (j['caiAtac'] as List? ?? [])) CaleAtac.fromJson(c)],
        sursa: j['sursa'] ?? '',
      );

  Map<String, dynamic> toJson() => {
        'numar': numar,
        'data': data?.toIso8601String(),
        'institutie': institutie,
        'obiect': obiect,
        'stadiuProcesual': stadiuProcesual,
        'sectie': sectie,
        'categorie': categorie,
        'dataModificare': dataModificare?.toIso8601String(),
        'parti': [for (final p in parti) p.toJson()],
        'sedinte': [for (final s in sedinte) s.toJson()],
        'caiAtac': [for (final c in caiAtac) c.toJson()],
        if (sursa.isNotEmpty) 'sursa': sursa,
      };
}

/// O schimbare detectată pe portal la un dosar din bibliotecă.
class Modificare {
  final DateTime detectataLa;
  final String text;

  const Modificare({required this.detectataLa, required this.text});

  factory Modificare.fromJson(Map<String, dynamic> j) => Modificare(
        detectataLa: _data(j['detectataLa']) ?? DateTime.fromMillisecondsSinceEpoch(0),
        text: j['text'] ?? '',
      );

  Map<String, dynamic> toJson() =>
      {'detectataLa': detectataLa.toIso8601String(), 'text': text};
}

/// Un dosar salvat în bibliotecă, împreună cu istoricul schimbărilor detectate.
/// O ședință sau o soluție care a apărut pe portal și apoi a fost scoasă.
/// O păstrăm, tăiată, ca să nu se piardă ce s-a văzut.
class SedintaStearsa {
  final Sedinta sedinta;
  final DateTime stearsaLa;

  /// true = doar soluția a fost retrasă (termenul a rămas pe portal).
  final bool doarSolutia;

  const SedintaStearsa({
    required this.sedinta,
    required this.stearsaLa,
    this.doarSolutia = false,
  });

  factory SedintaStearsa.fromJson(Map<String, dynamic> j) => SedintaStearsa(
        sedinta: Sedinta.fromJson(Map<String, dynamic>.from(j['sedinta'] as Map)),
        stearsaLa: _data(j['stearsaLa']) ?? DateTime.fromMillisecondsSinceEpoch(0),
        doarSolutia: j['doarSolutia'] == true,
      );

  Map<String, dynamic> toJson() => {
        'sedinta': sedinta.toJson(),
        'stearsaLa': stearsaLa.toIso8601String(),
        if (doarSolutia) 'doarSolutia': true,
      };
}

const _nimic = Object();

class DosarSalvat {
  final Dosar dosar;
  final DateTime adaugatLa;
  final DateTime? ultimaVerificare;

  /// Cele mai recente primele.
  final List<Modificare> modificari;

  /// Câte dintre [modificari] nu au fost încă văzute de utilizator.
  final int necitite;

  /// De câte verificări la rând portalul a răspuns, dar fără acest dosar.
  final int lipsaLaRand;

  /// De când nu mai apare pe portal (după mai multe verificări la rând);
  /// null = apare. Datele salvate rămân neatinse.
  final DateTime? scosDePePortal;

  /// Ședințele și soluțiile scoase de pe portal, păstrate tăiate.
  final List<SedintaStearsa> sedinteSterse;

  const DosarSalvat({
    required this.dosar,
    required this.adaugatLa,
    this.ultimaVerificare,
    this.modificari = const [],
    this.necitite = 0,
    this.lipsaLaRand = 0,
    this.scosDePePortal,
    this.sedinteSterse = const [],
  });

  DosarSalvat copyWith({
    Dosar? dosar,
    DateTime? ultimaVerificare,
    List<Modificare>? modificari,
    int? necitite,
    int? lipsaLaRand,
    Object? scosDePePortal = _nimic,
    List<SedintaStearsa>? sedinteSterse,
  }) =>
      DosarSalvat(
        dosar: dosar ?? this.dosar,
        adaugatLa: adaugatLa,
        ultimaVerificare: ultimaVerificare ?? this.ultimaVerificare,
        modificari: modificari ?? this.modificari,
        necitite: necitite ?? this.necitite,
        lipsaLaRand: lipsaLaRand ?? this.lipsaLaRand,
        scosDePePortal: identical(scosDePePortal, _nimic)
            ? this.scosDePePortal
            : scosDePePortal as DateTime?,
        sedinteSterse: sedinteSterse ?? this.sedinteSterse,
      );

  factory DosarSalvat.fromJson(Map<String, dynamic> j) => DosarSalvat(
        dosar: Dosar.fromJson(j['dosar']),
        adaugatLa: _data(j['adaugatLa']) ?? DateTime.now(),
        ultimaVerificare: _data(j['ultimaVerificare']),
        modificari: [
          for (final m in (j['modificari'] as List? ?? [])) Modificare.fromJson(m),
        ],
        necitite: j['necitite'] ?? 0,
        lipsaLaRand: j['lipsa'] is int ? j['lipsa'] as int : 0,
        scosDePePortal: _data(j['scos']),
        sedinteSterse: [
          for (final x in (j['sterse'] as List? ?? const []))
            if (x is Map) SedintaStearsa.fromJson(Map<String, dynamic>.from(x)),
        ],
      );

  /// Câmpurile noi apar doar când au valoare, ca dosarele obișnuite să nu
  /// ocupe mai mult loc în cont.
  Map<String, dynamic> toJson() => {
        'dosar': dosar.toJson(),
        'adaugatLa': adaugatLa.toIso8601String(),
        'ultimaVerificare': ultimaVerificare?.toIso8601String(),
        'modificari': [for (final m in modificari) m.toJson()],
        'necitite': necitite,
        if (lipsaLaRand > 0) 'lipsa': lipsaLaRand,
        if (scosDePePortal != null) 'scos': scosDePePortal!.toIso8601String(),
        if (sedinteSterse.isNotEmpty) 'sterse': [for (final x in sedinteSterse) x.toJson()],
      };
}
