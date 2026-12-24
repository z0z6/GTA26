extends Node3D
## Znani i nielubiani: postrach okolicy, wiecznie obiecujacy samorzadowcy, nowobogaccy nuworysze i manifestacje, ktore blokuja drogi.
## Wszystkie osoby, komitety i hasla sa zmyslone. Wlacza sie i wylacza w pauzie (hs["zin_off"]), stan zapisuje sie na koncie w hs:
## zin {id: [spotkania, wybryki]}, popar {id: podpisy}, obiet [[kto, co]], wybory (numer rozliczonej kadencji).

const REACH := 54.0                  # z tej odleglosci manifestacja ozywa
const TERM := 14                     # wybory co dwa tygodnie, w niedziele

## g grupa (zly, rad, now), k sposob bycia, look jak HEROES w models.gd, chain zloty lancuch
const WHO := {
	"zadyma": {"g": "zly", "k": "awantura", "name": "Zdzichu Zadyma", "tag": "Szuka guza. Zwykle cudzego.", "col": "#d8452e",
		"look": [1, "#3a2a1e", "#e8e4da", "#3a4a6a", 0, 2, "#c0392b", 0, 1.05, 1.22, false],
		"say": ["Kto to powiedział?!", "Ja ci dam „dzień dobry”!", "Trzymajcie mnie, bo nie ręczę!", "Zaraz tu będzie nieprzyjemnie!"]},
	"piorun": {"g": "zly", "k": "awantura", "name": "Mariola Piorun", "tag": "Kłóci się z rozkładem jazdy. I wygrywa.", "col": "#e0762a",
		"look": [0, "#a33b1c", "#7a2a5a", "#2a2c31", 1, 1, "#a33b1c", 2, 1.0, 1.12, false],
		"say": ["Ja nie krzyczę, ja tak mówię!!!", "Z drogi, bo wchodzę!", "Pan mnie jeszcze nie zna!", "Będzie awantura. Już jest!"]},
	"raczka": {"g": "zly", "k": "zlodziej", "name": "Rysiek Lepka Rączka", "tag": "Pożycza bezterminowo i bez pytania.", "col": "#8a6ad0",
		"look": [1, "#23272f", "#3a3f3a", "#2a2c31", 0, 3, "#4a5a2f", 0, 0.98, 0.92, false],
		"say": ["Ja tylko patrzę.", "To moje. Od niedawna.", "Pan sprawdzi, czy zegarek jest.", "Leżało. W kieszeni, ale leżało."]},
	"torebka": {"g": "zly", "k": "zlodziej", "name": "Grażka Torebka", "tag": "Zawsze wraca z cudzymi zakupami.", "col": "#b05ac0",
		"look": [5, "#d8c08a", "#4a6a5a", "#5a4a3a", 1, 1, "#d8c08a", 7, 0.96, 1.0, true],
		"say": ["Podtrzymam pani torebkę.", "O, portfel. Sam wszedł.", "Reszta? Jaka reszta?", "Kochaniutki, daj się uścisnąć."]},
	"lacina": {"g": "zly", "k": "wulgarny", "name": "Bogdan Łacina", "tag": "Przecinki stawia słowami na „k”.", "col": "#c9a227",
		"look": [2, "#5a3a22", "#8a8d92", "#3a3a3d", 0, 3, "#2f6fb5", 0, 1.03, 1.18, false],
		"say": ["Ja @#$%, co za #&@% dzień!", "Idź pan w %#@!", "Kto tu, #$%&, zaparkował?!", "@#%&! I nie przepraszam!", "Dzień #%&@ dobry!"]},
	"megafon": {"g": "zly", "k": "wulgarny", "name": "Jolka Megafon", "tag": "Słychać ją w trzech gminach, a żałuje każda.", "col": "#d0508a",
		"look": [0, "#17181a", "#d0508a", "#23272f", 0, 1, "#17181a", 9, 1.0, 1.05, false],
		"say": ["Co się #$%& gapisz?!", "Ty kapuściany #&@%!", "SŁYSZYSZ MNIE?! SŁYSZYSZ!", "A twoja stara #%$& pierogi!", "Zamknij #@%& okno, jak nie pasuje!"]},
	"nalezy": {"g": "zly", "k": "roszczenie", "name": "Danuta Należysię", "tag": "Kierownika już wołała. Kierownik się zwolnił.", "col": "#3f9a9a",
		"look": [0, "#e8d9a0", "#e8e4da", "#8a7a5a", 1, 0, "#e8d9a0", 2, 0.97, 1.1, true],
		"say": ["Mnie się należy!", "Proszę natychmiast z kierownikiem!", "Ja tu płacę podatki!", "Pan mi ustąpi, i to już.", "Napiszę skargę. Trzy skargi!"]},
	"reklamacja": {"g": "zly", "k": "roszczenie", "name": "Krzysio Reklamacja", "tag": "Zwrócił chleb, bo czerstwiał.", "col": "#5f9a3f",
		"look": [5, "#8a6a3a", "#5a7a9a", "#6b7078", 0, 0, "#8a6a3a", 1, 0.99, 0.95, true],
		"say": ["Mam paragon z dziewięćdziesiątego ósmego!", "Żądam zwrotu za pogodę!", "Ten chodnik jest niezgodny z opisem.", "Rabat za to, że czekam!", "Pan mi wisi przeprosiny. Na piśmie."]},
	"kark": {"g": "zly", "k": "konfrontacja", "name": "Dżordż Problem", "tag": "Pyta, czy masz problem. Zaraz będziesz miał.", "col": "#7a8a9a",
		"look": [1, "#2a1c14", "#17181a", "#5a5f66", 0, 2, "#17181a", 0, 1.10, 1.32, false],
		"say": ["Masz jakiś problem?", "No co? No co?!", "Popatrz jeszcze raz. No popatrz.", "To jest MÓJ chodnik."]},
	"szlaban": {"g": "zly", "k": "konfrontacja", "name": "Wiesia Szlaban", "tag": "Staje na środku drogi i nie puszcza.", "col": "#c06a3f",
		"look": [0, "#b9b9b4", "#c0392b", "#f4f1e6", 1, 13, "#c0392b", 4, 0.98, 1.2, false],
		"say": ["Tędy się nie chodzi!", "No to mnie przejedź!", "Nie przepuszczę i co mi zrobisz?", "Ja tu stoję od rana i będę stała!"]},
	# --- samorzadowcy: zadnych partii, same obietnice
	"bulwa": {"g": "rad", "k": "rad", "name": "Radny Eugeniusz Bulwa", "tag": "Trzecia kadencja, ani jednej dziury mniej.", "col": "#a9762a",
		"look": [0, "#8c8c8c", "#6a5a3a", "#4a4030", 2, 0, "#a9762a", 11, 1.0, 1.26, false],
		"say": ["Dziury załatamy złotem. Będzie symbolicznie.", "Każdy rolnik dostanie własną obwodnicę!", "Podniosę ceny skupu i obniżę ceny w sklepie. Tego samego dnia!"]},
	"wstega": {"g": "rad", "k": "rad", "name": "Kunegunda Wstęga", "tag": "Otworzyła jeden krawężnik. Jedenaście razy.", "col": "#c8372d",
		"look": [5, "#5a2a1a", "#c8372d", "#2a2c31", 1, 1, "#c8372d", 11, 0.99, 1.0, false],
		"say": ["Przetnę wstęgę na każdej klatce schodowej!", "Aquapark w każdym bloku, zjeżdżalnia z balkonu!", "Otworzę metro. Budować będziemy później."]},
	"pompa": {"g": "rad", "k": "rad", "name": "Sołtys Ambroży Pompa", "tag": "Pompuje budżet, fontannę i samego siebie.", "col": "#2f6fb5",
		"look": [1, "#c9c2b0", "#2f4a6a", "#23304a", 2, 5, "#2f6fb5", 11, 1.02, 1.2, false],
		"say": ["Zalew połączymy z morzem. Kopać zaczynamy w piątek!", "Fontanna z ciepłą zupą na Rynku. Codziennie inna!", "Doprowadzę falę. Surferzy już pytają."]},
	"folder": {"g": "rad", "k": "rad", "name": "Kordian Folder", "tag": "Ma prezentację na wszystko i rozwiązanie na nic.", "col": "#5a3b8a",
		"look": [0, "#2a1c14", "#3a3050", "#23202e", 2, 0, "#5a3b8a", 11, 1.0, 0.94, true],
		"say": ["Lotnisko na każdym osiedlu. Slajd siódmy!", "Drony będą wynosić śmieci i wracać z pizzą!", "Mąków zostanie drugą stolicą. Pierwszą też rozważamy."]},
	"rabatka": {"g": "rad", "k": "rad", "name": "Bożydara Rabatka", "tag": "Obiecała bratki. Bratków nie ma do dziś.", "col": "#3d8b5a",
		"look": [0, "#d8b070", "#3d8b5a", "#e8e4da", 1, 1, "#3d8b5a", 11, 0.97, 1.05, false],
		"say": ["Palmy wzdłuż krajówki, podgrzewane!", "Zakażę zimy uchwałą. Projekt już jest.", "Każdy balkon z widokiem na góry. Góry usypiemy!"]},
	# --- nowobogaccy: drobne przekrety i doplaty do pol, ktore widac tylko w papierach
	"faktura": {"g": "now", "k": "now", "name": "Zenon Faktura", "tag": "Kostka brukowa bez paragonu, willa bez pozwolenia.", "col": "#d9a21b", "chain": true,
		"look": [1, "#23272f", "#f2f2ee", "#17181a", 0, 0, "#23272f", 0, 1.02, 1.24, true],
		"say": ["Paragon? Panie, ja mam złoty zegarek!", "Kostkę kładę, VAT-u nie kładę.", "Kolumny mam z przodu, z tyłu i w łazience.", "Netto, brutto… ja to liczę w basenach."],
		"ask": "o faktury", "nerve": "„Jakie faktury? Pracownicy? To wszystko kuzyni, przyszli pomóc. Czternastu kuzynów, od ośmiu lat.”"},
	"paleta": {"g": "now", "k": "now", "name": "Dżesika Paleta", "tag": "Sprzedaje zwroty jako nowe, a nowe jako kolekcjonerskie.", "col": "#e8509a", "chain": true,
		"look": [5, "#ffe08a", "#f4f4f0", "#e8509a", 1, 1, "#ffe08a", 2, 1.0, 1.0, true],
		"say": ["Torebka? Trzy pensje. Nie moje, moich dziewczyn.", "To nie jest zepsute, to edycja limitowana!", "Biorę dwa. Nie wiem co to, ale biorę.", "U mnie nawet pies ma karnet do spa."],
		"ask": "o reklamacje klientów", "nerve": "„Reklamacje przyjmujemy w siedzibie firmy. Siedziba jest w garażu, a garażu już nie ma.”"},
	"przebieg": {"g": "now", "k": "now", "name": "Marian Przebieg", "tag": "W jego komisie każde auto odmłodniało o dwieście tysięcy.", "col": "#8a4a2a", "chain": true,
		"look": [2, "#3a2a1e", "#6b1f2a", "#e8e4da", 0, 5, "#e8d9a0", 0, 1.03, 1.28, false],
		"say": ["Sto tysięcy przebiegu. Licznik sam się wzruszył.", "Marmur w garażu, żeby się gruz dobrze czuł.", "Byłem na Malediwach. Zimno i brak schabowego.", "Dziadek jeździł nim tylko do kościoła. W Rzymie."],
		"ask": "o liczniki", "nerve": "„Licznik? Panie, wiosną się cofa, jesienią przestawia. Jak zegary.”"},
	"hektar": {"g": "now", "k": "now", "name": "Hektar Kowalczyk", "tag": "Sto hektarów dopłat i ani jednego kłosa.", "col": "#5f8f3a", "chain": true,
		"look": [1, "#6a5a4a", "#3f6a3a", "#d8c9a0", 0, 5, "#d8b65a", 0, 1.04, 1.3, false],
		"say": ["Krowa? Krowa jest w papierach.", "Łąkę koszę raz w roku, dopłatę cztery.", "Nowy traktor stoi w salonie. U mnie w salonie.", "Orzę? Panie, od tego jest wniosek."],
		"ask": "o hektary", "nerve": "„Które pole? To pod basenem czy to na dnie jeziora? Wszystko zmierzone. Z samolotu. We mgle.”"},
	"dotacja": {"g": "now", "k": "now", "name": "Baronowa Dotacja", "tag": "Agroturystyka na sto łóżek. Gości: zero, łóżek: jedno.", "col": "#9a7ad0", "chain": true,
		"look": [0, "#4a2f1a", "#9a7ad0", "#f2f2ee", 1, 5, "#f4f1e6", 2, 0.99, 1.14, true],
		"say": ["Unia dała, Unia nie sprawdziła.", "Stajnia? To jest spa dla koni. Koni nie ma, spa działa.", "Tablicę o dofinansowaniu mam większą niż dom.", "Uprawiam innowacyjność. Kiepsko w tym roku wzeszła."],
		"ask": "o dofinansowanie", "nerve": "„Rozliczenie projektu? Wzięła je powódź. Tak, na wzgórzu. Tak, w sierpniu.”"},
}
const GROUPS := {"zly": "POSTRACH OKOLICY", "rad": "KANDYDACI DO SAMORZĄDU", "now": "NOWOBOGACCY"}
const PROMISES := ["Zniosę poniedziałki. We wtorek.", "Słońce do dwudziestej drugiej, przez cały rok!", "Każdemu średnia krajowa, i to powyżej średniej!", "Kolej magnetyczna do Tarniewa, dwie nitki!",
	"Darmowe wszystko, a reszta za pół ceny!", "Autostrada do każdej stodoły, zjazd przy oborze!", "Kolejki do lekarza zlikwiduję. Lekarza też, dla równowagi.", "PKS co trzy minuty i zawsze pusty!",
	"Sto tysięcy miejsc parkingowych, wszystkie przy wejściu!", "Emerytura od trzydziestki, wstecz!", "Deszcz tylko nocą i tylko na ogródki!", "Teleport przy urzędzie, bilet ulgowy!"]
const DODGE := ["„Pieniądze się znajdą. W ostateczności ogłosimy konkurs na pieniądze.”", "„Z oszczędności. Zaoszczędzimy na tym, że nic nie zbudujemy.”", "„Z drugiego budżetu. O pierwszym proszę nie pytać.”",
	"„Dobre pytanie. Bardzo dobre pytanie. Następne pytanie.”"]
const REACT := {
	"zly": ["O nie, znowu %s…", "Dzieci, na drugą stronę ulicy!", "Udawaj, że nas nie ma.", "Ktoś to wreszcie zgłosi?", "Wstyd na całą ulicę.", "Schowaj portfel i wzrok."],
	"rad": ["Cztery lata temu mówił to samo!", "A chodnik kiedy?", "Już raz podpisałem, starczy.", "Obiecanki cacanki.", "Przed wyborami to każdy miły."],
	"now": ["Auto za milion, a sąsiadom wisi za kostkę.", "Skąd oni na to mają?", "Zaparkował na trawniku. Klasyka.", "Kultury za to nie kupisz.", "Wczoraj handlował na bazarze."]}
const DRIVERS := ["Ludzie, ja na szychtę jadę!", "Mrożonki mi się topią!", "Żona rodzi! No, za miesiąc, ale jednak!", "Trzecia zmiana świateł i nic!", "Popieram, ale na chodniku!", "Dzieciak czeka pod szkołą!", "A objazd to gdzie?!"]

## Manifestacje: s kategoria (prawa, obyczaje, cel), w kto, t haslo na transparencie, h tabliczki, c okrzyki, y po co to wszystko.
const DEMOS := [
	{"s": "prawa", "w": "Kasjerki i kasjerzy", "t": "KRZESŁO PRZY KASIE!", "h": ["SIADAMY!", "PLECY!", "TERAZ!"], "col": "#d8322c", "c": ["Krzesła, nie krzyże!", "Kto stoi, ten boli!", "Kasa siedzi, a my nie!"], "y": "Dziewięć godzin na stojąco i jeden taboret na cały dyskont. Taboret jest kierownika."},
	{"s": "prawa", "w": "Kierowcy PKS", "t": "TOALETA NA KAŻDEJ PĘTLI", "h": ["PILNE!", "5 MINUT!", "DOŚĆ!"], "col": "#1f55b5", "c": ["Rozkład to nie pęcherz!", "Jedziemy, bo musimy!", "Pętla z drzwiami!"], "y": "Na pętli jest przystanek, latarnia i krzak. Krzak ma status zabytku."},
	{"s": "prawa", "w": "Nauczyciele", "t": "KREDA NIE Z MOJEJ KIESZENI", "h": ["TUSZ!", "PAPIER!", "RESPEKT!"], "col": "#3d8b5a", "c": ["Kto wpisuje, ten kupuje? Nie!", "Papier dla ksero!", "Uwaga do dzienniczka dla ministra!"], "y": "Tusz do drukarki kupują ze składki na wycieczkę, a wycieczka jest do sklepu po tusz."},
	{"s": "prawa", "w": "Rodzice z wózkami i osoby na wózkach", "t": "KRAWĘŻNIKI W DÓŁ!", "h": ["RAMPA!", "WINDA!", "3 CM!"], "col": "#e08a1f", "c": ["Trzy centymetry to Mont Blanc!", "Chodnik dla wszystkich!", "Zjazd, nie zjazd na skróty!"], "y": "Nowy chodnik ma stopnie. Projektant mówi, że to tarasy widokowe."},
	{"s": "prawa", "w": "Listonosze", "t": "PSY NA SMYCZ, LISTY DO SKRZYNKI", "h": ["ŁYDKA!", "AU!", "SMYCZ!"], "col": "#c9a227", "c": ["On tylko się bawi? My nie!", "Łydka nie zabawka!", "Skrzynka niżej, pies wyżej!"], "y": "Statystyka roczna: cztery nogawki, dwie torby i jeden podpis złożony zębami."},
	{"s": "prawa", "w": "Emeryci", "t": "ŁAWKA CO STO METRÓW", "h": ["KOLANA!", "SIEDZIMY!", "CIEŃ!"], "col": "#7a4aa0", "c": ["Kto usiądzie, ten dojdzie!", "Ławka to prawo, nie przywilej!", "Wolniej też człowiek!"], "y": "Z domu do przychodni jest osiemset metrów i zero ławek. Do banku ławek jest sześć."},
	{"s": "obyczaje", "w": "Ruch Wolnej Piżamy", "t": "PIŻAMA STROJEM WIZYTOWYM", "h": ["KAPCIE!", "PASKI!", "LUZ!"], "col": "#5a8ad0", "c": ["Flanela do urzędu!", "Guziki to opresja!", "Śpię, więc jestem!"], "y": "Chcą załatwiać sprawy urzędowe w piżamie. W urzędzie i tak wszyscy ziewają."},
	{"s": "obyczaje", "w": "Taneczny Komitet Rynku", "t": "TAŃCE NA RYNKU DO RANA", "h": ["DISCO!", "OBRÓT!", "BIS!"], "col": "#e8509a", "c": ["Polonez bez zezwolenia!", "Kto nie skacze, ten sołtys!", "Ciszej nie umiemy!"], "y": "Ostatnie pozwolenie na tańce wydano na oberek w sześćdziesiątym czwartym. Wygasło."},
	{"s": "obyczaje", "w": "Front Wyzwolonych Sandałów", "t": "SKARPETA DO SANDAŁA: LEGALNIE!", "h": ["DUMNIE!", "OBIE!", "BEŻ!"], "col": "#8a6a3a", "c": ["Skarpety górą!", "Palce też mają uczucia!", "Koniec ze wstydem od kostki w dół!"], "y": "Żądają strefy wolnej od spojrzeń w dół. Na początek cały powiat."},
	{"s": "obyczaje", "w": "Całuśni bez Granic", "t": "WIĘCEJ CAŁOWANIA NA ŁAWKACH", "h": ["CMOK!", "PARAMI!", "CZULE!"], "col": "#d8322c", "c": ["Usta usta, ława pusta!", "Czułość to nie wykroczenie!", "Straż też kogoś kocha!"], "y": "Strażnik gminny kazał parze po siedemdziesiątce zachować odstęp. Są małżeństwem od pół wieku."},
	{"s": "cel", "w": "Liga Zniesienia Poniedziałków", "t": "PRECZ Z PONIEDZIAŁKIEM!", "h": ["WTOREK!", "NIE!", "SPAĆ!"], "col": "#2b2f33", "c": ["Tydzień ma sześć dni!", "Poniedziałek to przeżytek!", "Po niedzieli od razu piątek!"], "y": "W przyszłym tygodniu protestują znowu. W poniedziałek, bo mają wolne."},
	{"s": "cel", "w": "Gołębie Mają Głos", "t": "PRAWO GŁOSU DLA GOŁĘBI", "h": ["GRUU!", "ZIARNO!", "URNA!"], "col": "#6a7488", "c": ["Jedno ziarno, jeden głos!", "Gruchamy, bo mamy powody!", "Pomnik dla każdego!"], "y": "Policzyli, że gołębie mają w mieście większość. Na pomniku już rządzą."},
	{"s": "cel", "w": "Komitet Przesunięcia Morza", "t": "MORZE DO MĄKOWA!", "h": ["PLAŻA!", "FALA!", "MEWY!"], "col": "#1f9a9f", "c": ["Bałtyk bliżej ludzi!", "Dwieście kilometrów to nie problem!", "Molo na Rynku!"], "y": "Wniosek złożono w dwóch egzemplarzach: do gminy i do morza. Morze odpisało szybciej."},
	{"s": "cel", "w": "Wolni od Grawitacji", "t": "STOP GRAWITACJI!", "h": ["W GÓRĘ!", "LEKKO!", "HOP!"], "col": "#7446a8", "c": ["Nikt nas nie pytał o ciążenie!", "Jabłko spadło, my nie musimy!", "Podskocz, jeśli popierasz!"], "y": "Uważają ciążenie za podatek ukryty. Skaczą w ramach nieposłuszeństwa, na razie krótko."},
	{"s": "cel", "w": "Zwolennicy Drugiego Księżyca", "t": "ODDAJCIE NAM DRUGI KSIĘŻYC", "h": ["DWA!", "PEŁNIA!", "GDZIE?"], "col": "#c98a2f", "c": ["Jeden to za mało!", "Dziadek pamięta dwa!", "Ciemno wszędzie, oddać!"], "y": "Dziadek jednego z nich widział dwa księżyce, wracając z wesela. To główny dowód."},
]
const CATS := {"prawa": "prawa grup i zawodów", "obyczaje": "luźniejsze obyczaje", "cel": "cel, którego nikt nie rozumie"}

var game
var world
var rings: Array = []                # ronda z mapy: {c, r, dir, nodes, way}
var demo := {}
var _crowd: Array = []               # manifestanci, ktorzy ida w szyku
var _mesh := {}
var _cd := {"zly": 9.0, "rad": 22.0, "now": 38.0}
var _had := {"zly": false, "rad": false, "now": false}
var _last := {}
var _t := 0.0
var _demo_t := 95.0
var _say_t := 3.0
var _talk_t := 2.0
var _reg := ""
var paused := false                  # testy: nic nie pojawia sie samo


func setup(g) -> void:
	game = g
	world = g.world
	_demo_t = game.rng.randf_range(70.0, 130.0)


func on() -> bool:
	return not paused and not game.hs.get("zin_off", false)


func toggle() -> void:
	game.hs["zin_off"] = on()
	if not on():
		clear()


## Zmiana miasta, konta albo wylaczenie: nikt nie zostaje.
func clear() -> void:
	end_demo()
	for a in game.actors.duplicate():
		if is_instance_valid(a) and a.star != "":
			game.actors.erase(a)
			a.queue_free()
	_cd = {"zly": 9.0, "rad": 22.0, "now": 38.0}
	_demo_t = game.rng.randf_range(70.0, 130.0)


func live(g := "") -> Array:
	return game.actors.filter(func(a): return a.star != "" and a.state != "ko" and (g == "" or WHO[a.star]["g"] == g))


# ------------------------------------------------------------------ kartoteka
func _file(id: String) -> Array:
	var Z: Dictionary = game.hs.get("zin", {})
	return Z.get(id, [0, 0])


func _note(id: String, met: int, bad: int) -> void:
	var Z: Dictionary = game.hs.get("zin", {})
	var q := _file(id)
	Z[id] = [int(q[0]) + met, int(q[1]) + bad]
	game.hs["zin"] = Z


func met(id: String) -> bool:
	return int(_file(id)[0]) > 0


## Niechec mieszkancow 0..100: rosnie z kazdym wybrykiem.
func dislike(id: String) -> int:
	return mini(100, {"zly": 58, "rad": 41, "now": 47}[WHO[id]["g"]] + int(_file(id)[1]) * 3)


# ------------------------------------------------------------------ pojawianie sie
func _look(id: String) -> Dictionary:
	if not _mesh.has(id):
		var r := RandomNumberGenerator.new()
		r.seed = hash(id)
		_mesh[id] = game.Models.person("star", r, WHO[id].get("chain", false), WHO[id]["look"])
	return _mesh[id]


## Opcje dla spawn_actor: wyglad i tozsamosc znanej osoby (pusty id = zwykly przechodzien).
func opt(id: String) -> Dictionary:
	return {} if id == "" else {"m": _look(id), "star": id}


func _pick(g: String) -> String:
	var c := WHO.keys().filter(func(k): return WHO[k]["g"] == g and k != _last.get(g, "") and not live().any(func(a): return a.star == k))
	return c[game.rng.randi() % c.size()] if not c.is_empty() else ""


func spawn(id: String, p := Vector2.INF):
	var g: String = WHO[id]["g"]
	var lo: float = game.view_h * 1.05 + 1.5
	if p == Vector2.INF:
		for i in 10:
			var q: Vector2 = game.heroes._spot(["shop", "bar", "disc", "market", "square", "station", "arcade", "office", "church"], 5.0)
			if q != Vector2.INF and q.distance_to(game.player_pos()) > lo and q.distance_to(game.player_pos()) < 36.0:
				p = q
				break
		if p == Vector2.INF:
			p = game._ring(lo, lo + 14.0)
		if p == Vector2.INF:
			return null
	_last[g] = id
	var a = game.spawn_actor("ped", p, opt(id))
	if g == "now":
		_park(p, id, [21, 16, 15, 17, 20, 21][game.rng.randi() % 6], {"flash": true, "star": id})
	elif g == "rad" and game.rng.randf() < 0.6:
		var v = _park(p, id, 35, {"star": id, "paint": Color(WHO[id]["col"])})
		if v != null:                                          # nazwisko na dachu wozu wyborczego
			var l := Label3D.new()
			var nm: String = WHO[id]["name"]
			nm = nm.get_slice(" ", nm.get_slice_count(" ") - 1).to_upper()
			l.text = "KANDYDUJE\n" + nm
			l.font = game.hud.FONT_D
			l.font_size = 32
			l.pixel_size = v.width * 0.80 / maxf(l.font.get_string_size("KANDYDUJE", HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x, l.font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x)
			l.line_spacing = -8.0
			l.outline_size = 0
			l.modulate = Color("#15181c")
			l.position = Vector3(0, 0.60, 0.13)
			l.rotation = Vector3(-PI * 0.5, 0, 0)
			v.add_child(l)
	return a


## Auto znanej osoby, dwoma kolami na chodniku.
func _park(p: Vector2, _id: String, body: int, o: Dictionary):
	var r: Dictionary = world.roads.nearest(p, 14.0)
	if r.is_empty() or world.roads.kind(r["way"]) > 6:
		return null
	var d: Vector2 = r["dir"]
	var n := Vector2(-d.y, d.x)
	if n.dot(p - r["p"]) < 0.0:
		n = -n
	for k in [0.0, 1.8, -1.8, 3.4, -3.4]:
		var q: Vector2 = r["p"] + d * k + n * (world.roads.width(r["way"]) * 0.5 + 0.12)
		var ok: bool = q.distance_to(game.player_pos()) > game.view_h * 1.05
		for c in [q, q + d * 0.7, q - d * 0.7, q + n * 0.3]:
			ok = ok and not world.is_solid_at(c)
		for v in game.vehicles:
			ok = ok and v.pos.distance_to(q) > 1.9
		if ok:
			var v = game.spawn_vehicle(body, q, d.angle(), "parked", "", o)
			return v
	return null


## Nuworysz za kolkiem: [auto, kierowca] dla ruchu ulicznego.
func rich_ride() -> Dictionary:
	if not on():
		return {}
	var id := _pick("now")
	return {} if id == "" else {"body": [21, 16, 15, 17, 16][game.rng.randi() % 5], "flash": true, "star": id}


func on_car_taken(v) -> void:
	for a in live():
		if a.star == v.star:
			a.say_t = 0.0
			a.speak(["To auto jest na firmę! A firma na szwagra!", "Zostaw! Leasing jeszcze ciepły!", "Policja! Albo nie, lepiej bez policji!"][game.rng.randi() % 3], 3.0)
			_note(v.star, 0, 1)
			return


# ------------------------------------------------------------------ zachowanie
func _foot() -> bool:
	return game.pcar == null and game.state == "play" and game.player.hp > 0.0


## Najblizszy dorosly z tlumu (dzieci zostawiamy w spokoju).
func _victim(p: Vector2, r: float):
	var best = null
	var bd := r
	for w in game.crowd.people:
		if w.v > 8 or w.mode in ["ext", "flee"] or w.own.begins_with("ev:"):
			continue
		var d: float = w.pos.distance_to(p)
		if d < bd and game.crowd._var[w.v]["m"]["name"] != "Dziecko":
			bd = d
			best = w
	return best


func _walk(a, to: Vector2, sp: float, stop := 0.3) -> Array:
	var o: Vector2 = to - a.pos
	if o.length() < stop:
		return [Vector2.ZERO, 0.0]
	a.facing = o.normalized()
	return [a.facing, sp * world.speed_at(a.pos)]


func _roam(a, dt: float, sp := 0.8, r := 6.0) -> Array:
	var D: Dictionary = a.sd
	D["gt"] = D.get("gt", 0.0) - dt
	if D["gt"] <= 0.0:
		D["gt"] = game.rng.randf_range(3.0, 9.0)
		for i in 8:
			var q: Vector2 = a.home + Vector2.from_angle(game.rng.randf() * TAU) * game.rng.randf_range(0.8, r)
			if not world.blocked(q, a.radius) and not world.is_road_at(q):
				D["goal"] = q
				break
	return _walk(a, D.get("goal", a.pos), sp)


func _speak(a, dur := 2.4) -> void:
	a.say_t = 0.0
	a.speak((WHO[a.star]["say"] as Array)[game.rng.randi() % (WHO[a.star]["say"] as Array).size()], dur)


func _hit_road(a, t: float, line := "") -> void:             # odchodzi i przez chwile nie wraca
	a.sd["leave"] = t
	a.sd["mad"] = 0.0
	a.sd["pcd"] = maxf(a.sd.get("pcd", 0.0), 35.0)
	if line != "":
		a.say_t = 0.0
		a.speak(line, 2.6)


func promise(id: String) -> String:
	var own: Array = WHO[id]["say"]
	return own[game.rng.randi() % own.size()] if game.rng.randf() < 0.45 else PROMISES[game.rng.randi() % PROMISES.size()]


## Jeden krok znanej osoby: [kierunek, predkosc]. Wola go actor.gd zamiast zwyklego przechodnia.
func act(a, dt: float) -> Array:
	var rng: RandomNumberGenerator = game.rng
	var D: Dictionary = a.sd
	for k in ["cd", "pcd", "talk", "hit", "leave", "wt"]:
		D[k] = maxf(0.0, D.get(k, 0.0) - dt)
	var W: Dictionary = WHO[a.star]
	var pp: Vector2 = game.player_pos()
	var dp: float = a.pos.distance_to(pp)
	var foot: bool = _foot() and world.los(a.pos, pp)
	if not D.get("met", false) and dp < 6.0:
		D["met"] = true
		_note(a.star, 1, 0)
	if D["leave"] > 0.0:
		return _walk(a, a.pos + (a.pos - pp).normalized() * 3.0, 1.3)
	if D.get("mad", 0.0) > 0.0:
		return _brawl(a, dt, dp, foot)
	match W["k"]:
		"awantura":
			if D.get("w") == null and D["cd"] <= 0.0:
				if foot and dp < 4.5 and D["pcd"] <= 0.0 and rng.randf() < 0.4:
					D["mad"] = 8.0
					D["n"] = 0
					D["pcd"] = 45.0
					a.speak(["Co się gapisz?!", "Ty! Tak, ty!", "Zaraz ci wytłumaczę ręcznie!"][rng.randi() % 3], 2.4)
					return [Vector2.ZERO, 0.0]
				D["w"] = _victim(a.pos, 8.0)
				D["wt"] = 9.0
				if D["w"] == null:
					D["cd"] = 3.0
			var r := _chase_one(a, 1.5)
			if r[0]:
				_scene(a, ["Ratunku, znowu to samo!", "Proszę mnie zostawić!", "Ja tylko po bułki!"], "shout")
				D["cd"] = rng.randf_range(8.0, 15.0)
			if not r[1].is_empty():
				return r[1]
		"zlodziej":
			if foot and dp < 6.0 and D["pcd"] <= 0.0 and game.cash > 12.0:      # portfel gracza tez jest portfelem
				if dp < 0.5:
					D["pcd"] = 70.0
					var take := int(minf(game.cash, rng.randf_range(12.0, 45.0)))
					game.cash -= take
					a.loot += take
					game.add_float("%s: −%d zł z twojej kieszeni!" % [W["name"], take], game.player.pos, Color("#ff8a6e"), 2.4)
					game.sfx.play("steal")
					game.press.hint("okradziony", {"kto": W["name"], "kwota": take}, a.pos)
					_note(a.star, 0, 1)
					_run(a, pp, 6.0)
					return [Vector2.ZERO, 0.0]
				return _walk(a, pp, 1.35, 0.4)
			if D.get("w") == null and D["cd"] <= 0.0:
				D["w"] = _victim(a.pos, 8.0)
				D["wt"] = 9.0
				if D["w"] == null:
					D["cd"] = 3.0
			var r := _chase_one(a, 1.25)
			if r[0]:
				_scene(a, ["Mój portfel!", "Złodziej! Łapać!", "Moje zakupy!"], "steal")
				a.loot += rng.randi_range(15, 50)
				D["cd"] = rng.randf_range(14.0, 24.0)
				_run(a, a.pos - a.facing, 3.5)
				return [Vector2.ZERO, 0.0]
			if not r[1].is_empty():
				return r[1]
		"wulgarny":
			if D["talk"] <= 0.0:
				D["talk"] = rng.randf_range(3.5, 6.5)
				_speak(a)
				D["n"] = D.get("n", 0) + 1
				if D["n"] % 3 == 1:
					_note(a.star, 0, 1)
			if foot and dp < 3.0:
				a.facing = (pp - a.pos).normalized()
				return [Vector2.ZERO, 0.0]
		"roszczenie":
			if foot and dp < 9.0 and D["pcd"] <= 0.0:
				if D["talk"] <= 0.0 and dp < 2.5:
					D["talk"] = 3.2
					_speak(a, 2.8)
				if dp < 1.5:
					D["near"] = D.get("near", 0.0) + dt
					if D["near"] > 12.0:
						D["near"] = 0.0
						_note(a.star, 0, 1)
						if not D.get("shame", false):
							D["shame"] = true
							game.add_wstyd(1)
							game.hud.message("%s robi scenę na pół ulicy. Ludzie patrzą na ciebie." % W["name"])
						_hit_road(a, 4.0, "Zapamiętam pana! Mam zdjęcie!")
				return _walk(a, pp, 1.3, 0.85)
			if D["talk"] <= 0.0:
				D["talk"] = rng.randf_range(5.0, 10.0)
				_speak(a)
		"konfrontacja":
			if D.get("block", 0.0) > 0.0:                      # stoi na jezdni
				D["block"] -= dt
				if D["talk"] <= 0.0:
					D["talk"] = 3.0
					_speak(a)
				if D["block"] <= 0.0:
					D["goal"] = a.home
					D["gt"] = 8.0
				return [Vector2.ZERO, 0.0]
			if foot and dp < 6.5 and D["pcd"] <= 0.0:
				if dp < 0.6:
					if D["talk"] <= 0.0:
						D["talk"] = 2.4
						D["n"] = D.get("n", 0) + 1
						_speak(a, 2.0)
						if D["n"] > 1:
							game.player.hit_by(a.pos, 0.2, 0.22)
							game.sfx.play("thud", 0.5)
						if D["n"] >= 4:
							D["n"] = 0
							_note(a.star, 0, 1)
							_hit_road(a, 4.0, "No. I tak ma być.")
				return _walk(a, pp, 1.35, 0.42)
			if D["cd"] <= 0.0:
				var r: Dictionary = world.roads.nearest(a.pos, 9.0)
				if r.is_empty() or world.roads.kind(r["way"]) > 5:
					D["cd"] = 8.0
				else:
					D["road"] = r["p"]
					D["cd"] = rng.randf_range(32.0, 50.0)
					D["wt"] = 9.0
			if D.has("road"):
				if a.pos.distance_to(D["road"]) < 0.35:
					D.erase("road")
					D["block"] = rng.randf_range(7.0, 11.0)
					_note(a.star, 0, 1)
				elif D["wt"] <= 0.0:
					D.erase("road")
				else:
					return _walk(a, D["road"], 1.1, 0.2)
		"rad":
			if foot and dp < 10.0 and D["pcd"] <= 0.0:         # wyborca w zasiegu wzroku
				if dp < 2.2 and D["talk"] <= 0.0:
					D["talk"] = 4.2
					D["prom"] = promise(a.star)
					a.say_t = 0.0
					a.speak(D["prom"], 3.8)
				if dp < 1.4:
					D["near"] = D.get("near", 0.0) + dt
					if D["near"] > 15.0:
						D["near"] = 0.0
						_hit_road(a, 3.0, "Jeszcze pan do mnie wróci!")
				return _walk(a, pp, 1.45, 0.8)
			if D.get("w") == null and D["cd"] <= 0.0:
				D["w"] = _victim(a.pos, 9.0)
				D["wt"] = 9.0
				D["cd"] = 3.0
			var r := _chase_one(a, 1.3, 0.8)
			if r[0]:
				D["cd"] = rng.randf_range(4.0, 7.0)
				a.say_t = 0.0
				a.speak(promise(a.star), 3.4)
				_note(a.star, 0, 1 if rng.randf() < 0.3 else 0)
				var w = r[2]
				w.t = maxf(w.t, 2.0)
				_reply(w.pos, "rad", a)
			if not r[1].is_empty():
				return r[1]
		"now":
			if D["talk"] <= 0.0:
				D["talk"] = rng.randf_range(4.5, 9.0)
				_speak(a, 3.0)
				if rng.randf() < 0.25:
					_note(a.star, 0, 1)
			if foot and dp < 3.0:
				a.facing = (pp - a.pos).normalized()
				return [Vector2.ZERO, 0.0]
			return _roam(a, dt, 0.7, 2.6)
	return _roam(a, dt)


## Idzie do upatrzonej osoby. [doszedl, ruch albo [], osoba]
func _chase_one(a, sp: float, stop := 0.55) -> Array:
	var D: Dictionary = a.sd
	var w = D.get("w")
	if w == null:
		return [false, [], null]
	if D["wt"] <= 0.0 or not game.crowd.people.has(w):
		D["w"] = null
		D["cd"] = maxf(D["cd"], 2.0)
		return [false, [], null]
	if a.pos.distance_to(w.pos) < stop:
		a.facing = (w.pos - a.pos).normalized()
		if stop > 0.6:
			D["w"] = null
		return [true, [Vector2.ZERO, 0.0], w]
	return [false, _walk(a, w.pos, sp, 0.1), w]


## Wybryk na przechodniu: ofiara krzyczy i ucieka, ulica patrzy.
func _scene(a, cries: Array, snd: String) -> void:
	var w = a.sd["w"]
	a.sd["w"] = null
	_speak(a)
	var v = game.crowd.promote(w)
	v.alarm(a.pos, 0.8)
	v.say_t = 0.0
	v.speak(cries[game.rng.randi() % cries.size()], 2.4)
	game.sfx.at(snd, a.pos, 0.5)
	_note(a.star, 0, 1)


func _run(a, from: Vector2, t: float) -> void:
	a.state = "flee"
	a.goal = (a.pos - from).normalized() if a.pos.distance_to(from) > 0.01 else Vector2.from_angle(game.rng.randf() * TAU)
	a.timer = t


func _brawl(a, dt: float, dp: float, foot: bool) -> Array:
	var D: Dictionary = a.sd
	D["mad"] -= dt
	if not foot or dp > 9.0 or game.player.hp <= 18.0:        # dokuczliwy, ale nie morderca
		_hit_road(a, 4.0, "Masz szczęście, że mi się spieszy!")
		return [Vector2.ZERO, 0.0]
	if dp < 0.52:
		if D["hit"] <= 0.0:
			D["hit"] = 1.3
			D["n"] = D.get("n", 0) + 1
			game.hurt_player(5.0, a.pos, a)
			game.sfx.at("hit", a.pos, 0.6)
			if D["n"] >= 3:
				_note(a.star, 0, 1)
				_hit_road(a, 5.0, "I żebym cię tu więcej nie widział!")
		return _walk(a, game.player.pos, 0.0, 0.0)
	return _walk(a, game.player.pos, 1.9, 0.4)


## Oberwal: nerwus oddaje, reszta ucieka jak wszyscy.
func on_hurt(a, by) -> bool:
	if by != game.player or not WHO[a.star]["k"] in ["awantura", "konfrontacja", "wulgarny"] or game.pcar != null:
		return false
	a.sd["mad"] = 9.0
	a.sd["n"] = 0
	a.sd["leave"] = 0.0
	return true


## Nokaut znanej osoby: ulica ma swoje zdanie.
func on_ko(a) -> void:
	var g: String = WHO[a.star]["g"]
	for w in game.crowd.people:
		if w.pos.distance_to(a.pos) < 8.0 and w.mode in ["idle", "stand"]:
			w.cheer = 1.0 if w.mode == "stand" else 0.0
	if g == "zly":
		game.events._say(a.pos + Vector2(0, -0.8), ["No nareszcie!", "Ja nic nie widziałem.", "Należało się.", "Brawo! Znaczy, jak tak można."][game.rng.randi() % 4], Color("#15181c"))
		game.sfx.at("clap", a.pos, 0.6)
	elif g == "rad":
		game.hud.message("%s zwołuje konferencję prasową. Obiecuje na niej więcej ochrony i darmowe plastry." % WHO[a.star]["name"])
		game.add_wstyd(1)
	else:
		game.hud.message("%s dzwoni do adwokata. Adwokat dzwoni po zaległą fakturę." % WHO[a.star]["name"])


func _reply(p: Vector2, g: String, a) -> void:
	var t: String = REACT[g][game.rng.randi() % REACT[g].size()]
	if t.contains("%s"):
		t = t % (WHO[a.star]["name"] as String).get_slice(" ", 0)
	game.events._say(p, t, Color("#15181c"))


## Co pol sekundy: kto ma sie pojawic, kto schodzi z drogi, kto komentuje.
func _people() -> void:
	var rng: RandomNumberGenerator = game.rng
	var pp: Vector2 = game.player_pos()
	var h: float = game.clock * 24.0
	var all := live()
	var urban: bool = pp.distance_to(world.center) < 420.0 or world.nearest_place(pp)[1] < 80.0
	for g in GROUPS:
		var have: bool = all.any(func(a): return WHO[a.star]["g"] == g)
		if _had[g] and not have:
			_cd[g] = rng.randf_range(25.0, 70.0)
		_had[g] = have
		_cd[g] -= 0.5
		if have or _cd[g] > 0.0 or not urban or game.state != "play" or g == "rad" and (h < 7.5 or h > 21.0) or g == "now" and (h < 8.0 or h > 23.0):
			continue
		_cd[g] = 6.0
		var id := _pick(g)
		if id != "":
			spawn(id)
	for a in all:
		if WHO[a.star]["g"] != "zly" or a.state == "flee":
			continue
		for w in game.crowd.people:                            # ludzie schodza z drogi
			if w.v > 11 or not w.mode in ["idle", "go"] or w.own.begins_with("ev:") or a.sd.get("w") == w:
				continue
			if w.pos.distance_squared_to(a.pos) < 2.6 and rng.randf() < 0.5:
				var q: Vector2 = w.pos + (w.pos - a.pos).normalized().rotated(rng.randf_range(-0.6, 0.6)) * 2.4
				if not world.blocked(q, 0.12) and not world.is_road_at(q):
					w.path = PackedVector2Array([w.pos, q])
					w.mode = "go"
					w.t = 4.0
	_talk_t -= 0.5
	if _talk_t <= 0.0:
		_talk_t = rng.randf_range(5.0, 9.0)
		for a in all:
			if a.pos.distance_to(pp) > 11.0 or a.say_t > 0.5 and rng.randf() < 0.5:
				continue
			for w in game.crowd.people:
				var d: float = w.pos.distance_to(a.pos)
				if d > 1.2 and d < 5.0 and w.mode != "ext" and rng.randf() < 0.5:
					_reply(w.pos, WHO[a.star]["g"], a)
					return
		for v in game.vehicles:                                # nuworysz pokrzykuje zza kierownicy
			if v.star != "" and v.mode == "traffic" and v.pos.distance_to(pp) < 9.0:
				game.events._say(v.pos, ["Z drogi, hołota!", "Trzysta koni i wszystkie moje!", "Trąbię, bo mogę!", "Mandat? Wrzucę w koszty."][rng.randi() % 4], Color(WHO[v.star]["col"]))
				game.sfx.at("horn", v.pos, 0.5)
				if not v.keep and rng.randf() < 0.5:
					_note(v.star, 1, 1)
				return


# ------------------------------------------------------------------ rozmowy
## Znana osoba w zasiegu reki albo null.
func near():
	if not on() or not _foot():
		return null
	var best = null
	var bd := 1.05
	for a in live():
		var d: float = a.pos.distance_to(game.player.pos)
		if d < bd and a.state != "flee" and a.sd.get("mad", 0.0) <= 0.0:
			bd = d
			best = a
	return best


func prompt(a) -> String:
	return "%s  ·  %s" % [WHO[a.star]["name"], {"zly": "powiedz coś", "rad": "wysłuchaj obietnicy", "now": "zagadaj"}[WHO[a.star]["g"]]]


func talk(a) -> void:
	a.sd["leave"] = 0.0
	match WHO[a.star]["g"]:
		"zly": _talk_bad(a)
		"rad": _talk_pol(a)
		"now": _talk_rich(a)


func _talk_bad(a) -> void:
	var W: Dictionary = WHO[a.star]
	var c: int = {"awantura": 15, "zlodziej": 20, "wulgarny": 10, "roszczenie": 25, "konfrontacja": 15}[W["k"]]
	game.dialog({"title": W["name"], "text": "%s Niechęć okolicy: %d%%. „%s”" % [W["tag"], dislike(a.star), W["say"][game.rng.randi() % W["say"].size()]], "col": Color(W["col"]), "opts": [
		["Zwróć uwagę kulturalnie", func():
			if game.rng.randf() < 0.5:
				_hit_road(a, 7.0, ["Dobra, dobra, już idę…", "Nikt mnie tu nie rozumie.", "Jeszcze pogadamy!"][game.rng.randi() % 3])
				game.sfx.at("clap", a.pos, 0.7)
				if game.wstyd > 0:
					game.add_wstyd(-1)
				game.add_float("Ulica bije brawo", game.player.pos, Color("#9be58a"), 2.2)
			elif W["k"] in ["awantura", "konfrontacja"]:
				a.sd["mad"] = 8.0
				a.sd["n"] = 0
				a.speak("Kto mnie będzie pouczał?!", 2.4)
			else:
				_hit_road(a, 0.0)
				_speak(a, 3.0)
				_note(a.star, 0, 1)
				game.hud.message("Kultura odbiła się od ściany. Ściana była grubiańska.")],
		["Daj %d zł na odczepne" % c, func():
			game.cash -= c
			game.sfx.play("coin")
			_hit_road(a, 8.0, ["No, i to rozumiem.", "Jutro ta sama kwota!", "Tylko tyle?"][game.rng.randi() % 3]), game.cash >= c],
		["Udawaj, że to nie do ciebie", func(): a.sd["pcd"] = 20.0]]})


func days_left() -> int:
	return TERM - 1 - posmod(game.day, TERM)


func _when() -> String:
	var n := days_left()
	return "dziś, wyniki o 21:00" if n == 0 else "jutro" if n == 1 else "za %d dni" % n


func _talk_pol(a) -> void:
	var W: Dictionary = WHO[a.star]
	var id: String = a.star
	var p: String = a.sd.get("prom", promise(id))
	a.sd["prom"] = p
	a.sd["near"] = 0.0
	game.dialog({"title": W["name"], "text": "„%s” W zamian drobiazg: deklaracja poparcia w wyborach samorządowych (%s). Podpis tu, tu i na odwrocie." % [p, _when()], "col": Color(W["col"]), "opts": [
		["Podpisz deklarację poparcia", func(): _support(a, p)],
		["Zapytaj, skąd na to pieniądze", func():
			game.dialog({"title": W["name"], "text": DODGE[game.rng.randi() % DODGE.size()] + " Po chwili dodaje: „%s”" % promise(id), "col": Color(W["col"]), "opts": [
				["Dobrze już, podpisuję", func(): _support(a, p)],
				["Zażądaj harmonogramu na piśmie", func():
					_hit_road(a, 7.0, "Przepraszam, mam drugie otwarcie!")
					_note(id, 0, 1)
					game.hud.message("Na słowo „harmonogram” kandydat znika szybciej niż budżet na chodniki.")],
				["Odejdź", func(): a.sd["pcd"] = 25.0]]})],
		["Odmów i idź dalej", func():
			a.sd["pcd"] = 18.0
			a.speak("A gdybym dorzucił basen?", 3.0)]]})


func _support(a, p: String) -> void:
	var id: String = a.star
	var P: Dictionary = game.hs.get("popar", {})
	var first: bool = not P.has(id)
	P[id] = int(P.get(id, 0)) + 1
	game.hs["popar"] = P
	var O: Array = game.hs.get("obiet", [])
	O.append([id, p])
	while O.size() > 8:
		O.pop_front()
	game.hs["obiet"] = O
	game.sfx.play("stamp")
	_hit_road(a, 3.0, "Pańskiego głosu nie zapomnę do niedzieli!")
	a.sd["pcd"] = 60.0
	if int(game.hs.get("gadzet", -1)) != game.day:             # gadzet raz dziennie
		game.hs["gadzet"] = game.day
		match game.rng.randi() % 4:
			0:
				game.player.hp = minf(game.hp_max(), game.player.hp + 25.0)
				game.add_float("Kiełbasa wyborcza: +25 zdrowia", game.player.pos, Color("#ff9a9a"), 2.4)
			1:
				game.player.armor = maxf(game.player.armor, 30.0)
				game.add_float("Kamizelka z nazwiskiem kandydata", game.player.pos, Color("#9ad0ff"), 2.4)
			2:
				game.add_float("Długopis. Nie pisze.", game.player.pos, Color("#ffe066"), 2.4)
			3:
				game.player.stamina = 1.0
				game.add_float("Krówka „Głosuj słodko”", game.player.pos, Color("#ffe066"), 2.4)
	if P.size() >= 2 and first:
		game.press.hint("podpisy", {"n": P.size()})
		game.add_wstyd(1)
		game.hud.message("Gazeta gminna: „Tajemniczy obywatel popiera już %d kandydatów naraz”." % P.size())
	else:
		game.press.hint("podpis", {"kto": WHO[id]["name"]})
		game.hud.message("Deklaracja złożona. Obietnica trafia do segregatora „Po wyborach”.")


func _talk_rich(a) -> void:
	var W: Dictionary = WHO[a.star]
	var used: bool = a.sd.get("tip", false)
	game.dialog({"title": W["name"], "text": "%s „%s”" % [W["tag"], W["say"][game.rng.randi() % W["say"].size()]], "col": Color(W["col"]), "opts": [
		["Podziwiaj furę na głos", func():
			if used:
				a.speak("Już podziwiałeś. Za darmo to każdy może.", 3.0)
				return
			a.sd["tip"] = true
			var t: int = game.rng.randi_range(2, 6) * 10
			game.earn(t, game.player.pos, "napiwek za podziw")
			game.sfx.play("cash")
			game.add_wstyd(1)
			a.speak("Masz, kup sobie coś ładnego. Albo dwa.", 3.0)],
		["Zapytaj %s" % W["ask"], func():
			game.dialog({"title": W["name"], "text": W["nerve"], "col": Color(W["col"]), "opts": [
				["Przyjmij kopertę „na zapomnienie”", func():
					if a.sd.get("hush", false) or game.rng.randf() < 0.35:
						a.speak("Jaka koperta? Mój adwokat się odezwie!", 3.0)
						game.hud.message("Koperta była pusta. Jak hale produkcyjne w sprawozdaniu.")
					else:
						a.sd["hush"] = true
						game.earn(game.rng.randi_range(6, 14) * 10, game.player.pos, "na zapomnienie")
						game.sfx.play("bribe")
					_hit_road(a, 5.0)
					_note(a.star, 0, 1)],
				["Zapytaj głośniej, żeby usłyszała ulica", func():
					_hit_road(a, 8.0, "Nie mam z tym panem nic wspólnego!")
					_note(a.star, 0, 2)
					game.sfx.at("clap", a.pos, 0.7)
					if game.wstyd > 0:
						game.add_wstyd(-1)
					game.add_float("Ulica ma używanie", game.player.pos, Color("#9be58a"), 2.2)]]})],
		["Nie zazdroszczę", func():
			a.sd["pcd"] = 20.0
			a.speak("Jak to: bez zazdrości?! Bożena, słyszałaś?!", 3.0)]]})


# ------------------------------------------------------------------ wybory
func _elections() -> void:
	var term := floori((game.day * 24.0 + game.clock * 24.0 - ((TERM - 1) * 24.0 + 21.0)) / (TERM * 24.0)) + 1
	if not game.hs.has("wybory"):
		game.hs["wybory"] = term
	if term <= int(game.hs["wybory"]):
		return
	game.hs["wybory"] = term
	var P: Dictionary = game.hs.get("popar", {})
	var ids := WHO.keys().filter(func(k): return WHO[k]["g"] == "rad")
	var tot := 0.0
	for id in ids:
		tot += 1.0 + 0.8 * minf(5.0, float(P.get(id, 0)))
	var r: float = game.rng.randf() * tot
	var win: String = ids[0]
	for id in ids:
		r -= 1.0 + 0.8 * minf(5.0, float(P.get(id, 0)))
		if r <= 0.0:
			win = id
			break
	var got := ""
	for q in game.hs.get("obiet", []):
		if q[0] == win:
			got = q[1]
	var mine: bool = P.has(win)
	game.press.hint("wybory", {"kto": WHO[win]["name"]})
	game.hud.headline("Wybory samorządowe", "Wygrywa: %s. %s" % [WHO[win]["name"], "Twoja obietnica („%s”) przechodzi na następną kadencję." % got if got != "" else "Obietnice zostają odłożone na bezpieczne miejsce."])
	game.sfx.play("cheer")
	if mine:
		game.earn(50.0, game.player_pos(), "dieta męża zaufania")
	game.hs["popar"] = {}
	game.hs["obiet"] = []
	_note(win, 0, 2)


# ------------------------------------------------------------------ manifestacje
## Ronda z mapy: krotkie zamkniete petle po ulicach jednokierunkowych.
func _find_rings() -> void:
	rings.clear()
	var R = world.roads
	var done := {}
	for i in R.pi.size() / 3:
		var w: int = R.pi[i * 3]
		var a: int = R.pi[i * 3 + 1]
		if done.has(a) or not R.one_way(w) or not R.drive(w) or R.kind(w) > 4:
			continue
		var ring := [a]
		var pa := a
		var cur: int = R.pi[i * 3 + 2]
		var L: float = R.nodes[a].distance_to(R.nodes[cur])
		var closed := false
		for s in 26:
			ring.append(cur)
			var best := -1
			var ba := 9.0
			var din: Vector2 = (R.nodes[cur] - R.nodes[pa]).normalized()
			for o in R.neighbours(cur):
				if o[0] == pa or o[2] != 1 or not R.one_way(o[1]):
					continue
				var ang: float = din.angle_to((R.nodes[o[0]] - R.nodes[cur]).normalized())
				if ang < ba:
					ba = ang
					best = o[0]
			if best < 0:
				break
			L += R.nodes[cur].distance_to(R.nodes[best])
			pa = cur
			cur = best
			if L > 60.0:
				break
			if cur == a:
				closed = true
				break
		if not closed or ring.size() < 4:
			continue
		var c := Vector2.ZERO
		for q in ring:
			c += R.nodes[q]
		c /= ring.size()
		var lo := 1e9
		var hi := 0.0
		var area := 0.0
		for k in ring.size():
			var p: Vector2 = R.nodes[ring[k]] - c
			lo = minf(lo, p.length())
			hi = maxf(hi, p.length())
			area += p.cross(R.nodes[ring[(k + 1) % ring.size()]] - c)
		if hi < lo * 1.5 and lo > 1.3:
			for q in ring:
				done[q] = true
			rings.append({"c": c, "r": (lo + hi) * 0.5, "dir": signf(area), "nodes": ring, "way": w})


func _free_place(p: Vector2) -> bool:
	for w in game.roadlife.works:
		if w["mid"].distance_to(p) < 45.0:
			return false
	for e in game.events.today:
		if e["on"] and e["pos"].distance_to(p) < 16.0:
			return false
	return true


## Zaczyna manifestacje w pierscieniu lo..hi od punktu near. kind: rondo, pasy, przemarsz albo "" (los).
func start_demo(kind := "", near := Vector2.INF, lo := 24.0, hi := 130.0, which := -1) -> bool:
	if not demo.is_empty():
		return false
	var rng: RandomNumberGenerator = game.rng
	var R = world.roads
	if near == Vector2.INF:
		near = game.player_pos()
	var e := {}
	if kind == "rondo" or kind == "" and rng.randf() < 0.55:
		var c := rings.filter(func(q): return q["c"].distance_to(near) >= lo and q["c"].distance_to(near) <= hi and _free_place(q["c"]))
		if not c.is_empty():
			var q: Dictionary = c[rng.randi() % c.size()]
			e = {"kind": "rondo", "pos": q["c"], "c": q["c"], "r": q["r"], "dir": q["dir"], "nodes": q["nodes"], "way": q["way"]}
	if e.is_empty() and (kind == "pasy" or kind == "" and rng.randf() < 0.6):
		e = _crossing(near, lo, hi)
	if e.is_empty() and kind in ["", "przemarsz"]:
		e = _march(near, lo, hi)
	if e.is_empty():
		return false
	var q: Dictionary = DEMOS[which if which >= 0 else rng.randi() % DEMOS.size()]
	e["q"] = q
	e["t"] = 25.0 if e["kind"] == "pasy" else 0.0
	e["ttl"] = rng.randf_range(120.0, 210.0)
	e["n"] = rng.randi_range(14, 20)
	if e["kind"] == "rondo":
		e["n"] = mini(e["n"], int(TAU * e["r"] / 0.46 * 2.0 * 0.6))
	e["node"] = null
	e["scare"] = 0.0
	e["hold"] = 7.0
	e["feed"] = 0.0
	var nm: String = R.way_name(e["way"])
	if e["kind"] == "rondo":
		e["where"] = nm if nm.begins_with("Rondo") else "rondo" + (" na " + nm if nm != "" else "")
	else:
		e["where"] = ("ul. " + nm if nm != "" and not nm.begins_with("D") else nm) if nm != "" else "droga powiatowa"
	demo = e
	for i in e["nodes"]:
		R.astar.set_point_weight_scale(i, 4.0)
	game.hud._route_to = Vector2.INF
	return true


## Prawdziwe przejscie dla pieszych na waznej drodze, a gdy go brak, zwykly odcinek.
func _crossing(near: Vector2, lo: float, hi: float) -> Dictionary:
	var R = world.roads
	var best := {}
	for i in 14:
		var c: Vector2 = near + Vector2.from_angle(game.rng.randf() * TAU) * game.rng.randf_range(lo, hi)
		for p in world._osm_props(Vector2i(floori(c.x / 32.0), floori(c.y / 32.0)))[2]:
			var r: Dictionary = R.nearest(p, 1.2)
			if r.is_empty() or R.kind(r["way"]) > 2 or p.distance_to(near) < lo or p.distance_to(near) > hi or not _free_place(p):
				continue
			if best.is_empty() or R.kind(r["way"]) < R.kind(best["way"]):
				best = r
	if best.is_empty():
		var e: Dictionary = game.roadlife._edge(near, lo, hi, 2, 5.0)
		if e.is_empty() or not _free_place(e["mid"]):
			return {}
		best = {"p": e["mid"], "dir": e["d"], "way": e["way"], "a": e["a"], "b": e["b"]}
	return {"kind": "pasy", "pos": best["p"], "d": best["dir"], "hw": R.width(best["way"]) * 0.5, "way": best["way"], "nodes": [best["a"], best["b"]]}


## Przemarsz prawym pasem wazniejszej drogi.
func _march(near: Vector2, lo: float, hi: float) -> Dictionary:
	var R = world.roads
	for t in 12:
		var r: Dictionary = R.nearest(near + Vector2.from_angle(game.rng.randf() * TAU) * game.rng.randf_range(lo, hi), 16.0)
		if r.is_empty() or R.kind(r["way"]) > 2 or not _free_place(r["p"]) or (r["p"] as Vector2).distance_to(near) < lo:
			continue
		var a: int = r["a"]
		var b: int = r["b"]
		if (R.nodes[b] as Vector2).distance_to(near) > (R.nodes[a] as Vector2).distance_to(near) and not R.one_way(r["way"]):
			var z := a
			a = b
			b = z
		var ids := [a, b]
		var L: float = R.nodes[a].distance_to(R.nodes[b])
		while L < 60.0 and ids.size() < 40:
			var n: Array = R.next_node(ids[ids.size() - 2], ids.back(), game.rng)
			if n.is_empty() or ids.has(n[0]) or R.kind(n[1]) > 3:
				break
			L += R.nodes[ids.back()].distance_to(R.nodes[n[0]])
			ids.append(n[0])
		if L < 22.0:
			continue
		var path := PackedVector2Array()
		for i in ids:
			path.append(R.nodes[i])
		return {"kind": "przemarsz", "pos": path[0], "path": path, "len": L, "hw": R.width(r["way"]) * 0.5, "way": r["way"], "nodes": ids}
	return {}


## Punkt na trasie przemarszu: [pozycja, kierunek].
func _along(s: float) -> Array:
	var P: PackedVector2Array = demo["path"]
	s = maxf(s, 0.0)
	for i in range(1, P.size()):
		var l := P[i].distance_to(P[i - 1])
		if s <= l or i == P.size() - 1:
			var d := (P[i] - P[i - 1]) / maxf(l, 0.001)
			return [P[i - 1] + d * minf(s, l), d]
		s -= l
	return [P[0], Vector2.RIGHT]


## Miejsce i-tej osoby w szyku.
func _slot(i: int) -> Vector2:
	var t: float = demo["t"]
	match demo["kind"]:
		"rondo":
			var r: float = demo["r"]
			var a: float = demo["dir"] * (t * 0.5 / r - (i / 2) * 0.46 / r)
			return demo["c"] + Vector2.from_angle(a) * (r + (0.17 if i % 2 == 0 else -0.17))
		"przemarsz":
			var q := _along(t * 0.52 + 2.6 - (i / 3) * 0.44)
			var d: Vector2 = q[1]
			return q[0] + Vector2(-d.y, d.x) * (demo["hw"] * 0.5 + (i % 3 - 1) * minf(0.27, demo["hw"] * 0.28))
	var d: Vector2 = demo["d"]                                # pasy: kolko po przejsciu, co jakis czas przerwa dla aut
	var s := Vector2(-d.y, d.x)
	var side: float = demo["hw"] + 0.40
	if not blocking():
		var sg := -1.0 if i % 2 == 0 else 1.0
		var q: Vector2 = demo["pos"] + s * sg * (side + (i % 4) / 2 * 0.24) + d * ((i / 4) - 2) * 0.34
		return q if not world.is_solid_at(q) else demo["pos"] + s * sg * (demo["hw"] + 0.14) + d * ((i / 4) - 2) * 0.34
	var u := fposmod(t * 0.55 / (side * 4.0) + float(i) / demo["n"], 1.0) * 2.0
	var lat := lerpf(-side, side, u) if u < 1.0 else lerpf(side, -side, u - 1.0)
	return demo["pos"] + s * lat + d * (0.24 if u < 1.0 else -0.24)


## Czy w tej chwili droga jest zablokowana (na pasach 17 s marszu i 9 s przerwy).
func blocking() -> bool:
	return not demo.is_empty() and (demo["kind"] != "pasy" or fposmod(demo["t"], 26.0) < 17.0)


func _show() -> void:
	var q: Dictionary = demo["q"]
	var n := Node3D.new()
	add_child(n)
	demo["node"] = n
	demo["signs"] = []
	var bg := Color(q["col"])
	var fg := Color("#f4f1e6") if bg.get_luminance() < 0.55 else Color("#15181c")
	for k in 4:                                                # transparent i trzy tabliczki
		var b := Node3D.new()
		n.add_child(b)
		game.roadlife._label(b, q["t"] if k == 0 else q["h"][k - 1], Vector2.ZERO, bg if k % 2 == 0 else Color("#f4f1e6"), fg if k % 2 == 0 else Color("#15181c"))
		b.scale = Vector3.ONE * (0.92 if k == 0 else 0.62)
		demo["signs"].append(b)
	for v in game.vehicles.duplicate():                        # nikt nie startuje w srodku tlumu
		if v != game.pcar and not v.keep and not v.own and v.mode == "traffic" and v.pos.distance_to(demo["pos"]) < (demo["r"] + 1.0 if demo.has("r") else 1.8):
			game.remove_vehicle(v)
	for i in demo["n"]:
		var w = game.crowd.add(_slot(i), game.rng.randi() % 9, "ev:demo", "ext")
		w.n = i
		w.goal = w.pos
	demo["spot"] = {"pos": demo["pos"], "kind": "demo", "fac": "", "label": "Manifestacja: " + q["w"]}
	game.spots.append(demo["spot"])
	game.press.hint("manifa", {"kto": q["w"], "haslo": (q["t"] as String).trim_suffix("!"), "miejsce": demo["where"]}, demo["pos"], 1.6)


func _hide() -> void:
	if demo.is_empty() or demo["node"] == null:
		return
	demo["node"].queue_free()
	demo["node"] = null
	game.spots.erase(demo["spot"])
	game.crowd.remove_own("ev:demo")
	_crowd.clear()


## Koniec: ludzie rozchodza sie pieszo, ruch wraca.
func end_demo(line := "") -> void:
	if demo.is_empty():
		return
	for i in demo["nodes"]:
		if world.roads.astar.has_point(i):
			world.roads.astar.set_point_weight_scale(i, 1.0)
	if demo["node"] != null:
		demo["node"].queue_free()
		demo["node"] = null
		game.spots.erase(demo["spot"])
		for w in game.crowd.people:
			if w.own == "ev:demo":
				var r: Dictionary = world.roads.nearest(w.pos, 8.0)
				w.own = "x"
				w.mode = "idle"
				w.leave = true
				w.t = game.rng.randf_range(0.1, 1.5)
				w.goal = w.pos
				if not r.is_empty():
					var s := Vector2(-r["dir"].y, r["dir"].x) * (1.0 if game.rng.randf() < 0.5 else -1.0)
					w.goal = r["p"] + s * (world.roads.width(r["way"]) * 0.5 + 0.4) + r["dir"] * game.rng.randf_range(-7.0, 7.0)
	if line != "" and game.state == "play" and demo["pos"].distance_to(game.player_pos()) < 90.0:
		game.hud.message(line)
	demo = {}
	_crowd.clear()
	_demo_t = game.rng.randf_range(170.0, 340.0)


func _demo_tick(dt: float) -> void:
	var rng: RandomNumberGenerator = game.rng
	var pp: Vector2 = game.player_pos()
	if demo.is_empty():
		var h: float = game.clock * 24.0
		if game.state != "play" or h < 7.0 or h > 21.0 or game.missions.active() and game.missions.timer >= 0.0:
			return                                             # nie w nocy i nie w trakcie wyscigu z czasem
		_demo_t -= dt
		if _demo_t <= 0.0:
			_demo_t = 15.0
			if start_demo():
				game.hud.message("Utrudnienia w ruchu: %s. Manifestuje grupa „%s”." % [demo["where"], demo["q"]["w"]])
				game.sfx.play("notify")
		return
	demo["ttl"] -= dt
	if demo["kind"] == "pasy" and demo["hold"] > 0.0 and fposmod(demo["t"], 26.0) > 25.5 and _on_crossing():
		demo["hold"] -= dt                                     # ostatnie auto zjezdza z pasow, zanim ludzie wejda
	else:
		demo["t"] += dt
		if fposmod(demo["t"], 26.0) < 1.0:
			demo["hold"] = 7.0
	if demo["kind"] == "przemarsz":
		demo["pos"] = _along(demo["t"] * 0.52)[0]
		if demo["t"] * 0.52 + 2.6 > demo["len"]:
			demo["ttl"] = 0.0
	var d: float = demo["pos"].distance_to(pp)
	if demo["ttl"] <= 0.0 or d > 260.0:
		end_demo("Manifestacja się rozchodzi. Na jezdni zostały trzy tabliczki i termos.")
		return
	if demo["node"] == null and d < REACH:
		_show()
	elif demo["node"] != null and d > REACH + 14.0:
		_hide()
	if demo["node"] == null:
		return
	# --- szyk
	demo["scare"] = maxf(0.0, demo["scare"] - dt)
	_crowd.clear()
	var tot := 0
	var hot := []
	var traffic := []
	for v in game.vehicles:
		if v == game.pcar or v.mode == "chase" or v.thrown > 0.0:
			if v.vel.length() > 1.2:
				hot.append(v)
		elif v.mode == "traffic" and v.pos.distance_squared_to(demo["pos"]) < 600.0:
			v.idle_t = minf(v.idle_t, 4.0)                     # stoja w kolejce, nie znikaja
			if v.pos.distance_squared_to(demo["pos"]) < 60.0:
				traffic.append(v)
	var near_w = null
	var nd := 1e9
	for w in game.crowd.people.duplicate():
		if w.own != "ev:demo":
			continue
		tot += 1
		if w.mode != "ext":                                    # sploszony: wraca, gdy sie uspokoi
			demo["scare"] = maxf(demo["scare"], 0.5)
			if w.mode != "flee":
				w.mode = "ext"
			continue
		var run := false
		for v in hot:
			if v.pos.distance_squared_to(w.pos) < 1.4 and v.vel.dot(w.pos - v.pos) > 0.0:
				run = true
				var a = game.crowd.promote(w)
				a.alarm(v.pos, 0.8)
				break
		if run:
			continue
		var o: Vector2 = _slot(w.n) - w.pos
		var l := o.length()
		var st := minf(l, dt * (0.75 + l * 0.8))
		var free := true
		for v in traffic:
			if v.overlaps(w.pos + o / maxf(l, 0.01) * 0.12, 0.05) and not v.overlaps(w.pos, 0.02):
				free = false                                   # nie wchodzi w stojace auto
			if v.overlaps(w.pos, 0.04):                        # auto skreca tuz obok: krok w bok
				w.pos += v.perp() * signf((w.pos - v.pos).dot(v.perp())) * dt * 2.2
				free = false
		if l > 0.02 and free:
			w.pos += o / l * st
			w.face = o / l
			w.gait = lerpf(w.gait, clampf(st / maxf(dt, 0.001) / 2.0, 0.0, 0.7), minf(1.0, 8.0 * dt))
		else:
			w.gait = lerpf(w.gait, 0.0, minf(1.0, 8.0 * dt))
			w.face = (demo["pos"] - w.pos).normalized() if demo["kind"] == "pasy" else w.face
		w.t -= dt
		if w.t <= 0.0:
			w.t = rng.randf_range(0.8, 3.0)
			w.cheer = 1.0 if rng.randf() < 0.35 else 0.0
		_crowd.append(w)
		var pd: float = w.pos.distance_to(pp)
		if pd < nd:
			nd = pd
			near_w = w
	if tot < 4:
		end_demo("Manifestacja rozbiegła się po bramach. Postulaty pozostają aktualne.")
		return
	for k in demo["signs"].size():                             # transparent nad pierwszym rzedem, tabliczki dalej
		var at := -1
		var want: int = [0, 6, 10, 13][k]
		for j in _crowd.size():
			if _crowd[j].n >= want and (at < 0 or _crowd[j].n < _crowd[at].n):
				at = j
		var b: Node3D = demo["signs"][k]
		b.visible = at >= 0
		if at >= 0:
			var p: Vector2 = _crowd[at].pos
			b.position = b.position.lerp(Vector3(p.x, 0.02 * sin(demo["t"] * 5.0 + k), p.y), 1.0 if b.position == Vector3.ZERO else minf(1.0, 6.0 * dt))
	demo["spot"]["pos"] = near_w.pos if near_w != null and nd < 1.6 else demo["pos"]
	demo["feed"] -= dt
	if demo["feed"] <= 0.0:
		demo["feed"] = 2.0
		if held() < 9 and game.vehicles.size() < 30:
			_approach()
	# --- halas
	_say_t -= dt
	if _say_t <= 0.0 and d < 26.0 and not _crowd.is_empty():
		_say_t = rng.randf_range(1.5, 3.2)
		var r := rng.randf()
		if r < 0.55:
			var c: Array = demo["q"]["c"]
			game.events._say(_crowd[rng.randi() % _crowd.size()].pos, c[rng.randi() % c.size()], Color(demo["q"]["col"]))
			if rng.randf() < 0.4:
				game.sfx.at("clap", demo["pos"], 0.5)
		else:
			for v in game.vehicles:
				if v.mode == "traffic" and v.vel.length() < 0.7 and v.pos.distance_to(demo["pos"]) < 16.0 and rng.randf() < 0.5:
					game.events._say(v.pos, DRIVERS[rng.randi() % DRIVERS.size()], Color("#15181c"))
					game.sfx.at("horn", v.pos, 0.5)
					break


func _on_crossing() -> bool:
	for v in game.vehicles:
		var rel: Vector2 = v.pos - demo["pos"]
		if absf(rel.dot(demo["d"])) < v.length * 0.5 + 0.45 and absf(rel.dot(Vector2(-demo["d"].y, demo["d"].x))) < demo["hw"] and v.mode in ["traffic", "player"]:
			return true
	return false


## Kolejne auto wjezdza w korek, poza kadrem: droga jest wazna, wiec chetnych nie brakuje.
func _approach() -> void:
	var R = world.roads
	for t in 14:
		var p: Vector2 = demo["pos"] + Vector2.from_angle(game.rng.randf() * TAU) * game.rng.randf_range(7.0, 30.0)
		var r: Dictionary = R.nearest(p, 7.0)
		if r.is_empty() or R.kind(r["way"]) > 2 or R.closed.has(R.ekey(r["a"], r["b"])) or r["p"].distance_to(game.cam_pos) < game.view_h * 1.1 + 2.0:
			continue
		var fwd: bool = R.nodes[r["b"]].distance_to(demo["pos"]) < R.nodes[r["a"]].distance_to(demo["pos"])
		if not fwd and R.one_way(r["way"]) or r["p"].distance_to(demo["pos"]) < 5.0:
			continue
		var ok := true
		for v in game.vehicles:
			if v.pos.distance_to(r["p"]) < 2.6:
				ok = false
		if ok:
			var v = game.spawn_vehicle(game.Cars.pick(game.rng, game.clock * 24.0, game.day % 7), r["p"], 0.0, "traffic")
			v.start_traffic(r, fwd)
			return


## Ile aut stoi albo wlecze sie przez manifestacje.
func held() -> int:
	if demo.is_empty() or demo["node"] == null:
		return 0
	return game.vehicles.filter(func(v): return v.mode == "traffic" and v.vel.length() < 0.8 and v.pos.distance_to(demo["pos"]) < 22.0).size()


## Wolna droga przed maska do najblizszego manifestanta (vehicle.gd).
func gate(v) -> float:
	if _crowd.is_empty() or v.pos.distance_squared_to(demo["pos"]) > 500.0:
		return 99.0
	var best := 99.0
	var s: Vector2 = v.perp()
	var side: float = v.width * 0.5 + (0.40 if demo["kind"] == "rondo" else 0.22)      # na rondzie ludzie nadchodza z boku
	for w in _crowd:
		var rel: Vector2 = w.pos - v.pos
		var ahead := rel.dot(v.dir)
		if ahead > 0.0 and ahead < 5.0 and absf(rel.dot(s)) < side:
			best = minf(best, ahead - v.length * 0.5 - 0.30)
	return best


## Przy manifestacji nikt sie nie rozpedza.
func pace(v) -> float:
	if _crowd.is_empty():
		return 99.0
	var d2: float = v.pos.distance_squared_to(demo["pos"])
	if demo["kind"] == "rondo":
		return 0.9 if d2 < pow(demo["r"] + 1.2, 2.0) else 1.8 if d2 < pow(demo["r"] + 6.0, 2.0) else 99.0
	return 1.3 if d2 < 30.0 and blocking() else 2.4 if d2 < 110.0 else 99.0


func demo_dialog() -> void:
	if demo.is_empty():
		return
	var q: Dictionary = demo["q"]
	game.dialog({"title": q["w"], "text": "„%s” Chodzi o %s. W kolejce stoi już aut: %d, a kierowcy znają coraz mniej cenzuralnych słów." % [q["c"][game.rng.randi() % q["c"].size()], CATS[q["s"]], held()], "col": Color(q["col"]), "opts": [
		["Skanduj razem z nimi", func():
			for w in _crowd:
				w.cheer = 1.0
				w.t = 2.5
			game._act_say = [q["c"][0], 2.8]
			game.sfx.play("cheer", 0.6)
			if not demo.get("joined", false):
				demo["joined"] = true
				game.press.hint("manifa_ja", {}, game.player.pos, 1.6)
				game.player.hp = minf(game.hp_max(), game.player.hp + 20.0)
				game.add_float("Bigos z termosu: +20 zdrowia", game.player.pos, Color("#ff9a9a"), 2.4)
				game.add_wstyd(1)],
		["Zapytaj, po co to wszystko", func():
			game.dialog({"title": q["w"], "text": q["y"], "col": Color(q["col"]), "opts": [["Aha", func(): pass]]})],
		["Zafunduj kiełbasę, niech zejdą z drogi: 60 zł", func():
			game.cash -= 60.0
			game.sfx.play("cash")
			game.press.hint("kielbasa", {}, Vector2.INF, 2.0)
			end_demo("Protest zawieszony do ostatniej kiełbasy. Kierowcy trąbią, tym razem z wdzięczności.")
			if game.wstyd > 0:
				game.add_wstyd(-1), game.cash >= 60.0],
		["Nie przeszkadzaj", func(): pass]]})


# ------------------------------------------------------------------ petla
func tick(dt: float) -> void:
	if _reg != world.region:
		_reg = world.region
		demo = {}
		_crowd.clear()
		_find_rings()
	if not on():
		return
	_demo_tick(dt)
	_t -= dt
	if _t <= 0.0:
		_t = 0.5
		_people()
		if game.state == "play":
			_elections()
