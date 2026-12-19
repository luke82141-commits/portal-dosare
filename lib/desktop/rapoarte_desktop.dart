import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/dosar_model.dart';
import '../screens/rapoarte_screen.dart';
import '../services/biblioteca_service.dart';
import '../services/pro_service.dart';
import '../services/raport_service.dart';
import 'date_desktop.dart' show partiDouaRanduri;
import 'shell_desktop.dart';
import 'statistica_personalizata_desktop.dart' show culoareCategorie;
import 'statistici_desktop.dart' show arataDosareStatistica;
import 'stil.dart';

/// Rapoarte pe site (macheta 14): în stânga perioada și beneficiarul, în
/// dreapta cifrele, hotărârile pe soluția dată, instanțele și tabelele.
class RapoarteDesktop extends StatefulWidget {
  const RapoarteDesktop({super.key});

  @override
  State<RapoarteDesktop> createState() => _RapoarteDesktopState();
}

class _RapoarteDesktopState extends State<RapoarteDesktop> {
  var _interval = IntervalRaport.pentru(PerioadaRaport.lunar, DateTime.now());
  final _beneficiar = TextEditingController();
  String? _lucreaza;
  int _fila = 0;
  Set<ParteRaport> _parti = {...toateParteleRaport};
  static const _cheieParti = 'raport_parti_v1';

  @override
  void initState() {
    super.initState();
    ProService.instance.incarca();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      _beneficiar.text = p.getString(cheieBeneficiarRaport) ?? '';
      final salvate = p.getStringList(_cheieParti);
      if (salvate != null) {
        setState(
          () => _parti = {
            for (final x in ParteRaport.values)
              if (salvate.contains(x.name)) x,
          },
        );
      }
    });
  }

  @override
  void dispose() {
    _beneficiar.dispose();
    super.dispose();
  }

  Future<void> _exporta(Raport r, String extensie) async {
    setState(() => _lucreaza = extensie);
    try {
      await exportaRaport(context, r.cuParti(_parti), extensie);
    } finally {
      if (mounted) setState(() => _lucreaza = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([ProService.instance, BibliotecaService.instance]),
      builder: (context, _) {
        if (!ProService.instance.activ) {
          return const Center(child: SizedBox(width: 760, child: RapoarteScreen()));
        }
        final r = construiesteRaport(
          BibliotecaService.instance.dosare,
          _interval,
          beneficiar: _beneficiar.text,
        );
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(32, 28, 32, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AntetPagina(
                'Rapoarte',
                sub: 'Activitatea dosarelor urmărite, pe perioadă',
                actiuni: [
                  Buton(
                    _lucreaza == 'docx' ? 'Se pregătește…' : 'Word',
                    icon: Icons.description_outlined,
                    onPressed: _lucreaza != null || _parti.isEmpty
                        ? null
                        : () => _exporta(r, 'docx'),
                  ),
                  Buton(
                    _lucreaza == 'pdf' ? 'Se pregătește…' : 'Descarcă PDF',
                    icon: Icons.picture_as_pdf_outlined,
                    principal: true,
                    onPressed: _lucreaza != null || _parti.isEmpty
                        ? null
                        : () => _exporta(r, 'pdf'),
                  ),
                ],
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 340,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [_stanga(r)],
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(child: _dreapta(r)),
                ],
              ),
              const SizedBox(height: 20),
              _tabele(r),
            ],
          ),
        );
      },
    );
  }

  Widget _eticheta(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(t.toUpperCase(), style: stilAntetTabel),
  );

  Widget _stanga(Raport r) {
    Widget sageata(IconData i, String tooltip, VoidCallback f) => Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: f,
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: D.linie),
          ),
          child: Icon(i, size: 20, color: D.textSecundar),
        ),
      ),
    );
    Widget separator() => Divider(height: 36, color: D.linieFina);
    return Panou(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _eticheta('Perioada'),
          SegmentedButton<PerioadaRaport>(
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              backgroundColor: D.panou,
              foregroundColor: D.textMediu,
              selectedBackgroundColor: D.soft,
              selectedForegroundColor: D.navy,
              side: BorderSide(color: D.linie),
              visualDensity: VisualDensity.compact,
              textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
            segments: const [
              ButtonSegment(value: PerioadaRaport.saptamanal, label: Text('Săptămână')),
              ButtonSegment(value: PerioadaRaport.lunar, label: Text('Lună')),
              ButtonSegment(value: PerioadaRaport.anual, label: Text('An')),
            ],
            selected: {_interval.perioada},
            onSelectionChanged: (s) =>
                setState(() => _interval = IntervalRaport.pentru(s.first, _interval.inceput)),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              sageata(
                Icons.chevron_left,
                'Perioada anterioară',
                () => setState(() => _interval = _interval.precedent),
              ),
              Expanded(
                child: Text(
                  _interval.eticheta,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: D.text),
                ),
              ),
              sageata(
                Icons.chevron_right,
                'Perioada următoare',
                () => setState(() => _interval = _interval.urmator),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(_interval.text, textAlign: TextAlign.center, style: stilMic),
          separator(),
          _eticheta('Ce include'),
          for (final p in ParteRaport.values)
            _Bifa(
              p.nume,
              numar: switch (p) {
                ParteRaport.sinteza => null,
                ParteRaport.termene => r.termene.length,
                ParteRaport.hotarari => r.hotarari.length,
                ParteRaport.caiAtac => r.caiAtac.length,
                ParteRaport.urmatoare => r.urmatoare.length,
              },
              bifat: _parti.contains(p),
              onTap: () {
                setState(() => _parti.contains(p) ? _parti.remove(p) : _parti.add(p));
                SharedPreferences.getInstance().then(
                  (pr) => pr.setStringList(_cheieParti, [for (final x in _parti) x.name]),
                );
              },
            ),
          if (_parti.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Bifează cel puțin un capitol.', style: stilMic.copyWith(color: D.rosu)),
            ),
          separator(),
          _eticheta('Beneficiar (opțional)'),
          TextField(
            controller: _beneficiar,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => setState(() {}),
            style: TextStyle(fontSize: 14, color: D.text),
            decoration: InputDecoration(
              isDense: true,
              hintText: 'ex. numele părții',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
          const SizedBox(height: 7),
          Text('Apare pe prima pagină a raportului.', style: stilMic),
          separator(),
          Text(
            'Raportul se întocmește din dosarele urmărite, cu datele publicate pe portal la '
            'ultima verificare.',
            style: stilMic.copyWith(height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _dreapta(Raport r) {
    final amanari = r.amanari;
    final procAm = r.termene.isEmpty ? 0 : (amanari * 100 / r.termene.length).round();
    final dosareCuHot = {for (final h in r.hotarari) h.dosar.cheie}.length;
    final tipuriAtac = <String, int>{};
    for (final c in r.caiAtac) {
      final t = c.cale.tip.trim().isEmpty ? 'altele' : c.cale.tip.trim().toLowerCase();
      tipuriAtac[t] = (tipuriAtac[t] ?? 0) + 1;
    }
    final atac = (tipuriAtac.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
        .take(2)
        .map((e) => '${e.key} ${e.value}')
        .join(' · ');
    final urm = r.urmatoare.isEmpty ? null : r.urmatoare.first.sedinta.data;
    final eticUrm = switch (_interval.perioada) {
      PerioadaRaport.saptamanal => 'Termene în săptămâna următoare',
      PerioadaRaport.lunar => 'Termene în luna următoare',
      PerioadaRaport.anual => 'Termene în primele 30 de zile',
    };
    final cifre = <(String, String, String, Color?, Iterable<Dosar>)>[
      (
        'Dosare monitorizate',
        '${r.dosareMonitorizate}',
        'pe ${r.instante} instanțe',
        null,
        [for (final s in BibliotecaService.instance.urmarite) s.dosar],
      ),
      (
        'Termene în perioadă',
        '${r.termene.length}',
        r.termene.isEmpty ? 'niciun termen' : 'din care $amanari amânate ($procAm%)',
        null,
        r.termene.map((t) => t.dosar),
      ),
      (
        'Hotărâri pronunțate',
        '${r.hotarari.length}',
        r.hotarari.isEmpty ? 'niciuna' : 'în $dosareCuHot ${dosareCuHot == 1 ? 'dosar' : 'dosare'}',
        null,
        r.hotarari.map((t) => t.dosar),
      ),
      (
        'Căi de atac declarate',
        '${r.caiAtac.length}',
        atac.isEmpty ? 'niciuna' : atac,
        null,
        r.caiAtac.map((c) => c.dosar),
      ),
      (
        eticUrm,
        '${r.urmatoare.length}',
        urm == null ? 'niciunul' : 'primul pe ${dataScurta(urm)}',
        null,
        r.urmatoare.map((t) => t.dosar),
      ),
      (
        'Amânări',
        '$amanari',
        '$procAm% din termene',
        amanari > 0 ? D.portocaliu : null,
        [
          for (final t in r.termene)
            if (tipSolutie(t.sedinta) == TipSolutie.amanare) t.dosar,
        ],
      ),
    ];

    Widget cifra((String, String, String, Color?, Iterable<Dosar>) c) => Panou(
      padding: EdgeInsets.zero,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => arataDosareDinRaport(context, c.$1, c.$5),
          hoverColor: D.hover,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.$1, style: TextStyle(fontSize: 13, color: D.textSecundar)),
                const SizedBox(height: 4),
                Text(
                  c.$2,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: c.$4 ?? D.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  c.$3,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: D.textSecundar),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final rand in [cifre.sublist(0, 3), cifre.sublist(3)]) ...[
          Row(
            children: [
              for (final (i, c) in rand.indexed) ...[
                if (i > 0) const SizedBox(width: 14),
                Expanded(child: cifra(c)),
              ],
            ],
          ),
          const SizedBox(height: 14),
        ],
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 5, child: _Solutii(r)),
            const SizedBox(width: 20),
            Expanded(flex: 5, child: _PeInstante(r)),
          ],
        ),
      ],
    );
  }

  Widget _tabele(Raport r) {
    final nav = NavigareDesktop.of(context);
    final file = [
      ('Hotărâri', r.hotarari.length),
      ('Termene', r.termene.length),
      ('Căi de atac', r.caiAtac.length),
      (
        switch (_interval.perioada) {
          PerioadaRaport.saptamanal => 'Săptămâna următoare',
          PerioadaRaport.lunar => 'Luna următoare',
          PerioadaRaport.anual => 'Primele 30 de zile',
        },
        r.urmatoare.length,
      ),
    ];
    Widget fila(int i) {
      final ales = _fila == i;
      return InkWell(
        onTap: () => setState(() => _fila = i),
        child: Container(
          padding: const EdgeInsets.fromLTRB(2, 12, 2, 10),
          margin: const EdgeInsets.only(right: 24),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: ales ? D.navy : Colors.transparent, width: 2.5),
            ),
          ),
          child: Text(
            '${file[i].$1} (${file[i].$2})',
            style: TextStyle(
              fontSize: 14,
              fontWeight: ales ? FontWeight.w700 : FontWeight.w500,
              color: ales ? D.navy : D.textMediu,
            ),
          ),
        ),
      );
    }

    final gol = PanouGol(
      icon: Icons.inbox_outlined,
      titlu: 'Nimic în perioada aleasă',
      text: 'Schimbă perioada din stânga.',
    );
    Widget tabelTermene(List<RandTermen> l, {bool cuSolutie = false}) => Tabel(
      coloane: ['Dosar', 'Părți', 'Instanța', 'Data', cuSolutie ? 'Soluția' : 'Complet · soluție'],
      flex: const [14, 22, 18, 10, 36],
      gol: gol,
      onRand: (i) => nav.deschideDosar(l[i].dosar),
      randuri: [
        for (final t in l.take(200))
          () {
            final d = t.dosar;
            final (p1, p2) = partiDouaRanduri(d);
            final s = t.sedinta;
            final nume = esteHotarare(s) || cuSolutie ? _numeSolutie(s) : null;
            return <Widget>[
              DouaRanduri(Text(d.numar, style: stilNumar), d.obiect),
              DouaRanduri(textRand(p1), p2),
              DouaRanduri(textRand(d.instanta), d.sectie),
              DouaRanduri(
                textRand(dataScurta(cuSolutie ? t.dataHotarare : s.data)),
                s.ora.isEmpty ? null : 'ora ${s.ora}',
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (nume != null)
                    _PastilaSolutie(nume)
                  else
                    textRand(
                      [
                        if (s.complet.isNotEmpty) s.complet,
                        if (s.solutie.isNotEmpty) s.solutie,
                      ].join(' · ').ifEmpty('—'),
                    ),
                  if (t.solutie.isNotEmpty && t.solutie != s.solutie) ...[
                    const SizedBox(height: 4),
                    Text(t.solutie, maxLines: 2, overflow: TextOverflow.ellipsis, style: stilMic),
                  ],
                ],
              ),
            ];
          }(),
      ],
    );

    final continut = switch (_fila) {
      0 => tabelTermene(r.hotarari, cuSolutie: true),
      1 => tabelTermene(r.termene),
      3 => tabelTermene(r.urmatoare),
      _ => Tabel(
        coloane: const ['Dosar', 'Instanța', 'Calea de atac', 'Declarată de', 'Data'],
        flex: const [18, 22, 18, 30, 12],
        gol: gol,
        onRand: (i) => nav.deschideDosar(r.caiAtac[i].dosar),
        randuri: [
          for (final c in r.caiAtac.take(200))
            <Widget>[
              DouaRanduri(Text(c.dosar.numar, style: stilNumar), c.dosar.obiect),
              DouaRanduri(textRand(c.dosar.instanta), c.dosar.sectie),
              textRand(c.cale.tip.ifEmpty('—'), ingrosat: true),
              textRand(c.cale.parteDeclaratoare.ifEmpty('—')),
              textRand(dataScurta(c.cale.dataDeclarare)),
            ],
        ],
      ),
    };
    final lista = switch (_fila) {
      0 => r.hotarari.length,
      1 => r.termene.length,
      2 => r.caiAtac.length,
      _ => r.urmatoare.length,
    };
    return Panou(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Row(children: [for (var i = 0; i < file.length; i++) fila(i)]),
          ),
          Divider(height: 1, color: D.linie),
          continut,
          if (lista > 200)
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                'Se văd primele 200 din $lista. Raportul PDF/Word le cuprinde pe toate.',
                style: stilMic,
              ),
            ),
        ],
      ),
    );
  }
}

String _numeSolutie(Sedinta s) => switch (tipSolutie(s)) {
  TipSolutie.admite => 'Admite',
  TipSolutie.admiteInParte => 'Admite în parte',
  TipSolutie.respinge => 'Respinge',
  TipSolutie.amanare => 'Amânare',
  TipSolutie.alta => numeSolutieDetaliat(s),
};

extension on String {
  String ifEmpty(String alt) => trim().isEmpty ? alt : this;
}

class _PastilaSolutie extends StatelessWidget {
  final String nume;
  const _PastilaSolutie(this.nume);

  @override
  Widget build(BuildContext context) {
    final c = culoareCategorie(nume);
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 3, 10, 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: temaNoapte ? 0.18 : 0.12),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: c, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              nume,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: D.text),
            ),
          ),
        ],
      ),
    );
  }
}

/// Hotărârile pe soluția dată efectiv: bară + listă; „alte soluții”
/// desfăcut (declinare, suspendare…).
class _Solutii extends StatelessWidget {
  final Raport r;
  const _Solutii(this.r);

  @override
  Widget build(BuildContext context) {
    final l = r.solutiiDefalcate;
    final total = r.hotarari.length;
    final alte = l.skip(3).where((x) => x.$2 > 0).toList();
    final nAlte = alte.fold(0, (a, x) => a + x.$2);
    String proc(int n) => total == 0 ? '—' : '${(n * 100 / total).round()}%';
    Widget rand(String nume, int n, {bool sub = false}) => InkWell(
      onTap: n == 0
          ? null
          : () => arataDosareDinRaport(context, etichetaSolutieRaport(nume), [
              for (final h in r.hotarari)
                if (Raport.categorieHotarare(h) == nume) h.dosar,
            ]),
      hoverColor: D.hover,
      child: Container(
        padding: EdgeInsets.fromLTRB(sub ? 18 : 0, 9, 0, 9),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: D.linieFina)),
        ),
        child: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: culoareCategorie(nume), shape: BoxShape.circle),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                etichetaSolutieRaport(nume),
                style: TextStyle(fontSize: sub ? 13.5 : 14, color: sub ? D.textMediu : D.text),
              ),
            ),
            Text(
              '$n',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: D.text),
            ),
            SizedBox(
              width: 50,
              child: Text(proc(n), textAlign: TextAlign.right, style: stilMic),
            ),
          ],
        ),
      ),
    );
    return Panou(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Hotărâri pronunțate · $total',
            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: D.text),
          ),
          const SizedBox(height: 3),
          Text('Față de partea mea', style: stilMic),
          const SizedBox(height: 16),
          if (total > 0)
            ClipRRect(
              borderRadius: BorderRadius.circular(7),
              child: SizedBox(
                height: 14,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, (nume, n)) in l.where((x) => x.$2 > 0).indexed) ...[
                      if (i > 0) SizedBox(width: 2, child: ColoredBox(color: D.panou)),
                      Expanded(
                        flex: n,
                        child: Tooltip(
                          message: '${etichetaSolutieRaport(nume)}: $n (${proc(n)})',
                          child: ColoredBox(
                            color: culoareCategorie(nume),
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          if (total > 0) const SizedBox(height: 10),
          for (final (nume, n) in l.take(3)) rand(nume, n),
          if (alte.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 2),
              child: Text('Alte soluții · $nAlte', style: stilMic),
            ),
            for (final (nume, n) in alte) rand(nume, n, sub: true),
          ],
        ],
      ),
    );
  }
}

/// Termenele și hotărârile din perioadă pe instanțe.
class _PeInstante extends StatelessWidget {
  final Raport r;
  const _PeInstante(this.r);

  @override
  Widget build(BuildContext context) {
    final termene = <String, int>{};
    final hot = <String, int>{};
    for (final t in r.termene) {
      termene[t.dosar.instanta] = (termene[t.dosar.instanta] ?? 0) + 1;
    }
    for (final h in r.hotarari) {
      hot[h.dosar.instanta] = (hot[h.dosar.instanta] ?? 0) + 1;
    }
    final instante = {...termene.keys, ...hot.keys}.toList()
      ..sort((a, b) => (termene[b] ?? 0).compareTo(termene[a] ?? 0));
    TextStyle s([bool b = false]) =>
        TextStyle(fontSize: 13.5, color: D.text, fontWeight: b ? FontWeight.w600 : FontWeight.w400);
    Widget rand(List<Widget> c) => Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: D.linieFina)),
      ),
      child: Row(
        children: [
          Expanded(child: c[0]),
          SizedBox(width: 66, child: c[1]),
          SizedBox(width: 70, child: c[2]),
        ],
      ),
    );
    return Panou(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Pe instanțe',
            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: D.text),
          ),
          const SizedBox(height: 3),
          Text('Termene și hotărâri în perioadă', style: stilMic),
          const SizedBox(height: 12),
          rand([
            Text('INSTANȚA', style: stilAntetTabel),
            Text('TERMENE', textAlign: TextAlign.right, style: stilAntetTabel),
            Text('HOTĂRÂRI', textAlign: TextAlign.right, style: stilAntetTabel),
          ]),
          if (instante.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text('Nicio activitate în perioada aleasă.', style: stilMic),
            ),
          for (final i in instante.take(8))
            InkWell(
              onTap: () => arataDosareDinRaport(context, i, [
                for (final t in [...r.termene, ...r.hotarari])
                  if (t.dosar.instanta == i) t.dosar,
              ]),
              hoverColor: D.hover,
              child: rand([
                Text(i, maxLines: 2, overflow: TextOverflow.ellipsis, style: s()),
                Text('${termene[i] ?? 0}', textAlign: TextAlign.right, style: s()),
                Text('${hot[i] ?? 0}', textAlign: TextAlign.right, style: s()),
              ]),
            ),
          if (instante.length > 8)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text('și încă ${instante.length - 8} instanțe', style: stilMic),
            ),
        ],
      ),
    );
  }
}

/// Rând cu bifă rotunjită, în stilul site-ului.
class _Bifa extends StatefulWidget {
  final String text;
  final int? numar;
  final bool bifat;
  final VoidCallback onTap;
  const _Bifa(this.text, {required this.numar, required this.bifat, required this.onTap});

  @override
  State<_Bifa> createState() => _BifaState();
}

class _BifaState extends State<_Bifa> {
  bool _peste = false;

  @override
  Widget build(BuildContext context) {
    final b = widget.bifat;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _peste = true),
      onExit: (_) => setState(() => _peste = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          margin: const EdgeInsets.only(bottom: 4),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: _peste ? D.hover : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: b ? D.buton : Colors.transparent,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: b ? D.buton : D.linie, width: 1.5),
                ),
                child: b ? const Icon(Icons.check, size: 13, color: Colors.white) : null,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  widget.text,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: b ? D.text : D.textSecundar,
                  ),
                ),
              ),
              if (widget.numar != null)
                Text(
                  '${widget.numar}',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: D.textSecundar,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dosarele din spatele unei cifre a raportului, ca în Statistici.
void arataDosareDinRaport(BuildContext context, String titlu, Iterable<Dosar> dosare) {
  final dupaCheie = {for (final s in BibliotecaService.instance.dosare) s.dosar.cheie: s};
  final vazute = <String>{};
  final l = [
    for (final d in dosare)
      if (vazute.add(d.cheie)) ?dupaCheie[d.cheie],
  ];
  if (l.isEmpty) return;
  arataDosareStatistica(context, titlu: '$titlu · ${l.length}', dosare: l, cuRezultat: true);
}
