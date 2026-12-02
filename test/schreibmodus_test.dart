// =============================================================================
// schreibmodus_test.dart – Schreiben mit Leitfragen (Phase 3b, Z1 + AA2 + AB1 + AC2)
// =============================================================================
//
// Prüft: Rohtext ↔ Fragen/Antworten (hin und zurück), freie Texte bleiben
// frei, Wortzahl ohne Fragen, das Auswahlblatt, Frage für Frage mit
// „Überspringen“/„Nächste Frage“, Leuchtregler, Körper-Chips, Gefühlsrad und
// das Wiederöffnen eines Eintrags im Modus.
// =============================================================================

import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'package:gedankengut/bildschirme/buch_bildschirm.dart';
import 'package:gedankengut/bildschirme/modus_schreibfeld.dart' show ModusRohText;
import 'package:gedankengut/daten/datenbank.dart';
import 'package:gedankengut/daten/schreibmodi.dart';
import 'package:gedankengut/main.dart';

void main() {
  group('Rohtext', () {
    test('Gedanken-Check: hin und zurück, mit Übersprungenem, Stärke und Zeilenumbruch', () {
      final stand = ModusStand(gedankenCheck, const [
        Antwort(text: 'referat morgen.\n\nverhaspelt'),
        Antwort(), // übersprungen
        Antwort(text: 'nervös', staerke: 70),
        Antwort(text: 'dafür: …'),
      ]);
      final text = modusText(stand);
      expect(
        text,
        '✦ Was ist passiert?\nreferat morgen.\n\nverhaspelt\n\n'
        '✦ Was ging dir durch den Kopf?\n\n'
        '✦ Was fühlst du dabei?\nnervös\nStärke: 70 von 100\n\n'
        '✦ Was spricht dafür, was dagegen?\ndafür: …',
      );
      final zurueck = modusLesen(text)!;
      expect(zurueck.modus, gedankenCheck);
      expect(zurueck.antworten, stand.antworten);
      expect(zurueck.aktuell, 3);
      expect(modusText(zurueck), text);
    });

    test('Gefühle sortieren: Gefühle und Körper als eigene Zeilen', () {
      final stand = ModusStand(gefuehleSortieren, const [
        Antwort(text: 'lea hat abgesagt'),
        Antwort(text: 'wie ein kloß', koerper: ['Hals', 'Schultern']),
      ]);
      final text = modusText(stand, gefuehle: ['Traurig', 'enttäuscht']);
      expect(
        text,
        '✦ Was fühlst du?\nGefühle: traurig, enttäuscht\nlea hat abgesagt\n\n'
        '✦ Wo spürst du es im Körper?\nIm Körper: Hals, Schultern\nwie ein kloß',
      );
      expect(modusLesen(text)!.antworten, stand.antworten);
    });

    test('ohne Inhalt → leerer Text (es entsteht kein Eintrag)', () {
      expect(modusText(ModusStand.start(gedankenCheck)), '');
      expect(modusText(ModusStand(gedankenCheck, const [Antwort(), Antwort()])), '');
      // Nur Gefühle aus dem Rad zählen nicht als Inhalt (die stehen in der DB).
      expect(modusText(ModusStand.start(gefuehleSortieren), gefuehle: ['Froh']), '');
    });

    test('freier Text bleibt frei; eigene ✦-Zeilen bleiben Teil der Antwort', () {
      expect(modusLesen('heute war ein guter tag'), isNull);
      expect(modusLesen('✦ eigene überschrift\ntext'), isNull);
      final text = '✦ Was ist passiert?\n✦ meine eigene zeile\nStärke: 50 von 100';
      final stand = modusLesen(text)!;
      expect(stand.antworten.single.text, '✦ meine eigene zeile\nStärke: 50 von 100');
      expect(stand.antworten.single.staerke, isNull); // Frage 1 hat keinen Regler
    });

    test('Fragen nur in der richtigen Reihenfolge', () {
      // Frage 3 vor Frage 2 → gehört als Text zu Frage 1.
      final stand = modusLesen('✦ Was ist passiert?\nx\n✦ Was fühlst du dabei?\ny')!;
      expect(stand.antworten, hasLength(1));
      expect(stand.antworten.single.text, 'x\n✦ Was fühlst du dabei?\ny');
    });

    test('ohneLeitfragen: nur deine Worte', () {
      final text = modusText(ModusStand(gedankenCheck, const [
        Antwort(text: 'eins zwei'),
        Antwort(),
        Antwort(text: 'drei', staerke: 40),
      ]));
      expect(ohneLeitfragen(text), 'eins zwei\n\ndrei');
      expect(ohneLeitfragen('frei geschrieben'), 'frei geschrieben');
    });

    test('weiter: bis zur letzten Frage, dann bleibt es dabei', () {
      var stand = ModusStand.start(gefuehleSortieren);
      for (var i = 0; i < 10; i++) {
        stand = stand.weiter();
      }
      expect(stand.antworten, hasLength(gefuehleSortieren.fragen.length));
      expect(stand.istLetzte, isTrue);
      expect(gedankenCheck.fragen, hasLength(7));
      expect(gedankenCheck.fragen.last.text, 'Was kannst du tun – nicht: was musst oder sollst du tun?');
    });
  });

  group('Schreibseite', () {
    late GedankengutDatenbank db;

    setUpAll(() async {
      await initializeDateFormatting('de_DE');
    });

    setUp(() {
      db = GedankengutDatenbank(
        verbindung: DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
      );
    });

    tearDown(() async {
      await db.close();
    });

    Future<void> appStarten(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1170, 4800);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(GedankengutApp(datenbank: db));
      await tester.pumpAndSettle();
    }

    Future<String> gespeichert(WidgetTester tester) async {
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      return (await db.select(db.eintraege).get()).single.inhalt;
    }

    Future<void> modusStarten(WidgetTester tester, String name) async {
      await tester.tap(find.bySemanticsLabel('Schreibmodus wählen'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining(name));
      await tester.pumpAndSettle();
    }

    testWidgets('„✦ Modus“ nur auf leerer Seite; Frei schreiben ändert nichts', (tester) async {
      await appStarten(tester);
      expect(find.bySemanticsLabel('Schreibmodus wählen'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Schreibmodus wählen'));
      await tester.pumpAndSettle();
      expect(find.text('Wie willst du schreiben?'), findsOneWidget);
      expect(find.text('Einen Gedanken prüfen, der dich runterzieht · 7 Fragen'), findsOneWidget);
      expect(find.text('Ordnen, was gerade in dir los ist · 5 Fragen'), findsOneWidget);
      expect(find.textContaining('TelefonSeelsorge'), findsNothing);
      await tester.tap(find.text('Frei schreiben'));
      await tester.pumpAndSettle();
      expect(find.text('Wie willst du schreiben?'), findsNothing);
      expect(find.text('✦ GEDANKEN-CHECK'), findsNothing);

      await tester.enterText(find.byType(TextField), 'einfach los');
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Schreibmodus wählen'), findsNothing);
      expect(await gespeichert(tester), 'einfach los');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Gedanken-Check: Frage für Frage, Überspringen, Regler, Wortzahl', (tester) async {
      await appStarten(tester);
      await modusStarten(tester, 'Gedanken-Check');
      expect(find.text('✦ GEDANKEN-CHECK'), findsOneWidget);
      expect(find.text('1 / 7'), findsOneWidget);
      expect(find.text('✦ Was ist passiert?'), findsOneWidget);
      expect(find.text('✦ Was ging dir durch den Kopf?'), findsNothing);
      // Noch nichts geschrieben → kein Eintrag.
      await tester.pump(const Duration(seconds: 1));
      expect(await db.select(db.eintraege).get(), isEmpty);

      await tester.enterText(find.byType(TextField).last, 'referat morgen');
      expect(await gespeichert(tester), '✦ Was ist passiert?\nreferat morgen');

      await tester.tap(find.bySemanticsLabel('Nächste Frage'));
      await tester.pumpAndSettle();
      expect(find.text('2 / 7'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Überspringen'));
      await tester.pumpAndSettle();
      expect(find.text('3 / 7'), findsOneWidget);
      expect(find.text('übersprungen'), findsOneWidget);

      // Frage 3: Text + Regler (Mitte antippen = 50).
      await tester.enterText(find.byType(TextField).last, 'nervös');
      expect(find.text('–'), findsOneWidget);
      await tester.tap(find.byType(Slider));
      await tester.pumpAndSettle();
      expect(find.text('50'), findsOneWidget);
      expect(
        await gespeichert(tester),
        '✦ Was ist passiert?\nreferat morgen\n\n'
        '✦ Was ging dir durch den Kopf?\n\n'
        '✦ Was fühlst du dabei?\nnervös\nStärke: 50 von 100',
      );
      // Wortzahl zählt nur deine Antworten: „referat morgen nervös“.
      expect(find.text('3 WÖRTER'), findsOneWidget);

      // Bis zur letzten Frage: dort Regler mit Marke „vorher“, kein „weiter“ mehr.
      for (var i = 0; i < 4; i++) {
        await tester.tap(find.bySemanticsLabel('Nächste Frage'));
        await tester.pumpAndSettle();
      }
      expect(find.text('7 / 7'), findsOneWidget);
      expect(find.text('✦ Was kannst du tun – nicht: was musst oder sollst du tun?'), findsOneWidget);
      expect(find.text('✦ Wie stark ist das Gefühl jetzt?'), findsOneWidget);
      expect(find.text('VORHER 50'), findsOneWidget);
      expect(find.bySemanticsLabel('Nächste Frage'), findsNothing);
      expect(find.bySemanticsLabel('Überspringen'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Gefühle sortieren: Gefühlsrad und Körper-Chips', (tester) async {
      await appStarten(tester);
      await modusStarten(tester, 'Gefühle sortieren');
      expect(find.text('Gefühlsrad öffnen'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, 'lea hat abgesagt');
      await tester.tap(find.bySemanticsLabel('Nächste Frage'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hals'));
      await tester.tap(find.text('Schultern'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hals')); // wieder ab
      await tester.tap(find.text('Hals')); // wieder an
      await tester.pumpAndSettle();
      expect(
        await gespeichert(tester),
        '✦ Was fühlst du?\nlea hat abgesagt\n\n✦ Wo spürst du es im Körper?\nIm Körper: Hals, Schultern',
      );

      // Gefühlsrad über den Knopf in Frage 1: „Traurig“ wählen.
      await tester.tap(find.text('Gefühlsrad öffnen'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Traurig'), warnIfMissed: false);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Übernehmen'));
      await tester.pumpAndSettle();
      expect(find.text('traurig'), findsOneWidget);
      final e = (await db.select(db.eintraege).get()).single;
      expect(GedankengutDatenbank.gefuehleVon(e), ['Traurig']);
      expect(await gespeichert(tester), startsWith('✦ Was fühlst du?\nGefühle: traurig\nlea hat abgesagt'));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Eintrag mit Leitfragen öffnet wieder im Modus', (tester) async {
      await db.eintragSpeichern(
        inhalt: '✦ Was ist passiert?\nreferat\n\n✦ Was ging dir durch den Kopf?\nkeine ahnung',
      );
      await appStarten(tester); // 15-Minuten-Regel: Weiterschreiben
      expect(find.text('2 / 7'), findsOneWidget);
      expect(find.text('referat'), findsOneWidget);
      expect(find.text('keine ahnung'), findsOneWidget);
      expect(find.bySemanticsLabel('Schreibmodus wählen'), findsNothing);

      // Neue Seite → wieder frei, „✦ Modus“ ist zurück.
      await tester.tap(find.byTooltip('Neue Seite'));
      await tester.pumpAndSettle();
      expect(find.text('2 / 7'), findsNothing);
      expect(find.bySemanticsLabel('Schreibmodus wählen'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('Übersicht und Buch (Entwurf AD3 + AF1)', () {
    late GedankengutDatenbank db;
    late DateTime jetzt;
    const modusInhalt = '✦ Was ist passiert?\nreferat morgen\n\n✦ Was ging dir durch den Kopf?\n\n'
        '✦ Was fühlst du dabei?\nnervös\nStärke: 70 von 100';

    setUpAll(() async {
      await initializeDateFormatting('de_DE');
    });

    setUp(() {
      jetzt = DateTime(2026, 11, 30, 21, 40);
      db = GedankengutDatenbank(
        verbindung: DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
        uhr: () => jetzt,
      );
    });

    tearDown(() async {
      await db.close();
    });

    Future<void> buchZeigen(WidgetTester tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await tester.pumpWidget(MaterialApp(home: BuchBildschirm(datenbank: db)));
      await tester.pumpAndSettle();
    }

    testWidgets('Karte: Vorschau nur aus Antworten, Stern nur bei Leitfragen', (tester) async {
      await db.eintragSpeichern(inhalt: modusInhalt);
      jetzt = jetzt.add(const Duration(days: 1));
      await db.eintragSpeichern(inhalt: 'ganz frei geschrieben');
      jetzt = jetzt.add(const Duration(days: 1)); // nicht mehr weiterschreiben
      tester.view.physicalSize = const Size(1170, 4800);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(GedankengutApp(datenbank: db));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Einträge'));
      await tester.pumpAndSettle();
      expect(find.text('referat morgen nervös'), findsOneWidget);
      expect(find.textContaining('Was ist passiert'), findsNothing);
      expect(find.textContaining('Stärke'), findsNothing);
      expect(find.text('ganz frei geschrieben'), findsOneWidget);
      expect(find.byTooltip('Mit Leitfragen geschrieben'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Buch ohne Buch-Fassung: Fragen und Antworten statt Rohtext', (tester) async {
      await db.eintragSpeichern(inhalt: modusInhalt);
      await buchZeigen(tester);
      expect(find.byType(ModusRohText), findsOneWidget);
      expect(find.text('✦ Was ist passiert?'), findsOneWidget);
      expect(find.text('referat morgen'), findsOneWidget);
      expect(find.text('STÄRKE 70 / 100'), findsOneWidget);
      expect(find.textContaining('Stärke: 70'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('ROH ⇄: Fragen leuchtend, übersprungene blass; Buch-Fassung ohne Modus', (tester) async {
      final id = (await db.eintragSpeichern(inhalt: modusInhalt))!;
      await db.buchErgebnisUebernehmen(
        id: id,
        gesendeterInhalt: modusInhalt,
        buchFassung: 'Morgen ist das Referat. Ich bin nervös, Stärke 70 von 100.',
        hinweis: '',
        titel: 'Das Referat',
        kapitelName: 'Studium',
      );
      await buchZeigen(tester);
      // AE3: Die Buchseite zeigt keinen Modus.
      expect(find.byType(ModusRohText), findsNothing);
      expect(find.textContaining('Was ist passiert'), findsNothing);

      await tester.tap(find.text('ROH ⇄'));
      await tester.pumpAndSettle();
      expect(find.byType(ModusRohText), findsOneWidget);
      Color? farbe(String text) => tester.widget<Text>(find.text(text)).style?.color;
      expect(farbe('✦ Was ist passiert?'), const Color(0xFFA9A2FF));
      expect(farbe('✦ Was ging dir durch den Kopf?'), const Color(0xFF4E5688));
      expect(find.text('nervös'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
