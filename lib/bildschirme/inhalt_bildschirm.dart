// =============================================================================
// inhalt_bildschirm.dart – Das Inhaltsverzeichnis des Buches (Entwurf T3 + V1)
// =============================================================================
//
// Geöffnet über „☰ MEIN BUCH“ oben auf der Buchseite. Zeigt alle Kapitel mit
// der Zahl ihrer Seiten. Ein Kapitel antippen = auf-/zuklappen; eine Seite
// antippen = das Buch springt genau dorthin. Beim Öffnen ist das Kapitel
// aufgeklappt, in dem du gerade liest; deine Seite trägt ein Lesezeichen.
//
// Jede Zeile hat bewusst nur EINE Aufgabe – so landet man nie versehentlich
// irgendwo.
//
// KAPITEL VERWALTEN (4e-3, Entwurf V1): Rechts an jedem Kapitel öffnet „⋯“
// ein Menü mit „Umbenennen“, „Zusammenlegen mit …“ und „Kapitel löschen“
// (die Blätter dazu stehen in `kapitel_verwalten.dart`). Die „Losen Blätter“
// sind kein Kapitel und haben daher kein Menü.
//
// Das Verzeichnis beobachtet die Datenbank selbst – nach jeder Änderung ist
// es sofort auf dem neuesten Stand.
//
// Ergebnis: Beim Schließen über eine Seite gibt der Bildschirm die id ihres
// EINTRAGS zurück (nicht die Position – die kann sich durch Umsortieren
// geändert haben), sonst `null`.
// =============================================================================

import 'package:material_ui/material_ui.dart';

import '../daten/buch_ordnung.dart';
import '../daten/datenbank.dart';
import '../design/farben.dart';
import '../design/neon_knopf.dart';
import '../design/punktraster.dart';
import '../design/schriften.dart';
import 'kapitel_verwalten.dart';

/// Die drei Aktionen im Menü „⋯“ eines Kapitels.
enum _Aktion { umbenennen, zusammenlegen, loeschen }

class InhaltBildschirm extends StatefulWidget {
  const InhaltBildschirm({
    super.key,
    required this.datenbank,
    required this.aktuelleEintragId,
  });

  /// Die Datenbank – fürs Lesen und fürs Verwalten der Kapitel.
  final GedankengutDatenbank datenbank;

  /// Der Eintrag der Seite, auf der du gerade bist (trägt das Lesezeichen).
  final int? aktuelleEintragId;

  @override
  State<InhaltBildschirm> createState() => _InhaltBildschirmState();
}

class _InhaltBildschirmState extends State<InhaltBildschirm> {
  late final Stream<List<Eintrag>> _eintraege = widget.datenbank
      .alleEintraegeBeobachten();
  late final Stream<List<Kapitel>> _kapitelStrom = widget.datenbank
      .alleKapitelBeobachten();

  /// Welche Kapitel aufgeklappt sind – gemerkt über die Kapitel-id (−1 =
  /// „Lose Blätter“), damit es nach Umbenennen/Zusammenlegen stimmt.
  /// `null` = noch nicht festgelegt (beim ersten Aufbau).
  Set<int>? _offen;

  static int _schluessel(InhaltsKapitel k) => k.kapitel?.id ?? -1;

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
                Expanded(
                  child: StreamBuilder<List<Kapitel>>(
                    stream: _kapitelStrom,
                    builder: (context, kapitelSnapshot) =>
                        StreamBuilder<List<Eintrag>>(
                          stream: _eintraege,
                          builder: (context, snapshot) {
                            if (!snapshot.hasData || !kapitelSnapshot.hasData) {
                              return const SizedBox.shrink();
                            }
                            final seiten = buchSeitenOrdnen(
                              snapshot.data!,
                              kapitelSnapshot.data!,
                            );
                            final kapitel = inhaltsKapitelBilden(seiten);
                            // Beim ersten Mal: das Kapitel deiner Seite öffnen.
                            _offen ??= {
                              for (final k in kapitel)
                                if (k.seiten.any(
                                  (s) =>
                                      s.seite.eintrag.id ==
                                      widget.aktuelleEintragId,
                                ))
                                  _schluessel(k),
                            };
                            return _blatt(kapitel, kapitelMitSeiten(seiten));
                          },
                        ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Das „Papier“ – wie eine Buchseite (gleiche Farbe, Kante, Leuchten).
  Widget _blatt(
    List<InhaltsKapitel> kapitelListe,
    List<KapitelMitSeiten> alleKapitel,
  ) {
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
              for (final kapitel in kapitelListe) ...[
                _kapitelZeile(kapitel, alleKapitel),
                if (_offen!.contains(_schluessel(kapitel)))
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

  /// Kopf eines Kapitels: „KAPITEL EINS“ + Name, rechts „3 SEITEN“ + Pfeil
  /// (+ „⋯“ bei echten Kapiteln). Antippen klappt das Kapitel auf bzw. zu.
  Widget _kapitelZeile(
    InhaltsKapitel kapitel,
    List<KapitelMitSeiten> alleKapitel,
  ) {
    final schluessel = _schluessel(kapitel);
    final offen = _offen!.contains(schluessel);
    final anzahl = kapitel.seiten.length;
    final echt = kapitel.kapitel;
    return Semantics(
      button: true,
      expanded: offen,
      child: InkWell(
        onTap: () => setState(
          () => offen ? _offen!.remove(schluessel) : _offen!.add(schluessel),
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
                // Mit „⋯“ (44 px hoch) etwas weniger Abstand nach unten.
                padding: EdgeInsets.only(
                  bottom: echt == null ? 8 : 4,
                  left: 10,
                ),
                child: Row(
                  children: [
                    Text(
                      seitenAnzahl(anzahl),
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
                    if (echt != null)
                      _mehrKnopf((kapitel: echt, seiten: anzahl), alleKapitel),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Eine Seite: Lesezeichen (wenn aktuell) · Titel · Punktlinie · Seitenzahl.
  /// Antippen = Inhaltsverzeichnis schließen und im Buch dorthin springen.
  ///
  /// Wie im gedruckten Buch: Der Titel bekommt die GANZE Breite (lange Titel
  /// brechen um, nichts wird abgeschnitten). Die Punktlinie liegt darunter
  /// über die volle Breite und ist nur dort sichtbar, wo der Titel endet –
  /// der Titel hat dafür einen Hintergrund in Papierfarbe, der sie verdeckt.
  Widget _seitenZeile(int index, BuchSeite seite) {
    final aktuell = seite.eintrag.id == widget.aktuelleEintragId;
    final titelStil = GedankengutSchriften.playfairStil(
      groesse: 16,
      gewicht: 380,
      farbe: aktuell ? GedankengutFarben.text : GedankengutFarben.textRoh,
      leuchten: aktuell
          ? [
              Shadow(
                color: GedankengutFarben.ultramarin.withValues(alpha: 0.7),
                blurRadius: 10,
              ),
            ]
          : null,
    ).copyWith(background: Paint()..color = GedankengutFarben.papier);

    return InkWell(
      onTap: () => Navigator.of(context).pop(seite.eintrag.id),
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(vertical: 9),
        alignment: Alignment.centerLeft,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Das Lesezeichen markiert „hier bist du gerade“ (wie ein
            // Lesebändchen im Buch). Andere Zeilen halten denselben Platz
            // frei, damit alle Titel bündig untereinander stehen.
            SizedBox(
              width: 16,
              child: aktuell
                  ? Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(
                        Icons.bookmark,
                        size: 18,
                        color: GedankengutFarben.ultramarinHell,
                        semanticLabel: 'Hier bist du gerade',
                        shadows: GedankengutFarben.schriftLeuchten(
                          GedankengutFarben.ultramarin,
                          staerke: 0.8,
                        ),
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Row(
                // Seitenzahl und Punktlinie stehen auf der LETZTEN Titelzeile.
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Stack(
                      children: [
                        // Die Punktlinie über die ganze Breite, auf Höhe der Grundlinie.
                        const Positioned(
                          left: 0,
                          right: 0,
                          bottom: 3,
                          height: 4,
                          child: CustomPaint(painter: _Punktlinie()),
                        ),
                        // Der Titel darüber (zwei geschützte Leerzeichen als
                        // kleiner Abstand vor den Punkten).
                        Text(
                          '${seitenTitel(seite.eintrag)}\u00A0\u00A0',
                          style: titelStil,
                        ),
                      ],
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
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // KAPITEL VERWALTEN (Entwurf V1)
  // ---------------------------------------------------------------------------

  /// „⋯“ rechts am Kapitel: öffnet das Menü direkt darunter.
  Widget _mehrKnopf(KapitelMitSeiten kapitel, List<KapitelMitSeiten> alle) {
    final andere = [
      for (final k in alle)
        if (k.kapitel.id != kapitel.kapitel.id) k,
    ];
    return PopupMenuButton<_Aktion>(
      tooltip: 'Kapitel bearbeiten',
      position: PopupMenuPosition.under,
      // Aussehen aus dem Entwurf: Papier, Ultramarin-Rand, blaues Leuchten.
      color: GedankengutFarben.papier,
      surfaceTintColor: const Color(0x00000000),
      elevation: 14,
      shadowColor: GedankengutFarben.ultramarin.withValues(alpha: 0.6),
      menuPadding: const EdgeInsets.symmetric(vertical: 6),
      constraints: const BoxConstraints.tightFor(width: 250),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: GedankengutFarben.ultramarin.withValues(alpha: 0.7),
        ),
      ),
      onSelected: (aktion) => _ausfuehren(aktion, kapitel, alle, andere),
      itemBuilder: (_) => [
        _menueZeile(_Aktion.umbenennen, Icons.edit_outlined, 'Umbenennen'),
        _menueZeile(
          _Aktion.zusammenlegen,
          Icons.call_merge,
          'Zusammenlegen mit …',
          // Nur möglich, wenn es noch ein anderes Kapitel gibt.
          aktiv: andere.isNotEmpty,
        ),
        _menueZeile(
          _Aktion.loeschen,
          Icons.delete_outline,
          'Kapitel löschen',
          gefahr: true,
        ),
      ],
      child: const SizedBox(
        width: 44,
        height: 44,
        child: Icon(
          Icons.more_horiz,
          size: 20,
          color: GedankengutFarben.ultramarinHell,
        ),
      ),
    );
  }

  /// Eine Zeile im Menü: Symbol + Text (Löschen in Magenta).
  PopupMenuItem<_Aktion> _menueZeile(
    _Aktion aktion,
    IconData symbol,
    String text, {
    bool gefahr = false,
    bool aktiv = true,
  }) {
    final farbe = !aktiv
        ? GedankengutFarben.gedaempft
        : gefahr
        ? GedankengutFarben.magentaHell
        : GedankengutFarben.text;
    return PopupMenuItem<_Aktion>(
      value: aktion,
      enabled: aktiv,
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Icon(symbol, size: 18, color: farbe),
          const SizedBox(width: 12),
          // `Expanded`: Bei großer Systemschrift bricht der Text um, statt
          // über den Rand des Menüs zu laufen.
          Expanded(
            child: Text(
              text,
              style: GedankengutSchriften.playfairStil(
                groesse: 16,
                farbe: farbe,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Führt die gewählte Aktion aus (jeweils mit eigenem Blatt).
  Future<void> _ausfuehren(
    _Aktion aktion,
    KapitelMitSeiten kapitel,
    List<KapitelMitSeiten> alle,
    List<KapitelMitSeiten> andere,
  ) async {
    final db = widget.datenbank;
    switch (aktion) {
      case _Aktion.umbenennen:
        await kapitelUmbenennenZeigen(
          context,
          datenbank: db,
          kapitel: kapitel,
          alle: alle,
        );
      case _Aktion.zusammenlegen:
        final ziel = await kapitelZusammenlegenZeigen(
          context,
          datenbank: db,
          kapitel: kapitel,
          andere: andere,
        );
        // War das alte Kapitel aufgeklappt, klappt das Ziel auf – so sieht
        // man die Seiten gleich an ihrem neuen Platz.
        if (ziel != null && mounted && _offen!.remove(kapitel.kapitel.id)) {
          setState(() => _offen!.add(ziel));
        }
      case _Aktion.loeschen:
        await kapitelLoeschenZeigen(context, datenbank: db, kapitel: kapitel);
    }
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
