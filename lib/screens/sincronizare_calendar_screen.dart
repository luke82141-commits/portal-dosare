import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../services/biblioteca_service.dart';
import '../services/calendar_google.dart';
import '../services/calendar_sync_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatare.dart';
import '../utils/termene.dart';
import '../web/descarca.dart';

/// Sincronizarea termenelor cu Google Calendar / iCloud (calendarele din
/// telefon), în ambele sensuri. Pe site: direct în Google Calendar, prin
/// contul Google, plus fișier .ics de descărcat.
class SincronizareCalendarScreen extends StatefulWidget {
  const SincronizareCalendarScreen({super.key});

  @override
  State<SincronizareCalendarScreen> createState() => _SincronizareCalendarScreenState();
}

class _SincronizareCalendarScreenState extends State<SincronizareCalendarScreen> {
  final _derulare = ScrollController();

  @override
  void dispose() {
    _derulare.dispose();
    super.dispose();
  }

  final _sync = CalendarSyncService.instance;
  List<CalendarTelefon>? _calendare;
  Object? _eroare;
  bool _lucreaza = false;

  late Set<String> _alese;
  List<DosarDinCalendar>? _gasite;
  final Set<String> _deAdaugat = {};

  static const _istoric = [
    (0, 'Doar viitoare'),
    (90, '3 luni'),
    (180, '6 luni'),
    (365, '1 an'),
    (730, '2 ani'),
  ];

  /// Cât de departe în urmă caută dosare în calendare.
  static const _perioadeCautare = [
    (90, '3 luni'),
    (365, '1 an'),
    (730, '2 ani'),
    (1825, '5 ani'),
    (3650, '10 ani'),
  ];
  int _zileCautare = 730;

  static const _amintiri = [
    (Duration(minutes: 15), '15 minute'),
    (Duration(minutes: 30), '30 de minute'),
    (Duration(hours: 1), '1 oră'),
    (Duration(hours: 2), '2 ore'),
    (Duration(hours: 3), '3 ore'),
    (Duration(days: 1), '1 zi'),
  ];

  @override
  void initState() {
    super.initState();
    final toate = {for (final s in BibliotecaService.instance.dosare) s.dosar.cheie};
    _alese = _sync.dosareAlese == null ? toate : toate.intersection(_sync.dosareAlese!);
    _incarcaCalendare();
  }

  Future<void> _incarcaCalendare() async {
    setState(() => _eroare = null);
    try {
      final c = await _sync.calendareTelefon.calendare();
      if (mounted) setState(() => _calendare = c);
    } catch (e) {
      if (mounted) setState(() => _eroare = e);
    }
  }

  /// Pe site: fereastra Google pentru acces la calendar. Chemat direct din
  /// clic, altfel browserul blochează fereastra.
  Future<void> _conecteaza() async {
    try {
      final ok = await (_sync.calendareTelefon as CalendareGoogle).conecteaza();
      if (!ok) {
        _mesaj('Google nu a dat acces la calendar. Încearcă din nou.');
        return;
      }
      await _incarcaCalendare();
    } catch (e) {
      _mesaj('Conectarea la Google Calendar a eșuat sau a fost anulată.');
    }
  }

  void _descarcaIcs() {
    final dosare = [for (final s in BibliotecaService.instance.dosare) s.dosar];
    final toate = {for (final d in dosare) d.cheie};
    _sync.dosareAlese = _alese.length == toate.length ? null : {..._alese};
    _sync.salveaza();
    descarcaFisier(
      'termene-portal-dosare.ics',
      utf8.encode(_sync.fisierIcs(dosare)),
      'text/calendar',
    );
  }

  void _mesaj(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _trimite() async {
    final toate = {for (final s in BibliotecaService.instance.dosare) s.dosar.cheie};
    _sync.dosareAlese = _alese.length == toate.length ? null : {..._alese};
    setState(() => _lucreaza = true);
    try {
      final r = await _sync.trimite([for (final s in BibliotecaService.instance.dosare) s.dosar]);
      final n = _alese.length;
      _mesaj(
        r.adaugate == 0
            ? 'Calendarul era deja la zi.'
            : '${n == 1 ? 'Un dosar sincronizat' : '$n dosare sincronizate'} în calendar.',
      );
    } catch (e) {
      _mesaj('Sincronizarea a eșuat: $e');
    } finally {
      if (mounted) setState(() => _lucreaza = false);
    }
  }

  Future<void> _cauta() async {
    final ids = [
      for (final c in _calendare ?? const <CalendarTelefon>[])
        if (_sync.citesteDin(c.id)) c.id,
    ];
    if (ids.isEmpty) {
      _mesaj('Bifează cel puțin un calendar.');
      return;
    }
    setState(() => _lucreaza = true);
    try {
      final g = await _sync.cautaInCalendare(ids, zileInUrma: _zileCautare);
      setState(() {
        _gasite = g;
        _deAdaugat
          ..clear()
          ..addAll(g.map((e) => e.numar));
      });
    } catch (e) {
      _mesaj('Nu am putut citi calendarele: $e');
    } finally {
      if (mounted) setState(() => _lucreaza = false);
    }
  }

  Future<void> _adauga() async {
    final alese = [
      for (final g in _gasite!)
        if (_deAdaugat.contains(g.numar)) g,
    ];
    setState(() => _lucreaza = true);
    try {
      final (n, negasite) = await _sync.adaugaInBiblioteca(alese);
      _mesaj(
        [
          n == 1 ? 'Un dosar adăugat în bibliotecă.' : '$n dosare adăugate în bibliotecă.',
          if (negasite.isNotEmpty) 'Negăsite pe portal: ${negasite.join(', ')}.',
        ].join(' '),
      );
      setState(() => _gasite = null);
    } catch (e) {
      _mesaj('Adăugarea a eșuat: $e');
    } finally {
      if (mounted) setState(() => _lucreaza = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sincronizare calendar'),
        bottom: _lucreaza
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(minHeight: 2),
              )
            : null,
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([BibliotecaService.instance, _sync]),
        // Cu sute de dosare, bara din dreapta se trage cu degetul ca să ajungi
        // repede sus sau jos.
        builder: (context, _) => Scrollbar(
          controller: _derulare,
          interactive: true,
          thickness: 8,
          radius: const Radius.circular(4),
          child: ListView(
            controller: _derulare,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              Text(
                kIsWeb
                    ? 'Termenele apar în calendarul Google ales, la data și ora fiecărei ședințe, cu instanța '
                          'ca locație. Le vezi pe telefon și pe calculator. Dosarele trecute deja în calendar le poți '
                          'aduce pe site cu „Caută dosare în calendare”. Nimic nu se șterge și nimic nu se dublează.'
                    : 'Dosarele apar în calendarul ales (Google, iCloud sau altul configurat în telefon), '
                          'la data și ora fiecărei ședințe, cu instanța ca locație. Așa, Google Calendar și Maps '
                          'îți pot spune când să pleci ca să ajungi la timp. Nimic nu se șterge și nimic nu se dublează.',
                style: TextStyle(fontSize: 13, height: 1.4, color: AppColors.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
              _cardCalendar(),
              const SizedBox(height: 16),
              _cardImport(),
              // Pe site, și fișierul .ics (Outlook, Apple Calendar).
              if (kIsWeb) ...[const SizedBox(height: 16), _cardIcs()],
              const SizedBox(height: 16),
              _cardDosare(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _titlu(String t, IconData icon) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Icon(icon, size: 20, color: AppColors.primary),
        const SizedBox(width: 10),
        Flexible(
          child: Text(t, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        ),
      ],
    ),
  );

  Widget _cardCalendar() {
    Widget continut;
    if (kIsWeb && _eroare is FaraAccesGoogleCalendar) {
      continut = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Dă acces site-ului la Google Calendar: vede lista calendarelor tale, citește dosarele '
            'din evenimente și pune termenele în calendarul ales. Se deschide fereastra Google, '
            'cu același cont cu care ai intrat.',
            style: TextStyle(fontSize: 13, height: 1.4, color: AppColors.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _conecteaza,
            icon: const Icon(Icons.link),
            label: const Text('Conectează Google Calendar'),
          ),
        ],
      );
    } else if (_eroare != null) {
      continut = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            kIsWeb
                ? 'Nu am putut ajunge la Google Calendar.\n\n$_eroare'
                : 'Nu am acces la calendare. Permite accesul la calendar pentru aplicație.\n\n$_eroare',
            style: TextStyle(fontSize: 13, color: AppColors.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _incarcaCalendare, child: const Text('Încearcă din nou')),
        ],
      );
    } else if (_calendare == null) {
      continut = Text(
        kIsWeb ? 'Verific Google Calendar…' : 'Caut calendarele din telefon…',
        style: TextStyle(color: AppColors.onSurfaceVariant),
      );
    } else if (_calendare!.isEmpty) {
      continut = Text(
        'Nu am găsit niciun calendar. Adaugă contul Google sau iCloud în setările telefonului.',
        style: TextStyle(fontSize: 13, color: AppColors.onSurfaceVariant),
      );
    } else {
      continut = RadioGroup<String>(
        groupValue: _sync.calendarId,
        onChanged: (id) {
          final c = _calendare!.firstWhere((c) => c.id == id);
          _sync
            ..calendarId = c.id
            ..numeCalendar = '${c.nume} (${c.cont})';
          _sync.salveaza();
        },
        child: Column(
          children: [
            for (final c in _calendare!)
              RadioListTile<String>(
                value: c.id,
                contentPadding: EdgeInsets.zero,
                dense: true,
                secondary: CircleAvatar(radius: 7, backgroundColor: c.culoare),
                title: Text(c.nume, style: const TextStyle(fontSize: 15)),
                subtitle: Text(c.cont, style: const TextStyle(fontSize: 12)),
              ),
          ],
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _titlu(
              'Calendarul sincronizat (calendarul în care se fixează termenele)',
              Icons.event_available,
            ),
            continut,
            const SizedBox(height: 8),
            Row(
              children: [
                const Expanded(
                  child: Text('Notificare înainte de termen cu:', style: TextStyle(fontSize: 14)),
                ),
                DropdownButton<Duration>(
                  value: _sync.amintire,
                  underline: const SizedBox(),
                  items: [
                    for (final (d, t) in _amintiri) DropdownMenuItem(value: d, child: Text(t)),
                  ],
                  onChanged: (d) {
                    _sync.amintire = d!;
                    _sync.salveaza();
                  },
                ),
              ],
            ),
            Row(
              children: [
                const Expanded(
                  child: Text('Trimite și termenele trecute din:', style: TextStyle(fontSize: 14)),
                ),
                DropdownButton<int>(
                  value: _istoric.any((e) => e.$1 == _sync.zileIstoric) ? _sync.zileIstoric : 0,
                  underline: const SizedBox(),
                  items: [
                    for (final (z, t) in _istoric) DropdownMenuItem(value: z, child: Text(t)),
                  ],
                  onChanged: (z) {
                    setState(() => _sync.zileIstoric = z!);
                    _sync.salveaza();
                  },
                ),
              ],
            ),
            Row(
              children: [
                const Expanded(
                  child: Text('Simbol în fața termenelor:', style: TextStyle(fontSize: 14)),
                ),
                DropdownButton<String>(
                  value: _sync.simbol,
                  underline: const SizedBox(),
                  items: [
                    for (final s in simboluriTermen)
                      DropdownMenuItem(
                        value: s,
                        child: Text(s.isEmpty ? 'Fără' : s, style: const TextStyle(fontSize: 18)),
                      ),
                  ],
                  onChanged: (s) {
                    setState(() => _sync.simbol = s!);
                    _sync.salveaza();
                  },
                ),
              ],
            ),
            Text(
              'Caută simbolul în aplicația de calendar ca să vezi doar termenele. '
              'Evenimentele puse deja se actualizează la următoarea sincronizare.',
              style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cardDosare() {
    final dosare = BibliotecaService.instance.dosare;
    final toate = dosare.isNotEmpty && _alese.length == dosare.length;
    final alese = dosare.where((s) => _alese.contains(s.dosar.cheie)).length;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _titlu('Dosarele sincronizate', Icons.checklist),
            if (dosare.isEmpty)
              Text('Biblioteca e goală.', style: TextStyle(color: AppColors.onSurfaceVariant))
            else ...[
              FilledButton.icon(
                onPressed: _lucreaza || !_sync.configurat || alese == 0 ? null : _trimite,
                icon: const Icon(Icons.sync),
                label: Text(
                  alese == 0
                      ? 'Bifează dosarele de sincronizat'
                      : 'Sincronizează ${alese == 1 ? 'un dosar' : '$alese dosare'} în calendar',
                ),
              ),
              if (!_sync.configurat)
                Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text(
                    'Alege întâi un calendar.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
                  ),
                ),
              if (_sync.ultimaSincronizare != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Ultima sincronizare: ${formateazaDataOra(_sync.ultimaSincronizare)}'
                    '${_sync.numeCalendar == null ? '' : ' · ${_sync.numeCalendar}'}. '
                    '${kIsWeb ? 'Dosarele se sincronizează automat când deschizi site-ul, cât timp ești conectat la Google Calendar.' : 'Dosarele se sincronizează automat când deschizi aplicația.'}',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
                  ),
                ),
              const SizedBox(height: 8),
              CheckboxListTile(
                value: toate,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text('Toate dosarele', style: TextStyle(fontWeight: FontWeight.w600)),
                onChanged: (v) => setState(() {
                  _alese = v == true ? {for (final s in dosare) s.dosar.cheie} : {};
                }),
              ),
              const Divider(),
              for (final s in dosare)
                CheckboxListTile(
                  value: _alese.contains(s.dosar.cheie),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(
                    s.dosar.numar,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                  ),
                  subtitle: Text(
                    '${s.dosar.instanta} · ${rezumatTermen(s.dosar)}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onChanged: (v) => setState(() {
                    v == true ? _alese.add(s.dosar.cheie) : _alese.remove(s.dosar.cheie);
                  }),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _cardIcs() {
    final n = BibliotecaService.instance.dosare.where((s) => _alese.contains(s.dosar.cheie)).length;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _titlu('Fișier de calendar (.ics)', Icons.file_download_outlined),
            Text(
              'Pentru Outlook, Apple Calendar sau alt calendar: descarcă termenele dosarelor bifate mai jos '
              'și importă fișierul. Un import repetat actualizează termenele, nu le dublează.',
              style: TextStyle(fontSize: 13, height: 1.4, color: AppColors.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: n == 0 ? null : _descarcaIcs,
              icon: const Icon(Icons.download),
              label: Text('Descarcă .ics (${n == 1 ? 'un dosar' : '$n dosare'})'),
            ),
          ],
        ),
      ),
    );
  }

  void _bifeazaCalendar(String id, bool bifat) {
    final toate = {for (final c in _calendare!) c.id};
    final alese = {...(_sync.calendareCitite ?? toate).intersection(toate)};
    bifat ? alese.add(id) : alese.remove(id);
    setState(() => _sync.calendareCitite = alese.length == toate.length ? null : alese);
    _sync.salveaza();
  }

  Widget _alegeCalendareCitite() {
    final cal = _calendare ?? const <CalendarTelefon>[];
    if (cal.length < 2) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        const Text('Caut dosare în calendarele:', style: TextStyle(fontSize: 14)),
        for (final c in cal)
          CheckboxListTile(
            value: _sync.citesteDin(c.id),
            contentPadding: EdgeInsets.zero,
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            secondary: CircleAvatar(radius: 7, backgroundColor: c.culoare),
            title: Text(c.nume, style: const TextStyle(fontSize: 15)),
            subtitle: Text(c.cont, style: const TextStyle(fontSize: 12)),
            onChanged: _lucreaza ? null : (v) => _bifeazaCalendar(c.id, v == true),
          ),
      ],
    );
  }

  Widget _cardImport() {
    final g = _gasite;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _titlu('Adaugă din calendar', Icons.download),
            Text(
              'Caut numere de dosar în evenimentele din calendarele tale și le adaug în bibliotecă. '
              'Dosarele pe care le ai deja nu se dublează.',
              style: TextStyle(fontSize: 13, height: 1.4, color: AppColors.onSurfaceVariant),
            ),
            if (g == null) _alegeCalendareCitite(),
            if (g == null)
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Caută în evenimentele din ultimii:',
                      style: TextStyle(fontSize: 14),
                    ),
                  ),
                  DropdownButton<int>(
                    value: _zileCautare,
                    underline: const SizedBox(),
                    items: [
                      for (final (z, t) in _perioadeCautare)
                        DropdownMenuItem(value: z, child: Text(t)),
                    ],
                    onChanged: (z) => setState(() => _zileCautare = z!),
                  ),
                ],
              ),
            const SizedBox(height: 12),
            if (g == null)
              OutlinedButton.icon(
                onPressed: _lucreaza || (_calendare?.isEmpty ?? true) ? null : _cauta,
                icon: const Icon(Icons.search),
                label: const Text('Caută dosare în calendare'),
              )
            else if (g.isEmpty)
              const Text(
                'Nu am găsit dosare noi în calendare.',
                style: TextStyle(fontWeight: FontWeight.w500),
              )
            else ...[
              for (final d in g)
                CheckboxListTile(
                  value: _deAdaugat.contains(d.numar),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(
                    d.numar,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                  ),
                  subtitle: Text(
                    '${formateazaData(d.eveniment.start)} · ${d.eveniment.titlu}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onChanged: (v) => setState(() {
                    v == true ? _deAdaugat.add(d.numar) : _deAdaugat.remove(d.numar);
                  }),
                ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _lucreaza || _deAdaugat.isEmpty ? null : _adauga,
                icon: const Icon(Icons.library_add),
                label: Text(
                  'Adaugă ${_deAdaugat.length == 1 ? 'un dosar' : '${_deAdaugat.length} dosare'}',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
