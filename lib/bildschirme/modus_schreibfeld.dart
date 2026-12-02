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
class ModusLeiste extends StatelessWidget {
  const ModusLeiste({super.key, required this.stand});

  final ModusStand stand;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(40, 12, 26, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '$fragenZeichen${stand.modus.name}'.toUpperCase(),
              style: GedankengutSchriften.beschriftungLeuchtend,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(
            '${stand.antworten.length} / ${stand.modus.fragen.length}',
            style: GedankengutSchriften.beschriftung.copyWith(letterSpacing: 2.1),
          ),
        ],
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
  });

  /// Der Stand beim Öffnen.
  final ModusStand start;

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
/// mit „VORHER 70“.
class LeuchtRegler extends StatelessWidget {
  const LeuchtRegler({super.key, required this.wert, required this.beiAenderung, this.vorher});

  final int? wert;
  final int? vorher;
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
            gesetzt ? '$w' : '–',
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
                        label: 'Stärke',
                        child: Slider(
                          value: (w ?? 50).toDouble(),
                          min: 0,
                          max: 100,
                          divisions: 20,
                          semanticFormatterCallback: (x) => gesetzt ? '${x.round()} von 100' : 'nicht angegeben',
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
              Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text('0 · KAUM', style: klein))),
              const SizedBox(width: 12),
              Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text('100 · SEHR STARK', style: klein))),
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
  });

  final ModusStand stand;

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
          ..._frage(i, klein),
      ],
    );
  }

  List<Widget> _frage(int i, TextStyle klein) {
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
          child: Text('Stärke $s / 100'.toUpperCase(), style: klein),
        ),
    ];
  }
}
