## Skala realiów gry: jedno miejsce na wszystkie pokrętła.
##
## Jednostka w grze to KAFEL, nie metr. Siatka Mąkowa (data/makow_grid.png) jest zbudowana z OpenStreetMap,
## a tools/osm_to_grid.py zmierzył jej skalę: 1 kafel = ok. 4,32 m (ulica osiedlowa ma 2 kafle, czyli ok. 8,6 m
## z poboczami). Wszystkie rozmiary poniżej są więc liczone z metrów przez METRES_PER_TILE.
##
## ZOOM      o ile bliżej jest kamera niż w pierwotnej wersji (1.0 = jak dawniej). Zmienia FOV, a nie wysokość
##           kamery, więc rzut i wygląd budynków zostają takie same, tylko wszystko jest większe na ekranie.
## PEOPLE    mnożnik rozmiaru postaci (gracz, wierzyciele, przechodnie, inni gracze) razem z kolizjami, cieniami,
##           dymkami, rzucanymi przedmiotami i zbieranymi monetami/torbami. Liczony tak, żeby dorosły miał
##           PERSON_M metrów wzrostu (dziecko ok. 1,3 m, komornik ok. 2 m, bo modele mają własną skalę).
## REAL_CARS auta mają realne długości (cars.gd → LIST, pole m), np. osobowe 4,6 m, autobus 12 m.
## FLOOR_M   wysokość kondygnacji budynków w metrach.
##
## Prędkości (kafle/s) nie są zmieniane: na ekranie bohater porusza się ZOOM razy szybciej niż w pierwotnej
## wersji, a jego "krok" względem świata jest ten sam.

const METRES_PER_TILE := 4.32            # zmierzone dopasowaniem OSM do siatki (4,319 m/kafel)
const PERSON_M := 1.75                   # wzrost dorosłego
const PERSON_MESH_TILES := 0.70 * 1.25   # wysokość modelu człowieka przy PEOPLE = 1 (models.gd × character.gd)

const PEOPLE := PERSON_M / METRES_PER_TILE / PERSON_MESH_TILES   # ok. 0,46: człowiek ma 1,75 m, a nie 3,8 m
const ZOOM := 3.0                        # bliżej, żeby postać realnej wielkości była dobrze widoczna na telefonie
const REAL_CARS := true
const FLOOR_M := 2.9                     # typowa kondygnacja (bloki 2,8 m, kamienice i usługi 3–3,5 m)


## FOV kamery po przybliżeniu ZOOM razy (ten sam środek, węższy kąt).
static func fov(base_deg: float) -> float:
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(base_deg * 0.5)) / ZOOM))


## Rozmiar w metrach → kafle.
static func m(metres: float) -> float:
	return metres / METRES_PER_TILE
