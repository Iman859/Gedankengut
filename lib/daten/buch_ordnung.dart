// =============================================================================
// buch_ordnung.dart – In welcher Reihenfolge stehen die Seiten im Buch?
// =============================================================================
//
// Das Buch ist die GEORDNETE Fassung deines Tagebuchs (die Übersicht bleibt
// der Zeitstrahl). Die Ordnung (Entscheidung 2e, „3B“):
//
//   Kapitel eins   → seine Einträge, nach Datum
//   Kapitel zwei   → seine Einträge, nach Datum
//   …
//   Lose Blätter   → alle Einträge ohne Kapitel, nach Datum
//
// Die Kapitel stehen in der Reihenfolge, in der sie angelegt wurden
// (Entscheidung „2A“). Später ordnet die KI die Einträge den Kapiteln zu.
//
// Diese Datei enthält nur „reine“ Funktionen: Sie bekommen Listen hinein,
// rechnen und geben ein Ergebnis zurück – ohne Datenbank und ohne Oberfläche.
// Dadurch lassen sie sich sehr einfach und gründlich testen.
// =============================================================================

import 'package:intl/intl.dart';

import 'datenbank.dart';

/// Eine Seite im Buch: ein Eintrag plus das Kapitel, in dem er steht.
class BuchSeite {
  const BuchSeite({required this.eintrag, this.kapitel, this.kapitelNummer});

  /// Der Eintrag auf dieser Seite.
  final Eintrag eintrag;

  /// Das Kapitel der Seite – `null` = „Lose Blätter“ (kein Kapitel).
  final Kapitel? kapitel;

  /// Nummer des Kapitels im Buch (1 = erstes Kapitel) – `null` bei losen
  /// Blättern.
  final int? kapitelNummer;
}

/// Ordnet alle [eintraege] zu Buchseiten (siehe Erklärung oben).
///
/// KAPITELNUMMERN: Gezählt werden nur Kapitel, die auch Seiten haben. Ein
/// (noch) leeres Kapitel erscheint nicht im Buch und bekommt keine Nummer –
/// so gibt es nie ein „Kapitel drei“, das gar nicht zu sehen ist.
///
/// Einträge, deren Kapitel es nicht (mehr) gibt, landen sicherheitshalber
/// ebenfalls bei den losen Blättern – es geht nie eine Seite verloren.
List<BuchSeite> buchSeitenOrdnen(
  List<Eintrag> eintraege,
  List<Kapitel> kapitel,
) {
  // Einträge nach Datum sortieren (älteste zuerst; bei Gleichstand die id).
  // `[...liste]` erzeugt eine Kopie, damit die Original-Liste unverändert bleibt.
  final chronologisch = [...eintraege]
    ..sort((a, b) {
      final vergleich = a.erstelltAm.compareTo(b.erstelltAm);
      return vergleich != 0 ? vergleich : a.id.compareTo(b.id);
    });

  // Kapitel in Buch-Reihenfolge (nach Anlegedatum, bei Gleichstand die id).
  final kapitelSortiert = [...kapitel]
    ..sort((a, b) {
      final vergleich = a.erstelltAm.compareTo(b.erstelltAm);
      return vergleich != 0 ? vergleich : a.id.compareTo(b.id);
    });

  final seiten = <BuchSeite>[];
  final vergebeneEintraege = <int>{}; // ids, die schon einsortiert sind
  var nummer = 0;

  for (final k in kapitelSortiert) {
    // `where` filtert: nur die Einträge dieses Kapitels.
    final inhalt = chronologisch.where((e) => e.kapitelId == k.id).toList();
    if (inhalt.isEmpty) continue; // leeres Kapitel → nicht im Buch

    nummer++;
    for (final e in inhalt) {
      seiten.add(BuchSeite(eintrag: e, kapitel: k, kapitelNummer: nummer));
      vergebeneEintraege.add(e.id);
    }
  }

  // Alles, was noch übrig ist, sind die „Losen Blätter“.
  for (final e in chronologisch) {
    if (!vergebeneEintraege.contains(e.id)) {
      seiten.add(BuchSeite(eintrag: e));
    }
  }
  return seiten;
}

/// Findet die Position (0 = erste Seite) des NEUESTEN Eintrags im Buch –
/// dort öffnet sich das Buch. Bei leerem Buch: 0.
int indexDesNeuestenEintrags(List<BuchSeite> seiten) {
  var bester = 0;
  for (var i = 1; i < seiten.length; i++) {
    final kandidat = seiten[i].eintrag;
    final bisher = seiten[bester].eintrag;
    final neuer =
        kandidat.erstelltAm.isAfter(bisher.erstelltAm) ||
        (kandidat.erstelltAm == bisher.erstelltAm && kandidat.id > bisher.id);
    if (neuer) bester = i;
  }
  return bester;
}

/// Schreibt eine Zahl in Worten aus: 1 → „eins“, 3 → „drei“ … 20 → „zwanzig“.
/// Ab 21 wird die Zahl als Ziffer zurückgegeben (z. B. „21“).
String zahlInWorten(int zahl) {
  const woerter = [
    'eins',
    'zwei',
    'drei',
    'vier',
    'fünf',
    'sechs',
    'sieben',
    'acht',
    'neun',
    'zehn',
    'elf',
    'zwölf',
    'dreizehn',
    'vierzehn',
    'fünfzehn',
    'sechzehn',
    'siebzehn',
    'achtzehn',
    'neunzehn',
    'zwanzig',
  ];
  if (zahl >= 1 && zahl <= woerter.length) return woerter[zahl - 1];
  return '$zahl';
}

/// Die Kapitelzeile oben auf einer Buchseite, z. B.
/// „KAPITEL ZWEI · PRÜFUNGSZEIT“ – oder „LOSE BLÄTTER“ ohne Kapitel.
String kapitelZeile(BuchSeite seite) {
  final k = seite.kapitel;
  final nummer = seite.kapitelNummer;
  if (k == null || nummer == null) return 'LOSE BLÄTTER';
  return 'KAPITEL ${zahlInWorten(nummer)} · ${k.titel}'.toUpperCase();
}

// -----------------------------------------------------------------------------
// BUCHTEXT IN ABSCHNITTE TEILEN (4d-3)
// -----------------------------------------------------------------------------

/// So markiert der Buch-Helfer einen Szenenwechsel: eine Zeile mit „⁂“.
const String szenenwechsel = '⁂';

/// Teilt eine Buch-Fassung an ihren Szenenwechseln in Abschnitte.
///
/// Eine Zeile, die (ohne Leerraum) nur aus „⁂“ besteht, trennt zwei Abschnitte;
/// die Buchseite zeichnet dazwischen das Sternenstaub-Ornament. Leere
/// Abschnitte (z. B. ⁂ ganz am Anfang oder zwei ⁂ hintereinander) fallen weg.
/// Ein „⁂“ mitten in einer Zeile bleibt normaler Text.
List<String> buchAbschnitte(String text) {
  final abschnitte = <String>[];
  final zeilen = <String>[];

  void abschliessen() {
    final abschnitt = zeilen.join('\n').trim();
    if (abschnitt.isNotEmpty) abschnitte.add(abschnitt);
    zeilen.clear();
  }

  for (final zeile in text.replaceAll('\r\n', '\n').split('\n')) {
    if (zeile.trim() == szenenwechsel) {
      abschliessen();
    } else {
      zeilen.add(zeile);
    }
  }
  abschliessen();
  return abschnitte;
}

// -----------------------------------------------------------------------------
// NAVIGATION: INHALTSVERZEICHNIS UND SPRUNG ZUR SEITE (4e-1)
// -----------------------------------------------------------------------------

/// Der Titel einer Buchseite: der Titel des Eintrags – ohne Titel das Datum
/// (z. B. „Sonntag, 29. November“). Gleich im Buch und im Inhaltsverzeichnis.
String seitenTitel(Eintrag eintrag) =>
    eintrag.titel ??
    DateFormat('EEEE, d. MMMM', 'de_DE').format(eintrag.erstelltAm);

/// Welche Seite (Index, 0 = Seite 1) zeigt den Eintrag mit dieser [eintragId]?
/// `null`, wenn es ihn im Buch nicht (mehr) gibt.
int? indexVonEintrag(List<BuchSeite> seiten, int eintragId) {
  for (final (index, seite) in seiten.indexed) {
    if (seite.eintrag.id == eintragId) return index;
  }
  return null;
}

/// Ein Kapitel im Inhaltsverzeichnis: das Kapitel (bzw. `null` = „Lose
/// Blätter“), seine Nummer und seine Seiten (mit ihrem Index im Buch).
class InhaltsKapitel {
  const InhaltsKapitel({
    required this.kapitel,
    required this.nummer,
    required this.seiten,
  });

  final Kapitel? kapitel;
  final int? nummer;
  final List<({int index, BuchSeite seite})> seiten;

  /// Überschrift-Zeile über dem Namen, z. B. „KAPITEL EINS“ – leer bei losen Blättern.
  String get nummerZeile =>
      nummer == null ? '' : 'KAPITEL ${zahlInWorten(nummer!)}'.toUpperCase();

  /// Name des Kapitels bzw. „Lose Blätter“.
  String get name => kapitel?.titel ?? 'Lose Blätter';
}

/// Fasst die (schon in Buch-Reihenfolge geordneten) [seiten] zu Kapiteln
/// fürs Inhaltsverzeichnis zusammen. Aufeinanderfolgende Seiten desselben
/// Kapitels bilden eine Gruppe – so stimmt die Reihenfolge immer mit dem Buch.
List<InhaltsKapitel> inhaltsKapitelBilden(List<BuchSeite> seiten) {
  final gruppen = <InhaltsKapitel>[];
  for (final (index, seite) in seiten.indexed) {
    final letzte = gruppen.isEmpty ? null : gruppen.last;
    if (letzte != null && letzte.kapitel?.id == seite.kapitel?.id) {
      letzte.seiten.add((index: index, seite: seite));
    } else {
      gruppen.add(
        InhaltsKapitel(
          kapitel: seite.kapitel,
          nummer: seite.kapitelNummer,
          seiten: [(index: index, seite: seite)],
        ),
      );
    }
  }
  return gruppen;
}

// -----------------------------------------------------------------------------
// SEITE EINORDNEN & KAPITEL VERWALTEN (4e-3)
// -----------------------------------------------------------------------------

/// Ein Kapitel zur Auswahl (z. B. im Blatt „Seite einordnen“) mit der Zahl
/// seiner Seiten.
typedef KapitelMitSeiten = ({Kapitel kapitel, int seiten});

/// Alle Kapitel des Buches in Buch-Reihenfolge mit der Zahl ihrer Seiten
/// (ohne „Lose Blätter“). Grundlage sind die schon geordneten [seiten].
List<KapitelMitSeiten> kapitelMitSeiten(List<BuchSeite> seiten) => [
  for (final k in inhaltsKapitelBilden(seiten))
    if (k.kapitel case final kapitel?)
      (kapitel: kapitel, seiten: k.seiten.length),
];

/// „1 SEITE“ / „3 SEITEN“ – für Beschriftungen in Versalien.
String seitenAnzahl(int anzahl) => anzahl == 1 ? '1 SEITE' : '$anzahl SEITEN';
