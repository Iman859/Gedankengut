"""Tests für den Kosten-Not-Aus. Aufruf: python3 -m unittest -v test_notaus

Statt Googles Abrechnungs-Schnittstelle wird eine Attrappe („FalscheSitzung“) benutzt,
die sich merkt, welche Aufrufe passiert wären.
"""

import base64
import io
import json
import unittest
from contextlib import redirect_stdout

import notaus

KONTO = "AAAAAA-BBBBBB-CCCCCC"
UMGEBUNG = {"NOTAUS_ABRECHNUNGSKONTO": KONTO, "NOTAUS_EIGENES_PROJEKT": "gedankengut"}


def ereignis(kosten, **mehr):
    budget = {"budgetDisplayName": "Test", "costAmount": kosten, "budgetAmount": 1.0,
              "currencyCode": "EUR", **mehr}
    return {"message": {"data": base64.b64encode(json.dumps(budget).encode()).decode()}}


class Antwort:
    def __init__(self, daten=None, status=200):
        self._daten, self.status = daten or {}, status

    def json(self):
        return self._daten

    def raise_for_status(self):
        if self.status >= 400:
            raise RuntimeError(f"HTTP {self.status}")


class FalscheSitzung:
    def __init__(self, seiten, kaputt=()):
        self.seiten = seiten              # Liste von Antwort-Seiten für die Projektliste
        self.kaputt = set(kaputt)         # Projekte, bei denen das Trennen fehlschlägt
        self.gets, self.puts = [], []

    def get(self, url, timeout):
        self.gets.append(url)
        return Antwort(self.seiten[len(self.gets) - 1])

    def put(self, url, json, timeout):
        projekt = url.split("/projects/")[1].split("/")[0]
        self.puts.append((projekt, json))
        return Antwort(status=500 if projekt in self.kaputt else 200)


def seite(*projekte, weiter=""):
    infos = [{"projectId": p, "billingEnabled": an} for p, an in projekte]
    return {"projectBillingInfo": infos, "nextPageToken": weiter}


# Echte Antwort der Cloud-Billing-Schnittstelle (Aufbau vom 28.11.2026, GET billingAccounts/…/projects; Nummer erfunden)
ECHTE_ANTWORT = {
    "projectBillingInfo": [{
        "name": "projects/gedankengut/billingInfo",
        "projectId": "gedankengut",
        "billingAccountName": "billingAccounts/AAAAAA-BBBBBB-CCCCCC",
        "billingEnabled": True,
    }],
    "nextPageToken": "",
}


def leise(funktion, *args, **kwargs):
    """Führt aus und gibt (Ergebnis, Protokollzeilen als dicts) zurück."""
    puffer = io.StringIO()
    with redirect_stdout(puffer):
        ergebnis = funktion(*args, **kwargs)
    return ergebnis, [json.loads(z) for z in puffer.getvalue().splitlines()]


class NotausTests(unittest.TestCase):
    def test_unter_grenze_nichts_tun(self):
        s = FalscheSitzung([])
        ergebnis, zeilen = leise(notaus.verarbeiten, ereignis(0.0), s, UMGEBUNG)
        self.assertEqual(ergebnis, [])
        self.assertEqual((s.gets, s.puts), ([], []))
        self.assertEqual(zeilen[0]["severity"], "INFO")

    def test_genau_auf_grenze_nichts_tun(self):
        s = FalscheSitzung([])
        ergebnis, _ = leise(notaus.verarbeiten, ereignis(1.0), s, UMGEBUNG)
        self.assertEqual((ergebnis, s.puts), ([], []))

    def test_probemodus_trennt_nicht(self):
        s = FalscheSitzung([seite(("gedankengut", True))])
        ergebnis, zeilen = leise(notaus.verarbeiten, ereignis(5.0), s, UMGEBUNG)
        self.assertEqual(ergebnis, ["gedankengut"])
        self.assertEqual(s.puts, [])
        self.assertIn("PROBEMODUS", zeilen[0]["message"])

    def test_scharf_trennt_alle_eigenes_zuletzt(self):
        s = FalscheSitzung([seite(("gedankengut", True), ("fremd", True), ("aus", False))])
        ergebnis, _ = leise(notaus.verarbeiten, ereignis(5.0), s, {**UMGEBUNG, "NOTAUS_SCHARF": "1"})
        self.assertEqual(ergebnis, ["fremd", "gedankengut"])
        self.assertEqual(s.puts, [("fremd", {"billingAccountName": ""}),
                                  ("gedankengut", {"billingAccountName": ""})])

    def test_nur_scharf_bei_genau_1(self):
        for wert in ("", "0", "true", "ja", " 1"):
            s = FalscheSitzung([seite(("gedankengut", True))])
            leise(notaus.verarbeiten, ereignis(5.0), s, {**UMGEBUNG, "NOTAUS_SCHARF": wert})
            self.assertEqual(s.puts, [], wert)

    def test_mehrere_seiten(self):
        s = FalscheSitzung([seite(("a", True), weiter="x"), seite(("b", True))])
        ergebnis, _ = leise(notaus.verarbeiten, ereignis(5.0), s, {**UMGEBUNG, "NOTAUS_SCHARF": "1"})
        self.assertEqual(ergebnis, ["a", "b"])
        self.assertIn("pageToken=x", s.gets[1])

    def test_nur_bestimmte_projekte(self):
        s = FalscheSitzung([seite(("gedankengut", True), ("test", True))])
        umgebung = {**UMGEBUNG, "NOTAUS_SCHARF": "1", "NOTAUS_NUR_PROJEKTE": "test"}
        ergebnis, _ = leise(notaus.verarbeiten, ereignis(5.0), s, umgebung)
        self.assertEqual(ergebnis, ["test"])
        self.assertEqual([p for p, _ in s.puts], ["test"])

    def test_fehler_bei_einem_projekt_trennt_trotzdem_die_anderen(self):
        s = FalscheSitzung([seite(("kaputt", True), ("gedankengut", True))], kaputt={"kaputt"})
        with self.assertRaises(notaus.NotausFehler):
            leise(notaus.verarbeiten, ereignis(5.0), s, {**UMGEBUNG, "NOTAUS_SCHARF": "1"})
        self.assertEqual([p for p, _ in s.puts], ["kaputt", "gedankengut"])

    def test_echte_antwort_von_google(self):
        s = FalscheSitzung([ECHTE_ANTWORT])
        ergebnis, _ = leise(notaus.verarbeiten, ereignis(5.0), s, {**UMGEBUNG, "NOTAUS_SCHARF": "1"})
        self.assertEqual(ergebnis, ["gedankengut"])
        self.assertEqual(s.puts, [("gedankengut", {"billingAccountName": ""})])

    def test_keine_projekte_ueber_grenze_meldet_fehler(self):
        s = FalscheSitzung([seite()])
        ergebnis, zeilen = leise(notaus.verarbeiten, ereignis(5.0), s, UMGEBUNG)
        self.assertEqual(ergebnis, [])
        self.assertIn("ERROR", [z["severity"] for z in zeilen])

    def test_eigene_grenze(self):
        s = FalscheSitzung([seite(("gedankengut", True))])
        ergebnis, _ = leise(notaus.verarbeiten, ereignis(4.0), s, {**UMGEBUNG, "NOTAUS_GRENZE": "5"})
        self.assertEqual(ergebnis, [])

    def test_kaputte_nachricht_ist_fehler(self):
        s = FalscheSitzung([])
        kaputt = {"message": {"data": base64.b64encode(b'{"ohne": "kosten"}').decode()}}
        with self.assertRaises(KeyError):
            leise(notaus.verarbeiten, kaputt, s, UMGEBUNG)

    def test_einstellungen_streng(self):
        with self.assertRaises(ValueError):
            notaus.einstellungen({})
        with self.assertRaises(ValueError):
            notaus.einstellungen({**UMGEBUNG, "NOTAUS_GRENZE": "-1"})
        with self.assertRaises(ValueError):
            notaus.einstellungen({**UMGEBUNG, "NOTAUS_GRENZE": "abc"})


if __name__ == "__main__":
    unittest.main()
