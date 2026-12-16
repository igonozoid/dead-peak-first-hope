extends RefCounted
## Interpretador dos comandos do console de debug (tecla `=`).
## Puro: recebe o estado e um "host" opcional com efeitos de cena.
## O host pode implementar: refill_fuel(), goto_act(n), goto_phase(i), set_god(on).

const CampaignState := preload("res://core/campaign_state.gd")

const HELP := [
	"ajuda — lista os comandos",
	"god — liga/desliga invencibilidade e combustível infinito",
	"combustivel — enche combustível, propulsor e fôlego",
	"sucata N — define a sucata",
	"ato N — vai para a garagem do ato N (1 a 3)",
	"fase N — pula para a fase do prólogo (0.1 a 0.4)",
	"desbloquear_tudo — conclui o prólogo e libera tudo",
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
		"ato":
			if not arg.is_valid_int() or arg.to_int() < 1 or arg.to_int() > CampaignState.MAX_ACT:
				return "uso: ato N (1 a %d)" % CampaignState.MAX_ACT
			state.set_act(arg.to_int())
			if host != null and host.has_method("goto_act"):
				host.goto_act(state.act)
			return "ato = %d" % state.act
		"fase":
			var idx := CampaignState.PROLOGUE_PHASES.find(arg)
			if idx < 0:
				return "uso: fase 0.1 | 0.2 | 0.3 | 0.4"
			state.prologue_phase = idx
			if host != null and host.has_method("goto_phase"):
				host.goto_phase(idx)
			return "fase = %s" % arg
		"desbloquear_tudo":
			state.unlock_all()
			return "tudo desbloqueado"
	return "comando desconhecido: %s (digite ajuda)" % cmd
