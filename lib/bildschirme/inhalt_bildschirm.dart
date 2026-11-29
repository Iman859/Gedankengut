// =============================================================================
// inhalt_bildschirm.dart – Das Inhaltsverzeichnis des Buches (Entwurf T3)
// =============================================================================
//
// Geöffnet über „☰ MEIN BUCH“ oben auf der Buchseite. Zeigt alle Kapitel mit
// der Zahl ihrer Seiten. Ein Kapitel antippen = auf-/zuklappen; eine Seite
// antippen = das Buch springt genau dorthin. Beim Öffnen ist das Kapitel
// aufgeklappt, in dem du gerade liest; deine Seite trägt einen Leuchtpunkt.
//
// Jede Zeile hat bewusst nur EINE Aufgabe – so landet man nie versehentlich
// irgendwo.
//
// Ergebnis: Beim Schließen über eine Seite gibt der Bildschirm deren Index
// (0 = Seite 1) zurück, sonst `null`.
// =============================================================================

import 'package:material_ui/material_ui.dart';

import '../daten/buch_ordnung.dart';
import '../design/farben.dart';
import '../design/neon_knopf.dart';
import '../design/punktraster.dart';
import '../design/schriften.dart';

class InhaltBildschirm extends StatefulWidget {
  const InhaltBildschirm({
    super.key,
    required this.seiten,
    required this.aktuelleSeite,
  });

  /// Alle Seiten des Buches in Buch-Reihenfolge.
  final List<BuchSeite> seiten;

  /// Index der Seite, auf der du gerade bist.
  final int aktuelleSeite;

  @override
  State<InhaltBildschirm> createState() => _InhaltBildschirmState();
}

class _InhaltBildschirmState extends State<InhaltBildschirm> {
  late final List<InhaltsKapitel> _kapitel = inhaltsKapitelBilden(
    widget.seiten,
  );

  /// Welche Kapitel aufgeklappt sind (Position in [_kapitel]).
  late final Set<int> _offen = {
    for (final (i, k) in _kapitel.indexed)
      if (k.seiten.any((s) => s.index == widget.aktuelleSeite)) i,
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: Punktraster()),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      NeonKnopf(
                        symbol: Icons.chevron_left,
                        hinweis: 'Zurück',
                        beiDruck: () => Navigator.of(context).pop(),
                      ),
                      Text(
                        'MEIN BUCH',
                        style: GedankengutSchriften.beschriftung,
                      ),
                      const SizedBox(width: 44),
                    ],
                  ),
                ),
                Expanded(child: _blatt()),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Das „Papier“ – wie eine Buchseite (gleiche Farbe, Kante, Leuchten).
  Widget _blatt() {
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 12, 18, 0),
      decoration: BoxDecoration(
        color: GedankengutFarben.papier,
        border: const Border(
          top: BorderSide(color: GedankengutFarben.linie),
          left: BorderSide(color: GedankengutFarben.linie),
          right: BorderSide(color: GedankengutFarben.linie),
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
        boxShadow: [
          BoxShadow(
            color: GedankengutFarben.ultramarin.withValues(alpha: 0.14),
            blurRadius: 28,
          ),
        ],
      ),
      child: Stack(
        children: [
          // Magenta-Kante links wie auf der Buchseite.
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            child: Container(
              width: 2,
              color: GedankengutFarben.magenta.withValues(alpha: 0.55),
            ),
          ),
          ListView(
            padding: const EdgeInsets.fromLTRB(26, 26, 26, 24),
            children: [
              Text(
                'Inhalt',
                style: GedankengutSchriften.buchTitel,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              for (final (i, kapitel) in _kapitel.indexed) ...[
                _kapitelZeile(i, kapitel),
                if (_offen.contains(i))
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Column(
                      children: [
                        for (final s in kapitel.seiten)
                          _seitenZeile(s.index, s.seite),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  /// Kopf eines Kapitels: „KAPITEL EINS“ + Name, rechts „3 SEITEN“ + Pfeil.
  /// Antippen klappt das Kapitel auf bzw. zu.
  Widget _kapitelZeile(int position, InhaltsKapitel kapitel) {
    final offen = _offen.contains(position);
    final anzahl = kapitel.seiten.length;
    return Semantics(
      button: true,
      expanded: offen,
      child: InkWell(
        onTap: () => setState(
          () => offen ? _offen.remove(position) : _offen.add(position),
        ),
        child: Container(
          margin: const EdgeInsets.only(top: 10),
          constraints: const BoxConstraints(minHeight: 56),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: GedankengutFarben.linie)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (kapitel.nummerZeile.isNotEmpty) ...[
                        Text(
                          kapitel.nummerZeile,
                          style: GedankengutSchriften.beschriftungLeuchtend,
                        ),
                        const SizedBox(height: 4),
                      ],
                      Text(
                        kapitel.name,
                        style: GedankengutSchriften.bodoniStil(
                          groesse: 22,
                          kursiv: true,
                          zeilenhoehe: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 8, left: 10),
                child: Row(
                  children: [
                    Text(
                      anzahl == 1 ? '1 SEITE' : '$anzahl SEITEN',
                      style: GedankengutSchriften.beschriftung,
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      offen
                          ? Icons.keyboard_arrow_up
                          : Icons.keyboard_arrow_down,
                      size: 18,
                      color: GedankengutFarben.ultramarinHell,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Eine Seite: Leuchtpunkt (wenn aktuell) · Titel · Punktlinie · Seitenzahl.
  /// Antippen = Inhaltsverzeichnis schließen und im Buch dorthin springen.
  Widget _seitenZeile(int index, BuchSeite seite) {
    final aktuell = index == widget.aktuelleSeite;
    return InkWell(
      onTap: () => Navigator.of(context).pop(index),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: aktuell
                  ? BoxDecoration(
                      shape: BoxShape.circle,
                      color: GedankengutFarben.ultramarin,
                      boxShadow: GedankengutFarben.flaechenLeuchten(
                        GedankengutFarben.ultramarin,
                        radius: 8,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                seitenTitel(seite.eintrag),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GedankengutSchriften.playfairStil(
                  groesse: 16,
                  gewicht: 380,
                  farbe: aktuell
                      ? GedankengutFarben.text
                      : GedankengutFarben.textRoh,
                  leuchten: aktuell
                      ? [
                          Shadow(
                            color: GedankengutFarben.ultramarin.withValues(
                              alpha: 0.7,
                            ),
                            blurRadius: 10,
                          ),
                        ]
                      : null,
                ),
              ),
            ),
            const SizedBox(width: 10),
            // Die Punktlinie füllt den Platz bis zur Seitenzahl (wie im gedruckten Buch).
            const Expanded(
              child: SizedBox(
                height: 12,
                child: CustomPaint(painter: _Punktlinie()),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '${index + 1}',
              style: GedankengutSchriften.bodoniStil(
                groesse: 15,
                farbe: aktuell
                    ? GedankengutFarben.ultramarinHell
                    : GedankengutFarben.gedaempft,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Zeichnet eine gepunktete Linie knapp unter der Mitte (Grundlinie des Textes).
class _Punktlinie extends CustomPainter {
  const _Punktlinie();

  @override
  void paint(Canvas canvas, Size size) {
    final pinsel = Paint()..color = GedankengutFarben.linieGepunktet;
    final y = size.height - 2;
    for (var x = 0.0; x < size.width; x += 4) {
      canvas.drawCircle(Offset(x + 0.5, y), 0.6, pinsel);
    }
  }

  @override
  bool shouldRepaint(_Punktlinie alt) => false;
}
