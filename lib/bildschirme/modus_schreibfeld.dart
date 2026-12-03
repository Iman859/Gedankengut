// =============================================================================
// modus_schreibfeld.dart – Schreiben mit Leitfragen (Phase 3b)
// =============================================================================
//
// Entwürfe des Nutzers:
//   Z1  „✦ Modus“ unter der Leuchtlinie → Blatt „Wie willst du schreiben?“
//       ([schreibmodusWaehlen]).
//   AA2 Eine Frage nach der anderen: Die aktuelle Frage steht über deinem
//       Text, darunter „Überspringen“ und „Nächste Frage ›“. Beantwortete
//       Fragen bleiben mit deiner Antwort stehen ([ModusSchreibfeld]).
//   AB1 Leuchtregler für die Stärke eines Gefühls (0–100), beim zweiten Mal
//       mit Marke „vorher“ ([LeuchtRegler]).
//   AC2 Körperstellen als Chips.
//
// Das Schreibfeld meldet jeden Stand nach oben ([ModusSchreibfeld.beiAenderung]);
// die Schreibseite macht daraus Rohtext (siehe `schreibmodi.dart`) und
// speichert ihn wie gewohnt.
// =============================================================================

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../daten/gefuehle.dart';
import '../daten/schreibmodi.dart';
import '../design/blatt.dart';
import '../design/farben.dart';
import '../design/mond.dart';
import '../design/schriften.dart';
import 'gefuehl_blatt.dart' show WortChip;

/// Stil einer Leitfrage: Bodoni kursiv, helles Ultramarin mit Schein.
final TextStyle _frageStil = GedankengutSchriften.bodoniStil(
  groesse: 15.5,
  kursiv: true,
  zeilenhoehe: 1.35,
  farbe: const Color(0xFFA9A2FF),
  leuchten: [Shadow(color: GedankengutFarben.ultramarin.withValues(alpha: 0.6), blurRadius: 10)],
);

/// Beschriftung des Rückblicks (Phase 3c): Magenta mit Schein.
final TextStyle rueckblickBeschriftung = GedankengutSchriften.beschriftung.copyWith(
  color: GedankengutFarben.magentaSymbol,
  shadows: [Shadow(color: GedankengutFarben.magenta.withValues(alpha: 0.9), blurRadius: 10)],
);

/// Eine übersprungene Frage: blass, ohne Schein.
final TextStyle _frageBlassStil = GedankengutSchriften.bodoniStil(
  groesse: 15.5,
  kursiv: true,
  zeilenhoehe: 1.35,
  farbe: const Color(0xFF4E5688),
);

/// Deine Antworten (Playfair 16,5 wie im Entwurf).
final TextStyle _antwortStil = GedankengutSchriften.playfairStil(
  groesse: 16.5,
  gewicht: 380,
  zeilenhoehe: 1.58,
);

// -----------------------------------------------------------------------------
// Z1: Auswahlblatt
// -----------------------------------------------------------------------------

/// Blatt „Wie willst du schreiben?“. Gibt den gewählten Modus zurück –
/// `null` bei „Frei schreiben“ oder Abbrechen.
Future<Schreibmodus?> schreibmodusWaehlen(BuildContext context) {
  return zeigeBlatt<Schreibmodus>(context, inhalt: (_) => const ModusBlatt());
}

/// Inhalt des Auswahlblatts (Entwurf Z1, ohne Hilfe-Kasten).
class ModusBlatt extends StatelessWidget {
  const ModusBlatt({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Wie willst du schreiben?',
          style: GedankengutSchriften.bodoniStil(groesse: 28, kursiv: true, zeilenhoehe: 1.15),
        ),
        const SizedBox(height: 10),
        _ModusZeile(
          titel: 'Frei schreiben',
          unter: 'Ohne Fragen – wie immer',
          stern: false,
          erste: true,
          beiTipp: () => Navigator.of(context).pop(),
        ),
        for (final modus in schreibmodi)
          _ModusZeile(
            titel: modus.name,
            unter: '${modus.beschreibung} · ${modus.fragen.length} Fragen',
            beiTipp: () => Navigator.of(context).pop(modus),
          ),
        const SizedBox(height: 8),
        Text(
          'Jede Frage kannst du überspringen – oder einfach frei weiterschreiben.',
          style: GedankengutSchriften.playfairStil(
            groesse: 13.5,
            zeilenhoehe: 1.5,
            farbe: GedankengutFarben.gedaempft,
          ),
        ),
      ],
    );
  }
}

class _ModusZeile extends StatelessWidget {
  const _ModusZeile({
    required this.titel,
    required this.unter,
    required this.beiTipp,
    this.stern = true,
    this.erste = false,
  });

  final String titel;
  final String unter;
  final VoidCallback beiTipp;
  final bool stern;
  final bool erste;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: erste ? null : const Border(top: BorderSide(color: GedankengutFarben.linie)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: beiTipp,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 68),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text.rich(
                          TextSpan(
                            children: [
                              if (stern) TextSpan(text: fragenZeichen, style: _frageStil.copyWith(fontSize: 20)),
                              TextSpan(text: titel),
                            ],
                          ),
                          style: GedankengutSchriften.bodoniStil(groesse: 20, kursiv: true),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          unter,
                          style: GedankengutSchriften.playfairStil(
                            groesse: 13.5,
                            zeilenhoehe: 1.4,
                            farbe: GedankengutFarben.gedaempft,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  const ExcludeSemantics(
                    child: Text('›', style: TextStyle(fontSize: 20, color: GedankengutFarben.ultramarinHell)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// AA2: das Schreibfeld mit Leitfragen
// -----------------------------------------------------------------------------

/// Die Leiste unter der Leuchtlinie: „✦ GEDANKEN-CHECK“ links, „4 / 7“ rechts.
///
/// Phase 3c:
/// - Entscheidung (Entwurf AH3b): „✦ ENTSCHEIDUNG  7 / 7“ links, rechts
///   [rechts] (der Knopf „↺ RÜCKBLICK IN 1 MONAT“).
/// - Rückblick: „↺ RÜCKBLICK · [titel]“ in Magenta links, „2 / 4“ rechts.
class ModusLeiste extends StatelessWidget {
  const ModusLeiste({super.key, required this.stand, this.titel, this.rechts});

  final ModusStand stand;

  /// Titel des Eintrags, auf den zurückgeschaut wird (nur Rückblick).
  final String? titel;

  /// Etwas rechts neben dem Zähler (z. B. der Rückblick-Knopf).
  final Widget? rechts;

  @override
  Widget build(BuildContext context) {
    final zaehler = Text(
      '${stand.antworten.length} / ${stand.modus.fragen.length}',
      style: GedankengutSchriften.beschriftung.copyWith(letterSpacing: 2.1),
    );
    final istRueckblick = stand.modus.id == rueckblick.id;
    final name = istRueckblick
        ? Text(
            ['↺ Rückblick', ?titel].join(' · ').toUpperCase(),
            style: rueckblickBeschriftung,
            overflow: TextOverflow.ellipsis,
          )
        : Text(
            '$fragenZeichen${stand.modus.name}'.toUpperCase(),
            style: GedankengutSchriften.beschriftungLeuchtend,
            overflow: TextOverflow.ellipsis,
          );
    final knopf = rechts;
    if (knopf == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(40, 12, 26, 0),
        child: Row(children: [Expanded(child: name), zaehler]),
      );
    }
    // Name, Zähler und Knopf passen bei schmalen Bildschirmen nicht ganz in
    // eine Zeile → dann wird die ganze Zeile gleichmäßig etwas kleiner
    // (`FittedBox`), statt über den Rand zu laufen. Ist genug Platz, steht
    // der Knopf ganz rechts (`minWidth` + `spaceBetween`).
    return Padding(
      padding: const EdgeInsets.fromLTRB(40, 6, 26, 0),
      child: LayoutBuilder(
        builder: (context, platz) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: platz.maxWidth),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(mainAxisSize: MainAxisSize.min, children: [name, const SizedBox(width: 10), zaehler]),
                const SizedBox(width: 12),
                knopf,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Der Knopf „↺ RÜCKBLICK IN 1 MONAT“ (Entwurf AH3b). Antippen öffnet ein
/// kleines Menü: 1 Woche · 1 Monat · 3 Monate · kein Rückblick (mit Datum).
///
/// [von] ist der Tag der Entscheidung, [am] der geplante Rückblick (`null` =
/// keiner).
class RueckblickKnopf extends StatelessWidget {
  const RueckblickKnopf({super.key, required this.von, required this.am, required this.beiWahl});

  final DateTime von;
  final DateTime? am;
  final ValueChanged<RueckblickIn> beiWahl;

  String get _text {
    final wann = am;
    if (wann == null) return '↺ Kein Rückblick';
    final wahl = rueckblickWahlVon(von, wann);
    if (wahl != null) return '↺ Rückblick ${wahl.knopf}';
    return '↺ Rückblick am ${DateFormat('d. MMM', 'de_DE').format(wann)}';
  }

  Future<void> _menueOeffnen(BuildContext context) async {
    final box = context.findRenderObject()! as RenderBox;
    final ueber = Overlay.of(context).context.findRenderObject()! as RenderBox;
    final oben = box.localToGlobal(Offset(0, box.size.height + 4), ancestor: ueber);
    final rechts = box.localToGlobal(Offset(box.size.width, box.size.height + 4), ancestor: ueber);
    final aktuell = am == null ? RueckblickIn.keiner : rueckblickWahlVon(von, am);
    final wahl = await showMenu<RueckblickIn>(
      context: context,
      position: RelativeRect.fromLTRB(oben.dx, oben.dy, ueber.size.width - rechts.dx, 0),
      color: GedankengutFarben.papier,
      constraints: const BoxConstraints(minWidth: 250),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: GedankengutFarben.magenta.withValues(alpha: 0.55)),
      ),
      items: [
        for (final w in RueckblickIn.values)
          PopupMenuItem(
            value: w,
            height: 46,
            child: Row(
              children: [
                SizedBox(
                  width: 22,
                  child: Text(
                    w == aktuell ? '✓' : '',
                    style: const TextStyle(color: GedankengutFarben.magentaSymbol),
                  ),
                ),
                Expanded(
                  child: Text(
                    w.menue,
                    style: GedankengutSchriften.bodoniStil(groesse: 16, kursiv: true),
                  ),
                ),
                if (rueckblickTag(von, w) case final tag?)
                  Text(
                    DateFormat('d. MMM', 'de_DE').format(tag),
                    style: GedankengutSchriften.playfairStil(groesse: 12, farbe: GedankengutFarben.gedaempft),
                  ),
              ],
            ),
          ),
      ],
    );
    if (wahl != null) beiWahl(wahl);
  }

  @override
  Widget build(BuildContext context) {
    final rund = BorderRadius.circular(20);
    return Semantics(
      button: true,
      label: _text.replaceAll('↺ ', ''),
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: rund,
          onTap: () => _menueOeffnen(context),
          child: Ink(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              borderRadius: rund,
              color: GedankengutFarben.magenta.withValues(alpha: 0.08),
              border: Border.all(color: GedankengutFarben.magenta.withValues(alpha: 0.55)),
            ),
            child: Center(
              widthFactor: 1,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _text.toUpperCase(),
                  style: GedankengutSchriften.beschriftung.copyWith(
                    fontSize: 9.5,
                    letterSpacing: 1.7,
                    color: GedankengutFarben.magentaSymbol,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// „DAMALS · …“: die passende Antwort von damals unter einer Rückblick-Frage
/// (Entwurf AJ3b) – höchstens zwei Zeilen.
class DamalsZeile extends StatelessWidget {
  const DamalsZeile({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.only(left: 10),
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: GedankengutFarben.magenta.withValues(alpha: 0.45), width: 2)),
      ),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: 'DAMALS · ',
              style: GedankengutSchriften.beschriftung.copyWith(
                fontSize: 9,
                letterSpacing: 1.6,
                color: const Color(0xFF5C6499),
              ),
            ),
            TextSpan(text: text),
          ],
        ),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: GedankengutSchriften.playfairStil(
          groesse: 13,
          kursiv: true,
          zeilenhoehe: 1.45,
          farbe: GedankengutFarben.gedaempft,
        ),
      ),
    );
  }
}

/// Schreibfeld im Modus. Hält die Eingabefelder selbst und meldet jede
/// Änderung als neuen [ModusStand]. Ein neuer `key` setzt es zurück (neue
/// Seite, anderer Eintrag).
class ModusSchreibfeld extends StatefulWidget {
  const ModusSchreibfeld({
    super.key,
    required this.start,
    required this.stimmung,
    required this.gefuehle,
    required this.beiAenderung,
    required this.beiGefuehlWaehlen,
    this.damals,
  });

  /// Der Stand beim Öffnen.
  final ModusStand start;

  /// Beim Rückblick (Phase 3c): die Entscheidung von damals – daraus kommt
  /// unter jeder Frage die passende „Damals“-Zeile.
  final ModusStand? damals;

  /// Wahl aus dem Gefühlsrad (für die Frage „Was fühlst du?“).
  final int? stimmung;
  final List<String> gefuehle;

  final ValueChanged<ModusStand> beiAenderung;

  /// Öffnet das Blatt „Wie fühlst du dich?“ (dasselbe wie der Mond).
  final VoidCallback beiGefuehlWaehlen;

  @override
  State<ModusSchreibfeld> createState() => _ModusSchreibfeldState();
}

class _ModusSchreibfeldState extends State<ModusSchreibfeld> {
  late ModusStand _stand = widget.start;
  final List<TextEditingController> _felder = [];
  final List<FocusNode> _fokus = [];
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    for (final a in _stand.antworten) {
      _feldAnlegen(a.text);
    }
    // Frisch gestarteter Modus: gleich in die erste Antwort schreiben.
    final neu = _stand.antworten.length == 1 && _stand.antworten.first.istLeer;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (neu) {
        _fokus.last.requestFocus();
      } else if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  void _feldAnlegen(String text) {
    _felder.add(TextEditingController(text: text));
    _fokus.add(FocusNode());
  }

  @override
  void dispose() {
    for (final f in _felder) {
      f.dispose();
    }
    for (final f in _fokus) {
      f.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  void _setzen(ModusStand neu) {
    setState(() => _stand = neu);
    widget.beiAenderung(neu);
  }

  void _antwortAendern(int i, Antwort a) => _setzen(_stand.mitAntwort(i, a));

  /// „Überspringen“ und „Nächste Frage“: zur nächsten Frage, dort schreiben.
  void _weiter() {
    if (_stand.istLetzte) return;
    _feldAnlegen('');
    _setzen(_stand.weiter());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _fokus.last.requestFocus();
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(40, 16, 26, 24),
      children: [
        for (var i = 0; i < _stand.antworten.length; i++) ..._frageMitAntwort(i),
      ],
    );
  }

  List<Widget> _frageMitAntwort(int i) {
    final frage = _stand.modus.fragen[i];
    final antwort = _stand.antworten[i];
    final aktuell = i == _stand.aktuell;
    final uebersprungen = !aktuell && antwort.istLeer;
    return [
      Padding(
        padding: EdgeInsets.only(top: i == 0 ? 0 : 18),
        child: Semantics(
          header: true,
          child: Text('$fragenZeichen${frage.text}', style: uebersprungen ? _frageBlassStil : _frageStil),
        ),
      ),
      if (widget.damals case final damals? when _stand.modus.id == rueckblick.id)
        if (damalsText(damals, i) case final text?) DamalsZeile(text: text),
      if (frage.art == FragenArt.gefuehle) _gefuehlKnopf(),
      if (frage.art == FragenArt.koerper)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final stelle in koerperStellen)
                WortChip(
                  wort: stelle,
                  gewaehlt: antwort.koerper.contains(stelle),
                  beiTipp: () {
                    final gewaehlt = {...antwort.koerper};
                    if (!gewaehlt.remove(stelle)) gewaehlt.add(stelle);
                    _antwortAendern(
                      i,
                      antwort.mit(koerper: [for (final k in koerperStellen) if (gewaehlt.contains(k)) k]),
                    );
                  },
                ),
            ],
          ),
        ),
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: TextField(
          controller: _felder[i],
          focusNode: _fokus[i],
          onChanged: (text) => _antwortAendern(i, _stand.antworten[i].mit(text: text)),
          maxLines: null,
          keyboardType: TextInputType.multiline,
          textCapitalization: TextCapitalization.sentences,
          style: _antwortStil,
          decoration: InputDecoration.collapsed(
            hintText: uebersprungen ? 'übersprungen' : '',
            hintStyle: _antwortStil.copyWith(color: const Color(0xFF4E5688), fontStyle: FontStyle.italic),
          ),
        ),
      ),
      if (frage.art == FragenArt.staerkeVorher || frage.art == FragenArt.staerkeNachher) ...[
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Text(
            frage.art == FragenArt.staerkeNachher
                ? '${fragenZeichen}Wie stark ist das Gefühl jetzt?'
                : '${fragenZeichen}Wie stark ist das Gefühl?',
            style: _frageStil,
          ),
        ),
        LeuchtRegler(
          wert: antwort.staerke,
          vorher: frage.art == FragenArt.staerkeNachher ? _stand.staerkeVorher : null,
          beiAenderung: (wert) => _antwortAendern(i, _stand.antworten[i].mit(staerke: () => wert)),
        ),
      ],
      if (frage.art == FragenArt.sicherheit) ...[
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Text('${fragenZeichen}Wie sicher bist du?', style: _frageStil),
        ),
        LeuchtRegler(
          wert: antwort.staerke,
          prozent: true,
          beiAenderung: (wert) => _antwortAendern(i, _stand.antworten[i].mit(staerke: () => wert)),
        ),
      ],
      if (aktuell && !_stand.istLetzte) _weiterZeile(),
    ];
  }

  /// „Was fühlst du?“: die Wahl aus dem Gefühlsrad als Knopf (Entwurf AC).
  Widget _gefuehlKnopf() {
    final zeile = gefuehlZeile(stimmung: widget.stimmung, gefuehle: widget.gefuehle);
    final stimmung = widget.stimmung;
    final rund = BorderRadius.circular(20);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: rund,
              onTap: widget.beiGefuehlWaehlen,
              child: Ink(
                padding: const EdgeInsets.fromLTRB(10, 0, 14, 0),
                decoration: BoxDecoration(
                  borderRadius: rund,
                  color: GedankengutFarben.ultramarin.withValues(alpha: 0.08),
                  border: Border.all(color: GedankengutFarben.ultramarin.withValues(alpha: 0.55)),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (stimmung != null)
                        Mond(stufe: stimmung, groesse: 15, leuchtend: true)
                      else
                        const Mond.leer(groesse: 15),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          zeile ?? 'Gefühlsrad öffnen',
                          style: GedankengutSchriften.bodoniStil(
                            groesse: 15,
                            kursiv: true,
                            farbe: GedankengutFarben.textRoh,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            zeile == null ? 'aus dem Gefühlsrad' : 'aus dem Gefühlsrad · antippen zum Ändern',
            style: GedankengutSchriften.playfairStil(groesse: 12, farbe: const Color(0xFF5C6499)),
          ),
        ],
      ),
    );
  }

  Widget _weiterZeile() {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        // `Flexible` + `FittedBox`: Bei großer Systemschrift werden die
        // Beschriftungen notfalls kleiner, statt über den Rand zu laufen.
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: _TextKnopf(
              text: 'Überspringen',
              stil: GedankengutSchriften.beschriftung.copyWith(letterSpacing: 2.1),
              beiTipp: _weiter,
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: _TextKnopf(text: 'Nächste Frage ›', stil: GedankengutSchriften.beschriftungLeuchtend, beiTipp: _weiter),
          ),
        ],
      ),
    );
  }
}

/// Ein Textknopf in Versalien mit 44 px hoher Tippfläche.
class _TextKnopf extends StatelessWidget {
  const _TextKnopf({required this.text, required this.stil, required this.beiTipp});

  final String text;
  final TextStyle stil;
  final VoidCallback beiTipp;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: text.replaceAll(' ›', ''),
      excludeSemantics: true,
      child: InkWell(
        onTap: beiTipp,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          height: 44,
          child: Center(
            widthFactor: 1,
            child: FittedBox(fit: BoxFit.scaleDown, child: Text(text.toUpperCase(), style: stil)),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// AB1: Leuchtregler
// -----------------------------------------------------------------------------

/// Regler 0–100 in Fünferschritten. Solange [wert] `null` ist (noch nicht
/// angegeben), ist er gedämpft und zeigt „–“. [vorher] zeichnet eine Marke
/// mit „VORHER 70“. Mit [prozent] (Phase 3c, Entwurf AG1) wird daraus
/// „Wie sicher bist du?“: Wert in %, Marke bei 50 %, eigene Beschriftung.
class LeuchtRegler extends StatelessWidget {
  const LeuchtRegler({super.key, required this.wert, required this.beiAenderung, this.vorher, this.prozent = false});

  final int? wert;
  final int? vorher;
  final bool prozent;
  final ValueChanged<int> beiAenderung;

  /// Abstand des Reglers zum Rand (Platz für den Knopf).
  static const double _rand = 20;

  @override
  Widget build(BuildContext context) {
    final w = wert;
    final gesetzt = w != null;
    final klein = GedankengutSchriften.beschriftung.copyWith(fontSize: 8.5, letterSpacing: 1.3, color: const Color(0xFF5C6499));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: Text(
            gesetzt ? (prozent ? '$w %' : '$w') : '–',
            style: GedankengutSchriften.bodoniStil(
              groesse: 30,
              kursiv: true,
              zeilenhoehe: 1.1,
              farbe: gesetzt ? GedankengutFarben.text : GedankengutFarben.gedaempft,
              leuchten: gesetzt
                  ? [Shadow(color: GedankengutFarben.ultramarin.withValues(alpha: 0.9), blurRadius: 12)]
                  : null,
            ),
          ),
        ),
        LayoutBuilder(
          builder: (context, groesse) {
            final v = vorher;
            final breite = groesse.maxWidth - 2 * _rand;
            return SizedBox(
              height: 56,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (prozent)
                    Positioned(
                      left: _rand + breite / 2,
                      top: 16,
                      child: Container(width: 1, height: 12, color: GedankengutFarben.linieGepunktet),
                    ),
                  if (v != null) ...[
                    Positioned(
                      left: _rand + breite * v / 100,
                      top: 14,
                      child: Container(width: 1, height: 16, color: const Color(0xFF5C6499)),
                    ),
                    Positioned(
                      left: _rand + breite * v / 100 - 40,
                      width: 80,
                      top: 36,
                      child: Text('VORHER $v', textAlign: TextAlign.center, style: klein),
                    ),
                  ],
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: 44,
                    child: SliderTheme(
                      data: SliderThemeData(
                        trackHeight: 2,
                        activeTrackColor: gesetzt ? GedankengutFarben.magenta : GedankengutFarben.linie,
                        inactiveTrackColor: GedankengutFarben.linie,
                        thumbColor: gesetzt ? GedankengutFarben.magentaHell : GedankengutFarben.gedaempft,
                        overlayColor: GedankengutFarben.magenta.withValues(alpha: 0.15),
                        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
                        overlayShape: const RoundSliderOverlayShape(overlayRadius: _rand),
                        tickMarkShape: SliderTickMarkShape.noTickMark,
                        showValueIndicator: ShowValueIndicator.never,
                      ),
                      child: Semantics(
                        label: prozent ? 'Sicherheit' : 'Stärke',
                        child: Slider(
                          value: (w ?? 50).toDouble(),
                          min: 0,
                          max: 100,
                          divisions: 20,
                          semanticFormatterCallback: (x) =>
                              gesetzt ? (prozent ? '${x.round()} Prozent' : '${x.round()} von 100') : 'nicht angegeben',
                          onChanged: (x) => beiAenderung(x.round()),
                          // Noch nicht angegeben und genau auf die Mitte
                          // getippt: Der Wert ändert sich nicht, also kommt kein
                          // `onChanged` – trotzdem soll „50“ gelten.
                          onChangeEnd: (x) {
                            if (!gesetzt) beiAenderung(x.round());
                          },
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _rand - 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(prozent ? '0 % · AUF KEINEN FALL' : '0 · KAUM', style: klein),
                ),
              ),
              if (prozent) ...[
                const SizedBox(width: 8),
                Text('50 %', style: klein),
              ],
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(prozent ? '100 % · SICHER' : '100 · SEHR STARK', style: klein),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// Roh-Ansicht im Buch (Entwurf AF1)
// =============================================================================

/// Ein mit Leitfragen geschriebener Eintrag in der Roh-Ansicht des Buchs
/// („ROH ⇄“ – und solange die Buch-Fassung noch entsteht): die Fragen
/// leuchtend-kursiv wie beim Schreiben, übersprungene Fragen blass, darunter
/// deine Antworten. Körperstellen und Stärke stehen als kleine Zeilen dabei.
///
/// Die Zeile „Gefühle: …“ fehlt hier bewusst – die Gefühle stehen schon in
/// der Gefühlszeile unter dem Titel.
class ModusRohText extends StatelessWidget {
  const ModusRohText({
    super.key,
    required this.stand,
    required this.textStil,
    this.gefuehleGewaehlt = false,
    this.rueckblickTeil,
  });

  final ModusStand stand;

  /// Ein angehängter Rückblick (Phase 3c) – darunter mit „↺ RÜCKBLICK · …“.
  final RueckblickTeil? rueckblickTeil;

  /// Stil der Antworten (wie der übrige Rohtext auf der Buchseite).
  final TextStyle textStil;

  /// Wurden Gefühle aus dem Gefühlsrad gewählt? Dann gilt die Gefühle-Frage
  /// als beantwortet, auch wenn darunter kein eigener Text steht.
  final bool gefuehleGewaehlt;

  @override
  Widget build(BuildContext context) {
    final klein = GedankengutSchriften.beschriftung.copyWith(fontSize: 9.5, letterSpacing: 1.7);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < stand.antworten.length; i++)
          ..._frage(stand, i, klein),
        if (rueckblickTeil case final r?) ...[
          Padding(
            padding: const EdgeInsets.only(top: 26),
            child: Text('↺ Rückblick · ${r.datum}'.toUpperCase(), style: rueckblickBeschriftung),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < r.stand.antworten.length; i++)
            ..._frage(r.stand, i, klein),
        ],
      ],
    );
  }

  List<Widget> _frage(ModusStand stand, int i, TextStyle klein) {
    final frage = stand.modus.fragen[i];
    final a = stand.antworten[i];
    final beantwortet = !a.istLeer || (frage.art == FragenArt.gefuehle && gefuehleGewaehlt);
    return [
      Padding(
        padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
        child: Text(
          '$fragenZeichen${frage.text}',
          style: (beantwortet ? _frageStil : _frageBlassStil).copyWith(fontSize: 14),
        ),
      ),
      if (a.koerper.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Text('Im Körper · ${a.koerper.join(', ')}'.toUpperCase(), style: klein),
        ),
      if (a.text.trim().isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Text(a.text, style: textStil),
        ),
      if (a.staerke case final s?)
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Text(
            (frage.art == FragenArt.sicherheit ? '$s % sicher' : 'Stärke $s / 100').toUpperCase(),
            style: klein,
          ),
        ),
    ];
  }
}
