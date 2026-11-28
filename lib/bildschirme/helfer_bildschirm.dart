// =============================================================================
// helfer_bildschirm.dart – Verbindung zum Buch-Helfer einrichten
// =============================================================================
//
// Hier gibst du EINMAL die Adresse und den Schlüssel des Buch-Helfers ein
// (beides steht in deinem Passwortmanager). „Speichern & testen“ legt beides
// verschlüsselt auf dem Gerät ab und fragt den Helfer, ob er erreichbar ist
// und den Schlüssel akzeptiert. Ist schon ein Zugang gespeichert, wird beim
// Öffnen automatisch geprüft – drücken musst du nur, wenn du etwas änderst.
//
// Erreichbar über das Zahnrad oben rechts in der Übersicht.
//
// NEU IN DIESER DATEI: `AutofillGroup` + `autofillHints`
//   Damit erkennt Android, dass hier eine Adresse und ein Passwort eingegeben
//   werden – und der Google Passwortmanager kann beides direkt einsetzen.
// =============================================================================

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../design/farben.dart';
import '../design/leuchtlinien.dart';
import '../design/neon_knopf.dart';
import '../design/punktraster.dart';
import '../design/schriften.dart';
import '../ki/helfer_client.dart';
import '../ki/helfer_zugang.dart';

/// Übersetzt einen [HelferFehler] in einen verständlichen Satz für dich.
String fehlerMeldung(HelferFehler fehler) => switch (fehler.code) {
  'nicht_angemeldet' =>
    'Der Schlüssel stimmt nicht. Bitte noch einmal vollständig aus dem Passwortmanager kopieren.',
  'netz' => 'Keine Verbindung. Ist das Internet an und die Adresse richtig?',
  'zeitlimit' => 'Der Buch-Helfer antwortet nicht. Bitte später noch einmal versuchen.',
  'server_unbekannt' =>
    'Unter dieser Adresse antwortet nicht der Buch-Helfer – oder er startet gerade neu.',
  'limit' => 'Das Claude-Kontingent ist gerade aufgebraucht. Später geht es weiter.',
  _ => 'Unerwartete Antwort (${fehler.code}). Bitte später noch einmal versuchen.',
};

/// Der Bildschirm „Buch-Helfer“.
class HelferBildschirm extends StatefulWidget {
  const HelferBildschirm({
    super.key,
    required this.speicher,
    this.beiGespeichert,
    this.httpClient,
  });

  /// Wo Adresse und Schlüssel gespeichert werden.
  final ZugangsSpeicher speicher;

  /// Wird nach dem Speichern aufgerufen (die Werkstatt fängt dann neu an).
  final VoidCallback? beiGespeichert;

  /// Nur für Tests: ein vorgetäuschter Server. Sonst `null` = echtes Internet.
  final http.Client? httpClient;

  @override
  State<HelferBildschirm> createState() => _HelferBildschirmState();
}

class _HelferBildschirmState extends State<HelferBildschirm> {
  final _adresse = TextEditingController();
  final _schluessel = TextEditingController();

  /// Schlüssel im Klartext zeigen? (Auge-Symbol)
  bool _schluesselSichtbar = false;

  /// Läuft gerade „Speichern & testen“?
  bool _prueft = false;

  /// Ergebnis der letzten Prüfung: `true` = verbunden, `false` = Problem,
  /// `null` = noch nicht geprüft.
  bool? _verbunden;

  /// Text unter dem Knopf (Erfolg oder Problem).
  String? _meldung;

  @override
  void initState() {
    super.initState();
    _vorhandenenZugangLaden();
  }

  @override
  void dispose() {
    _adresse.dispose();
    _schluessel.dispose();
    super.dispose();
  }

  /// Füllt die Felder mit dem bereits gespeicherten Zugang (falls vorhanden)
  /// und prüft gleich die Verbindung – so siehst du sofort, ob alles passt,
  /// ohne etwas drücken zu müssen.
  Future<void> _vorhandenenZugangLaden() async {
    final zugang = await widget.speicher.laden();
    if (!mounted || zugang == null) return;
    setState(() {
      _adresse.text = zugang.adresse;
      _schluessel.text = zugang.schluessel;
      _prueft = true;
    });
    await _testen(zugang);
  }

  /// Fragt den Helfer, ob er erreichbar ist und den Schlüssel akzeptiert,
  /// und zeigt das Ergebnis an.
  Future<void> _testen(HelferZugang zugang) async {
    final client = HelferClient(zugang: zugang, httpClient: widget.httpClient);
    bool verbunden;
    String meldung;
    try {
      final modell = await client.status();
      verbunden = true;
      meldung = 'Verbunden · Modell $modell';
    } on HelferFehler catch (fehler) {
      verbunden = false;
      meldung = fehlerMeldung(fehler);
    } finally {
      // Den echten Client schließen; einen Test-Client verwaltet der Test.
      if (widget.httpClient == null) client.schliessen();
    }

    if (!mounted) return;
    setState(() {
      _prueft = false;
      _verbunden = verbunden;
      _meldung = meldung;
    });
  }

  /// Prüft die Eingaben, speichert sie und testet die Verbindung.
  Future<void> _speichernUndTesten() async {
    FocusScope.of(context).unfocus(); // Tastatur schließen

    final HelferZugang zugang;
    try {
      zugang = HelferZugang(
        adresse: adresseBereinigen(_adresse.text),
        schluessel: schluesselBereinigen(_schluessel.text),
      );
    } on FormatException catch (fehler) {
      setState(() {
        _verbunden = false;
        _meldung = fehler.message;
      });
      return;
    }

    setState(() {
      _prueft = true;
      _verbunden = null;
      _meldung = null;
      // Bereinigte Werte zurück in die Felder (z. B. ohne „/“ am Ende).
      _adresse.text = zugang.adresse;
      _schluessel.text = zugang.schluessel;
    });

    // Speichern auch dann, wenn der Test gleich scheitert (z. B. offline) –
    // die Werkstatt versucht es später ohnehin erneut.
    await widget.speicher.speichern(zugang);
    widget.beiGespeichert?.call();
    await _testen(zugang);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: Punktraster()),
          const Buchruecken(),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(34, 12, 26, 32),
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    NeonKnopf(
                      symbol: Icons.chevron_left,
                      hinweis: 'Zurück',
                      beiDruck: () => Navigator.of(context).pop(),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(6, 14, 0, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Buch-Helfer', style: GedankengutSchriften.seitenTitel),
                          const SizedBox(height: 6),
                          Text('VERBINDUNG FÜR DIE BUCH-FASSUNG',
                              style: GedankengutSchriften.beschriftung),
                          const SizedBox(height: 18),
                          Text(
                            'Adresse und Schlüssel stehen in deinem Passwortmanager '
                            '(Eintrag „Gedankengut-Helfer“). Sie werden verschlüsselt '
                            'auf diesem Gerät gespeichert.',
                            style: GedankengutSchriften.vorschau.copyWith(
                              color: GedankengutFarben.gedaempft,
                            ),
                          ),
                          const SizedBox(height: 26),
                          _feld(
                            beschriftung: 'ADRESSE',
                            controller: _adresse,
                            hinweis: 'https://…',
                            tastatur: TextInputType.url,
                            autofill: const [AutofillHints.url],
                          ),
                          const SizedBox(height: 18),
                          _feld(
                            beschriftung: 'SCHLÜSSEL',
                            controller: _schluessel,
                            hinweis: 'einfügen',
                            tastatur: TextInputType.visiblePassword,
                            autofill: const [AutofillHints.password],
                            verdeckt: !_schluesselSichtbar,
                            zusatz: IconButton(
                              tooltip: _schluesselSichtbar ? 'Schlüssel verbergen' : 'Schlüssel zeigen',
                              icon: Icon(
                                _schluesselSichtbar ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                color: GedankengutFarben.knopfSymbol,
                                size: 20,
                              ),
                              onPressed: () => setState(() => _schluesselSichtbar = !_schluesselSichtbar),
                            ),
                          ),
                          const SizedBox(height: 26),
                          _knopf(),
                          if (_meldung != null) ...[
                            const SizedBox(height: 18),
                            _ergebnis(),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Ein beschriftetes Eingabefeld im Stil der Papierkarten.
  Widget _feld({
    required String beschriftung,
    required TextEditingController controller,
    required String hinweis,
    required TextInputType tastatur,
    required List<String> autofill,
    bool verdeckt = false,
    Widget? zusatz,
  }) {
    final rand = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: GedankengutFarben.linie),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(beschriftung, style: GedankengutSchriften.beschriftung),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          keyboardType: tastatur,
          autofillHints: autofill,
          obscureText: verdeckt,
          // Keine Autokorrektur und keine Vorschläge – sonst „verbessert“ die
          // Tastatur Adresse oder Schlüssel.
          autocorrect: false,
          enableSuggestions: false,
          style: GedankengutSchriften.vorschau.copyWith(color: GedankengutFarben.text),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: GedankengutFarben.papier,
            hintText: hinweis,
            hintStyle: GedankengutSchriften.vorschau.copyWith(color: GedankengutFarben.gedaempft),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            border: rand,
            enabledBorder: rand,
            focusedBorder: rand.copyWith(
              borderSide: const BorderSide(color: GedankengutFarben.ultramarinHell),
            ),
            suffixIcon: zusatz,
          ),
        ),
      ],
    );
  }

  /// Der Knopf „Speichern & testen“ (Magenta-Rand wie „Als Buch lesen“).
  Widget _knopf() {
    final rundung = BorderRadius.circular(12);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: rundung,
        onTap: _prueft ? null : _speichernUndTesten,
        child: Ink(
          height: 52,
          decoration: BoxDecoration(
            color: const Color(0xFF0F0B26),
            borderRadius: rundung,
            border: Border.all(color: GedankengutFarben.magenta.withValues(alpha: 0.8)),
            boxShadow: GedankengutFarben.flaechenLeuchten(GedankengutFarben.magenta, radius: 18),
          ),
          child: Center(
            child: Text(
              _prueft ? 'Prüfe …' : 'Speichern & testen',
              style: GedankengutSchriften.knopf,
            ),
          ),
        ),
      ),
    );
  }

  /// Das Ergebnis der Prüfung mit leuchtendem Punkt (blau = gut, magenta = Problem).
  Widget _ergebnis() {
    final farbe = _verbunden == true ? GedankengutFarben.ultramarin : GedankengutFarben.magenta;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 7),
          child: Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: farbe,
              shape: BoxShape.circle,
              boxShadow: GedankengutFarben.flaechenLeuchten(farbe, radius: 8),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            // Erfolg in Versalien wie alle leuchtenden Beschriftungen.
            _verbunden == true ? _meldung!.toUpperCase() : _meldung!,
            style: _verbunden == true
                ? GedankengutSchriften.beschriftungLeuchtend
                : GedankengutSchriften.vorschau.copyWith(color: GedankengutFarben.magentaHell),
          ),
        ),
      ],
    );
  }
}
