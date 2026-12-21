import 'package:flutter/material.dart';

import '../models/dosar_model.dart';
import '../services/biblioteca_service.dart';
import '../services/client_service.dart';
import '../utils/calendar.dart' show zileleSaptamanii, lunileAnului;
import 'date_desktop.dart' show tipSchimbare, TipSchimbare;
import 'shell_desktop.dart';
import 'stil.dart';

/// Tipul unei schimbări, pentru eticheta colorată și filtre.
enum TipNotificare {
  solutie('Soluție', 'Soluții'),
  termen('Termen nou', 'Termene'),
  document('Document', 'Documente'),
  caleAtac('Cale de atac', 'Căi de atac'),
  parti('Părți', 'Părți'),
  instanta('Instanță nouă', 'Instanță nouă'),
  alta('Modificare', 'Altele');

  final String eticheta;
  final String filtru;
  const TipNotificare(this.eticheta, this.filtru);
}

/// O schimbare descompusă pentru afișare: tip, eticheta exactă, textul
/// principal și un detaliu (calitatea părții, data etc.).
class Schimbare {
  final TipNotificare tip;
  final String eticheta;
  final String text;
  final String? detaliu;
  const Schimbare(this.tip, this.eticheta, this.text, this.detaliu);
}

final _intreParanteze = RegExp(r'^(.*?)\s*\(([^()]*)\)\s*$');

Schimbare descompuneSchimbarea(String brut) {
  final t = brut.trim();
  final i = t.indexOf(': ');
  final cap = i < 0 ? t : t.substring(0, i);
  final rest = i < 0 ? '' : t.substring(i + 2).trim();
  final mic = t.toLowerCase();

  (String, String?) cuParanteza(String s) {
    final m = _intreParanteze.firstMatch(s);
    if (m == null || m.group(1)!.isEmpty) return (s, null);
    return (m.group(1)!, m.group(2));
  }

  if (mic.startsWith('cale de atac')) {
    final (tip, det) = cuParanteza(rest);
    return Schimbare(
      TipNotificare.caleAtac,
      'Cale de atac',
      tip.isEmpty ? 'Cale de atac declarată' : '$tip declarat',
      det,
    );
  }
  if (mic.startsWith('parte nou')) {
    final (n, c) = cuParanteza(rest);
    return Schimbare(TipNotificare.parti, 'Parte nouă', n, c);
  }
  if (mic.startsWith('parte elimin')) {
    final (n, c) = cuParanteza(rest);
    return Schimbare(TipNotificare.parti, 'Parte scoasă', n, c);
  }
  if (mic.contains('nouă instanță')) {
    final (n, c) = cuParanteza(rest);
    return Schimbare(TipNotificare.instanta, 'Instanță nouă', 'Înregistrat la $n', c);
  }
  if (mic.contains('nu mai apare pe portal')) {
    return Schimbare(TipNotificare.termen, 'Termen scos', t, null);
  }
  if (mic.startsWith('termenul din') && rest.isNotEmpty) {
    return Schimbare(TipNotificare.solutie, 'Soluție', rest, cap);
  }
  final (tip, eticheta) = switch (tipSchimbare(t)) {
    TipSchimbare.solutie => (TipNotificare.solutie, 'Soluție'),
    TipSchimbare.termen => (TipNotificare.termen, 'Termen nou'),
    TipSchimbare.document => (TipNotificare.document, 'Document'),
    TipSchimbare.alta => (TipNotificare.alta, 'Modificare'),
  };
  if (rest.isEmpty) return Schimbare(tip, eticheta, t, null);
  // „Termenul din 17.12.2026: Admite …” → textul e soluția, detaliul e termenul.
  return Schimbare(tip, eticheta, rest, cap);
}

(Color, Color) culoriTip(TipNotificare t) {
  final n = temaNoapte;
  return switch (t) {
    TipNotificare.solutie =>
      n
          ? (const Color(0xFF10301F), const Color(0xFF5BC98C))
          : (const Color(0xFFE3F6EC), const Color(0xFF0F7A4F)),
    TipNotificare.termen =>
      n
          ? (const Color(0xFF1E2A4A), const Color(0xFFA9BCFF))
          : (const Color(0xFFE8EDFF), const Color(0xFF2F47B8)),
    TipNotificare.document =>
      n
          ? (const Color(0xFF33240C), const Color(0xFFF5B454))
          : (const Color(0xFFFFF1DB), const Color(0xFF9A5B05)),
    TipNotificare.caleAtac =>
      n
          ? (const Color(0xFF2B2140), const Color(0xFFC3A6FF))
          : (const Color(0xFFF1EAFF), const Color(0xFF6B3FC4)),
    TipNotificare.parti =>
      n
          ? (const Color(0xFF232B3B), const Color(0xFFC3C9D6))
          : (const Color(0xFFF0F2F6), const Color(0xFF4B5563)),
    TipNotificare.instanta =>
      n
          ? (const Color(0xFF0F2E33), const Color(0xFF5CC8D6))
          : (const Color(0xFFE2F6F8), const Color(0xFF0E7C8A)),
    TipNotificare.alta =>
      n
          ? (const Color(0xFF232B3B), const Color(0xFFC3C9D6))
          : (const Color(0xFFF0F2F6), const Color(0xFF4B5563)),
  };
}

class _Card {
  final DosarSalvat salvat;
  final DateTime zi;
  final List<(Modificare, Schimbare, bool)> schimbari;
  _Card(this.salvat, this.zi, this.schimbari);

  DateTime get ultima => schimbari.first.$1.detectataLa;
  int get noi => schimbari.where((s) => s.$3).length;
}

class NotificariDesktop extends StatefulWidget {
  final DateTime? acum;
  const NotificariDesktop({super.key, this.acum});

  @override
  State<NotificariDesktop> createState() => _NotificariDesktopState();
}

class _NotificariDesktopState extends State<NotificariDesktop> {
  TipNotificare? _filtru;
  int _arata = 30;

  /// Notificările citite sunt ascunse; se pot vedea la cerere.
  bool _siCitite = false;

  Future<void> _marcheazaToate() async {
    final b = BibliotecaService.instance;
    for (final d in b.dosare.where((d) => d.necitite > 0).toList()) {
      await b.marcheazaCitit(d.dosar.cheie);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([BibliotecaService.instance, ClientService.instance]),
      builder: (context, _) {
        final acum = widget.acum ?? DateTime.now();
        final azi = DateUtils.dateOnly(acum);
        final b = BibliotecaService.instance;

        final numar = <TipNotificare, int>{};
        final carduri = <_Card>[];
        var schimbariAzi = 0;
        final dosareAzi = <String>{};
        var citite = 0;
        for (final s in b.dosare) {
          final peZile = <DateTime, List<(Modificare, Schimbare, bool)>>{};
          for (final (i, m) in s.modificari.indexed) {
            if (!m.detectataLa.isBefore(azi)) {
              schimbariAzi++;
              dosareAzi.add(s.dosar.cheie);
            }
            final necitit = i < s.necitite;
            if (!necitit) citite++;
            if (!necitit && !_siCitite) continue;
            final sch = descompuneSchimbarea(m.text);
            numar[sch.tip] = (numar[sch.tip] ?? 0) + 1;
            if (_filtru != null && sch.tip != _filtru) continue;
            peZile.putIfAbsent(DateUtils.dateOnly(m.detectataLa), () => []).add((
              m,
              sch,
              necitit,
            ));
          }
          for (final e in peZile.entries) {
            e.value.sort((a, c) => c.$1.detectataLa.compareTo(a.$1.detectataLa));
            carduri.add(_Card(s, e.key, e.value));
          }
        }
        carduri.sort((a, c) => c.ultima.compareTo(a.ultima));
        final total = numar.values.fold(0, (a, c) => a + c);
        final vizibile = carduri.take(_arata).toList();

        String titluZi(DateTime z) {
          final d = azi.difference(z).inDays;
          if (d == 0) return 'AZI';
          if (d == 1) return 'IERI';
          final an = z.year == azi.year ? '' : ' ${z.year}';
          return '${zileleSaptamanii[z.weekday - 1]}, ${z.day} ${lunileAnului[z.month - 1].toLowerCase()}$an'
              .toUpperCase();
        }

        final sub = [
          b.totalNecitite == 0 ? 'Totul citit' : '${b.totalNecitite} necitite',
          if (schimbariAzi > 0)
            '$schimbariAzi ${schimbariAzi == 1 ? 'schimbare' : 'schimbări'} în ${dosareAzi.length} ${dosareAzi.length == 1 ? 'dosar' : 'dosare'} azi',
        ].join(' · ');

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(32, 28, 32, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AntetPagina(
                    'Notificări',
                    sub: sub,
                    actiuni: [
                      if (citite > 0)
                        Buton(
                          _siCitite ? 'Ascunde citite' : 'Arată și citite ($citite)',
                          icon: _siCitite ? Icons.visibility_off : Icons.history,
                          onPressed: () => setState(() {
                            _siCitite = !_siCitite;
                            _arata = 30;
                          }),
                        ),
                      Buton(
                        'Marchează toate ca citite',
                        icon: Icons.done_all,
                        onPressed: b.totalNecitite == 0 ? null : _marcheazaToate,
                      ),
                    ],
                  ),
                  if (total > 0)
                    Panou(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _ChipFiltru(
                            'Toate',
                            total,
                            ales: _filtru == null,
                            onTap: () => setState(() => _filtru = null),
                          ),
                          for (final t in TipNotificare.values)
                            if ((numar[t] ?? 0) > 0)
                              _ChipFiltru(
                                t.filtru,
                                numar[t]!,
                                ales: _filtru == t,
                                onTap: () => setState(() {
                                  _filtru = t;
                                  _arata = 30;
                                }),
                              ),
                        ],
                      ),
                    ),
                  if (total > 0) const SizedBox(height: 22),
                  if (vizibile.isEmpty)
                    Panou(
                      child: PanouGol(
                        icon: citite > 0 ? Icons.done_all : Icons.notifications_none,
                        titlu: citite > 0 ? 'Nicio notificare nouă' : 'Nicio notificare',
                        text: citite > 0
                            ? 'Le-ai citit pe toate. Când apare o soluție, un termen sau un document nou, îl vezi aici.'
                            : 'Când apare o soluție, un termen sau un document nou, îl vezi aici.',
                      ),
                    ),
                  for (final (i, c) in vizibile.indexed) ...[
                    if (i == 0 || vizibile[i - 1].zi != c.zi)
                      Padding(
                        padding: EdgeInsets.only(top: i == 0 ? 0 : 12, bottom: 10),
                        child: Text(titluZi(c.zi), style: stilAntetTabel),
                      ),
                    _CardDosar(c, acum: acum),
                    const SizedBox(height: 14),
                  ],
                  if (carduri.length > _arata)
                    Center(
                      child: Buton(
                        'Arată mai multe (${carduri.length - _arata})',
                        onPressed: () => setState(() => _arata += 30),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ChipFiltru extends StatelessWidget {
  final String text;
  final int numar;
  final bool ales;
  final VoidCallback onTap;
  const _ChipFiltru(this.text, this.numar, {required this.ales, required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(18),
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      decoration: BoxDecoration(
        color: ales ? D.buton : null,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: ales ? D.buton : D.linie),
      ),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: text,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: ales ? Colors.white : D.textMediu,
              ),
            ),
            TextSpan(
              text: '  $numar',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: ales ? Colors.white70 : D.textSecundar,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Pastila extends StatelessWidget {
  final String text;
  final Color fundal;
  final Color scris;
  const _Pastila(this.text, this.fundal, this.scris);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(color: fundal, borderRadius: BorderRadius.circular(9)),
    child: Text(
      text,
      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: scris),
    ),
  );
}

class _CardDosar extends StatelessWidget {
  final _Card c;
  final DateTime acum;
  const _CardDosar(this.c, {required this.acum});

  @override
  Widget build(BuildContext context) {
    final nav = NavigareDesktop.of(context);
    final d = c.salvat.dosar;
    final noi = c.noi;
    final client = ClientService.instance;
    final mea = client.parteaClientului(d);
    final altele = [
      for (final p in d.parti)
        if (p.nume.trim().isNotEmpty && !identical(p, mea)) p,
    ];
    final prima = mea ?? (altele.isEmpty ? null : altele.removeAt(0));
    final azi = DateUtils.dateOnly(acum);
    final viitoare = [
      for (final s in d.sedinte)
        if (s.data != null && !s.data!.isBefore(azi)) s,
    ]..sort((a, b) => a.data!.compareTo(b.data!));
    final urm = viitoare.isEmpty ? null : viitoare.first;
    final auriu = culoareProaspat;
    String hh(DateTime t) =>
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

    final continut = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 10,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        InkWell(
                          onTap: () => nav.deschideDosar(d),
                          child: Text(d.numar, style: stilNumar.copyWith(fontSize: 16)),
                        ),
                        if (d.stadiuProcesual.trim().isNotEmpty) etichetaStadiu(d.stadiuProcesual),
                        if (noi > 0)
                          _Pastila(
                            noi == 1 ? 'nou' : '$noi noi',
                            temaNoapte ? const Color(0xFF33240C) : const Color(0xFFFFF1DB),
                            auriu,
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      [
                        d.instanta,
                        if (d.sectie.trim().isNotEmpty) d.sectie.trim(),
                        if (d.obiect.trim().isNotEmpty) d.obiect.trim(),
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: stilMic.copyWith(fontSize: 13),
                    ),
                    if (prima != null) ...[
                      const SizedBox(height: 7),
                      Text.rich(
                        TextSpan(
                          children: [
                            if (mea != null)
                              TextSpan(
                                text: '★ ',
                                style: TextStyle(color: auriu, fontSize: 13.5),
                              ),
                            TextSpan(
                              text: prima.nume.trim(),
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: mea != null ? auriu : D.text,
                              ),
                            ),
                            if (prima.calitate.trim().isNotEmpty)
                              TextSpan(
                                text: ' (${prima.calitate.trim()})',
                                style: TextStyle(fontSize: 13.5, color: D.textSecundar),
                              ),
                            if (altele.isNotEmpty)
                              TextSpan(
                                text:
                                    ' · c. ${altele.first.nume.trim()}${altele.length > 1 ? ' +${altele.length - 1}' : ''}',
                                style: TextStyle(fontSize: 13.5, color: D.textSecundar),
                              ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 20),
              Container(
                width: 210,
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: D.linie),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('URMĂTORUL TERMEN', style: stilAntetTabel.copyWith(fontSize: 10.5)),
                    const SizedBox(height: 4),
                    Text(
                      urm == null
                          ? 'Nefixat încă'
                          : ziScurta(urm.data!, acum: acum) +
                                (urm.ora.isEmpty ? '' : ' · ${urm.ora}'),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: urm == null ? FontWeight.w500 : FontWeight.w600,
                        color: urm == null ? D.textSecundar : D.text,
                      ),
                    ),
                    if (urm != null && urm.complet.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text('Complet ${urm.complet}', style: stilMic),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        for (final (m, s, nou) in c.schimbari)
          Container(
            padding: const EdgeInsets.fromLTRB(20, 11, 20, 11),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: D.linieFina)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 130,
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: () {
                      final (f, t) = culoriTip(s.tip);
                      return _Pastila(s.eticheta, f, t);
                    }(),
                  ),
                ),
                Expanded(
                  child: Tooltip(
                    message: m.text,
                    waitDuration: const Duration(milliseconds: 600),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.text.isEmpty ? s.text : s.text[0].toUpperCase() + s.text.substring(1),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            height: 1.35,
                            fontWeight: nou ? FontWeight.w600 : FontWeight.w400,
                            color: D.text,
                          ),
                        ),
                        if (s.detaliu != null && s.detaliu!.trim().isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(s.detaliu!, style: stilMic),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Text(
                  hh(m.detectataLa),
                  style: TextStyle(
                    fontSize: 13,
                    color: D.textSecundar,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 11),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: D.linieFina)),
          ),
          child: Row(
            children: [
              InkWell(
                onTap: () => nav.deschideDosar(d),
                child: Text(
                  'Deschide dosarul',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: temaNoapte ? const Color(0xFF8FA8FF) : D.navy,
                  ),
                ),
              ),
              if (noi > 0) ...[
                const SizedBox(width: 18),
                InkWell(
                  onTap: () => BibliotecaService.instance.marcheazaCitit(d.cheie),
                  child: Text(
                    'Marchează ca citit',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: D.textSecundar,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );

    return Container(
      decoration: BoxDecoration(
        color: D.panou,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: D.linie),
      ),
      clipBehavior: Clip.antiAlias,
      child: noi == 0
          ? continut
          : Container(
              decoration: BoxDecoration(
                border: Border(left: BorderSide(color: auriu, width: 3)),
              ),
              child: continut,
            ),
    );
  }
}
