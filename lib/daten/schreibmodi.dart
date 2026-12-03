// =============================================================================
// schreibmodi.dart – Schreiben mit Leitfragen (Phase 3b)
// =============================================================================
//
// IDEE:
//   Neben dem freien Schreiben gibt es Modi mit Leitfragen. Sie helfen, eine
//   Situation ehrlich und nüchtern einzuschätzen (Gedanken-Check) oder ein
//   Gefühl zu verstehen und in Worte zu fassen (Gefühle sortieren). Jede
//   Frage ist freiwillig.
//
// HINTERGRUND (kurz):
//   - Gedanken-Check folgt dem Gedankenprotokoll der kognitiven
//     Verhaltenstherapie: Situation → Gedanke → Gefühl + Stärke → was spricht
//     dafür/dagegen → Freundesfrage → neue Sicht → Stärke erneut. Ziel ist
//     eine glaubwürdige, ausgewogene Sicht – kein erzwungenes Positivdenken.
//     Frage 7 („Was kannst du tun – nicht: was musst oder sollst du tun?“)
//     lenkt weg von starren Muss-/Soll-Sätzen, die Druck erzeugen.
//   - Bewusst KEIN Schreiben über sich in der dritten Person (Studie
//     Giovanetti 2019: bei manchen Menschen mehr depressive Beschwerden).
//
// SPEICHERN:
//   Die Antworten werden als ganz normaler Rohtext gespeichert – jede Frage
//   als Zeile mit „✦ “ davor, darunter die Antwort:
//
//       ✦ Was ist passiert?
//       morgen ist das referat …
//
//       ✦ Was fühlst du dabei?
//       nervös
//       Stärke: 70 von 100
//
//   So funktionieren Übersicht, Buch und Buch-Helfer ohne Umbau, und der
//   Buch-Helfer (Prompt v6) weiß, dass „✦“-Zeilen Fragen der App sind. Beim
//   Wiederöffnen wird der Text mit [modusLesen] wieder in Fragen zerlegt.
//
// ENTSCHEIDUNG + RÜCKBLICK (Phase 3c):
//   Der Modus „Entscheidung“ hält fest, was du VORHER weißt und erwartest
//   (mit „Sicherheit: 65 %“). Wer das Ergebnis kennt, hält es hinterher für
//   vorhersehbar (Rückschaufehler, Fischhoff 1975) – nur das Aufgeschriebene
//   schützt davor. Später wird ein Rückblick an DENSELBEN Rohtext angehängt:
//
//       ✦ Wofür entscheidest du dich – oder was fehlt dir noch?
//       ich nehm an
//
//       ↺ Rückblick · 2. Januar
//       ✦ Was ist tatsächlich passiert?
//       läuft gut
//
//   Wann der Rückblick fällig ist, steht in der Datenbank (`rueckblickAm`).
//
// Diese Datei enthält nur Daten und reine Funktionen (gut testbar).
// =============================================================================

/// Was zu einer Frage außer dem freien Text gehört.
enum FragenArt {
  /// Nur freier Text.
  frei,

  /// Freier Text + Regler „Wie stark?“ (0–100), die erste Einschätzung.
  staerkeVorher,

  /// Freier Text + Regler „Wie stark ist das Gefühl jetzt?“ mit Marke für
  /// die erste Einschätzung.
  staerkeNachher,

  /// Körperstellen als Chips + freier Text.
  koerper,

  /// Gefühlsrad (dieselbe Wahl wie der Mond in der Fußzeile) + freier Text.
  gefuehle,

  /// Freier Text + Regler „Wie sicher bist du?“ (0–100 %), Phase 3c.
  sicherheit,
}

/// Eine Leitfrage.
class Leitfrage {
  const Leitfrage(this.text, [this.art = FragenArt.frei]);

  final String text;
  final FragenArt art;
}

/// Ein Schreibmodus mit seinen Leitfragen.
class Schreibmodus {
  const Schreibmodus({
    required this.id,
    required this.name,
    required this.beschreibung,
    required this.fragen,
  });

  /// Feste Kennung (ändert sich nie, auch wenn der Name sich ändert).
  final String id;

  /// Anzeigename, z. B. „Gedanken-Check“.
  final String name;

  /// Eine Zeile Erklärung für das Auswahlblatt.
  final String beschreibung;

  final List<Leitfrage> fragen;
}

const Schreibmodus gedankenCheck = Schreibmodus(
  id: 'gedanken_check',
  name: 'Gedanken-Check',
  beschreibung: 'Einen Gedanken prüfen, der dich runterzieht',
  fragen: [
    Leitfrage('Was ist passiert?'),
    Leitfrage('Was ging dir durch den Kopf?'),
    Leitfrage('Was fühlst du dabei?', FragenArt.staerkeVorher),
    Leitfrage('Was spricht dafür, was dagegen?'),
    Leitfrage('Was würdest du einem Freund sagen, der so denkt?'),
    Leitfrage('Wie siehst du es jetzt?'),
    Leitfrage('Was kannst du tun – nicht: was musst oder sollst du tun?', FragenArt.staerkeNachher),
  ],
);

const Schreibmodus gefuehleSortieren = Schreibmodus(
  id: 'gefuehle_sortieren',
  name: 'Gefühle sortieren',
  beschreibung: 'Ordnen, was gerade in dir los ist',
  fragen: [
    Leitfrage('Was fühlst du?', FragenArt.gefuehle),
    Leitfrage('Wo spürst du es im Körper?', FragenArt.koerper),
    Leitfrage('Was hat es ausgelöst – etwas von außen oder etwas in dir?'),
    Leitfrage('Was brauchst du gerade?'),
    Leitfrage('Wie würdest du es jemandem in einem Satz sagen?'),
  ],
);

const Schreibmodus entscheidung = Schreibmodus(
  id: 'entscheidung',
  name: 'Entscheidung',
  beschreibung: 'Eine Entscheidung durchdenken – und später prüfen',
  fragen: [
    Leitfrage('Was willst du entscheiden?'),
    Leitfrage('Welche Möglichkeiten hast du – auch abwarten oder nichts tun?'),
    Leitfrage('Was weißt du sicher und was weißt du nicht?'),
    Leitfrage('Was erwartest du, was passiert – und warum?', FragenArt.sicherheit),
    Leitfrage('Stell dir vor, es ist schiefgegangen: Woran lag es am ehesten?'),
    Leitfrage('Was sagt dein Bauch?'),
    Leitfrage('Wofür entscheidest du dich – oder was fehlt dir noch?'),
  ],
);

/// Alle Modi in der Reihenfolge des Auswahlblatts.
const List<Schreibmodus> schreibmodi = [gedankenCheck, gefuehleSortieren, entscheidung];

/// Die Fragen des Rückblicks auf eine Entscheidung (nicht im Auswahlblatt –
/// er startet über die Karte „Rückblick fällig“).
const Schreibmodus rueckblick = Schreibmodus(
  id: 'rueckblick',
  name: 'Rückblick',
  beschreibung: 'Was aus einer Entscheidung geworden ist',
  fragen: [
    Leitfrage('Was ist tatsächlich passiert?'),
    Leitfrage('Was weißt du heute, was du damals nicht wissen konntest?'),
    Leitfrage('Lag es eher an deiner Entscheidung oder an Umständen und Zufall?'),
    Leitfrage('Würdest du mit dem Wissen von damals wieder so entscheiden?'),
  ],
);

/// Zu jeder Rückblick-Frage die Nummer (Index) der passenden Frage von
/// damals (Entwurf AJ3b): Erwartung, Wissen, Befürchtung, Entscheidung.
const List<int> rueckblickDamals = [3, 2, 4, 6];

/// Anfang der Zeile, mit der ein Rückblick im Rohtext beginnt.
const String rueckblickAnfang = '↺ Rückblick · ';

/// Die Körperstellen für die Chips (Entwurf AC2).
const List<String> koerperStellen = [
  'Kopf',
  'Hals',
  'Brust',
  'Bauch',
  'Schultern',
  'Hände',
  'weiß nicht',
];

/// Zeichen vor jeder Leitfrage im Rohtext.
const String fragenZeichen = '✦ ';

/// Die Antwort auf eine Leitfrage.
class Antwort {
  const Antwort({this.text = '', this.staerke, this.koerper = const []});

  final String text;

  /// 0–100 oder `null` (nicht angegeben). Nur bei Stärke-Fragen (Stärke
  /// des Gefühls) und Sicherheits-Fragen (Prozent).
  final int? staerke;

  /// Gewählte Körperstellen (Reihenfolge wie [koerperStellen]).
  final List<String> koerper;

  bool get istLeer => text.trim().isEmpty && staerke == null && koerper.isEmpty;

  Antwort mit({String? text, int? Function()? staerke, List<String>? koerper}) => Antwort(
        text: text ?? this.text,
        staerke: staerke != null ? staerke() : this.staerke,
        koerper: koerper ?? this.koerper,
      );

  @override
  bool operator ==(Object other) =>
      other is Antwort &&
      other.text == text &&
      other.staerke == staerke &&
      other.koerper.length == koerper.length &&
      Iterable.generate(koerper.length).every((i) => other.koerper[i] == koerper[i]);

  @override
  int get hashCode => Object.hash(text, staerke, Object.hashAll(koerper));

  @override
  String toString() => 'Antwort($text, $staerke, $koerper)';
}

/// Wo man in einem Modus steht: die erreichten Fragen (die letzte ist die
/// aktuelle) mit ihren Antworten.
class ModusStand {
  ModusStand(this.modus, List<Antwort> antworten)
      : assert(antworten.isNotEmpty && antworten.length <= modus.fragen.length),
        antworten = List.unmodifiable(antworten);

  /// Ein frisch gestarteter Modus: nur die erste Frage, noch leer.
  ModusStand.start(Schreibmodus modus) : this(modus, const [Antwort()]);

  final Schreibmodus modus;
  final List<Antwort> antworten;

  /// Index der aktuellen Frage.
  int get aktuell => antworten.length - 1;

  bool get istLetzte => antworten.length == modus.fragen.length;

  /// Die erste Stärke-Einschätzung (für die Marke „vorher“).
  int? get staerkeVorher {
    for (var i = 0; i < antworten.length; i++) {
      if (modus.fragen[i].art == FragenArt.staerkeVorher) return antworten[i].staerke;
    }
    return null;
  }

  /// Zur nächsten Frage (die aktuelle bleibt, wie sie ist).
  ModusStand weiter() =>
      istLetzte ? this : ModusStand(modus, [...antworten, const Antwort()]);

  ModusStand mitAntwort(int index, Antwort antwort) =>
      ModusStand(modus, [...antworten]..[index] = antwort);
}

/// Wandelt einen Modus-Stand in Rohtext um.
///
/// [gefuehle] ist die Wahl aus dem Gefühlsrad (für „Gefühle sortieren“,
/// Frage 1). Haben alle Antworten keinen Inhalt, kommt '' zurück – dann wird
/// (wie bei einer leeren Seite) nichts gespeichert.
String modusText(ModusStand stand, {List<String> gefuehle = const []}) {
  if (stand.antworten.every((a) => a.istLeer)) return '';
  final teile = <String>[];
  for (var i = 0; i < stand.antworten.length; i++) {
    final frage = stand.modus.fragen[i];
    final a = stand.antworten[i];
    final zeilen = <String>[
      if (frage.art == FragenArt.gefuehle && gefuehle.isNotEmpty)
        'Gefühle: ${gefuehle.map((g) => g.toLowerCase()).join(', ')}',
      if (frage.art == FragenArt.koerper && a.koerper.isNotEmpty) 'Im Körper: ${a.koerper.join(', ')}',
      if (a.text.trim().isNotEmpty) a.text.trimRight(),
      if (a.staerke != null &&
          (frage.art == FragenArt.staerkeVorher || frage.art == FragenArt.staerkeNachher))
        'Stärke: ${a.staerke} von 100',
      if (a.staerke != null && frage.art == FragenArt.sicherheit) 'Sicherheit: ${a.staerke} %',
    ];
    teile.add(['$fragenZeichen${frage.text}', ...zeilen].join('\n'));
  }
  return teile.join('\n\n');
}

final RegExp _staerkeZeile = RegExp(r'^Stärke: (\d{1,3}) von 100$');
final RegExp _sicherheitZeile = RegExp(r'^Sicherheit: (\d{1,3}) %$');
const String _koerperAnfang = 'Im Körper: ';
const String _gefuehleAnfang = 'Gefühle: ';

/// Erkennt einen mit einem Modus geschriebenen Rohtext und zerlegt ihn wieder
/// in Fragen und Antworten. `null`, wenn der Text frei geschrieben ist.
///
/// Als Fragen zählen nur Zeilen, die GENAU einer Frage des Modus entsprechen
/// und in der richtigen Reihenfolge kommen – eine „✦“-Zeile, die du selbst
/// tippst, bleibt Teil deiner Antwort. Ein angehängter Rückblick (ab der
/// Zeile „↺ Rückblick · …“) gehört nicht dazu – siehe [rueckblickLesen].
ModusStand? modusLesen(String text) {
  final haupt = rueckblickTrennen(text).haupt;
  for (final modus in schreibmodi) {
    final stand = _lesen(modus, haupt);
    if (stand != null) return stand;
  }
  return null;
}

/// Ein an eine Entscheidung angehängter Rückblick.
class RueckblickTeil {
  const RueckblickTeil({required this.datum, required this.stand});

  /// Wann er geschrieben wurde, wie im Rohtext (z. B. „2. Januar“).
  final String datum;

  /// Die Rückblick-Fragen mit Antworten.
  final ModusStand stand;
}

/// Teilt einen Rohtext an der Zeile „↺ Rückblick · …“ – aber nur, wenn
/// davor eine Entscheidung steht. Sonst ist alles [haupt].
({String haupt, String? datum, String? rest}) rueckblickTrennen(String text) {
  if (!text.startsWith('$fragenZeichen${entscheidung.fragen.first.text}')) {
    return (haupt: text, datum: null, rest: null);
  }
  final zeilen = text.split('\n');
  for (var i = 0; i < zeilen.length; i++) {
    if (zeilen[i].startsWith(rueckblickAnfang)) {
      final datum = zeilen[i].substring(rueckblickAnfang.length).trim();
      if (datum.isEmpty) continue;
      return (
        haupt: zeilen.sublist(0, i).join('\n').trimRight(),
        datum: datum,
        rest: zeilen.sublist(i + 1).join('\n'),
      );
    }
  }
  return (haupt: text, datum: null, rest: null);
}

/// Liest den angehängten Rückblick einer Entscheidung – `null`, wenn es
/// (noch) keinen gibt.
RueckblickTeil? rueckblickLesen(String text) {
  final teile = rueckblickTrennen(text);
  if (teile.datum == null) return null;
  final stand = _lesen(rueckblick, teile.rest!);
  if (stand == null) return null;
  return RueckblickTeil(datum: teile.datum!, stand: stand);
}

/// Setzt Entscheidung und Rückblick wieder zu einem Rohtext zusammen. Hat
/// der Rückblick keinen Inhalt, bleibt der Text ohne Rückblick.
String mitRueckblick(String haupt, String datum, ModusStand stand) {
  final rueck = modusText(stand);
  if (rueck.isEmpty) return haupt.trimRight();
  return '${haupt.trimRight()}\n\n$rueckblickAnfang$datum\n$rueck';
}

/// Die passende Antwort von damals zu Rückblick-Frage [index] (Entwurf
/// AJ3b) – `null`, wenn die Frage damals übersprungen wurde.
String? damalsText(ModusStand damals, int index) {
  final i = rueckblickDamals[index];
  if (i >= damals.antworten.length) return null;
  final a = damals.antworten[i];
  final text = a.text.trim().replaceAll(RegExp(r'\s+'), ' ');
  final zitat = text.isEmpty ? null : '„$text“';
  if (damals.modus.fragen[i].art == FragenArt.sicherheit && a.staerke != null) {
    return [?zitat, '${a.staerke} % sicher'].join(' · ');
  }
  if (zitat == null) return null;
  return index == 2 ? 'Befürchtet: $zitat' : zitat;
}

ModusStand? _lesen(Schreibmodus modus, String text) {
  if (!text.startsWith('$fragenZeichen${modus.fragen.first.text}')) return null;
  final zeilen = text.split('\n');
  final koerper = <int, List<String>>{};
  final staerke = <int, int>{};
  final texte = <int, List<String>>{};
  var index = -1;
  for (final zeile in zeilen) {
    final naechste = index + 1;
    if (naechste < modus.fragen.length && zeile == '$fragenZeichen${modus.fragen[naechste].text}') {
      index = naechste;
      texte[index] = [];
      continue;
    }
    if (index < 0) break;
    final art = modus.fragen[index].art;
    final s = _staerkeZeile.firstMatch(zeile);
    final p = _sicherheitZeile.firstMatch(zeile);
    if (s != null && (art == FragenArt.staerkeVorher || art == FragenArt.staerkeNachher)) {
      staerke[index] = int.parse(s.group(1)!).clamp(0, 100);
    } else if (p != null && art == FragenArt.sicherheit) {
      staerke[index] = int.parse(p.group(1)!).clamp(0, 100);
    } else if (art == FragenArt.koerper && zeile.startsWith(_koerperAnfang) && texte[index]!.isEmpty) {
      koerper[index] = [
        for (final k in zeile.substring(_koerperAnfang.length).split(','))
          if (k.trim().isNotEmpty) k.trim(),
      ];
    } else if (art == FragenArt.gefuehle && zeile.startsWith(_gefuehleAnfang) && texte[index]!.isEmpty) {
      // Die Gefühle selbst stehen in der Datenbank (Phase 3a) – hier nur überspringen.
    } else {
      texte[index]!.add(zeile);
    }
  }
  if (index < 0) return null;
  return ModusStand(modus, [
    for (var i = 0; i <= index; i++)
      Antwort(
        text: _ohneLeerzeilenAmRand(texte[i]!),
        staerke: staerke[i],
        koerper: koerper[i] ?? const [],
      ),
  ]);
}

String _ohneLeerzeilenAmRand(List<String> zeilen) {
  var anfang = 0;
  var ende = zeilen.length;
  while (anfang < ende && zeilen[anfang].trim().isEmpty) {
    anfang++;
  }
  while (ende > anfang && zeilen[ende - 1].trim().isEmpty) {
    ende--;
  }
  return zeilen.sublist(anfang, ende).join('\n');
}

/// Nur die eigenen Worte eines Rohtextes – ohne Leitfragen und ohne die
/// Zeilen „Stärke: …“, „Im Körper: …“, „Gefühle: …“. Für die Wortzahl.
String ohneLeitfragen(String text) {
  final stand = modusLesen(text);
  if (stand == null) return text;
  final rueck = rueckblickLesen(text);
  return [...stand.antworten, ...?rueck?.stand.antworten]
      .map((a) => a.text)
      .where((t) => t.trim().isNotEmpty)
      .join('\n\n');
}

// -----------------------------------------------------------------------------
// Wann zurückschauen? (Entwurf AH3b)
// -----------------------------------------------------------------------------

/// Die Möglichkeiten im Menü „Rückblick“.
enum RueckblickIn {
  woche('In 1 Woche', 'in 1 Woche'),
  monat('In 1 Monat', 'in 1 Monat'),
  dreiMonate('In 3 Monaten', 'in 3 Monaten'),
  keiner('Kein Rückblick', '');

  const RueckblickIn(this.menue, this.knopf);

  /// Text im Menü.
  final String menue;

  /// Text im Knopf („↺ Rückblick in 1 Monat“).
  final String knopf;
}

/// Ohne eigene Wahl wird in einem Monat zurückgeschaut.
const RueckblickIn rueckblickStandard = RueckblickIn.monat;

/// Der Tag des Rückblicks (0:00 Uhr), gerechnet ab [von] – `null` bei „kein
/// Rückblick“. Monate werden auf den letzten Tag gekürzt (31. Januar + 1
/// Monat = 28./29. Februar).
DateTime? rueckblickTag(DateTime von, RueckblickIn wahl) {
  DateTime monate(int n) {
    final ziel = DateTime(von.year, von.month + n);
    final letzter = DateTime(ziel.year, ziel.month + 1, 0).day;
    return DateTime(ziel.year, ziel.month, von.day > letzter ? letzter : von.day);
  }

  return switch (wahl) {
    RueckblickIn.woche => DateTime(von.year, von.month, von.day + 7),
    RueckblickIn.monat => monate(1),
    RueckblickIn.dreiMonate => monate(3),
    RueckblickIn.keiner => null,
  };
}

/// Welche Wahl zu einem gespeicherten Datum passt – `null`, wenn keine (z. B.
/// nach „Später“ verschoben).
RueckblickIn? rueckblickWahlVon(DateTime von, DateTime? am) {
  for (final wahl in RueckblickIn.values) {
    final tag = rueckblickTag(von, wahl);
    if (tag == am) return wahl;
  }
  return null;
}
