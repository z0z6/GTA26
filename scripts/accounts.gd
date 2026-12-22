extends RefCounted
## Konta graczy na tym urzadzeniu. Kazde konto ma wlasny katalog z autozapisem i trzema miejscami na zapisy reczne.
##   user://konta/konta.json          spis: {"last": id, "list": [{id, name, made}]}
##   user://konta/<id>/auto.json, 1.json, 2.json, 3.json   (obok kopia .bak z poprzedniego zapisu)

const SLOTS := ["auto", "1", "2", "3"]
const MAX := 8
const NAME_LEN := 18
const LEGACY := "user://szara_strefa.json"       # jedyny zapis sprzed kont

var root := "user://konta"
var list: Array = []
var current := ""


func open(legacy := LEGACY) -> void:
	DirAccess.make_dir_recursive_absolute(root)
	var d := _read(root + "/konta.json")
	list = []
	for a in d.get("list", []):
		if a is Dictionary and a.has("id") and a.has("name"):
			list.append(a)
	current = String(d.get("last", ""))
	if account(current).is_empty():
		current = list[0]["id"] if not list.is_empty() else ""
	if FileAccess.file_exists(legacy):           # dotychczasowy postep staje sie pierwszym kontem
		var old := _read(legacy)
		if not old.is_empty() and list.size() < MAX:
			var keep := current
			if create(_free_name()) == "":
				write("auto", old)
				if keep != "":
					select(keep)
				DirAccess.rename_absolute(legacy, legacy + ".przeniesiony")


func account(id: String) -> Dictionary:
	for a in list:
		if a["id"] == id:
			return a
	return {}


func name_of(id: String) -> String:
	return account(id).get("name", "")


func _free_name() -> String:
	for i in range(1, 100):
		if check("Gracz %d" % i) == "":
			return "Gracz %d" % i
	return "Gracz"


static func clean(n: String) -> String:
	var o := ""
	for c in n.strip_edges():
		if c.unicode_at(0) >= 32:
			o += c
	return o.left(NAME_LEN).strip_edges()


## Pusty napis, gdy nazwa jest dobra, inaczej powod.
func check(n: String) -> String:
	var c := clean(n)
	if c == "":
		return "Wpisz nazwę konta."
	if list.size() >= MAX:
		return "Jest już %d kont. Usuń któreś, żeby zrobić miejsce." % MAX
	for a in list:
		if String(a["name"]).to_lower() == c.to_lower():
			return "Konto „%s” już istnieje." % a["name"]
	return ""


## Zaklada konto i od razu je wybiera. Zwraca pusty napis albo powod odmowy.
func create(n: String) -> String:
	var e := check(n)
	if e != "":
		return e
	var i := 1
	while not account("k%d" % i).is_empty() or DirAccess.dir_exists_absolute("%s/k%d" % [root, i]):
		i += 1
	var id := "k%d" % i
	if DirAccess.make_dir_recursive_absolute(root + "/" + id) != OK:
		return "Nie udało się utworzyć konta. Sprawdź miejsce na dysku."
	list.append({"id": id, "name": clean(n), "made": int(Time.get_unix_time_from_system())})
	current = id
	return "" if _index() else "Nie udało się zapisać listy kont."


func select(id: String) -> void:
	if not account(id).is_empty():
		current = id
		_index()


## Usuwa konto razem ze wszystkimi jego zapisami (tylko pliki, ktore samo utworzylo).
func remove(id: String) -> void:
	var a := account(id)
	if a.is_empty():
		return
	list.erase(a)
	if current == id:
		current = list[0]["id"] if not list.is_empty() else ""
	_index()
	for s in SLOTS:
		for x in ["", ".bak", ".tmp"]:
			var f := "%s/%s/%s.json%s" % [root, id, s, x]
			if FileAccess.file_exists(f):
				DirAccess.remove_absolute(f)
	DirAccess.remove_absolute(root + "/" + id)


func path(slot: String, id := "") -> String:
	return "%s/%s/%s.json" % [root, id if id != "" else current, slot]


func read(slot: String, id := "") -> Dictionary:
	return _read(path(slot, id)) if (id if id != "" else current) != "" else {}


func write(slot: String, d: Dictionary) -> bool:
	return current != "" and _write(path(slot), d)


func _index() -> bool:
	return _write(root + "/konta.json", {"last": current, "list": list})


## Uszkodzony plik nie przekresla postepu: wtedy czytana jest kopia poprzedniego zapisu.
static func _read(p: String) -> Dictionary:
	for f in [p, p + ".bak"]:
		if FileAccess.file_exists(f):
			var j := JSON.new()
			if j.parse(FileAccess.get_file_as_string(f)) == OK and j.data is Dictionary:
				return j.data
	return {}


## Najpierw plik tymczasowy, potem podmiana: przerwany zapis nie niszczy poprzedniego.
static func _write(p: String, d: Dictionary) -> bool:
	var f := FileAccess.open(p + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d))
	var good := f.get_error() == OK
	f.close()
	if not good:
		return false
	if FileAccess.file_exists(p):
		var j := JSON.new()                      # kopia tylko z dobrego pliku
		if j.parse(FileAccess.get_file_as_string(p)) == OK:
			DirAccess.copy_absolute(p, p + ".bak")
	return DirAccess.rename_absolute(p + ".tmp", p) == OK
