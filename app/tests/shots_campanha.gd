extends SceneTree
## Capturas da subida: garagem com mapa da montanha, trechos com neve, arquivo
## no alto do salto, portão do Setor 4, resumo, cartelas e Arquivo Soviético.
##   godot --path app -s tests/shots_campanha.gd -- <pasta_de_saida>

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
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("shot ", name)


func _run() -> void:
	var game := root.get_node("Game")
	game.autosave = false
	game.reset_state("user://shots_save.json")
	game.state.intro_seen = true
	game.state.stretch = 4
	game.state.scrap = 2500
	for id in ["1-1", "1-2", "2-1", "3-3", "3-4"]:
		game.state.add_archive(id)
	game.selected_stretch = "3"
	game.goto_garage()
	await frames(10)
	await shot("c01_garagem_mapa")
	for id in ["2", "4", "6"]:
		game.start_phase(id)
		await frames(30)
		Input.action_press("acelerar")
		await frames(150)
		await shot("c02_trecho_%s" % id)
		Input.action_release("acelerar")
	# arquivo no alto, logo depois de uma rampa
	game.start_phase("1")
	await frames(20)
	var lv: Node2D = game.level
	var v: RigidBody2D = lv.avatar
	await frames(30)
	lv.archive_items[1]["pos"] = v.global_position + Vector2(90, -36)
	lv.archive_items[2]["pos"] = v.global_position + Vector2(130, -20)
	lv.archive_items[2]["taken"] = true
	await frames(5)
	await shot("c03_arquivo_no_salto")
	# portão do Setor 4
	game.start_phase("6")
	await frames(20)
	lv = game.level
	v = lv.avatar
	var gx: float = lv.gate.global_position.x
	PhysicsServer2D.body_set_state(v.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, Vector2(gx - 200, lv.terrain.height_at(gx - 200) - 30)))
	v.ignore_impacts(10)
	await frames(40)
	await shot("c04_portao")
	lv.gate.hit(300)
	await frames(5)
	await shot("c04b_portao_amassado")
	# resumo com trecho vencido
	game._on_level_finished({"phase": "3", "outcome": "complete", "reason": "", "distance_m": 1900.0, "kills": 44, "crates": 9, "archives": ["3-1", "3-2"]})
	await frames(200)
	await shot("c05_resumo_vencido")
	game.after_summary(true)
	await frames(40)
	await shot("c06_cartela_trecho")
	game.show_ending()
	await frames(40)
	await shot("c07_final")
	game.goto_archive()
	await frames(5)
	game.current._show(4)
	await frames(3)
	await shot("c08_arquivo_aberto")
	game.current._show(10)
	await frames(3)
	await shot("c09_arquivo_faltando")
	game.goto_menu()
	await frames(10)
	await shot("c10_menu")
	quit()
