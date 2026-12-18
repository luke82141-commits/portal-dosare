import 'package:flutter_test/flutter_test.dart';
import 'package:legal_management_app/desktop/monitor_oficial_desktop.dart';
import 'package:legal_management_app/screens/monitor_oficial_screen.dart' show actNormativDin;
import 'package:legal_management_app/services/forma_consolidata.dart' show idDinLink;
import 'package:legal_management_app/services/monitor_oficial_service.dart';

ActPublicat _act(String tip, {String emitent = '', String link = ''}) => ActPublicat(
  tip: tip,
  numar: '312',
  titlu: 'privind modificarea Codului de procedură civilă',
  emitent: emitent,
  monitor: '1028',
  dataPublicarii: DateTime(2026, 12, 16),
  link: link,
);

void main() {
  test('felul actului după tip, cu sau fără diacritice', () {
    expect(felAct('LEGE'), FelAct.legi);
    expect(felAct('ORDONANȚĂ DE URGENȚĂ'), FelAct.ordonante);
    expect(felAct('HOTĂRÂRE'), FelAct.hotarari);
    expect(felAct('ORDIN'), FelAct.ordine);
    expect(felAct('DECRET'), FelAct.decrete);
    expect(felAct('DECIZIE'), FelAct.decizii);
    expect(felAct('RECTIFICARE'), FelAct.altele);
  });

  test('abrevierea din pătrățel', () {
    expect(abreviereAct(_act('ORDONANȚĂ DE URGENȚĂ')), 'OUG');
    expect(abreviereAct(_act('HOTĂRÂRE', emitent: 'Guvernul României')), 'HG');
    expect(abreviereAct(_act('HOTĂRÂRE', emitent: 'Camera Deputaților')), 'H');
    expect(abreviereAct(_act('NORMĂ METODOLOGICĂ')), 'NM');
  });

  test('lista numerelor de Monitor', () {
    expect(listaNumere(['1028']), '1028');
    expect(listaNumere(['1028', '1029', '1030']), '1028, 1029 și 1030');
  });

  test('actul se deschide în cititorul din Legislație, după id', () {
    final a = actNormativDin(
      _act(
        'LEGE',
        emitent: 'Parlamentul României',
        link: 'https://legislatie.just.ro/Public/DetaliiDocument/312345',
      ),
    );
    expect(idDinLink(a.linkHtml), '312345');
    expect(a.titlu, startsWith('Lege nr. 312 privind'));
    expect(a.publicatie, 'MONITORUL OFICIAL nr. 1028 din 16 decembrie 2026');
    expect(a.text, isEmpty);
  });
}
