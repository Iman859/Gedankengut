// =============================================================================
// navigation_test.dart – Direkt zur richtigen Seite (4e-1, Entwürfe S3 + T3)
// =============================================================================
//
// Prüft: Karten der Übersicht mit Titel und Kapitelzeile, „IM BUCH ›“ öffnet
// das Buch genau auf dieser Seite, Antippen der Karte bearbeitet weiterhin,
// das Inhaltsverzeichnis (auf-/zuklappen, Sprung zur Seite) und die
// Rechenfunktionen dahinter.
// =============================================================================

import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'package:gedankengut/bildschirme/buch_bildschirm.dart';
import 'package:gedankengut/bildschirme/inhalt_bildschirm.dart';
import 'package:gedankengut/bildschirme/schreib_bildschirm.dart';
import 'package:gedankengut/daten/buch_ordnung.dart';
import 'package:gedankengut/daten/datenbank.dart';
import 'package:gedankengut/ki/buch_werkstatt.dart';
import 'package:gedankengut/ki/helfer_zugang.dart';
import 'package:gedankengut/main.dart';

/// Findet einen Seitentitel im Inhaltsverzeichnis (dort folgen ihm zwei
/// geschützte Leerzeichen als Abstand zur Punktlinie).
Finder inhaltTitel(String titel) => find.text('$titel\u00A0\u00A0');

void main() {
  late GedankengutDatenbank db;
  late DateTime jetzt;

  setUpAll(() async {
    await initializeDateFormatting('de_DE');
  });

  setUp(() {
    jetzt = DateTime(2026, 11, 20, 21, 0);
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

  /// Legt das Beispielbuch an (je ein Tag Abstand):
  ///   Kapitel eins „Uni & Alltag“: Prüfungswoche (20.), Ein langer Sonntag (23.)
  ///   Kapitel zwei „Familie“:      Gespräch mit Mama (21.)
  ///   Lose Blätter:                ohne Titel (22.)
  /// Buch-Reihenfolge: 1 Prüfungswoche, 2 Sonntag, 3 Mama, 4 lose.
  Future<Map<String, int>> beispielBuch() async {
    final uni = await db.kapitelAnlegen('Uni & Alltag');
    final familie = await db.kapitelAnlegen('Familie');
    Future<int> eintrag(String text, {String? titel, int? kapitel}) async {
      final id = (await db.eintragSpeichern(inhalt: text))!;
      if (titel != null) await db.eintragTitelSetzen(id, titel);
      if (kapitel != null) await db.eintragKapitelSetzen(id, kapitel);
      jetzt = jetzt.add(const Duration(days: 1));
      return id;
    }

    final ids = {
      'pruefung': await eintrag(
        'drei abgaben diese woche',
        titel: 'Die Prüfungswoche',
        kapitel: uni,
      ),
      'mama': await eintrag(
        'mit mama telefoniert',
        titel: 'Gespräch mit Mama',
        kapitel: familie,
      ),
      'lose': await eintrag('einfach so ein gedanke'),
      'sonntag': await eintrag(
        'kopf noch schwer',
        titel: 'Ein langer Sonntag',
        kapitel: uni,
      ),
    };
    jetzt = jetzt.add(const Duration(days: 1)); // App einen Tag später öffnen
    return ids;
  }

  group('Rechenfunktionen', () {
    Eintrag e(int id, {String? titel}) => Eintrag(
      id: id,
      inhalt: 'x',
      erstelltAm: DateTime(2026, 11, 29, 22),
      geaendertAm: DateTime(2026, 11, 29, 22),
      titel: titel,
    );
    final uni = Kapitel(id: 1, titel: 'Uni', erstelltAm: DateTime(2026));
    final seiten = [
      BuchSeite(
        eintrag: e(10, titel: 'A'),
        kapitel: uni,
        kapitelNummer: 1,
      ),
      BuchSeite(
        eintrag: e(11, titel: 'B'),
        kapitel: uni,
        kapitelNummer: 1,
      ),
      BuchSeite(eintrag: e(12)),
    ];

    test('inhaltsKapitelBilden gruppiert in Buch-Reihenfolge', () {
      final kapitel = inhaltsKapitelBilden(seiten);
      expect(kapitel.map((k) => k.name), ['Uni', 'Lose Blätter']);
      expect(kapitel.map((k) => k.nummerZeile), ['KAPITEL EINS', '']);
      expect(kapitel.first.seiten.map((s) => s.index), [0, 1]);
      expect(kapitel.last.seiten.single.index, 2);
      expect(inhaltsKapitelBilden([]), isEmpty);
    });

    test('indexVonEintrag und seitenTitel', () {
      expect(indexVonEintrag(seiten, 11), 1);
      expect(indexVonEintrag(seiten, 99), isNull);
      expect(seitenTitel(seiten[0].eintrag), 'A');
      expect(seitenTitel(seiten[2].eintrag), 'Sonntag, 29. November');
    });
  });

  Future<void> uebersichtOeffnen(
    WidgetTester tester, {
    BuchWerkstatt? werkstatt,
  }) async {
    // Testfläche in Handygröße (390 × 1600 logische Pixel), damit alle Karten
    // gebaut werden (Listen bauen nur, was sichtbar ist).
    tester.view.physicalSize = const Size(1170, 4800);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GedankengutApp(datenbank: db, werkstatt: werkstatt),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Einträge'));
    await tester.pumpAndSettle();
  }

  testWidgets('Karten zeigen Titel und Kapitel bzw. „Lose Blätter“', (
    tester,
  ) async {
    await beispielBuch();
    await uebersichtOeffnen(tester);

    expect(find.text('Ein langer Sonntag'), findsOneWidget);
    expect(find.text('UNI & ALLTAG'), findsNWidgets(2));
    expect(find.text('FAMILIE'), findsOneWidget);
    expect(find.text('LOSE BLÄTTER'), findsOneWidget);
    expect(find.text('IM BUCH'), findsNWidgets(4));
    // Ohne Werkstatt kein „entsteht“-Hinweis bei der Karte ohne Titel.
    expect(find.text('BUCH-FASSUNG ENTSTEHT …'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'mit eingerichtetem Buch-Helfer: Karte ohne Titel zeigt „BUCH-FASSUNG ENTSTEHT …“',
    (tester) async {
      await beispielBuch();
      // Ein vorgetäuschter Helfer, der gerade „beschäftigt“ ist (503): Die
      // Werkstatt macht Pause, der Eintrag bleibt ohne Buch-Fassung.
      final werkstatt = BuchWerkstatt(
        datenbank: db,
        uhr: () => jetzt,
        zugangsSpeicher: ZugangsSpeicherImArbeitsspeicher(
          const HelferZugang(
            adresse: 'https://beispiel.invalid',
            schluessel: 'testschluessel-testschluessel-1234567890',
          ),
        ),
        httpClient: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'fehler': 'beschaeftigt',
              'meldung': '',
              'wiederholen': true,
            }),
            503,
          ),
        ),
      );
      addTearDown(werkstatt.dispose);
      await uebersichtOeffnen(tester, werkstatt: werkstatt);
      expect(werkstatt.problem.value, 'beschaeftigt');
      expect(find.text('BUCH-FASSUNG ENTSTEHT …'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('ohne Zugang (kein_zugang) kein „entsteht“-Hinweis', (
    tester,
  ) async {
    await beispielBuch();
    final werkstatt = BuchWerkstatt(
      datenbank: db,
      zugangsSpeicher: ZugangsSpeicherImArbeitsspeicher(),
    );
    addTearDown(werkstatt.dispose);
    await uebersichtOeffnen(tester, werkstatt: werkstatt);
    expect(werkstatt.problem.value, 'kein_zugang');
    expect(find.text('BUCH-FASSUNG ENTSTEHT …'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('„IM BUCH ›“ öffnet das Buch genau auf dieser Seite', (
    tester,
  ) async {
    await beispielBuch();
    await uebersichtOeffnen(tester);

    // Die Karte „Gespräch mit Mama“ (Kapitel zwei) → im Buch Seite 3.
    final mamaKarte = find
        .ancestor(
          of: find.text('Gespräch mit Mama'),
          matching: find.byType(InkWell),
        )
        .first;
    await tester.tap(
      find.descendant(of: mamaKarte, matching: find.text('IM BUCH')),
    );
    await tester.pumpAndSettle();

    expect(find.byType(BuchBildschirm), findsOneWidget);
    expect(find.text('— 3 —'), findsOneWidget);
    expect(find.text('KAPITEL ZWEI · FAMILIE'), findsOneWidget);
    expect(find.text('Gespräch mit Mama'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Karte antippen bearbeitet weiterhin (Schreibseite)', (
    tester,
  ) async {
    await beispielBuch();
    await uebersichtOeffnen(tester);
    await tester.tap(find.text('Gespräch mit Mama'));
    await tester.pumpAndSettle();
    expect(find.byType(SchreibBildschirm), findsOneWidget);
    expect(
      find.widgetWithText(TextField, 'mit mama telefoniert'),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Inhaltsverzeichnis: aktuelles Kapitel offen, aufklappen, Sprung zur Seite',
    (tester) async {
      await beispielBuch();
      await uebersichtOeffnen(tester);
      await tester.tap(find.text('Als Buch lesen'));
      await tester.pumpAndSettle();
      // Neuester Eintrag = „Ein langer Sonntag“ = Seite 2 (Kapitel eins).
      expect(find.text('— 2 —'), findsOneWidget);

      await tester.tap(find.byTooltip('Inhalt'));
      await tester.pumpAndSettle();
      expect(find.byType(InhaltBildschirm), findsOneWidget);
      expect(find.text('Inhalt'), findsWidgets);
      expect(find.text('KAPITEL EINS'), findsOneWidget);
      expect(find.text('2 SEITEN'), findsOneWidget);
      // Das Lesezeichen markiert genau EINE Seite: die, auf der du gerade bist.
      expect(find.byIcon(Icons.bookmark), findsOneWidget);
      final zeileMitLesezeichen = find
          .ancestor(of: find.byIcon(Icons.bookmark), matching: find.byType(Row))
          .first;
      expect(
        find.descendant(
          of: zeileMitLesezeichen,
          matching: inhaltTitel('Ein langer Sonntag'),
        ),
        findsOneWidget,
      );
      // Kapitel eins ist offen (Seiten sichtbar), Kapitel zwei zu.
      expect(inhaltTitel('Die Prüfungswoche'), findsOneWidget);
      expect(inhaltTitel('Gespräch mit Mama'), findsNothing);

      // Kapitel zwei aufklappen …
      await tester.tap(find.text('Familie'));
      await tester.pumpAndSettle();
      expect(inhaltTitel('Gespräch mit Mama'), findsOneWidget);
      // … und wieder zuklappen.
      await tester.tap(find.text('Familie'));
      await tester.pumpAndSettle();
      expect(inhaltTitel('Gespräch mit Mama'), findsNothing);

      // Seite „Die Prüfungswoche“ antippen → Buch springt auf Seite 1.
      await tester.tap(inhaltTitel('Die Prüfungswoche'));
      await tester.pumpAndSettle();
      expect(find.byType(InhaltBildschirm), findsNothing);
      expect(find.text('— 1 —'), findsOneWidget);
      expect(find.text('Die Prüfungswoche'), findsOneWidget);

      // Danach geht auch „Bearbeiten“ auf genau diese Seite.
      await tester.tap(find.byTooltip('Bearbeiten'));
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(TextField, 'drei abgaben diese woche'),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Lose Blätter erscheinen im Inhalt ohne Kapitelnummer, Seite ohne Titel mit Datum',
    (tester) async {
      await beispielBuch();
      await uebersichtOeffnen(tester);
      await tester.tap(find.text('Als Buch lesen'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Inhalt'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Lose Blätter'));
      await tester.pumpAndSettle();
      expect(inhaltTitel('Sonntag, 22. November'), findsOneWidget);
      expect(find.text('4'), findsOneWidget); // Seitenzahl
      await tester.tap(inhaltTitel('Sonntag, 22. November'));
      await tester.pumpAndSettle();
      expect(find.text('— 4 —'), findsOneWidget);
      expect(find.text('LOSE BLÄTTER'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'lange Titel im Inhalt werden NICHT abgeschnitten, sondern brechen um',
    (tester) async {
      await beispielBuch();
      const lang =
          'Meine Sonntagsausflüge an den See und was ich dabei über mich gelernt habe';
      final id = (await db.eintragSpeichern(inhalt: 'langer eintrag'))!;
      await db.eintragTitelSetzen(id, lang);
      await uebersichtOeffnen(tester);
      await tester.tap(find.text('Als Buch lesen'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Inhalt'));
      await tester.pumpAndSettle();

      // Der neueste Eintrag (langer Titel, lose Blätter) ist aufgeklappt.
      final absatz = tester.renderObject<RenderParagraph>(inhaltTitel(lang));
      expect(absatz.didExceedMaxLines, isFalse);
      // Zum Vergleich ein kürzerer Titel: auch er ungekürzt, aber niedriger.
      // (Die Testschrift zeichnet jeden Buchstaben als breites Quadrat, daher
      // vergleichen wir nur relativ statt mit festen Zeilenhöhen.)
      await tester.tap(find.text('Uni & Alltag'));
      await tester.pumpAndSettle();
      final kurz = tester.renderObject<RenderParagraph>(
        inhaltTitel('Die Prüfungswoche'),
      );
      expect(kurz.didExceedMaxLines, isFalse);
      expect(absatz.size.height, greaterThan(kurz.size.height));
      await tester.pumpWidget(const SizedBox());
    },
  );
}
