import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'retea.dart';

import '../data/instante_portal.dart';
import '../models/dosar_model.dart';

/// Client pentru noul portal al instanțelor (portal.csm1909.ro, sistemul
/// ECRIS V). Din noiembrie 2026 instanțele trec pe rând de pe portal.just.ro
/// pe acest portal (întâi curțile de apel Galați, Timișoara, Brașov, Bacău,
/// Oradea și Suceava, cu instanțele din raza lor).
///
/// Portalul are un API JSON public, fără cont:
/// * `GET  instances` – instanțele aflate deja pe portal;
/// * `POST Cautare/CautaDosare` – lista de dosare (număr, parte, obiect);
///   căutarea după parte sau obiect cere obligatoriu o instanță și întoarce
///   cel mult 100 de dosare;
/// * `POST Dosar` – detaliile unui dosar (părți, ședințe, căi de atac).
class PortalNouService {
  static final Uri _baza = Uri.parse('https://portal-be.csm1909.ro/api/');
  static const String sursa = 'portal.csm1909.ro';

  /// Câte dosare întoarce portalul la o căutare după parte sau obiect.
  static const int limitaPeInstanta = 100;

  /// Câte cereri trimitem deodată.
  static int cereriSimultane = 6;

  /// Peste atâtea dosare găsite nu mai cerem detaliile fiecăruia (părțile
  /// complete și ședințele); rămân datele din listă.
  static int maxDetalii = 150;

  static const Duration _timeout = Duration(seconds: 30);

  /// Cât așteptăm înainte de a cere din nou detaliile unui dosar.
  static Duration pauzaReincercare = const Duration(seconds: 2);

  /// Lista instanțelor se schimbă doar când mai trece o curte de apel pe
  /// portal; o ținem minte câteva ore.
  static List<InstantaNoua>? _instante;
  static DateTime? _instanteLa;
  static const Duration _valabilitateInstante = Duration(hours: 6);

  final http.Client _client;

  PortalNouService({http.Client? client}) : _client = client ?? clientRetea();

  /// Pentru teste.
  static void golesteCache() {
    _instante = null;
    _instanteLa = null;
  }

  static const Map<String, String> _antete = kIsWeb
      // În browser, Origin și Referer le pune browserul (nu se pot seta).
      ? {'Content-Type': 'application/json', 'Accept': 'application/json'}
      : {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'Origin': 'https://portal.csm1909.ro',
          'Referer': 'https://portal.csm1909.ro/',
        };

  Future<dynamic> _cere(String cale, [Object? corp]) async {
    final uri = _baza.resolve(cale);
    final http.Response r;
    try {
      r = await (corp == null
              ? _client.get(uri, headers: _antete)
              : _client.post(uri, headers: _antete, body: jsonEncode(corp)))
          .timeout(_timeout);
    } catch (e) {
      throw PortalNouException('Nu s-a putut contacta noul portal al instanțelor: $e');
    }
    if (r.statusCode != 200) {
      throw PortalNouException('Noul portal al instanțelor a răspuns cu eroarea ${r.statusCode}.');
    }
    try {
      return jsonDecode(utf8.decode(r.bodyBytes));
    } catch (_) {
      throw PortalNouException('Noul portal al instanțelor a trimis un răspuns necunoscut.');
    }
  }

  /// Instanțele aflate deja pe noul portal.
  Future<List<InstantaNoua>> instante() async {
    final la = _instanteLa;
    final cache = _instante;
    if (cache != null && la != null && DateTime.now().difference(la) < _valabilitateInstante) {
      return cache;
    }
    final j = await _cere('instances');
    final l = [
      for (final i in (j as List? ?? const []))
        if (i is Map && i['id'] is int && i['denumire'] is String)
          InstantaNoua(i['id'] as int, i['denumire'] as String),
    ];
    _instante = l;
    _instanteLa = DateTime.now();
    return l;
  }

  /// Caută dosare pe noul portal, cu aceleași criterii ca pe portal.just.ro.
  /// [institutie] e codul de pe portal.just.ro (ex. „TribunalulTIMIS”);
  /// dacă instanța nu e (încă) pe noul portal, nu întoarce nimic.
  Future<RezultatPortalNou> cautaDosare({
    String numarDosar = '',
    String obiectDosar = '',
    String numeParte = '',
    String institutie = '',
    DateTime? dataStart,
    DateTime? dataStop,
  }) async {
    final numar = numarDosar.trim();
    final obiect = obiectDosar.trim();
    final parte = numeParte.trim();
    if (numar.isEmpty && obiect.isEmpty && parte.isEmpty) {
      return const RezultatPortalNou([], false);
    }

    // Instanțele în care căutăm: cea aleasă, toate (căutare după parte sau
    // obiect fără instanță) sau niciuna anume (căutare după număr).
    List<int?> idInstante;
    final cod = institutie.trim();
    if (cod.isNotEmpty) {
      final id = (await instante()).where((i) => i.cod.toLowerCase() == cod.toLowerCase()).firstOrNull?.id;
      if (id == null) return const RezultatPortalNou([], false);
      idInstante = [id];
    } else if (numar.isNotEmpty) {
      idInstante = [null];
    } else {
      idInstante = [for (final i in await instante()) i.id];
    }

    String? zi(DateTime? d) => d == null
        ? null
        : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}'
              '-${d.day.toString().padLeft(2, '0')}T00:00:00';

    final liste = await _inParalel(idInstante, (id) async {
      final j = await _cere('Cautare/CautaDosare', {
        'institutie_id': id,
        'numarDosar': numar.isEmpty ? null : numar,
        'numeParte': parte.isEmpty ? null : parte,
        'obiectDosar': obiect.isEmpty ? null : obiect,
        'dataStartDosar': zi(dataStart),
        'dataStopDosar': zi(dataStop),
      });
      return [for (final d in (j as List? ?? const [])) if (d is Map<String, dynamic>) d];
    });

    final limita = numar.isEmpty && liste.any((l) => l.length >= limitaPeInstanta);
    final rezumate = [for (final l in liste) ...l];
    final faraDubluri = <Object, Map<String, dynamic>>{
      for (final d in rezumate) d['dosarId'] ?? '${d['numarDosar']}|${d['institutieId']}': d,
    }.values.toList();

    final cuDetalii = faraDubluri.take(maxDetalii).toList();
    final detalii = await _inParalel(cuDetalii, (d) async {
      final id = d['dosarId'];
      if (id == null) return dosarDinLista(d);
      // O a doua încercare, după o scurtă pauză: fără detalii nu avem
      // ședințele, deci nici soluțiile.
      for (var incercare = 0; incercare < 2; incercare++) {
        if (incercare > 0) await Future<void>.delayed(pauzaReincercare);
        try {
          final j = await _cere('Dosar', {'dosarId': id, 'utilizatorId': null});
          if (j is Map<String, dynamic>) return dosarDinDetalii(j, rezumat: d);
        } catch (_) {
          // Mai încercăm o dată; apoi rămân măcar datele din listă.
        }
      }
      return dosarDinLista(d);
    });

    return RezultatPortalNou(
      [...detalii, for (final d in faraDubluri.skip(maxDetalii)) dosarDinLista(d)],
      limita,
    );
  }

  /// Rulează [f] pe toate elementele, cel mult [cereriSimultane] deodată,
  /// păstrând ordinea.
  static Future<List<R>> _inParalel<T, R>(List<T> elemente, Future<R> Function(T) f) async {
    final rezultate = List<R?>.filled(elemente.length, null);
    var urmatorul = 0;
    Future<void> lucrator() async {
      while (urmatorul < elemente.length) {
        final i = urmatorul++;
        rezultate[i] = await f(elemente[i]);
      }
    }

    await Future.wait([
      for (var k = 0; k < cereriSimultane && k < elemente.length; k++) lucrator(),
    ]);
    return rezultate.cast<R>();
  }
}

class PortalNouException implements Exception {
  final String mesaj;
  PortalNouException(this.mesaj);

  @override
  String toString() => mesaj;
}

class RezultatPortalNou {
  final List<Dosar> dosare;
  final bool limitaAtinsa;

  const RezultatPortalNou(this.dosare, this.limitaAtinsa);
}

/// O instanță de pe noul portal, cu id-ul ei de acolo (altul decât cel de
/// pe portal.just.ro).
class InstantaNoua {
  final int id;
  final String denumire;

  const InstantaNoua(this.id, this.denumire);

  /// Codul de pe portal.just.ro, ca dosarele din ambele portaluri să aibă
  /// aceeași instanță.
  String get cod => codInstantaDinDenumire(denumire);
}

const Map<String, String> _faraDiacritice = {
  'ă': 'a', 'â': 'a', 'î': 'i', 'ș': 's', 'ş': 's', 'ț': 't', 'ţ': 't',
  'Ă': 'A', 'Â': 'A', 'Î': 'I', 'Ș': 'S', 'Ş': 'S', 'Ț': 'T', 'Ţ': 'T',
};

/// „Tribunalul TIMIŞ” → „TribunalulTIMIS”, codul folosit de portal.just.ro.
/// Dacă instanța e în lista cunoscută, întoarce exact codul de acolo.
String codInstantaDinDenumire(String denumire) {
  final simplu = denumire
      .split('')
      .map((c) => _faraDiacritice[c] ?? c)
      .join()
      .replaceAll(RegExp('[^A-Za-z0-9]'), '');
  return instantaDupaCod(simplu)?.cod ?? simplu;
}

DateTime? _data(Object? v) {
  if (v is! String || v.isEmpty) return null;
  final d = DateTime.tryParse(v);
  if (d == null || d.year < 1900) return null;
  // Unele date vin în UTC (ex. „2026-07-20T21:00:00Z” = 21 iulie, ora
  // României); le aducem la ziua locală.
  if (!d.isUtc) return d;
  final l = d.add(const Duration(hours: 3));
  return DateTime(l.year, l.month, l.day);
}

String _text(Object? v) => v is String ? v.trim() : (v == null ? '' : '$v');

/// Dosarul din lista de rezultate (fără ședințe; părțile pot fi trunchiate).
Dosar dosarDinLista(Map<String, dynamic> d) => Dosar(
      numar: _text(d['numarDosar']),
      data: _data(d['dataInregistrare']),
      institutie: codInstantaDinDenumire(_text(d['denumireInstitutie'])),
      obiect: _text(d['obiectDosar']),
      stadiuProcesual: _text(d['stadiuProcesual']),
      sectie: _text(d['numeDepartament']),
      categorie: _text(d['materieJuridica']),
      parti: [
        for (final p in _text(d['parti']).split(','))
          if (p.trim().isNotEmpty) Parte(nume: p.trim(), calitate: ''),
      ],
      sedinte: const [],
      sursa: PortalNouService.sursa,
      faraDetalii: true,
    );

/// Dosarul complet, din răspunsul `POST Dosar`.
Dosar dosarDinDetalii(Map<String, dynamic> j, {Map<String, dynamic>? rezumat}) {
  List<Map<String, dynamic>> lista(Object? v) =>
      [for (final e in (v is List ? v : const [])) if (e is Map<String, dynamic>) e];

  final sedinte = [
    for (final s in lista(j['sedinte']))
      () {
        final docs = lista(s['documente']);
        final doc = docs.firstOrNull ?? const <String, dynamic>{};
        return Sedinta(
          complet: _text(s['complet']),
          data: _data(s['dataSedinta']),
          ora: _text(s['oraEstimata'] ?? s['ora']),
          solutie: _text(s['tipSolutie'] ?? s['denumireTipSolutie'] ?? s['solutie']),
          solutieSumar: _text(s['solutiePeScurt'] ?? s['solutieSumar'] ?? s['detaliiSolutie']),
          dataPronuntare: _data(s['dataPronuntare']),
          document: _text(doc['tipDocument'] ?? doc['denumireTipDocument']),
          numarDocument: _text(doc['numarDocument']),
          dataDocument: _data(doc['dataDocument']),
        );
      }(),
  ];

  final institutie = rezumat?['denumireInstitutie'] ?? j['denumireInstitutie'];

  return Dosar(
    numar: _text(j['numarUnic'] ?? rezumat?['numarDosar']),
    data: _data(j['dataInregistrare']),
    institutie: institutie is String ? codInstantaDinDenumire(institutie) : '',
    obiect: _text(j['obiectDosar']),
    stadiuProcesual: _text(j['denumireStadiuProcesual']),
    sectie: _text(j['sectie']),
    categorie: _text(j['denumireMaterieJuridica']),
    dataModificare: _data(j['dataUltimaModificare']),
    parti: [
      for (final p in lista(j['parti']))
        Parte(nume: _text(p['numeParte']), calitate: _text(p['calitateParte'])),
    ],
    sedinte: sedinte,
    caiAtac: [
      for (final c in lista(j['caiAtac']))
        CaleAtac(
          dataDeclarare: _data(c['dataDeclarare']),
          parteDeclaratoare: switch (c['partiDeclaratoare']) {
            final List l => l.map((e) => e is Map ? _text(e['numeParte'] ?? e['nume']) : _text(e)).join(', '),
            final o => _text(o),
          },
          tip: _text(c['denumireTipCaleAtac']),
        ),
    ],
    sursa: PortalNouService.sursa,
  );
}
