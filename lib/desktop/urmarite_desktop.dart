import 'package:flutter/material.dart';

import '../models/dosar_model.dart';
import '../screens/sincronizare_calendar_screen.dart';
import '../services/biblioteca_service.dart';
import '../services/culori_service.dart';
import 'date_desktop.dart';
import 'shell_desktop.dart';
import 'stil.dart';

enum _Filtru { toate, termen7, necitite, faraTermen }

enum _Ordine { termen, numar, adaugat }

/// Dosarele urmărite pe calculator (macheta 5-urmarite): tabel cu filtre
/// rapide, căutare în listă și ordonare.
class UrmariteDesktop extends StatefulWidget {
  final DateTime? acum;
  const UrmariteDesktop({super.key, this.acum});

  @override
  State<UrmariteDesktop> createState() => _UrmariteDesktopState();
}

class _UrmariteDesktopState extends State<UrmariteDesktop> {
  _Filtru _filtru = _Filtru.toate;
  _Ordine _ordine = _Ordine.termen;
  String _text = '';

  static String _simplu(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[ăâ]'), 'a')
      .replaceAll('î', 'i')
      .replaceAll(RegExp('[șş]'), 's')
      .replaceAll(RegExp('[țţ]'), 't');

  bool _trece(DosarSalvat s, DateTime acum) {
    final urm = urmatorulTermen(s.dosar, acum);
    final ok = switch (_filtru) {
      _Filtru.toate => true,
      _Filtru.termen7 => urm != null && urm.data!.difference(acum).inDays < 7,
      _Filtru.necitite => s.necitite > 0,
      _Filtru.faraTermen => urm == null,
    };
    if (!ok) return false;
    final t = _simplu(_text.trim());
    if (t.isEmpty) return true;
    final d = s.dosar;
    return _simplu('${d.numar} ${d.obiect} ${d.instanta} ${d.parti.map((p) => p.nume).join(' ')}')
        .contains(t);
  }

  int _compara(DosarSalvat a, DosarSalvat b, DateTime acum) => switch (_ordine) {
    _Ordine.termen => () {
      final x = urmatorulTermen(a.dosar, acum)?.data, y = urmatorulTermen(b.dosar, acum)?.data;
      if (x == null && y == null) return 0;
      if (x == null) return 1;
      if (y == null) return -1;
      return x.compareTo(y);
    }(),
    _Ordine.numar => a.dosar.numar.compareTo(b.dosar.numar),
    _Ordine.adaugat => b.adaugatLa.compareTo(a.adaugatLa),
  };

  Future<void> _nuMaiUrmari(DosarSalvat s) async {
    final messenger = ScaffoldMessenger.of(context);
    await BibliotecaService.instance.sterge(s.dosar.cheie);
    messenger.showSnackBar(
      SnackBar(
        content: Text('Nu mai urmărești ${s.dosar.numar}.'),
        action: SnackBarAction(
          label: 'Anulează',
          onPressed: () => BibliotecaService.instance.restaureaza([s]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nav = NavigareDesktop.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([BibliotecaService.instance, CuloriDosareService.instance]),
      builder: (context, _) {
        final acum = widget.acum ?? DateTime.now();
        final toate = BibliotecaService.instance.dosare;
        final numar = {
          for (final f in _Filtru.values)
            f: () {
              final vechi = _filtru;
              _filtru = f;
              final n = toate.where((s) => _trece(s, acum)).length;
              _filtru = vechi;
              return n;
            }(),
        };
        final dosare = toate.where((s) => _trece(s, acum)).toList()
          ..sort((a, b) => _compara(a, b, acum));

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(32, 28, 32, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AntetPagina(
                'Dosare urmărite',
                sub: toate.isEmpty
                    ? 'Nu urmărești încă niciun dosar.'
                    : '${toate.length} ${toate.length == 1 ? 'dosar' : 'dosare'} · verificate automat pe portaluri',
                actiuni: [
                  Buton('Google Calendar', icon: Icons.event_repeat,
                      onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const SincronizareCalendarScreen()))),
                  Buton('Export Excel', icon: Icons.download_outlined,
                      onPressed: () => nav.mergiLa(Sectiune.excel)),
                  Buton('Adaugă dosar', icon: Icons.add, principal: true,
                      onPressed: () => nav.mergiLa(Sectiune.cautare)),
                ],
              ),
              Row(
                children: [
                  for (final f in _Filtru.values) ...[
                    _Chip(
                      switch (f) {
                        _Filtru.toate => 'Toate',
                        _Filtru.termen7 => 'Termen în 7 zile',
                        _Filtru.necitite => 'Cu noutăți',
                        _Filtru.faraTermen => 'Fără termen viitor',
                      },
                      numar[f]!,
                      ales: _filtru == f,
                      onTap: () => setState(() => _filtru = f),
                    ),
                    const SizedBox(width: 8),
                  ],
                  const Spacer(),
                  SizedBox(
                    width: 260,
                    child: TextField(
                      onChanged: (v) => setState(() => _text = v),
                      style: const TextStyle(fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'Filtrează după număr, parte, obiect',
                        hintStyle: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 13.5),
                        prefixIcon: const Icon(Icons.filter_list, size: 18),
                        isDense: true,
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(9),
                          borderSide: const BorderSide(color: D.linie),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(9),
                          borderSide: const BorderSide(color: D.linie),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  PopupMenuButton<_Ordine>(
                    tooltip: 'Ordonează',
                    initialValue: _ordine,
                    onSelected: (o) => setState(() => _ordine = o),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: _Ordine.termen, child: Text('După următorul termen')),
                      PopupMenuItem(value: _Ordine.numar, child: Text('După număr')),
                      PopupMenuItem(value: _Ordine.adaugat, child: Text('Adăugate recent')),
                    ],
                    child: const Padding(
                      padding: EdgeInsets.all(8),
                      child: Icon(Icons.sort, color: D.textMediu),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Panou(
                child: Tabel(
                  coloane: const ['Dosar', 'Părți', 'Instanța', 'Stadiu', 'Următorul termen', ''],
                  flex: const [25, 25, 22, 12, 16, 6],
                  gol: PanouGol(
                    icon: Icons.folder_open_outlined,
                    titlu: toate.isEmpty ? 'Niciun dosar urmărit' : 'Niciun dosar pentru acest filtru',
                    text: toate.isEmpty
                        ? 'Caută un dosar și apasă „Urmărește”. Îl verificăm automat pe portaluri.'
                        : 'Alege alt filtru sau șterge textul căutat.',
                    actiune: toate.isEmpty
                        ? Buton('Caută dosar', icon: Icons.search, principal: true,
                            onPressed: () => nav.mergiLa(Sectiune.cautare))
                        : null,
                  ),
                  onRand: (i) => nav.deschideDosar(dosare[i].dosar),
                  randuri: [
                    for (final s in dosare)
                      () {
                        final d = s.dosar;
                        final (p1, p2) = partiDouaRanduri(d);
                        final urm = urmatorulTermen(d, acum);
                        return <Widget>[
                          DouaRanduri(
                            Row(children: [
                              Container(
                                width: 8,
                                height: 8,
                                margin: const EdgeInsets.only(right: 8),
                                decoration: BoxDecoration(
                                  color: CuloriDosareService.instance.culoare(d),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              Flexible(child: Text(d.numar, style: stilNumar, overflow: TextOverflow.ellipsis)),
                              if (s.necitite > 0) ...[
                                const SizedBox(width: 8),
                                Eticheta('${s.necitite} nou${s.necitite == 1 ? '' : 'e'}', tip: TipEticheta.verde),
                              ],
                            ]),
                            d.obiect,
                          ),
                          DouaRanduri(textRand(p1), p2),
                          DouaRanduri(textRand(d.instanta), d.sectie),
                          Align(alignment: Alignment.centerLeft, child: etichetaStadiu(d.stadiuProcesual)),
                          DouaRanduri(
                            textRand(urm == null ? '—' : ziScurta(urm.data!, acum: acum), ingrosat: urm != null),
                            urm?.ora.isNotEmpty == true ? 'ora ${urm!.ora}' : null,
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: IconButton(
                              tooltip: 'Nu mai urmări',
                              icon: const Icon(Icons.bookmark_remove_outlined, size: 20, color: D.textSecundar),
                              onPressed: () => _nuMaiUrmari(s),
                            ),
                          ),
                        ];
                      }(),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Chip extends StatelessWidget {
  final String text;
  final int numar;
  final bool ales;
  final VoidCallback onTap;
  const _Chip(this.text, this.numar, {required this.ales, required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(20),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: ales ? D.navy : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ales ? D.navy : D.linie),
      ),
      child: Text(
        '$text  $numar',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: ales ? Colors.white : D.textMediu,
        ),
      ),
    ),
  );
}
