// =============================================================================
// eintraege_bildschirm.dart – Die Übersicht aller Einträge
// =============================================================================
//
// Zeigt alle Einträge, die neuesten oben, nach MONATEN gruppiert. Von hier
// aus kannst du:
//   - einen Eintrag ANTIPPEN → er öffnet sich auf der Schreibseite,
//   - einen Eintrag nach LINKS WISCHEN → löschen (mit Sicherheitsabfrage).
//
// AUSSEHEN (Design „Neon-Eleganz“, Phase 2c):
//   Punktraster im Hintergrund, Buchrücken-Linie, Neon-Knopf „Zurück“, Titel
//   in Bodoni kursiv, leuchtende Monatsüberschriften, Karten mit großer
//   Tageszahl – der neueste Eintrag mit Leuchtrand.
//
// WICHTIGE BAUSTEINE IN DIESER DATEI:
//   - `StreamBuilder`: Ein Widget, das einen Stream „abonniert“ und sich
//     automatisch neu zeichnet, sobald neue Daten kommen. Wird ein Eintrag
//     gelöscht, verschwindet er dadurch von selbst aus der Liste.
//   - `Navigator`: Flutters „Bildschirm-Stapel“. Neue Bildschirme werden
//     oben auf den Stapel gelegt (`push`), mit `pop` wird der oberste wieder
//     entfernt – dabei kann man ein Ergebnis zurückgeben. Wir geben die id
//     des angetippten Eintrags an die Schreibseite zurück.
//   - `Dismissible`: Macht ein Listenelement „wegwischbar“.
// =============================================================================

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../daten/datenbank.dart';
import '../daten/schreibmodi.dart';
import '../ki/buch_werkstatt.dart';
import '../design/farben.dart';
import '../design/leuchtlinien.dart';
import '../design/neon_knopf.dart';
import '../design/punktraster.dart';
import '../design/schriften.dart';
// Die Buchseite (wird über „Als Buch lesen“ geöffnet).
import 'buch_bildschirm.dart';
// Gefühlszeile auf der Karte (Phase 3a).
import 'gefuehl_blatt.dart' show GefuehlAnzeige;
import 'modus_schreibfeld.dart' show rueckblickBeschriftung;
// Verbindung zum Buch-Helfer (Zahnrad oben rechts).
import 'helfer_bildschirm.dart';

// -----------------------------------------------------------------------------
// HILFSFUNKTIONEN (rein rechnerisch, ohne Oberfläche – daher leicht testbar)
// -----------------------------------------------------------------------------

/// Eine Monatsgruppe: der Monat und alle Einträge daraus.
///
/// `typedef` gibt einem Typ einen eigenen Namen. Hier ist es ein „Record“ –
/// ein kleines Paket aus zwei benannten Werten, ohne eigene Klasse.
typedef MonatsGruppe = ({DateTime monat, List<Eintrag> eintraege});

/// Teilt eine (neueste zuerst sortierte) Liste von Einträgen in Monate auf.
///
/// Beispiel: Einträge vom 25.11., 24.11. und 30.10. ergeben zwei Gruppen:
/// November (2 Einträge) und Oktober (1 Eintrag). Die Reihenfolge bleibt.
List<MonatsGruppe> monateGruppieren(List<Eintrag> eintraege) {
  final gruppen = <MonatsGruppe>[];
  for (final eintrag in eintraege) {
    // Der Monat eines Eintrags = 1. Tag seines Monats (Tag/Uhrzeit egal).
    final monat = DateTime(eintrag.erstelltAm.year, eintrag.erstelltAm.month);
    // Gehört der Eintrag zum selben Monat wie die letzte Gruppe? Dann dazu,
    // sonst eine neue Gruppe beginnen.
    if (gruppen.isNotEmpty && gruppen.last.monat == monat) {
      gruppen.last.eintraege.add(eintrag);
    } else {
      gruppen.add((monat: monat, eintraege: [eintrag]));
    }
  }
  return gruppen;
}

/// Baut die Zeile unter dem Titel, z. B. „12 SEITEN · SEIT NOVEMBER“.
///
/// Die Jahreszahl wird nur angehängt, wenn der älteste Eintrag aus einem
/// anderen Jahr stammt als der neueste (z. B. „SEIT DEZEMBER 2025“).
/// Erwartet die Einträge neueste zuerst (wie sie aus der Datenbank kommen).
String uebersichtUntertitel(List<Eintrag> eintraege) {
  if (eintraege.isEmpty) return '';
  final anzahl = eintraege.length;
  final seiten = anzahl == 1 ? '1 SEITE' : '$anzahl SEITEN';

  final neuester = eintraege.first.erstelltAm;
  final aeltester = eintraege.last.erstelltAm;
  final format = aeltester.year == neuester.year ? 'MMMM' : 'MMMM y';
  final seit = DateFormat(format, 'de_DE').format(aeltester).toUpperCase();

  return '$seiten · SEIT $seit';
}

// -----------------------------------------------------------------------------
// DER BILDSCHIRM
// -----------------------------------------------------------------------------

/// Die Übersicht – ein StatefulWidget, weil sie sich ein paar Dinge merken
/// muss (den Stream und frisch weggewischte Einträge, siehe unten).
/// Ergebnis der Übersicht, wenn „Jetzt zurückschauen ›“ auf einer Karte
/// „Rückblick fällig“ getippt wurde (Phase 3c): Die Schreibseite öffnet den
/// Eintrag dann im Rückblick. (Ein einfaches Antippen einer Karte liefert wie
/// bisher nur die id.)
class RueckblickStarten {
  const RueckblickStarten(this.eintragId);

  final int eintragId;
}

/// Die Einträge, deren Rückblick fällig ist (Datum erreicht, Entscheidung
/// ohne Rückblick), der älteste Termin zuerst.
List<Eintrag> faelligeRueckblicke(List<Eintrag> eintraege, DateTime jetzt) {
  final faellig = [
    for (final e in eintraege)
      if (e.rueckblickAm case final am? when !am.isAfter(jetzt))
        if (modusLesen(e.inhalt)?.modus.id == entscheidung.id && rueckblickLesen(e.inhalt) == null) e,
  ];
  faellig.sort((a, b) => a.rueckblickAm!.compareTo(b.rueckblickAm!));
  return faellig;
}

/// „Vor einem Monat“ usw. – wie lange eine Entscheidung her ist.
String vorWieLange(DateTime damals, DateTime jetzt) {
  final tage = DateTime(jetzt.year, jetzt.month, jetzt.day)
      .difference(DateTime(damals.year, damals.month, damals.day))
      .inDays;
  if (tage <= 1) return tage == 1 ? 'Gestern' : 'Heute';
  if (tage < 7) return 'Vor $tage Tagen';
  if (tage < 14) return 'Vor einer Woche';
  if (tage < 28) return 'Vor ${tage ~/ 7} Wochen';
  final monate = (tage / 30.4).round();
  return monate <= 1 ? 'Vor einem Monat' : 'Vor $monate Monaten';
}

class EintraegeBildschirm extends StatefulWidget {
  const EintraegeBildschirm({
    super.key,
    required this.datenbank,
    this.werkstatt,
  });

  /// Die Datenbank, aus der die Einträge gelesen werden.
  final GedankengutDatenbank datenbank;

  /// Die Buch-Werkstatt (kennt auch Adresse und Schlüssel des Buch-Helfers).
  /// Ist sie `null` (z. B. in manchen Tests), wird das Zahnrad nicht angezeigt.
  final BuchWerkstatt? werkstatt;

  /// Text, der erscheint, wenn es noch keine Einträge gibt.
  static const String leerText =
      'Noch keine Einträge.\nDein Buch wartet auf seine erste Seite.';

  @override
  State<EintraegeBildschirm> createState() => _EintraegeBildschirmState();
}

class _EintraegeBildschirmState extends State<EintraegeBildschirm> {
  /// Der Stream mit allen Einträgen. Wir erzeugen ihn EINMAL in `initState`
  /// (statt in `build`), weil `build` oft aufgerufen wird und sonst jedes Mal
  /// eine neue Datenbank-Abfrage starten würde.
  late final Stream<List<Eintrag>> _eintraege;

  /// ids von Einträgen, die gerade weggewischt wurden.
  ///
  /// Warum? `Dismissible` verlangt, dass ein weggewischtes Element SOFORT aus
  /// der Liste verschwindet. Die Datenbank meldet die Löschung aber erst einen
  /// Augenblick später über den Stream. Diese Menge überbrückt die Lücke:
  /// Was hier drinsteht, blenden wir sofort aus.
  /// Ein `Set` ist eine Sammlung ohne Duplikate – ideal für „ist drin / nicht drin“.
  final Set<int> _weggewischteIds = {};

  /// Alle Kapitel – für die Kapitelzeile in jeder Karte (Entwurf S3).
  late final Stream<List<Kapitel>> _kapitel;

  @override
  void initState() {
    super.initState();
    _eintraege = widget.datenbank.alleEintraegeBeobachten();
    _kapitel = widget.datenbank.alleKapitelBeobachten();
  }

  /// Zeigt die Sicherheitsabfrage vor dem Löschen.
  /// Gibt `true` zurück, wenn wirklich gelöscht werden soll.
  /// (Das Aussehen des Dialogs kommt aus dem Theme, siehe thema.dart.)
  Future<bool> _loeschenBestaetigen() async {
    // `showDialog` öffnet ein Dialogfenster über dem Bildschirm und wartet,
    // bis es geschlossen wird. Der Wert, der beim Schließen an `pop`
    // übergeben wird, ist das Ergebnis.
    final bestaetigt = await showDialog<bool>(
      context: context,
      // `dialogContext` ist der Kontext INNERHALB des Dialogs – mit ihm
      // schließen wir genau den Dialog (und nicht die ganze Übersicht).
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eintrag löschen?'),
        content: const Text('Das kann nicht rückgängig gemacht werden.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Abbrechen'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Löschen'),
          ),
        ],
      ),
    );
    // Wird der Dialog anders geschlossen (z. B. daneben tippen), kommt `null`
    // zurück – das werten wir als „nicht löschen“.
    return bestaetigt ?? false;
  }

  /// Macht aus dem Eintragstext eine kurze, einzeilige Vorschau:
  /// Leerzeichen am Rand weg, Zeilenumbrüche und mehrfache Leerzeichen
  /// werden zu einem einzigen Leerzeichen.
  /// `RegExp(r'\s+')` ist ein Suchmuster: „ein oder mehrere Leerraum-Zeichen“.
  String _vorschau(String inhalt) =>
      inhalt.trim().replaceAll(RegExp(r'\s+'), ' ');

  /// Aufbau in Ebenen (wie auf der Schreibseite): Punktraster → Buchrücken →
  /// Inhalt (Zurück-Knopf fest oben, darunter die scrollbare Liste).
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: Punktraster()),
          const Buchruecken(),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Die Kopfzeile bleibt beim Scrollen oben stehen:
                // links „Zurück“, rechts das Zahnrad für den Buch-Helfer.
                Padding(
                  padding: const EdgeInsets.fromLTRB(34, 12, 16, 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      NeonKnopf(
                        symbol: Icons.chevron_left,
                        hinweis: 'Zurück',
                        // `pop()` ohne Ergebnis = einfach zurück zur Schreibseite.
                        beiDruck: () => Navigator.of(context).pop(),
                      ),
                      if (widget.werkstatt case final werkstatt?)
                        NeonKnopf(
                          symbol: Icons.settings_outlined,
                          hinweis: 'Buch-Helfer',
                          beiDruck: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => HelferBildschirm(
                                speicher: werkstatt.zugangsSpeicher,
                                // Neuer Zugang → Werkstatt vergisst alte
                                // Probleme und legt sofort los.
                                beiGespeichert: werkstatt.zugangGeaendert,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: StreamBuilder<List<Kapitel>>(
                    stream: _kapitel,
                    builder: (context, kapitelSnapshot) =>
                        StreamBuilder<List<Eintrag>>(
                          stream: _eintraege,
                          // `builder` wird bei JEDEM neuen Wert aus dem Stream
                          // aufgerufen. `snapshot` („Momentaufnahme“) enthält den
                          // aktuellen Stand.
                          builder: (context, snapshot) {
                            // Noch keine Daten da (die erste Abfrage läuft noch)?
                            // → Vorerst nichts anzeigen; dauert nur einen Moment.
                            if (!snapshot.hasData || !kapitelSnapshot.hasData) {
                              return const SizedBox.shrink();
                            }
                            // Kapitel-id → Name, für die Kapitelzeile der Karten.
                            final kapitelNamen = {
                              for (final k in kapitelSnapshot.data!)
                                k.id: k.titel,
                            };

                            // Alle Einträge – ohne die gerade weggewischten.
                            final eintraege = snapshot.data!
                                .where((e) => !_weggewischteIds.contains(e.id))
                                .toList();

                            if (eintraege.isEmpty) return _leererZustand();

                            // Die Liste füllt den Platz, darunter fest der Knopf
                            // „Als Buch lesen“ (scrollt nicht mit).
                            return Column(
                              children: [
                                Expanded(
                                  child: _liste(eintraege, kapitelNamen),
                                ),
                                _buchKnopf(),
                              ],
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

  /// Öffnet das Buch. Wird dort „Bearbeiten“ gedrückt, kommt die id des
  /// Eintrags zurück – die reichen wir an die Schreibseite weiter (indem wir
  /// auch die Übersicht mit dieser id schließen).
  ///
  /// [startEintragId]: auf der Seite dieses Eintrags öffnen („IM BUCH ›“);
  /// ohne Angabe auf der neuesten Seite („Als Buch lesen“).
  Future<void> _buchOeffnen({int? startEintragId}) async {
    final idZumBearbeiten = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) => BuchBildschirm(
          datenbank: widget.datenbank,
          werkstatt: widget.werkstatt,
          startEintragId: startEintragId,
        ),
      ),
    );
    // Nach einem `await` prüfen, ob dieser Bildschirm noch existiert.
    if (!mounted || idZumBearbeiten == null) return;
    Navigator.of(context).pop(idZumBearbeiten);
  }

  /// Der Knopf „Als Buch lesen“ (Magenta-Rand, Bodoni kursiv).
  Widget _buchKnopf() {
    final rundung = BorderRadius.circular(12);
    return Padding(
      padding: const EdgeInsets.fromLTRB(34, 10, 16, 16),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: rundung,
          onTap: () => _buchOeffnen(),
          child: Ink(
            height: 52,
            decoration: BoxDecoration(
              // Ein Hauch Lila im Papier – passend zum Magenta-Rand.
              color: const Color(0xFF0F0B26),
              borderRadius: rundung,
              border: Border.all(
                color: GedankengutFarben.magenta.withValues(alpha: 0.8),
              ),
              boxShadow: GedankengutFarben.flaechenLeuchten(
                GedankengutFarben.magenta,
                radius: 18,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.auto_stories,
                  size: 18,
                  color: GedankengutFarben.magentaSymbol,
                ),
                const SizedBox(width: 10),
                Text('Als Buch lesen', style: GedankengutSchriften.knopf),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Der Hinweis, wenn es noch keine Einträge gibt.
  Widget _leererZustand() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(48, 0, 32, 80),
        child: Text(
          EintraegeBildschirm.leerText,
          textAlign: TextAlign.center,
          style: GedankengutSchriften.vorschau.copyWith(
            fontSize: 17,
            color: GedankengutFarben.gedaempft,
          ),
        ),
      ),
    );
  }

  /// Die scrollbare Liste: Titel, dann pro Monat eine Überschrift + Karten.
  Widget _liste(List<Eintrag> eintraege, Map<int, String> kapitelNamen) {
    // Der allererste Eintrag (der neueste) bekommt den Leuchtrand.
    final neuesteId = eintraege.first.id;

    // Wir bauen alle Zeilen der Liste der Reihe nach auf.
    final zeilen = <Widget>[
      _titel(eintraege),
      // Phase 3c (Entwurf AI1): fällige Rückblicke ganz oben.
      for (final e in faelligeRueckblicke(eintraege, widget.datenbank.jetzt)) _rueckblickKarte(e),
    ];
    for (final gruppe in monateGruppieren(eintraege)) {
      zeilen.add(_monatsUeberschrift(gruppe.monat));
      for (final eintrag in gruppe.eintraege) {
        zeilen.add(
          _eintragKarte(
            eintrag,
            istNeuester: eintrag.id == neuesteId,
            kapitelName: kapitelNamen[eintrag.kapitelId],
          ),
        );
      }
    }

    // `ListView` = scrollbare Liste. Unten etwas Platz, damit die letzte
    // Karte nicht am Bildschirmrand klebt.
    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: zeilen,
    );
  }

  /// „↺ RÜCKBLICK FÄLLIG“ (Entwurf AI1): Titel, was du damals erwartet hast,
  /// darunter „Später“ (eine Woche verschieben) und „Jetzt zurückschauen ›“.
  Widget _rueckblickKarte(Eintrag eintrag) {
    final damals = modusLesen(eintrag.inhalt)!;
    final erwartung = damals.antworten.length > 3 ? damals.antworten[3] : null;
    final erwartet = erwartung?.text.trim().replaceAll(RegExp(r'\s+'), ' ') ?? '';
    final jetzt = widget.datenbank.jetzt;
    final zeile = [
      if (erwartet.isNotEmpty) '${vorWieLange(eintrag.erstelltAm, jetzt)} hast du erwartet: „$erwartet“',
      if (erwartung?.staerke case final p?) '$p % sicher',
    ].join(' · ');
    final rundung = BorderRadius.circular(14);
    final klein = GedankengutSchriften.beschriftung.copyWith(fontSize: 9.5, letterSpacing: 2.1);
    return Container(
      margin: const EdgeInsets.fromLTRB(34, 8, 16, 4),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      decoration: BoxDecoration(
        color: GedankengutFarben.papier,
        borderRadius: rundung,
        border: Border.all(color: GedankengutFarben.magenta.withValues(alpha: 0.7)),
        boxShadow: GedankengutFarben.flaechenLeuchten(GedankengutFarben.magenta, radius: 22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('↺ RÜCKBLICK FÄLLIG', style: rueckblickBeschriftung.copyWith(fontSize: 9.5, letterSpacing: 2.1)),
          const SizedBox(height: 6),
          Text(
            eintrag.titel ?? 'Deine Entscheidung',
            style: GedankengutSchriften.bodoniStil(groesse: 19, kursiv: true, zeilenhoehe: 1.2),
          ),
          if (zeile.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                zeile,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: GedankengutSchriften.playfairStil(
                  groesse: 13.5,
                  zeilenhoehe: 1.5,
                  farbe: GedankengutFarben.textVorschau,
                ),
              ),
            ),
          Container(
            margin: const EdgeInsets.only(top: 6),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: GedankengutFarben.linie))),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Tooltip(
                    message: 'In einer Woche wieder erinnern',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () {
                        final in7 = DateTime(jetzt.year, jetzt.month, jetzt.day + 7);
                        widget.datenbank.rueckblickSetzen(eintrag.id, in7);
                      },
                      child: SizedBox(
                        height: 44,
                        child: Center(
                          widthFactor: 1,
                          child: FittedBox(fit: BoxFit.scaleDown, child: Text('SPÄTER', style: klein)),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => Navigator.of(context).pop(RueckblickStarten(eintrag.id)),
                    child: SizedBox(
                      height: 44,
                      child: Center(
                        widthFactor: 1,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'JETZT ZURÜCKSCHAUEN ›',
                            style: klein.copyWith(color: GedankengutFarben.magentaSymbol),
                          ),
                        ),
                      ),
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

  /// Der große Titel „Einträge“ mit der Zeile darunter.
  Widget _titel(List<Eintrag> eintraege) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(40, 14, 26, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Einträge', style: GedankengutSchriften.seitenTitel),
          const SizedBox(height: 6),
          Text(
            uebersichtUntertitel(eintraege),
            style: GedankengutSchriften.beschriftung,
          ),
        ],
      ),
    );
  }

  /// Die leuchtende Monatsüberschrift, z. B. „NOVEMBER 2026“.
  Widget _monatsUeberschrift(DateTime monat) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(40, 22, 26, 10),
      child: Text(
        DateFormat('MMMM y', 'de_DE').format(monat).toUpperCase(),
        style: GedankengutSchriften.beschriftungLeuchtend,
      ),
    );
  }

  /// Rechte Seite einer Karte (Entwurf S3): Titel der Buch-Fassung, darunter
  /// der Textanfang, ganz unten eine Zeile mit dem Kapitel und „IM BUCH ›“.
  Widget _kartenInhalt(Eintrag eintrag, String? kapitelName) {
    final klein = GedankengutSchriften.beschriftung.copyWith(
      fontSize: 9.5,
      letterSpacing: 2.85,
    );
    final kleinLeuchtend = GedankengutSchriften.beschriftungLeuchtend.copyWith(
      fontSize: 9.5,
      letterSpacing: 2.85,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Titel – oder (solange die Buch-Fassung entsteht) ein Hinweis.
        if (eintrag.titel case final titel?)
          Text(
            titel,
            style: GedankengutSchriften.bodoniStil(
              groesse: 18,
              kursiv: true,
              zeilenhoehe: 1.2,
            ),
          )
        else if (_buchFassungEntsteht)
          Text('BUCH-FASSUNG ENTSTEHT …', style: kleinLeuchtend),
        const SizedBox(height: 4),
        Text(
          // Bei Einträgen mit Leitfragen nur die Antworten (Entwurf AD3).
          _vorschau(ohneLeitfragen(eintrag.inhalt)),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: GedankengutSchriften.playfairStil(
            groesse: 14.5,
            gewicht: 380,
            zeilenhoehe: 1.5,
            farbe: GedankengutFarben.textVorschau,
          ),
        ),
        // Stimmung & Gefühle (Phase 3a, Entwurf Y1) – nur wenn angegeben.
        if (eintrag.stimmung != null || eintrag.gefuehle != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: GefuehlAnzeige(
              stimmung: eintrag.stimmung,
              gefuehle: GedankengutDatenbank.gefuehleVon(eintrag),
            ),
          ),
        // Kartenfuß: feine Linie, links das Kapitel, rechts „IM BUCH ›“.
        Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.only(top: 2),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: GedankengutFarben.linie)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  (kapitelName ?? 'Lose Blätter').toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: klein,
                ),
              ),
              Tooltip(
                message: 'Im Buch öffnen',
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => _buchOeffnen(startEintragId: eintrag.id),
                  child: SizedBox(
                    height: 36,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('IM BUCH', style: kleinLeuchtend),
                          const SizedBox(width: 6),
                          Text(
                            '›',
                            style: kleinLeuchtend.copyWith(
                              fontSize: 14,
                              letterSpacing: 0,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Kann die Werkstatt gerade Buch-Fassungen schreiben? Nur dann zeigt eine
  /// Karte ohne Titel „BUCH-FASSUNG ENTSTEHT …“.
  bool get _buchFassungEntsteht {
    final werkstatt = widget.werkstatt;
    if (werkstatt == null) return false;
    final problem = werkstatt.problem.value;
    return problem != 'kein_zugang' && problem != 'nicht_angemeldet';
  }

  /// Eine Karte für einen Eintrag – wegwischbar und antippbar.
  Widget _eintragKarte(
    Eintrag eintrag, {
    required bool istNeuester,
    required String? kapitelName,
  }) {
    // Tageszahl („25“) und kurzer Wochentag („MI“).
    // `DateFormat('E')` liefert z. B. „Mi.“ → Punkt weg, Großbuchstaben.
    final tag = DateFormat('d', 'de_DE').format(eintrag.erstelltAm);
    final wochentag = DateFormat(
      'E',
      'de_DE',
    ).format(eintrag.erstelltAm).replaceAll('.', '').toUpperCase();

    final rundung = BorderRadius.circular(12);

    // Abstand außen um die Karte (links mehr wegen der Buchrücken-Linie).
    return Padding(
      padding: const EdgeInsets.fromLTRB(34, 0, 16, 10),
      child: Dismissible(
        // Der `key` muss eindeutig sein, damit Flutter weiß, WELCHES Element
        // weggewischt wurde. Die Datenbank-id ist dafür perfekt.
        key: ValueKey(eintrag.id),
        // Nur nach links wischen (von Ende zu Anfang).
        direction: DismissDirection.endToStart,
        // Was beim Wischen hinter der Karte sichtbar wird: Beerenrot + Papierkorb.
        background: Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.errorContainer,
            borderRadius: rundung,
          ),
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: Icon(
            Icons.delete_outline,
            color: Theme.of(context).colorScheme.onErrorContainer,
          ),
        ),
        // Wird VOR dem Entfernen gefragt. Gibt sie `false` zurück, springt die
        // Karte zurück an ihren Platz.
        confirmDismiss: (_) => _loeschenBestaetigen(),
        // Wird NACH dem bestätigten Wegwischen aufgerufen.
        onDismissed: (_) {
          setState(() => _weggewischteIds.add(eintrag.id));
          widget.datenbank.eintragLoeschen(eintrag.id);
        },
        // `Material` + `InkWell` = Tipp-Reaktion (Welleneffekt).
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: rundung,
            // Antippen: Übersicht schließen und die id an die Schreibseite
            // zurückgeben – die öffnet daraufhin genau diesen Eintrag.
            onTap: () => Navigator.of(context).pop(eintrag.id),
            child: Ink(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              decoration: BoxDecoration(
                color: GedankengutFarben.papier,
                borderRadius: rundung,
                // Der neueste Eintrag: Ultramarin-Rand mit Leuchten.
                border: Border.all(
                  color: istNeuester
                      ? GedankengutFarben.ultramarin.withValues(alpha: 0.85)
                      : GedankengutFarben.linie,
                ),
                boxShadow: istNeuester
                    ? GedankengutFarben.flaechenLeuchten(
                        GedankengutFarben.ultramarin,
                        radius: 18,
                      )
                    : null,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Links: Tageszahl und Wochentag untereinander.
                  SizedBox(
                    width: 36,
                    child: Column(
                      children: [
                        Text(
                          tag,
                          style: istNeuester
                              ? GedankengutSchriften.datumZahl.copyWith(
                                  color: GedankengutFarben.ultramarinMittel,
                                  shadows: GedankengutFarben.schriftLeuchten(
                                    GedankengutFarben.ultramarin,
                                    staerke: 0.8,
                                  ),
                                )
                              : GedankengutSchriften.datumZahl,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          wochentag,
                          style: GedankengutSchriften.beschriftung.copyWith(
                            fontSize: 10,
                            letterSpacing: 1.6,
                          ),
                        ),
                        // Mit Leitfragen geschrieben (Phase 3b, Entwurf
                        // AD3): nur ein leuchtender Stern, ohne Modusnamen.
                        if (modusLesen(eintrag.inhalt) != null)
                          const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: _LeitfragenStern(),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Rechts: Titel, Vorschau und Kartenfuß (Entwurf S3).
                  Expanded(child: _kartenInhalt(eintrag, kapitelName)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Der Stern in der Datumsspalte einer Karte: Dieser Eintrag wurde mit
/// Leitfragen geschrieben (Entwurf AD3).
class _LeitfragenStern extends StatelessWidget {
  const _LeitfragenStern();

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Mit Leitfragen geschrieben',
      child: Text(
        '✦',
        style: GedankengutSchriften.bodoniStil(
          groesse: 14,
          farbe: const Color(0xFFA9A2FF),
          leuchten: [
            Shadow(
              color: GedankengutFarben.ultramarin.withValues(alpha: 0.95),
              blurRadius: 8,
            ),
          ],
        ),
      ),
    );
  }
}
