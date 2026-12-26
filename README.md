# Szara Strefa

Gra akcji z widokiem z góry, w pełni oryginalna, osadzona w zmyślonym Mąkowie Mazowieckim, całym powiecie mąkowskim i siedmiu
pobliskich miastach. Układ ulic pochodzi z OpenStreetMap, a nazwy miejscowości są zmienione o jedną literę. Masz 1000 zł długu, który rośnie powoli i bez końca, sześć dych w kieszeni i osiem skłóconych frakcji, z których każda ma dla ciebie robotę.
Silnik: Godot 4.4 (GDScript, renderer Compatibility). Windows, Linux, Android, przeglądarka.

## Uruchomienie i sterowanie

Otwórz projekt w Godot 4.4.x i naciśnij F5.

| | Klawiatura i mysz | Telefon |
|---|---|---|
| Ruch, jazda | WASD / strzałki | lewa połowa ekranu |
| Atak | lewy przycisk myszy, spacja, X | OGIEŃ |
| Wsiądź, wysiądź, użyj | E | UŻYJ |
| Bieg / hamulec ręczny | Shift / spacja | BIEG / RĘCZNY |
| Zmiana broni | Q, Tab, kółko | BROŃ |
| Mapa, radio, klakson | M, R, H | MAPA |
| Porzuć zlecenie, pora dnia | K, N | |
| Okazja postaci (przytrzymaj), bombonierka w kolejce, hulajnoga | G | OKAZJA |
| Łapówka, gdy służby są tuż obok | B | KOPERTA |
| Schowaj notkę prasową | T | dotknij karty |
| Pauza, zapis, odczyt, konta | Esc | MENU |

## Co jest w grze

- **Osiem map** zbudowanych na danych OpenStreetMap: Mąków z powiatem mąkowskim (338 miejscowości, 1394 km dróg, 32 tys. budynków) oraz
  Bułtusk, Krzasnysz, Piechanów, Rużan, Ustrołęka, Bława i Sorock, każde z terenem w promieniu 10 km.
- **Granice gmin**: tablice przy drogach, komunikat o innym obszarze administracyjnym i nazwa gminy pod minimapą.
  Straż Gminna zawraca na granicy swojej gminy, policja nie.
- **Autobus PKS** z dworca na dworzec to jedyna droga do innych miast. Jedzie prawdziwym przebiegiem drogi przez uproszczony teren (E pomija).
- **Życie miasta**: tydzień i zegar (minuta gry to sekunda), uczniowie, pacjenci, wierni, klienci, pasażerowie, szczyt poranny i popołudniowy.
  Jarmarki, festyny, wiece fikcyjnych partii i mecze 11 na 11, w których można kopnąć piłkę. Fioletowa gwiazdka na mapie pokazuje, gdzie.
- **Dziesięć postaci** do wyboru przy zakładaniu konta: drobny dilerek, kolekcjoner zasiłków, handlarzyk gruzów, obszczymurek, poszukiwacz
  kryształu, blachara, rencista, kukiryniarz, wariatuńcio i jumkarz. Każda ma portret, plusy, minusy i własne okazje oznaczone w mieście (G).
- **Fotoradary** z OSM i dostawione przez grę, w większości w zabudowie. Zdjęcie przychodzi listem: mandat do długu i punkty karne. Od 24 punktów tracisz prawo jazdy.
- **Kontrole drogowe** z alkomatem, częstsze w weekendowe noce: można dmuchnąć, dać kopertę albo uciec.
- **Roboty drogowe i korki** w losowych miejscach: zamknięte ulice (ruch i nawigacja jadą objazdem), wahadła ze światłami, zatory w szczycie.
- **Sprawy urzędowe**: sześć długich, ironicznych zleceń z numerkami i powrotami do okienka nr 1. Każdą da się dokończyć.
- **Sklepy**: na start tylko pięści i kamienie, resztę sprzedaje sklep z bronią (B). Dyskonty stoją w miejscach prawdziwych sklepów, pod zmyślonymi
  nazwami (Ropucha, Stonka, Zaury, Żonkil…), z godzinami otwarcia, niedzielą niehandlową i promocją dnia.
- **Przychodnia** leczy za spore pieniądze, a po leczeniu przez półtorej minuty chodzi się wolniej.
- **Na gościnnych występach**: osiem wyjazdów, podczas których nasz bohater przynosi wstyd w cudzych miastach (tablica przy dworcu w Mąkowie).
- **Latarnie** co ok. 35 m wzdłuż ulic w zabudowie, sodowe albo LED, naprawdę oświetlają jezdnię i ludzi.
- **Skala**: 1 kafel = 4,32 m, człowiek ma 1,75 m,
  auta mają realne długości, a droga krajowa ok. 8,6 m jezdni. Kolizje budynków idą dokładnie po obrysach z OSM.
- **Porywanie aut**: 38 typów samochodów (od Mikrusa, kabrioletu i tuningowanego gruza po śmieciarkę, betoniarkę, kampera i kombajn), 16 zmyślonych marek
  i ponad 600 modeli z własną nazwą, proporcjami i osiągami. Do tego dachy, bagażniki z ładunkiem, rdza i maska z innego auta. Śmieciarka jeździ rano, gimbus przed dzwonkiem.
- **Znani i nielubiani** (Esc → Znani i nielubiani: kartoteka i wyłącznik): dziesięć postaci o złej reputacji (awantury, kradzieże, wulgarność, roszczenia, konfrontacje),
  pięcioro kandydatów do samorządu, którzy za deklarację poparcia obiecają wszystko (wybory co dwa tygodnie, w niedzielę), i pięcioro nowobogackich nuworyszy. E: rozmowa.
- **Prasówka**: ponad 130 parodystycznych notek lokalnych portali, kont społecznościowych i gazet wjeżdża z dołu ekranu. Komentują to, co właśnie zrobiłeś
  (kradzieże, pościgi, mandaty, zlecenia, wstyd, wybory), twoje rekordy, pogodę i dzień tygodnia, często ze „zdjęciem czytelnika” z miejsca zdarzenia. T chowa kartę.
  Esc → Przegląd prasy: dwanaście ostatnich notek i częstotliwość (zwykła, rzadka, wyłączona).
- **Manifestacje**: 15 zmyślonych grup (prawa grup i zawodów, luźniejsze obyczaje, cele, których nikt nie rozumie) co kilka minut blokuje przejście na ważnej drodze,
  prawdziwe rondo albo maszeruje pasem krajówki. Auta stoją w korku, kierowcy narzekają. Można się przyłączyć albo zafundować kiełbasę i odblokować ruch.
- **Dym** (5 poziomów): Straż Gminna, Policja, blokady, Prewencja, Wojsko Obrony Rynku. Zgubisz ich, znikając z oczu albo malując auto w warsztacie (W).
- **Frakcje**: Ferajna z Rampy i Widłaki (gangi), Bractwo Wiecznej Zapiekanki i Zakon Wysokiego Napięcia (sekty),
  Partia Świętego Spokoju i Ruch Radykalnego Ronda (fikcyjne partie), Komitet Obrony Kałuży i Krasnale Wyzwolone (ugrupowania)
  oraz Windykacja Totalna. Różnią się celem, wyglądem, bronią, wozem i sposobem walki. Szacun u jednych psuje stosunki z ich wrogami.
- **17 broni**: m.in. Pierogomiot, granat z kiszonką, dmuchawa do liści, Porażka 230V, magnes złomiarza, Gołębnik, pachołek-bumerang,
  kosiarka-samobieżka, fotoradar przenośny, Pianobeton.
- **39 zleceń**: 6 spraw urzędowych, 8 wyjazdów i 25 z tablic ogłoszeń przy siedzibach frakcji (trzy progi szacunu) i finał po spłacie długu.
- **Konta graczy**: do ośmiu kont na jednym urządzeniu, każde z osobnym postępem, autozapisem (co 30 s i przy wyjściu) i trzema
  miejscami na zapisy ręczne. Konta są lokalne, bez hasła i bez internetu; zapis z wersji sprzed kont staje się kontem „Gracz 1”.
- Jarmark (J), Kasa długu (K), przystanki PKS do szybkiej podróży, doba, deszcz, siedem stacji radiowych, muzyka zależna od sytuacji, odgłosy otoczenia, automatyczny zapis.

## Mapa: skąd pochodzi i jak ją odświeżyć

Wszystkie obszary buduje workflow GitHub → Actions → „Mapy świata gry (OpenStreetMap)” → Run workflow: pobiera wyciągi Geofabrik,
wycina obszary (`osmium`), uruchamia `tools/build_world.py` i zapisuje wynik w `data/regions/` oraz `data/routes.json`.
Ulice, obrysy budynków, wody, lasy, granice gmin, sklepy, szkoły, boiska i przystanki są dokładnie takie, jak w OSM. Tam, gdzie OSM nie podaje
latarni albo liczby pięter, gra dobiera je sama.
Nazwy miejscowości, gmin i powiatów zmienia przy zapisie `tools/nazwy.py`: każda różni się od oryginału jedną literą, a ulice od nazw miast idą za nimi.

## Grafika

Drzewa, nawierzchnie, dachy i odbicia w lakierze są wypiekane w Blenderze z prawdziwej geometrii (`tools/blender/`), w realnej skali: płyty 50 × 50 cm, kostka 10 × 20 cm.
Cienie liczy na żywo mapa słońca (`scripts/sunmap.gd`): widok miasta od strony słońca, z którym każdy shader porównuje swoje położenie, więc wszystko rzuca cień na wszystko.
Rano i wieczorem słońce jest niżej i cienie się wydłużają. Zakamarki przyciemnia `shaders/ao.gdshader`. Jakość zmienia się w menu pauzy (Grafika: automatyczna, pełna, lekka, prosta).

Ponowne wypiekanie (ok. 25 min bez karty graficznej): `pip install bpy`, potem w `tools/blender`: `drzewa.py`, `odbicia.py`, `nawierzchnie.py`, `zloz.py` (opis argumentów w każdym pliku).
Drzewo, pod które wejdzie gracz, rozjaśnia się w całości. Gdy przez kilka sekund brakuje klatek, gra sama obniża rozdzielczość obrazu 3D
(`_quality()` w `scripts/main.gd`), a interfejs zostaje ostry.

## Testy

```
godot --headless --path . --import
godot --headless --path . --script res://tests/smoke.gd                       # mapa, skala, spójność dróg, dane
godot --headless --path . --script res://tests/play.gd -- --seed=1 --demo=test # bot przechodzi zlecenia, bronie, pościg
godot --headless --path . -- --autoplay=120 --steps=6 --seed=1                # symulacja
```

Zrzut ekranu (wymaga okna lub xvfb): `godot --rendering-driver opengl3 --path . -- --shot=plik.png --demo=chase --night`.
Sceny `--demo`: fight, weapons, chase, cars, boom, map, shop, mission, bus, busmap, event, nielubiani, manifestacja, rondo, przemarsz. Miejsce: `--at=x,z` w kaflach, `--region=mlawa`, `--hour=20`, `--day=5`.

## Gdzie co zmieniać

| Plik | Zawartość |
|---|---|
| `scripts/factions.gd` | frakcje i służby: cele, kolory, bronie, zachowania |
| `scripts/weapons.gd`, `combat.gd` | parametry broni i ich działanie |
| `scripts/missions.gd` | zlecenia (dane) i silnik kroków |
| `scripts/cars.gd` | samochody: typy, osiągi, ceny i częstość (`LIST`), marki (`BRANDS`), nadwozia |
| `scripts/vehicle.gd` | fizyka jazdy, ruch uliczny, pościg |
| `scripts/main.gd` | kontroler: dym, dług, zaludnianie, wejście, kamera, zapis |
| `scripts/world.gd`, `roads.gd` | strumieniowanie mapy, kolizje, graf i siatki dróg |
| `scripts/crowd.gd`, `events.gd` | zwykli ludzie i ich godziny (`LIFE`), rozkład wydarzeń (`WEEK`), mecz |
| `scripts/accounts.gd` | konta graczy i pliki zapisu (`user://konta/`) |
| `scripts/heroes.gd` | postacie: cechy (`mod`), okazje i ich skutki |
| `scripts/press.gd`, `press_card.gd` | prasówka: teksty (`STORIES`), media, progi i wygląd kart |
| `scripts/notorious.gd` | znani i nielubiani (`WHO`), obietnice, wybory, manifestacje (`DEMOS`) |
| `scripts/roadlife.gd` | fotoradary, kontrole, roboty drogowe, wahadła, korki |
| `scripts/shops.gd` | sieci sklepów, asortyment, godziny otwarcia |
| `scripts/sfx.gd` | miksowanie dźwięku, stacje radiowe, muzyka sytuacyjna |
| `scripts/bus_ride.gd` | animacja przejazdu autobusem |
| `scripts/scale_cfg.gd` | skala: metry na kafel, wzrost ludzi, długości aut |
| `tools/build_world.py`, `make_audio.py`, `make_music.py`, `make_heroes.py`, `make_textures.py`, `make_logo.py` | budowa mapy, synteza dźwięku i tekstur, logo |
| `tools/blender/` | drzewa, nawierzchnie, dachy i odbicia wypiekane w Blenderze |
| `shaders/`, `textures/` | nawierzchnie, dachy, woda, drzewa, cienie |

## Eksport

Presety: Android, Web, Windows 64- i 32-bit, Linux (`export_presets.cfg`). Godot 4.4 wspiera Windows 7 w trybie „best effort”; nowsze wersje silnika już nie, więc nie podnoś wersji, jeśli Windows 7 ma działać. Workflow „Android build” robi APK, „Web build” publikuje na GitHub Pages
(jednorazowo ustaw Settings → Pages → Source: GitHub Actions).

## Licencje

Gra jest satyrą. Nazwy miejscowości, wydarzenia, instytucje, partie, kluby, firmy i postacie są zmyślone, a gra nie jest powiązana z żadną
gminą, urzędem ani firmą.

- **Dane mapy** (`data/`, `data_src/buildings.json`, `data_src/makow_grid.png`): © autorzy OpenStreetMap, Open Database License 1.0. Warunki i opis zmian: `data/LICENSE.md`.
- **Kod, grafika, logo, muzyka i dźwięki**: oryginalne, powstają ze skryptów w `tools/`. Licencja danych mapy ich nie obejmuje.
- **Czcionki** Anton i Oswald: SIL Open Font License 1.1 (`fonts/OFL-*.txt`).
