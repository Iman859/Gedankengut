// =============================================================================
// buch_werkstatt_test.dart – Tests für die Warteschlange der Buch-Fassungen
// =============================================================================
//
// Ein vorgetäuschter Buch-Helfer (MockClient) antwortet so, wie der Test es
// festlegt. Geprüft wird: Reihenfolge, Speichern, Überspringen des gerade
// bearbeiteten Eintrags, alle Fehlerfälle mit Pausen, keine doppelten Anfragen.
// =============================================================================

import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gedankengut/daten/datenbank.dart';
import 'package:gedankengut/ki/buch_werkstatt.dart';
import 'package:gedankengut/ki/helfer_zugang.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _zugang = HelferZugang(
  adresse: 'https://beispiel.invalid',
  schluessel: 'testschluessel-testschluessel-1234567890',
);

http.Response _json(Object daten, int status) => http.Response.bytes(
  utf8.encode(jsonEncode(daten)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// Eine gute Antwort des Helfers zum gesendeten [inhalt].
http.Response _gut(String inhalt, {String kapitel = 'Alltag', bool neu = true, String hinweis = ''}) => _json({
  'buchFassung': 'BUCH: $inhalt',
  'titel': 'Titel zu $inhalt',
  'kapitel': kapitel,
  'kapitelNeu': neu,
  'hinweis': hinweis,
}, 200);

http.Response _fehler(String code, int status, {required bool wiederholen}) =>
    _json({'fehler': code, 'meldung': 'Test', 'wiederholen': wiederholen}, status);

void main() {
  late GedankengutDatenbank db;
  late DateTime jetzt;
  late List<Map<String, dynamic>> anfragen; // gesendete Rümpfe
  late FutureOr<http.Response> Function(Map<String, dynamic> rumpf) antwort;
  late ZugangsSpeicherImArbeitsspeicher speicher;
  late BuchWerkstatt werkstatt;

  setUp(() {
    jetzt = DateTime(2026, 11, 29, 22, 0);
    db = GedankengutDatenbank(
      verbindung: DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
      uhr: () => jetzt,
    );
    anfragen = [];
    antwort = (rumpf) => _gut(rumpf['inhalt'] as String);
    speicher = ZugangsSpeicherImArbeitsspeicher(_zugang);
    werkstatt = BuchWerkstatt(
      datenbank: db,
      zugangsSpeicher: speicher,
      uhr: () => jetzt,
      httpClient: MockClient((anfrage) async {
        final rumpf = jsonDecode(utf8.decode(anfrage.bodyBytes)) as Map<String, dynamic>;
        anfragen.add(rumpf);
        return antwort(rumpf);
      }),
    );
  });

  tearDown(() async {
    werkstatt.dispose();
    await db.close();
  });

  /// Legt einen Eintrag an; jeder eine Minute später als der vorige.
  Future<int> eintrag(String inhalt) async {
    jetzt = jetzt.add(const Duration(minutes: 1));
    return (await db.eintragSpeichern(inhalt: inhalt))!;
  }

  List<String> gesendeteTexte() => [for (final a in anfragen) a['inhalt'] as String];

  test('arbeitet alle offenen Einträge ab – älteste zuerst – und speichert alles', () async {
    final a = await eintrag('erster');
    final b = await eintrag('zweiter');
    antwort = (r) => _gut(r['inhalt'] as String, hinweis: r['inhalt'] == 'zweiter' ? 'etwas weggelassen' : '');

    await werkstatt.anstossen();

    expect(gesendeteTexte(), ['erster', 'zweiter']);
    final ea = (await db.eintragLaden(a))!;
    expect((ea.buchFassung, ea.titel, ea.buchHinweis), ('BUCH: erster', 'Titel zu erster', null));
    final eb = (await db.eintragLaden(b))!;
    expect(eb.buchHinweis, 'etwas weggelassen');
    // Beide im selben, neu angelegten Kapitel – nur EIN Kapitel „Alltag“.
    final kapitel = await db.alleKapitel();
    expect(kapitel.map((k) => k.titel), ['Alltag']);
    expect((ea.kapitelId, eb.kapitelId), (kapitel.single.id, kapitel.single.id));
    // Beim zweiten Eintrag wurde das inzwischen angelegte Kapitel mitgeschickt.
    expect(anfragen[0]['kapitel'], isEmpty);
    expect(anfragen[1]['kapitel'], ['Alltag']);
    expect(werkstatt.problem.value, isNull);
    expect(werkstatt.inArbeit.value, isNull);
  });

  test('nichts zu tun → keine Anfrage', () async {
    await werkstatt.anstossen();
    expect(anfragen, isEmpty);
  });

  test('ohne Zugang wird nichts geschickt', () async {
    await speicher.loeschen();
    await eintrag('x');
    await werkstatt.anstossen();
    expect(anfragen, isEmpty);
    expect(werkstatt.problem.value, 'kein_zugang');
  });

  test('der gerade bearbeitete Eintrag wartet, bis die Seite verlassen wird', () async {
    final a = await eintrag('fertig');
    final b = await eintrag('wird noch geschrieben');
    werkstatt.inBearbeitung = b;
    await werkstatt.anstossen();
    expect(gesendeteTexte(), ['fertig']);
    expect((await db.eintragLaden(b))!.buchFassung, isNull);

    werkstatt.inBearbeitung = null;
    await werkstatt.anstossen();
    expect(gesendeteTexte(), ['fertig', 'wird noch geschrieben']);
    expect((await db.eintragLaden(a))!.buchFassung, isNotNull);
  });

  test('veraltete Fassung wird neu erzeugt – Titel und Kapitel bleiben', () async {
    final a = await eintrag('alt');
    await werkstatt.anstossen();
    final vorher = (await db.eintragLaden(a))!;

    jetzt = jetzt.add(const Duration(minutes: 5));
    await db.eintragSpeichern(id: a, inhalt: 'neu');
    antwort = (r) => _gut(r['inhalt'] as String, kapitel: 'Ganz anderes Kapitel');
    jetzt = jetzt.add(const Duration(minutes: 1));
    await werkstatt.anstossen();

    final nachher = (await db.eintragLaden(a))!;
    expect(nachher.buchFassung, 'BUCH: neu');
    expect(nachher.titel, vorher.titel);
    expect(nachher.kapitelId, vorher.kapitelId);
    expect(await db.alleKapitel(), hasLength(1));
  });

  test('während der Anfrage weitergeschrieben → Ergebnis verworfen, neuer Stand wird geschickt', () async {
    final a = await eintrag('stand eins');
    var erste = true;
    antwort = (r) async {
      if (erste) {
        erste = false;
        // Während der Helfer „arbeitet“, wird der Eintrag geändert.
        await db.eintragSpeichern(id: a, inhalt: 'stand zwei');
      }
      return _gut(r['inhalt'] as String);
    };
    await werkstatt.anstossen();

    expect(gesendeteTexte(), ['stand eins', 'stand zwei']);
    expect((await db.eintragLaden(a))!.buchFassung, 'BUCH: stand zwei');
  });

  test('kein Netz → Pause, Anstöße in der Pause schicken nichts, danach weiter', () async {
    await eintrag('x');
    antwort = (_) => throw http.ClientException('offline');
    await werkstatt.anstossen();
    expect(werkstatt.problem.value, 'netz');
    expect(werkstatt.pausiert, isTrue);

    await werkstatt.anstossen();
    expect(anfragen, hasLength(1)); // in der Pause nichts Neues

    jetzt = jetzt.add(BuchWerkstatt.pausen.first + const Duration(seconds: 1));
    antwort = (r) => _gut(r['inhalt'] as String);
    await werkstatt.anstossen();
    expect(anfragen, hasLength(2));
    expect(werkstatt.problem.value, isNull);
  });

  test('Pausen werden länger: 1, 5, 15, 30, 30 Minuten', () async {
    await eintrag('x');
    antwort = (_) => _fehler('beschaeftigt', 503, wiederholen: true);
    for (final erwartet in [...BuchWerkstatt.pausen, BuchWerkstatt.pausen.last]) {
      await werkstatt.anstossen();
      expect(werkstatt.pausiert, isTrue);
      jetzt = jetzt.add(erwartet - const Duration(seconds: 1));
      expect(werkstatt.pausiert, isTrue, reason: 'noch in der Pause ($erwartet)');
      jetzt = jetzt.add(const Duration(seconds: 2));
      expect(werkstatt.pausiert, isFalse, reason: 'Pause $erwartet vorbei');
    }
  });

  test('Limit → 60 Minuten Pause', () async {
    await eintrag('x');
    antwort = (_) => _fehler('limit', 503, wiederholen: true);
    await werkstatt.anstossen();
    expect(werkstatt.problem.value, 'limit');
    jetzt = jetzt.add(const Duration(minutes: 59));
    expect(werkstatt.pausiert, isTrue);
    jetzt = jetzt.add(const Duration(minutes: 2));
    expect(werkstatt.pausiert, isFalse);
  });

  test('falscher Schlüssel → Stopp, bis der Zugang geändert wird', () async {
    await eintrag('x');
    antwort = (_) => _fehler('nicht_angemeldet', 401, wiederholen: false);
    await werkstatt.anstossen();
    expect(werkstatt.problem.value, 'nicht_angemeldet');

    jetzt = jetzt.add(const Duration(days: 1));
    await werkstatt.anstossen();
    expect(anfragen, hasLength(1)); // kein neuer Versuch mit falschem Schlüssel

    antwort = (r) => _gut(r['inhalt'] as String);
    await werkstatt.zugangGeaendert();
    expect(anfragen, hasLength(2));
    expect(werkstatt.problem.value, isNull);
  });

  test('zu langer Eintrag wird übersprungen, die anderen trotzdem bearbeitet', () async {
    final lang = await eintrag('sehr lang');
    final kurz = await eintrag('kurz');
    antwort = (r) => r['inhalt'] == 'sehr lang'
        ? _fehler('zu_lang', 413, wiederholen: false)
        : _gut(r['inhalt'] as String);
    await werkstatt.anstossen();
    expect(gesendeteTexte(), ['sehr lang', 'kurz']);
    expect((await db.eintragLaden(kurz))!.buchFassung, isNotNull);

    // Nicht erneut, solange sich der Text nicht ändert …
    await werkstatt.anstossen();
    expect(anfragen, hasLength(2));
    // … aber nach einer Änderung schon.
    jetzt = jetzt.add(const Duration(minutes: 1));
    await db.eintragSpeichern(id: lang, inhalt: 'jetzt kürzer');
    await werkstatt.anstossen();
    expect(gesendeteTexte().last, 'jetzt kürzer');
  });

  test('mehrere Anstöße gleichzeitig → nie zwei Anfragen auf einmal, nichts doppelt', () async {
    await eintrag('a');
    final halten = Completer<void>();
    var gleichzeitig = 0;
    var maxGleichzeitig = 0;
    antwort = (r) async {
      gleichzeitig++;
      maxGleichzeitig = gleichzeitig > maxGleichzeitig ? gleichzeitig : maxGleichzeitig;
      if (r['inhalt'] == 'a') await halten.future;
      gleichzeitig--;
      return _gut(r['inhalt'] as String);
    };
    final erster = werkstatt.anstossen();
    await Future<void>.delayed(Duration.zero);
    expect(werkstatt.inArbeit.value, isNotNull);
    await eintrag('b'); // kommt während der Arbeit dazu
    final zweiter = werkstatt.anstossen();
    final dritter = werkstatt.anstossen();
    halten.complete();
    await Future.wait([erster, zweiter, dritter]);

    expect(gesendeteTexte(), ['a', 'b']);
    expect(maxGleichzeitig, 1);
  });

  test('Uhr-Problem (Änderung „in der Zukunft“) führt nicht zur Endlosschleife', () async {
    final a = await eintrag('x');
    // geaendertAm liegt eine Stunde in der Zukunft → jede neue Fassung gilt
    // sofort wieder als veraltet.
    final zukunft = jetzt.add(const Duration(hours: 1));
    final echteZeit = jetzt;
    jetzt = zukunft;
    await db.eintragSpeichern(id: a, inhalt: 'y');
    jetzt = echteZeit;

    await werkstatt.anstossen();
    expect(anfragen, hasLength(1));
  });
}
