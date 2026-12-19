import 'package:flutter/material.dart';

import '../services/biblioteca_service.dart';

/// „1234/299/2026 · Exemplu SRL (Reclamant), Popescu Ion (Pârât)”: dosarele
/// urmărite care se potrivesc cu ce s-a scris (număr sau nume de parte).
List<({String numar, String parti})> sugestiiDosar(
  String text,
  List<({String numar, String parti})> toate, {
  int maxim = 30,
}) {
  final q = text.trim().toLowerCase();
  if (q.isEmpty) return toate.take(maxim).toList();
  final peNumar = [
    for (final d in toate)
      if (d.numar.toLowerCase().startsWith(q)) d,
  ];
  final inNumar = [
    for (final d in toate)
      if (!d.numar.toLowerCase().startsWith(q) &&
          d.numar.toLowerCase().contains(q))
        d,
  ];
  final inParti = [
    for (final d in toate)
      if (!d.numar.toLowerCase().contains(q) &&
          d.parti.toLowerCase().contains(q))
        d,
  ];
  return [...peNumar, ...inNumar, ...inParti].take(maxim).toList();
}

/// Câmpul „Dosarul (opțional)”: se scrie numărul (sau numele unei părți) și
/// apar dosarele urmărite potrivite; se poate lăsa și un număr care nu e în
/// listă. Gol = fără dosar.
class CampDosar extends StatefulWidget {
  final String valoare;
  final ValueChanged<String> onChanged;
  final InputDecoration decoratie;

  const CampDosar({
    super.key,
    required this.valoare,
    required this.onChanged,
    this.decoratie = const InputDecoration(labelText: 'Dosarul (opțional)'),
  });

  @override
  State<CampDosar> createState() => _CampDosarState();
}

class _CampDosarState extends State<CampDosar> {
  late final _ctrl = TextEditingController(text: widget.valoare);
  final _focus = FocusNode();

  List<({String numar, String parti})> get _toate {
    final vazute = <String>{};
    return [
      for (final s in BibliotecaService.instance.dosare)
        if (vazute.add(s.dosar.numar))
          (numar: s.dosar.numar, parti: s.dosar.partiPeScurt()),
    ]..sort((a, b) => a.numar.compareTo(b.numar));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      RawAutocomplete<({String numar, String parti})>(
        textEditingController: _ctrl,
        focusNode: _focus,
        displayStringForOption: (o) => o.numar,
        optionsBuilder: (v) => sugestiiDosar(v.text, _toate),
        onSelected: (o) => widget.onChanged(o.numar),
        fieldViewBuilder: (context, ctrl, focus, onSubmit) => TextField(
          controller: ctrl,
          focusNode: focus,
          onChanged: (t) => widget.onChanged(t.trim()),
          onSubmitted: (_) => onSubmit(),
          decoration: widget.decoratie.copyWith(
            hintText: 'Scrie numărul sau numele unei părți',
            suffixIcon: ctrl.text.isEmpty
                ? const Icon(Icons.search, size: 18)
                : IconButton(
                    tooltip: 'Fără dosar',
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () {
                      ctrl.clear();
                      widget.onChanged('');
                      setState(() {});
                    },
                  ),
          ),
        ),
        optionsViewBuilder: (context, onSelected, options) => Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 6,
            borderRadius: BorderRadius.circular(10),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 300, maxWidth: 520),
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 4),
                shrinkWrap: true,
                itemCount: options.length,
                itemBuilder: (context, i) {
                  final o = options.elementAt(i);
                  return ListTile(
                    dense: true,
                    title: Text(
                      o.numar,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: o.parti.isEmpty
                        ? null
                        : Text(
                            o.parti,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                    onTap: () => onSelected(o),
                  );
                },
              ),
            ),
          ),
        ),
      );
}
