// Tests für den Zugang (Adresse/Schlüssel prüfen) und den HelferClient.
//
// Statt eines echten Servers benutzen wir `MockClient` aus `package:http`:
// Er bekommt jede Anfrage und antwortet so, wie wir es im Test festlegen.
// So prüfen wir alle Antworten des Helfers, ohne Texte zu verschicken.

import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gedankengut/ki/helfer_client.dart';
import 'package:gedankengut/ki/helfer_zugang.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _zugang = HelferZugang(
  adresse: 'https://beispiel.invalid',
  schluessel: 'testschluessel-testschluessel-1234567890',
);

/// Eine JSON-Antwort wie vom Helfer (UTF-8, mit Zeichensatz-Angabe).
http.Response _json(Object daten, int status) => http.Response.bytes(
  utf8.encode(jsonEncode(daten)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, Object> _fehler(String code, {required bool wiederholen}) => {
  'fehler': code,
  'meldung': 'Testmeldung',
  'wiederholen': wiederholen,
};

const _gutesErgebnis = {
  'buchFassung': 'Heute war ein schöner Tag.\n\n⁂\n\nAbends müde.',
  'titel': 'Ein schöner Tag',
  'kapitel': 'Alltag',
  'kapitelNeu': true,
  'hinweis': '',
};

/// Führt [aktion] aus und gibt den geworfenen HelferFehler zurück.
Future<HelferFehler> _fehlerVon(Future<Object?> Function() aktion) async {
  try {
    await aktion();
  } on HelferFehler catch (f) {
    return f;
  }
  fail('Es wurde kein HelferFehler geworfen');
}

void main() {
  group('adresseBereinigen', () {
    test('entfernt Leerzeichen und Schrägstriche am Ende', () {
      expect(adresseBereinigen('  https://a.example.net//  '), 'https://a.example.net');
    });
    test('verlangt https', () {
      expect(() => adresseBereinigen('http://a.example.net'), throwsFormatException);
      expect(() => adresseBereinigen('a.example.net'), throwsFormatException);
    });
    test('lehnt Leeres und Unvollständiges ab', () {
      expect(() => adresseBereinigen('   '), throwsFormatException);
      expect(() => adresseBereinigen('https://'), throwsFormatException);
    });
  });

  group('schluesselBereinigen', () {
    test('entfernt mitkopierte Leerzeichen und Zeilenumbrüche', () {
      expect(schluesselBereinigen(' abcdefghij\nklmnopqrstuvwxyz0123456789-_ \n'),
          'abcdefghijklmnopqrstuvwxyz0123456789-_');
    });
    test('lehnt zu kurze oder leere Schlüssel ab', () {
      expect(() => schluesselBereinigen('kurz'), throwsFormatException);
      expect(() => schluesselBereinigen('  '), throwsFormatException);
    });
  });

  test('ZugangsSpeicherImArbeitsspeicher speichert, lädt und löscht', () async {
    final speicher = ZugangsSpeicherImArbeitsspeicher();
    expect(await speicher.laden(), isNull);
    await speicher.speichern(_zugang);
    expect((await speicher.laden())!.adresse, _zugang.adresse);
    await speicher.loeschen();
    expect(await speicher.laden(), isNull);
  });

  group('HelferClient.status', () {
    test('schickt den Schlüssel und liefert das Modell', () async {
      late http.Request gesendet;
      final client = HelferClient(
        zugang: _zugang,
        httpClient: MockClient((anfrage) async {
          gesendet = anfrage;
          return _json({'ok': true, 'modell': 'opus'}, 200);
        }),
      );
      expect(await client.status(), 'opus');
      expect(gesendet.method, 'GET');
      expect(gesendet.url.toString(), 'https://beispiel.invalid/status');
      expect(gesendet.headers['Authorization'], 'Bearer ${_zugang.schluessel}');
    });

    test('falscher Schlüssel → nicht_angemeldet, nicht wiederholen', () async {
      final client = HelferClient(
        zugang: _zugang,
        httpClient: MockClient((_) async => _json(_fehler('nicht_angemeldet', wiederholen: false), 401)),
      );
      final f = await _fehlerVon(client.status);
      expect((f.code, f.wiederholen, f.status), ('nicht_angemeldet', false, 401));
    });

    test('fremder Server antwortet 200 → server_unbekannt', () async {
      final client = HelferClient(
        zugang: _zugang,
        httpClient: MockClient((_) async => http.Response('<html>Hallo</html>', 200)),
      );
      expect((await _fehlerVon(client.status)).code, 'server_unbekannt');
    });
  });

  group('HelferClient.buchFassung', () {
    test('schickt Inhalt und Kapitel als UTF-8-JSON und liest das Ergebnis', () async {
      late http.Request gesendet;
      final client = HelferClient(
        zugang: _zugang,
        httpClient: MockClient((anfrage) async {
          gesendet = anfrage;
          return _json(_gutesErgebnis, 200);
        }),
      );
      final ergebnis = await client.buchFassung(inhalt: 'Grüße aus München', kapitel: ['Uni & Alltag']);

      expect(gesendet.method, 'POST');
      expect(gesendet.url.path, '/buchfassung');
      expect(jsonDecode(utf8.decode(gesendet.bodyBytes)),
          {'inhalt': 'Grüße aus München', 'kapitel': ['Uni & Alltag']});
      expect(ergebnis.buchFassung, contains('⁂'));
      expect(ergebnis.titel, 'Ein schöner Tag');
      expect(ergebnis.kapitel, 'Alltag');
      expect(ergebnis.kapitelNeu, isTrue);
      expect(ergebnis.hinweis, '');
    });

    test('liest Umlaute auch ohne Zeichensatz-Angabe richtig', () async {
      final client = HelferClient(
        zugang: _zugang,
        httpClient: MockClient((_) async => http.Response.bytes(utf8.encode(jsonEncode(_gutesErgebnis)), 200)),
      );
      expect((await client.buchFassung(inhalt: 'x', kapitel: [])).titel, 'Ein schöner Tag');
    });

    // Jeder Fehlercode des Helfers (siehe helfer/LIESMICH.md) kommt richtig an.
    const faelle = [
      (400, 'ungueltige_anfrage', false),
      (401, 'nicht_angemeldet', false),
      (413, 'zu_lang', false),
      (503, 'limit', true),
      (503, 'beschaeftigt', true),
      (504, 'zeitlimit', true),
      (502, 'claude_fehler', true),
      (502, 'antwort_ungueltig', true),
      (500, 'intern', true),
    ];
    for (final (status, code, wiederholen) in faelle) {
      test('Fehler $status $code', () async {
        final client = HelferClient(
          zugang: _zugang,
          httpClient: MockClient((_) async => _json(_fehler(code, wiederholen: wiederholen), status)),
        );
        final f = await _fehlerVon(() => client.buchFassung(inhalt: 'x', kapitel: []));
        expect((f.code, f.wiederholen, f.status), (code, wiederholen, status));
      });
    }

    test('502 ohne Helfer-Antwort (Dienst startet neu) → server_unbekannt, wiederholen', () async {
      final client = HelferClient(
        zugang: _zugang,
        httpClient: MockClient((_) async => http.Response('Bad Gateway', 502)),
      );
      final f = await _fehlerVon(() => client.buchFassung(inhalt: 'x', kapitel: []));
      expect((f.code, f.wiederholen), ('server_unbekannt', true));
    });

    test('keine Verbindung → netz, wiederholen', () async {
      final client = HelferClient(
        zugang: _zugang,
        httpClient: MockClient((_) async => throw http.ClientException('Failed host lookup')),
      );
      final f = await _fehlerVon(() => client.buchFassung(inhalt: 'x', kapitel: []));
      expect((f.code, f.wiederholen), ('netz', true));
    });

    test('keine Antwort innerhalb des Zeitlimits → zeitlimit', () async {
      final client = HelferClient(
        zugang: _zugang,
        zeitlimitBuchFassung: const Duration(milliseconds: 50),
        httpClient: MockClient((_) => Completer<http.Response>().future),
      );
      final f = await _fehlerVon(() => client.buchFassung(inhalt: 'x', kapitel: []));
      expect((f.code, f.wiederholen), ('zeitlimit', true));
    });

    test('Antwort mit fehlendem oder leerem Feld → antwort_ungueltig', () async {
      for (final kaputt in [
        {..._gutesErgebnis}..remove('titel'),
        {..._gutesErgebnis, 'buchFassung': '   '},
        {..._gutesErgebnis, 'kapitelNeu': 'ja'},
      ]) {
        final client = HelferClient(
          zugang: _zugang,
          httpClient: MockClient((_) async => _json(kaputt, 200)),
        );
        final f = await _fehlerVon(() => client.buchFassung(inhalt: 'x', kapitel: []));
        expect(f.code, 'antwort_ungueltig', reason: '$kaputt');
      }
    });
  });
}
