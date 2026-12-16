extends RefCounted
## Salva e carrega o estado da campanha em JSON.

const CampaignState := preload("res://core/campaign_state.gd")

const DEFAULT_PATH := "user://deadpeak_save.json"


static func save(state: RefCounted, path: String = DEFAULT_PATH) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("Não foi possível salvar em %s" % path)
		return false
	f.store_string(JSON.stringify(state.to_dict(), "\t"))
	f.close()
	return true


static func exists(path: String = DEFAULT_PATH) -> bool:
	return FileAccess.file_exists(path)


## Carrega o save; um arquivo ausente ou corrompido devolve um estado novo.
static func load_state(path: String = DEFAULT_PATH) -> RefCounted:
	if not FileAccess.file_exists(path):
		return CampaignState.new()
	var json := JSON.new()
	var err := json.parse(FileAccess.get_file_as_string(path))
	var data: Variant = json.data if err == OK else null
	if typeof(data) != TYPE_DICTIONARY:
		push_warning("Save corrompido em %s; começando do zero" % path)
		return CampaignState.new()
	return CampaignState.from_dict(data)


static func erase(path: String = DEFAULT_PATH) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
