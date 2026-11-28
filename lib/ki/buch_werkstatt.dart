// =============================================================================
// buch_werkstatt.dart – Hier entstehen die Buch-Fassungen
// =============================================================================
//
// Die Werkstatt ist eine Warteschlange: Sie sucht alle Einträge, die noch
// keine (oder eine veraltete) Buch-Fassung haben, schickt sie NACHEINANDER an
// den Buch-Helfer und speichert das Ergebnis. Älteste zuerst.
//
// WANN ARBEITET SIE?
//   Immer, wenn jemand `anstossen()` aufruft – die Schreibseite tut das beim
//   App-Start, bei der Rückkehr in die App und immer dann, wenn du eine Seite
//   VERLÄSST (Neue Seite, Übersicht öffnen, App schließen). Läuft sie schon,
//   merkt sie sich den Anstoß und schaut danach noch einmal nach.
//
// DER EINTRAG, AN DEM DU GERADE SCHREIBST, wartet ([inBearbeitung]). Sonst
//   würde bei jedem Weiterschreiben eine neue Fassung angefragt.
//
// WENN ETWAS SCHIEFGEHT (siehe HelferFehler.wiederholen):
//   - kein Netz, Server startet neu, beschäftigt … → Pause (1, 5, 15, 30 Min),
//     danach beim nächsten Anstoß weiter;
//   - Nutzungslimit erreicht → 60 Minuten Pause;
//   - falscher Schlüssel → Stopp, bis der Zugang im Buch-Helfer geändert wird;
//   - Eintrag zu lang o. Ä. → diesen Eintrag überspringen (bis er sich ändert).
//   Eingetragen wird nie etwas Halbes: Entweder das ganze Ergebnis oder nichts.
//
// NEU IN DIESER DATEI: `ValueNotifier`
//   Ein Wert, auf den andere „hören“ können. Ändert er sich, werden alle
//   Zuhörer benachrichtigt – so kann die Buchseite (4d-3) z. B. anzeigen,
//   welcher Eintrag gerade geschrieben wird.
// =============================================================================

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../daten/datenbank.dart';
import 'helfer_client.dart';
import 'helfer_zugang.dart';

class BuchWerkstatt {
  BuchWerkstatt({
    required this.datenbank,
    required this.zugangsSpeicher,
    this._httpClient,
    DateTime Function()? uhr,
  }) : _uhr = uhr ?? DateTime.now;

  final GedankengutDatenbank datenbank;
  final ZugangsSpeicher zugangsSpeicher;

  /// Nur für Tests: vorgetäuschter Server. `null` = echtes Internet.
  final http.Client? _httpClient;
  final DateTime Function() _uhr;

  /// Pausen nach wiederholbaren Fehlern (1., 2., 3., ab 4. Fehlschlag).
  static const List<Duration> pausen = [
    Duration(minutes: 1),
    Duration(minutes: 5),
    Duration(minutes: 15),
    Duration(minutes: 30),
  ];

  /// Pause, wenn das Nutzungslimit des Abos erreicht ist.
  static const Duration limitPause = Duration(minutes: 60);

  /// Der Eintrag, der gerade an den Helfer geschickt wird (`null` = keiner).
  final ValueNotifier<int?> inArbeit = ValueNotifier<int?>(null);

  /// Das Problem, das die Werkstatt gerade aufhält (Code wie bei
  /// [HelferFehler], zusätzlich `kein_zugang`) – `null`, wenn alles läuft.
  final ValueNotifier<String?> problem = ValueNotifier<String?>(null);

  /// Der Eintrag, der gerade auf der Schreibseite offen ist. Er wird
  /// übersprungen, bis du die Seite verlässt (dann setzt die Schreibseite
  /// das wieder auf `null`).
  int? inBearbeitung;

  bool _laeuft = false;
  bool _nochmal = false;
  Future<void> _lauf = Future.value();
  DateTime? _pauseBis;
  int _fehlschlaege = 0;

  /// Einträge, die der Helfer endgültig abgelehnt hat (z. B. zu lang) – mit
  /// dem Text, der abgelehnt wurde. Ändert sich der Text, wird es erneut versucht.
  final Map<int, String> _abgelehnt = {};

  /// Ist die Werkstatt gerade in einer Pause?
  bool get pausiert {
    final bis = _pauseBis;
    return bis != null && _uhr().isBefore(bis);
  }

  /// Bittet die Werkstatt, nach Arbeit zu schauen. Das zurückgegebene Future
  /// ist fertig, wenn sie (vorerst) nichts mehr zu tun hat.
  Future<void> anstossen() {
    if (_laeuft) {
      _nochmal = true; // nach dem aktuellen Durchgang noch einmal schauen
      return _lauf;
    }
    _laeuft = true;
    _lauf = _arbeiten();
    return _lauf;
  }

  /// Nach dem Ändern von Adresse/Schlüssel: alle Pausen und Probleme vergessen
  /// und sofort neu anfangen.
  Future<void> zugangGeaendert() {
    _pauseBis = null;
    _fehlschlaege = 0;
    problem.value = null;
    return anstossen();
  }

  Future<void> _arbeiten() async {
    try {
      do {
        _nochmal = false;
        await _durchgang();
      } while (_nochmal && !pausiert && problem.value != 'nicht_angemeldet');
    } catch (fehler) {
      // Unerwartet (z. B. Datenbank geschlossen): nicht abstürzen, beim
      // nächsten Anstoß neu versuchen.
      debugPrint('Buch-Werkstatt: unerwarteter Fehler ${fehler.runtimeType}');
    } finally {
      inArbeit.value = null;
      _laeuft = false;
    }
  }

  /// Ein Durchgang: arbeitet alle offenen Einträge ab, bis keiner mehr übrig
  /// ist oder ein Fehler zum Anhalten zwingt.
  Future<void> _durchgang() async {
    if (pausiert || problem.value == 'nicht_angemeldet') return;

    final zugang = await zugangsSpeicher.laden();
    if (zugang == null) {
      problem.value = 'kein_zugang';
      return;
    }
    if (problem.value == 'kein_zugang') problem.value = null;

    final client = HelferClient(zugang: zugang, httpClient: _httpClient);
    // Was in diesem Durchgang schon geschickt wurde (id → Text). Schutz vor
    // einer Endlosschleife, falls eine frische Fassung sofort wieder als
    // veraltet gilt (z. B. weil die Uhr des Geräts einmal falsch ging).
    final geschickt = <int, String>{};
    try {
      while (true) {
        final eintrag = await _naechsterEintrag(geschickt);
        if (eintrag == null) return; // nichts mehr zu tun

        inArbeit.value = eintrag.id;
        geschickt[eintrag.id] = eintrag.inhalt;
        final kapitel = [for (final k in await datenbank.alleKapitel()) k.titel];
        final BuchFassungErgebnis ergebnis;
        try {
          ergebnis = await client.buchFassung(inhalt: eintrag.inhalt, kapitel: kapitel);
        } on HelferFehler catch (fehler) {
          inArbeit.value = null;
          if (_nachFehlerWeitermachen(eintrag, fehler)) continue;
          return;
        }

        final uebernommen = await datenbank.buchErgebnisUebernehmen(
          id: eintrag.id,
          gesendeterInhalt: eintrag.inhalt,
          buchFassung: ergebnis.buchFassung,
          hinweis: ergebnis.hinweis,
          titel: ergebnis.titel,
          kapitelName: ergebnis.kapitel,
        );
        inArbeit.value = null;
        _fehlschlaege = 0;
        problem.value = null;
        debugPrint('Buch-Werkstatt: Eintrag ${eintrag.id} ${uebernommen ? 'fertig' : 'inzwischen geändert – später erneut'}');
      }
    } finally {
      // Den echten Client schließen; einen Test-Client verwaltet der Test.
      if (_httpClient == null) client.schliessen();
    }
  }

  /// Der nächste Eintrag, der eine (neue) Buch-Fassung braucht – oder `null`.
  Future<Eintrag?> _naechsterEintrag(Map<int, String> geschickt) async {
    for (final eintrag in await datenbank.eintraegeOhneAktuelleBuchFassung()) {
      if (eintrag.id == inBearbeitung) continue;
      if (geschickt[eintrag.id] == eintrag.inhalt) continue;
      if (eintrag.inhalt.trim().isEmpty) continue;
      if (_abgelehnt[eintrag.id] == eintrag.inhalt) continue;
      return eintrag;
    }
    return null;
  }

  /// Entscheidet nach einem Fehler, wie es weitergeht.
  /// `true` = mit dem nächsten Eintrag weitermachen, `false` = anhalten.
  bool _nachFehlerWeitermachen(Eintrag eintrag, HelferFehler fehler) {
    debugPrint('Buch-Werkstatt: Eintrag ${eintrag.id} → ${fehler.code}');
    if (fehler.code == 'nicht_angemeldet') {
      problem.value = fehler.code; // bis der Zugang geändert wird
      return false;
    }
    if (!fehler.wiederholen) {
      // Dieser Eintrag (in dieser Fassung) wird nie klappen → überspringen.
      _abgelehnt[eintrag.id] = eintrag.inhalt;
      return true;
    }
    _fehlschlaege++;
    final pause = fehler.code == 'limit'
        ? limitPause
        : pausen[math.min(_fehlschlaege, pausen.length) - 1];
    _pauseBis = _uhr().add(pause);
    problem.value = fehler.code;
    return false;
  }

  /// Gibt die Zuhörer frei (am Ende der App).
  void dispose() {
    inArbeit.dispose();
    problem.dispose();
  }
}
