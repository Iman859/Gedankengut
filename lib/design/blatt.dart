// =============================================================================
// blatt.dart – Das „Blatt“, das von unten über das Buch gleitet (4e-3)
// =============================================================================
//
// Gemeinsame Bausteine für alle Blätter aus 4e-3 (Entwurf U1 und die Blätter
// zum Kapitel-Verwalten aus V1), damit sie überall gleich aussehen:
//
//   - [zeigeBlatt]: öffnet ein Blatt über dem abgedunkelten Bildschirm.
//   - [BlattKopf]: großer kursiver Titel links, kleine Beschriftung rechts.
//   - [BlattFeld]: Eingabefeld (z. B. für den Titel einer Seite).
//   - [MagentaKnopf]: der große Knopf zum Bestätigen („Übernehmen“).
//   - [BlattHinweis]: kurze Meldung, falls etwas fehlt (in Magenta).
//
// AUSSEHEN (aus dem Entwurf): Papierfarbe, oben ein feiner Ultramarin-Rand
// mit runden Ecken (20 px) und Leuchten, darüber ein kleiner Griff. Der
// Hintergrund dahinter wird stark abgedunkelt.
//
// NEU IN DIESER DATEI: `showModalBottomSheet`
//   Flutters fertiges „Blatt von unten“. Es lässt sich nach unten wegwischen
//   oder durch Tippen auf den abgedunkelten Bereich schließen (= Abbrechen).
//   `isScrollControlled: true` erlaubt ein hohes Blatt und lässt es mit der
//   Tastatur nach oben wandern.
// =============================================================================

import 'package:material_ui/material_ui.dart';

import 'farben.dart';
import 'schriften.dart';

/// Öffnet ein Blatt von unten. [inhalt] wird mit Griff, Rand und Abstand
/// eingerahmt. Das Ergebnis ist das, was das Blatt per `Navigator.pop`
/// zurückgibt (`null` = abgebrochen).
Future<T?> zeigeBlatt<T>(
  BuildContext context, {
  required WidgetBuilder inhalt,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    // Unser eigener Rahmen zeichnet Hintergrund und Rand.
    backgroundColor: const Color(0x00000000),
    elevation: 0,
    // Stark abgedunkelt wie im Entwurf (rgba 3, 4, 12, 0.72).
    barrierColor: const Color(0xB803040C),
    builder: (context) => _BlattRahmen(child: inhalt(context)),
  );
}

/// Rahmen eines Blattes: Papier, Ultramarin-Kante oben, Griff, Abstände.
/// Rückt mit der Tastatur nach oben und nimmt höchstens 88 % der Höhe ein.
class _BlattRahmen extends StatelessWidget {
  const _BlattRahmen({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final medien = MediaQuery.of(context);
    return Padding(
      // Platz für die Tastatur (sonst läge sie über dem Knopf).
      padding: EdgeInsets.only(bottom: medien.viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: medien.size.height * 0.88),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: GedankengutFarben.papier,
            border: Border(
              top: BorderSide(
                color: GedankengutFarben.ultramarin.withValues(alpha: 0.6),
              ),
            ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            boxShadow: [
              BoxShadow(
                color: GedankengutFarben.ultramarin.withValues(alpha: 0.25),
                blurRadius: 40,
                offset: const Offset(0, -10),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(26, 10, 26, 26),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Der Griff: zeigt, dass man das Blatt wegwischen kann.
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: GedankengutFarben.linieGepunktet,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Flexible(child: child),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Kopf eines Blattes: „Seite einordnen“ groß und kursiv, rechts z. B. das
/// Datum „29. NOV“ als kleine Beschriftung (beide auf einer Grundlinie).
class BlattKopf extends StatelessWidget {
  const BlattKopf({super.key, required this.titel, this.rechts});

  final String titel;

  /// Kleine Beschriftung rechts (wird in Versalien gezeigt), optional.
  final String? rechts;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Text(
            titel,
            style: GedankengutSchriften.bodoniStil(
              groesse: 30,
              kursiv: true,
              zeilenhoehe: 1.15,
            ),
          ),
        ),
        if (rechts case final text?)
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Text(
              text.toUpperCase(),
              style: GedankengutSchriften.beschriftung,
            ),
          ),
      ],
    );
  }
}

/// Ein Eingabefeld im Blatt: 48 px hoch, runde Ecken, hellblauer Rand,
/// nachtdunkler Grund, Playfair 16 (Entwurf U1, Feld „Titel“).
class BlattFeld extends StatelessWidget {
  const BlattFeld({
    super.key,
    required this.controller,
    required this.hinweis,
    this.autofocus = false,
    this.beiFertig,
    this.semantikName,
  });

  final TextEditingController controller;

  /// Grauer Platzhalter, solange das Feld leer ist.
  final String hinweis;

  final bool autofocus;

  /// Wird bei „Fertig“ auf der Tastatur aufgerufen.
  final VoidCallback? beiFertig;

  /// Name des Feldes für die Vorlesefunktion (z. B. „Titel“).
  final String? semantikName;

  @override
  Widget build(BuildContext context) {
    final rand = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: GedankengutFarben.ultramarinHell),
    );
    final stil = GedankengutSchriften.playfairStil(
      groesse: 16,
      farbe: GedankengutFarben.text,
    );
    return Semantics(
      label: semantikName,
      child: TextField(
        controller: controller,
        autofocus: autofocus,
        style: stil,
        // Titel und Kapitelnamen beginnen mit einem Großbuchstaben.
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.done,
        onSubmitted: beiFertig == null ? null : (_) => beiFertig!(),
        cursorColor: GedankengutFarben.ultramarinHell,
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: GedankengutFarben.nacht,
          hintText: hinweis,
          hintStyle: stil.copyWith(color: GedankengutFarben.gedaempft),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
          border: rand,
          enabledBorder: rand,
          focusedBorder: rand.copyWith(
            borderSide: const BorderSide(
              color: GedankengutFarben.ultramarinHell,
              width: 1.5,
            ),
          ),
        ),
      ),
    );
  }
}

/// Der große Knopf zum Bestätigen (Magenta-Rand mit Leuchten, Bodoni
/// kursiv) – derselbe Stil wie „Als Buch lesen“.
class MagentaKnopf extends StatelessWidget {
  const MagentaKnopf({super.key, required this.text, required this.beiDruck});

  final String text;

  /// `null` = gesperrt (z. B. während gespeichert wird).
  final VoidCallback? beiDruck;

  @override
  Widget build(BuildContext context) {
    final rundung = BorderRadius.circular(12);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: rundung,
        onTap: beiDruck,
        child: Ink(
          height: 52,
          decoration: BoxDecoration(
            color: const Color(0xFF0F0B26),
            borderRadius: rundung,
            border: Border.all(
              color: GedankengutFarben.magenta.withValues(alpha: 0.7),
            ),
            boxShadow: GedankengutFarben.flaechenLeuchten(
              GedankengutFarben.magenta,
              radius: 18,
            ),
          ),
          child: Center(child: Text(text, style: GedankengutSchriften.knopf)),
        ),
      ),
    );
  }
}

/// Kurze Meldung im Blatt, z. B. „Gib dem neuen Kapitel einen Namen.“
class BlattHinweis extends StatelessWidget {
  const BlattHinweis(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Text(
        text,
        style: GedankengutSchriften.playfairStil(
          groesse: 14,
          kursiv: true,
          zeilenhoehe: 1.45,
          farbe: GedankengutFarben.magentaHell,
        ),
      ),
    );
  }
}
