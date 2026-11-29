// =============================================================================
// kapitel_verwalten.dart – Kapitel umbenennen, zusammenlegen, löschen (V1)
// =============================================================================
//
// Im Inhaltsverzeichnis hat jedes Kapitel rechts ein „⋯“. Es öffnet ein Menü
// mit drei Aktionen; jede führt zu einem kurzen Blatt im Stil von „Seite
// einordnen“ (siehe `design/blatt.dart`):
//
//   - Umbenennen:         neuer Name (gibt es den schon, wird auf
//                         „Zusammenlegen“ verwiesen – zwei gleichnamige
//                         Kapitel wären verwirrend).
//   - Zusammenlegen mit …: anderes Kapitel wählen; alle Seiten wandern
//                         dorthin, das alte Kapitel verschwindet.
//   - Kapitel löschen:    fragt nach; die Seiten kommen zu den losen
//                         Blättern.
//
// GRUNDREGEL: Keine Aktion löscht je eine Seite. Abbrechen geht immer
// (Blatt wegwischen oder daneben tippen).
//
// Umbenennen und Löschen geben `true` zurück, wenn sich etwas geändert hat;
// Zusammenlegen gibt das Ziel-Kapitel zurück (`null` = abgebrochen).
// =============================================================================

import 'package:material_ui/material_ui.dart';

import '../daten/buch_ordnung.dart';
import '../daten/datenbank.dart';
import '../design/blatt.dart';
import '../design/farben.dart';
import '../design/schriften.dart';
import 'seite_einordnen.dart' show KapitelWahlZeile;

/// Erklärender Text in den Blättern (Playfair, etwas heller als gedämpft).
final TextStyle _erklaerung = GedankengutSchriften.playfairStil(
  groesse: 15.5,
  gewicht: 380,
  zeilenhoehe: 1.55,
  farbe: GedankengutFarben.textRoh,
);

// -----------------------------------------------------------------------------
// UMBENENNEN
// -----------------------------------------------------------------------------

/// Blatt „Kapitel umbenennen“. [alle] = alle Kapitel (für die Prüfung auf
/// doppelte Namen).
Future<bool> kapitelUmbenennenZeigen(
  BuildContext context, {
  required GedankengutDatenbank datenbank,
  required KapitelMitSeiten kapitel,
  required List<KapitelMitSeiten> alle,
}) async {
  final name = await zeigeBlatt<String>(
    context,
    inhalt: (_) => _UmbenennenBlatt(kapitel: kapitel, alle: alle),
  );
  if (name == null || name == kapitel.kapitel.titel) return false;
  await datenbank.kapitelUmbenennen(kapitel.kapitel.id, name);
  return true;
}

class _UmbenennenBlatt extends StatefulWidget {
  const _UmbenennenBlatt({required this.kapitel, required this.alle});

  final KapitelMitSeiten kapitel;
  final List<KapitelMitSeiten> alle;

  @override
  State<_UmbenennenBlatt> createState() => _UmbenennenBlattState();
}

class _UmbenennenBlattState extends State<_UmbenennenBlatt> {
  // Der bisherige Name steht schon im Feld und ist komplett markiert – so
  // ersetzt ihn das erste Tippen, kleine Korrekturen gehen trotzdem.
  late final TextEditingController _name =
      TextEditingController(text: widget.kapitel.kapitel.titel)
        ..selection = TextSelection(
          baseOffset: 0,
          extentOffset: widget.kapitel.kapitel.titel.length,
        );

  String? _meldung;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _umbenennen() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _meldung = 'Gib dem Kapitel einen Namen.');
      return;
    }
    final doppelt = widget.alle.any(
      (k) =>
          k.kapitel.id != widget.kapitel.kapitel.id &&
          k.kapitel.titel.toLowerCase() == name.toLowerCase(),
    );
    if (doppelt) {
      setState(
        () => _meldung =
            'Ein Kapitel „$name“ gibt es schon. Mit „Zusammenlegen mit …“ '
            'kannst du beide zu einem machen.',
      );
      return;
    }
    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BlattKopf(
          titel: 'Kapitel umbenennen',
          rechts: seitenAnzahl(widget.kapitel.seiten),
        ),
        const SizedBox(height: 18),
        Text('NAME', style: GedankengutSchriften.beschriftung),
        const SizedBox(height: 8),
        BlattFeld(
          controller: _name,
          autofocus: true,
          semantikName: 'Name des Kapitels',
          hinweis: 'Name des Kapitels',
          beiFertig: _umbenennen,
        ),
        if (_meldung case final text?) BlattHinweis(text),
        const SizedBox(height: 24),
        MagentaKnopf(text: 'Umbenennen', beiDruck: _umbenennen),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// ZUSAMMENLEGEN
// -----------------------------------------------------------------------------

/// Blatt „Zusammenlegen“: Alle Seiten von [kapitel] wandern in das gewählte
/// Kapitel aus [andere]. Gibt die id des Ziel-Kapitels zurück
/// (`null` = abgebrochen).
Future<int?> kapitelZusammenlegenZeigen(
  BuildContext context, {
  required GedankengutDatenbank datenbank,
  required KapitelMitSeiten kapitel,
  required List<KapitelMitSeiten> andere,
}) async {
  final zielId = await zeigeBlatt<int>(
    context,
    inhalt: (_) => _ZusammenlegenBlatt(kapitel: kapitel, andere: andere),
  );
  if (zielId == null) return null;
  await datenbank.kapitelZusammenlegen(vonId: kapitel.kapitel.id, inId: zielId);
  return zielId;
}

class _ZusammenlegenBlatt extends StatefulWidget {
  const _ZusammenlegenBlatt({required this.kapitel, required this.andere});

  final KapitelMitSeiten kapitel;
  final List<KapitelMitSeiten> andere;

  @override
  State<_ZusammenlegenBlatt> createState() => _ZusammenlegenBlattState();
}

class _ZusammenlegenBlattState extends State<_ZusammenlegenBlatt> {
  /// Das gewählte Ziel – am Anfang keines (bewusst wählen).
  int? _ziel;
  String? _meldung;

  void _zusammenlegen() {
    if (_ziel == null) {
      setState(() => _meldung = 'Wähle das Kapitel, zu dem die Seiten kommen.');
      return;
    }
    Navigator.of(context).pop(_ziel);
  }

  @override
  Widget build(BuildContext context) {
    final anzahl = widget.kapitel.seiten;
    final seiten = anzahl == 1 ? 'Die eine Seite' : 'Die $anzahl Seiten';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BlattKopf(titel: 'Zusammenlegen', rechts: seitenAnzahl(anzahl)),
        const SizedBox(height: 14),
        Text(
          '$seiten aus „${widget.kapitel.kapitel.titel}“ kommen zu:',
          style: _erklaerung,
        ),
        const SizedBox(height: 12),
        Text('KAPITEL', style: GedankengutSchriften.beschriftung),
        const SizedBox(height: 4),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            children: [
              for (final k in widget.andere)
                KapitelWahlZeile(
                  name: k.kapitel.titel,
                  seiten: k.seiten,
                  gewaehlt: _ziel == k.kapitel.id,
                  beiWahl: () => setState(() {
                    _ziel = k.kapitel.id;
                    _meldung = null;
                  }),
                ),
            ],
          ),
        ),
        if (_meldung case final text?) BlattHinweis(text),
        const SizedBox(height: 24),
        MagentaKnopf(text: 'Zusammenlegen', beiDruck: _zusammenlegen),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// LÖSCHEN
// -----------------------------------------------------------------------------

/// Blatt „Kapitel löschen?“ – fragt nach. Die Seiten kommen zu den losen
/// Blättern, es geht nichts verloren.
Future<bool> kapitelLoeschenZeigen(
  BuildContext context, {
  required GedankengutDatenbank datenbank,
  required KapitelMitSeiten kapitel,
}) async {
  final ja = await zeigeBlatt<bool>(
    context,
    inhalt: (context) {
      final anzahl = kapitel.seiten;
      final seiten = anzahl == 1
          ? 'Seine eine Seite kommt'
          : 'Seine $anzahl Seiten kommen';
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BlattKopf(titel: 'Kapitel löschen?', rechts: seitenAnzahl(anzahl)),
          const SizedBox(height: 14),
          Text(
            '„${kapitel.kapitel.titel}“ wird aufgelöst. $seiten zu den '
            'losen Blättern – es geht nichts verloren.',
            style: _erklaerung,
          ),
          const SizedBox(height: 24),
          MagentaKnopf(
            text: 'Kapitel löschen',
            beiDruck: () => Navigator.of(context).pop(true),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            child: Text(
              'Abbrechen',
              style: GedankengutSchriften.bodoniStil(
                groesse: 17,
                kursiv: true,
                farbe: GedankengutFarben.gedaempft,
              ),
            ),
          ),
        ],
      );
    },
  );
  if (ja != true) return false;
  await datenbank.kapitelLoeschen(kapitel.kapitel.id);
  return true;
}
