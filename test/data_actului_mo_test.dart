import 'package:flutter_test/flutter_test.dart';
import 'package:legal_management_app/services/monitor_oficial_service.dart';
import 'package:legal_management_app/services/sursa_legislatie_mo.dart';

void main() {
  test('data actului din antetul titlului', () {
    expect(
      dataActuluiDin('ORDIN nr. 487 din 15 decembrie 2026 privind aprobarea normelor din 3 mai 2020'),
      DateTime(2026, 12, 15),
    );
    expect(dataActuluiDin('privind aprobarea normelor'), isNull);
  });

  test('denumirea cu data și păstrarea ei în JSON', () {
    final a = ActPublicat(
      tip: 'ORDIN',
      numar: '487',
      titlu: 'privind ceva',
      emitent: 'Ministerul Justiției',
      monitor: '1031',
      dataPublicarii: DateTime(2026, 12, 17),
      dataActului: DateTime(2026, 12, 15),
    );
    expect(a.denumireCuData, endsWith('nr. 487 din 15.12.2026'));
    expect(ActPublicat.fromJson(a.toJson()).dataActului, DateTime(2026, 12, 15));
  });
}
