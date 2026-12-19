extends RefCounted
## Interpretador dos comandos do console de debug (tecla `=`).
## Puro: recebe o estado e um "host" opcional com efeitos de cena.
## O host pode implementar: refill_fuel(), goto_stretch(n), set_god(on).

const CampaignState := preload("res://core/campaign_state.gd")

const HELP := [
	"ajuda — lista os comandos",
	"god — liga/desliga invencibilidade e combustível infinito",
	"combustivel — enche combustível e propulsor",
	"sucata N — define a sucata",
	"trecho N — libera a subida até o trecho N (1 a 6) e vai para a garagem",
	"arquivos — marca todos os Arquivos Soviéticos como achados",
	"desbloquear_tudo — libera tudo",
]


static func execute(line: String, state: RefCounted, host: Object = null) -> String:
	var parts := line.strip_edges().split(" ", false)
	if parts.is_empty():
		return ""
	var cmd := parts[0].to_lower()
	var arg := parts[1] if parts.size() > 1 else ""
	match cmd:
		"ajuda", "help", "?":
			return "\n".join(HELP)
		"god":
			var on := true
			if host != null and "god_mode" in host:
				on = not bool(host.god_mode)
			if host != null and host.has_method("set_god"):
				host.set_god(on)
			return "god: " + ("ligado" if on else "desligado")
		"combustivel":
			if host != null and host.has_method("refill_fuel"):
				host.refill_fuel()
			return "combustível cheio"
		"sucata":
			if not arg.is_valid_int():
				return "uso: sucata N"
			state.scrap = maxi(arg.to_int(), 0)
			return "sucata = %d" % state.scrap
		"trecho":
			if not arg.is_valid_int() or arg.to_int() < 1 or arg.to_int() > CampaignState.MAX_STRETCH:
				return "uso: trecho N (1 a %d)" % CampaignState.MAX_STRETCH
			state.set_stretch(arg.to_int())
			if host != null and host.has_method("goto_stretch"):
				host.goto_stretch(state.stretch)
			return "trecho = %d" % state.stretch
		"arquivos":
			for id in CampaignState.Archives.ids():
				state.add_archive(id)
			return "%d arquivos" % state.archives.size()
		"desbloquear_tudo":
			state.unlock_all()
			return "tudo desbloqueado"
	return "comando desconhecido: %s (digite ajuda)" % cmd
