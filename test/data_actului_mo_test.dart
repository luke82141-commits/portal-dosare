import 'package:flutter_test/flutter_test.dart';
import 'package:legal_management_app/services/monitor_oficial_service.dart';
import 'package:legal_management_app/services/sursa_legislatie_mo.dart';

void main() {
  test('data actului din antetul titlului', () {
    expect(
      dataActuluiDin(
        'ORDIN nr. 487 din 15 decembrie 2026 privind aprobarea normelor din 3 mai 2020',
      ),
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

  test('rezultatul deciziilor CCR și ÎCCJ din dispozitiv', () {
    const iccj =
        'considerente: instanța a respins ca inadmisibilă o cerere.\n'
        'ÎNALTA CURTE DE CASAȚIE ȘI JUSTIȚIE\nÎn numele legii\nDECIDE:\n'
        'Admite sesizarea formulată de Curtea de Apel Ploiești în Dosarul nr. 123/42/2026 și stabilește că:\n'
        'În interpretarea art. 5...';
    final a = rezultatDecizie(iccj)!;
    expect(a.rezultat, RezultatDecizie.admis);
    expect(
      a.dispozitiv,
      startsWith(
        'Admite sesizarea formulată de Curtea de Apel Ploiești în Dosarul nr. 123/42/2026',
      ),
    );

    expect(
      rezultatDecizie(
        '... D E C I D E:\n\t\t\t\t + \n\t\t\t  Respinge, ca inadmisibilă, sesizarea formulată de Tribunalul X.',
      )!.rezultat,
      RezultatDecizie.inadmisibil,
    );
    expect(
      rezultatDecizie(
        '... DECIDE:\nRespinge, ca devenită inadmisibilă, excepția de neconstituționalitate.',
      )!.rezultat,
      RezultatDecizie.inadmisibil,
    );
    expect(
      rezultatDecizie(
        '... DECIDE:\nRespinge, ca neîntemeiată, excepția de neconstituționalitate a art. 4.',
      )!.rezultat,
      RezultatDecizie.respins,
    );
    expect(
      rezultatDecizie(
        '... DECIDE:\n1. Admite excepția de neconstituționalitate și constată că art. 4 este neconstituțional.',
      )!.rezultat,
      RezultatDecizie.admis,
    );
    expect(rezultatDecizie('Fără dispozitiv aici.'), isNull);
    expect(emitentCuDispozitiv('Curtea Constituțională'), isTrue);
    expect(emitentCuDispozitiv('Înalta Curte de Casație și Justiție'), isTrue);
    expect(emitentCuDispozitiv('Guvernul României'), isFalse);
  });
}
