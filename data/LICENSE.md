# Licencja danych mapy

Baza danych w tym katalogu (`regions/*.bin`, `regions/*.webp`, `routes.json`) oraz pliki `data_src/buildings.json` i `data_src/makow_grid.png`
powstały z danych OpenStreetMap.

**© autorzy OpenStreetMap** (https://www.openstreetmap.org/copyright)

Ta baza danych jest udostępniana na licencji **Open Database License (ODbL) 1.0**.
Pełny tekst licencji: https://opendatacommons.org/licenses/odbl/1-0/
Prawa do poszczególnych treści bazy są udostępniane na licencji Database Contents License 1.0: https://opendatacommons.org/licenses/dbcl/1-0/

This database is made available under the Open Database License 1.0. It is a derivative of the OpenStreetMap database.

## Co zmieniono względem OpenStreetMap

- wycięto osiem obszarów (powiat i okolice miast) i przeliczono współrzędne na siatkę gry, 1 kafel = 4,32 m,
- nazwy miejscowości, gmin i powiatów zmieniono o jedną literę, a ulice od nazw ośmiu miast idą za nimi (`tools/nazwy.py`),
- usunięto nazwy urzędów, a prawdziwe sieci sklepów zastąpiono zmyślonymi,
- latarnie, drzewa i liczbę pięter dobrano samodzielnie tam, gdzie nie było ich w danych.

Dane źródłowe: wyciągi Geofabrik (https://download.geofabrik.de). Sposób przetworzenia: `tools/build_world.py` i `.github/workflows/mapy.yml`.

Licencja dotyczy tylko danych mapy, nie kodu, grafiki ani dźwięku gry.
