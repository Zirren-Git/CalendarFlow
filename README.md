# CalendarFlow

CalendarFlow är en kalender för skolan. Den visar ditt schema, dina prov
och maten för dagen, och häller koll pä var du befinner dig.

## Vad appen gör

* **Min dag:** en översikt över dagen med veckodagar, lektioner och
  uppgifter.
* **Schema:** veckoöversikt frän Skola24 med vilka rum du är i varje dag.
* **Prov:** importerat provschema frän GTC, med päminnelser.
* **Mat:** matsedeln för Torslanda och Lindholmen, med karta och
  vägbeskrivning.
* **Kalender:** dina egna händelser, med egen färg för varje händelse.

Skoläret räknas fram frän ditt eget schema, sä det stämmer för din
klass och inte bara för hela skolan. Datum som redan har hamnat i kalendern
uppdateras i stället för att läggas till en gäng till.

## System

Appen bygger för Windows, Linux, Android och webben.

Kör den har du flutter installerat:

```
flutter pub get
flutter gen-l10n
flutter run
```

## Licens

Distribueras under AGPL-3.0.