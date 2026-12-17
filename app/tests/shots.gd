extends SceneTree
## Capturas de tela para revisão visual (precisa de renderizador; não roda em --headless).
##   godot --path app -s tests/shots.gd -- <pasta_de_saida>

var out_dir := "user://shots"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("shot ", name)


func _run() -> void:
	var game := root.get_node("Game")
	game.autosave = false
	game.reset_state("user://shots_save.json")
	game.goto_menu()
	await frames(20)
	await shot("01_menu")
	game.start_game()
	await frames(40)
	await shot("02_dia0")
	game.current._go()
	game.state.scrap = 3000
	await frames(5)
	game.current.refresh()
	await frames(5)
	await shot("03_garagem_fabrica")
	for s in [&"motor", &"grade", &"propulsor", &"arma", &"tanque", &"pneus"]:
		game.current._buy(s)
		game.current._buy(s)
	await frames(5)
	await shot("04_garagem_upgrades")
	game.state.upgrades["carro"] = {}
	game.state.levels_for("carro")
	game.start_phase("1")
	await frames(10)
	Input.action_press("acelerar")
	await frames(200)
	await shot("05_ato1_fabrica")
	Input.action_release("acelerar")
	root.get_node("DebugConsole").toggle()
	root.get_node("DebugConsole").run("ajuda")
	await frames(3)
	await shot("06_console")
	root.get_node("DebugConsole").toggle()
	game.goto_settings()
	await frames(5)
	await shot("07_configuracoes")
	game.current._open_about()
	await frames(5)
	await shot("08_sobre")
	game.go_back()
	# celular: os 3 botões (◀ Trás, ▶ Frente, Propulsor), sem e com propulsor
	game.state.settings["touch"] = "on"
	for lvl in [0, 2]:
		game.state.upgrades["carro"] = {&"propulsor": lvl, &"grade": lvl, &"arma": lvl}
		game.start_phase("1")
		await frames(20)
		var touch: Control = game.level.touch
		touch._finger(0, (touch.buttons["acelerar"]["rect"] as Rect2).get_center(), true)
		await frames(120)
		if lvl > 0:
			touch._finger(1, (touch.buttons["propulsor"]["rect"] as Rect2).get_center(), true)
			await frames(20)
		await shot("09_toque_%s" % ("com_propulsor" if lvl > 0 else "fabrica"))
		touch.release_all()
	quit()
