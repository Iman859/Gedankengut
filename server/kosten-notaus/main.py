"""Einstiegspunkt für Cloud Run functions.

Google ruft „notaus“ bei jeder Pub/Sub-Nachricht des Budgets auf. Die eigentliche
Logik steckt in notaus.py; hier wird nur die angemeldete HTTP-Sitzung erzeugt.
Die Funktion läuft als eigenes Dienstkonto (ohne Schlüsseldatei); google.auth holt
das Zugangstoken automatisch vom Metadaten-Server.
"""

import functions_framework
import google.auth
from google.auth.transport.requests import AuthorizedSession

from notaus import verarbeiten

_sitzung = None


def sitzung():
    """Eine HTTP-Sitzung pro Instanz, angemeldet mit dem Dienstkonto der Funktion."""
    global _sitzung
    if _sitzung is None:
        anmeldung, _ = google.auth.default(scopes=["https://www.googleapis.com/auth/cloud-platform"])
        _sitzung = AuthorizedSession(anmeldung)
    return _sitzung


@functions_framework.cloud_event
def notaus(ereignis):
    verarbeiten(ereignis.data, sitzung())
