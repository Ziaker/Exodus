extends SceneTree
## Capturas reais (janela, não headless) do protótipo RELIC FUSION.
## Uso: Godot --resolution 816x624 --fixed-fps 60 --path . -s res://tools/capture_relic_fusion.gd -- [frames]
## Sem "frames": só PNGs de seleção/prévia/resultado + 13 instantes das cutscenes. Com "frames": sequência 60 fps.
const OUT := "res://captures/relic_fusion/"
const MARKS := [0.0, 0.3, 0.6, 0.9, 1.2, 1.6, 2.0, 2.3, 2.6, 2.78, 2.84, 2.9, 3.0, 3.15, 3.3, 3.45, 3.6, 3.7, 3.8, 3.9, 4.0, 4.2]
var node: Node2D


func _initialize() -> void:
	call_deferred("_run")


func _wait(n := 3) -> void:
	for _i in n:
		await process_frame


func _shot(name: String) -> void:
	await _wait(3)
	var img: Image = root.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(OUT + name + ".png"))


func _run() -> void:
	node = load("res://scenes/survival/RelicFusionProto.tscn").instantiate()
	root.add_child(node)
	await _wait(5)
	var args := OS.get_cmdline_user_args()
	var seq := args.has("frames") or args.has("video")
	if args.has("hud"):
		for h in 1:
			node.reset_inventory()
			await _shot("hud%d_1_pick_first" % h)
			node.cursor = 0
			node.press_z()
			node.cursor = 8
			await _shot("hud%d_2_pick_second" % h)
			node.press_z()
			await _shot("hud%d_3_preview" % h)
			node.press_z()
			node.playing = false
			for m in [0.0, 0.15, 0.3, 0.45, 0.6]:
				node.seek(m)
				await _shot("hud%d_4_cut_%03d" % [h, int(m * 100)])
			node.finish()
			await _wait(40)
			await _shot("hud%d_5_result" % h)
		quit(0)
		return
	if not seq:
		await _shot("01_pick_first")
		node.cursor = 0
		node.press_z()
		node.cursor = 8
		await _shot("02_pick_second")
		node.cursor = 8
		node.press_z()
		await _shot("03_preview_wrath")
		node.press_x()
		node.press_x()
		# covenant sem perk: ASHEN TABLET + ANCIENT ECHO ; perk: GOLDEN CALF + MERCHANT SEAL
		node.demo("shard_of_urim", "ember_tooth")
		node.playing = false
		for m in MARKS:
			node.seek(m)
			await _shot("cov_%04d" % int(m * 100))
		node.demo("golden_calf", "merchant_seal")
		node.playing = false
		for m in [0.0, 1.6, 3.0, 3.35, 3.7, 3.95, 4.2]:
			node.seek(m)
			await _shot("mammon_%04d" % int(m * 100))
		node.demo("shard_of_urim", "dry_well")
		node.playing = false
		for m in MARKS:
			node.seek(m)
			await _shot("plain_%04d" % int(m * 100))
		node.finish()
		await _wait(40)
		await _shot("04_result_plain")
		node.demo("shard_of_urim", "ember_tooth")
		node.finish()
		await _wait(40)
		await _shot("05_result_covenant")
		for v in 3:
			node.variant = v
			node.demo("shard_of_urim", "dry_well")
			node.playing = false
			for m in [1.0, 1.8, 2.3]:
				node.seek(m)
				await _shot("var%d_%04d" % [v, int(m * 100)])
		node.variant = 0
		node.lab_open = true
		node.seek(1.8)
		node._lab.queue_redraw()
		await _shot("06_lab_panel")
	elif args.has("video"):
		# Fluxo real completo (seleção -> Tab -> preview -> Z -> cutscene -> resultado), 60 fps
		for which in ["plain", "cov"]:
			node.reset_inventory()
			var n := 0
			var idx := {}
			for i in node.items.size():
				idx[String(node.items[i].id)] = i
			var second_id := "dry_well" if which == "plain" else "ember_tooth"
			var decoy := "ember_tooth" if which == "plain" else "dry_well"
			node.cursor = 0
			n = await _vid(which, n, 45)
			node.press_z()
			for step in [4, 7, 12, 16]:
				node.cursor = step
				n = await _vid(which, n, 14)
			node.cursor = int(idx[decoy])
			n = await _vid(which, n, 30)
			node.press_z()
			n = await _vid(which, n, 30)
			node.press_tab()   # troca o FIRST mantendo o SECOND
			node.cursor = int(idx["iron_covenant"])
			n = await _vid(which, n, 30)
			node.cursor = int(idx["shard_of_urim"])
			n = await _vid(which, n, 30)
			node.press_z()
			n = await _vid(which, n, 20)
			node.press_tab()
			node.press_tab()   # agora troca o SECOND mantendo o FIRST
			node.cursor = int(idx["ashen_tablet"])
			n = await _vid(which, n, 20)
			node.cursor = int(idx[second_id])
			n = await _vid(which, n, 25)
			node.press_z()
			n = await _vid(which, n, 60)
			node.press_z()
			node.playing = false
			for f in 253:
				node.seek(float(f) / 60.0)
				n = await _vid(which, n, 1, 1)
			node.finish()
			n = await _vid(which, n, 75)
	else:
		for which in ["plain", "cov"]:
			if which == "plain":
				node.demo("shard_of_urim", "dry_well")
			else:
				node.demo("shard_of_urim", "ember_tooth")
			node.playing = false
			for f in 253:
				node.seek(float(f) / 60.0)
				await _wait(2)
				var img: Image = root.get_texture().get_image()
				img.save_png(ProjectSettings.globalize_path(OUT + "seq_%s_%03d.png" % [which, f]))
	quit(0)


## count em passos de 1/30 s (2 quadros a 60 fps); waits=1 e count=1 = um quadro a 60 fps (cutscene).
func _vid(which: String, n: int, count: int, mult := 2) -> int:
	for _i in count * mult:
		await _wait(1)
		var img: Image = root.get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path(OUT + "vid_%s_%04d.png" % [which, n]))
		n += 1
	return n
