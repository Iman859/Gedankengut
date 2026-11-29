// =============================================================================
// buchseite_fassung_test.dart – Buchseite mit Buch-Fassung (4d-3)
// =============================================================================
//
// Prüft die gewählten Entwürfe: P3 (⁂ → Sternenstaub + Hinweiszeile),
// Q3 (Umschalter „ROH ⇄“ / „BUCH ⇄“ in der Fußzeile) und R1 („Wird
// geschrieben …“ mit pulsierendem Punkt, solange die Buch-Fassung fehlt).
// =============================================================================

import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'package:gedankengut/bildschirme/buch_bildschirm.dart';
import 'package:gedankengut/daten/buch_ordnung.dart';
import 'package:gedankengut/daten/datenbank.dart';
import 'package:gedankengut/design/leuchtlinien.dart';
import 'package:gedankengut/ki/buch_werkstatt.dart';
import 'package:gedankengut/ki/helfer_zugang.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('de_DE');
  });

  group('buchAbschnitte', () {
    test('teilt an Zeilen mit „⁂“ und entfernt leere Abschnitte', () {
      expect(
        buchAbschnitte('Erster Absatz.\n\nZweiter.\n\n⁂\n\nDanach.'),
        ['Erster Absatz.\n\nZweiter.', 'Danach.'],
      );
      expect(buchAbschnitte('⁂\nA\n  ⁂  \n⁂\nB\n⁂'), ['A', 'B']);
      expect(buchAbschnitte('Ohne Wechsel.'), ['Ohne Wechsel.']);
    });

    test('„⁂“ mitten in einer Zeile bleibt Text; Windows-Zeilenenden gehen auch', () {
      expect(buchAbschnitte('Sterne ⁂ im Satz'), ['Sterne ⁂ im Satz']);
      expect(buchAbschnitte('A\r\n⁂\r\nB'), ['A', 'B']);
    });
  });

  test('fusszeileKurz: „29. Nov · 22:41“', () {
    expect(fusszeileKurz(DateTime(2026, 11, 29, 22, 41)), '29. Nov · 22:41');
    expect(fusszeileKurz(DateTime(2026, 5, 3, 8, 5)), '3. Mai · 08:05');
  });

  group('BuchBildschirm mit Buch-Fassung', () {
    late GedankengutDatenbank db;
    late DateTime jetzt;
    late BuchWerkstatt werkstatt;

    setUp(() {
      jetzt = DateTime(2026, 11, 29, 22, 41);
      db = GedankengutDatenbank(
        verbindung: DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
        uhr: () => jetzt,
      );
      werkstatt = BuchWerkstatt(
        datenbank: db,
        zugangsSpeicher: ZugangsSpeicherImArbeitsspeicher(
          const HelferZugang(
            adresse: 'https://beispiel.invalid',
            schluessel: 'testschluessel-testschluessel-1234567890',
          ),
        ),
      );
    });

    tearDown(() async {
      werkstatt.dispose();
      await db.close();
    });

    /// Zeigt das Buch. Animationen sind (wie bei der Bedienungshilfe
    /// „Animationen entfernen“) aus, damit der pulsierende Punkt stillsteht.
    Future<void> buchZeigen(WidgetTester tester, {BuchWerkstatt? mitWerkstatt}) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await tester.pumpWidget(MaterialApp(
        home: BuchBildschirm(datenbank: db, werkstatt: mitWerkstatt),
      ));
      await tester.pumpAndSettle();
    }

    Future<void> ende(WidgetTester tester) => tester.pumpWidget(const SizedBox());

    /// Ein Eintrag mit fertiger Buch-Fassung (Titel, Kapitel, Hinweis).
    Future<int> mitBuchFassung(String buch, {String hinweis = ''}) async {
      final id = (await db.eintragSpeichern(inhalt: 'roher text ohne punkt'))!;
      await db.buchErgebnisUebernehmen(
        id: id,
        gesendeterInhalt: 'roher text ohne punkt',
        buchFassung: buch,
        hinweis: hinweis,
        titel: 'Ein langer Sonntag',
        kapitelName: 'Alltag',
      );
      return id;
    }

    testWidgets('P3: „⁂“ wird zum Sternenstaub, Hinweis steht unter dem Text', (tester) async {
      await mitBuchFassung(
        'Am Morgen war es still.\n\n⁂\n\nAbends wurde gelacht.',
        hinweis: 'Tastatur-Kauderwelsch weggelassen.',
      );
      await buchZeigen(tester, mitWerkstatt: werkstatt);

      expect(find.byType(SzenenOrnament), findsOneWidget);
      expect(find.text('m Morgen war es still.'), findsOneWidget); // Initiale „A“ getrennt
      expect(find.text('Abends wurde gelacht.'), findsOneWidget);
      expect(find.textContaining('⁂'), findsNothing);
      expect(find.text('Tastatur-Kauderwelsch weggelassen.'), findsOneWidget);
      expect(find.text('Ein langer Sonntag'), findsOneWidget);
      expect(find.text('WIRD GESCHRIEBEN …'), findsNothing);
      await ende(tester);
    });

    testWidgets('ohne Hinweis keine Hinweiszeile, ohne ⁂ kein Ornament', (tester) async {
      await mitBuchFassung('Nur ein Absatz.');
      await buchZeigen(tester, mitWerkstatt: werkstatt);
      expect(find.byType(SzenenOrnament), findsNothing);
      expect(find.textContaining('weggelassen'), findsNothing);
      await ende(tester);
    });

    testWidgets('Q3: „ROH ⇄“ zeigt die Rohfassung, „BUCH ⇄“ wieder die Buch-Fassung', (tester) async {
      await mitBuchFassung('Buchtext hier.', hinweis: 'Etwas weggelassen.');
      await buchZeigen(tester, mitWerkstatt: werkstatt);

      expect(find.text('29. Nov · 22:41'), findsOneWidget);
      expect(find.text('ROH ⇄'), findsOneWidget);
      await tester.tap(find.text('ROH ⇄'));
      await tester.pumpAndSettle();

      expect(find.text('roher text ohne punkt'), findsOneWidget);
      expect(find.text('uchtext hier.'), findsNothing);
      expect(find.text('Etwas weggelassen.'), findsNothing);
      expect(find.text('BUCH ⇄'), findsOneWidget);

      await tester.tap(find.text('BUCH ⇄'));
      await tester.pumpAndSettle();
      expect(find.text('uchtext hier.'), findsOneWidget);
      await ende(tester);
    });

    testWidgets('R1: ohne Buch-Fassung Rohtext + „Wird geschrieben …“, kein Umschalter', (tester) async {
      await db.eintragSpeichern(inhalt: 'Gerade erst geschrieben');
      await buchZeigen(tester, mitWerkstatt: werkstatt);

      expect(find.text('WIRD GESCHRIEBEN …'), findsOneWidget);
      expect(find.byType(PulsPunkt), findsOneWidget);
      expect(find.text('erade erst geschrieben'), findsOneWidget); // mit Initiale „G“
      expect(find.text('ROH ⇄'), findsNothing);
      // Ohne Umschalter die gewohnte Fußzeile: Datum lang · Uhrzeit.
      expect(find.text('29. November 2026'), findsOneWidget);
      expect(find.text('22:41'), findsOneWidget);
      await ende(tester);
    });

    testWidgets('veraltete Buch-Fassung: Rohtext + „Wird geschrieben …“', (tester) async {
      final id = await mitBuchFassung('Alte Buch-Fassung.');
      jetzt = jetzt.add(const Duration(minutes: 3));
      await db.eintragSpeichern(id: id, inhalt: 'weitergeschrieben');
      await buchZeigen(tester, mitWerkstatt: werkstatt);

      expect(find.text('WIRD GESCHRIEBEN …'), findsOneWidget);
      expect(find.text('eitergeschrieben'), findsOneWidget);
      expect(find.textContaining('Alte Buch-Fassung'), findsNothing);
      expect(find.text('ROH ⇄'), findsNothing);
      // Titel und Kapitel der alten Fassung bleiben stehen.
      expect(find.text('Ein langer Sonntag'), findsOneWidget);
      await ende(tester);
    });

    testWidgets('kein „Wird geschrieben …“, wenn der Buch-Helfer nicht schreiben kann', (tester) async {
      await db.eintragSpeichern(inhalt: 'Text');
      werkstatt.problem.value = 'kein_zugang';
      await buchZeigen(tester, mitWerkstatt: werkstatt);
      expect(find.text('WIRD GESCHRIEBEN …'), findsNothing);

      // Sobald das Problem behoben ist, erscheint der Status von selbst.
      werkstatt.problem.value = null;
      await tester.pumpAndSettle();
      expect(find.text('WIRD GESCHRIEBEN …'), findsOneWidget);
      await ende(tester);
    });

    testWidgets('ohne Werkstatt (kein Buch-Helfer) nie „Wird geschrieben …“', (tester) async {
      await db.eintragSpeichern(inhalt: 'Text');
      await buchZeigen(tester);
      expect(find.text('WIRD GESCHRIEBEN …'), findsNothing);
      await ende(tester);
    });

    testWidgets('PulsPunkt pulsiert, wenn Animationen erlaubt sind', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: Center(child: PulsPunkt())));
      Color farbe() => ((tester.widget<Container>(
                find.descendant(of: find.byType(PulsPunkt), matching: find.byType(Container)),
              ).decoration! as BoxDecoration).color)!;
      final vorher = farbe();
      await tester.pump(const Duration(milliseconds: 450));
      expect(farbe(), isNot(vorher));
      await tester.pumpWidget(const SizedBox());
    });
  });
}
