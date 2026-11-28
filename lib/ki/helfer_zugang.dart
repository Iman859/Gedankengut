// =============================================================================
// helfer_zugang.dart – Adresse und Schlüssel des Buch-Helfers
// =============================================================================
//
// Damit die App ihre Einträge an den Buch-Helfer (den kleinen Server, der die
// Buch-Fassung erstellt) schicken darf, braucht sie zwei Dinge:
//   - die ADRESSE des Helfers (z. B. „https://helfer.example.org“) und
//   - den geheimen SCHLÜSSEL (wie ein Passwort).
//
// Beides gibst du EINMAL im Bildschirm „Buch-Helfer“ ein. Es steht bewusst
// NICHT im Code: Das Repo ist öffentlich, und Adresse und Schlüssel sind privat.
//
// WO WIRD ES GESPEICHERT?
//   Im Paket `flutter_secure_storage`. Auf Android verschlüsselt es die Werte
//   mit einem Schlüssel aus dem „Android Keystore“ – einem geschützten Bereich,
//   den andere Apps nicht auslesen können. Die Werte liegen also NICHT in der
//   Tagebuch-Datenbank und auch nicht im Klartext auf dem Gerät.
//
// NEU IN DIESER DATEI: `abstract class` + `implements`
//   `ZugangsSpeicher` beschreibt nur, WAS ein Speicher können muss (laden,
//   speichern, löschen) – nicht WIE. Es gibt zwei Umsetzungen:
//     - `SichererZugangsSpeicher` (echt, für die App),
//     - `ZugangsSpeicherImArbeitsspeicher` (für Tests, ohne Android).
//   So können Tests den Bildschirm prüfen, ohne ein echtes Handy zu brauchen.
// =============================================================================

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Adresse + Schlüssel des Buch-Helfers.
class HelferZugang {
  const HelferZugang({required this.adresse, required this.schluessel});

  /// Basis-Adresse, z. B. `https://helfer.example.org` (ohne „/“ am Ende).
  final String adresse;

  /// Der geheime Schlüssel (mindestens 32 Zeichen, siehe Helfer).
  final String schluessel;
}

/// Prüft und vereinheitlicht eine eingegebene Adresse.
///
/// Gibt die bereinigte Adresse zurück (ohne Leerzeichen und ohne „/“ am Ende)
/// oder wirft eine [FormatException] mit einer verständlichen Meldung.
///
/// Erlaubt ist nur `https://` – sonst würden deine Einträge unverschlüsselt
/// durchs Internet gehen.
String adresseBereinigen(String eingabe) {
  var adresse = eingabe.trim();
  while (adresse.endsWith('/')) {
    adresse = adresse.substring(0, adresse.length - 1);
  }
  final uri = Uri.tryParse(adresse);
  if (adresse.isEmpty || uri == null) {
    throw const FormatException('Bitte die Adresse des Buch-Helfers eingeben.');
  }
  if (uri.scheme != 'https') {
    throw const FormatException('Die Adresse muss mit https:// beginnen.');
  }
  if (uri.host.isEmpty) {
    throw const FormatException('Die Adresse ist unvollständig.');
  }
  return adresse;
}

/// Prüft einen eingegebenen Schlüssel und gibt ihn ohne Leerraum zurück.
/// Wirft eine [FormatException], wenn er offensichtlich nicht stimmen kann.
String schluesselBereinigen(String eingabe) {
  // Beim Kopieren rutschen gern Leerzeichen oder Zeilenumbrüche mit hinein.
  final schluessel = eingabe.replaceAll(RegExp(r'\s'), '');
  if (schluessel.isEmpty) {
    throw const FormatException('Bitte den Schlüssel eingeben.');
  }
  if (schluessel.length < 32) {
    throw const FormatException(
      'Der Schlüssel ist zu kurz – wurde er vollständig kopiert?',
    );
  }
  return schluessel;
}

/// Beschreibt, was ein Speicher für den [HelferZugang] können muss.
abstract class ZugangsSpeicher {
  /// Liefert den gespeicherten Zugang – oder `null`, wenn noch keiner da ist.
  Future<HelferZugang?> laden();

  /// Speichert (bzw. ersetzt) den Zugang.
  Future<void> speichern(HelferZugang zugang);

  /// Löscht den Zugang.
  Future<void> loeschen();
}

/// Der echte Speicher: verschlüsselt im Android Keystore.
class SichererZugangsSpeicher implements ZugangsSpeicher {
  SichererZugangsSpeicher([FlutterSecureStorage? speicher])
    : _speicher = speicher ?? const FlutterSecureStorage();

  final FlutterSecureStorage _speicher;

  // Die Namen, unter denen die beiden Werte abgelegt werden.
  static const _adresseName = 'helfer_adresse';
  static const _schluesselName = 'helfer_schluessel';

  @override
  Future<HelferZugang?> laden() async {
    final adresse = await _speicher.read(key: _adresseName);
    final schluessel = await _speicher.read(key: _schluesselName);
    if (adresse == null || schluessel == null) return null;
    return HelferZugang(adresse: adresse, schluessel: schluessel);
  }

  @override
  Future<void> speichern(HelferZugang zugang) async {
    await _speicher.write(key: _adresseName, value: zugang.adresse);
    await _speicher.write(key: _schluesselName, value: zugang.schluessel);
  }

  @override
  Future<void> loeschen() async {
    await _speicher.delete(key: _adresseName);
    await _speicher.delete(key: _schluesselName);
  }
}

/// Ein Speicher nur im Arbeitsspeicher – für Tests (vergisst alles beim Beenden).
class ZugangsSpeicherImArbeitsspeicher implements ZugangsSpeicher {
  ZugangsSpeicherImArbeitsspeicher([this._zugang]);

  HelferZugang? _zugang;

  @override
  Future<HelferZugang?> laden() async => _zugang;

  @override
  Future<void> speichern(HelferZugang zugang) async => _zugang = zugang;

  @override
  Future<void> loeschen() async => _zugang = null;
}
