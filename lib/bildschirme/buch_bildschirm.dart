// =============================================================================
// buch_bildschirm.dart – Deine Einträge als Buch zum Lesen und Blättern
// =============================================================================
//
// Jeder Eintrag ist eine Buchseite. Die Seiten sind chronologisch sortiert:
// Dein ältester Eintrag ist Seite 1. Das Buch öffnet sich auf der NEUESTEN
// Seite.
//
// BLÄTTERRICHTUNG (Wunsch des Nutzers, „deutsch-intuitiv“):
//   - nach LINKS wischen  → ältere Seite (zurück in die Vergangenheit)
//   - nach RECHTS wischen → neuere Seite
//
// Oben: „Zurück“ (blau) und „Bearbeiten“ (magenta). „Bearbeiten“ öffnet die
// gerade angezeigte Seite auf der Schreibseite.
//
// AUSSEHEN (Gesamtentwurf J): Punktraster, eine „Papierseite“ mit
// Magenta-Kante, Kapitelzeile, kursiver Titel, Ornament, leuchtende
// Initiale über zwei Zeilen, Fußzeile mit Seitenzahl.
//
// ORDNUNG (Phase 2e): Das Buch ist die GEORDNETE Fassung – erst Kapitel eins
// mit seinen Seiten, dann Kapitel zwei … und am Ende die „Losen Blätter“
// (Einträge ohne Kapitel). Die Logik dazu steckt in `daten/buch_ordnung.dart`.
// Pro Seite gilt:
//   - Kapitelzeile: „KAPITEL ZWEI · PRÜFUNGSZEIT“ oder „LOSE BLÄTTER“,
//   - Titel: der Titel des Eintrags – ohne Titel das Datum,
//   - Text: die Buch-Fassung – ohne (aktuelle) Buch-Fassung die Rohfassung.
//
// BUCH-FASSUNG (4d-3, gewählte Entwürfe P3 + Q3 + R1):
//   - P3: Ein „⁂“ im Buchtext wird zum Sternenstaub-Ornament (drei Sterne);
//     ein Hinweis des Buch-Helfers steht dezent unter dem Text.
//   - Q3: Rechts in der Fußzeile schaltet „ROH ⇄“ / „BUCH ⇄“ zwischen Buch-
//     und Rohfassung um (gilt für das ganze Buch, solange es offen ist); die
//     Uhrzeit rückt dafür links zum Datum.
//   - R1: Fehlt die Buch-Fassung noch (oder ist sie veraltet, weil du danach
//     weitergeschrieben hast), zeigt die Seite den Rohtext und unter dem
//     Ornament einen pulsierenden Punkt mit „WIRD GESCHRIEBEN …“.
//
// SEITE EINORDNEN (4e-3, Entwurf U1): Kapitelzeile oder Titel antippen
// öffnet ein Blatt, in dem du Titel und Kapitel der Seite änderst (siehe
// `seite_einordnen.dart`). Wandert die Seite dadurch an eine andere Stelle
// im Buch, blättert das Buch mit – du bleibst auf DEINER Seite.
//
// NEU IN DIESER DATEI: `PageView`
//   Ein Widget, das seine Kinder als „Seiten“ nebeneinander anordnet, zwischen
//   denen man wischen kann – genau richtig für ein Buch. Ein `PageController`
//   steuert, welche Seite angezeigt wird (z. B. beim Öffnen die letzte).
// =============================================================================

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../daten/buch_ordnung.dart';
import '../daten/datenbank.dart';
import '../design/farben.dart';
import '../design/initialen_text.dart';
import '../design/leuchtlinien.dart';
import '../design/neon_knopf.dart';
import '../design/punktraster.dart';
import '../design/schriften.dart';
import '../ki/buch_werkstatt.dart';
// Das Inhaltsverzeichnis (über „☰ MEIN BUCH“).
import 'inhalt_bildschirm.dart';
// Das Blatt „Seite einordnen“ (Titel/Kapitel antippen).
import 'seite_einordnen.dart';
// Gefühlszeile unter dem Titel (Phase 3a).
import 'gefuehl_blatt.dart' show GefuehlAnzeige;
// Roh-Ansicht von Einträgen mit Leitfragen (Phase 3b, Entwurf AF1).
import '../daten/schreibmodi.dart' show modusLesen, rueckblickLesen, rueckblickAnfang;
import 'modus_schreibfeld.dart' show ModusRohText, rueckblickBeschriftung;

/// Datum und Uhrzeit kurz für die Fußzeile mit Umschalter (Entwurf Q3),
/// z. B. „29. Nov · 22:41“ (Monatsabkürzung ohne Punkt).
String fusszeileKurz(DateTime datum) {
  final monat = DateFormat('MMM', 'de_DE').format(datum).replaceAll('.', '');
  final uhrzeit = DateFormat('HH:mm', 'de_DE').format(datum);
  return '${datum.day}. $monat · $uhrzeit';
}

/// Der Buch-Bildschirm.
///
/// Gibt beim Schließen über „Bearbeiten“ die id der angezeigten Seite zurück
/// (sonst `null`).
class BuchBildschirm extends StatefulWidget {
  const BuchBildschirm({
    super.key,
    required this.datenbank,
    this.werkstatt,
    this.startEintragId,
  });

  /// Auf welcher Seite das Buch öffnet: die des Eintrags mit dieser id
  /// („IM BUCH ›“ in der Übersicht). `null` = neuester Eintrag.
  final int? startEintragId;

  /// Die Datenbank, aus der die Einträge gelesen werden.
  final GedankengutDatenbank datenbank;

  /// Die Buch-Werkstatt – nur dafür, ob „Wird geschrieben …“ gezeigt wird.
  /// `null` (z. B. in Tests ohne Buch-Helfer) = nie anzeigen.
  final BuchWerkstatt? werkstatt;

  /// Schalter: Blocksatz (`true`) oder linksbündig (`false`).
  ///
  /// Entscheidung nach dem Test auf dem Pixel: LINKSBÜNDIG. Grund: Flutter
  /// trennt keine Wörter, daher erzeugt Blocksatz auf schmalen Seiten
  /// ungleichmäßige Wortabstände. (Blocksatz + Silbentrennung ist eine Idee
  /// für später.)
  static const bool blocksatz = false;

  /// Perspektive des 3D-Umblätterns: Je größer, desto stärker wirkt die
  /// räumliche Tiefe (kleine Werte wie 0,001 sind üblich).
  static const double perspektive = 0.0012;

  @override
  State<BuchBildschirm> createState() => _BuchBildschirmState();
}

class _BuchBildschirmState extends State<BuchBildschirm> {
  /// Alle Einträge (die Datenbank liefert sie neueste zuerst; die Ordnung
  /// fürs Buch übernimmt `buchSeitenOrdnen`).
  late final Stream<List<Eintrag>> _eintraege;

  /// Alle Kapitel. Wir beobachten sie, damit sich das Buch sofort anpasst,
  /// wenn Kapitel dazukommen (später durch die KI).
  late final Stream<List<Kapitel>> _kapitel;

  /// Steuert das Blättern. Wird erst erzeugt, wenn die Einträge geladen sind –
  /// denn erst dann wissen wir, welche Seite die neueste ist.
  PageController? _seitenSteuerung;

  /// Die Seiten in Buch-Reihenfolge (nach Kapiteln) – für „Bearbeiten“.
  List<BuchSeite> _seiten = const [];

  /// Index der gerade angezeigten Seite (0 = Seite 1).
  int _aktuelleSeite = 0;

  /// Der Eintrag auf der gerade angezeigten Seite. Damit findet das Buch
  /// „deine“ Seite wieder, wenn sich die Reihenfolge ändert (z. B. weil die
  /// Seite in ein anderes Kapitel kommt).
  int? _aktuelleEintragId;

  /// `true` = Rohfassung statt Buch-Fassung zeigen (Umschalter in der
  /// Fußzeile). Gilt für alle Seiten, solange das Buch offen ist.
  bool _rohAnsicht = false;

  @override
  void initState() {
    super.initState();
    _eintraege = widget.datenbank.alleEintraegeBeobachten();
    _kapitel = widget.datenbank.alleKapitelBeobachten();
  }

  @override
  void dispose() {
    // Der PageController muss aufgeräumt werden (gibt Speicher frei).
    _seitenSteuerung?.dispose();
    super.dispose();
  }

  /// „Bearbeiten“: Buch schließen und die id der aktuellen Seite zurückgeben.
  void _bearbeiten() {
    if (_seiten.isEmpty) return;
    Navigator.of(context).pop(_seiten[_aktuelleSeite].eintrag.id);
  }

  /// Nach jeder Änderung an Einträgen oder Kapiteln: Steht „deine“ Seite
  /// jetzt an einer anderen Stelle, blättert das Buch direkt dorthin.
  /// Gibt es sie nicht mehr (gelöscht), bleibt das Buch an einer gültigen
  /// Stelle.
  void _seiteNachverfolgen() {
    final id = _aktuelleEintragId;
    final neu = id == null ? null : indexVonEintrag(_seiten, id);
    if (neu == null) {
      _aktuelleSeite = _aktuelleSeite.clamp(0, _seiten.length - 1);
      _aktuelleEintragId = _seiten[_aktuelleSeite].eintrag.id;
      return;
    }
    if (neu == _aktuelleSeite) return;
    _aktuelleSeite = neu;
    // Springen geht erst NACH dem Aufbau (während des Aufbaus darf sich der
    // PageController nicht bewegen).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final steuerung = _seitenSteuerung;
      if (!mounted || steuerung == null || !steuerung.hasClients) return;
      if (_aktuelleSeite < _seiten.length) steuerung.jumpToPage(_aktuelleSeite);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: Punktraster()),
          SafeArea(
            child: Column(
              children: [
                _kopfzeile(),
                Expanded(
                  // Zwei verschachtelte StreamBuilder: außen die Kapitel,
                  // innen die Einträge. Ändert sich eines von beiden, wird
                  // das Buch neu geordnet.
                  child: StreamBuilder<List<Kapitel>>(
                    stream: _kapitel,
                    builder: (context, kapitelSnapshot) =>
                        StreamBuilder<List<Eintrag>>(
                          stream: _eintraege,
                          builder: (context, snapshot) {
                            if (!snapshot.hasData || !kapitelSnapshot.hasData) {
                              return const SizedBox.shrink();
                            }

                            // Buch-Reihenfolge: nach Kapiteln, dann lose Blätter.
                            _seiten = buchSeitenOrdnen(
                              snapshot.data!,
                              kapitelSnapshot.data!,
                            );
                            if (_seiten.isEmpty) return const SizedBox.shrink();

                            // Beim ersten Mal: auf der Seite des NEUESTEN Eintrags
                            // öffnen – egal, in welchem Kapitel er steht.
                            // („IM BUCH ›“: auf der Seite DIESES Eintrags.)
                            if (_seitenSteuerung == null) {
                              final start = widget.startEintragId;
                              _aktuelleSeite =
                                  (start == null
                                      ? null
                                      : indexVonEintrag(_seiten, start)) ??
                                  indexDesNeuestenEintrags(_seiten);
                              _seitenSteuerung = PageController(
                                initialPage: _aktuelleSeite,
                              );
                              _aktuelleEintragId =
                                  _seiten[_aktuelleSeite].eintrag.id;
                            } else {
                              _seiteNachverfolgen();
                            }

                            return PageView.builder(
                              controller: _seitenSteuerung,
                              // `reverse: true` spiegelt die Anordnung: Die nächste
                              // (neuere) Seite liegt LINKS, die ältere RECHTS.
                              // Dadurch gilt: Finger nach rechts → neuere Seite,
                              // Finger nach links → ältere Seite.
                              reverse: true,
                              itemCount: _seiten.length,
                              // Merken, welche Seite gerade sichtbar ist.
                              onPageChanged: (index) {
                                _aktuelleSeite = index;
                                _aktuelleEintragId = _seiten[index].eintrag.id;
                              },
                              // Baut nur die sichtbaren Seiten (spart Speicher).
                              // `AnimatedBuilder` baut die Seite bei JEDER
                              // Bewegung des Fingers neu ein – so kann sie sich
                              // passend zur Wischbewegung drehen (Umblättern).
                              itemBuilder: (context, index) => AnimatedBuilder(
                                animation: _seitenSteuerung!,
                                // Die Seite selbst wird nur EINMAL gebaut und als
                                // `child` weitergereicht – nur die Drehung ändert
                                // sich. Das hält die Animation flüssig.
                                child: _seite(
                                  _seiten[index],
                                  seitenzahl: index + 1,
                                ),
                                builder: (context, seite) =>
                                    _umblaettern(index: index, seite: seite!),
                              ),
                            );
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

  /// Das 3D-Umblättern: verwandelt das seitliche Wischen in ein Umblättern
  /// um den Buchrücken (linker Rand).
  ///
  /// SO FUNKTIONIERT ES:
  /// Ein `PageView` schiebt Seiten normalerweise nur seitlich. Wir lesen
  /// aus, wie weit jede Seite gerade von der Bildschirmmitte entfernt ist
  /// ([abstand]: 0 = sichtbar, +1 = die nächst NEUERE Seite, −1 = die nächst
  /// ÄLTERE; wegen `reverse: true` liegt die neuere links, die ältere rechts),
  /// und:
  ///   1. HEBEN das seitliche Verschieben auf (`Transform.translate`) –
  ///      die Seiten liegen also aufeinander wie in einem Buch.
  ///   2. DREHEN die neuere Seite um ihren linken Rand (den Buchrücken,
  ///      `rotateY`): Bei 1 steht sie senkrecht (unsichtbar), bei 0 liegt sie
  ///      flach. Ihre rechte Kante folgt dabei dem Finger:
  ///        - nach LINKS wischen: die aktuelle Seite hebt sich an, schwenkt
  ///          mit dem Finger nach links weg und gibt die ältere frei;
  ///        - nach RECHTS wischen: die neuere Seite schwenkt von links herein
  ///          und legt sich über die aktuelle.
  ///   3. ABDUNKELN: Die sich hebende Seite und die verdeckte Seite darunter
  ///      werden leicht dunkler – wie der Schatten einer Buchseite.
  Widget _umblaettern({required int index, required Widget seite}) {
    final steuerung = _seitenSteuerung!;

    // Aktuelle Blätter-Position (z. B. 4,3 = zwischen Seite 5 und 6).
    // Vor dem ersten Zeichnen gibt es noch keine Position → Startseite.
    final position =
        steuerung.hasClients && steuerung.position.hasContentDimensions
        ? (steuerung.page ?? index.toDouble())
        : steuerung.initialPage.toDouble();
    final abstand = (index - position).clamp(-1.0, 1.0);

    // Ruhende Seite → nichts zu tun (spart Rechenzeit).
    if (abstand == 0) return seite;

    return LayoutBuilder(
      builder: (context, grenzen) {
        // Wie dunkel wird die Seite? (0 = gar nicht, 0,55 = recht dunkel)
        final schatten = abstand > 0 ? abstand * 0.55 : -abstand * 0.35;

        Widget ergebnis = Stack(
          children: [
            seite,
            // Die Abdunklung als halbdurchsichtige schwarze Fläche darüber.
            // `IgnorePointer`: Sie fängt keine Fingertipps ab.
            Positioned.fill(
              child: IgnorePointer(
                child: ColoredBox(
                  color: const Color(0xFF000000).withValues(alpha: schatten),
                ),
              ),
            ),
          ],
        );

        // Nur die rechte (neuere) Seite dreht sich um den Buchrücken.
        if (abstand > 0) {
          ergebnis = Transform(
            // Drehpunkt: der linke Rand, in der Mitte der Höhe.
            alignment: Alignment.centerLeft,
            // Eine „Matrix“ beschreibt die Verwandlung: zuerst etwas
            // Perspektive (Tiefe), dann die Drehung um die senkrechte Achse.
            // Winkel im Bogenmaß: π/2 ≈ 1,5708 = 90°.
            transform: Matrix4.identity()
              ..setEntry(3, 2, BuchBildschirm.perspektive)
              ..rotateY(abstand * 1.5708),
            child: ergebnis,
          );
        }

        // Das seitliche Verschieben des PageView aufheben → Seiten liegen
        // übereinander statt nebeneinander. (Wegen `reverse: true` liegt die
        // neuere Seite um `abstand × Breite` LINKS → wir schieben sie um
        // genau so viel nach RECHTS zurück; bei der älteren umgekehrt.)
        return Transform.translate(
          offset: Offset(abstand * grenzen.maxWidth, 0),
          child: ergebnis,
        );
      },
    );
  }

  /// Kopfzeile: Zurück · „MEIN BUCH“ · Bearbeiten.
  Widget _kopfzeile() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          NeonKnopf(
            symbol: Icons.chevron_left,
            hinweis: 'Zurück',
            beiDruck: () => Navigator.of(context).pop(),
          ),
          _inhaltKnopf(),
          NeonKnopf(
            symbol: Icons.edit_outlined,
            hinweis: 'Bearbeiten',
            farbe: NeonFarbe.magenta,
            beiDruck: _bearbeiten,
          ),
        ],
      ),
    );
  }

  /// „☰ MEIN BUCH“ in der Kopfzeile: öffnet das Inhaltsverzeichnis (T3).
  /// 44 px hoch, damit es sich gut antippen lässt.
  Widget _inhaltKnopf() {
    return Tooltip(
      message: 'Inhalt',
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: _inhaltOeffnen,
        child: SizedBox(
          height: 44,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.format_list_bulleted,
                  size: 16,
                  color: GedankengutFarben.gedaempft,
                ),
                const SizedBox(width: 8),
                Text('MEIN BUCH', style: GedankengutSchriften.beschriftung),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Öffnet das Inhaltsverzeichnis und springt danach zur gewählten Seite.
  /// (Das Verzeichnis gibt die id des Eintrags zurück – seine Position im
  /// Buch kann sich durch das Verwalten der Kapitel geändert haben.)
  Future<void> _inhaltOeffnen() async {
    if (_seiten.isEmpty) return;
    final ziel = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) => InhaltBildschirm(
          datenbank: widget.datenbank,
          aktuelleEintragId: _aktuelleEintragId,
        ),
      ),
    );
    final steuerung = _seitenSteuerung;
    final index = ziel == null ? null : indexVonEintrag(_seiten, ziel);
    if (!mounted ||
        index == null ||
        steuerung == null ||
        !steuerung.hasClients) {
      return;
    }
    // Direkt hinspringen (ohne über viele Seiten zu blättern).
    _aktuelleEintragId = ziel;
    steuerung.jumpToPage(index);
    setState(() => _aktuelleSeite = index);
  }

  /// „Seite einordnen“ (U1): Blatt zeigen und die Wahl speichern. Das Buch
  /// bleibt dabei auf dieser Seite, auch wenn sie in ein anderes Kapitel
  /// wandert (siehe [_seiteNachverfolgen]).
  Future<void> _einordnen(BuchSeite seite) async {
    final wahl = await seiteEinordnenZeigen(
      context,
      eintrag: seite.eintrag,
      kapitel: kapitelMitSeiten(_seiten),
    );
    if (wahl == null || !mounted) return;
    _aktuelleEintragId = seite.eintrag.id;
    await widget.datenbank.seiteEinordnen(
      id: seite.eintrag.id,
      titel: wahl.titel,
      kapitelId: wahl.kapitelId,
      neuesKapitel: wahl.neuesKapitel,
    );
  }

  /// Eine Buchseite für einen Eintrag.
  Widget _seite(BuchSeite buchSeite, {required int seitenzahl}) {
    final eintrag = buchSeite.eintrag;
    final datum = eintrag.erstelltAm;

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
      // Die „Papierseite“: Papier-Farbe, feiner Rand, oben leicht abgerundet,
      // sanftes Ultramarin-Leuchten drumherum.
      child: Container(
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
              color: GedankengutFarben.ultramarin.withValues(alpha: 0.16),
              blurRadius: 28,
            ),
          ],
        ),
        child: Stack(
          children: [
            // Die Magenta-Kante links (wie der Rücken eines Buches).
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              child: Container(
                width: 2,
                color: GedankengutFarben.magenta.withValues(alpha: 0.55),
              ),
            ),
            // Der Seiteninhalt: oben der Text (scrollt bei langen Einträgen),
            // unten fest die Fußzeile mit der Seitenzahl (immer sichtbar).
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 26),
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.only(top: 34, bottom: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Kapitelzeile + Titel: zusammen antippbar →
                          // „Seite einordnen“ (U1).
                          _einordnenFlaeche(
                            buchSeite,
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Kapitelzeile, z. B. „KAPITEL EINS ·
                                // NEUANFÄNGE“ oder „LOSE BLÄTTER“.
                                Text(
                                  kapitelZeile(buchSeite),
                                  style: GedankengutSchriften
                                      .beschriftungLeuchtend,
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 14),
                                // Titel des Eintrags – ohne Titel das Datum.
                                Text(
                                  seitenTitel(eintrag),
                                  style: GedankengutSchriften.buchTitel,
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                          // Stimmung & Gefühle (Phase 3a, Entwurf Y1).
                          if (eintrag.stimmung != null ||
                              eintrag.gefuehle != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: Center(
                                child: GefuehlAnzeige(
                                  stimmung: eintrag.stimmung,
                                  gefuehle: GedankengutDatenbank.gefuehleVon(
                                    eintrag,
                                  ),
                                  groesse: 14,
                                  mittig: true,
                                ),
                              ),
                            ),
                          const SizedBox(height: 18),
                          const Ornament(),
                          ..._seitenText(eintrag),
                        ],
                      ),
                    ),
                  ),
                  _fusszeile(
                    datum,
                    seitenzahl,
                    // Umschalter nur, wenn es eine aktuelle Buch-Fassung gibt.
                    umschalter: _hatAktuelleBuchFassung(eintrag),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Macht Kapitelzeile + Titel antippbar (öffnet „Seite einordnen“), ohne
  /// das Aussehen der Seite zu verändern. Das eigene `Material` sorgt dafür,
  /// dass die Tipp-Welle ÜBER dem Papier sichtbar ist.
  Widget _einordnenFlaeche(BuchSeite seite, Widget kind) {
    return Tooltip(
      message: 'Seite einordnen',
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => _einordnen(seite),
          child: kind,
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // SEITENTEXT (4d-3)
  // ---------------------------------------------------------------------------

  /// Hat der Eintrag eine Buch-Fassung, die zum aktuellen Rohtext passt?
  static bool _hatAktuelleBuchFassung(Eintrag eintrag) =>
      eintrag.buchFassung != null &&
      !GedankengutDatenbank.buchFassungVeraltet(eintrag);

  /// Der Text unter dem Ornament – je nach Lage:
  ///   1. aktuelle Buch-Fassung, Buch-Ansicht → Buchtext (+ Hinweis),
  ///   2. aktuelle Buch-Fassung, Roh-Ansicht → Rohtext ohne Initiale,
  ///   3. keine/veraltete Buch-Fassung → Rohtext mit Initiale, darüber
  ///      „Wird geschrieben …“ (falls die Werkstatt daran arbeiten kann).
  ///
  /// Wurde der Eintrag mit Leitfragen geschrieben (Phase 3b), zeigen 2. und 3.
  /// statt des reinen Rohtexts Fragen und Antworten (Entwurf AF1, ohne
  /// Initiale).
  List<Widget> _seitenText(Eintrag eintrag) {
    final modus = modusLesen(eintrag.inhalt);
    Widget modusText(TextStyle stil) => ModusRohText(
          stand: modus!,
          textStil: stil,
          gefuehleGewaehlt: GedankengutDatenbank.gefuehleVon(eintrag).isNotEmpty,
          rueckblickTeil: rueckblickLesen(eintrag.inhalt),
        );
    if (_hatAktuelleBuchFassung(eintrag)) {
      if (_rohAnsicht) {
        final rohStil = GedankengutSchriften.fliesstext.copyWith(
          color: GedankengutFarben.textRoh,
        );
        return [
          const SizedBox(height: 22),
          if (modus != null)
            modusText(rohStil)
          else
            Text(eintrag.inhalt.trim(), style: rohStil),
        ];
      }
      return [
        const SizedBox(height: 22),
        ..._buchText(eintrag.buchFassung!),
        if (eintrag.buchHinweis case final hinweis?) _hinweis(hinweis),
      ];
    }
    return [
      _wirdGeschrieben(),
      if (modus != null)
        modusText(GedankengutSchriften.fliesstext)
      else
        InitialenText(
          text: eintrag.inhalt,
          textStil: GedankengutSchriften.fliesstext,
          initialenStil: GedankengutSchriften.initiale,
          blocksatz: BuchBildschirm.blocksatz,
        ),
    ];
  }

  /// Die Buch-Fassung: der erste Abschnitt mit leuchtender Initiale, jeder
  /// weitere nach einem Szenenwechsel-Ornament (Sternenstaub).
  List<Widget> _buchText(String buchFassung) {
    final abschnitte = buchAbschnitte(buchFassung);
    final ausrichtung = BuchBildschirm.blocksatz
        ? TextAlign.justify
        : TextAlign.start;
    return [
      for (final (i, abschnitt) in abschnitte.indexed) ...[
        if (i == 0)
          InitialenText(
            text: abschnitt,
            textStil: GedankengutSchriften.fliesstext,
            initialenStil: GedankengutSchriften.initiale,
            blocksatz: BuchBildschirm.blocksatz,
          )
        else ...[
          const SzenenOrnament(),
          // Rückblick auf eine Entscheidung (Phase 3c, Entwurf AK1): Der
          // Abschnitt beginnt mit „↺ Rückblick · 2. Januar“ → als kleine
          // Zeile in Magenta, darunter der Text.
          if (_rueckblickKopf(abschnitt) case (final datum, final rest)) ...[
            Text(
              'RÜCKBLICK · $datum'.toUpperCase(),
              textAlign: TextAlign.center,
              style: rueckblickBeschriftung.copyWith(fontSize: 9.5, letterSpacing: 2.1),
            ),
            const SizedBox(height: 8),
            Text(rest, style: GedankengutSchriften.fliesstext, textAlign: ausrichtung),
          ] else
            Text(
              abschnitt,
              style: GedankengutSchriften.fliesstext,
              textAlign: ausrichtung,
            ),
        ],
      ],
    ];
  }

  /// Beginnt [abschnitt] mit „↺ Rückblick · 2. Januar“? Dann (Datum, Rest).
  static (String, String)? _rueckblickKopf(String abschnitt) {
    if (!abschnitt.startsWith(rueckblickAnfang)) return null;
    final umbruch = abschnitt.indexOf('\n');
    if (umbruch < 0) return null;
    final datum = abschnitt.substring(rueckblickAnfang.length, umbruch).trim();
    final rest = abschnitt.substring(umbruch + 1).trim();
    if (datum.isEmpty || rest.isEmpty) return null;
    return (datum, rest);
  }

  /// Der Hinweis des Buch-Helfers (z. B. was weggelassen wurde): klein,
  /// kursiv, gedämpft, mit einem leuchtenden Punkt davor (Entwurf P3).
  Widget _hinweis(String hinweis) {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 7),
            child: Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: GedankengutFarben.ultramarinMittel,
                boxShadow: GedankengutFarben.flaechenLeuchten(
                  GedankengutFarben.ultramarin,
                  radius: 6,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              hinweis,
              style: GedankengutSchriften.playfairStil(
                groesse: 13,
                kursiv: true,
                zeilenhoehe: 1.5,
                farbe: GedankengutFarben.gedaempft,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// „Wird geschrieben …“ mit pulsierendem Punkt (Entwurf R1) – nur, wenn die
  /// Werkstatt den Eintrag auch wirklich schreiben kann (Buch-Helfer
  /// eingerichtet, Schlüssel richtig). Sonst nur der übliche Abstand.
  Widget _wirdGeschrieben() {
    final werkstatt = widget.werkstatt;
    const nurAbstand = SizedBox(height: 22);
    if (werkstatt == null) return nurAbstand;
    return ValueListenableBuilder<String?>(
      valueListenable: werkstatt.problem,
      builder: (context, problem, _) {
        if (problem == 'kein_zugang' || problem == 'nicht_angemeldet') {
          return nurAbstand;
        }
        return Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 18),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const PulsPunkt(),
              const SizedBox(width: 10),
              Text(
                'WIRD GESCHRIEBEN …',
                style: GedankengutSchriften.beschriftungLeuchtend,
              ),
            ],
          ),
        );
      },
    );
  }

  /// Fußzeile einer Seite.
  ///
  /// - Ohne [umschalter]: Datum · Seitenzahl · Uhrzeit.
  /// - Mit [umschalter] (Entwurf Q3): „29. Nov · 22:41“ · Seitenzahl ·
  ///   „ROH ⇄“ bzw. „BUCH ⇄“ zum Umschalten.
  Widget _fusszeile(DateTime datum, int seitenzahl, {bool umschalter = false}) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        0,
        umschalter ? 4 : 16,
        0,
        umschalter ? 10 : 22,
      ),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: GedankengutFarben.linie)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              umschalter
                  ? fusszeileKurz(datum)
                  : DateFormat('d. MMMM y', 'de_DE').format(datum),
              style: GedankengutSchriften.fusszeile,
            ),
          ),
          Text(
            '— $seitenzahl —',
            style: GedankengutSchriften.fusszeile.copyWith(
              fontSize: 15,
              color: GedankengutFarben.text,
            ),
          ),
          Expanded(
            child: umschalter
                ? Align(
                    alignment: Alignment.centerRight,
                    child: _rohUmschalter(),
                  )
                : Text(
                    DateFormat('HH:mm', 'de_DE').format(datum),
                    style: GedankengutSchriften.fusszeile,
                    textAlign: TextAlign.end,
                  ),
          ),
        ],
      ),
    );
  }

  /// „ROH ⇄“ / „BUCH ⇄“: schaltet zwischen Roh- und Buch-Fassung um.
  /// 44 px hoch, damit er sich gut antippen lässt.
  Widget _rohUmschalter() {
    return Tooltip(
      message: _rohAnsicht ? 'Buch-Fassung zeigen' : 'Rohfassung zeigen',
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => setState(() => _rohAnsicht = !_rohAnsicht),
        child: SizedBox(
          height: 44,
          child: Padding(
            padding: const EdgeInsets.only(left: 10),
            child: Center(
              widthFactor: 1,
              child: Text(
                _rohAnsicht ? 'BUCH ⇄' : 'ROH ⇄',
                style: GedankengutSchriften.beschriftungLeuchtend,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
