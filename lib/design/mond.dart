// =============================================================================
// mond.dart – Die Mondphase als Zeichen für die Stimmung (Phase 3a)
// =============================================================================
//
// 5 Stufen wie im Entwurf: Neumond (0 = sehr schwer) → zunehmender Mond →
// Vollmond (4 = sehr gut). Passt zum Nachthimmel der App.
//
// So wird gezeichnet: ein heller Kreis, von dem ein gleich großer, nach links
// verschobener Kreis „abgezogen“ wird (`PathOperation.difference`) – je
// weiter verschoben, desto voller der Mond. Der dunkle Teil bleibt also
// wirklich durchsichtig, egal auf welchem Hintergrund.
//
// [Mond.leer] ist der Knopf in der Fußzeile, solange nichts gewählt ist: ein
// dünner, leuchtender Kreis (Entwurf W2b). Sind nur Gefühle gewählt (keine
// Stimmung), zeigt [Mond.nurGefuehle] den Kreis mit einem kleinen Punkt.
// =============================================================================

import 'package:material_ui/material_ui.dart';

import 'farben.dart';

class Mond extends StatelessWidget {
  /// Eine Mondphase 0–4. [leuchtend] = gewählt/hervorgehoben.
  const Mond({super.key, required int this.stufe, this.groesse = 22, this.leuchtend = false})
    : _punkt = false;

  /// Leerer Kreis (noch nichts gewählt) – leuchtet dezent.
  const Mond.leer({super.key, this.groesse = 18})
    : stufe = null,
      leuchtend = true,
      _punkt = false;

  /// Kreis mit Punkt: Gefühle gewählt, aber keine Stimmung.
  const Mond.nurGefuehle({super.key, this.groesse = 18})
    : stufe = null,
      leuchtend = true,
      _punkt = true;

  final int? stufe;
  final double groesse;
  final bool leuchtend;
  final bool _punkt;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(groesse),
        painter: _MondMaler(stufe: stufe, leuchtend: leuchtend, punkt: _punkt),
      ),
    );
  }
}

class _MondMaler extends CustomPainter {
  const _MondMaler({required this.stufe, required this.leuchtend, required this.punkt});

  final int? stufe;
  final bool leuchtend;
  final bool punkt;

  @override
  void paint(Canvas canvas, Size size) {
    // Wie im Entwurf: viewBox 24, Radius 10 → auf die echte Größe umrechnen.
    final k = size.width / 24;
    final mitte = Offset(12 * k, 12 * k);
    final r = (stufe == null ? 9 : 10) * k;
    final hell = leuchtend ? GedankengutFarben.sternHell : GedankengutFarben.gedaempft;

    // Leuchten (weicher Schein dahinter).
    if (leuchtend) {
      canvas.drawCircle(
        mitte,
        r,
        Paint()
          ..color = GedankengutFarben.ultramarin.withValues(alpha: stufe == null ? 0.55 : 0.8)
          ..maskFilter = const MaskFilter.blur(BlurStyle.outer, 5),
      );
    }

    final s = stufe;
    if (s != null) {
      final kreis = Path()..addOval(Rect.fromCircle(center: mitte, radius: r));
      final schattenX = (12 - (s / 4) * 2.3 * 10) * k;
      final schatten = Path()
        ..addOval(Rect.fromCircle(center: Offset(schattenX, mitte.dy), radius: r));
      final lichtTeil = Path.combine(PathOperation.difference, kreis, schatten);
      canvas.drawPath(lichtTeil, Paint()..color = hell);
      // Neumond gewählt: ganz leicht gefüllt, damit er sich vom leeren
      // Knopf unterscheidet.
      if (s == 0 && leuchtend) {
        canvas.drawCircle(
          mitte,
          r,
          Paint()..color = GedankengutFarben.ultramarin.withValues(alpha: 0.25),
        );
      }
    }

    // Umriss.
    canvas.drawCircle(
      mitte,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (stufe == null ? 1.2 : 1) * k
        ..color = stufe == null ? GedankengutFarben.ultramarinHell : hell,
    );

    if (punkt) {
      canvas.drawCircle(mitte, 2.4 * k, Paint()..color = GedankengutFarben.ultramarinHell);
    }
  }

  @override
  bool shouldRepaint(_MondMaler alt) =>
      alt.stufe != stufe || alt.leuchtend != leuchtend || alt.punkt != punkt;
}
