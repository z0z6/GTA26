extends RefCounted
## Skala realiow gry: jedno miejsce, dwa pokretla.
##
## ZOOM   o ile blizej jest kamera niz w pierwotnej wersji (1.0 = jak dawniej). Zmienia FOV, a nie wysokosc kamery,
##        wiec rzut i wyglad budynkow zostaja takie same, tylko wszystko jest wieksze na ekranie.
## PEOPLE mnoznik rozmiaru postaci (gracz, wierzyciele, przechodnie) razem z kolizjami, cieniami, dymkami,
##        rzucanymi przedmiotami i zbieranymi monetami/torbami. Auta i budynki zostaja bez zmian.
##
## Predkosci (kafle/s) nie sa zmieniane: na ekranie bohater porusza sie wiec ZOOM razy szybciej niz dawniej,
## a jego "krok" wzgledem swiata jest ten sam.

const ZOOM := 1.5
const PEOPLE := 1.35


## Przelicza FOV z pierwotnej skali na przyblizona (ten sam rzut, ZOOM razy blizszy wycinek).
static func fov(orig_deg: float) -> float:
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(orig_deg) * 0.5) / ZOOM))
