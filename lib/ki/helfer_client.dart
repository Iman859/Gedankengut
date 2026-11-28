// =============================================================================
// helfer_client.dart – Mit dem Buch-Helfer sprechen
// =============================================================================
//
// Der Buch-Helfer ist ein kleiner Server (siehe `helfer/LIESMICH.md`). Er
// versteht zwei Anfragen:
//   - GET  /status       → „Bist du da?“ (Antwort: {"ok": true, "modell": …})
//   - POST /buchfassung  → schickt einen Rohtext, bekommt die Buch-Fassung,
//                          einen Titel und einen Kapitelvorschlag zurück.
//
// Jede Anfrage trägt den geheimen Schlüssel im Kopf („Authorization: Bearer …“).
// Alles läuft über HTTPS, also verschlüsselt.
//
// FEHLER: Geht etwas schief, wirft der Client einen [HelferFehler]. Er sagt,
// WAS passiert ist (`code`) und ob ein späterer neuer Versuch sinnvoll ist
// (`wiederholen`). Die Werkstatt (4d-2) entscheidet damit, wie es weitergeht.
//
// NEU IN DIESER DATEI: das Paket `http`
//   `http.Client` schickt Anfragen ins Internet. Wir bekommen ihn von außen
//   übergeben – in Tests ist das ein „MockClient“, der so tut, als wäre er der
//   Server. So lassen sich alle Fälle prüfen, ohne echte Texte zu verschicken.
// =============================================================================

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'helfer_zugang.dart';

/// Ein Fehler beim Gespräch mit dem Helfer.
class HelferFehler implements Exception {
  const HelferFehler(this.code, this.meldung, {required this.wiederholen, this.status});

  /// Kurzer, fester Name des Fehlers. Vom Helfer selbst: `nicht_angemeldet`,
  /// `ungueltige_anfrage`, `zu_lang`, `limit`, `beschaeftigt`, `zeitlimit`,
  /// `claude_fehler`, `antwort_ungueltig`, `intern`. Von der App dazu:
  /// `netz` (keine Verbindung) und `server_unbekannt` (Antwort ohne
  /// verständlichen Inhalt, z. B. wenn der Helfer gerade nicht läuft).
  final String code;

  /// Beschreibung (für das Protokoll, nicht für die Oberfläche).
  final String meldung;

  /// `true`, wenn es später noch einmal versucht werden sollte.
  final bool wiederholen;

  /// HTTP-Statuscode, falls es eine Antwort gab.
  final int? status;

  @override
  String toString() => 'HelferFehler($code, status: $status, wiederholen: $wiederholen): $meldung';
}

/// Das Ergebnis von POST /buchfassung.
class BuchFassungErgebnis {
  const BuchFassungErgebnis({
    required this.buchFassung,
    required this.titel,
    required this.kapitel,
    required this.kapitelNeu,
    required this.hinweis,
  });

  /// Die Buch-Fassung (Absätze durch Leerzeile getrennt, „⁂“ = Szenenwechsel).
  final String buchFassung;

  /// Vorgeschlagener Titel.
  final String titel;

  /// Vorgeschlagenes Kapitel.
  final String kapitel;

  /// `true`, wenn das Kapitel noch nicht existiert (neuer Vorschlag).
  final bool kapitelNeu;

  /// Meist leer; sonst, was bewusst weggelassen wurde.
  final String hinweis;

  /// Liest das Ergebnis aus der JSON-Antwort und prüft dabei jedes Feld.
  /// Wirft eine [FormatException], wenn etwas fehlt oder den falschen Typ hat.
  factory BuchFassungErgebnis.ausJson(Object? json) {
    if (json is! Map<String, dynamic>) {
      throw const FormatException('Antwort ist kein JSON-Objekt');
    }
    String text(String feld, {bool leerErlaubt = false}) {
      final wert = json[feld];
      if (wert is! String) throw FormatException('Feld „$feld“ fehlt');
      final sauber = wert.trim();
      if (!leerErlaubt && sauber.isEmpty) throw FormatException('Feld „$feld“ ist leer');
      return sauber;
    }

    final neu = json['kapitelNeu'];
    if (neu is! bool) throw const FormatException('Feld „kapitelNeu“ fehlt');
    return BuchFassungErgebnis(
      buchFassung: text('buchFassung'),
      titel: text('titel'),
      kapitel: text('kapitel'),
      kapitelNeu: neu,
      hinweis: text('hinweis', leerErlaubt: true),
    );
  }
}

/// Spricht mit dem Buch-Helfer.
class HelferClient {
  HelferClient({
    required this.zugang,
    http.Client? httpClient,
    this.zeitlimitStatus = const Duration(seconds: 20),
    this.zeitlimitBuchFassung = const Duration(seconds: 150),
  }) : _http = httpClient ?? http.Client();

  final HelferZugang zugang;
  final http.Client _http;

  /// Wie lange auf /status gewartet wird.
  final Duration zeitlimitStatus;

  /// Wie lange auf eine Buch-Fassung gewartet wird. Der Helfer selbst gibt
  /// Claude bis zu 120 s – plus Puffer für den Weg durchs Internet.
  final Duration zeitlimitBuchFassung;

  Map<String, String> get _kopf => {
    'Authorization': 'Bearer ${zugang.schluessel}',
    'Content-Type': 'application/json; charset=utf-8',
  };

  Uri _ziel(String pfad) => Uri.parse('${zugang.adresse}$pfad');

  /// Fragt, ob der Helfer erreichbar ist und der Schlüssel stimmt.
  /// Gibt das Modell zurück (z. B. „opus“).
  Future<String> status() async {
    final antwort = await _senden(
      () => _http.get(_ziel('/status'), headers: _kopf),
      zeitlimitStatus,
    );
    final json = _jsonOderNull(antwort);
    if (json is Map && json['ok'] == true && json['modell'] is String) {
      return json['modell'] as String;
    }
    throw const HelferFehler(
      'server_unbekannt',
      'Antwort auf /status ist nicht die des Buch-Helfers',
      wiederholen: true,
      status: 200,
    );
  }

  /// Schickt einen Rohtext und bekommt die Buch-Fassung zurück.
  /// [kapitel] = die Namen der vorhandenen Kapitel (für den Kapitelvorschlag).
  Future<BuchFassungErgebnis> buchFassung({
    required String inhalt,
    required List<String> kapitel,
  }) async {
    final antwort = await _senden(
      () => _http.post(
        _ziel('/buchfassung'),
        headers: _kopf,
        body: jsonEncode({'inhalt': inhalt, 'kapitel': kapitel}),
      ),
      zeitlimitBuchFassung,
    );
    try {
      return BuchFassungErgebnis.ausJson(_jsonOderNull(antwort));
    } on FormatException catch (fehler) {
      throw HelferFehler(
        'antwort_ungueltig',
        'Unpassende Antwort: ${fehler.message}',
        wiederholen: true,
        status: antwort.statusCode,
      );
    }
  }

  /// Schickt eine Anfrage, wartet höchstens [zeitlimit] und wandelt alle
  /// Probleme in einen [HelferFehler] um. Gibt nur Antworten mit Status 200
  /// zurück.
  Future<http.Response> _senden(
    Future<http.Response> Function() anfrage,
    Duration zeitlimit,
  ) async {
    final http.Response antwort;
    try {
      antwort = await anfrage().timeout(zeitlimit);
    } on TimeoutException {
      throw HelferFehler('zeitlimit', 'Keine Antwort nach ${zeitlimit.inSeconds} s', wiederholen: true);
    } on http.ClientException catch (fehler) {
      // Keine Verbindung (offline, Adresse unbekannt, TLS-Problem …).
      throw HelferFehler('netz', fehler.message, wiederholen: true);
    }
    if (antwort.statusCode == 200) return antwort;

    // Fehlerantwort: Der Helfer schickt {"fehler", "meldung", "wiederholen"}.
    final json = _jsonOderNull(antwort);
    if (json is Map && json['fehler'] is String && json['wiederholen'] is bool) {
      throw HelferFehler(
        json['fehler'] as String,
        (json['meldung'] as String?) ?? '',
        wiederholen: json['wiederholen'] as bool,
        status: antwort.statusCode,
      );
    }
    // Keine Antwort des Helfers selbst (z. B. 502 vom Funnel, weil der Dienst
    // gerade neu startet). Dann lohnt sich ein späterer neuer Versuch.
    throw HelferFehler(
      antwort.statusCode == 401 ? 'nicht_angemeldet' : 'server_unbekannt',
      'HTTP ${antwort.statusCode} ohne Antwort des Buch-Helfers',
      wiederholen: antwort.statusCode != 401,
      status: antwort.statusCode,
    );
  }

  /// Versucht, den Rumpf der [antwort] als JSON zu lesen; `null`, wenn das
  /// nicht geht. Immer als UTF-8 lesen (Umlaute!), auch wenn ein Server die
  /// Zeichenkodierung einmal nicht angibt.
  static Object? _jsonOderNull(http.Response antwort) {
    try {
      return jsonDecode(utf8.decode(antwort.bodyBytes, allowMalformed: true));
    } on FormatException {
      return null;
    }
  }

  /// Gibt die Verbindung frei (am Ende aufrufen).
  void schliessen() => _http.close();
}
