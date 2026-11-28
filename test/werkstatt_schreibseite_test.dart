// =============================================================================
// werkstatt_schreibseite_test.dart – Schreibseite + Buch-Werkstatt zusammen
// =============================================================================
//
// Prüft das Zusammenspiel: Solange du an einem Eintrag schreibst, wird er
// NICHT verschickt. Verlässt du die Seite (Neue Seite, Übersicht, App in den
// Hintergrund), bekommt er seine Buch-Fassung. Beim App-Start werden ältere
// Einträge nachgeholt. Der Buch-Helfer ist ein MockClient.
// =============================================================================

import 'dart:convert';

import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'package:gedankengut/bildschirme/schreib_bildschirm.dart';
import 'package:gedankengut/daten/datenbank.dart';
import 'package:gedankengut/ki/buch_werkstatt.dart';
import 'package:gedankengut/ki/helfer_zugang.dart';
import 'package:gedankengut/main.dart';

void main() {
  late GedankengutDatenbank db;
  late DateTime jetzt;
  late List<String> gesendet;
  late BuchWerkstatt werkstatt;

  setUpAll(() async {
    await initializeDateFormatting('de_DE');
  });

  setUp(() {
    jetzt = DateTime(2026, 11, 29, 22, 0);
    db = GedankengutDatenbank(
      verbindung: DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
      uhr: () => jetzt,
    );
    gesendet = [];
    werkstatt = BuchWerkstatt(
      datenbank: db,
      uhr: () => jetzt,
      zugangsSpeicher: ZugangsSpeicherImArbeitsspeicher(
        const HelferZugang(
          adresse: 'https://beispiel.invalid',
          schluessel: 'testschluessel-testschluessel-1234567890',
        ),
      ),
      httpClient: MockClient((anfrage) async {
        final inhalt = (jsonDecode(utf8.decode(anfrage.bodyBytes)) as Map)['inhalt'] as String;
        gesendet.add(inhalt);
        return http.Response.bytes(
          utf8.encode(jsonEncode({
            'buchFassung': 'BUCH: $inhalt',
            'titel': 'Titel',
            'kapitel': 'Alltag',
            'kapitelNeu': true,
            'hinweis': '',
          })),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
  });

  tearDown(() async {
    werkstatt.dispose();
    await db.close();
  });

  Future<void> appStarten(WidgetTester tester) async {
    await tester.pumpWidget(GedankengutApp(datenbank: db, werkstatt: werkstatt));
    await tester.pumpAndSettle();
  }

  Future<void> tippen(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump(SchreibBildschirm.speicherVerzoegerung);
    await tester.pumpAndSettle();
  }

  Future<void> appBeenden(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
  }

  testWidgets('beim Schreiben wird nichts verschickt, bei „Neue Seite“ schon', (tester) async {
    await appStarten(tester);
    await tippen(tester, 'mein erster gedanke');
    expect(gesendet, isEmpty, reason: 'Eintrag ist noch in Bearbeitung');

    await tester.tap(find.byTooltip('Neue Seite'));
    await tester.pumpAndSettle();

    expect(gesendet, ['mein erster gedanke']);
    final eintrag = (await db.eintraegeOhneAktuelleBuchFassung());
    expect(eintrag, isEmpty);
    await appBeenden(tester);
  });

  testWidgets('Übersicht öffnen schickt den aktuellen Eintrag', (tester) async {
    await appStarten(tester);
    await tippen(tester, 'gedanke vor der übersicht');
    await tester.tap(find.byTooltip('Einträge'));
    await tester.pumpAndSettle();
    expect(gesendet, ['gedanke vor der übersicht']);
    await appBeenden(tester);
  });

  testWidgets('App in den Hintergrund → Eintrag wird verschickt', (tester) async {
    await appStarten(tester);
    await tippen(tester, 'kurz vor dem schlafen');
    expect(gesendet, isEmpty);

    // So meldet Android „App nicht mehr sichtbar“: erst inaktiv, dann versteckt.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.pumpAndSettle();
    expect(gesendet, ['kurz vor dem schlafen']);

    // Zurück in die App (innerhalb von 15 Minuten): Eintrag ist wieder in
    // Bearbeitung – Weiterschreiben löst keine neue Anfrage aus.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    await tippen(tester, 'kurz vor dem schlafen. und noch was');
    expect(gesendet, hasLength(1));
    await appBeenden(tester);
  });

  testWidgets('App-Start holt ältere Einträge nach, der weitergeschriebene wartet', (tester) async {
    // Ein alter Eintrag (gestern) und einer von vor 5 Minuten.
    final echteZeit = jetzt;
    jetzt = echteZeit.subtract(const Duration(days: 1));
    await db.eintragSpeichern(inhalt: 'gestern');
    jetzt = echteZeit.subtract(const Duration(minutes: 5));
    await db.eintragSpeichern(inhalt: 'gerade eben');
    jetzt = echteZeit;

    await appStarten(tester);
    // „gerade eben“ ist im 15-Minuten-Fenster und wird weitergeschrieben.
    expect(find.text('gerade eben'), findsOneWidget);
    expect(gesendet, ['gestern']);
    await appBeenden(tester);
  });
}
