import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../web/cont.dart';
import 'calendar_sync_service.dart';

/// Utilizatorul n-a dat încă acces la Google Calendar (pe site).
class FaraAccesGoogleCalendar implements Exception {
  const FaraAccesGoogleCalendar();
  @override
  String toString() => 'Conectează Google Calendar.';
}

/// Pe site: termenele merg în Google Calendar, prin API-ul Google, cu
/// accesul dat de utilizator la „Conectează Google Calendar”. Site-ul are voie
/// doar la calendarele create de el (calendar.app.created), deci creează un
/// calendar separat „Termene · Portal Dosare” și nu vede restul.
class CalendareGoogle implements CalendareTelefon {
  static const _api = 'https://www.googleapis.com/calendar/v3';
  static const _cheie = 'google_calendar_id_v1';
  static const numeCalendar = 'Termene · Portal Dosare';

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
    if (raspuns.statusCode == 401) throw const FaraAccesGoogleCalendar();
    if (raspuns.statusCode >= 400) {
      throw Exception('Google Calendar a răspuns ${raspuns.statusCode}');
    }
    return raspuns.body.isEmpty ? {} : jsonDecode(raspuns.body) as Map<String, dynamic>;
  }

  /// Calendarul site-ului: cel creat înainte (id-ul ține pe cont) sau unul nou.
  @override
  Future<List<CalendarTelefon>> calendare() async {
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString(_cheie);
    Map<String, dynamic>? c;
    if (id != null) {
      try {
        c = await _cere('GET', '/calendars/${Uri.encodeComponent(id)}');
      } on FaraAccesGoogleCalendar {
        rethrow;
      } catch (_) {
        c = null; // șters de utilizator: facem altul
      }
    }
    if (c == null) {
      c = await _cere('POST', '/calendars', corp: {
        'summary': numeCalendar,
        'description': 'Termenele dosarelor urmărite în Portal Dosare.',
        'timeZone': 'Europe/Bucharest',
      });
      id = c['id'] as String;
      await prefs.setString(_cheie, id);
    }
    return [
      CalendarTelefon(
        id: id!,
        nume: (c['summary'] as String?) ?? numeCalendar,
        cont: ContWeb.email ?? 'Google',
        culoare: const Color(0xFF1F3A93),
      ),
    ];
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
