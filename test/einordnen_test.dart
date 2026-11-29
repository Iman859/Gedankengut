// =============================================================================
// einordnen_test.dart – Seite einordnen & Kapitel verwalten (4e-3, U1 + V1)
// =============================================================================
//
// Prüft:
//   - die Datenbank: seiteEinordnen, kapitelZusammenlegen, leere Kapitel
//     verschwinden automatisch, die KI vergibt Titel/Kapitel nur bei der
//     ersten Buch-Fassung;
//   - das Blatt „Seite einordnen“ auf der Buchseite (Titel, Kapitel, neues
//     Kapitel, lose Blätter, Abbrechen) – das Buch bleibt auf der Seite;
//   - das Menü „⋯“ im Inhaltsverzeichnis (umbenennen, zusammenlegen,
//     löschen) – nie geht eine Seite verloren.
// =============================================================================

import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'package:gedankengut/bildschirme/inhalt_bildschirm.dart';
import 'package:gedankengut/bildschirme/seite_einordnen.dart';
import 'package:gedankengut/daten/datenbank.dart';
import 'package:gedankengut/main.dart';

/// Ein Seitentitel im Inhaltsverzeichnis (dort folgen ihm zwei geschützte
/// Leerzeichen als Abstand zur Punktlinie).
Finder inhaltTitel(String titel) => find.text('$titel  ');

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

  /// Beispielbuch (je ein Tag Abstand), wie in navigation_test:
  ///   Kapitel eins „Uni & Alltag“: Prüfungswoche (20.), Ein langer Sonntag (23.)
  ///   Kapitel zwei „Familie“:      Gespräch mit Mama (21.)
  ///   Lose Blätter:                ohne Titel (22.)
  /// Buch: 1 Prüfungswoche, 2 Sonntag, 3 Mama, 4 lose.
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
      'uni': uni,
      'familie': familie,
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
    jetzt = jetzt.add(const Duration(days: 1));
    return ids;
  }

  Future<List<String>> kapitelNamen() async => [
    for (final k in await db.alleKapitel()) k.titel,
  ];

  // ---------------------------------------------------------------------------
  // DATENBANK
  // ---------------------------------------------------------------------------

  group('Datenbank', () {
    test(
      'seiteEinordnen setzt Titel + Kapitel, Rohtext bleibt unberührt',
      () async {
        final ids = await beispielBuch();
        final vorher = (await db.eintragLaden(ids['sonntag']!))!;

        expect(
          await db.seiteEinordnen(
            id: ids['sonntag']!,
            titel: '  Sonntag am See  ',
            kapitelId: ids['familie'],
          ),
          isTrue,
        );
        final e = (await db.eintragLaden(ids['sonntag']!))!;
        expect((e.titel, e.kapitelId), ('Sonntag am See', ids['familie']));
        expect((e.inhalt, e.geaendertAm), (vorher.inhalt, vorher.geaendertAm));
        // „Uni & Alltag“ hat noch die Prüfungswoche → bleibt.
        expect(await kapitelNamen(), ['Uni & Alltag', 'Familie']);
      },
    );

    test(
      'leeres Kapitel verschwindet nach dem Einordnen automatisch',
      () async {
        final ids = await beispielBuch();
        // Mama (einzige Seite in „Familie“) → lose Blätter, Titel leer.
        await db.seiteEinordnen(
          id: ids['mama']!,
          titel: '   ',
          kapitelId: null,
        );
        final e = (await db.eintragLaden(ids['mama']!))!;
        expect((e.titel, e.kapitelId), (null, null));
        expect(await kapitelNamen(), ['Uni & Alltag']);
      },
    );

    test(
      'neues Kapitel wird angelegt – oder ein gleichnamiges genutzt',
      () async {
        final ids = await beispielBuch();
        await db.seiteEinordnen(
          id: ids['lose']!,
          titel: '',
          kapitelId: ids['uni'], // wird ignoriert, weil neuesKapitel gesetzt
          neuesKapitel: ' Reisen ',
        );
        expect(await kapitelNamen(), ['Uni & Alltag', 'Familie', 'Reisen']);

        // „familie“ (klein) gibt es schon → kein zweites Kapitel.
        await db.seiteEinordnen(
          id: ids['lose']!,
          titel: '',
          kapitelId: null,
          neuesKapitel: 'familie',
        );
        expect(
          (await db.eintragLaden(ids['lose']!))!.kapitelId,
          ids['familie'],
        );
        // „Reisen“ ist dadurch leer geworden und verschwunden.
        expect(await kapitelNamen(), ['Uni & Alltag', 'Familie']);
      },
    );

    test(
      'seiteEinordnen für einen gelöschten Eintrag: false, nichts angelegt',
      () async {
        expect(
          await db.seiteEinordnen(
            id: 999,
            titel: 'x',
            kapitelId: null,
            neuesKapitel: 'Neu',
          ),
          isFalse,
        );
        expect(await db.alleKapitel(), isEmpty);
      },
    );

    test(
      'kapitelZusammenlegen: alle Seiten wandern, altes Kapitel weg',
      () async {
        final ids = await beispielBuch();
        await db.kapitelZusammenlegen(
          vonId: ids['uni']!,
          inId: ids['familie']!,
        );
        expect(await kapitelNamen(), ['Familie']);
        for (final name in ['pruefung', 'sonntag', 'mama']) {
          expect(
            (await db.eintragLaden(ids[name]!))!.kapitelId,
            ids['familie'],
          );
        }
        expect((await db.eintragLaden(ids['lose']!))!.kapitelId, isNull);

        // Gleiches Kapitel bzw. nicht vorhandenes Ziel: nichts passiert.
        await db.kapitelZusammenlegen(
          vonId: ids['familie']!,
          inId: ids['familie']!,
        );
        await db.kapitelZusammenlegen(vonId: ids['familie']!, inId: 999);
        expect(await kapitelNamen(), ['Familie']);
        expect(
          (await db.eintragLaden(ids['mama']!))!.kapitelId,
          ids['familie'],
        );
      },
    );

    test('Eintrag löschen: leeres Kapitel geht mit, volles bleibt', () async {
      final ids = await beispielBuch();
      await db.eintragLoeschen(ids['pruefung']!);
      expect(await kapitelNamen(), ['Uni & Alltag', 'Familie']);
      await db.eintragLoeschen(ids['mama']!);
      expect(await kapitelNamen(), ['Uni & Alltag']);
      // Leeren Text speichern löscht ebenfalls (über eintragLoeschen).
      await db.eintragSpeichern(id: ids['sonntag'], inhalt: '  ');
      expect(await db.alleKapitel(), isEmpty);
    });

    test('KI vergibt Titel/Kapitel nur bei der ERSTEN Buch-Fassung', () async {
      final id = (await db.eintragSpeichern(inhalt: 'roh'))!;
      await db.buchErgebnisUebernehmen(
        id: id,
        gesendeterInhalt: 'roh',
        buchFassung: 'B1',
        hinweis: '',
        titel: 'KI-Titel',
        kapitelName: 'Gesundheit',
      );
      var e = (await db.eintragLaden(id))!;
      expect(e.titel, 'KI-Titel');
      expect(e.kapitelId, isNotNull);

      // Du legst die Seite zu den losen Blättern und löschst den Titel …
      await db.seiteEinordnen(id: id, titel: '', kapitelId: null);
      // … schreibst weiter – die neue Fassung ändert deine Wahl NICHT.
      jetzt = jetzt.add(const Duration(minutes: 1));
      await db.eintragSpeichern(id: id, inhalt: 'roh weiter');
      await db.buchErgebnisUebernehmen(
        id: id,
        gesendeterInhalt: 'roh weiter',
        buchFassung: 'B2',
        hinweis: '',
        titel: 'Anderer Titel',
        kapitelName: 'Sport',
      );
      e = (await db.eintragLaden(id))!;
      expect((e.buchFassung, e.titel, e.kapitelId), ('B2', null, null));
      expect(
        await db.alleKapitel(),
        isEmpty,
      ); // weder „Sport“ noch „Gesundheit“
    });
  });

  // ---------------------------------------------------------------------------
  // OBERFLÄCHE
  // ---------------------------------------------------------------------------

  /// Öffnet die App, geht über die Übersicht ins Buch (neueste Seite =
  /// „Ein langer Sonntag“, Seite 2).
  Future<void> buchOeffnen(
    WidgetTester tester, {
    String startSeite = '— 2 —',
  }) async {
    tester.view.physicalSize = const Size(1170, 4800);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(GedankengutApp(datenbank: db));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Einträge'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Als Buch lesen'));
    await tester.pumpAndSettle();
    expect(find.text(startSeite), findsOneWidget);
  }

  /// Name der Zeile, deren Kreis im Blatt gerade gewählt ist.
  String? gewaehlteZeile() {
    for (final zeile in find.byType(KapitelWahlZeile).evaluate()) {
      final w = zeile.widget as KapitelWahlZeile;
      if (w.gewaehlt) return w.name;
    }
    return null;
  }

  /// Der Kreis einer Kapitel-Zeile im Blatt antippen (über ihren Namen).
  Future<void> waehle(WidgetTester tester, String name) async {
    await tester.tap(find.text(name).last);
    await tester.pumpAndSettle();
  }

  group('Seite einordnen (U1)', () {
    testWidgets('Titel antippen öffnet das Blatt mit aktuellem Stand', (
      tester,
    ) async {
      await beispielBuch();
      await buchOeffnen(tester);

      await tester.tap(find.text('Ein langer Sonntag'));
      await tester.pumpAndSettle();
      expect(find.text('Seite einordnen'), findsOneWidget);
      expect(find.text('23. NOV'), findsOneWidget);
      expect(
        find.widgetWithText(TextField, 'Ein langer Sonntag'),
        findsOneWidget,
      );
      // Alle Kapitel mit Seitenzahl, dazu lose Blätter und „neues Kapitel“.
      expect(find.text('Uni & Alltag'), findsOneWidget);
      expect(find.text('2 SEITEN'), findsOneWidget);
      expect(find.text('Familie'), findsOneWidget);
      expect(find.text('1 SEITE'), findsOneWidget);
      expect(find.text('Lose Blätter (kein Kapitel)'), findsOneWidget);
      expect(find.text('NEUES KAPITEL …'), findsOneWidget);
      // Das aktuelle Kapitel ist gewählt.
      expect(gewaehlteZeile(), 'Uni & Alltag');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Titel + Kapitel ändern: Buch bleibt auf der Seite', (
      tester,
    ) async {
      final ids = await beispielBuch();
      await buchOeffnen(tester);

      await tester.tap(find.byTooltip('Seite einordnen').first);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Ein langer Sonntag'),
        'Sonntag am See',
      );
      await waehle(tester, 'Familie');
      expect(gewaehlteZeile(), 'Familie');
      await tester.tap(find.text('Übernehmen'));
      await tester.pumpAndSettle();

      // Neue Ordnung: 1 Prüfung, 2 Mama, 3 Sonntag (jetzt Familie), 4 lose.
      expect(find.text('Seite einordnen'), findsNothing);
      expect(find.text('— 3 —'), findsOneWidget);
      expect(find.text('Sonntag am See'), findsOneWidget);
      expect(find.text('KAPITEL ZWEI · FAMILIE'), findsOneWidget);
      final e = (await db.eintragLaden(ids['sonntag']!))!;
      expect((e.titel, e.kapitelId), ('Sonntag am See', ids['familie']));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('neues Kapitel: ohne Namen Hinweis, mit Namen angelegt', (
      tester,
    ) async {
      await beispielBuch();
      await buchOeffnen(tester);

      await tester.tap(find.text('KAPITEL EINS · UNI & ALLTAG'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('NEUES KAPITEL …'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Übernehmen'));
      await tester.pumpAndSettle();
      expect(find.text('Gib dem neuen Kapitel einen Namen.'), findsOneWidget);
      expect(
        find.text('Seite einordnen'),
        findsOneWidget,
      ); // Blatt bleibt offen

      await tester.enterText(
        find.widgetWithText(TextField, 'Name des neuen Kapitels'),
        'Reisen',
      );
      await tester.tap(find.text('Übernehmen'));
      await tester.pumpAndSettle();
      expect(find.text('KAPITEL DREI · REISEN'), findsOneWidget);
      expect(find.text('— 3 —'), findsOneWidget);
      expect(await kapitelNamen(), ['Uni & Alltag', 'Familie', 'Reisen']);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets(
      'lose Blätter + leerer Titel: Datum als Titel, leeres Kapitel weg',
      (tester) async {
        await beispielBuch();
        await buchOeffnen(tester);
        // Zur Seite „Gespräch mit Mama“ (Seite 3) über das Inhaltsverzeichnis.
        await tester.tap(find.byTooltip('Inhalt'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Familie'));
        await tester.pumpAndSettle();
        await tester.tap(inhaltTitel('Gespräch mit Mama'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Gespräch mit Mama'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextField, 'Gespräch mit Mama'),
          '',
        );
        await waehle(tester, 'Lose Blätter (kein Kapitel)');
        await tester.tap(find.text('Übernehmen'));
        await tester.pumpAndSettle();

        // Neue Ordnung: 1 Prüfung, 2 Sonntag, dann die losen Blätter nach
        // Datum: 3 Mama (21.), 4 ohne Titel (22.).
        expect(find.text('LOSE BLÄTTER'), findsOneWidget);
        expect(find.text('Samstag, 21. November'), findsOneWidget);
        expect(find.text('— 3 —'), findsOneWidget);
        expect(await kapitelNamen(), ['Uni & Alltag']);
        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets('daneben tippen = abbrechen, nichts ändert sich', (
      tester,
    ) async {
      final ids = await beispielBuch();
      await buchOeffnen(tester);
      await tester.tap(find.text('Ein langer Sonntag'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Ein langer Sonntag'),
        'Verworfen',
      );
      await waehle(tester, 'Familie');
      await tester.tapAt(const Offset(195, 20)); // auf den dunklen Bereich
      await tester.pumpAndSettle();
      expect(find.text('Seite einordnen'), findsNothing);
      final e = (await db.eintragLaden(ids['sonntag']!))!;
      expect((e.titel, e.kapitelId), ('Ein langer Sonntag', ids['uni']));
      expect(find.text('— 2 —'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('Kapitel verwalten (V1)', () {
    /// Buch öffnen und ins Inhaltsverzeichnis wechseln.
    Future<void> inhaltOeffnen(
      WidgetTester tester, {
      String startSeite = '— 2 —',
    }) async {
      await buchOeffnen(tester, startSeite: startSeite);
      await tester.tap(find.byTooltip('Inhalt'));
      await tester.pumpAndSettle();
      expect(find.byType(InhaltBildschirm), findsOneWidget);
    }

    /// „⋯“ des Kapitels [name] antippen und die Menüzeile [aktion] wählen.
    Future<void> menue(WidgetTester tester, String name, String aktion) async {
      final zeile = find
          .ancestor(of: find.text(name), matching: find.byType(InkWell))
          .first;
      await tester.tap(
        find.descendant(
          of: zeile,
          matching: find.byTooltip('Kapitel bearbeiten'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Umbenennen'), findsOneWidget);
      expect(find.text('Zusammenlegen mit …'), findsOneWidget);
      expect(find.text('Kapitel löschen'), findsOneWidget);
      await tester.tap(find.text(aktion));
      await tester.pumpAndSettle();
    }

    testWidgets('nur echte Kapitel haben „⋯“ (lose Blätter nicht)', (
      tester,
    ) async {
      await beispielBuch();
      await inhaltOeffnen(tester);
      expect(find.byTooltip('Kapitel bearbeiten'), findsNWidgets(2));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('umbenennen – doppelter Name wird abgelehnt', (tester) async {
      await beispielBuch();
      await inhaltOeffnen(tester);
      await menue(tester, 'Familie', 'Umbenennen');
      expect(find.text('Kapitel umbenennen'), findsOneWidget);

      final feld = find.widgetWithText(TextField, 'Familie');
      await tester.enterText(feld, 'uni & alltag');
      await tester.tap(find.text('Umbenennen'));
      await tester.pumpAndSettle();
      expect(find.textContaining('gibt es schon'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Familie & Freunde');
      await tester.tap(find.text('Umbenennen'));
      await tester.pumpAndSettle();
      expect(find.text('Kapitel umbenennen'), findsNothing);
      expect(find.text('Familie & Freunde'), findsOneWidget);
      expect(await kapitelNamen(), ['Uni & Alltag', 'Familie & Freunde']);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('zusammenlegen: Ziel wählen, Seiten wandern, Ziel klappt auf', (
      tester,
    ) async {
      await beispielBuch();
      await inhaltOeffnen(tester);
      // „Uni & Alltag“ ist offen (deine Seite) → nach dem Zusammenlegen
      // klappt „Familie“ auf und zeigt alle drei Seiten.
      await menue(tester, 'Uni & Alltag', 'Zusammenlegen mit …');
      expect(
        find.text('Die 2 Seiten aus „Uni & Alltag“ kommen zu:'),
        findsOneWidget,
      );
      await tester.tap(find.text('Zusammenlegen').last); // der Knopf
      await tester.pumpAndSettle();
      expect(
        find.text('Wähle das Kapitel, zu dem die Seiten kommen.'),
        findsOneWidget,
      );
      await waehle(tester, 'Familie');
      await tester.tap(find.text('Zusammenlegen').last); // der Knopf
      await tester.pumpAndSettle();

      expect(await kapitelNamen(), ['Familie']);
      expect(find.text('3 SEITEN'), findsOneWidget);
      expect(inhaltTitel('Die Prüfungswoche'), findsOneWidget);
      expect(inhaltTitel('Ein langer Sonntag'), findsOneWidget);
      expect(inhaltTitel('Gespräch mit Mama'), findsOneWidget);
      // Das Lesezeichen bleibt auf deiner Seite.
      final zeile = find
          .ancestor(of: find.byIcon(Icons.bookmark), matching: find.byType(Row))
          .first;
      expect(
        find.descendant(of: zeile, matching: inhaltTitel('Ein langer Sonntag')),
        findsOneWidget,
      );

      // Zurück ins Buch: es steht immer noch auf „Ein langer Sonntag“.
      await tester.tap(find.byTooltip('Zurück'));
      await tester.pumpAndSettle();
      expect(find.text('Ein langer Sonntag'), findsOneWidget);
      expect(find.text('KAPITEL EINS · FAMILIE'), findsOneWidget);
      expect(find.text('— 3 —'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('mit nur einem Kapitel ist „Zusammenlegen“ gesperrt', (
      tester,
    ) async {
      final ids = await beispielBuch();
      await db.kapitelZusammenlegen(vonId: ids['familie']!, inId: ids['uni']!);
      // Buch: 1 Prüfung, 2 Mama, 3 Sonntag (neueste), 4 lose.
      await inhaltOeffnen(tester, startSeite: '— 3 —');
      await menue(tester, 'Uni & Alltag', 'Zusammenlegen mit …');
      // Die gesperrte Zeile reagiert nicht – kein Blatt, Menü bleibt offen.
      expect(find.text('Zusammenlegen'), findsNothing);
      expect(find.text('Umbenennen'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets(
      'löschen fragt nach; Abbrechen ändert nichts, Löschen → lose Blätter',
      (tester) async {
        await beispielBuch();
        await inhaltOeffnen(tester);

        await menue(tester, 'Uni & Alltag', 'Kapitel löschen');
        expect(find.text('Kapitel löschen?'), findsOneWidget);
        expect(
          find.text(
            '„Uni & Alltag“ wird aufgelöst. Seine 2 Seiten kommen zu den '
            'losen Blättern – es geht nichts verloren.',
          ),
          findsOneWidget,
        );
        await tester.tap(find.text('Abbrechen'));
        await tester.pumpAndSettle();
        expect(await kapitelNamen(), ['Uni & Alltag', 'Familie']);

        await menue(tester, 'Uni & Alltag', 'Kapitel löschen');
        await tester.tap(find.text('Kapitel löschen').last);
        await tester.pumpAndSettle();
        expect(await kapitelNamen(), ['Familie']);
        expect(find.text('Uni & Alltag'), findsNothing);
        // Familie ist jetzt Kapitel eins; lose Blätter haben 3 Seiten.
        expect(find.text('KAPITEL EINS'), findsOneWidget);
        expect(find.text('3 SEITEN'), findsOneWidget);
        expect(
          await db.select(db.eintraege).get(),
          hasLength(4),
        ); // nichts verloren

        // Deine Seite ist jetzt ein loses Blatt (Seite 4) – das Buch folgt.
        await tester.tap(find.byTooltip('Zurück'));
        await tester.pumpAndSettle();
        expect(find.text('Ein langer Sonntag'), findsOneWidget);
        expect(find.text('LOSE BLÄTTER'), findsOneWidget);
        expect(find.text('— 4 —'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      },
    );
  });
}
