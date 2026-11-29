// =============================================================================
// gefuehl_test.dart – „Wie fühlst du dich?“ (Phase 3a, W2b + X2b + Y1)
// =============================================================================
//
// Prüft: Gefühlswörter ordnen und als Zeile schreiben, Speichern in der
// Datenbank (ohne die Buch-Fassung veralten zu lassen), den Mond in der
// Fußzeile, das Blatt mit Mondphasen und Gefühlsrad, das Vormerken auf einer
// neuen Seite sowie die Anzeige in Übersicht und Buch.
// =============================================================================

import 'package:drift/drift.dart' show DatabaseConnection, Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import 'package:gedankengut/bildschirme/gefuehl_blatt.dart';
import 'package:gedankengut/daten/datenbank.dart';
import 'package:gedankengut/daten/gefuehle.dart';
import 'package:gedankengut/main.dart';

void main() {
  late GedankengutDatenbank db;
  late DateTime jetzt;

  setUpAll(() async {
    await initializeDateFormatting('de_DE');
  });

  setUp(() {
    jetzt = DateTime(2026, 11, 29, 11, 20);
    db = GedankengutDatenbank(
      verbindung: DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
      uhr: () => jetzt,
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('Daten', () {
    test('gefuehleOrdnen: Grundgefühl, dann seine Wörter, Rad-Reihenfolge', () {
      expect(
        gefuehleOrdnen(['erleichtert', 'müde', 'Ruhig', 'Erschöpft', 'Ruhig']),
        ['Ruhig', 'erleichtert', 'Erschöpft', 'müde'],
      );
      expect(gefuehleOrdnen(['eigenes Wort', 'Froh']), ['Froh', 'eigenes Wort']);
    });

    test('gefuehlZeile', () {
      expect(gefuehlZeile(stimmung: 3, gefuehle: ['Ruhig', 'erleichtert']), 'gut · ruhig, erleichtert');
      expect(gefuehlZeile(stimmung: 0, gefuehle: []), 'sehr schwer');
      expect(gefuehlZeile(stimmung: null, gefuehle: ['Ängstlich']), 'ängstlich');
      expect(gefuehlZeile(stimmung: null, gefuehle: []), isNull);
      expect(gefuehlZeile(stimmung: 9, gefuehle: []), isNull); // ungültig → nichts
    });

    test('grundgefuehlVon und jedes Wort ist eindeutig', () {
      expect(grundgefuehlVon('erleichtert'), 'Ruhig');
      expect(grundgefuehlVon('Ruhig'), isNull);
      final alle = [for (final e in grundGefuehle.entries) ...[e.key, ...e.value]];
      expect(alle.toSet(), hasLength(alle.length));
      expect(grundGefuehle, hasLength(7));
      expect(stimmungsStufen, hasLength(5));
    });
  });

  group('Datenbank', () {
    test('Gefühl setzen ändert weder Rohtext noch geaendertAm', () async {
      final id = (await db.eintragSpeichern(inhalt: 'roh'))!;
      await db.buchFassungSpeichern(id, 'Buch.');
      final vorher = (await db.eintragLaden(id))!;
      jetzt = jetzt.add(const Duration(hours: 1));

      await db.eintragGefuehlSetzen(id, stimmung: 3, gefuehle: [' Ruhig ', '', 'erleichtert']);
      final e = (await db.eintragLaden(id))!;
      expect(e.stimmung, 3);
      expect(GedankengutDatenbank.gefuehleVon(e), ['Ruhig', 'erleichtert']);
      expect((e.inhalt, e.geaendertAm), (vorher.inhalt, vorher.geaendertAm));
      expect(GedankengutDatenbank.buchFassungVeraltet(e), isFalse);

      // Zurücksetzen: keine Stimmung, keine Gefühle → beide Felder leer.
      await db.eintragGefuehlSetzen(id, stimmung: null, gefuehle: []);
      final leer = (await db.eintragLaden(id))!;
      expect((leer.stimmung, leer.gefuehle), (null, null));
    });

    test('ungültige Stimmung wird abgelehnt, kaputtes JSON gilt als „keine“', () async {
      final id = (await db.eintragSpeichern(inhalt: 'roh'))!;
      expect(
        () => db.eintragGefuehlSetzen(id, stimmung: 5, gefuehle: []),
        throwsArgumentError,
      );
      await (db.update(db.eintraege)..where((t) => t.id.equals(id))).write(
        const EintraegeCompanion(gefuehle: Value('kein json')),
      );
      expect(GedankengutDatenbank.gefuehleVon((await db.eintragLaden(id))!), isEmpty);
    });
  });

  // ---------------------------------------------------------------------------
  // OBERFLÄCHE
  // ---------------------------------------------------------------------------

  Future<void> appStarten(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 4800);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(GedankengutApp(datenbank: db));
    await tester.pumpAndSettle();
  }

  /// Öffnet das Blatt über den Mond in der Fußzeile.
  Future<void> blattOeffnen(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Wie fühlst du dich?'));
    await tester.pumpAndSettle();
    expect(find.byType(GefuehlBlatt), findsOneWidget);
  }

  /// Ein Segment des Gefühlsrads antippen (über seinen Vorlese-Knopf, der
  /// genau in der Mitte des Segments liegt – der Fingertipp landet dabei im
  /// Rad und wird über den Winkel zugeordnet).
  Future<void> radTippen(WidgetTester tester, String gefuehl) async {
    await tester.tap(find.bySemanticsLabel(gefuehl), warnIfMissed: false);
    await tester.pumpAndSettle();
  }

  testWidgets('leere Seite: Gefühl vormerken, beim ersten Speichern mitschreiben', (
    tester,
  ) async {
    await appStarten(tester);
    await blattOeffnen(tester);
    expect(find.text('Wie fühlst du dich?'), findsOneWidget);
    // Neue Seite → das heutige Datum (echte Uhr der Schreibseite).
    final heute = DateTime.now();
    final monat = DateFormat('MMM', 'de_DE').format(heute).replaceAll('.', '');
    expect(find.text('${heute.day}. $monat'.toUpperCase()), findsOneWidget);
    for (final stufe in stimmungsStufen) {
      expect(find.text(stufe), findsOneWidget);
    }

    await tester.tap(find.text('gut'));
    await tester.pumpAndSettle();
    await radTippen(tester, 'Ruhig');
    expect(find.text('GENAUER: RUHIG'), findsOneWidget);
    await tester.tap(find.text('erleichtert'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Übernehmen'));
    await tester.pumpAndSettle();

    // Noch kein Eintrag (leere Seite) – aber der Mond zeigt die Wahl.
    expect(await db.select(db.eintraege).get(), isEmpty);
    expect(find.byTooltip('Gefühl: gut · ruhig, erleichtert'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'ein freier sonntag');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    final e = (await db.select(db.eintraege).get()).single;
    expect(e.stimmung, 3);
    expect(GedankengutDatenbank.gefuehleVon(e), ['Ruhig', 'erleichtert']);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('vorhandener Eintrag: Wahl wird sofort gespeichert, Buch-Fassung bleibt aktuell', (
    tester,
  ) async {
    final id = (await db.eintragSpeichern(inhalt: 'schon geschrieben'))!;
    await db.buchFassungSpeichern(id, 'Schon geschrieben.');
    await appStarten(tester); // weniger als 15 Min. her → weiterschreiben
    expect(find.text('schon geschrieben'), findsOneWidget);

    await blattOeffnen(tester);
    await tester.tap(find.text('schwer'));
    await radTippen(tester, 'Erschöpft');
    await tester.tap(find.text('müde'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Übernehmen'));
    await tester.pumpAndSettle();

    final e = (await db.eintragLaden(id))!;
    expect(e.stimmung, 1);
    expect(GedankengutDatenbank.gefuehleVon(e), ['Erschöpft', 'müde']);
    expect(GedankengutDatenbank.buchFassungVeraltet(e), isFalse);
    expect(find.byTooltip('Gefühl: schwer · erschöpft, müde'), findsOneWidget);

    // Erneut öffnen: der Stand ist vorausgewählt; Stufe abwählen,
    // Grundgefühl zweimal antippen = samt feinen Wörtern abwählen.
    await tester.tap(find.byTooltip('Gefühl: schwer · erschöpft, müde'));
    await tester.pumpAndSettle();
    expect(find.text('GENAUER: ERSCHÖPFT'), findsOneWidget);
    await tester.tap(find.text('schwer'));
    await radTippen(tester, 'Erschöpft');
    await tester.tap(find.text('Übernehmen'));
    await tester.pumpAndSettle();
    final leer = (await db.eintragLaden(id))!;
    expect((leer.stimmung, leer.gefuehle), (null, null));
    expect(find.byTooltip('Wie fühlst du dich?'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('abbrechen (daneben tippen) ändert nichts', (tester) async {
    final id = (await db.eintragSpeichern(inhalt: 'text'))!;
    await appStarten(tester);
    await blattOeffnen(tester);
    await tester.tap(find.text('sehr gut'));
    await radTippen(tester, 'Froh');
    await tester.tapAt(const Offset(195, 20));
    await tester.pumpAndSettle();
    expect(find.byType(GefuehlBlatt), findsNothing);
    final e = (await db.eintragLaden(id))!;
    expect((e.stimmung, e.gefuehle), (null, null));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Rad: anderes Gefühl antippen klappt es auf, mehrere bleiben gewählt', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GefuehlBlatt(datum: DateTime(2026, 11, 29), stimmung: null, gefuehle: const []),
        ),
      ),
    );
    await radTippen(tester, 'Traurig');
    await tester.tap(find.text('einsam'));
    await radTippen(tester, 'Wütend');
    expect(find.text('GENAUER: WÜTEND'), findsOneWidget);
    await radTippen(tester, 'Traurig'); // nur aufklappen, bleibt gewählt
    expect(find.text('GENAUER: TRAURIG'), findsOneWidget);
    final rad = tester.widget<GefuehlsRad>(find.byType(GefuehlsRad));
    expect(rad.gewaehlt, {'Traurig', 'einsam', 'Wütend'});
  });

  testWidgets('Übersicht und Buch zeigen die Gefühlszeile (Y1)', (tester) async {
    final id = (await db.eintragSpeichern(inhalt: 'ein freier sonntag'))!;
    await db.eintragGefuehlSetzen(id, stimmung: 3, gefuehle: ['Ruhig', 'erleichtert']);
    await db.eintragSpeichern(inhalt: 'ohne gefühl'); // zweiter Eintrag ohne
    jetzt = jetzt.add(const Duration(days: 1)); // nicht mehr weiterschreiben
    await appStarten(tester);

    await tester.tap(find.byTooltip('Einträge'));
    await tester.pumpAndSettle();
    expect(find.text('gut · ruhig, erleichtert'), findsOneWidget);
    expect(find.byType(GefuehlAnzeige), findsNWidgets(1));

    await tester.tap(find.text('Als Buch lesen'));
    await tester.pumpAndSettle();
    // Das Buch öffnet beim neuesten Eintrag (ohne Gefühl) → eine Seite zurück.
    expect(find.text('gut · ruhig, erleichtert'), findsNothing);
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('gut · ruhig, erleichtert'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
