import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../web/cont.dart';
import 'calendar_sync_service.dart';

/// Utilizatorul n-a dat încă acces la Google Calendar (pe site).
class FaraAccesGoogleCalendar implements Exception {
  const FaraAccesGoogleCalendar();
  @override
  String toString() => 'Conectează Google Calendar.';
}

/// Pe site: termenele merg în Google Calendar, prin API-ul Google, cu
/// accesul dat de utilizator la „Conectează Google Calendar” (lista
/// calendarelor și evenimentele lor). Ca pe telefon: alegi calendarul în
/// care merg termenele, iar dosarele din evenimentele existente se pot
/// aduce în bibliotecă.
class CalendareGoogle implements CalendareTelefon {
  static const _api = 'https://www.googleapis.com/calendar/v3';

  final http.Client _http;
  final Future<String?> Function({bool interactiv}) _token;

  CalendareGoogle({http.Client? client, Future<String?> Function({bool interactiv})? token})
    : _http = client ?? http.Client(),
      _token = token ?? ContWeb.tokenCalendar;

  /// Deschide fereastra Google pentru acces. Se cheamă direct din clic.
  Future<bool> conecteaza() async => await _token(interactiv: true) != null;

  Future<Map<String, String>> _antete() async {
    final t = await _token();
    if (t == null) throw const FaraAccesGoogleCalendar();
    return {'Authorization': 'Bearer $t', 'Content-Type': 'application/json'};
  }

  Future<Map<String, dynamic>> _cere(String metoda, String cale, {Object? corp, Map<String, String>? q}) async {
    final r = http.Request(metoda, Uri.parse('$_api$cale').replace(queryParameters: q))
      ..headers.addAll(await _antete());
    if (corp != null) r.body = jsonEncode(corp);
    final raspuns = await http.Response.fromStream(await _http.send(r));
    // 401: acces expirat; 403: accesul dat înainte nu acoperă și celelalte
    // calendare. În ambele cazuri utilizatorul se reconectează.
    if (raspuns.statusCode == 401 || raspuns.statusCode == 403) {
      throw const FaraAccesGoogleCalendar();
    }
    if (raspuns.statusCode >= 400) {
      throw Exception('Google Calendar a răspuns ${raspuns.statusCode}');
    }
    return raspuns.body.isEmpty ? {} : jsonDecode(raspuns.body) as Map<String, dynamic>;
  }

  /// Calendarele Google ale utilizatorului în care se poate scrie (ca pe
  /// telefon: le alegi pe cel în care merg termenele).
  @override
  Future<List<CalendarTelefon>> calendare() async {
    final rezultat = <CalendarTelefon>[];
    String? pagina;
    do {
      final j = await _cere('GET', '/users/me/calendarList', q: {
        'minAccessRole': 'writer',
        'maxResults': '250',
        'pageToken': ?pagina,
      });
      for (final c in (j['items'] as List? ?? const [])) {
        if (c is! Map || c['id'] is! String) continue;
        final principal = c['primary'] == true;
        rezultat.add(CalendarTelefon(
          id: c['id'] as String,
          nume: (c['summaryOverride'] ?? c['summary'] ?? c['id']) as String,
          cont: principal ? '${ContWeb.email ?? 'Google'} · principal' : (ContWeb.email ?? 'Google'),
          culoare: _culoare(c['backgroundColor']) ?? const Color(0xFF1F3A93),
        ));
      }
      pagina = j['nextPageToken'] as String?;
    } while (pagina != null);
    return rezultat;
  }

  static Color? _culoare(Object? hex) {
    if (hex is! String || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(hex)) return null;
    return Color(0xFF000000 | int.parse(hex.substring(1), radix: 16));
  }

  @override
  Future<List<EvenimentCalendar>> evenimente(String calendarId, DateTime de, DateTime pana) async {
    final rezultat = <EvenimentCalendar>[];
    String? pagina;
    do {
      final j = await _cere('GET', '/calendars/${Uri.encodeComponent(calendarId)}/events', q: {
        'timeMin': de.toUtc().toIso8601String(),
        'timeMax': pana.toUtc().toIso8601String(),
        'singleEvents': 'true',
        'maxResults': '2500',
        'pageToken': ?pagina,
      });
      for (final e in (j['items'] as List? ?? const [])) {
        final start = e['start'] as Map? ?? const {};
        final t = DateTime.tryParse((start['dateTime'] ?? start['date'] ?? '') as String);
        if (t == null) continue;
        _calendarDe[e['id'] as String] = calendarId;
        rezultat.add(EvenimentCalendar(
          id: e['id'] as String,
          titlu: (e['summary'] as String?) ?? '',
          start: t.toLocal(),
          descriere: (e['description'] as String?) ?? '',
          locatie: (e['location'] as String?) ?? '',
        ));
      }
      pagina = j['nextPageToken'] as String?;
    } while (pagina != null);
    return rezultat;
  }

  final _calendarDe = <String, String>{};

  @override
  Future<void> actualizeaza(String eventId, {String? titlu, String? descriere}) async {
    final cal = _calendarDe[eventId];
    if (cal == null) return;
    await _cere('PATCH', '/calendars/${Uri.encodeComponent(cal)}/events/${Uri.encodeComponent(eventId)}', corp: {
      'summary': ?titlu,
      'description': ?descriere,
    });
  }

  @override
  Future<String> creeaza({
    required String calendarId,
    required String titlu,
    required DateTime start,
    required DateTime sfarsit,
    required bool totaZiua,
    required String descriere,
    required String locatie,
    required Duration amintire,
  }) async {
    String zi(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    Map<String, String> moment(DateTime d) => totaZiua
        ? {'date': zi(d)}
        : {'dateTime': _local(d), 'timeZone': 'Europe/Bucharest'};
    final e = await _cere('POST', '/calendars/${Uri.encodeComponent(calendarId)}/events', corp: {
      'summary': titlu,
      'description': descriere,
      'location': locatie,
      'start': moment(start),
      'end': moment(sfarsit),
      'reminders': {
        'useDefault': false,
        'overrides': [
          {'method': 'popup', 'minutes': amintire.inMinutes},
        ],
      },
    });
    return e['id'] as String;
  }

  /// Ora de pe portal e ora României: o trimitem fără fus, cu timeZone separat.
  static String _local(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}'
      'T${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}:00';
}
