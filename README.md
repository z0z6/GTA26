# Uciekaj przed windykatorem

Gra w stylu GTA2 (widok z góry, 3D) na prawdziwym układzie miasta: Maków Mazowiecki z danych OpenStreetMap.
Uciekasz przed windykatorami, zbierasz monety, rzucasz w pościg czym popadnie i omijasz absurdy samorządowe.
Silnik: Godot 4.4 (GDScript, renderer Compatibility). Cel: Android.

## Co jest w grze

- Oświetlenie nocne: kolorowa mapa świateł (`scripts/lightmap.gd`) z latarniami, stożkami reflektorów aut, tylnymi światłami i błyskami; trzy pory doby (dzień, zmierzch, noc), bloom (`shaders/bloom.gdshader`, `scripts/postfx.gd`) oraz mokry asfalt z odbiciami świateł i kałużami (`shaders/ground.gdshader`).
- Podłoże rysowane shaderem (gładkie granice terenów, chodniki, oznaczenia dróg, woda), budynki z wielokątów OSM
  z elewacjami, dachami spadzistymi i płaskimi, drzewa, latarnie, tryb nocny.
- Postacie 3D z animacją: gracz, 4 typy wierzycieli, przechodnie z reakcjami na sytuację (auta, pościg, rzucane przedmioty, wydarzenia).
- Ruch uliczny: 9 typów nadwozia, losowe kolory i zmyślone marki.
- Obrona: rzucanie 7 rodzajów przedmiotów (w tym wybuchowa Petarda), zbieranie ich z toreb.
- Interfejs w stylu GTA 2: paski z ikonami (kondycja, dług, zagrożenie), kwota długu z konturem, głowy pościgu, slot przedmiotu z ilością, żółty baner z nazwą dzielnicy, komunikaty z czaszką (`scripts/hud.gd`).
- Efekty: wybuchy (ogień, iskry, żar, dym, fala uderzeniowa, przypalenie ziemi), ślady opon i dym spod kół przy hamowaniu awaryjnym aut, błyski świateł (`scripts/effects.gd`).

## Uruchomienie

1. Otwórz projekt w Godot 4.4.x i naciśnij F5.
2. Sterowanie: strzałki/WASD (lub przeciąganie palcem), Shift = sprint, Spacja = rzut albo strzał, Q/Tab = zmiana broni (przedmioty ↔ pistolet), N = dzień/zmierzch/noc, Enter = start, kółko myszy / +/− / szczypanie = przybliżenie. Na telefonie: przyciski SPRINT, RZUĆ/STRZAŁ, PISTOLET/PRZEDMIOTY.

## Testy (bez okna, jak w CI)

```
godot --headless --path . --import
godot --headless --path . --script res://tests/smoke.gd
godot --headless --path . -- --autoplay=40 --steps=10
```

Podgląd do zrzutów (wymaga renderera, np. xvfb + opengl3):
`godot --rendering-driver opengl3 --path . -- --shot=plik.png --at=533,441 [--dusk|--night] [--autoplay=20 --steps=10]`

## Android

Preset w `export_presets.cfg`, workflow `.github/workflows/android.yml` (Actions → Android build → Run workflow).
Wymagane ustawienie projektu `import_etc2_astc=true` jest już włączone.

## Web (przeglądarka)

Preset "Web" w `export_presets.cfg` (bez wątków, więc nie wymaga specjalnych nagłówków serwera), workflow
`.github/workflows/web.yml` (Actions → Web build → Run workflow) publikuje grę na GitHub Pages.
Wymagane jednorazowo: Settings → Pages → Source: **GitHub Actions**.
Uwaga: `index.wasm` ma ok. 44 MB bez kompresji, więc pierwsze wczytanie jest wolniejsze.

## Oświetlenie (jak dodać własne światło)

`scripts/lightmap.gd` rysuje co klatkę małą mapę świateł (SubViewport 64×64 kafle wokół kamery), którą próbkują shadery
terenu, budynków i obiektów. W `main.gd` → `_update_lights()` wystarczy wywołać:

```
lights.point(pozycja, promień, Color(...), jasność)                      # latarnia, blask
lights.cone(pozycja, kierunek, zasięg, połowa_szerokości, Color(...), jasność)   # reflektor
lights.flash(pozycja, Color(...), promień, czas)                          # krótki błysk (trafienie, uderzenie)
```

Bloom działa wieczorem i w nocy; na słabszym telefonie wyłączysz go jedną stałą `ENABLED` w `scripts/postfx.gd`
(siła: `BLOOM_STRENGTH`). Wilgotność jezdni to uniform `wetness` materiału terenu (0 = sucho, 1 = mokro; w dzień bez efektu).

Nastrój nocy reguluje się w `shaders/common.gdshaderinc`: stałe `AMB_DUSK` i `AMB_NIGHT` (światło otoczenia)
oraz `lamps_on()` (kiedy zapalają się latarnie i okna).

## Efekty (wybuchy, ślady opon)

`scripts/effects.gd` rysuje trzy warstwy MultiMesh (cząsteczki świecące, dym, decale na ziemi), więc cały system to 3 wywołania rysowania.
Z kodu gry wywołujesz:

```
fx.explosion(pozycja, promień)          # pełny wybuch + przypalenie + błysk w mapie świateł + drżenie kamery
fx.spark_burst(pozycja, ile, szybkość)  # garść iskier
fx.smoke_puff(pozycja, ...)             # chmurka dymu
fx.skid_segment(a, b)                   # odcinek śladu opony
fx.car_impact(auto, prędkość)           # nagłe zatrzymanie auta: ślad hamowania, iskry, dym
```

Ślady opon pojawiają się same, gdy auto hamuje awaryjnie (`car.gd`). Wybuch uruchamia Petarda (`_detonate()` w `main.gd`):
ogłusza wierzycieli, płoszy przechodniów, zatrzymuje pobliskie auta, a trafiony własną petardą gracz dostaje 300 zł kary.
Podgląd bez grania: `-- --shot=plik.png --at=516,447 --autoplay=1 --steps=1 --fxdemo=522,448` (wybuch i ślady w podanym miejscu).

## Broń i balans długu

`scripts/balance.gd` to jedno miejsce do strojenia trudności:

- **Pistolet** (przycisk PISTOLET / klawisz Q): 12 naboi na start, +6 z każdej torby. Strzał jest natychmiastowy, z autocelowaniem w najbliższego wierzyciela w zasięgu ok. 39 m i w linii wzroku. Trafienie ogłusza na 3,5 s (kamień: 0,9 s) i odrzuca; po 2 trafieniach (komornik: 3) wierzyciel ucieka z okolicy, gubiąc 2 monety, i wraca później z innej strony. Strzał płoszy przechodniów w promieniu ok. 43 m; trafienie przechodnia kosztuje 1500 zł. Efekty: błysk u wylotu (także w mapie świateł), smuga pocisku, iskry na ścianach, bez krwi (`fx.gunshot()` w `scripts/effects.gd`).
- **Presja długu** (zmniejszona): odsetki 1,2%/min (było 3,2%), limit 40 000 zł (było 25 000), kary za złapanie ×0,6 (windykator 720 zł zamiast 1200), moneta spłaca 300 zł (było 200), mandat za potrącenie i rzut w przechodnia 200 zł (było 300).

## Skala realiów (zoom i rozmiar postaci)

Jednostką w grze jest **kafel ≈ 4,32 m** (zmierzone przez `tools/osm_to_grid.py` przy dopasowaniu OSM do siatki).
`scripts/scale_cfg.gd` to jedyne miejsce, w którym ustawia się skalę; rozmiary liczone są z metrów:

- `PEOPLE` (ok. 0,46, liczone z `PERSON_M = 1,75 m`): dorosły ma 1,75 m wzrostu, dziecko ok. 1,3 m, komornik ok. 2 m. Razem z postacią skalują się kolizje, cienie, dymki, rzucane przedmioty, monety i torby.
- `ZOOM` (3,0): o ile bliżej jest kamera niż w pierwotnej wersji. Zmienia FOV, nie wysokość kamery; widać ok. 44 × 25 m miasta. Zoom pinch/kółkiem działa w tym samym zakresie względnym, napisy w świecie dopasowują się same.
- `REAL_CARS` (true): auta mają realne długości z `CAR_REAL_M` w `scripts/models.gd` (Mikrus 3,1 m, osobowe 3,9–4,7 m, furgon 5,4 m, ciężarówka 8,5 m, autobus 12 m), razem z kolizjami.
- `FLOOR_M` (2,9 m): wysokość kondygnacji budynków.

Prędkości (kafle/s) nie są skalowane: chód gracza to ok. 18 m/s, a auta jeżdżą 40–65 km/h, więc tempo gry zostaje „growe”.

## Dane

- `data/makow_grid.png`: siatka 1074×1001 kafli (R = klasa, G = klasa podłoża, B = pokrycie budynkiem).
- `data/buildings.json`: obrysy budynków (kafle), piętra, typ, dach.
- `tools/osm_to_grid.py`: **nowy konwerter** eksportu OpenStreetMap (`.osm`/`.xml`, Overpass JSON albo GeoJSON) na `makow_grid.png` i `buildings.json`
  w tych samych formatach. Sam dopasowuje dane do obecnej siatki (skala i przesunięcie z korelacji dróg), więc etykiety, strefy i punkt startu zostają na swoich miejscach.
  Zapytanie Overpass Turbo dla Makowa jest w nagłówku skryptu. Wymaga: `numpy`, `opencv-python`, `scipy`, `pillow`.
  Przykład: `python3 tools/osm_to_grid.py dane.osm --out-dir out_osm` (podgląd i raport), potem `--install` (wgrywa do `data/`, stare pliki zostają jako `*.bak`),
  albo ręcznie z kotwicą: `--anchor lat,lon,x,y`. Samotest na danych syntetycznych: `python3 tests/osm_selftest.py`.
  Obecna siatka jest zbudowana z `makow.osm.json` (Overpass, 2 grudnia 2026): 3368 budynków, drogi zgodne ze starą siatką w 98%,
  alejki w parkach i lasach (np. Park Sapera) rysowane jako utwardzony grunt (`--no-paths` wyłącza). Zakres danych liczony jest z budynków i dróg,
  bo Overpass z `(._;>;)` dociąga całe relacje (rzeka, lasy) sięgające kilkadziesiąt km poza miasto; można go też podać ręcznie: `--bbox minlat,minlon,maxlat,maxlon`.
- `tools/*.py` (pozostałe): stary potok ze zrzutów ekranu (`stitch`/`solve`/`mosaic`, `classify`, `regularize`, `buildings2`); zrzutów źródłowych nie ma w repo.

## Licencje i atrybucja

Układ ulic, budynków i terenów: © autorzy OpenStreetMap, licencja ODbL (https://www.openstreetmap.org/copyright).
Atrybucja jest widoczna w grze. Postacie, marki samochodów i nazwy są zmyślone.
Czcionki Anton i Oswald (katalog `fonts/`): © autorzy projektów, licencja SIL Open Font License 1.1 (pliki `fonts/OFL-*.txt`).
