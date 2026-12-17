import 'package:flutter/material.dart';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:legal_management_app/models/dosar_model.dart';
import 'package:legal_management_app/services/biblioteca_service.dart';
import 'package:legal_management_app/services/calendar_google.dart';
import 'package:legal_management_app/services/calendar_sync_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Sedinta _s(DateTime d, String ora) =>
    Sedinta(complet: 'C1', data: d, ora: ora, solutie: '', solutieSumar: '');

Dosar _d(String numar, List<Sedinta> s) => Dosar(
      numar: numar,
      data: DateTime(2026, 1, 1),
      institutie: 'JudecatoriaSECTORUL1BUCURESTI',
      obiect: 'pretenții',
      stadiuProcesual: 'Fond',
      sectie: '',
      categorie: '',
      parti: const [],
      sedinte: s,
    );

void main() {
  final acum = DateTime(2026, 11, 11);
  final sync = CalendarSyncService.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await BibliotecaService.instance.incarca();
    sync
      ..dosareAlese = null
      ..amintire = const Duration(minutes: 30)
      ..simbol = simbolImplicit
      ..zileIstoric = 0;
  });

  group('fișier .ics', () {
    test('termen cu oră, termen fără oră, fără cele trecute', () {
      final d = _d('1234/299/2026', [
        _s(DateTime(2026, 11, 20), '09:30'),
        _s(DateTime(2026, 12, 4), ''),
        _s(DateTime(2026, 10, 1), '09:00'),
      ]);
      final ics = sync.fisierIcs([d], acum: acum);
      expect(ics, startsWith('BEGIN:VCALENDAR\r\n'));
      expect(ics, endsWith('END:VCALENDAR\r\n'));
      expect('BEGIN:VEVENT'.allMatches(ics), hasLength(2));
      expect(ics, contains('DTSTART;TZID=Europe/Bucharest:20261120T093000'));
      expect(ics, contains('DTEND;TZID=Europe/Bucharest:20261120T103000'));
      expect(ics, contains('DTSTART;VALUE=DATE:20261204'));
      expect(ics, contains('DTEND;VALUE=DATE:20261205'));
      expect(ics, contains('TRIGGER:-PT30M'));
      expect(ics, isNot(contains('20261001')));
      // Fiecare rând are cel mult 75 de octeți.
      for (final r in ics.split('\r\n')) {
        expect(utf8.encode(r).length, lessThanOrEqualTo(75));
      }
    });

    test('UID-ul e același la fiecare export, deci importul nu dublează', () {
      final d = _d('1234/299/2026', [_s(DateTime(2026, 11, 20), '09:30')]);
      String uid(String ics) => RegExp(r'UID:(\S+)').firstMatch(ics.replaceAll('\r\n ', ''))!.group(1)!;
      final a = uid(sync.fisierIcs([d], acum: acum));
      final b = uid(sync.fisierIcs([d], acum: acum.add(const Duration(days: 2))));
      expect(a, b);
      expect(a, endsWith('@portal-dosare'));
    });

    test('doar dosarele bifate', () {
      final a = _d('1234/299/2026', [_s(DateTime(2026, 11, 20), '09:30')]);
      final b = _d('55/2/2026', [_s(DateTime(2026, 11, 21), '10:00')]);
      sync.dosareAlese = {a.cheie};
      final ics = sync.fisierIcs([a, b], acum: acum);
      expect('BEGIN:VEVENT'.allMatches(ics), hasLength(1));
      expect(ics, contains('20261120T093000'));
    });

    test('textul scapă caracterele speciale', () {
      expect(textIcs('a,b;c\\d\ne'), 'a\\,b\\;c\\\\d\\ne');
    });

    test('pliere la 75 de octeți, fără a tăia diacriticele', () {
      final linie = 'DESCRIPTION:${'ăîșțâ' * 30}';
      final pliat = pliazaIcs(linie);
      final randuri = pliat.split('\r\n');
      expect(randuri.length, greaterThan(1));
      for (final r in randuri) {
        expect(utf8.encode(r).length, lessThanOrEqualTo(75));
      }
      expect(randuri.skip(1).every((r) => r.startsWith(' ')), isTrue);
      expect(randuri.first + randuri.skip(1).map((r) => r.substring(1)).join(), linie);
      expect(pliazaIcs('SCURT'), 'SCURT');
    });
  });

  group('Google Calendar pe site', () {
    test('fără acces aruncă FaraAccesGoogleCalendar', () async {
      final g = CalendareGoogle(
        client: MockClient((_) async => http.Response('', 500)),
        token: ({bool interactiv = false}) async => null,
      );
      expect(g.calendare(), throwsA(isA<FaraAccesGoogleCalendar>()));
    });

    test('listează calendarele în care se poate scrie, pe pagini', () async {
      final cereri = <http.Request>[];
      final g = CalendareGoogle(
        client: MockClient((r) async {
          cereri.add(r);
          final pagina = r.url.queryParameters['pageToken'];
          return http.Response(
            jsonEncode(pagina == null
                ? {
                    'items': [
                      {'id': 'luke@exemplu.ro', 'summary': 'Luke', 'primary': true, 'backgroundColor': '#9fe1e7'},
                    ],
                    'nextPageToken': 'p2',
                  }
                : {
                    'items': [
                      {'id': 'abc@group.calendar.google.com', 'summary': 'Termene', 'summaryOverride': 'Termene instanță'},
                    ],
                  }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
        token: ({bool interactiv = false}) async => 'tok',
      );
      final c = await g.calendare();
      expect(c.map((e) => e.id), ['luke@exemplu.ro', 'abc@group.calendar.google.com']);
      expect(c.last.nume, 'Termene instanță');
      expect(c.first.culoare, const Color(0xFF9FE1E7));
      expect(cereri.first.url.path, endsWith('/users/me/calendarList'));
      expect(cereri.first.url.queryParameters['minAccessRole'], 'writer');
      expect(cereri.first.headers['Authorization'], 'Bearer tok');
      expect(cereri, hasLength(2));
    });

    test('accesul vechi, prea îngust (403), cere reconectare', () async {
      final g = CalendareGoogle(
        client: MockClient((_) async => http.Response('', 403)),
        token: ({bool interactiv = false}) async => 'vechi',
      );
      expect(g.calendare(), throwsA(isA<FaraAccesGoogleCalendar>()));
    });

    test('un 401 (acces expirat) cere reconectare', () async {
      final g = CalendareGoogle(
        client: MockClient((_) async => http.Response('', 401)),
        token: ({bool interactiv = false}) async => 'vechi',
      );
      expect(g.calendare(), throwsA(isA<FaraAccesGoogleCalendar>()));
    });
  });
}
