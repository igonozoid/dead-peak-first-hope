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
	for id in ["0.1", "0.2", "0.4"]:
		game.start_phase(id)
		await frames(10)
		Input.action_press("acelerar")
		await frames(150)
		Input.action_release("acelerar")
		await shot("02_fase_" + id)
	game.state.prologue_phase = 4
	game.state.scrap = 3000
	game.goto_garage()
	await frames(5)
	await shot("03_garagem_fabrica")
	for s in [&"motor", &"grade", &"propulsor", &"arma", &"tanque", &"pneus"]:
		game.current._buy(s)
		game.current._buy(s)
	await frames(5)
	await shot("04_garagem_upgrades")
	game.start_phase("1")
	await frames(10)
	Input.action_press("acelerar")
	await frames(200)
	Input.action_press("propulsor")
	await frames(20)
	await shot("05_ato1")
	Input.action_release("propulsor")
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
	game.state.settings["touch"] = "on"
	for id in ["0.1", "1"]:
		game.start_phase(id)
		await frames(20)
		var touch: Control = game.level.touch
		touch._finger(0, (touch.buttons["acelerar"]["rect"] as Rect2).get_center(), true)
		await frames(60)
		await shot("09_toque_" + id)
		touch.release_all()
	quit()
