extends RefCounted
## Sklepy. Sieci handlowe stoja tam, gdzie prawdziwe sklepy z mapy, ale maja zmyslone nazwy, kolory i hasla.

## id: [nazwa, haslo, kolor szyldu, kolor napisu, otwarcie, zamkniecie, czy czynne w niedziele, mnoznik cen]
const CHAINS := {
	"ropucha": ["Ropucha", "Kum, kum, dorzuć hot doga!", "#6b4a8a", "#e9f0a8", 6.0, 23.0, true, 1.25],
	"stonka": ["Stonka", "Codziennie nisko. Sufit też.", "#b8642a", "#fff2d0", 6.0, 22.0, false, 0.9],
	"zaury": ["Zaury", "Mięso, zanim wyginęło.", "#3f6f5a", "#ffd9a0", 6.0, 21.5, false, 0.95],
	"zonkil": ["Żonkil", "Świeżo jak po deszczu, z przeciekiem.", "#d9b63a", "#5a2f4a", 6.5, 21.0, false, 1.0],
	"lidzia": ["Lidzia", "W czwartek wiertarki, w piątek płacz.", "#a33f6a", "#f4f1e6", 6.0, 22.0, false, 0.92],
	"kupland": ["Kupland", "Tak duży, że ma własną pogodę.", "#2f6f78", "#f4e2b8", 6.0, 22.0, false, 0.88],
	"brutto": ["Brutto", "Ceny netto poznasz przy kasie.", "#4a5a6a", "#ffd0a0", 6.0, 22.0, false, 0.95],
	"baldi": ["Baldi", "Łyso ci będzie, jeśli przepłacisz.", "#c98a5a", "#2a1f1a", 6.5, 21.0, false, 0.9],
	"kaszalot": ["Kaszalot", "Wielka ryba, małe promocje.", "#3a4f6a", "#bfe6e0", 6.0, 21.0, false, 1.05],
	"szmaragd": ["Szmaragd", "Klejnot powiatu.", "#1f7a5a", "#f4f1e6", 6.0, 22.0, false, 1.0],
	"fasolka": ["Fasolka", "Mały sklep, duże plotki.", "#5a8a2f", "#f4f1e6", 6.0, 20.0, false, 1.1],
	"peryferie": ["Delikatesy Peryferie", "Daleko od centrum, blisko serca.", "#5a4a78", "#f4f1e6", 6.0, 21.0, false, 1.0],
	"kalafior": ["Kalafior", "Pięć alejek kabaczków.", "#3f6fa0", "#f4f1e6", 7.0, 22.0, false, 0.95],
	"intermarsz": ["Intermarsz", "Raz, dwa, do kasy!", "#5a6f2f", "#f4f1e6", 7.0, 21.0, false, 0.97],
	"oddido": ["Oddido", "Pożyczone też sprzedajemy.", "#d8622a", "#f4f1e6", 6.0, 21.0, true, 1.1],
	"razem": ["Społem i Razem", "Od 1971 ta sama pani w kasie.", "#7a6a3a", "#f4f1e6", 6.0, 19.0, false, 0.98],
	"gees": ["GieeS", "Nawozy, chleb, kalosze.", "#4a6a3a", "#f4f1e6", 7.0, 17.0, false, 0.9],
	"xyz": ["XYZ", "Zakupy od końca alfabetu.", "#8a3f4a", "#f4e2b8", 6.0, 21.0, false, 1.05],
	"niemila": ["Niemiła", "Uśmiech płatny osobno.", "#7a4a5a", "#f4f1e6", 6.0, 21.0, false, 0.92],
	"polemarket": ["Polemarket", "Prosto z pola na paragon.", "#5f8a3a", "#f4f1e6", 7.0, 21.0, false, 0.93],
	"chochlik": ["Chochlik", "Reszta czasem się zgadza.", "#8a5a2f", "#ffe27a", 6.0, 21.0, false, 1.0],
	"archelon": ["Archelon", "Powoli, ale tanio.", "#2f7a7a", "#f4f1e6", 6.0, 21.0, false, 0.95],
	"sam": ["Sklep U Halinki", "Na zeszyt tylko dla swoich.", "#8a6a4a", "#f4f1e6", 6.0, 20.0, true, 1.1],
}
## Sklepiki bez sieci: szyld zalezy od miejsca.
const LOCAL := ["Sklep U Halinki", "U Zbycha", "Pod Lipą", "Sklepik Mirella", "Spożywczy 24/6", "Pod Dwójką", "U Tereski", "Towary Różne"]
## Gdy mapa nie mowi, jaka to siec.
const COMMON := ["stonka", "zaury", "ropucha", "zonkil", "lidzia", "kaszalot", "sam", "ropucha", "brutto", "fasolka"]
## id: [nazwa, cena, opis, dzialanie]
const GOODS := {
	"bulka": ["Bułka z pieczarkami", 5, "+15 zdrowia"], "hotdog": ["Hot dog z rolki", 9, "+25 zdrowia"], "kurczak": ["Kurczak z rożna", 24, "+60 zdrowia"], "zupka": ["Zupka chińska na sucho", 4, "+10 zdrowia"],
	"pierogi_m": ["Pierogi mrożone, ssane", 12, "+30 zdrowia"], "plastry": ["Plastry i jodyna", 16, "+35 zdrowia"], "energetyk": ["Energetyk Wściekły Dzik", 7, "sprint bez zadyszki"], "kawa": ["Kawa z automatu", 6, "trzeźwi"],
	"piwo": ["Piwo Kłos Mazowsza", 5, "chwiejny krok"], "malpka": ["Małpka cytrynowa", 9, "bardzo chwiejny krok"], "wino": ["Wino owocowe Uśmiech Sołtysa", 8, "odwaga w kartonie"], "kamizelka_r": ["Kamizelka odblaskowa", 35, "pancerz 30"],
}
const SPECIAL := {"ropucha": ["hotdog", "energetyk", "kawa"], "zaury": ["kurczak", "pierogi_m"], "gees": ["kamizelka_r", "wino"], "lidzia": ["kamizelka_r", "bulka"], "stonka": ["bulka", "pierogi_m"], "kupland": ["kurczak", "kamizelka_r"]}


static func chain_of(q: Array, seed_: int) -> String:
	if q.size() > 2 and q[2] is String and CHAINS.has(q[2]):
		return q[2]
	return COMMON[absi(seed_) % COMMON.size()]


static func label(id: String, p: Vector2) -> String:
	return LOCAL[absi(int(p.x) * 7 + int(p.y) * 3) % LOCAL.size()] if id == "sam" else CHAINS[id][0]


static func is_open(id: String, h: float, wd: int) -> bool:
	var c: Array = CHAINS[id]
	return h >= c[4] and h < c[5] and (wd < 6 or c[6])


## Asortyment sklepu: [id, nazwa, cena, opis, czy promocja]. Promocja dnia zmienia sie codziennie.
static func goods(id: String, day: int) -> Array:
	var ids: Array = ["bulka", "zupka", "energetyk", "kawa", "piwo", "malpka", "wino", "plastry"]
	for q in SPECIAL.get(id, ["hotdog", "pierogi_m"]):
		if not ids.has(q):
			ids.append(q)
	var promo: String = ids[absi(hash("%s%d" % [id, day])) % ids.size()]
	var out := []
	for g in ids:
		var c := maxi(2, int(round(GOODS[g][1] * float(CHAINS[id][7]) * (0.5 if g == promo else 1.0))))
		out.append([g, GOODS[g][0], c, GOODS[g][2], g == promo])
	return out
