import 'package:flutter_test/flutter_test.dart';
import 'package:legal_management_app/desktop/calculator_desktop.dart';
import 'package:legal_management_app/services/termene_procedurale_service.dart';

void main() {
  test('numele scurte și data lungă', () {
    expect(numeScurtAct('Apel (civil)'), 'Apel civil');
    expect(numeScurtAct('Întâmpinare'), 'Întâmpinare');
    expect(dataLunga(DateTime(2027, 1, 8)), 'Vineri, 8 ianuarie 2027');
  });

  test('zilele din calendar: start, numărate, împlinire mutată, ultima zi', () {
    final start = DateTime(2026, 12, 7);
    final c = calculeazaTermen(start, 30, UnitateTermen.zile);
    // 7 ianuarie e Sfântul Ioan: termenul trece pe 8 ianuarie.
    expect(c.implinire, DateTime(2027, 1, 7));
    expect(c.ultimaZi, DateTime(2027, 1, 8));
    expect(felZi(DateTime(2026, 12, 7), start, c), FelZi.start);
    expect(felZi(DateTime(2026, 12, 8), start, c), FelZi.numarata);
    expect(felZi(DateTime(2027, 1, 6), start, c), FelZi.numarata);
    expect(felZi(DateTime(2027, 1, 7), start, c), FelZi.implinireMutata);
    expect(felZi(DateTime(2027, 1, 8), start, c), FelZi.ultima);
    expect(felZi(DateTime(2027, 1, 9), start, c), FelZi.normala);
    expect(felZi(DateTime(2026, 12, 6), start, c), FelZi.normala);
    expect(felZi(DateTime(2026, 12, 6), null, null), FelZi.normala);
  });
}
