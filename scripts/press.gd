extends Node
## Prasowka: parodystyczne notki lokalnych mediow wysuwane z dolu ekranu. Reaguja na to, co wlasnie sie stalo (hint), na progi
## w postepach (MILES) i na zwykly dzien w miescie. Rysuje je press_card.gd. Media, konta i komentatorzy sa zmysleni.
## Stan na koncie (hs): prasa [ostatnie notki], prasa_u {id: ile razy}, prasa_m {licznik: prog}, prasa_tryb 0 zwykly, 1 rzadko, 2 wcale.
##
## Notka: [medium, naglowek, tresc, dopisek]. Dopisek: www i fb komentarz, ig hasztagi, gaz zajawka z tej samej strony.
## Znaczniki: {M} {G} {L} miasto w mianowniku, dopelniaczu i miejscowniku, {postac}, {inic}, {gdzie}, {dlug}, {kasa} i dane zdarzenia;
## {n#sztuka|sztuki|sztuk} liczba z odmiana, [on|ona] rodzaj gracza.

const MEDIA := {
	"www": [["KRAWĘŻNIK 24", "#c8232c"], ["NA RYNKU ONLINE", "#0f5a8a"], ["POWIAT PRAWIE NA ŻYWO", "#2f7a3a"], ["DZIURA W DRODZE .INFO", "#c06a12"]],
	"fb": [["Spotted: {M}", "#8a4aa0"], ["{M}: żale, ogłoszenia, oddam kota", "#c0603f"], ["Kierowcy powiatu ostrzegają", "#c98a1f"], ["Straż Firankowa, blok 7", "#3f7a9a"], ["{M} da się lubić, czasami", "#c8372d"]],
	"ig": [["powiat_bez_filtra", "#e0508a"], ["krawezniki_i_kawa", "#c98a2f"], ["szara.strefa.vibes", "#7a5ac8"], ["miedza_aesthetic", "#5a9a4a"]],
	"gaz": [["ECHO KAŁUŻY", "#15181c"], ["GŁOS MIEDZY", "#7a1f1a"], ["GONIEC POWIATOWY", "#1d3a5a"]],
}
const BY := ["fot. czytelnik, drżała mu ręka", "fot. monitoring z lodówki", "fot. sąsiadka zza firanki", "fot. dron wujka", "fot. przypadkowy grzybiarz", "fot. redakcja, z autobusu"]
const NICKS := ["Znafca_82", "Halinka z trzeciego", "Bogdan bez Audi", "Grażyna P.", "obserwator_mazowsze", "Wujek Dobra Rada", "zdegustowana_mama", "Prawdziwy Mieszkaniec", "Stasiek spod siódemki", "Anonimowy, ale z imienia Tadeusz"]

const STORIES := {
	# ------------------------------------------------ gracz w akcji
	"kradziez": [
		["www", "{auto}: był, nie ma", "Właściciel wyszedł po bułki. Bułki są, auta brak. Policja prosi, by pod żadnym pozorem nie kupować bułek.", "U nas w bloku to już drugie. Pierwsze też było moje."],
		["fb", "UWAGA! Zginęło auto: {auto}!", "Stało pod domem, teraz stoi gdzie indziej. Znalazcę proszę o zatankowanie.", "A zamknięte było? Było, tylko kluczyki w środku, żeby nie zgubić."],
		["gaz", "KTOŚ POŻYCZYŁ I NIE ZAPYTAŁ", "To już {n#auto|auta|aut} w tym sezonie. Komenda odnotowuje „wzmożony ruch pojazdów w kierunku nieznanym”.", "Rower stał pod sklepem trzy dni. Nikt nie chciał. Reportaż"],
		["ig", "nowy właściciel, ta sama rysa na zderzaku", "{auto} zmienia ręce szybciej niż pogoda.", "#{m} #niemoje #alejade #pozyczonenawieczne"]],
	"fura": [
		["www", "Biznesmen bez auta, auto bez biznesmena", "Auto ({auto}) zniknęło spod kolumn. „To było na firmę, firma na szwagra, a szwagier na Malediwach” tłumaczy poszkodowany.", "Pierwszy raz komuś w tej rodzinie coś zabrano, a nie na odwrót."],
		["fb", "Skradziono furę za trzy pensje. Dziesięcioosobowej załogi.", "Właściciel nie zgłasza, bo musiałby napisać, skąd miał.", "Dam na mszę w intencji złodzieja."]],
	"wybuch": [
		["www", "Huk w {L}. „Myślałam, że to znowu festyn”", "Mieszkańcy wyszli na balkony, zobaczyli płonące auto i wrócili po krzesełka.", "U mnie szyba pękła. Dwa lata temu, ale może uznają."],
		["gaz", "SPŁONĄŁ, ALE Z KLASĄ", "Wrak dopalał się czterdzieści minut. W tym czasie przeszły obok niego trzy wycieczki i jeden radny.", "Kiełbasa na ognisko: czy z auta też smakuje?"],
		["fb", "Komu tak wali?! Pies pod wanną, teściowa też!", "Miejsce: {gdzie}. Straż dojechała w cztery minuty, trzy szukała kluczy do remizy.", "Proszę o ciszę. Nocną, dzienną, jakąkolwiek."],
		["ig", "golden hour, ale to był bak", "zero filtrów, sto procent benzyny", "#{m} #ciepło #jaksylwester #ktotoposprzata"]],
	"nokaut": [
		["www", "Przechodzień położył się na chodniku. Nie z własnej woli", "Świadkowie opisują sprawcę: „{postac}, ale [taki|taka] z charakterem”. Rysopis pasuje do połowy powiatu.", "Za moich czasów najpierw się mówiło dzień dobry."],
		["fb", "Kto bije ludzi, ten nie dostanie ciasta na dożynkach!", "Poszkodowany leży, narzeka i pyta, czy ktoś widział jego kapcia.", "Kapeć jest u mnie. Znaleźne: dwie dychy."],
		["gaz", "LEŻĄCY POLICJANT? NIE, ZWYKŁY OBYWATEL", "Kierowcy zwalniali przed poszkodowanym zgodnie z przepisami. Zarząd dróg rozważa rozwiązanie na stałe.", "Chodniki: coraz wygodniejsze, pisze czytelniczka"]],
	"nokaut_sluzby": [
		["www", "Funkcjonariusz na ziemi, notes w kałuży", "Służby zapowiadają zdecydowaną reakcję, gdy tylko wyschnie notes.", "Mandat za leżenie w miejscu niedozwolonym będzie?"],
		["gaz", "WŁADZA UPADŁA. DOSŁOWNIE", "Sprawca oddalił się pieszo. Rzecznik: „Pościg trwa, ale mamy też inne sprawy, na przykład obiad”.", "Ile kosztuje gwizdek? Przetarg unieważniono"]],
	"nokaut_frakcja": [
		["www", "{frakcja}: „Potknął się, mamy czternastu świadków”", "Organizacja dementuje porażkę i ogłasza trzydniowe zebranie w sprawie zemsty. Będzie ciasto.", "Najgorzej, że teraz będą się mścić na rondzie."],
		["fb", "Ktoś obił chłopaków! Szukają winnych po całym osiedlu!", "Czyi chłopcy: {frakcja}. Podobno sprawca był jeden. Podobno ja nic nie pisałem.", "Usuń ten post, Mirek."]],
	"nokaut_znany": [
		["www", "{kto} na deskach. Mieszkańcy „głęboko wstrząśnięci”, rozdają cukierki", "Pod sklepem ustawiła się kolejka, żeby nic nie widzieć.", "Przemocy mówię nie. Ale brawo."],
		["fb", "Kto to zrobił? Pytam, bo chcę postawić pomnik.", "{kto} leży. Pierwszy raz w tym miejscu jest cicho.", "Mały pomnik. Żeby na kwiaty starczyło."]],
	"sor": [
		["www", "Pacjent z SOR-u: „[Potknąłem|Potknęłam] się o Polskę B”", "Na oddział [trafił|trafiła] {postac}. Diagnoza: ogólne poturbowanie i brak przelewu.", "Szacun, że [go|ją] w ogóle przyjęli. Ja czekam od Wielkanocy."],
		["gaz", "SOR MA NOWEGO ULUBIEŃCA", "Personel poznaje [go|ją] po butach. „Mamy dla [niego|niej] osobny kubek” mówi pielęgniarka.", "Rosół szpitalny: test smaku i odwagi"],
		["ig", "kroplówka z widokiem na parking", "rekonwalescencja level: umiem już usiąść", "#sor #{m} #selfcare #czyktosma50groszy"]],
	"dolek": [
		["www", "Zatrzymano osobę, która „tylko szła”", "{postac} [spędził|spędziła] noc na koszt podatnika. Śniadanie [ocenił|oceniła] na trzy z plusem.", "Mnie by nikt za darmo nie przenocował."],
		["gaz", "NOC W DOŁKU, RANO W MIASTO", "Rzecznik komendy: „Wypuściliśmy, bo głośno chrapie”. Sprawa w toku, tok w sprawie.", "Areszt po remoncie: jest gniazdko!"]],
	"poscig": [
		["www", "NA ŻYWO: pościg w {L}. Koguty, piski, jeden rowerzysta", "Służby proszą, by nie machać uciekającemu. Połowa osiedla macha.", "Obstawiam, że [go|jej] nie złapią. Kurs 1,2."],
		["fb", "Ludzie, co się dzieje?! Trzy radiowozy pod oknem!", "Miejsce: {gdzie}. Zupa się wylała, kot na firance. Kto to sprząta?", "Ja nagrywam, ale trzymam telefon odwrotnie."],
		["ig", "niebieskie światła, zero planów na wieczór", "poziom dymu: {dym}/5, poziom emocji: dożynki", "#pościg #{m} #szybcyiwstydliwi"]],
	"ucieczka": [
		["www", "Służby: „Mieliśmy [go|ją]. Prawie. Jak zawsze”", "[Poszukiwany rozpłynął|Poszukiwana rozpłynęła] się w okolicy: {gdzie}. Zabezpieczono jeden but i dużo kurzu.", "Szukajcie u teściowej. Każdy w końcu tam ląduje."],
		["gaz", "ZNIKNĄŁ JAK DOTACJA", "Obława zakończona sukcesem: odnaleziono dwa zaginione rowery i komendanta z sąsiedniej gminy.", "Krzaki przy rzece: czy są przepełnione?"],
		["fb", "[Uciekł! Ten od radiowozów! Leciał|Uciekła! Ta od radiowozów! Leciała] przez moje pomidory!", "Pomidory nie żyją. [On|Ona] podobno tak.", "Należało [mu|jej] się przejście. Pomidorom nie."]],
	"mandat": [
		["www", "{v} km/h przy ograniczeniu do {lim}. „[Spieszyłem|Spieszyłam] się do ograniczenia”", "Fotoradar poprosił o urlop. Zdjęcie wyszło ładne, tylko auto rozmazane.", "Ja tam jeżdżę przepisowo, bo nie mam paliwa."],
		["ig", "nowe zdjęcie profilowe, autor: fotoradar", "{v} km/h i dobre światło z lewej", "#{m} #bezfiltra #zamandat #uśmiechdladrogówki"],
		["gaz", "REKORD NA ODCINKU: {v} KM/H", "Gmina rozważa dyplom i mandat w jednej kopercie, bo znaczki podrożały.", "Fotoradar przy przedszkolu robi grupowe na zakończenie roku"]],
	"radar": [
		["www", "Fotoradar nie żyje. Kierowcy składają znicze i podziękowania", "Urządzenie miało przed sobą całe życie i całą drogę krajową.", "Zrzucam się na wieniec w kształcie dziesięciu punktów."],
		["fb", "Kto rozwalił radar?! Bo chcę pogratulować!", "Kondolencje przyjmuje wydział komunikacji, pokój 7, przerwa od 9 do 15.", "Dobry był. Raz mi zrobił ładny profil."]],
	"zlecenie": [
		["www", "„{tytul}”: sprawa zamknięta, pytania otwarte", "Zamawiał: {frakcja}. Z kasy wyszło {kwota} zł, faktury nie widziano.", "Czyli jednak ktoś w tym mieście kończy to, co zaczął."],
		["gaz", "„{tytul}” WYKONANO W TERMINIE", "To pierwsza inwestycja w powiecie zakończona przed czasem. Urząd sprawdza, gdzie popełniono błąd.", "Obwodnica: zostało już tylko dwadzieścia lat"],
		["fb", "Podobno ktoś tu ma nowego człowieka od wszystkiego.", "Zatrudnia: {frakcja}. Tani, szybki i nie zadaje pytań. Czy robi też łazienki?", "Mnie by się przydał do szwagra."]],
	"porazka": [
		["www", "„{tytul}”: miało być pięknie, wyszło jak zwykle", "Wykonawca zapewnia, że „jutro na pewno”. Gmina oferuje mu etat.", "Skąd ja to znam. A, z remontu."],
		["gaz", "FACHOWIEC ZAWIÓDŁ", "Zleceniodawca rozgoryczony: „Zapłaciliśmy słowem honoru i też przepadło”.", "Poradnik: jak odróżnić plan od marzenia"]],
	"urzad": [
		["gaz", "CUD W URZĘDZIE! SPRAWA ZAŁATWIONA", "{postac} [wyszedł|wyszła] z okienka z pieczątką. Urzędniczki płakały, kolejka klaskała, paprotka zakwitła.", "Pielgrzymki do okienka nr 1: rozkład"],
		["www", "„{tytul}” z pozytywną decyzją. Jak to możliwe?", "Trwa kontrola. Podejrzewa się, że ktoś przeczytał wniosek.", "Ja składałem w 2009. Dam znać."]],
	"wystep": [
		["www", "Gość z {G} narobił wstydu i odjechał PKS-em", "„{tytul}”: tak miejscowi nazwali to, czego wolą nie nazywać.", "To nie był nasz. Nasi robią gorzej, ale u siebie."],
		["fb", "Do osoby, która TO zrobiła: ludzie pamiętają.", "Dworzec też pamięta. I jedna kanapa.", "Podobno [przyjechał|przyjechała] z {G}. To wiele wyjaśnia."]],
	"finał": [
		["gaz", "TECZKA ZAMKNIĘTA. POWIAT PATRZY I NIE WIERZY", "{postac} bez długu. Naczelnik Odsetka przeszedł na emeryturę i zaczął lepić garnki.", "Co dalej? Podobno nic, i to jest piękne"]],
	"splata": [
		["www", "Ktoś w {L} spłaca długi. Eksperci: „To się nie dzieje”", "Do kasy wpłynęło {kwota} zł. Kasjerka obejrzała banknoty pod światło, a potem klienta.", "Mój szwagier też spłaca. Od osiemdziesiątego dziewiątego."],
		["gaz", "WPŁATA! PRAWDZIWA!", "Windykacja Totalna w szoku. Jeden z pracowników poprosił o chusteczkę, drugi o urlop.", "Skarpeta czy lokata? Radzi babcia redaktora"]],
	"bezdlugu": [
		["www", "SENSACJA: mieszkaniec {G} nie jest nikomu nic winien", "Zjawisko bada komisja z Warszawy. Na razie potwierdzono: naprawdę zero.", "To teraz pożyczy mi do piętnastego?"],
		["gaz", "ZERO! OKRĄGŁE, PIĘKNE ZERO", "Windykacja Totalna zapowiada zwolnienia grupowe i zbiorowy smutek.", "Kredyt wzięty z nudów: historia prawdziwa"]],
	"bron": [
		["www", "{bron} w rękach mieszkańca. „Na działkę”, zapewnia", "Sklep u Wujka Stacha nie komentuje, tylko liczy.", "Ja też mam na działkę. Działki nie mam."],
		["ig", "unboxing: {bron}", "sprzedawca pytał, do czego. też [chciałbym|chciałabym] wiedzieć", "#wujekstacho #{m} #nadziałkę #nowybyt"]],
	"strzaly": [
		["fb", "Znowu coś huka! Rakieta? Słoik? Sąsiad?!", "Miejsce: {gdzie}. W robocie był podobno sprzęt: {bron}. Dzieci mają lepszą lekcję fizyki niż w szkole.", "Zgłaszałam na straż. Straż też się chowa."],
		["www", "Mieszkańcy: „To nie strzały, to atmosfera”", "W okolicy odnotowano {n#wystrzał|wystrzały|wystrzałów} łącznie. Bociany negocjują przeprowadzkę.", "Bocian u nas chodzi już w kamizelce."]],
	"promile": [
		["www", "{pm} promila za kierownicą. Alkomat poprosił o ogórka", "Kierowca twierdzi, że to po syropie. Syrop był w skrzynce, dwadzieścia sztuk.", "I to właśnie przez takich nie ma wolnych taksówek."],
		["gaz", "ALKOMAT W SZPITALU PO JEDNYM DMUCHNIĘCIU", "Aspirant Krawężnik: „W służbie jestem dwanaście lat, a szczypały mnie oczy”.", "Piłeś? Idź pieszo. Mapa ławek w środku numeru"]],
	"koperta": [
		["www", "Koperta zmieniła właściciela. Nikt nie widział, wszyscy liczyli", "Funkcjonariusz utrzymuje, że to kartka świąteczna. Święta wypadły akurat wtedy.", "U nas to się nazywa opłata klimatyczna."],
		["fb", "Podobno dziś mandaty znowu można płacić uśmiechem i kopertą.", "Pytam dla kolegi. Kolega stoi na poboczu.", "Usuń to, Mirek. Mówiłam ci."]],
	"koperta_zla": [
		["www", "[Chciał wręczyć kopertę. Trafił|Chciała wręczyć kopertę. Trafiła] na uczciwego", "Jedyny taki funkcjonariusz w powiecie dostał kwiaty, dyplom i przeniesienie.", "Trzeba mieć pecha, żeby trafić na niego."],
		["gaz", "UCZCIWY POLICJANT! ZNALEŹLIŚMY GO", "Wywiad na stronie czwartej. Koledzy nie chcieli się wypowiadać.", "Koperty podrożały o osiem procent"]],
	"sklep": [
		["www", "Bramka zapiszczała, ochroniarz odłożył krzyżówkę", "Łupem mógł paść ser. Ser jest bezpieczny i czuje się dobrze.", "Za taki ser to ja bym też ryzykował."],
		["fb", "Kto wynosi ser z dyskontu, niech chociaż weźmie dobry!", "Kierownik podwiesił zdjęcie z monitoringu obok promocji na śledzie.", "Śledzie ładniejsze."]],
	"sprzedaz": [
		["www", "Okazja: {auto}, stan „jak widać”", "Poprzedni właściciel dostał {kwota} zł, dowód w naprawie, naprawa w dowodzie.", "Też tam sprzedałem. Następnego dnia było droższe i młodsze."],
		["fb", "SPRZEDAM AUTO: {auto}. Niebite, tylko obite.", "Pierwszy właściciel nieznany, drugi też woli nie. Możliwa zamiana na kury.", "Ile kur? Pytam poważnie."]],
	"lakier": [
		["www", "Świeży lakier, stary numer", "Auto ({auto}) wyjechało z warsztatu w nowym kolorze. Służby szukają już tylko poprzedniego.", "Mój garaż w trzech kolorach, bo mieli końcówki."]],
	"gol": [
		["www", "GOOOL z trybun! Piłkarze nie wiedzą, kto to, ale chcą [go|ją] zatrzymać", "{klub}: w składzie [pojawił|pojawiła] się {postac}. Klub szuka stroju w tym rozmiarze.", "Pierwszy celny strzał na tym stadionie od lat."],
		["gaz", "KIBIC STRZELIŁ, TRENER PŁAKAŁ", "Zarząd zaproponował kontrakt: obiad, woda i miejsce w busie obok bramkarza.", "Boisko nadaje się też na ziemniaki, twierdzi agronom"]],
	"mowa": [
		["gaz", "NIEZNANY MÓWCA PORWAŁ TŁUM", "Na wiecu [przemówił|przemówiła] {postac}. Sondaż: 14 procent, choć nikt nie wie, do czego.", "Mównica do wynajęcia, stan dobry, trochę opluta"],
		["fb", "Ktoś na wiecu powiedział coś z sensem. Sprawdzamy, jak do tego doszło.", "Organizatorzy przepraszają i zapewniają, że to się nie powtórzy.", "W końcu ktoś o dziurach!"]],
	"okradziony": [
		["www", "Okradziono złodzieja? {kto} znów w akcji", "{postac} [stracił|straciła] {kwota} zł i wiarę w ludzi. Wiarę już odzyskano.", "Karma ma lepkie ręce."],
		["fb", "{kto} grasuje! Trzymajcie portfele, a najlepiej w ogóle ich nie miejcie!", "Mnie zginęła siatka z ziemniakami. Wróciła, bo ciężka.", "Złoty człowiek, tylko ręce ma szybsze od głowy."]],
	"podpis": [
		["www", "[Podpisał|Podpisała] poparcie. Teraz czeka na obietnicę", "{kto} dziękuje i obiecuje, że nie zapomni. Czego, na razie nie sprecyzowano.", "Ja czekam na chodnik od 1998. Chodnik czeka na mnie."],
		["gaz", "ZACHWYCENI WYBORCY: JEST ICH KILKORO", "Sztab ({kto}) ogłasza przełom. Przełom mieszka przy Rynku i lubi darmową kiełbasę.", "Długopisy wyborcze: ranking tych, które nie piszą"]],
	"podpisy": [
		["www", "Jeden obywatel, {n#kandydat|kandydatów|kandydatów}. Każdy dostał podpis", "Politolog z {G}: „To nowy typ wyborcy. Popiera kiełbasę ponad podziałami”.", "Głosuj na wszystkich, ktoś w końcu wygra."]],
	"wybory": [
		["gaz", "{kto} WYGRYWA. OBIETNICE JADĄ NA URLOP", "Frekwencja dopisała, pogoda też, tylko program gdzieś się zapodział.", "Plakaty wyborcze: dziesięć sposobów na karmnik"],
		["www", "Po wyborach: {kto} u władzy, dziury na swoim miejscu", "Pierwsza decyzja nowej władzy: komisja do spraw tego, co obiecano. Obrady tajne, ciastka jawne.", "Do zobaczenia za dwa tygodnie, jak zawsze."]],
	"manifa": [
		["www", "„{haslo}”: protest na jezdni", "Miejsce: {miejsce}. Grupa: {kto}. Kierowcy wymyślają nowe słowa.", "Popieram postulaty, ale mrożonki nie popierają."],
		["fb", "STOIMY! Dziecko zdążyło już urosnąć!", "Miejsce: {miejsce}. Protestują: {kto}. Ktoś ma termos?", "Mam. Pięć zł kubek, bez cukru cztery."],
		["ig", "korek, ale jaki klimat", "„{haslo}” i trąbienie w tonacji c-moll", "#{m} #protest #stoimy #silnikzgaszonyduchnie"]],
	"manifa_ja": [
		["gaz", "NOWA TWARZ RUCHU: NIE WIE, O CO CHODZI, KRZYCZY NAJGŁOŚNIEJ", "Do protestu [dołączył|dołączyła] {postac}. Bigos smakował, postulaty [zrozumiał|zrozumiała] częściowo.", "Transparent zrób to sam: wycinanka"]],
	"kielbasa": [
		["www", "Protest zakończony kiełbasą. Mediator prosił o anonimowość", "Sześćdziesiąt złotych i musztarda dokonały tego, czego rząd nie umiał przez rok.", "Dać [mu|jej] Nobla. Albo grilla."]],
	"wstyd": [
		["www", "Ranking wstydu: {postac} z tytułem „{opinia}”", "Kapituła chwali systematyczność. Rodzina prosi o zmianę nazwiska.", "Ja tam [go|ją] lubię. Z daleka."],
		["fb", "Czy to ta sama osoba, co wtedy? Pytam, bo dzieci patrzą.", "Opinia w regionie: {opinia}. Opinia mojej mamy: nie nadaje się do druku.", "Mama miała rację z Januszem, ma i teraz."]],
	"punkty": [
		["www", "24 punkty karne: komplet! Prawo jazdy wraca do urzędu", "Kierowca zebrał całą kolekcję. Nagrody rzeczowej nie przewidziano.", "Ja mam 23 i jeżdżę tylko do tyłu."]],
	"przyjazd": [
		["www", "Z autobusu [wysiadł|wysiadła] {postac}. {M} zamyka okna", "Kierowca PKS-u odmówił komentarza, ale odjechał szybciej niż zwykle.", "Chowajcie rowery."],
		["fb", "Uwaga, {M}! Mamy gościa. Widziano przy dworcu.", "Rozgląda się za kłopotami albo toaletą.", "Toaleta nieczynna. Zostają kłopoty."]],
	"murek": [
		["gaz", "TAJEMNICZE ŚLADY NA MURKACH: JUŻ {n}", "Archeolodzy wykluczyli pradzieje. Nos wykluczył resztę.", "Murki powiatu: album pamiątkowy, dopłata za zapach"],
		["fb", "KTO TO ROBI?! Mój murek był czysty od siedemdziesiątego czwartego!", "Wystawiam wiadro, kamerę i babcię.", "Babcia gorsza od kamery. Współczuję [mu|jej]."]],
	"dostawa": [
		["www", "Pizza dojechała ciepła. Klient dzwoni po księdza", "Kurier na hulajnodze pobił czas karetki. Karetka gratuluje.", "Ode mnie pięć gwiazdek i zdjęcie sera."]],
	# ------------------------------------------------ progi w postepach
	"ko": [
		["gaz", "BILANS SEZONU: {n#NOKAUT|NOKAUTY|NOKAUTÓW}", "Szpital dostawia łóżka, producent plastrów otwiera w {L} filię.", "Chodnik jako miejsce odpoczynku: felieton"],
		["www", "Już {n#osoba|osoby|osób} po spotkaniu z tą samą pięścią", "Powstała grupa wsparcia. Spotkania w czwartki, siadają ostrożnie.", "Ja jestem numer siedem! Dostałem przypinkę."]],
	"stolen": [
		["gaz", "{n#AUTO|AUTA|AUT} I ANI JEDNEGO BILETU", "Komis Mariana P. proponuje współpracę. Autobus PKS czuje się pominięty.", "Alarm samochodowy: kto jeszcze zwraca uwagę?"],
		["www", "Statystyka: co drugie auto w {L} jechało z tą samą osobą", "Ubezpieczyciel zmienił nazwę powiatu na „obszar przygód”.", "Moje dwa razy. Za drugim oddał umyte."]],
	"boom": [
		["www", "To już {n#wybuch|wybuchy|wybuchów}. Straż pożarna prosi o grafik", "„Gdybyśmy wiedzieli wcześniej, wzięlibyśmy kiełbasę” mówi naczelnik.", "Budzik już niepotrzebny."]],
	"missions": [
		["gaz", "{n#ZLECENIE|ZLECENIA|ZLECEŃ} BEZ ZUS-U", "Urząd pracy stawia tę osobę za wzór i prosi, by nikt nie pytał, w czym.", "Kariera w szarej strefie: test, czy się nadajesz"],
		["www", "Pracownik miesiąca. Pracodawca woli się nie ujawniać", "Na koncie {n#wykonane zlecenie|wykonane zlecenia|wykonanych zleceń}. W CV wpisano „różne”.", "U nas w firmie tyle nie zrobił cały dział."]],
	"bogaty": [
		["www", "{kasa} zł w kieszeni. Kieszeń prosi o wzmocnienie", "Skąd pieniądze? „Z oszczędności na pytaniach” brzmi odpowiedź.", "Dzień dobry, jestem dalekim kuzynem."],
		["ig", "nowy portfel, bo stary się nie domykał", "{kasa} zł i nadal kupuję [sam|sama] bułki", "#{m} #sukces #nieodpowiadam #napytania"]],
	"dlug": [
		["gaz", "DŁUG ROŚNIE LEPIEJ NIŻ ZBOŻE", "Już {dlug} zł. Agronom z Windykacji Totalnej mówi o rekordowych plonach.", "Czy odsetki można kisić?"],
		["www", "Dług mieszkańca przekroczył budżet na sołecki plac zabaw", "{dlug} zł i rośnie. Plac zabaw nie rośnie, bo go nie ma.", "Zamiast huśtawki byłby chociaż ładny widok."]],
	# ------------------------------------------------ zwykly dzien
	"spokoj": [
		["www", "Od kwadransa nic się nie stało. Mieszkańcy zaniepokojeni", "Redakcja przeprasza za brak złych wiadomości. Pracujemy nad tym.", "Cisza przed dożynkami."],
		["fb", "Czy ktoś coś słyszał? Bo ja nic. I to mnie martwi.", "Trzecia godzina przy oknie, a tu tylko kot i listonosz.", "Listonosz chodzi podejrzanie. Szybko."]],
	"biedny": [
		["www", "{kasa} zł na koncie. Ekspert: „To też jest jakiś kapitał”", "Bank proponuje lokatę na pół procent i ciepłe słowo.", "Za tyle to ja oddycham. Płytko."],
		["ig", "minimalizm finansowy", "w portfelu {kasa} zł i paragon z nadzieją", "#{m} #oszczędzam #niezwyboru #slowlife"]],
	"deszcz": [
		["www", "Pada. Kałuża przy Rynku odzyskała prawa miejskie", "Komitet Obrony Kałuży świętuje, przechodnie nie mają kaloszy.", "Moja kałuża głębsza. Zapraszam z wędką."],
		["fb", "Pranie wisi czy zdjęte?! Sprawdźcie pranie!", "Leje od godziny, a w bloku naprzeciwko wisi czyjaś pościel w żubry.", "To nasza. Niech się wypłucze."],
		["ig", "deszcz w {L} ma swój klimat. i pleśń.", "wilgotność sto procent, motywacja nie", "#{m} #deszcz #nastrój #przecieka"]],
	"poniedzialek": [
		["www", "Mieszkańcy {G} odkryli, że znowu jest poniedziałek", "Trzecia osoba w kolejce po kawę płakała otwarcie. Dwie pierwsze ukradkiem.", "Przeżyłem ich w życiu ze dwa tysiące. Nie polecam żadnego."]],
	"niedziela": [
		["www", "Niedziela niehandlowa. Powiat walczy o ostatnią bułkę", "Pod otwartą Ropuchą kolejka sięga do piątku.", "Zamienię masło na chleb. Poważnie."],
		["fb", "Komu brakuje śmietany do mizerii? Wymienię na jajka.", "Rosół już się gotuje, a sklep zamknięty. Klasyka.", "Mam śmietanę, ale słoik proszę oddać. ODDAĆ."]],
	"noc": [
		["fb", "Środek nocy i ktoś jeździ w kółko! Śpijcie, ludzie!", "Ja nie śpię, bo pilnuję, kto nie śpi.", "To ja. Szukam miejsca parkingowego od 21."],
		["ig", "noc w {L}: trzy latarnie i jeden kebab w sercu", "miasto, które śpi, bo rano na szóstą", "#{m} #nocą #latarniawniebieskim #cisza"]],
	"szczyt": [
		["www", "Godziny szczytu: {M} stoi, jak na metropolię przystało", "Dwanaście aut i traktor. Eksperci mówią o paraliżu, traktorzysta o obiedzie.", "Rowerem szybciej. Ukradli mi, ale byłoby szybciej."]],
	"roboty": [
		["www", "Remont przedłużono o „jeszcze trochę”", "Miejsce: {gdzie}. Koparka jest, dziura jest, brakuje tylko powodu.", "Tę samą rurę kopali za mojego dziadka."],
		["gaz", "DZIURA MA JUŻ SWOICH FANÓW", "W wykopie zamieszkały trzy kaczki. Wykonawca uznał to za odbiór techniczny.", "Łopata oparta o człowieka: historia jednej fotografii"]],
	"festyn": [
		["www", "Festyn trwa! Zespół z Piechanowa podobno już jedzie. Od wczoraj", "Wata cukrowa: do wyczerpania zapasów. Cierpliwość: już wyczerpana.", "Dziecko zgubione, znalezione, oddać nie chcą."]],
	"mecz": [
		["gaz", "{klub} WALCZY O WSZYSTKO, CZYLI O HONOR", "Trener: „Taktyka jest prosta. Piłka też okrągła”. Bramkarz prosi o okulary.", "Sędzia kalosz? Rozmowa z producentem kaloszy"]],
	"jarmark": [
		["fb", "Jarmark! Skarpety pięć par za dychę! Ogórki! Kłótnie!", "Byłam o siódmej, wróciłam z kurą. Nie planowałam kury.", "Kury się nie planuje. Kura się zdarza."]],
	"wiec": [
		["www", "Wiec na Rynku. Mównica stabilna, program mniej", "Oklaski przyniesiono z domu. Na pytania odpowie następna kadencja.", "Kiełbasa była? Bo to jedyny punkt programu, w który wierzę."]],
	"ogolne": [
		["www", "Gołąb z Rynku odmówił ustąpienia miejsca staroście", "Negocjacje trwały kwadrans. Starosta usiadł na innej ławce, gołąb też.", "Gołąb był tam pierwszy. Zameldowany."],
		["gaz", "NAJDŁUŻSZY OGÓREK POWIATU: TRWA LICZENIE OD KTÓREGO KOŃCA", "Komisja obraduje drugi dzień. Ogórek powoli przestaje być argumentem.", "Mizeria wolności: przepis czytelniczki"],
		["fb", "Znaleziono klucze! Trzy, breloczek z karpiem. Do odebrania u mnie.", "Mieszkam tam, gdzie zawsze. Kto wie, ten wie.", "To moje, ale do karpia się nie przyznaję."],
		["ig", "kawa z automatu, zachód nad blokiem numer trzy", "małe miasto, duże kieszenie, puste", "#{m} #slow #blokowisko #kawazchemią"],
		["www", "Policzono dziury w drogach. Wyszło więcej drogi niż dziur, ale o włos", "Raport ma czterdzieści stron, z czego jedna wpadła.", "Na mojej ulicy dziura ma już numer domu."],
		["fb", "Oddam szafę. Stan: szafa. Odbiór własny, trzecie piętro bez windy.", "Drzwi są, jedne. Półki się dogadają.", "Biorę. Tylko niech ją pan zniesie, wniesie i skręci."],
		["gaz", "KRASNALE WRÓCIŁY DO OGRÓDKÓW. NA SWOICH WARUNKACH", "Wśród postulatów: daszek, urlop i zakaz łowienia na sucho.", "Horoskop: Wodnik niech uważa na kałuże"],
		["www", "PKS spóźniony tylko o godzinę. Pasażerowie nieprzygotowani", "„Zawsze zdążałam zrobić zakupy” skarży się pani z pętli.", "Raz przyjechał punktualnie. Nikt nie wsiadł, bo to było podejrzane."],
		["fb", "Czyj pies szczeka na Polnej? Bo mój mu odpowiada i nie śpimy.", "Rozmawiają tak od trzech dni. Mój chyba przegrywa.", "To o rondo. Mój też jest przeciw."],
		["www", "Winda w bloku numer cztery ruszyła. Mieszkańcy wolą schody, bo się przyzwyczaili", "Uroczyste otwarcie trwało dwie godziny, z czego półtorej między piętrami.", "Pozdrawiam z windy. Halo?"],
		["gaz", "PROGNOZA: BĘDZIE POGODA", "Lokalny meteorolog, pan Edward, twierdzi, że kolano go nigdy nie zawiodło.", "Kolano pana Edwarda: archiwum dziesięciolecia"],
		["fb", "Kto zostawił wózek z dyskontu na trzecim piętrze?", "Pytam, bo w środku siedzi moje dziecko i nie chce wyjść.", "To nie wózek, to komunikacja miejska."],
		["www", "Otwarto ławkę. Były przemówienia, wstęga i drzazga", "Ławkę projektowano sześć lat. Siedzieć można od poniedziałku, w godzinach urzędowania.", "Siedziałem. Dwa na dziesięć, plecy bolą."],
		["fb", "Uwaga, po osiedlu chodzi pan i pyta, czy ktoś chce światłowód!", "Trzecia wizyta. Babcia zrobiła mu już kanapki.", "Miły chłopak. Zapisałam się dwa razy."],
		["gaz", "KARP Z ZALEWU ODMÓWIŁ WSPÓŁPRACY", "Zawody wędkarskie wygrał ten, kto miał najlepszą opowieść. Ryb nie stwierdzono.", "Taaaka ryba: poradnik trzymania rąk"],
		["ig", "blok, trzepak, legenda", "tu się wychowali najlepsi. i Seba.", "#{m} #trzepak #osiedle #dzieciństwo"],
		["ig", "miedza o świcie", "sąsiad po lewej, sąsiad po prawej, sąd pośrodku", "#miedza #powiat #granice #sprawawtoku"]],
}
## kind -> rysunek, gdy nie ma zdjecia z miejsca zdarzenia
const PIC := {"kradziez": "auto", "fura": "auto", "sprzedaz": "auto", "lakier": "auto", "stolen": "auto", "wybuch": "ogien", "boom": "ogien", "mandat": "radar", "radar": "radar", "punkty": "radar",
	"splata": "kasa", "bezdlugu": "kasa", "koperta": "kasa", "koperta_zla": "kasa", "dlug": "wykres", "manifa": "tlum", "kielbasa": "tlum", "wybory": "tlum", "podpis": "tlum", "wiec": "tlum", "festyn": "tlum",
	"jarmark": "tlum", "szczyt": "auto", "roboty": "roboty", "deszcz": "deszcz", "noc": "noc", "ogolne": "golab", "spokoj": "golab", "poniedzialek": "kubek", "niedziela": "kubek", "mecz": "pilka", "gol": "pilka",
	"urzad": "stempel", "strzaly": "ogien", "okradziony": "nieznany", "nokaut_znany": "nieznany", "nokaut_frakcja": "nieznany"}
const MILES := {"ko": [10, 25, 50, 100, 200, 400], "stolen": [5, 15, 30, 60, 120], "boom": [3, 10, 25, 60], "missions": [5, 12, 25, 39]}
const BIG := ["wybuch", "zlecenie", "urzad", "wystep", "finał", "sor", "dolek", "bezdlugu", "wybory", "gol", "poscig", "ucieczka", "nokaut_znany", "przyjazd", "punkty"]
const HOLD := 7.5
const KEEP := 12

var game
var pool: Array = []                 # kandydaci: {kind, ctx, t, w, pos}
var cur := {}                        # notka na ekranie: {id, m, out, col, h, t, x, by, ago, n1, n2, kind, pic, shot}
var show_t := 0.0                    # ile juz widac
var hold := HOLD
var shots := {}                      # numer notki -> zdjecie (tylko w tej sesji)
var paused := false                  # testy
var _t := 28.0
var _since := 99.0
var _snap := {}
var _snap_cd := 0.0
var _last_shot: ImageTexture
var _shot_kind := ""
var _dym := 0
var _mile_t := 2.0
var _quiet := 0.0
var _rx := RegEx.new()


func setup(g) -> void:
	game = g
	_rx.compile("\\{(\\w+)#([^|}]*)\\|([^|}]*)\\|([^}]*)\\}")


func mode() -> int:
	return int(game.hs.get("prasa_tryb", 0))


func cycle_mode() -> void:
	game.hs["prasa_tryb"] = (mode() + 1) % 3
	if mode() == 2:
		dismiss()
		pool.clear()


func mode_name() -> String:
	return ["zwykła", "rzadka", "wyłączona"][mode()]


## Nowe konto albo wczytany zapis: nic ze starej gry nie wisi na ekranie.
func reset() -> void:
	pool.clear()
	shots.clear()
	cur = {}
	_snap = {}
	_last_shot = null
	_t = 28.0
	_dym = 0


func dismiss() -> void:
	if not cur.is_empty() and show_t < hold:
		show_t = hold


# ------------------------------------------------------------------ zdarzenia z gry
## Cos sie stalo: notka moze (nie musi) sie o tym ukazac w ciagu nastepnej minuty.
func hint(kind: String, ctx := {}, pos := Vector2.INF, w := 1.0) -> void:
	if paused or mode() == 2 or not STORIES.has(kind):
		return
	for q in pool:
		if q["kind"] == kind:                                  # swiezsze zdarzenie tego samego rodzaju zastepuje starsze
			pool.erase(q)
			break
	var c: Dictionary = ctx.duplicate()
	c["gdzie"] = _place()
	pool.append({"kind": kind, "ctx": c, "t": 75.0, "w": w * (3.0 if kind in BIG else 1.0), "pos": pos})
	if pool.size() > 8:
		pool.pop_front()
	_quiet = 0.0
	if kind in BIG and mode() == 0 and _since > 22.0:
		_t = minf(_t, game.rng.randf_range(3.0, 9.0))
	if pos != Vector2.INF and _snap_cd <= 0.0 and _snap.is_empty():
		_snap = {"kind": kind, "pos": pos, "t": 0.15}


func _place() -> String:
	var s: String = game.street if game.street != "" else game.place
	return s if s != "" else game.CITY[game.world.region][0]


## Zdjecie czytelnika: prawdziwy wycinek ekranu z miejsca zdarzenia.
func _photo() -> void:
	var q := _snap
	_snap = {}
	if DisplayServer.get_name() == "headless" or game.state != "play" or q["pos"].distance_to(game.cam_pos) > game.view_h * 0.9:
		return
	_snap_cd = 14.0 if not OS.has_feature("mobile") and not OS.has_feature("web") else 45.0
	var img: Image = game.get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return
	var k: float = img.get_height() / game.hud.size.y
	var c: Vector2 = game.hud._scr(q["pos"], 0.2) * k
	var h: float = img.get_height() * clampf(4.6 / game.view_h, 0.26, 0.55)
	var r := Rect2i(Vector2i(c - Vector2(h * 0.6667, h * 0.5)), Vector2i(int(h * 1.3333), int(h)))
	r.position = r.position.clamp(Vector2i.ZERO, img.get_size() - r.size)
	img = img.get_region(r)
	img.resize(320, 240, Image.INTERPOLATE_BILINEAR)
	_last_shot = ImageTexture.create_from_image(img)
	_shot_kind = q["kind"]


# ------------------------------------------------------------------ skladanie notki
static func plural(n: int, a: String, b: String, c: String) -> String:
	return a if n == 1 else b if n % 10 in [2, 3, 4] and not n % 100 in [12, 13, 14] else c


## Miasto do naglowkow: krotko, bez „Mazowiecki”.
func _city() -> Array:
	var c: Array = game.CITY[game.world.region]
	return ["Mąków" if game.world.region == "makow" else c[0], c[1], c[2]]


func fill(t: String, ctx: Dictionary) -> String:
	for m in _rx.search_all(t):                                # {n#sztuka|sztuki|sztuk} -> 5 sztuk
		var n := int(ctx.get(m.get_string(1), 0))
		t = t.replace(m.get_string(), "%d %s" % [n, plural(n, m.get_string(2), m.get_string(3), m.get_string(4))])
	var c := _city()
	var female: bool = game.hero == "blachara"
	while t.contains("["):                                     # [on|ona]
		var a := t.find("[")
		var b := t.find("]", a)
		var q := t.substr(a + 1, b - a - 1)
		t = t.substr(0, a) + q.get_slice("|", 1 if female else 0) + t.substr(b + 1)
	var all := {"M": c[0], "G": c[1], "L": c[2], "m": (c[0] as String).to_lower(), "dlug": game.hud.fmt(game.debt), "kasa": game.hud.fmt(game.cash),
		"postac": game.HeroesScript.LIST[game.hero]["name"] if game.HeroesScript.LIST.has(game.hero) else "Miejscowy bohater", "klub": game.events.CLUBS[game.world.region]}
	all.merge(ctx, true)
	return t.format(all)


func compose(kind: String, i: int, ctx := {}) -> Dictionary:
	var rng: RandomNumberGenerator = game.rng
	var S: Array = STORIES[kind][i]
	var out: Array = MEDIA[S[0]][rng.randi() % MEDIA[S[0]].size()]
	var h := fill(S[1], ctx)
	h = h.to_upper() if S[0] == "gaz" else h if S[0] == "ig" else h.left(1).to_upper() + h.substr(1)
	return {"id": "%s%d" % [kind, i], "kind": kind, "m": S[0], "out": fill(out[0], ctx), "col": out[1], "h": h, "t": fill(S[2], ctx), "x": fill(S[3], ctx),
		"by": BY[rng.randi() % BY.size()], "nick": NICKS[rng.randi() % NICKS.size()], "ago": rng.randi_range(1, 9), "n1": rng.randi_range(24, 940), "n2": rng.randi_range(6, 210), "hero": game.hero,
		"day": game.day, "pic": PIC.get(kind, "gracz")}


## Najrzadziej uzywana notka danego rodzaju, zeby sie nie powtarzaly.
func _variant(kind: String) -> int:
	var U: Dictionary = game.hs.get("prasa_u", {})
	var best := []
	var lo := 1 << 30
	for i in STORIES[kind].size():
		var n := int(U.get("%s%d" % [kind, i], 0))
		if n < lo:
			lo = n
			best = [i]
		elif n == lo:
			best.append(i)
	return best[game.rng.randi() % best.size()]


func publish(kind: String, ctx := {}, i := -1) -> void:
	if i < 0:
		i = _variant(kind)
	if not ctx.has("gdzie"):
		ctx["gdzie"] = _place()
	var s := compose(kind, i, ctx)
	var U: Dictionary = game.hs.get("prasa_u", {})
	U[s["id"]] = int(U.get(s["id"], 0)) + 1
	game.hs["prasa_u"] = U
	var nr := int(game.hs.get("prasa_nr", 0)) + 1
	game.hs["prasa_nr"] = nr
	s["nr"] = nr
	if _last_shot != null and _shot_kind == kind:
		shots[nr] = _last_shot
		_last_shot = null
	var A: Array = game.hs.get("prasa", [])
	A.append(s)
	while A.size() > KEEP:
		shots.erase(int(A.pop_front()["nr"]))
	game.hs["prasa"] = A
	cur = s
	show_t = 0.0
	hold = HOLD + clampf(((s["h"] as String).length() + (s["t"] as String).length()) / 90.0, 0.0, 3.0)
	_since = 0.0
	game.sfx.play({"gaz": "paper", "ig": "camera"}.get(s["m"], "notify"), 0.4)


# ------------------------------------------------------------------ redakcja
func _miles() -> void:
	var M: Dictionary = game.hs.get("prasa_m", {})
	var fresh := M.is_empty()                                  # stary zapis: nie zaczynamy od zaleglych rekordow
	for k in MILES:
		var got := 0
		for q in MILES[k]:
			if int(game.stats[k]) >= q:
				got = q
		if got > int(M.get(k, 0)):
			M[k] = got
			if not fresh:
				hint(k, {"n": int(game.stats[k])}, Vector2.INF, 4.0)
	for q in [["bogaty", game.cash, [2000, 10000, 50000]], ["dlug", game.debt, [1300, 2000, 5000, 20000]]]:
		var got := 0
		for z in q[2]:
			if q[1] >= z:
				got = z
		if got > int(M.get(q[0], 0)):
			M[q[0]] = got
			if not fresh:
				hint(q[0], {}, Vector2.INF, 4.0)
	M["x"] = 1
	game.hs["prasa_m"] = M


## Zwykly dzien: co pasuje do pory, pogody i kieszeni.
func ambient() -> Array:
	var h: float = game.clock * 24.0
	var wd: int = game.day % 7
	var o := [["ogolne", 3.0]]
	if game.rain > 0.4:
		o.append(["deszcz", 4.0])
	if wd == 0 and h > 5.0 and h < 14.0:
		o.append(["poniedzialek", 2.5])
	if wd == 6 and h > 7.0 and h < 20.0:
		o.append(["niedziela", 2.5])
	if h > 22.5 or h < 4.5:
		o.append(["noc", 4.0])
	if wd < 5 and (h > 6.5 and h < 8.5 or h > 14.5 and h < 17.5):
		o.append(["szczyt", 2.0])
	if game.cash < 40.0:
		o.append(["biedny", 2.0])
	if _quiet > 150.0 and game.heat_level() == 0:
		o.append(["spokoj", 3.0])
	for w in game.roadlife.works:
		if w["kind"] != "korek" and w["mid"].distance_to(game.player_pos()) < 120.0:
			o.append(["roboty", 2.5, {"gdzie": w["name"] if w["name"] != "" else _place()}])
			break
	var e: Dictionary = game.events.running()
	if not e.is_empty():
		o.append([e["kind"], 4.0])
	return o


func _choose() -> void:
	if not pool.is_empty():
		var tot := 0.0
		for q in pool:
			tot += q["w"]
		var r: float = game.rng.randf() * tot
		for q in pool:
			r -= q["w"]
			if r <= 0.0:
				pool.erase(q)
				publish(q["kind"], q["ctx"])
				return
	var o := ambient()
	for q in o:                                                # rodzaj, ktory juz sie opatrzyl, ustepuje swiezszym
		var U: Dictionary = game.hs.get("prasa_u", {})
		q[1] /= pow(10.0, int(U.get("%s%d" % [q[0], _variant(q[0])], 0)))
		if not (game.hs.get("prasa", []) as Array).is_empty() and game.hs["prasa"].back()["kind"] == q[0] and q[0] != "ogolne":
			q[1] *= 0.1
	var tot := 0.0
	for q in o:
		tot += q[1]
	var r: float = game.rng.randf() * tot
	for q in o:
		r -= q[1]
		if r <= 0.0:
			publish(q[0], q[2].duplicate() if q.size() > 2 else {})
			return


## Czy to dobry moment: nie w pojedynku z zegarem, nie przy zatrzymaniu, nie na napisach o wygranej.
func _free() -> bool:
	return game.state == "play" and game.arrest <= 0.05 and game.hud._head_t <= 0.0 and game.player.hp > 20.0 and not (game.missions.active() and game.missions.timer >= 0.0 and game.missions.timer < 25.0)


func tick(dt: float) -> void:
	if not cur.is_empty():
		show_t += dt
		if show_t > hold + 0.5:
			cur = {}
	if paused or game.state != "play" or mode() == 2:
		return
	_since += dt
	_quiet += dt
	_snap_cd = maxf(0.0, _snap_cd - dt)
	if not _snap.is_empty():
		_snap["t"] -= dt
		if _snap["t"] <= 0.0:
			_photo()
	var lv: int = game.heat_level()                            # poscig i udana ucieczka
	if lv >= 3 and _dym < 3:
		hint("poscig", {"dym": lv}, game.player_pos())
	elif lv == 0 and _dym >= 2:
		hint("ucieczka")
	_dym = lv if lv == 0 else maxi(lv, _dym)
	for i in range(pool.size() - 1, -1, -1):
		pool[i]["t"] -= dt
		if pool[i]["t"] <= 0.0:
			pool.remove_at(i)
	_mile_t -= dt
	if _mile_t <= 0.0:
		_mile_t = 2.0
		_miles()
	_t -= dt
	if _t <= 0.0:
		if not cur.is_empty() or not _free():
			_t = 2.0
			return
		_choose()
		_t = game.rng.randf_range(48.0, 95.0) * (2.6 if mode() == 1 else 1.0)


## Wysuniecie 0..1: wjazd z lekkim odbiciem, zjazd w dol.
func slide() -> float:
	if cur.is_empty():
		return 0.0
	if show_t < 0.4:
		var x := show_t / 0.4 - 1.0
		return 1.0 + 2.2 * x * x * x + 1.2 * x * x
	return 1.0 - clampf((show_t - hold) / 0.35, 0.0, 1.0)
