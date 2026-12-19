import 'package:flutter_test/flutter_test.dart';
import 'package:legal_management_app/utils/formatare.dart';

void main() {
  test('textul de pe portal fără caractere invizibile în PDF', () {
    expect(
      textPentruPdf('Admite contestația.\r\nAnulează în parte.\r\n'),
      'Admite contestația.\nAnulează în parte.\n',
    );
    expect(textPentruPdf('a\rb\u200Bc\uFEFF \td'), 'a\nbc \td');
    expect(textPentruPdf('Șerban – „Prahova”'), 'Șerban – „Prahova”');
  });
}
