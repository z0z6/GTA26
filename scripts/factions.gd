extends RefCounted
## Frakcje okolic Mąkowa. Wszystkie sa w calosci zmyslone: nie przedstawiaja zadnych prawdziwych partii,
## wyznan, firm ani osob. Kazda ma cel, wyglad, zachowanie, bron, woz i wrogow.
##
## beh: charge (szarza), ambush (zasadzka i zryw), calm (idzie spokojnie, nie ucieka, leczy swoich), night (silniejszy noca),
##      kite (trzyma dystans), orbit (krazy wokol celu), wet (szybki przy wodzie i w deszczu), thief (kradnie i zwiewa), hunt (tropi dluznika)

const LIST := {
	"ferajna": {
		"name": "Ferajna z Rampy", "short": "FERAJNA", "type": "gang", "col": "#d9a21b", "hq": "Mleczarnia", "turf": 85.0,
		"goal": "Przejąć każdy załadunek w powiecie: mleko, węgiel i cudze rowery.",
		"trait": "Czają się za rogiem, potem ruszają kupą.", "beh": "ambush", "hp": 55, "spd": 2.9, "guns": ["pistolet", "piesci", "pistolet"], "car": 5, "paint": "#1f2124",
		"foes": ["widlaki", "kok"], "boss": "Kazik Rampa",
		"say": ["Zjeżdżaj z rampy!", "To nie twoja paleta.", "Rozładunek!", "Bierz go z lewej!"]},
	"widlaki": {
		"name": "Widłaki", "short": "WIDŁAKI", "type": "gang", "col": "#5f8f3a", "hq": "Słaniawy", "turf": 120.0,
		"goal": "Rozszerzyć pole buraków aż po Rynek i dalej.",
		"trait": "Szarżują z widłami, jeżdżą traktorami, asfaltu nie uznają.", "beh": "charge", "hp": 80, "spd": 2.7, "guns": ["widly", "widly", "kiszonka"], "car": 9, "paint": "#3f7a35",
		"foes": ["ferajna", "krasnale"], "boss": "Sołtys Bezkresny",
		"say": ["Z pola!", "Buraki same się nie obronią!", "Zaoram cię!", "Kto wjechał w miedzę?!"]},
	"bractwo": {
		"name": "Bractwo Wiecznej Zapiekanki", "short": "BRACTWO", "type": "sekta", "col": "#d9713a", "hq": "Rynek", "turf": 60.0,
		"goal": "Czekają na Wielkie Zapieczenie. Dzień i sos znane tylko Mistrzowi.",
		"trait": "Idą powoli i nigdy nie uciekają. W grupie leczą się nawzajem.", "beh": "calm", "hp": 70, "spd": 1.9, "guns": ["pierogi", "pierogi", "piesci"], "car": 3, "paint": "#d9713a",
		"foes": ["zakon", "pss"], "boss": "Mistrz Ser",
		"say": ["Niech ci się przyrumieni.", "Ser spłynie na wszystkich.", "Bagietka jest drogą.", "Podwójny ser, bracie."]},
	"zakon": {
		"name": "Zakon Wysokiego Napięcia", "short": "ZAKON", "type": "sekta", "col": "#3f8fd9", "hq": "Osiedle Grzunka", "turf": 90.0,
		"goal": "Podłączyć całe miasto pod jeden transformator i posłuchać, co powie.",
		"trait": "Rażą prądem. Nocą są szybsi i mocniejsi.", "beh": "night", "hp": 55, "spd": 2.4, "guns": ["trafo"], "car": 2, "paint": "#24507a",
		"foes": ["bractwo", "krasnale"], "boss": "Wielki Bezpiecznik",
		"say": ["Bzzzt.", "Czujesz fazę?", "Zero jest złudzeniem.", "Uziemić go!"]},
	"pss": {
		"name": "Partia Świętego Spokoju", "short": "PŚS", "type": "partia (fikcyjna)", "col": "#8a93a0", "hq": "Osiedle Piechanowska", "turf": 70.0,
		"goal": "Cisza nocna przez całą dobę. Zakaz kosiarek, trąbienia i pytań.",
		"trait": "Trzymają dystans i uciszają megafonami. Hałas w ich rewirze psuje stosunki.", "beh": "kite", "hp": 50, "spd": 2.3, "guns": ["megafon"], "car": 1, "paint": "#8a93a0",
		"foes": ["rrr", "bractwo"], "boss": "Prezes Szeptun",
		"say": ["Ciszej tam!!!", "Ludzie śpią!", "Zgłoszę to.", "Proszę nie oddychać tak głośno."]},
	"rrr": {
		"name": "Ruch Radykalnego Ronda", "short": "RRR", "type": "partia (fikcyjna)", "col": "#e8651f", "hq": "Rondo", "turf": 70.0,
		"goal": "Każde skrzyżowanie rondem, każda prosta łukiem, każdy obywatel w kółko.",
		"trait": "Krążą wokół ciebie i rzucają pachołkami, które wracają.", "beh": "orbit", "hp": 60, "spd": 3.0, "guns": ["pacholek"], "car": 6, "paint": "#e8651f",
		"foes": ["pss", "kok"], "boss": "Inżynier Wyspa",
		"say": ["Pierwszeństwo na wyspie!", "Jeszcze jedno kółko!", "Prosto to dla słabych.", "Trzeci zjazd, obywatelu!"]},
	"kok": {
		"name": "Komitet Obrony Kałuży", "short": "KOK", "type": "ugrupowanie", "col": "#e6cf2a", "hq": "Park Sapera", "turf": 75.0,
		"goal": "Ocalić każdą kałużę przed asfaltem. Dziury w drogach to siedliska.",
		"trait": "W deszczu i przy wodzie są dwa razy szybsi. Rozlewają kiszonkę.", "beh": "wet", "hp": 55, "spd": 2.3, "guns": ["kiszonka", "beton"], "car": 4, "paint": "#e6cf2a",
		"foes": ["rrr", "ferajna"], "boss": "Kaloszowa Halina",
		"say": ["Nie wdepnij!", "Ta kałuża ma imię!", "Asfalt precz!", "Chlup i po tobie."]},
	"krasnale": {
		"name": "Krasnale Wyzwolone", "short": "KRASNALE", "type": "ugrupowanie", "col": "#cf2f3a", "hq": "Lankowo", "turf": 110.0,
		"goal": "Koniec stania w ogródkach. Zwrot zaległych pensji od 1987 roku.",
		"trait": "Małe, szybkie i jest ich dużo. Kradną gotówkę i znikają.", "beh": "thief", "hp": 28, "spd": 3.6, "guns": ["piesci"], "car": 0, "paint": "#cf2f3a",
		"foes": ["widlaki", "zakon"], "boss": "Gipsowy Edek",
		"say": ["Oddawaj drobne!", "Dość łowienia na sucho!", "Za taczkę!", "Mały może więcej!"]},
	"windyk": {
		"name": "Windykacja Totalna", "short": "WINDYKACJA", "type": "wierzyciel", "col": "#b02a2a", "hq": "", "turf": 0.0,
		"goal": "Odzyskać twój dług co do grosza, z odsetkami i za kawę.",
		"trait": "Zawsze cię znajdą, dopóki jesteś coś winien.", "beh": "hunt", "hp": 60, "spd": 2.7, "guns": ["piesci"], "car": 2, "paint": "#25272b",
		"foes": [], "boss": "Naczelnik Odsetka",
		"say": ["To już trzecie wezwanie…", "Odsetki same się nie spłacą.", "Prosimy o wpłatę!", "Pan pozwoli z nami."]},
	"lokalsi": {
		"name": "Lokalsi", "short": "LOKALSI", "type": "mieszkańcy", "col": "#4a78b8", "hq": "", "turf": 0.0,
		"goal": "Mieć święty spokój od gościa z Mąkowa.",
		"trait": "Normalni ludzie, dopóki nie przekroczysz granicy wstydu.", "beh": "charge", "hp": 50, "spd": 2.6, "guns": ["piesci"], "car": 2, "paint": "#3a4a6a",
		"foes": [], "boss": "Wujek Grażyny",
		"say": ["To ten z Mąkowa!", "Wracaj do siebie!", "Oddawaj!", "Pamiętam cię, kolego!"]},
}
## Kto ma swoje delegatury w innych miastach.
const AWAY := {"pultusk": ["bractwo", "kok"], "przasnysz": ["widlaki", "pss"], "ciechanow": ["zakon", "rrr"], "rozan": ["krasnale", "kok"],
	"ostroleka": ["ferajna", "rrr"], "mlawa": ["widlaki", "zakon"], "serock": ["pss", "krasnale"]}
const ORDER := ["ferajna", "widlaki", "bractwo", "zakon", "pss", "rrr", "kok", "krasnale"]

# sluzby: poziomy dymu 1-5
const LAW := {
	"straz": {"name": "Straż Gminna", "hp": 45, "spd": 2.4, "guns": ["gwizdek"], "car": 11, "say": ["Proszę się zatrzymać!", "Będzie pouczenie!", "Dokumenciki!"]},
	"policja": {"name": "Policja", "hp": 70, "spd": 2.9, "guns": ["pistolet"], "car": 10, "say": ["Stać, policja!", "Rzuć to!", "Na ziemię!"]},
	"prewencja": {"name": "Prewencja", "hp": 110, "spd": 2.7, "guns": ["beton", "pistolet"], "car": 5, "say": ["Zwarta tyraliera!", "Pianę na niego!", "Rozejść się!"]},
	"wor": {"name": "Wojsko Obrony Rynku", "hp": 140, "spd": 2.8, "guns": ["trafo", "rakieta"], "car": 12, "say": ["Za Rynek!", "Cel na dziesiątej!", "Ognia!"]},
}


static func info(id: String) -> Dictionary:
	if LIST.has(id):
		return LIST[id]
	return LAW.get(id, {})


static func color(id: String) -> Color:
	if LIST.has(id):
		return Color(LIST[id]["col"])
	return Color("#4f7dff")
