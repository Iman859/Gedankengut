// =============================================================================
// seite_einordnen.dart – Titel und Kapitel einer Seite ändern (Entwurf U1)
// =============================================================================
//
// Geöffnet durch Antippen der Kapitelzeile oder des Titels auf einer
// Buchseite. Ein Blatt gleitet von unten über das abgedunkelte Buch:
//
//   Seite einordnen                                   29. NOV
//   TITEL      [ Ein langer Sonntag                        ]
//   KAPITEL
//   ◉ Uni & Alltag                                   3 SEITEN
//   ○ Familie                                         1 SEITE
//   ○ Lose Blätter (kein Kapitel)
//   ＋ NEUES KAPITEL …
//                       [ Übernehmen ]
//
// Ein leerer Titel heißt: Das Buch zeigt wie bisher das Datum als Titel.
// „Neues Kapitel …“ verwandelt sich beim Antippen in ein Eingabefeld für den
// Namen. Wegwischen oder Tippen neben das Blatt = abbrechen, nichts ändert
// sich.
//
// Das Blatt speichert NICHT selbst – es gibt die Wahl als [Einordnung]
// zurück. Gespeichert wird im Buch (`GedankengutDatenbank.seiteEinordnen`).
// =============================================================================

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../daten/buch_ordnung.dart';
import '../daten/datenbank.dart';
import '../design/blatt.dart';
import '../design/farben.dart';
import '../design/schriften.dart';

/// Die Wahl im Blatt „Seite einordnen“.
class Einordnung {
  const Einordnung({required this.titel, this.kapitelId, this.neuesKapitel});

  /// Neuer Titel – leer = Datum als Titel.
  final String titel;

  /// Gewähltes Kapitel – `null` = „Lose Blätter“ (oder [neuesKapitel]).
  final int? kapitelId;

  /// Name eines neuen Kapitels – `null`, wenn ein vorhandenes gewählt wurde.
  final String? neuesKapitel;
}

/// Öffnet das Blatt „Seite einordnen“ für [eintrag]. [kapitel] sind alle
/// Kapitel des Buches mit ihrer Seitenzahl. `null` = abgebrochen.
Future<Einordnung?> seiteEinordnenZeigen(
  BuildContext context, {
  required Eintrag eintrag,
  required List<KapitelMitSeiten> kapitel,
}) {
  return zeigeBlatt<Einordnung>(
    context,
    inhalt: (_) => SeiteEinordnenBlatt(eintrag: eintrag, kapitel: kapitel),
  );
}

/// Der Inhalt des Blattes (eigenes Widget, damit es sich testen lässt).
class SeiteEinordnenBlatt extends StatefulWidget {
  const SeiteEinordnenBlatt({
    super.key,
    required this.eintrag,
    required this.kapitel,
  });

  final Eintrag eintrag;
  final List<KapitelMitSeiten> kapitel;

  @override
  State<SeiteEinordnenBlatt> createState() => _SeiteEinordnenBlattState();
}

class _SeiteEinordnenBlattState extends State<SeiteEinordnenBlatt> {
  late final TextEditingController _titel = TextEditingController(
    text: widget.eintrag.titel ?? '',
  );
  final TextEditingController _neuerName = TextEditingController();

  /// Gewähltes Kapitel (`null` = Lose Blätter), solange [_neu] aus ist.
  late int? _kapitelId = widget.eintrag.kapitelId;

  /// `true` = „Neues Kapitel …“ ist gewählt (Eingabefeld sichtbar).
  bool _neu = false;

  /// Meldung, falls beim Übernehmen etwas fehlt.
  String? _meldung;

  @override
  void dispose() {
    _titel.dispose();
    _neuerName.dispose();
    super.dispose();
  }

  void _waehlen(int? kapitelId) => setState(() {
    _kapitelId = kapitelId;
    _neu = false;
    _meldung = null;
  });

  void _uebernehmen() {
    final name = _neuerName.text.trim();
    if (_neu && name.isEmpty) {
      setState(() => _meldung = 'Gib dem neuen Kapitel einen Namen.');
      return;
    }
    Navigator.of(context).pop(
      Einordnung(
        titel: _titel.text.trim(),
        kapitelId: _neu ? null : _kapitelId,
        neuesKapitel: _neu ? name : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final datum = widget.eintrag.erstelltAm;
    final monat = DateFormat('MMM', 'de_DE').format(datum).replaceAll('.', '');
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BlattKopf(titel: 'Seite einordnen', rechts: '${datum.day}. $monat'),
        const SizedBox(height: 18),
        Text('TITEL', style: GedankengutSchriften.beschriftung),
        const SizedBox(height: 8),
        BlattFeld(
          controller: _titel,
          semantikName: 'Titel',
          // Leer = das Datum steht als Titel im Buch.
          hinweis: DateFormat('EEEE, d. MMMM', 'de_DE').format(datum),
        ),
        const SizedBox(height: 20),
        Text('KAPITEL', style: GedankengutSchriften.beschriftung),
        const SizedBox(height: 4),
        // Die Liste scrollt, falls es einmal sehr viele Kapitel gibt.
        Flexible(
          child: Semantics(
            label: 'Kapitel',
            child: ListView(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              children: [
                for (final k in widget.kapitel)
                  KapitelWahlZeile(
                    name: k.kapitel.titel,
                    seiten: k.seiten,
                    gewaehlt: !_neu && _kapitelId == k.kapitel.id,
                    beiWahl: () => _waehlen(k.kapitel.id),
                  ),
                KapitelWahlZeile(
                  name: 'Lose Blätter (kein Kapitel)',
                  gedaempft: true,
                  gewaehlt: !_neu && _kapitelId == null,
                  beiWahl: () => _waehlen(null),
                ),
                if (_neu) _neuesKapitelFeld() else _neuesKapitelKnopf(),
              ],
            ),
          ),
        ),
        if (_meldung case final text?) BlattHinweis(text),
        const SizedBox(height: 20),
        MagentaKnopf(text: 'Übernehmen', beiDruck: _uebernehmen),
      ],
    );
  }

  /// „＋ NEUES KAPITEL …“ (leuchtende Beschriftung).
  Widget _neuesKapitelKnopf() {
    return InkWell(
      onTap: () => setState(() {
        _neu = true;
        _meldung = null;
      }),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            const Icon(
              Icons.add,
              size: 16,
              color: GedankengutFarben.ultramarinHell,
            ),
            const SizedBox(width: 14),
            Text(
              'NEUES KAPITEL …',
              style: GedankengutSchriften.beschriftungLeuchtend,
            ),
          ],
        ),
      ),
    );
  }

  /// Nach dem Antippen von „Neues Kapitel …“: gewählter Kreis + Namensfeld.
  Widget _neuesKapitelFeld() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          const WahlKreis(gewaehlt: true),
          const SizedBox(width: 14),
          Expanded(
            child: BlattFeld(
              controller: _neuerName,
              autofocus: true,
              semantikName: 'Name des neuen Kapitels',
              hinweis: 'Name des neuen Kapitels',
              beiFertig: _uebernehmen,
            ),
          ),
        ],
      ),
    );
  }
}

/// Eine Zeile zum Auswählen eines Kapitels: Kreis · Name · „3 SEITEN“.
/// Wird auch beim Zusammenlegen von Kapiteln benutzt.
class KapitelWahlZeile extends StatelessWidget {
  const KapitelWahlZeile({
    super.key,
    required this.name,
    required this.gewaehlt,
    required this.beiWahl,
    this.seiten,
    this.gedaempft = false,
  });

  final String name;
  final bool gewaehlt;
  final VoidCallback beiWahl;

  /// Seitenzahl rechts – `null` = keine anzeigen (z. B. „Lose Blätter“).
  final int? seiten;

  /// `true` = kursiv und gedämpft (für „Lose Blätter (kein Kapitel)“).
  final bool gedaempft;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: gewaehlt,
      button: true,
      child: InkWell(
        onTap: beiWahl,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: GedankengutFarben.linie)),
          ),
          child: Row(
            children: [
              WahlKreis(gewaehlt: gewaehlt),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  name,
                  style: GedankengutSchriften.playfairStil(
                    groesse: 16,
                    kursiv: gedaempft,
                    farbe: gedaempft
                        ? GedankengutFarben.gedaempft
                        : gewaehlt
                        ? GedankengutFarben.text
                        : GedankengutFarben.textRoh,
                  ),
                ),
              ),
              if (seiten case final anzahl?)
                Padding(
                  padding: const EdgeInsets.only(left: 10),
                  child: Text(
                    seitenAnzahl(anzahl),
                    style: GedankengutSchriften.beschriftung.copyWith(
                      fontSize: 9.5,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Der runde Auswahlkreis: leer – oder mit leuchtendem Punkt, wenn gewählt.
class WahlKreis extends StatelessWidget {
  const WahlKreis({super.key, required this.gewaehlt});

  final bool gewaehlt;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 18,
      height: 18,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        // Papierfarbe innen, damit das Leuchten nur NACH AUSSEN wirkt
        // (Flutter zeichnet den Schatten sonst auch innerhalb des Kreises).
        color: GedankengutFarben.papier,
        border: Border.all(
          color: gewaehlt
              ? GedankengutFarben.ultramarinHell
              : GedankengutFarben.linieGepunktet,
        ),
        boxShadow: gewaehlt
            ? [
                BoxShadow(
                  color: GedankengutFarben.ultramarin.withValues(alpha: 0.8),
                  blurRadius: 10,
                ),
              ]
            : null,
      ),
      child: gewaehlt
          ? Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: GedankengutFarben.ultramarinHell,
              ),
            )
          : null,
    );
  }
}
