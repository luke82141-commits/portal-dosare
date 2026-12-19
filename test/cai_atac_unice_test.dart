import 'package:flutter_test/flutter_test.dart';
import 'package:legal_management_app/models/dosar_model.dart';
import 'package:legal_management_app/services/raport_service.dart';

void main() {
  test('aceeași parte scrisă diferit', () {
    expect(
      aceeasiParte(
        'INSPECTORATUL PENTRU SITUATII DE URGENŢĂ ,, ŞERBAN CANTACUZINO" AL JUDEŢULUI PRAHOVA,',
        'INSPECTORATUL PENTRU SITUATII DE URGENŢĂ AL JUDEŢULUI PRAHOVA,',
      ),
      isTrue,
    );
    expect(aceeasiParte('POPESCU ION', 'EXEMPLU CONSTRUCT SRL'), isFalse);
  });

  test('apelul apare o dată, apelul altei părți rămâne', () {
    final zi = DateTime(2026, 12, 7);
    const isu1 = 'INSPECTORATUL PENTRU SITUATII DE URGENŢĂ ,, ŞERBAN CANTACUZINO" AL JUDEŢULUI PRAHOVA,';
    const isu2 = 'INSPECTORATUL PENTRU SITUATII DE URGENŢĂ AL JUDEŢULUI PRAHOVA,';
    final randuri = [
      ('Curtea de Apel Ploiesti', CaleAtac(dataDeclarare: zi, parteDeclaratoare: isu1, tip: 'Apel')),
      ('Tribunalul Prahova', CaleAtac(dataDeclarare: zi, parteDeclaratoare: isu2, tip: 'Apel')),
      ('Tribunalul Prahova', CaleAtac(dataDeclarare: zi, parteDeclaratoare: 'POPESCU ION', tip: 'Apel')),
    ];
    final r = caiAtacUnice(
      randuri,
      (x) => Dosar(
        numar: '1234/299/2026',
        data: null,
        institutie: x.$1,
        obiect: '',
        stadiuProcesual: '',
        sectie: '',
        categorie: '',
        parti: const [],
        sedinte: const [],
      ),
      (x) => x.$2,
    );
    expect(r.length, 2);
    expect(r.first.$1, 'Tribunalul Prahova');
    expect(r.last.$2.parteDeclaratoare, 'POPESCU ION');
  });
}
