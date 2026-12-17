import 'package:flutter_test/flutter_test.dart';
import 'package:legal_management_app/models/dosar_model.dart';
import 'package:legal_management_app/services/client_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _isu = Parte(nume: 'INSPECTORATUL PENTRU SITUAȚII DE URGENȚĂ', calitate: 'Intimat');
const _isuAltfel = Parte(nume: 'Inspectoratul  pentru situații de urgență ', calitate: 'Pârât');

Dosar _d(String numar, List<Parte> parti) => Dosar(
  numar: numar,
  data: null,
  institutie: 'J',
  obiect: '',
  stadiuProcesual: 'Fond',
  sectie: '',
  categorie: '',
  parti: parti,
  sedinte: const [],
);

void main() {
  final a = _d('1/299/2026', [_isu, const Parte(nume: 'POPESCU ION', calitate: 'Petent')]);
  final b = _d('2/299/2026', [const Parte(nume: 'IONESCU MARIA', calitate: 'Petent'), _isuAltfel]);
  final c = _d('3/299/2026', [const Parte(nume: 'ALTA SRL', calitate: 'Reclamant')]);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ClientService.instance.incarca();
  });

  test('doar în acest dosar', () async {
    final s = ClientService.instance;
    expect(s.alteDosareCu(_isu, a, [a, b, c]).map((d) => d.numar), ['2/299/2026']);
    await s.comuta(a, _isu);
    expect(s.esteClient(a, _isu), isTrue);
    expect(s.areParteaMea(b), isFalse);
  });

  test('în toate: și în celelalte dosare și în cele noi; scoaterea doar dintr-unul', () async {
    final s = ClientService.instance;
    await s.comuta(a, _isu, peste: true);
    expect(s.parteaClientului(b)?.calitate, 'Pârât');
    expect(s.areParteaMea(c), isFalse);
    // Un dosar urmărit mai târziu, în care apare aceeași parte.
    final nou = _d('9/299/2027', [_isu]);
    expect(s.areParteaMea(nou), isTrue);

    // Se păstrează după repornire.
    await s.incarca();
    expect(s.esteClient(b, _isuAltfel), isTrue);

    // Scoasă doar din b: rămâne în a și în cele noi.
    await s.comuta(b, _isuAltfel);
    expect(s.areParteaMea(b), isFalse);
    expect(s.areParteaMea(a), isTrue);
    expect(s.areParteaMea(nou), isTrue);

    // Altă parte aleasă explicit în dosarul nou are prioritate.
    final cuDoua = _d('10/299/2027', [_isu, const Parte(nume: 'X SRL', calitate: 'Petent')]);
    await s.comuta(cuDoua, cuDoua.parti[1]);
    expect(s.parteaClientului(cuDoua)?.nume, 'X SRL');

    // Scoasă din toate.
    await s.comuta(a, _isu, peste: true);
    expect(s.areParteaMea(a), isFalse);
    expect(s.areParteaMea(nou), isFalse);
    expect(s.parteaClientului(cuDoua)?.nume, 'X SRL');
  });

  test('același nume scris diferit de portaluri', () async {
    final s = ClientService.instance;
    const p1 = Parte(
      nume: 'INSPECTORATUL PENTRU SITUAŢII DE URGENŢĂ ŞERBAN CANTACUZINO',
      calitate: 'Intimat',
    );
    const p2 = Parte(
      nume: 'INSPECTORATUL PENTRU SITUAȚII DE URGENȚĂ ,,ȘERBAN CANTACUZINO"',
      calitate: 'Pârât',
    );
    final x = _d('5/299/2026', [p1]), y = _d('6/299/2026', [p2]);
    expect(s.alteDosareCu(p1, x, [x, y]), hasLength(1));
    await s.comuta(x, p1, peste: true);
    expect(s.esteClient(y, p2), isTrue);
  });
}
