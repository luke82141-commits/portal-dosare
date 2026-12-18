import 'package:flutter_test/flutter_test.dart';
import 'package:legal_management_app/cont/cont_mobil.dart';

void main() {
  test('O valoare mare se împarte în bucăți și se lipește la loc', () {
    final mare = 'ăîșțâ{"dosar":1}' * 50000; // ~800.000 de caractere
    final docs = ContMobil.documente('biblioteca_dosare_v1', mare, const []);
    expect(docs.containsKey('biblioteca_dosare_v1'), isFalse);
    expect(docs.length, (mare.length / ContMobil.marimeBucata).ceil());
    for (final v in docs.values) {
      expect(v!.length, lessThanOrEqualTo(ContMobil.marimeBucata));
    }
    final brut = {
      'biblioteca_dosare_v1': 'vechi',
      'tema_v1': '"noapte"',
      for (final e in docs.entries) e.key: e.value!,
    };
    final cont = ContMobil.asambleaza(brut);
    expect(cont['biblioteca_dosare_v1'], mare);
    expect(cont['tema_v1'], '"noapte"');
    expect(cont.keys.where((k) => k.contains(ContMobil.marcajBucata)), isEmpty);
  });

  test('Bucățile vechi se șterg; o valoare mică revine într-un singur document', () {
    final mare = 'x' * (ContMobil.marimeBucata * 2 + 1);
    final vechi = ContMobil.documente('k', mare, const []).keys.toList();
    expect(vechi, hasLength(3));
    final mic = ContMobil.documente('k', '"mic"', vechi);
    expect(mic['k'], '"mic"');
    for (final b in vechi) {
      expect(mic.containsKey(b) && mic[b] == null, isTrue);
    }
    final altfel = ContMobil.documente('k', 'y' * (ContMobil.marimeBucata + 5), vechi);
    expect(altfel.values.whereType<String>(), hasLength(2));
    expect(altfel.entries.where((e) => e.value == null).map((e) => e.key), containsAll(vechi));
  });

  test('Bucăți incomplete: rămâne documentul vechi', () {
    final cont = ContMobil.asambleaza({
      'k': 'vechi',
      'k${ContMobil.marcajBucata}3~0': 'a',
      'k${ContMobil.marcajBucata}3~2': 'c',
    });
    expect(cont['k'], 'vechi');
  });
}
