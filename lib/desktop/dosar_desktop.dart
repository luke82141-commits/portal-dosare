import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/dosar_model.dart';
import '../utils/instante.dart';
import '../services/biblioteca_service.dart';
import '../services/client_service.dart';
import '../services/monitorizare_service.dart';
import '../utils/ruta.dart';
import '../widgets/parcurs_dosar.dart';
import '../widgets/partea_mea.dart';
import 'date_desktop.dart';
import 'stil.dart';

/// Detaliul unui dosar pe calculator: părțile și detaliile în stânga,
/// ședințele în dreapta (macheta 4-dosar).
class DosarDesktop extends StatefulWidget {
  final Dosar dosar;
  final DateTime? acum;
  const DosarDesktop({super.key, required this.dosar, this.acum});

  @override
  State<DosarDesktop> createState() => _DosarDesktopState();
}

enum _Fila { sedinte, parcurs, caiAtac }

class _DosarDesktopState extends State<DosarDesktop> {
  bool _verifica = false;
  _Fila _fila = _Fila.sedinte;

  @override
  void initState() {
    super.initState();
    ClientService.instance.incarca();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      BibliotecaService.instance.marcheazaCitit(widget.dosar.cheie);
    });
  }

  DosarSalvat? _salvat() {
    for (final d in BibliotecaService.instance.dosare) {
      if (d.dosar.cheie == widget.dosar.cheie) return d;
    }
    return null;
  }

  Future<void> _verificaAcum(Dosar dosar) async {
    if (_verifica) return;
    setState(() => _verifica = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final s = await MonitorizareService.instance.verificaDosar(dosar);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            s.isEmpty
                ? 'Nicio modificare pe portal.'
                : s.length == 1
                ? 'O modificare nouă.'
                : '${s.length} modificări noi.',
          ),
        ),
      );
      BibliotecaService.instance.marcheazaCitit(dosar.cheie);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Portalul nu răspunde acum. Încearcă din nou.')),
      );
    } finally {
      if (mounted) setState(() => _verifica = false);
    }
  }

  Future<void> _comutaUrmarire(Dosar dosar, bool urmarit) async {
    final messenger = ScaffoldMessenger.of(context);
    if (urmarit) {
      await BibliotecaService.instance.sterge(dosar.cheie);
      messenger.showSnackBar(SnackBar(content: Text('Nu mai urmărești dosarul ${dosar.numar}.')));
    } else {
      await BibliotecaService.instance.adauga(dosar);
      messenger.showSnackBar(SnackBar(content: Text('Urmărești dosarul ${dosar.numar}.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([BibliotecaService.instance, ClientService.instance]),
      builder: (context, _) {
        final acum = widget.acum ?? DateTime.now();
        final salvat = _salvat();
        final dosar = salvat?.dosar ?? widget.dosar;
        final urmarit = salvat != null;
        final viitoare = dosar.sedinte
            .where(
              (s) => s.data != null && !s.data!.isBefore(DateTime(acum.year, acum.month, acum.day)),
            )
            .length;
        final inregistrat = dosar.data == null
            ? ''
            : ' · înregistrat pe ${MaterialLocalizations.of(context).formatMediumDate(dosar.data!)}';

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(32, 22, 32, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  InkWell(
                    onTap: () => Navigator.of(context).maybePop(),
                    child: Text('‹ Înapoi', style: stilMic.copyWith(fontSize: 13)),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(bottom: 22),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 12,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              SelectableText(dosar.numar, style: stilTitlu),
                              etichetaStadiu(dosar.stadiuProcesual),
                              if (urmarit) const Eticheta('Urmărit', tip: TipEticheta.verde),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            [
                                  dosar.obiect,
                                  dosar.instanta,
                                  dosar.sectie,
                                ].where((e) => e.isNotEmpty).join(' · ') +
                                inregistrat,
                            style: stilSub,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Buton(
                      'Traseu',
                      icon: Icons.place_outlined,
                      onPressed: () => launchUrl(
                        rutaGoogleMaps(dosar.instanta),
                        mode: LaunchMode.externalApplication,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Buton(
                      urmarit ? 'Nu mai urmări' : 'Urmărește',
                      icon: urmarit ? Icons.bookmark_remove_outlined : Icons.bookmark_add_outlined,
                      principal: !urmarit,
                      onPressed: () => _comutaUrmarire(dosar, urmarit),
                    ),
                    if (urmarit) ...[
                      const SizedBox(width: 10),
                      Buton(
                        _verifica ? 'Se verifică…' : 'Verifică acum',
                        icon: Icons.refresh,
                        principal: true,
                        onPressed: _verifica ? null : () => _verificaAcum(dosar),
                      ),
                    ],
                  ],
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 100,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Parti(dosar),
                        const SizedBox(height: 20),
                        Panou(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text(
                                'Detalii',
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 8),
                              for (final (a, b) in [
                                ('Obiect', dosar.obiect),
                                ('Stadiu procesual', dosar.stadiuProcesual),
                                ('Secție', dosar.sectie),
                                ('Categorie caz', dosar.categorie),
                                ('Data înregistrării', dataScurta(dosar.data)),
                                (
                                  'Termene',
                                  '${dosar.sedinte.length} ședințe${viitoare == 0 ? '' : ', $viitoare ${viitoare == 1 ? 'viitoare' : 'viitoare'}'}',
                                ),
                                ('Sursa', dosar.sursaPortal),
                                if (salvat?.ultimaVerificare != null)
                                  (
                                    'Ultima verificare',
                                    candRelativ(salvat!.ultimaVerificare!, acum: acum),
                                  ),
                              ])
                                if (b.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(vertical: 7),
                                    decoration: BoxDecoration(
                                      border: Border(bottom: BorderSide(color: D.linieFina)),
                                    ),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        SizedBox(
                                          width: 150,
                                          child: Text(a, style: TextStyle(color: D.textSecundar)),
                                        ),
                                        Expanded(
                                          child: SelectableText(
                                            b,
                                            style: const TextStyle(fontWeight: FontWeight.w500),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                            ],
                          ),
                        ),
                        if (salvat != null && salvat.modificari.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          Panou(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const AntetPanou('Schimbări detectate'),
                                for (final m in salvat.modificari.take(6))
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(m.text),
                                        Text(
                                          candRelativ(m.detectataLa, acum: acum),
                                          style: stilMic,
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    flex: 150,
                    child: Panou(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AntetPanou(
                            switch (_fila) {
                              _Fila.sedinte => 'Ședințe',
                              _Fila.parcurs => 'Parcurs pe instanțe',
                              _Fila.caiAtac => 'Căi de atac',
                            },
                            dreapta: SegmentedButton<_Fila>(
                              showSelectedIcon: false,
                              style: const ButtonStyle(visualDensity: VisualDensity.compact),
                              segments: const [
                                ButtonSegment(value: _Fila.sedinte, label: Text('Ședințe')),
                                ButtonSegment(value: _Fila.parcurs, label: Text('Parcurs')),
                                ButtonSegment(value: _Fila.caiAtac, label: Text('Căi de atac')),
                              ],
                              selected: {_fila},
                              onSelectionChanged: (s) => setState(() => _fila = s.first),
                            ),
                          ),
                          switch (_fila) {
                            _Fila.sedinte => _Sedinte(dosar, acum),
                            _Fila.parcurs => Padding(
                              padding: const EdgeInsets.all(16),
                              child: ParcursDosarCard(key: ValueKey(dosar.cheie), dosar: dosar),
                            ),
                            _Fila.caiAtac => _CaiAtac(dosar),
                          },
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Parti extends StatelessWidget {
  final Dosar dosar;
  const _Parti(this.dosar);

  @override
  Widget build(BuildContext context) {
    final clienti = ClientService.instance;
    return Panou(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AntetPanou('Părți'),
          if (dosar.parti.isEmpty)
            Padding(
              padding: EdgeInsets.all(20),
              child: Text('Portalul nu dă părțile acestui dosar.', style: stilSub),
            ),
          for (final (i, p) in dosar.parti.indexed) ...[
            if (i > 0) Divider(height: 1, color: D.linieFina),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 8, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SelectableText(p.nume, style: const TextStyle(fontWeight: FontWeight.w600)),
                        if (clienti.esteClient(dosar, p)) const Eticheta('partea mea'),
                      ],
                    ),
                  ),
                  Text(p.calitate, style: stilMic),
                  IconButton(
                    tooltip: clienti.esteClient(dosar, p)
                        ? 'Nu mai e partea mea'
                        : 'Marchează drept partea mea',
                    icon: Icon(
                      clienti.esteClient(dosar, p) ? Icons.star : Icons.star_border,
                      size: 20,
                      color: clienti.esteClient(dosar, p) ? D.auriu : D.textSecundar,
                    ),
                    onPressed: () => comutaParteaMea(context, dosar, p),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Sedinte extends StatelessWidget {
  final Dosar dosar;
  final DateTime acum;
  const _Sedinte(this.dosar, this.acum);

  @override
  Widget build(BuildContext context) {
    final sedinte = dosar.sedinteSortate;
    final urmator = urmatorulTermen(dosar, acum);
    if (sedinte.isEmpty) {
      return const PanouGol(
        icon: Icons.event_busy_outlined,
        titlu: 'Nicio ședință',
        text: 'Portalul nu are încă ședințe pentru acest dosar.',
      );
    }
    final loc = MaterialLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
      child: Column(
        children: [
          for (final (i, s) in sedinte.indexed)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                border: i == sedinte.length - 1
                    ? null
                    : Border(bottom: BorderSide(color: D.linieFina)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    margin: const EdgeInsets.only(top: 5, right: 14),
                    decoration: BoxDecoration(
                      color: identical(s, urmator) ? D.navy : D.gri,
                      shape: BoxShape.circle,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              s.data == null
                                  ? 'Fără dată'
                                  : loc.formatFullDate(s.data!).split(', ').last,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              [
                                s.ora,
                                if (s.complet.isNotEmpty) 'Complet ${s.complet}',
                              ].where((x) => x.isNotEmpty).join(' · '),
                              style: stilMic,
                            ),
                            const Spacer(),
                            if (identical(s, urmator))
                              const Eticheta('Următorul termen')
                            else if (s.solutie.isNotEmpty)
                              Eticheta(
                                s.solutie,
                                tip: s.solutie.toLowerCase().startsWith('amân')
                                    ? TipEticheta.galben
                                    : TipEticheta.gri,
                              ),
                          ],
                        ),
                        if (s.solutieSumar.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          SelectableText(
                            s.solutieSumar,
                            style: TextStyle(color: D.textMediu, height: 1.5),
                          ),
                        ],
                        if (s.document.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            [
                              numeDocument(s.document),
                              if (s.numarDocument.isNotEmpty) 'nr. ${s.numarDocument}',
                              if (s.dataDocument != null) dataScurta(s.dataDocument),
                            ].join(' · '),
                            style: stilMic,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _CaiAtac extends StatelessWidget {
  final Dosar dosar;
  const _CaiAtac(this.dosar);

  @override
  Widget build(BuildContext context) {
    if (dosar.caiAtac.isEmpty) {
      return const PanouGol(
        icon: Icons.gavel_outlined,
        titlu: 'Nicio cale de atac',
        text: 'Portalul nu arată căi de atac declarate.',
      );
    }
    return Tabel(
      coloane: const ['Data', 'Tip', 'Declarată de'],
      flex: const [20, 30, 50],
      randuri: [
        for (final c in dosar.caiAtac)
          [textRand(dataScurta(c.dataDeclarare)), textRand(c.tip), textRand(c.parteDeclaratoare)],
      ],
    );
  }
}
