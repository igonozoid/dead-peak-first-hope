extends RefCounted
## Salva e carrega o estado da campanha em JSON.

const CampaignState := preload("res://core/campaign_state.gd")

const DEFAULT_PATH := "user://deadpeak_save.json"


## Grava num temporário e só então troca pelo save, guardando o anterior em
## .bak: se o celular desligar no meio, sobra um dos dois inteiro.
static func save(state: RefCounted, path: String = DEFAULT_PATH) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("Não foi possível salvar em %s" % path)
		return false
	f.store_string(JSON.stringify(state.to_dict(), "\t"))
	f.close()
	var abs_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(abs_path, abs_path + ".bak")
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), abs_path)
	return err == OK


static func exists(path: String = DEFAULT_PATH) -> bool:
	return FileAccess.file_exists(path)


## Carrega o save; um arquivo ausente ou corrompido devolve um estado novo.
static func load_state(path: String = DEFAULT_PATH) -> RefCounted:
	for p in [path, path + ".bak"]:
		if not FileAccess.file_exists(p):
			continue
		var json := JSON.new()
		var err := json.parse(FileAccess.get_file_as_string(p))
		if err == OK and typeof(json.data) == TYPE_DICTIONARY:
			return CampaignState.from_dict(json.data)
		push_warning("Save corrompido em %s" % p)
	return CampaignState.new()


static func erase(path: String = DEFAULT_PATH) -> void:
	for p in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
