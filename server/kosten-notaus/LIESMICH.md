# Kosten-Not-Aus

Google Cloud kennt keine harte Kostengrenze. Ein Budget verschickt nur Warnungen. Dieser kleine Dienst (Cloud Run function) zieht die Notbremse: Liegen die Kosten des Monats über der Grenze, **trennt er alle Projekte des Abrechnungskontos von der Abrechnung**. Ab dann kann nichts mehr kosten, aber alle Dienste dieser Projekte stoppen, auch der Server.

So ist der Ablauf, wie ihn Google selbst in [„Disable billing usage with notifications“](https://docs.cloud.google.com/billing/docs/how-to/disable-billing-with-notifications) beschreibt:

```
Budget ──(mehrmals täglich: bisherige Kosten)──▶ Pub/Sub-Thema ──▶ kosten-notaus
                                                                    │ Kosten > Grenze?
                                                                    ▼
                                                     Abrechnung aller Projekte trennen
```

Google meldet Kosten mit einigen Stunden Verzögerung, deshalb können bis zum Auslösen noch kleine Beträge anfallen.

## Dateien

| Datei | Inhalt |
|---|---|
| `notaus.py` | Logik, ohne Google-Bibliotheken testbar |
| `main.py` | Einstiegspunkt für Cloud Run functions (angemeldete HTTP-Sitzung) |
| `test_notaus.py` | Tests mit einer Attrappe der Abrechnungs-Schnittstelle: `python3 -m unittest -v test_notaus` |
| `requirements.txt`, `.gcloudignore` | Abhängigkeiten, nicht hochzuladende Dateien |

## Einstellungen (Umgebungsvariablen)

| Variable | Bedeutung |
|---|---|
| `NOTAUS_ABRECHNUNGSKONTO` | ID des Abrechnungskontos (Pflicht) |
| `NOTAUS_EIGENES_PROJEKT` | Projekt, in dem die Funktion läuft; wird zuletzt abgeschaltet |
| `NOTAUS_GRENZE` | Grenze in der Kontowährung (Standard `1.0`) |
| `NOTAUS_SCHARF` | nur bei genau `1` wird wirklich abgeschaltet, sonst **Probemodus** (nur Protokoll) |
| `NOTAUS_NUR_PROJEKTE` | Komma-Liste; nur diese Projekte (zum Testen mit einem Wegwerf-Projekt) |

## Einrichtung

Platzhalter in `<…>` ersetzen. Die echten Werte gehören nicht ins Repo.

```sh
PROJEKT=<projekt-id>; KONTO=<abrechnungskonto-id>; REGION=us-east1
SA=kosten-notaus@$PROJEKT.iam.gserviceaccount.com

gcloud services enable pubsub.googleapis.com cloudfunctions.googleapis.com run.googleapis.com \
  cloudbuild.googleapis.com artifactregistry.googleapis.com cloudbilling.googleapis.com \
  eventarc.googleapis.com billingbudgets.googleapis.com --project $PROJEKT

# Eigenes Dienstkonto: darf die Abrechnung trennen und die Funktion auslösen
gcloud iam service-accounts create kosten-notaus --project $PROJEKT
gcloud billing accounts add-iam-policy-binding $KONTO --member=serviceAccount:$SA --role=roles/billing.admin
gcloud projects add-iam-policy-binding $PROJEKT --member=serviceAccount:$SA --role=roles/run.invoker
gcloud projects add-iam-policy-binding $PROJEKT --member=serviceAccount:$SA --role=roles/eventarc.eventReceiver

# Thema anlegen und das (kontoweite) Budget daran hängen
gcloud pubsub topics create kosten-alarm --project $PROJEKT
gcloud billing budgets update <budget-id> --billing-account=$KONTO \
  --notifications-rule-pubsub-topic=projects/$PROJEKT/topics/kosten-alarm

# Hochladen – zuerst im Probemodus (NOTAUS_SCHARF=0)
gcloud functions deploy kosten-notaus --gen2 --project $PROJEKT --region=$REGION --runtime=python313 \
  --source=. --entry-point=notaus --trigger-topic=kosten-alarm \
  --service-account=$SA --trigger-service-account=$SA \
  --set-env-vars=NOTAUS_ABRECHNUNGSKONTO=$KONTO,NOTAUS_EIGENES_PROJEKT=$PROJEKT,NOTAUS_GRENZE=1.0,NOTAUS_SCHARF=0 \
  --memory=256Mi --max-instances=1 --ingress-settings=internal-only --no-allow-unauthenticated
```

Nach dem ersten Einschalten von Eventarc kann das Hochladen einige Minuten lang mit einem Rechtefehler scheitern. Dann kurz warten und es erneut versuchen.

Das Budget sollte Gutschriften für das Free Tier abziehen, ein Startguthaben aber **nicht**. Nur so löst der Not-Aus auch dann aus, wenn Kosten bloß vom Startguthaben gedeckt würden:
`--credit-types-treatment=include-specified-credits --filter-credit-types=FREE_TIER,SUSTAINED_USAGE_DISCOUNT,DISCOUNT`.

## Testen

```sh
# Probemodus: Meldung mit erfundenen Kosten schicken, dann ins Protokoll schauen
gcloud pubsub topics publish kosten-alarm --project $PROJEKT \
  --message='{"budgetDisplayName":"TEST","costAmount":5.0,"budgetAmount":1.0,"currencyCode":"EUR"}'
gcloud logging read 'resource.labels.service_name="kosten-notaus"' --project $PROJEKT --freshness=10m \
  --format='value(timestamp,severity,jsonPayload.message)'
```

Den Ernstfall testet man mit einem leeren Wegwerf-Projekt: Es wird mit dem Abrechnungskonto verknüpft, und die Funktion wird mit `NOTAUS_SCHARF=1,NOTAUS_NUR_PROJEKTE=<wegwerf-projekt>` hochgeladen. Danach eine Testmeldung schicken, prüfen, ob die Abrechnung des Wegwerf-Projekts getrennt ist, und wieder auf den Probemodus zurückstellen.

**Scharf schalten** sollte man erst, wenn echte Budget-Meldungen über einige Tage `0.00` zeigen. Dazu erneut hochladen, mit `NOTAUS_SCHARF=1` und ohne `NOTAUS_NUR_PROJEKTE`.

## Wenn er ausgelöst hat

1. Ursache in der Kostenübersicht suchen und beheben.
2. Projekt wieder verknüpfen: `gcloud billing projects link $PROJEKT --billing-account=$KONTO`.
3. Gestoppte VMs starten. Gelöschte Ressourcen nach [`helfer/LIESMICH.md`](../../helfer/LIESMICH.md) neu aufbauen.
