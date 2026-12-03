// =============================================================================
// entscheidung_test.dart – Modus „Entscheidung“ + Rückblick (Phase 3c)
// =============================================================================
//
// Prüft: Rohtext ↔ Fragen mit „Sicherheit: 65 %“, das Abtrennen und Anhängen
// des Rückblicks, die passenden „Damals“-Zeilen (AJ3b), die Termine für den
// Rückblick, den Rückblick-Knopf (AH3b), die Karte „Rückblick fällig“ (AI1),
// das Schreiben des Rückblicks und die Anzeige im Buch (AK1).
// =============================================================================

import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'package:gedankengut/bildschirme/buch_bildschirm.dart';
import 'package:gedankengut/bildschirme/eintraege_bildschirm.dart';
import 'package:gedankengut/daten/datenbank.dart';
import 'package:gedankengut/daten/schreibmodi.dart';
import 'package:gedankengut/design/leuchtlinien.dart';
import 'package:gedankengut/main.dart';

/// Eine erfundene Entscheidung (Fragen 3 und 5 übersprungen).
const String entscheidungText = '✦ Was willst du entscheiden?\nob ich den job annehme\n\n'
    '✦ Welche Möglichkeiten hast du – auch abwarten oder nichts tun?\nannehmen oder bleiben\n\n'
    '✦ Was weißt du sicher und was weißt du nicht?\n\n'
    '✦ Was erwartest du, was passiert – und warum?\nanfangs stressig, dann gut\nSicherheit: 65 %\n\n'
    '✦ Stell dir vor, es ist schiefgegangen: Woran lag es am ehesten?\n\n'
    '✦ Was sagt dein Bauch?\neher ja\n\n'
    '✦ Wofür entscheidest du dich – oder was fehlt dir noch?\nich nehm an';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('de_DE');
  });

  group('Rohtext', () {
    test('Entscheidung mit Sicherheit: hin und zurück', () {
      final stand = modusLesen(entscheidungText)!;
      expect(stand.modus.id, 'entscheidung');
      expect(stand.antworten.length, 7);
      expect(stand.antworten[3].text, 'anfangs stressig, dann gut');
      expect(stand.antworten[3].staerke, 65);
      expect(modusText(stand), entscheidungText);
    });

    test('Rückblick wird abgetrennt, gelesen und wieder angehängt', () {
      final r = ModusStand(rueckblick, const [Antwort(text: 'läuft gut'), Antwort(), Antwort(text: 'beides')]);
      final ganz = mitRueckblick(entscheidungText, '2. Januar', r);
      expect(ganz, startsWith('$entscheidungText\n\n↺ Rückblick · 2. Januar\n✦ Was ist tatsächlich passiert?\nläuft gut'));
      // Die Entscheidung bleibt unverändert lesbar …
      expect(modusLesen(ganz)!.antworten.length, 7);
      expect(modusLesen(ganz)!.antworten.last.text, 'ich nehm an');
      // … und der Rückblick kommt einzeln zurück.
      final teil = rueckblickLesen(ganz)!;
      expect(teil.datum, '2. Januar');
      expect(teil.stand.antworten.map((a) => a.text), ['läuft gut', '', 'beides']);
      // Ohne Inhalt kein Rückblick im Text.
      expect(mitRueckblick(entscheidungText, '2. Januar', ModusStand.start(rueckblick)), entscheidungText);
      // Wortzahl: Antworten von damals + heute.
      expect(ohneLeitfragen(ganz), contains('ich nehm an\n\nläuft gut\n\nbeides'));
    });

    test('„↺ Rückblick“ zählt nur nach einer Entscheidung', () {
      const frei = 'heute\n↺ Rückblick · 2. Januar\nnoch was';
      expect(rueckblickTrennen(frei).datum, isNull);
      expect(rueckblickLesen(frei), isNull);
    });

    test('Damals-Zeilen: nur die passende Antwort, übersprungene fehlen', () {
      final damals = modusLesen(entscheidungText)!;
      expect(damalsText(damals, 0), '„anfangs stressig, dann gut“ · 65 % sicher');
      expect(damalsText(damals, 1), isNull); // Frage 3 übersprungen
      expect(damalsText(damals, 2), isNull); // Frage 5 übersprungen
      expect(damalsText(damals, 3), '„ich nehm an“');
      // Nur der Prozentwert, kein Text.
      final nurProzent = ModusStand(entscheidung, const [Antwort(), Antwort(), Antwort(), Antwort(staerke: 40)]);
      expect(damalsText(nurProzent, 0), '40 % sicher');
      // Nicht so weit gekommen → keine Zeile.
      expect(damalsText(ModusStand.start(entscheidung), 3), isNull);
      final befuerchtet = ModusStand(entscheidung, const [Antwort(), Antwort(), Antwort(), Antwort(), Antwort(text: 'zu viele\nstunden')]);
      expect(damalsText(befuerchtet, 2), 'Befürchtet: „zu viele stunden“');
    });

    test('Rückblick-Termine: Woche, Monate (gekürzt), keiner', () {
      final von = DateTime(2026, 12, 2, 21, 15);
      expect(rueckblickTag(von, RueckblickIn.woche), DateTime(2026, 12, 9));
      expect(rueckblickTag(von, RueckblickIn.monat), DateTime(2027, 1, 2));
      expect(rueckblickTag(von, RueckblickIn.dreiMonate), DateTime(2027, 3, 2));
      expect(rueckblickTag(von, RueckblickIn.keiner), isNull);
      expect(rueckblickTag(DateTime(2027, 1, 31), RueckblickIn.monat), DateTime(2027, 2, 28));
      expect(rueckblickWahlVon(von, DateTime(2027, 1, 2)), RueckblickIn.monat);
      expect(rueckblickWahlVon(von, DateTime(2027, 1, 9)), isNull); // verschoben
    });

    test('vorWieLange', () {
      final damals = DateTime(2026, 12, 2, 21);
      expect(vorWieLange(damals, DateTime(2026, 12, 9, 8)), 'Vor einer Woche');
      expect(vorWieLange(damals, DateTime(2027, 1, 2, 8)), 'Vor einem Monat');
      expect(vorWieLange(damals, DateTime(2027, 3, 2, 8)), 'Vor 3 Monaten');
    });
  });

  group('Bildschirme', () {
    late GedankengutDatenbank db;
    late DateTime jetzt;

    setUp(() {
      jetzt = DateTime(2026, 12, 2, 21, 15);
      db = GedankengutDatenbank(
        verbindung: DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
        uhr: () => jetzt,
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

    Future<Eintrag> gespeichert(WidgetTester tester) async {
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      return (await db.select(db.eintraege).get()).single;
    }

    testWidgets('Entscheidung: Rückblick-Knopf, Menü, Sicherheit in %', (tester) async {
      await appStarten(tester);
      await tester.tap(find.bySemanticsLabel('Schreibmodus wählen'));
      await tester.pumpAndSettle();
      expect(find.text('Eine Entscheidung durchdenken – und später prüfen · 7 Fragen'), findsOneWidget);
      await tester.tap(find.text('Eine Entscheidung durchdenken – und später prüfen · 7 Fragen'));
      await tester.pumpAndSettle();
      expect(find.text('✦ ENTSCHEIDUNG'), findsOneWidget);
      expect(find.text('1 / 7'), findsOneWidget);
      expect(find.text('↺ RÜCKBLICK IN 1 MONAT'), findsOneWidget);

      // Erstes Speichern schreibt den vorgemerkten Rückblick (1 Monat) mit.
      await tester.enterText(find.byType(TextField).last, 'job annehmen?');
      var e = await gespeichert(tester);
      final heute = DateTime.now();
      expect(e.rueckblickAm, rueckblickTag(heute, RueckblickIn.monat));

      // Menü: „In 1 Woche“ → sofort gespeichert.
      await tester.tap(find.text('↺ RÜCKBLICK IN 1 MONAT'));
      await tester.pumpAndSettle();
      expect(find.text('In 3 Monaten'), findsOneWidget);
      expect(find.text('Kein Rückblick'), findsOneWidget);
      await tester.tap(find.text('In 1 Woche'));
      await tester.pumpAndSettle();
      expect(find.text('↺ RÜCKBLICK IN 1 WOCHE'), findsOneWidget);
      e = await gespeichert(tester);
      expect(e.rueckblickAm, rueckblickTag(heute, RueckblickIn.woche));

      // „Kein Rückblick“ → Feld leer.
      await tester.tap(find.text('↺ RÜCKBLICK IN 1 WOCHE'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kein Rückblick'));
      await tester.pumpAndSettle();
      expect(find.text('↺ KEIN RÜCKBLICK'), findsOneWidget);
      expect((await gespeichert(tester)).rueckblickAm, isNull);

      // Bis Frage 4: Regler „Wie sicher bist du?“ in Prozent.
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.bySemanticsLabel('Überspringen'));
        await tester.pumpAndSettle();
      }
      expect(find.text('✦ Wie sicher bist du?'), findsOneWidget);
      expect(find.text('0 % · AUF KEINEN FALL'), findsOneWidget);
      await tester.tap(find.byType(Slider));
      await tester.pumpAndSettle();
      expect(find.text('50 %'), findsWidgets);
      expect((await gespeichert(tester)).inhalt, endsWith('✦ Was erwartest du, was passiert – und warum?\nSicherheit: 50 %'));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Karte „Rückblick fällig“: Später verschiebt, Zurückschauen schreibt den Rückblick', (tester) async {
      final id = (await db.eintragSpeichern(inhalt: entscheidungText))!;
      await db.eintragTitelSetzen(id, 'Der neue Job');
      await db.rueckblickSetzen(id, DateTime(2027, 1, 2));
      await db.eintragSpeichern(inhalt: 'ganz frei'); // ohne Rückblick
      jetzt = DateTime(2027, 1, 2, 19, 5); // einen Monat später
      await appStarten(tester);

      await tester.tap(find.byTooltip('Einträge'));
      await tester.pumpAndSettle();
      expect(find.text('↺ RÜCKBLICK FÄLLIG'), findsOneWidget);
      expect(find.text('Vor einem Monat hast du erwartet: „anfangs stressig, dann gut“ · 65 % sicher'), findsOneWidget);

      // „Später“: eine Woche verschoben, Karte weg.
      await tester.tap(find.text('SPÄTER'));
      await tester.pumpAndSettle();
      expect(find.text('↺ RÜCKBLICK FÄLLIG'), findsNothing);
      expect((await db.eintragLaden(id))!.rueckblickAm, DateTime(2027, 1, 9));

      // Eine Woche später wieder da → jetzt zurückschauen.
      await db.rueckblickSetzen(id, DateTime(2027, 1, 2));
      await tester.pumpAndSettle();
      await tester.tap(find.text('JETZT ZURÜCKSCHAUEN ›'));
      await tester.pumpAndSettle();
      expect(find.text('↺ RÜCKBLICK · DER NEUE JOB'), findsOneWidget);
      expect(find.text('1 / 4'), findsOneWidget);
      expect(find.text('2. Januar'), findsOneWidget); // Kopf: Tag des Rückblicks
      expect(find.text('✦ Was ist tatsächlich passiert?'), findsOneWidget);
      expect(find.textContaining('„anfangs stressig, dann gut“ · 65 % sicher', findRichText: true), findsOneWidget);
      expect(find.text('↺ RÜCKBLICK IN 1 MONAT'), findsNothing);

      await tester.enterText(find.byType(TextField).last, 'läuft gut');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      final e = (await db.eintragLaden(id))!;
      expect(e.inhalt, '$entscheidungText\n\n↺ Rückblick · 2. Januar\n✦ Was ist tatsächlich passiert?\nläuft gut');
      expect(e.rueckblickAm, isNull);

      // Frage 2: damals übersprungen → keine Damals-Zeile; Frage 4 hat eine.
      await tester.tap(find.bySemanticsLabel('Nächste Frage'));
      await tester.pumpAndSettle();
      expect(find.textContaining('DAMALS', findRichText: true), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Nächste Frage'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Nächste Frage'));
      await tester.pumpAndSettle();
      expect(find.textContaining('„ich nehm an“', findRichText: true), findsOneWidget);

      // Übersicht: keine Karte mehr.
      await tester.tap(find.byTooltip('Einträge'));
      await tester.pumpAndSettle();
      expect(find.text('↺ RÜCKBLICK FÄLLIG'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Buch: Rückblick nach Sternenstaub mit „RÜCKBLICK · 2. JANUAR“, Roh-Ansicht mit Rückblick', (tester) async {
      final r = ModusStand(rueckblick, const [Antwort(text: 'läuft gut')]);
      final roh = mitRueckblick(entscheidungText, '2. Januar', r);
      final id = (await db.eintragSpeichern(inhalt: roh))!;
      await db.buchErgebnisUebernehmen(
        id: id,
        gesendeterInhalt: roh,
        buchFassung: 'Ich nehme den Job an.\n\n⁂\n\n↺ Rückblick · 2. Januar\nEs läuft gut.',
        hinweis: '',
        titel: 'Der neue Job',
        kapitelName: 'Arbeit',
      );
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await tester.pumpWidget(MaterialApp(home: BuchBildschirm(datenbank: db)));
      await tester.pumpAndSettle();

      expect(find.text('RÜCKBLICK · 2. JANUAR'), findsOneWidget);
      expect(find.text('Es läuft gut.'), findsOneWidget);
      expect(find.textContaining('↺'), findsNothing);
      expect(find.byType(SzenenOrnament), findsOneWidget);

      await tester.tap(find.text('ROH ⇄'));
      await tester.pumpAndSettle();
      expect(find.text('↺ RÜCKBLICK · 2. JANUAR'), findsOneWidget);
      expect(find.text('✦ Was ist tatsächlich passiert?'), findsOneWidget);
      expect(find.text('65 % SICHER'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
