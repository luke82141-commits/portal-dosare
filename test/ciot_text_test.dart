import 'package:flutter_test/flutter_test.dart';
import 'package:legal_management_app/services/act_structura.dart';

void main() {
  test('textul care e doar antetul actului comun', () {
    final c = ciotDinText('  ORDIN nr. 1.517 din 3 noiembrie 2026\n')!;
    expect(c.tip, 'ORDIN');
    expect(c.numar, '1517');
    expect(c.an, 2026);
    expect(ciotDinText('ORDIN nr. 184 din 8 decembrie 2026 pentru aprobarea anexelor'), isNull);
    expect(ciotDinText('Articolul 1 Se aprobă anexele.'), isNull);
  });
}
