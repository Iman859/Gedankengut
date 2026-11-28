"""Kosten-Not-Aus für Google Cloud.

Was passiert hier?
------------------
Google Cloud kennt keine harte Kostengrenze. Ein *Budget* kann aber in regelmäßigen
Abständen (mehrmals am Tag) eine Nachricht an ein Pub/Sub-Thema schicken. Darin steht,
wie viel im laufenden Monat bisher angefallen ist („costAmount“).

Diese Funktion bekommt jede dieser Nachrichten. Liegen die Kosten über der Grenze
(Umgebungsvariable NOTAUS_GRENZE, Standard 1.0 in der Währung des Abrechnungskontos),
trennt sie ALLE Projekte vom Abrechnungskonto. Danach kann dort nichts mehr kosten,
aber alle Dienste dieser Projekte stoppen (auch der Server und diese Funktion selbst).

Sicherheitsschalter:
- NOTAUS_SCHARF=1   → wirklich abschalten. Jeder andere Wert = Probemodus: Die Funktion
                      schreibt nur ins Protokoll, was sie tun WÜRDE.
- NOTAUS_NUR_PROJEKTE=a,b → nur diese Projekte (für Tests). Leer = alle verknüpften Projekte.

Das eigene Projekt (NOTAUS_EIGENES_PROJEKT) wird zuletzt abgeschaltet, weil die Funktion
danach selbst nicht mehr läuft.

Diese Datei hängt nicht von Google-Bibliotheken ab (die HTTP-Sitzung wird von außen
übergeben). So lässt sie sich lokal mit einer Attrappe testen.
"""

from __future__ import annotations

import base64
import json
import os

API = "https://cloudbilling.googleapis.com/v1"


class NotausFehler(Exception):
    """Mindestens ein Projekt konnte nicht abgeschaltet werden."""


def protokoll(schwere: str, meldung: str, **felder) -> None:
    """Schreibt eine Zeile im JSON-Format. Cloud Logging erkennt „severity“ und „message“."""
    print(json.dumps({"severity": schwere, "message": meldung, **felder}, ensure_ascii=False), flush=True)


def nachricht_lesen(ereignis_daten: dict) -> dict:
    """Holt die Budget-Daten aus der Pub/Sub-Nachricht (Base64-kodiertes JSON)."""
    roh = ereignis_daten["message"]["data"]
    return json.loads(base64.b64decode(roh).decode("utf-8"))


def einstellungen(umgebung: dict | None = None) -> dict:
    """Liest die Einstellungen aus den Umgebungsvariablen und prüft sie streng."""
    u = os.environ if umgebung is None else umgebung
    konto = u.get("NOTAUS_ABRECHNUNGSKONTO", "").strip()
    if not konto:
        raise ValueError("NOTAUS_ABRECHNUNGSKONTO fehlt")
    grenze = float(u.get("NOTAUS_GRENZE", "1.0"))
    if grenze < 0:
        raise ValueError("NOTAUS_GRENZE darf nicht negativ sein")
    nur = [p.strip() for p in u.get("NOTAUS_NUR_PROJEKTE", "").split(",") if p.strip()]
    return {
        "konto": konto,
        "grenze": grenze,
        "scharf": u.get("NOTAUS_SCHARF", "") == "1",
        "nur": nur,
        "eigenes": u.get("NOTAUS_EIGENES_PROJEKT", "").strip(),
    }


def verknuepfte_projekte(sitzung, konto: str) -> list[str]:
    """Alle Projekte, die gerade am Abrechnungskonto hängen (mit Seitenweise-Abruf)."""
    projekte: list[str] = []
    seite = ""
    while True:
        url = f"{API}/billingAccounts/{konto}/projects?pageSize=100"
        if seite:
            url += f"&pageToken={seite}"
        antwort = sitzung.get(url, timeout=30)
        antwort.raise_for_status()
        daten = antwort.json()
        # Achtung: Das Feld heißt „projectBillingInfo“ (Einzahl), obwohl es eine Liste ist
        # (so liefert es die echte Schnittstelle, am 28.11.2026 geprüft).
        for info in daten.get("projectBillingInfo", []):
            if info.get("billingEnabled"):
                projekte.append(info["projectId"])
        seite = daten.get("nextPageToken", "")
        if not seite:
            return projekte


def reihenfolge(projekte: list[str], eigenes: str) -> list[str]:
    """Das eigene Projekt kommt ans Ende (danach läuft die Funktion nicht mehr)."""
    return [p for p in projekte if p != eigenes] + [p for p in projekte if p == eigenes]


def abrechnung_trennen(sitzung, projekt: str) -> None:
    """Trennt ein Projekt vom Abrechnungskonto (leerer billingAccountName)."""
    antwort = sitzung.put(f"{API}/projects/{projekt}/billingInfo", json={"billingAccountName": ""}, timeout=30)
    antwort.raise_for_status()


def verarbeiten(ereignis_daten: dict, sitzung, umgebung: dict | None = None) -> list[str]:
    """Hauptlogik. Gibt die Projekte zurück, die abgeschaltet wurden (bzw. würden)."""
    e = einstellungen(umgebung)
    budget = nachricht_lesen(ereignis_daten)
    kosten = float(budget["costAmount"])        # fehlt das Feld, ist das ein Fehler (KeyError)
    waehrung = budget.get("currencyCode", "?")

    if kosten <= e["grenze"]:
        protokoll("INFO", f"Kosten {kosten:.2f} {waehrung} ≤ Grenze {e['grenze']:.2f} – alles gut",
                  kosten=kosten, grenze=e["grenze"], budget=budget.get("budgetDisplayName"))
        return []

    projekte = verknuepfte_projekte(sitzung, e["konto"])
    if e["nur"]:
        projekte = [p for p in projekte if p in e["nur"]]
    projekte = reihenfolge(projekte, e["eigenes"])
    if not projekte:
        # Kosten über der Grenze, aber nichts zum Abschalten gefunden: Das ist verdächtig
        # (falsche Rechte, geänderte Schnittstelle …) und muss im Protokoll auffallen.
        protokoll("ERROR", f"Kosten {kosten:.2f} {waehrung} > Grenze, aber KEINE verknüpften Projekte gefunden",
                  kosten=kosten)

    if not e["scharf"]:
        protokoll("WARNING", f"PROBEMODUS: Kosten {kosten:.2f} {waehrung} > Grenze {e['grenze']:.2f} – "
                  f"würde Abrechnung trennen für: {', '.join(projekte) or '(keine Projekte)'}",
                  kosten=kosten, projekte=projekte, scharf=False)
        return projekte

    protokoll("CRITICAL", f"NOT-AUS: Kosten {kosten:.2f} {waehrung} > Grenze {e['grenze']:.2f} – "
              f"trenne Abrechnung für: {', '.join(projekte) or '(keine Projekte)'}",
              kosten=kosten, projekte=projekte, scharf=True)
    fehler = []
    for projekt in projekte:
        try:
            abrechnung_trennen(sitzung, projekt)
            protokoll("CRITICAL", f"Abrechnung getrennt: {projekt}", projekt=projekt)
        except Exception as ausnahme:  # weitermachen, damit die übrigen Projekte trotzdem gestoppt werden
            fehler.append(projekt)
            protokoll("ERROR", f"Konnte {projekt} nicht trennen: {ausnahme}", projekt=projekt)
    if fehler:
        raise NotausFehler(f"Nicht getrennt: {', '.join(fehler)}")
    return projekte
