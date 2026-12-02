## Skala realiów gry: jedno miejsce, dwa pokrętła.
##
## ZOOM   o ile bliżej jest kamera niż w pierwotnej wersji (1.0 = jak dawniej). Zmienia FOV, a nie wysokość kamery,
##        więc rzut i wygląd budynków zostają takie same, tylko wszystko jest większe na ekranie.
## PEOPLE mnożnik rozmiaru postaci (gracz, wierzyciele, przechodnie, inni gracze) razem z kolizjami, cieniami, dymkami,
##        rzucanymi przedmiotami i zbieranymi monetami/torbami. Auta i budynki zostają bez zmian.
##
## Prędkości (kafle/s) nie są zmieniane: na ekranie bohater porusza się więc ZOOM razy szybciej niż dawniej,
## a jego "krok" względem świata jest ten sam.

# Ustawienie na 1.0 zapewnia realne proporcje 1:1 (bazowa skala metryczna).
# ZOOM 1.2 zapewnia nieco lepszą widoczność otoczenia przy zachowaniu realnych proporcji.
const ZOOM := 1.2
const PEOPLE := 1.0
