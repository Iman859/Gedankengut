// =============================================================================
// gefuehle.dart – Stimmung und Gefühlswörter (Phase 3a „Wie fühlst du dich?“)
// =============================================================================
//
// HINTERGRUND (kurz):
//   - Gefühle in Worte zu fassen („Affect Labeling“, Lieberman) dämpft sie im
//     Labor messbar – ein kleiner, aber verlässlicher Effekt.
//   - Wer feinere Gefühlswörter nutzt („emotionale Granularität“, Barrett),
//     kann Gefühle oft besser einordnen. Deshalb gibt es zu jedem
//     Grundgefühl genauere Wörter.
//   - Die Stimmung in 5 Stufen ist eine grobe Selbstbeobachtung, kein
//     Messwert. Die App macht daraus keine Diagnose und keine Statistik mit
//     Urteil.
//
// Diese Datei enthält nur Daten und reine Funktionen (gut testbar).
// =============================================================================

/// Die 5 Stufen der Stimmung (Index 0–4, in der App als Mondphasen:
/// Neumond = sehr schwer … Vollmond = sehr gut).
const List<String> stimmungsStufen = [
  'sehr schwer',
  'schwer',
  'gemischt',
  'gut',
  'sehr gut',
];

/// Die Grundgefühle (Reihenfolge = Segmente im Gefühlsrad, im Uhrzeigersinn
/// ab oben) mit je fünf feineren Wörtern.
const Map<String, List<String>> grundGefuehle = {
  'Froh': ['glücklich', 'dankbar', 'stolz', 'begeistert', 'hoffnungsvoll'],
  'Ruhig': ['gelassen', 'zufrieden', 'erleichtert', 'geborgen', 'entspannt'],
  'Traurig': ['enttäuscht', 'einsam', 'wehmütig', 'verletzt', 'mutlos'],
  'Ängstlich': ['unsicher', 'nervös', 'überfordert', 'besorgt', 'angespannt'],
  'Wütend': ['gereizt', 'frustriert', 'genervt', 'eifersüchtig', 'empört'],
  'Erschöpft': ['müde', 'ausgelaugt', 'antriebslos', 'gestresst', 'leer'],
  'Beschämt': ['verlegen', 'schuldig', 'peinlich berührt', 'klein', 'bloßgestellt'],
};

/// Zu welchem Grundgefühl gehört ein feineres Wort? `null`, wenn es selbst
/// ein Grundgefühl oder unbekannt ist.
String? grundgefuehlVon(String wort) {
  for (final MapEntry(key: grund, value: feine) in grundGefuehle.entries) {
    if (feine.contains(wort)) return grund;
  }
  return null;
}

/// Bringt die gewählten Wörter in eine feste, lesbare Reihenfolge: jedes
/// Grundgefühl (in Rad-Reihenfolge), direkt gefolgt von seinen feineren
/// Wörtern. Unbekannte Wörter kommen ans Ende. Doppelte fallen weg.
List<String> gefuehleOrdnen(Iterable<String> woerter) {
  final menge = woerter.toSet();
  final ergebnis = <String>[];
  for (final MapEntry(key: grund, value: feine) in grundGefuehle.entries) {
    if (menge.contains(grund)) ergebnis.add(grund);
    for (final f in feine) {
      if (menge.contains(f)) ergebnis.add(f);
    }
  }
  for (final w in menge) {
    if (!ergebnis.contains(w)) ergebnis.add(w);
  }
  return ergebnis;
}

/// Die kleine Zeile in Übersicht und Buch (Entwurf Y1), z. B.
/// „gut · ruhig, erleichtert“. `null`, wenn nichts angegeben ist.
String? gefuehlZeile({required int? stimmung, required List<String> gefuehle}) {
  final teile = <String>[
    if (stimmung != null && stimmung >= 0 && stimmung < stimmungsStufen.length)
      stimmungsStufen[stimmung],
    if (gefuehle.isNotEmpty)
      gefuehle.map((w) => w.toLowerCase()).join(', '),
  ];
  return teile.isEmpty ? null : teile.join(' · ');
}
