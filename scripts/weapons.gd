extends RefCounted
## Arsenal. kind = sposob dzialania (scripts/combat.gd), cd = s miedzy uzyciami, box = amunicja ze skrzynki, cost = cena w sklepie z bronia (pierwszy zakup drozszy, amunicja tansza).

const LIST := {
	"piesci": {"name": "Pięści", "kind": "melee", "cd": 0.38, "range": 0.62, "dmg": 16.0, "box": 0, "cost": 0, "info": "Klasyka. Zawsze pod ręką."},
	"kamien": {"name": "Kamienie", "kind": "throw", "cd": 0.62, "range": 6.0, "dmg": 11.0, "box": 0, "cost": 0, "info": "Leżą wszędzie. Nikt ich nie liczy."},
	"rzut": {"name": "Rzut czym popadnie", "kind": "throw", "cd": 0.42, "range": 6.0, "dmg": 14.0, "box": 8, "cost": 80, "info": "Kapeć, bułka, pilot. Petarda robi bum."},
	"pistolet": {"name": "Pistolet", "kind": "hitscan", "cd": 0.26, "range": 7.5, "dmg": 20.0, "box": 24, "cost": 250, "info": "Nudny, ale skuteczny."},
	"pierogi": {"name": "Pierogomiot", "kind": "sticky", "cd": 0.42, "range": 6.0, "dmg": 9.0, "box": 24, "cost": 350, "info": "Seria gorących ruskich. Oblepieni ledwo idą."},
	"kiszonka": {"name": "Granat z kiszonką", "kind": "jar", "cd": 0.85, "range": 5.5, "dmg": 34.0, "box": 8, "cost": 400, "info": "Słoik wybucha i robi śliską plamę. Auta tańczą."},
	"bimbromiot": {"name": "Bimbromiot", "kind": "flame", "cd": 0.07, "range": 2.7, "dmg": 3.4, "box": 140, "cost": 700, "info": "Siedemdziesiąt procent ognia."},
	"dmuchawa": {"name": "Dmuchawa do liści", "kind": "blow", "cd": 0.06, "range": 4.6, "dmg": 0.0, "box": 220, "cost": 500, "info": "Zdmuchuje ludzi, auta i odbija pociski."},
	"trafo": {"name": "Porażka 230V", "kind": "chain", "cd": 0.75, "range": 4.8, "dmg": 26.0, "box": 18, "cost": 800, "info": "Łuk skacze po kolejnych celach i gasi silniki."},
	"magnes": {"name": "Magnes złomiarza", "kind": "magnet", "cd": 0.03, "range": 7.0, "dmg": 0.0, "box": 400, "cost": 900, "info": "Trzymaj: przyciąga auto. Puść: rzuca nim."},
	"golebie": {"name": "Gołębnik", "kind": "homing", "cd": 1.0, "range": 9.0, "dmg": 15.0, "box": 9, "cost": 650, "info": "Trzy gołębie pocztowe same znajdą adresata."},
	"megafon": {"name": "Megafon", "kind": "shout", "cd": 0.95, "range": 4.6, "dmg": 9.0, "box": 24, "cost": 450, "info": "Fala dźwięku ogłusza i sieje panikę."},
	"pacholek": {"name": "Pachołek-bumerang", "kind": "boomerang", "cd": 0.7, "range": 5.5, "dmg": 20.0, "box": 14, "cost": 400, "info": "Leci, trafia, wraca. Złapany nie zużywa zapasu."},
	"rakieta": {"name": "Rakieta sylwestrowa", "kind": "rocket", "cd": 1.15, "range": 11.0, "dmg": 85.0, "box": 5, "cost": 1200, "info": "Szczęśliwego Nowego Roku."},
	"kosiarka": {"name": "Kosiarka-samobieżka", "kind": "drone", "cd": 2.0, "range": 8.0, "dmg": 30.0, "box": 3, "cost": 1100, "info": "Puszczona luzem sama szuka wrogów przez 14 sekund."},
	"fotoradar": {"name": "Fotoradar przenośny", "kind": "mine", "cd": 1.0, "range": 1.0, "dmg": 0.0, "box": 4, "cost": 600, "info": "Błysk zatrzymuje pędzące auta, a mandat wpada do ciebie."},
	"beton": {"name": "Pianobeton", "kind": "foam", "cd": 0.16, "range": 5.0, "dmg": 3.0, "box": 60, "cost": 750, "info": "Trzy trafienia i cel robi się pomnikiem."},
	# tylko dla przeciwnikow
	"widly": {"name": "Widły", "kind": "melee", "cd": 0.8, "range": 0.85, "dmg": 13.0, "box": 0, "cost": 0, "info": ""},
	"gwizdek": {"name": "Gwizdek", "kind": "melee", "cd": 1.0, "range": 0.6, "dmg": 5.0, "box": 0, "cost": 0, "info": ""},
}
const START := {"piesci": -1, "kamien": -1}
const ORDER := ["piesci", "kamien", "rzut", "pistolet", "pierogi", "kiszonka", "bimbromiot", "dmuchawa", "trafo", "magnes", "golebie", "megafon", "pacholek", "rakieta", "kosiarka", "fotoradar", "beton"]
const LOUD := ["pistolet", "kiszonka", "rakieta", "megafon", "bimbromiot"]


## Cena w sklepie: nowa bron z papierami albo sama amunicja.
static func price(id: String, owned: bool) -> int:
	return int(round(LIST[id]["cost"] * (0.35 if owned else 1.6) / 10.0)) * 10
