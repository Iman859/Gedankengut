// =============================================================================
// helfer_bildschirm_test.dart – Tests für den Bildschirm „Buch-Helfer“
// =============================================================================
//
// Prüft: Zahnrad in der Übersicht, Laden eines gespeicherten Zugangs,
// Eingabeprüfung, Speichern und das Testergebnis (verbunden / Problem).
// Der Server wird von einem MockClient vorgetäuscht – nichts geht ins Internet.
// =============================================================================

import 'dart:convert';

import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'package:gedankengut/bildschirme/helfer_bildschirm.dart';
import 'package:gedankengut/daten/datenbank.dart';
import 'package:gedankengut/ki/buch_werkstatt.dart';
import 'package:gedankengut/ki/helfer_client.dart';
import 'package:gedankengut/ki/helfer_zugang.dart';
import 'package:gedankengut/main.dart';

const _schluessel = 'testschluessel-testschluessel-1234567890';

/// Ein vorgetäuschter Helfer: antwortet auf /status mit [status] und merkt
/// sich die Anfragen in [anfragen].
MockClient _server(int status, List<http.Request> anfragen) => MockClient((anfrage) async {
  anfragen.add(anfrage);
  final rumpf = status == 200
      ? {'ok': true, 'modell': 'opus'}
      : {'fehler': 'nicht_angemeldet', 'meldung': 'x', 'wiederholen': false};
  return http.Response(jsonEncode(rumpf), status, headers: {'content-type': 'application/json; charset=utf-8'});
});

void main() {
  setUpAll(() async {
    await initializeDateFormatting('de_DE');
  });

  /// Zeigt den Buch-Helfer-Bildschirm mit [speicher] und vorgetäuschtem [client].
  Future<void> zeigen(WidgetTester tester, ZugangsSpeicher speicher, http.Client client) async {
    await tester.pumpWidget(
      MaterialApp(home: HelferBildschirm(speicher: speicher, httpClient: client)),
    );
    await tester.pumpAndSettle();
  }

  Finder feld(int nummer) => find.byType(TextField).at(nummer);

  testWidgets('Zahnrad in der Übersicht öffnet den Buch-Helfer', (tester) async {
    final db = GedankengutDatenbank(
      verbindung: DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
    );
    final werkstatt = BuchWerkstatt(datenbank: db, zugangsSpeicher: ZugangsSpeicherImArbeitsspeicher());
    await tester.pumpWidget(GedankengutApp(datenbank: db, werkstatt: werkstatt));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Einträge'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Buch-Helfer'));
    await tester.pumpAndSettle();
    expect(find.text('Buch-Helfer'), findsOneWidget);
    expect(find.text('Speichern & testen'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await db.close();
  });

  testWidgets('ohne Werkstatt gibt es kein Zahnrad', (tester) async {
    final db = GedankengutDatenbank(
      verbindung: DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
    );
    await tester.pumpWidget(GedankengutApp(datenbank: db));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Einträge'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Buch-Helfer'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await db.close();
  });

  testWidgets('zeigt einen gespeicherten Zugang an, Schlüssel verdeckt', (tester) async {
    final speicher = ZugangsSpeicherImArbeitsspeicher(
      const HelferZugang(adresse: 'https://beispiel.invalid', schluessel: _schluessel),
    );
    await zeigen(tester, speicher, _server(200, []));
    expect(find.text('https://beispiel.invalid'), findsOneWidget);
    expect(tester.widget<TextField>(feld(1)).obscureText, isTrue);

    // Auge antippen → Schlüssel sichtbar.
    await tester.tap(find.byTooltip('Schlüssel zeigen'));
    await tester.pump();
    expect(tester.widget<TextField>(feld(1)).obscureText, isFalse);
  });

  testWidgets('beim Öffnen mit gespeichertem Zugang wird automatisch geprüft', (tester) async {
    final speicher = ZugangsSpeicherImArbeitsspeicher(
      const HelferZugang(adresse: 'https://beispiel.invalid', schluessel: _schluessel),
    );
    final anfragen = <http.Request>[];
    await zeigen(tester, speicher, _server(200, anfragen));
    expect(anfragen, hasLength(1));
    expect(find.text('VERBUNDEN · MODELL OPUS'), findsOneWidget);
  });

  testWidgets('ohne gespeicherten Zugang wird beim Öffnen nichts geprüft', (tester) async {
    final anfragen = <http.Request>[];
    await zeigen(tester, ZugangsSpeicherImArbeitsspeicher(), _server(200, anfragen));
    expect(anfragen, isEmpty);
  });

  testWidgets('nach dem Speichern wird beiGespeichert aufgerufen', (tester) async {
    var aufgerufen = 0;
    await tester.pumpWidget(MaterialApp(
      home: HelferBildschirm(
        speicher: ZugangsSpeicherImArbeitsspeicher(),
        httpClient: _server(200, []),
        beiGespeichert: () => aufgerufen++,
      ),
    ));
    await tester.enterText(find.byType(TextField).at(0), 'https://beispiel.invalid');
    await tester.enterText(find.byType(TextField).at(1), _schluessel);
    await tester.tap(find.text('Speichern & testen'));
    await tester.pumpAndSettle();
    expect(aufgerufen, 1);
  });

  testWidgets('http-Adresse wird abgelehnt und nichts gespeichert', (tester) async {
    final speicher = ZugangsSpeicherImArbeitsspeicher();
    final anfragen = <http.Request>[];
    await zeigen(tester, speicher, _server(200, anfragen));

    await tester.enterText(feld(0), 'http://beispiel.invalid');
    await tester.enterText(feld(1), _schluessel);
    await tester.tap(find.text('Speichern & testen'));
    await tester.pumpAndSettle();

    expect(find.text('Die Adresse muss mit https:// beginnen.'), findsOneWidget);
    expect(await speicher.laden(), isNull);
    expect(anfragen, isEmpty);
  });

  testWidgets('richtiger Zugang: bereinigt speichern und „verbunden“ zeigen', (tester) async {
    final speicher = ZugangsSpeicherImArbeitsspeicher();
    final anfragen = <http.Request>[];
    await zeigen(tester, speicher, _server(200, anfragen));

    await tester.enterText(feld(0), '  https://beispiel.invalid/ ');
    await tester.enterText(feld(1), ' $_schluessel\n');
    await tester.tap(find.text('Speichern & testen'));
    await tester.pumpAndSettle();

    final gespeichert = (await speicher.laden())!;
    expect(gespeichert.adresse, 'https://beispiel.invalid');
    expect(gespeichert.schluessel, _schluessel);
    expect(anfragen.single.url.toString(), 'https://beispiel.invalid/status');
    expect(anfragen.single.headers['Authorization'], 'Bearer $_schluessel');
    expect(find.text('VERBUNDEN · MODELL OPUS'), findsOneWidget);
  });

  testWidgets('falscher Schlüssel: gespeichert, aber verständliche Meldung', (tester) async {
    final speicher = ZugangsSpeicherImArbeitsspeicher();
    await zeigen(tester, speicher, _server(401, []));

    await tester.enterText(feld(0), 'https://beispiel.invalid');
    await tester.enterText(feld(1), _schluessel);
    await tester.tap(find.text('Speichern & testen'));
    await tester.pumpAndSettle();

    expect(await speicher.laden(), isNotNull);
    expect(find.textContaining('Der Schlüssel stimmt nicht'), findsOneWidget);
  });

  test('fehlerMeldung hat für jeden Fall einen Satz', () {
    for (final code in ['nicht_angemeldet', 'netz', 'zeitlimit', 'server_unbekannt', 'limit', 'intern']) {
      expect(fehlerMeldung(HelferFehler(code, '', wiederholen: true)), isNotEmpty);
    }
  });
}
