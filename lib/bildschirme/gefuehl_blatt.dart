// =============================================================================
// gefuehl_blatt.dart – „Wie fühlst du dich?“ (Phase 3a, Entwurf X2b)
// =============================================================================
//
// Geöffnet über den Mond in der Fußzeile der Schreibseite (Entwurf W2b).
//
//   Wie fühlst du dich?                                29. NOV
//   STIMMUNG
//    ●     ◕     ◑     ◔     ○      ← Mondphasen, darunter die Stufe
//   GEFÜHLE · MEHRERE MÖGLICH
//          (Gefühlsrad mit 7 Grundgefühlen)
//   ┌ GENAUER: RUHIG ─────────────────────────┐
//   │ gelassen  zufrieden  erleichtert …       │
//   └──────────────────────────────────────────┘
//                      [ Übernehmen ]
//
// Alles ist freiwillig: Nur Stimmung, nur Gefühle oder beides. Eine gewählte
// Stufe bzw. ein gewähltes Gefühl erneut antippen = wieder abwählen.
// Wegwischen oder daneben tippen = abbrechen, nichts ändert sich.
//
// Das Blatt speichert NICHT selbst – es gibt die Wahl als [GefuehlWahl]
// zurück; die Schreibseite speichert sie.
// =============================================================================

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show setEquals;
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../daten/gefuehle.dart';
import '../design/blatt.dart';
import '../design/farben.dart';
import '../design/mond.dart';
import '../design/schriften.dart';

/// Die Wahl im Blatt „Wie fühlst du dich?“.
class GefuehlWahl {
  const GefuehlWahl({required this.stimmung, required this.gefuehle});

  /// 0–4 oder `null` (keine Stimmung angegeben).
  final int? stimmung;

  /// Gewählte Wörter in fester Reihenfolge (siehe `gefuehleOrdnen`).
  final List<String> gefuehle;
}

/// Öffnet das Blatt mit dem bisherigen Stand. `null` = abgebrochen.
Future<GefuehlWahl?> gefuehlBlattZeigen(
  BuildContext context, {
  required DateTime datum,
  required int? stimmung,
  required List<String> gefuehle,
}) {
  return zeigeBlatt<GefuehlWahl>(
    context,
    inhalt: (_) => GefuehlBlatt(datum: datum, stimmung: stimmung, gefuehle: gefuehle),
  );
}

class GefuehlBlatt extends StatefulWidget {
  const GefuehlBlatt({
    super.key,
    required this.datum,
    required this.stimmung,
    required this.gefuehle,
  });

  final DateTime datum;
  final int? stimmung;
  final List<String> gefuehle;

  @override
  State<GefuehlBlatt> createState() => _GefuehlBlattState();
}

class _GefuehlBlattState extends State<GefuehlBlatt> {
  late int? _stimmung = widget.stimmung;
  late final Set<String> _gewaehlt = {...widget.gefuehle};

  /// Welches Grundgefühl gerade „aufgeklappt“ ist (seine feineren Wörter
  /// stehen unter dem Rad). Am Anfang das erste gewählte, sonst keines.
  late String? _fokus = () {
    for (final w in widget.gefuehle) {
      if (grundGefuehle.containsKey(w)) return w;
      final grund = grundgefuehlVon(w);
      if (grund != null) return grund;
    }
    return null;
  }();

  void _grundTippen(String grund) {
    setState(() {
      if (!_gewaehlt.contains(grund)) {
        _gewaehlt.add(grund);
        _fokus = grund;
      } else if (_fokus != grund) {
        _fokus = grund; // nur aufklappen
      } else {
        // Zweites Antippen: Grundgefühl samt seinen feineren Wörtern abwählen.
        _gewaehlt.remove(grund);
        _gewaehlt.removeAll(grundGefuehle[grund]!);
      }
    });
  }

  void _feinTippen(String grund, String wort) {
    setState(() {
      if (!_gewaehlt.remove(wort)) {
        _gewaehlt
          ..add(wort)
          ..add(grund); // ein feines Wort gehört immer zu seinem Grundgefühl
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final monat = DateFormat('MMM', 'de_DE').format(widget.datum).replaceAll('.', '');
    final fokus = _fokus;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BlattKopf(titel: 'Wie fühlst du dich?', rechts: '${widget.datum.day}. $monat'),
        const SizedBox(height: 14),
        Text('STIMMUNG', style: GedankengutSchriften.beschriftung),
        const SizedBox(height: 10),
        _mondLeiste(),
        const SizedBox(height: 14),
        Text('GEFÜHLE · MEHRERE MÖGLICH', style: GedankengutSchriften.beschriftung),
        // Rad + „Genauer“ scrollen, falls der Bildschirm einmal klein ist.
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 8),
                Center(
                  child: GefuehlsRad(
                    // Kopie: Der Maler vergleicht alt ↔ neu, um zu wissen,
                    // ob er neu zeichnen muss.
                    gewaehlt: {..._gewaehlt},
                    fokus: fokus,
                    beiTipp: _grundTippen,
                  ),
                ),
                if (fokus != null) _genauer(fokus),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        MagentaKnopf(
          text: 'Übernehmen',
          beiDruck: () => Navigator.of(context).pop(
            GefuehlWahl(stimmung: _stimmung, gefuehle: gefuehleOrdnen(_gewaehlt)),
          ),
        ),
      ],
    );
  }

  /// Fünf Mondphasen mit ihrer Stufe darunter (Entwurf X1/X2b).
  Widget _mondLeiste() {
    return Row(
      children: [
        for (final (i, name) in stimmungsStufen.indexed)
          Expanded(
            child: Semantics(
              inMutuallyExclusiveGroup: true,
              checked: _stimmung == i,
              button: true,
              label: 'Stimmung $name',
              excludeSemantics: true,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() => _stimmung = _stimmung == i ? null : i),
                child: Ink(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: _stimmung == i
                        ? GedankengutFarben.ultramarin.withValues(alpha: 0.12)
                        : null,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 52),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Mond(stufe: i, groesse: 26, leuchtend: _stimmung == i),
                        const SizedBox(height: 6),
                        Text(
                          name,
                          textAlign: TextAlign.center,
                          style: GedankengutSchriften.playfairStil(
                            groesse: 11,
                            farbe: _stimmung == i
                                ? GedankengutFarben.text
                                : GedankengutFarben.gedaempft,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// „GENAUER: RUHIG“ mit den feineren Wörtern als Chips.
  Widget _genauer(String grund) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: GedankengutFarben.ultramarin.withValues(alpha: 0.35)),
        color: GedankengutFarben.ultramarin.withValues(alpha: 0.05),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'GENAUER: ${grund.toUpperCase()}',
            style: GedankengutSchriften.beschriftung.copyWith(
              fontSize: 9.5,
              color: GedankengutFarben.ultramarinHell,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final wort in grundGefuehle[grund]!)
                WortChip(
                  wort: wort,
                  gewaehlt: _gewaehlt.contains(wort),
                  beiTipp: () => _feinTippen(grund, wort),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Ein feineres Gefühlswort zum An-/Abwählen (38 px hoch, rund).
class WortChip extends StatelessWidget {
  const WortChip({super.key, required this.wort, required this.gewaehlt, required this.beiTipp});

  final String wort;
  final bool gewaehlt;
  final VoidCallback beiTipp;

  @override
  Widget build(BuildContext context) {
    final rund = BorderRadius.circular(19);
    return Semantics(
      button: true,
      selected: gewaehlt,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: rund,
          onTap: beiTipp,
          child: Ink(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              borderRadius: rund,
              color: gewaehlt
                  ? GedankengutFarben.ultramarin.withValues(alpha: 0.14)
                  : GedankengutFarben.nacht,
              border: Border.all(
                color: gewaehlt ? GedankengutFarben.ultramarinHell : GedankengutFarben.linie,
              ),
              boxShadow: gewaehlt
                  ? [BoxShadow(color: GedankengutFarben.ultramarin.withValues(alpha: 0.5), blurRadius: 12)]
                  : null,
            ),
            child: Center(
              widthFactor: 1,
              child: Text(
                wort,
                style: GedankengutSchriften.playfairStil(
                  groesse: 14,
                  farbe: gewaehlt ? GedankengutFarben.text : GedankengutFarben.textRoh,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// ANZEIGE IN ÜBERSICHT UND BUCH (Entwurf Y1)
// -----------------------------------------------------------------------------

/// „☽ gut · ruhig, erleichtert“ – klein und kursiv. Zeigt nichts, wenn der
/// Eintrag weder Stimmung noch Gefühle hat.
class GefuehlAnzeige extends StatelessWidget {
  const GefuehlAnzeige({
    super.key,
    required this.stimmung,
    required this.gefuehle,
    this.groesse = 13,
    this.mittig = false,
  });

  final int? stimmung;
  final List<String> gefuehle;
  final double groesse;

  /// `true` = zentriert (Buchseite), sonst linksbündig (Karte).
  final bool mittig;

  @override
  Widget build(BuildContext context) {
    final zeile = gefuehlZeile(stimmung: stimmung, gefuehle: gefuehle);
    if (zeile == null) return const SizedBox.shrink();
    final s = stimmung;
    return Semantics(
      label: 'Gefühl: $zeile',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: mittig ? MainAxisSize.min : MainAxisSize.max,
        mainAxisAlignment: mittig ? MainAxisAlignment.center : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (s != null) Mond(stufe: s, groesse: 15, leuchtend: true) else const Mond.nurGefuehle(groesse: 15),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              zeile,
              textAlign: mittig ? TextAlign.center : TextAlign.start,
              style: GedankengutSchriften.playfairStil(
                groesse: groesse,
                kursiv: true,
                zeilenhoehe: 1.4,
                farbe: GedankengutFarben.textGefuehl,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// DAS GEFÜHLSRAD
// -----------------------------------------------------------------------------

/// Rundes Gefühlsrad: 7 Grundgefühle als Ringsegmente (Entwurf X2).
///
/// Antippen: Der Winkel des Fingers zur Mitte bestimmt das Segment – so ist
/// jedes Segment überall antippbar (jedes ist größer als 44 × 44 px). Für die
/// Vorlesefunktion liegt auf jedem Segment zusätzlich ein unsichtbarer
/// Knopf mit dem Namen des Gefühls.
class GefuehlsRad extends StatelessWidget {
  const GefuehlsRad({
    super.key,
    required this.gewaehlt,
    required this.fokus,
    required this.beiTipp,
    this.groesse = 236,
  });

  final Set<String> gewaehlt;
  final String? fokus;
  final ValueChanged<String> beiTipp;
  final double groesse;

  static final List<String> _namen = grundGefuehle.keys.toList();

  // Maße wie im Entwurf (bezogen auf 260 px).
  static const double _innen = 52, _aussen = 118, _heraus = 8;

  /// Mittelpunkt des Segments [i] (für Beschriftung und Vorlese-Knöpfe).
  Offset _segmentMitte(int i, double k) {
    final n = _namen.length;
    final winkel = -math.pi / 2 + (i + 0.5) * 2 * math.pi / n;
    final r = (_innen + _aussen) / 2 * k;
    return Offset(groesse / 2 + r * math.cos(winkel), groesse / 2 + r * math.sin(winkel));
  }

  /// Welches Segment liegt unter [punkt]? `null` = Mitte oder außerhalb.
  String? _segmentBei(Offset punkt) {
    final k = groesse / 260;
    final d = punkt - Offset(groesse / 2, groesse / 2);
    final abstand = d.distance;
    if (abstand < _innen * k || abstand > (_aussen + _heraus) * k) return null;
    // Winkel ab „oben“ im Uhrzeigersinn, 0 … 2π.
    var winkel = math.atan2(d.dy, d.dx) + math.pi / 2;
    if (winkel < 0) winkel += 2 * math.pi;
    final i = (winkel / (2 * math.pi / _namen.length)).floor() % _namen.length;
    return _namen[i];
  }

  @override
  Widget build(BuildContext context) {
    final k = groesse / 260;
    return SizedBox.square(
      dimension: groesse,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTapUp: (details) {
                final name = _segmentBei(details.localPosition);
                if (name != null) beiTipp(name);
              },
              child: CustomPaint(
                painter: _RadMaler(gewaehlt: gewaehlt, fokus: fokus, namen: _namen),
              ),
            ),
          ),
          // Unsichtbare Knöpfe nur für die Vorlesefunktion.
          for (final (i, name) in _namen.indexed)
            Positioned(
              left: _segmentMitte(i, k).dx - 22,
              top: _segmentMitte(i, k).dy - 22,
              width: 44,
              height: 44,
              child: Semantics(
                button: true,
                selected: gewaehlt.contains(name),
                label: name,
                onTap: () => beiTipp(name),
                child: const SizedBox.expand(),
              ),
            ),
        ],
      ),
    );
  }
}

class _RadMaler extends CustomPainter {
  _RadMaler({required this.gewaehlt, required this.fokus, required this.namen});

  final Set<String> gewaehlt;
  final String? fokus;
  final List<String> namen;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 260;
    final mitte = Offset(size.width / 2, size.height / 2);
    final n = namen.length;
    const luecke = 0.015;

    for (final (i, name) in namen.indexed) {
      final an = gewaehlt.contains(name);
      final a0 = -math.pi / 2 + i * 2 * math.pi / n + luecke;
      final a1 = -math.pi / 2 + (i + 1) * 2 * math.pi / n - luecke;
      final ri = GefuehlsRad._innen * k;
      final ra = (GefuehlsRad._aussen + (an ? GefuehlsRad._heraus : 0)) * k;

      final pfad = Path()
        ..moveTo(mitte.dx + ri * math.cos(a0), mitte.dy + ri * math.sin(a0))
        ..lineTo(mitte.dx + ra * math.cos(a0), mitte.dy + ra * math.sin(a0))
        ..arcTo(Rect.fromCircle(center: mitte, radius: ra), a0, a1 - a0, false)
        ..lineTo(mitte.dx + ri * math.cos(a1), mitte.dy + ri * math.sin(a1))
        ..arcTo(Rect.fromCircle(center: mitte, radius: ri), a1, a0 - a1, false)
        ..close();

      if (an) {
        // Leuchten hinter dem gewählten Segment.
        canvas.drawPath(
          pfad,
          Paint()
            ..color = GedankengutFarben.ultramarin.withValues(alpha: 0.9)
            ..maskFilter = const MaskFilter.blur(BlurStyle.outer, 8),
        );
      }
      final alpha = 0.10 + 0.05 * (i % 3);
      final fuellung = an
          ? GedankengutFarben.ultramarin.withValues(alpha: 0.30)
          : (i.isOdd ? GedankengutFarben.magenta : GedankengutFarben.ultramarin)
                .withValues(alpha: alpha);
      canvas.drawPath(pfad, Paint()..color = fuellung);
      canvas.drawPath(
        pfad,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = an ? GedankengutFarben.ultramarinHell : GedankengutFarben.linie,
      );

      // Beschriftung in der Mitte des Segments.
      final am = (a0 + a1) / 2;
      final rt = (ri + ra) / 2;
      _text(
        canvas,
        name,
        Offset(mitte.dx + rt * math.cos(am), mitte.dy + rt * math.sin(am)),
        GedankengutSchriften.playfairStil(
          groesse: (an ? 13 : 12) * k.clamp(0.9, 1.2),
          farbe: an ? const Color(0xFFFFFFFF) : GedankengutFarben.textRoh,
        ),
      );
    }

    // Die Mitte: zeigt das aufgeklappte Gefühl.
    canvas.drawCircle(mitte, (GefuehlsRad._innen - 6) * k, Paint()..color = GedankengutFarben.nacht);
    canvas.drawCircle(
      mitte,
      (GefuehlsRad._innen - 6) * k,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = GedankengutFarben.linie,
    );
    final f = fokus;
    if (f == null) {
      _text(
        canvas,
        'antippen',
        mitte,
        GedankengutSchriften.bodoniStil(groesse: 14, kursiv: true, farbe: GedankengutFarben.gedaempft),
      );
    } else {
      _text(
        canvas,
        f,
        mitte.translate(0, -7 * k),
        GedankengutSchriften.bodoniStil(groesse: 17 * k.clamp(0.9, 1.2), kursiv: true),
      );
      _text(
        canvas,
        gewaehlt.contains(f) ? 'GEWÄHLT' : 'NICHT GEWÄHLT',
        mitte.translate(0, 11 * k),
        GedankengutSchriften.bodoniStil(
          groesse: 8,
          sperrung: 1.6,
          farbe: GedankengutFarben.ultramarinHell,
        ),
      );
    }
  }

  /// Zeichnet [text] zentriert um [punkt].
  void _text(Canvas canvas, String text, Offset punkt, TextStyle stil) {
    final maler = TextPainter(
      text: TextSpan(text: text, style: stil),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout();
    maler.paint(canvas, punkt - Offset(maler.width / 2, maler.height / 2));
    maler.dispose();
  }

  @override
  bool shouldRepaint(_RadMaler alt) =>
      alt.fokus != fokus || !setEquals(alt.gewaehlt, gewaehlt);
}
