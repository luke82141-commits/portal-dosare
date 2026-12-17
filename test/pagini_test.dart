import 'package:flutter_test/flutter_test.dart';
import 'package:legal_management_app/desktop/urmarite_desktop.dart';

void main() {
  test('numerele paginilor, cu „…” pentru goluri', () {
    expect(numerePagini(0, 5), [0, 1, 2, 3, 4]);
    expect(numerePagini(0, 8), [0, 1, 2, 3, 4, null, 7]);
    expect(numerePagini(4, 10), [0, null, 3, 4, 5, null, 9]);
    expect(numerePagini(9, 10), [0, null, 5, 6, 7, 8, 9]);
  });
}
