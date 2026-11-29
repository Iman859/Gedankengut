// =============================================================================
// leuchtlinien.dart – Die leuchtenden Linien des Designs
// =============================================================================
//
// Zwei kleine Bausteine mit demselben Prinzip: eine 1 Pixel dünne Linie mit
// einem Farbverlauf von Ultramarin nach Magenta und einem weichen Lichtschein.
//   - `Buchruecken`: die senkrechte Linie am linken Rand („Buchrücken“).
//   - `Trennleuchtlinie`: die waagerechte Linie unter der Kopfzeile.
// =============================================================================

import 'package:material_ui/material_ui.dart';

import 'farben.dart';

/// Farbe des Lichtscheins um die Linien: eine Mischung aus Ultramarin und
/// Magenta, damit der Schein über die ganze Länge stimmig wirkt.
const Color _scheinFarbe = Color(0xFF6E3CFF);

/// Der Lichtschein der Linien: ein kräftiger enger und ein weiter, schwacher
/// Schein (Feinschliff 2b: etwas stärker, damit die Linien „poppiger“ wirken).
final List<BoxShadow> _schein = [
  BoxShadow(color: _scheinFarbe.withValues(alpha: 0.8), blurRadius: 8),
  BoxShadow(color: _scheinFarbe.withValues(alpha: 0.3), blurRadius: 20),
];

/// Die senkrechte Leuchtlinie am linken Rand.
///
/// WICHTIG: Muss direkt in einem `Stack` stehen, weil sie mit `Positioned`
/// an den linken Rand geheftet wird (von ganz oben bis ganz unten).
class Buchruecken extends StatelessWidget {
  const Buchruecken({super.key, this.abstandLinks = 20});

  /// Abstand der Linie vom linken Bildschirmrand in Pixeln.
  final double abstandLinks;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: abstandLinks,
      top: 0,
      bottom: 0,
      child: Container(
        width: 1,
        decoration: BoxDecoration(
          // Verlauf von oben (Ultramarin) nach unten (Magenta).
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [GedankengutFarben.ultramarin, GedankengutFarben.magenta],
          ),
          boxShadow: _schein,
        ),
      ),
    );
  }
}

/// Das Ornament unter Buchtiteln: zwei auslaufende Linien (links Ultramarin,
/// rechts Magenta) und dazwischen eine leuchtende, auf die Spitze gestellte
/// Raute – wie eine Zierlinie in einem gedruckten Buch.
class Ornament extends StatelessWidget {
  const Ornament({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Linke Linie: blendet von durchsichtig zu Ultramarin ein.
        Container(
          width: 44,
          height: 1,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [
              GedankengutFarben.ultramarin.withValues(alpha: 0),
              GedankengutFarben.ultramarin,
            ]),
          ),
        ),
        const SizedBox(width: 12),
        // Die Raute: ein Quadrat, um 45° gedreht (`Transform.rotate`,
        // Winkel im Bogenmaß: 0,785 ≈ π/4 = 45°).
        Transform.rotate(
          angle: 0.785,
          child: Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              border: Border.all(color: GedankengutFarben.magentaHell),
              boxShadow: GedankengutFarben.flaechenLeuchten(
                GedankengutFarben.magenta,
                radius: 8,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        // Rechte Linie: blendet von Magenta zu durchsichtig aus.
        Container(
          width: 44,
          height: 1,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [
              GedankengutFarben.magenta,
              GedankengutFarben.magenta.withValues(alpha: 0),
            ]),
          ),
        ),
      ],
    );
  }
}

/// Die waagerechte Leuchtlinie (z. B. unter der Kopfzeile).
/// Nimmt die volle verfügbare Breite ein.
class Trennleuchtlinie extends StatelessWidget {
  const Trennleuchtlinie({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 1,
      decoration: BoxDecoration(
        // Verlauf von links (Ultramarin) nach rechts (Magenta).
        gradient: LinearGradient(
          colors: [GedankengutFarben.ultramarin, GedankengutFarben.magenta],
        ),
        boxShadow: _schein,
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// SZENENWECHSEL (4d-3, Entwurf P3 „Sternenstaub“)
// -----------------------------------------------------------------------------

/// Das Ornament für einen Szenenwechsel („⁂“) im Buchtext: drei kleine,
/// funkelnde Sterne – der mittlere größer und heller (passend zum App-Icon).
class SzenenOrnament extends StatelessWidget {
  const SzenenOrnament({super.key});

  @override
  Widget build(BuildContext context) {
    // `Semantics` beschreibt das Ornament für Bildschirmleser.
    return Semantics(
      label: 'Szenenwechsel',
      child: const Padding(
        // Abstände wie im Entwurf: 26 px darüber, 24 px darunter.
        padding: EdgeInsets.only(top: 26, bottom: 24),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _Stern(groesse: 8, farbe: GedankengutFarben.ultramarinHell),
            SizedBox(width: 16),
            _Stern(groesse: 12, farbe: GedankengutFarben.sternHell),
            SizedBox(width: 16),
            _Stern(groesse: 8, farbe: GedankengutFarben.ultramarinHell),
          ],
        ),
      ),
    );
  }
}

/// Ein vierzackiger Stern mit Ultramarin-Leuchten.
class _Stern extends StatelessWidget {
  const _Stern({required this.groesse, required this.farbe});

  final double groesse;
  final Color farbe;

  @override
  Widget build(BuildContext context) {
    // `CustomPaint` lässt uns selbst zeichnen – mit dem `_SternMaler` unten.
    return CustomPaint(size: Size.square(groesse), painter: _SternMaler(farbe));
  }
}

/// Zeichnet den Stern: erst ein weichgezeichneter Schein, dann der Stern.
class _SternMaler extends CustomPainter {
  _SternMaler(this.farbe);

  final Color farbe;

  @override
  void paint(Canvas canvas, Size size) {
    // Die Form ist auf ein 10×10-Raster entworfen und wird auf [size] skaliert.
    final s = size.width / 10;
    final form = Path()
      ..moveTo(5 * s, 0)
      ..lineTo(6 * s, 4 * s)
      ..lineTo(10 * s, 5 * s)
      ..lineTo(6 * s, 6 * s)
      ..lineTo(5 * s, 10 * s)
      ..lineTo(4 * s, 6 * s)
      ..lineTo(0, 5 * s)
      ..lineTo(4 * s, 4 * s)
      ..close();
    // Leuchten: dieselbe Form in Ultramarin, weichgezeichnet (`MaskFilter.blur`).
    canvas.drawPath(
      form,
      Paint()
        ..color = GedankengutFarben.ultramarin.withValues(alpha: 0.95)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
    canvas.drawPath(form, Paint()..color = farbe);
  }

  // Neu zeichnen nur, wenn sich die Farbe ändert.
  @override
  bool shouldRepaint(_SternMaler alt) => alt.farbe != farbe;
}

// -----------------------------------------------------------------------------
// PULSIERENDER PUNKT (4d-3, Entwurf R1 „Wird geschrieben …“)
// -----------------------------------------------------------------------------

/// Ein kleiner Ultramarin-Punkt, der langsam auf- und abglimmt – zeigt an,
/// dass gerade etwas entsteht.
///
/// NEU: `AnimationController` + `SingleTickerProviderStateMixin`
///   Ein AnimationController zählt (hier immer wieder) von 0 bis 1 und zurück.
///   Das „Mixin“ gibt ihm den Takt (einen „Ticker“, der zu jedem Bild tickt).
///   Ist in den Bedienungshilfen „Animationen entfernen“ an, steht der Punkt still.
class PulsPunkt extends StatefulWidget {
  const PulsPunkt({super.key, this.groesse = 6});

  final double groesse;

  @override
  State<PulsPunkt> createState() => _PulsPunktState();
}

class _PulsPunktState extends State<PulsPunkt> with SingleTickerProviderStateMixin {
  // Eine Hälfte des Pulses dauert 0,9 s (ganzer Puls 1,8 s wie im Entwurf).
  late final AnimationController _takt = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Bedienungshilfe „Animationen entfernen“ respektieren.
    if (MediaQuery.of(context).disableAnimations) {
      _takt.stop();
      _takt.value = 1;
    } else if (!_takt.isAnimating) {
      _takt.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _takt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // `AnimatedBuilder` baut nur den Punkt neu, wenn der Takt weiterzählt.
    return AnimatedBuilder(
      animation: _takt,
      builder: (context, _) {
        final t = Curves.easeInOut.transform(_takt.value);
        return Container(
          width: widget.groesse,
          height: widget.groesse,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: GedankengutFarben.ultramarin.withValues(alpha: 0.45 + 0.55 * t),
            boxShadow: [
              BoxShadow(
                color: GedankengutFarben.ultramarin.withValues(alpha: 0.6 + 0.4 * t),
                blurRadius: 4 + 8 * t,
              ),
            ],
          ),
        );
      },
    );
  }
}
