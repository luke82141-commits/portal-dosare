import 'package:flutter/material.dart';

import '../widgets/memento_backup.dart';
import '../services/biblioteca_service.dart';
import '../services/culori_service.dart';
import '../services/termene_procedurale_service.dart';
import '../web/cont.dart';
import 'date_desktop.dart';
import 'shell_desktop.dart';
import 'stil.dart';

/// Pagina de start pe calculator: cifrele principale, termenele următoare
/// și ce s-a schimbat (macheta 2-acasa).
class AcasaDesktop extends StatefulWidget {
  final DateTime? acum;
  const AcasaDesktop({super.key, this.acum});

  @override
  State<AcasaDesktop> createState() => _AcasaDesktopState();
}

class _AcasaDesktopState extends State<AcasaDesktop> {
  @override
  void initState() {
    super.initState();
    TermeneProceduraleService.instance.incarca();
  }

  String _salut(DateTime acum) {
    final ora = acum.hour;
    final s = ora < 11
        ? 'Bună dimineața'
        : ora < 18
        ? 'Bună ziua'
        : 'Bună seara';
    final prenume = (ContWeb.nume ?? '').trim().split(' ').first;
    return prenume.isEmpty ? s : '$s, $prenume';
  }

  @override
  Widget build(BuildContext context) {
    final nav = NavigareDesktop.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        BibliotecaService.instance,
        TermeneProceduraleService.instance,
        CuloriDosareService.instance,
      ]),
      builder: (context, _) {
        final acum = widget.acum ?? DateTime.now();
        final dosare = BibliotecaService.instance.urmarite;
        final termene = termeneViitoare(dosare, acum);
        final saptamana = termene
            .where((t) => t.data.difference(DateTime(acum.year, acum.month, acum.day)).inDays < 7)
            .toList();
        final schimbari = schimbariRecente(dosare);
        final necitite = BibliotecaService.instance.totalNecitite;
        final actualizateAzi = dosare
            .where((s) => schimbareProaspata(s, acum)?.$2 == Prospetime.azi)
            .length;
        final azi = DateTime(acum.year, acum.month, acum.day);
        final procedurale = [
          for (final t in TermeneProceduraleService.instance.termene)
            if (!t.ultimaZi.isBefore(azi)) t,
        ]..sort((a, b) => a.ultimaZi.compareTo(b.ultimaZi));
        final instante = {for (final s in dosare) s.dosar.institutie}.length;
        final verificat = ultimaVerificare(dosare);
        final dataAzi = MaterialLocalizations.of(context).formatFullDate(acum);

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(32, 28, 32, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AntetPagina(
                _salut(acum),
                sub:
                    '${dataAzi[0].toUpperCase()}${dataAzi.substring(1)}'
                    '${verificat == null ? '' : ' · ultima verificare a portalurilor ${candRelativ(verificat, acum: acum)}'}',
                actiuni: [
                  Buton(
                    'Caută dosar',
                    icon: Icons.search,
                    onPressed: () => nav.mergiLa(Sectiune.cautare),
                  ),
                  Buton(
                    'Urmărește un dosar',
                    icon: Icons.add,
                    principal: true,
                    onPressed: () => nav.mergiLa(Sectiune.cautare),
                  ),
                ],
              ),
              const MementoBackupBara(margine: EdgeInsets.only(bottom: 16)),
              Row(
                children: [
                  _Cifra(
                    'Dosare urmărite',
                    // Un dosar = un număr (fondul și căile de atac sunt etape).
                    '${{for (final s in dosare) s.dosar.numar}.length}',
                    instante == 0
                        ? 'niciun dosar încă'
                        : 'pe $instante ${instante == 1 ? 'instanță' : 'instanțe'}',
                    onTap: () => nav.mergiLa(Sectiune.urmarite),
                  ),
                  _Cifra(
                    'Termene în următoarele 7 zile',
                    '${saptamana.length}',
                    saptamana.isEmpty
                        ? 'niciun termen'
                        : 'primul ${ziScurta(saptamana.first.data, acum: acum).toLowerCase()}'
                              '${saptamana.first.sedinta.ora.isEmpty ? '' : ', ora ${saptamana.first.sedinta.ora}'}',
                    culoare: D.navy,
                    onTap: () => nav.mergiLa(Sectiune.calendar),
                  ),
                  _Cifra(
                    'Actualizări necitite',
                    '$necitite',
                    necitite == 0 ? 'ești la zi' : 'vezi notificările',
                    culoare: necitite == 0 ? D.textSecundar : D.verde,
                    onTap: () => nav.mergiLa(Sectiune.notificari),
                  ),
                  _Cifra(
                    'Termene procedurale',
                    '${procedurale.length}',
                    procedurale.isEmpty
                        ? 'niciunul în curs'
                        : '${procedurale.first.act} până pe ${dataScurta(procedurale.first.ultimaZi).substring(0, 5)}',
                    culoare: procedurale.isEmpty ? D.textSecundar : D.portocaliu,
                    onTap: () => nav.mergiLa(Sectiune.calculator),
                  ),
                ].expand((w) => [Expanded(child: w), const SizedBox(width: 16)]).toList()..removeLast(),
              ),
              const SizedBox(height: 20),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 165,
                    child: _TermeneUrmatoare(termene.take(6).toList(), acum, actualizateAzi),
                  ),
                  const SizedBox(width: 20),
                  Expanded(flex: 100, child: _CeSaSchimbat(schimbari.take(5).toList(), acum)),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Cifra extends StatelessWidget {
  final String titlu, valoare, jos;
  final Color culoare;
  final VoidCallback? onTap;
  _Cifra(this.titlu, this.valoare, this.jos, {Color? culoare, this.onTap})
    : culoare = culoare ?? D.textSecundar;

  @override
  Widget build(BuildContext context) => Panou(
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              titlu,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: D.textSecundar),
            ),
            const SizedBox(height: 6),
            Text(
              valoare,
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              jos,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, color: culoare),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Punct extends StatelessWidget {
  final Color culoare;
  const _Punct(this.culoare);
  @override
  Widget build(BuildContext context) => Container(
    width: 8,
    height: 8,
    margin: const EdgeInsets.only(right: 8, top: 1),
    decoration: BoxDecoration(color: culoare, shape: BoxShape.circle),
  );
}

class _TermeneUrmatoare extends StatelessWidget {
  final List<TermenViitor> termene;
  final DateTime acum;
  final int actualizateAzi;
  const _TermeneUrmatoare(this.termene, this.acum, this.actualizateAzi);

  @override
  Widget build(BuildContext context) {
    final nav = NavigareDesktop.of(context);
    final proaspete = [for (final t in termene) schimbareProaspata(t.salvat, acum)];
    return Panou(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AntetPanou(
            'Termene următoare',
            langa: actualizateAzi == 0
                ? null
                : PastilaProaspata(
                    '$actualizateAzi ${actualizateAzi == 1 ? 'actualizat' : 'actualizate'} azi',
                    azi: true,
                  ),
            legatura: 'Vezi calendarul',
            onLegatura: () => nav.mergiLa(Sectiune.calendar),
          ),
          Tabel(
            coloane: const ['Data', 'Dosar', 'Părți', 'Instanța'],
            flex: const [16, 26, 26, 28],
            gol: const PanouGol(
              icon: Icons.event_available_outlined,
              titlu: 'Niciun termen viitor',
              text: 'Termenele dosarelor urmărite apar aici.',
            ),
            onRand: (i) => nav.deschideDosar(termene[i].salvat.dosar),
            proaspat: (i) => switch (proaspete[i]?.$2) {
              Prospetime.azi => true,
              Prospetime.recent => false,
              null => null,
            },
            randuri: [
              for (final (i, t) in termene.indexed)
                () {
                  final d = t.salvat.dosar;
                  final pr = proaspete[i];
                  final (p1, p2) = partiDouaRanduri(d);
                  final ora = [
                    t.sedinta.ora,
                    if (t.sedinta.complet.isNotEmpty) t.sedinta.complet,
                  ].where((x) => x.isNotEmpty).join(' · ');
                  return <Widget>[
                    _Celula(
                      sus: _unRand(ziScurta(t.data, acum: acum), ingrosat: true),
                      jos: ora,
                    ),
                    _Celula(
                      sus: Row(
                        children: [
                          _Punct(CuloriDosareService.instance.culoare(d)),
                          Flexible(
                            child: Text(
                              d.numar,
                              style: stilNumar,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      jos: d.obiect,
                      dedesubt: pr == null
                          ? null
                          : Tooltip(
                              message: pr.$1.text,
                              child: PastilaProaspata(
                                etichetaProaspata(pr.$1, acum, scurt: true),
                                azi: pr.$2 == Prospetime.azi,
                              ),
                            ),
                    ),
                    _Celula(sus: _unRand(p1), jos: p2),
                    _Celula(sus: _unRand(d.instanta), jos: d.sectie),
                  ];
                }(),
            ],
          ),
        ],
      ),
    );
  }
}

String _curat(String t) => t.replaceAll(RegExp(r'\s+'), ' ').trim();

Widget _unRand(String t, {bool ingrosat = false}) => Text(
  _curat(t),
  maxLines: 1,
  softWrap: false,
  overflow: TextOverflow.ellipsis,
  style: TextStyle(
    fontSize: 14,
    fontWeight: ingrosat ? FontWeight.w600 : FontWeight.w500,
    color: D.text,
  ),
);

/// Celulă cu un rând principal și unul secundar, fiecare pe o singură linie,
/// ca rândurile tabelului să aibă aceeași înălțime.
class _Celula extends StatelessWidget {
  final Widget sus;
  final String? jos;
  final Widget? dedesubt;
  const _Celula({required this.sus, this.jos, this.dedesubt});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      sus,
      const SizedBox(height: 4),
      Text(
        _curat(jos ?? '').isEmpty ? ' ' : _curat(jos!),
        style: stilMic,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
      ),
      if (dedesubt != null) ...[const SizedBox(height: 8), dedesubt!],
    ],
  );
}

class _CeSaSchimbat extends StatelessWidget {
  final List<SchimbareRecenta> schimbari;
  final DateTime acum;
  const _CeSaSchimbat(this.schimbari, this.acum);

  @override
  Widget build(BuildContext context) {
    final nav = NavigareDesktop.of(context);
    return Panou(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AntetPanou(
            'Ce s-a schimbat',
            legatura: 'Toate',
            onLegatura: () => nav.mergiLa(Sectiune.notificari),
          ),
          if (schimbari.isEmpty)
            const PanouGol(
              icon: Icons.notifications_none,
              titlu: 'Nicio schimbare încă',
              text: 'Când apare o soluție, un termen sau un document nou, îl vezi aici.',
            ),
          for (final (i, s) in schimbari.indexed) ...[
            if (i > 0) Divider(height: 1, color: D.linieFina),
            InkWell(
              onTap: () => nav.deschideDosar(s.salvat.dosar),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Eticheta(
                      switch (s.tip) {
                        TipSchimbare.solutie => 'Soluție',
                        TipSchimbare.termen => 'Termen nou',
                        TipSchimbare.document => 'Document',
                        TipSchimbare.alta => 'Modificare',
                      },
                      tip: switch (s.tip) {
                        TipSchimbare.solutie => TipEticheta.verde,
                        TipSchimbare.termen => TipEticheta.albastru,
                        TipSchimbare.document => TipEticheta.galben,
                        TipSchimbare.alta => TipEticheta.gri,
                      },
                      latime: 96,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(s.salvat.dosar.numar, style: stilNumar.copyWith(fontSize: 13.5)),
                              if (s.necitita) ...[
                                const SizedBox(width: 6),
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(color: D.rosu, shape: BoxShape.circle),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            s.modificare.text,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 14, color: D.text),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${candRelativ(s.modificare.detectataLa, acum: acum)} · ${s.salvat.dosar.instanta}',
                            style: stilMic,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
