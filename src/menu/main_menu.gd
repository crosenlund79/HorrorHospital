class_name MainMenu
extends Node
## The main menu (Operation 004): the live lake view ([LakeScene]) through the found-
## footage pipeline, rain and the forest at night, the soft music, and the title with
## New Game, Continue (disabled: nothing is saved yet), Settings, Credits and Exit.
## New Game (Operation 013): the menu fades away and the camera flies across the lake into
## the cabin's lit window; through its glow the game begins in Claire's bathroom
## ([OpeningSequence]), loaded in the background during the flight.

const GAME_SCENE := "res://src/hall/hall_game.tscn"   # R001: the Hall of Memories (the hospital prologue stays in src/app/main.tscn)
## Seconds of the flight to the cabin window.
const FLIGHT_SECONDS := 7.0     # Operation 014: was 12.5
const TITLE := "Unwritten Memories"
const CREDITS := """Unwritten Memories

Built with Godot Engine 4.6 (MIT licence)
Spatial audio: Valve Steam Audio (Apache 2.0) via Nexus Resonance (MIT)

Models and textures: Poly Haven and ambientCG (CC0)
Characters: MakeHuman / MPFB assets (CC0)
Sound effects: generated with ElevenLabs for this project,
and audio supplied by the project's author

Full list: docs/ASSETS_AND_LICENSES.md"""

var lake: LakeScene
var footage: FootagePipeline
var _ui: Control
var _main: VBoxContainer
var _settings: SettingsPanel
var _credits: VBoxContainer
var _black: ColorRect
var _glow: ColorRect
var _ambience: Array[AudioStreamPlayer] = []
var _leaving := false


func _ready() -> void:
	get_tree().paused = false
	GameSettings.apply(get_tree())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	lake = LakeScene.new()
	lake.name = "Lake"
	add_child(lake)
	var music := MusicDirector.new()
	music.name = "Music"
	music.theme = "mus_ward"
	music.first_silence = Vector2(1.5, 4.0)
	music.silence_chance = 0.15
	music.silence = Vector2(20.0, 50.0)
	add_child(music)
	footage = FootagePipeline.new()
	footage.name = "FootagePipeline"
	# a night exterior: keep the auto exposure from lifting it to dusk
	footage.ae_max_sensitivity = 2400.0
	footage.exposure_multiplier = 0.7
	add_child(footage)
	footage.set_enabled(bool(GameSettings.get_value("game", "found_footage")))
	_build_ui()
	add_child(PerformanceOverlay.new())
	_start_ambience()
	_fade(1.0, 0.0, 2.5)


func _start_ambience() -> void:
	for item in [["rain_outside", -20.0], ["amb_forest_night", -24.0], ["wind", -31.0]]:
		var set_ := AssetResolver.shared().get_audio_set(item[0])
		if set_.is_empty():
			continue
		var p := AudioStreamPlayer.new()
		p.bus = &"Ambience"
		p.stream = set_[0]
		p.volume_db = float(item[1]) + AssetResolver.norm_db(p.stream)
		p.finished.connect(p.play)
		add_child(p)
		p.play()
		_ambience.append(p)


# ---------------------------------------------------------------- UI

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 110
	add_child(layer)
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.theme = MenuStyle.theme()
	layer.add_child(_ui)
	# a soft darkening on the left, under the text
	var shade := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.55))
	g.set_color(1, Color(0, 0, 0, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_to = Vector2(1, 0)
	gt.width = 256
	gt.height = 4
	shade.texture = gt
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	shade.custom_minimum_size = Vector2(900, 0)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(shade)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 140)
	margin.add_theme_constant_override("margin_top", 170)
	margin.add_theme_constant_override("margin_bottom", 100)
	_ui.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	margin.add_child(col)
	var title := Label.new()
	title.name = "Title"
	title.text = TITLE
	title.add_theme_font_override("font", MenuStyle.title_font())
	title.add_theme_font_size_override("font_size", 74)
	title.add_theme_color_override("font_color", Color(0.86, 0.85, 0.81))
	title.add_theme_constant_override("outline_size", 0)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	title.add_theme_constant_override("shadow_offset_y", 2)
	title.add_theme_constant_override("shadow_outline_size", 10)
	col.add_child(title)
	col.add_child(PauseMenu._spacer(70))
	var stack := Control.new()
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(stack)
	_main = VBoxContainer.new()
	_main.name = "Options"
	_main.add_theme_constant_override("separation", 10)
	_main.set_anchors_preset(Control.PRESET_FULL_RECT)
	stack.add_child(_main)
	for item in [["New Game", new_game], ["Continue", Callable()], ["Settings", _show.bind("settings")],
			["Credits", _show.bind("credits")], ["Exit", quit]]:
		var b := MenuStyle.option(item[0])
		b.name = String(item[0]).replace(" ", "")
		if (item[1] as Callable).is_valid():
			b.pressed.connect(item[1])
		else:
			b.disabled = true
			b.tooltip_text = "Saving is not supported yet."
		_main.add_child(b)
	_settings = SettingsPanel.new()
	_settings.visible = false
	_settings.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings.changed.connect(func(): footage.set_enabled(bool(GameSettings.get_value("game", "found_footage"))))
	_settings.closed.connect(_show.bind("main"))
	stack.add_child(_settings)
	_credits = VBoxContainer.new()
	_credits.visible = false
	_credits.add_theme_constant_override("separation", 14)
	_credits.set_anchors_preset(Control.PRESET_FULL_RECT)
	_credits.add_child(MenuStyle.heading("Credits"))
	var text := Label.new()
	text.text = CREDITS.substr(CREDITS.find("\n") + 2)
	text.add_theme_font_size_override("font_size", 19)
	_credits.add_child(text)
	var back := MenuStyle.option("Back", 24)
	back.pressed.connect(_show.bind("main"))
	_credits.add_child(back)
	stack.add_child(_credits)
	_glow = ColorRect.new()
	_glow.color = OpeningSequence.GLOW
	_glow.modulate.a = 0.0
	_glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_glow)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_black)
	(_main.get_child(0) as Button).grab_focus.call_deferred()


func _show(which: String) -> void:
	_main.visible = which == "main"
	_settings.visible = which == "settings"
	_credits.visible = which == "credits"
	if which == "main":
		(_main.get_child(0) as Button).grab_focus()
	elif which == "settings":
		_settings.focus_first()


func _unhandled_input(event: InputEvent) -> void:
	if (event.is_action_pressed("quit") or event.is_action_pressed("ui_cancel")) and not _main.visible:
		_show("main")
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- leaving

## Starts a new game: the menu fades away, the camera flies across the lake into the lit
## cabin window, and through its glow the game (loaded meanwhile) takes over.
func new_game() -> void:
	if _leaving:
		return
	_leaving = true
	GameSettings.new_game = true
	_ui.mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	var loading := ResourceLoader.load_threaded_request(GAME_SCENE) == OK
	create_tween().tween_property(_ui, "modulate:a", 0.0, 1.4).set_trans(Tween.TRANS_SINE)
	var music := MusicDirector.of(get_tree())
	if music:
		music.stop(FLIGHT_SECONDS * 0.8)
	var tw := create_tween()
	tw.tween_interval(FLIGHT_SECONDS - 3.2)
	for p in _ambience:
		tw.parallel().tween_property(p, "volume_db", p.volume_db - 16.0, 3.2).set_delay(FLIGHT_SECONDS - 3.2)
	# the window's warm light fills the view over the last moments of the approach
	var glow := create_tween()
	glow.tween_interval(FLIGHT_SECONDS - 1.7)
	glow.tween_property(_glow, "modulate:a", 1.0, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	# R001.1: holding Space skips the whole introduction (this flight and the opening)
	var prompt := SkipPrompt.new()
	add_child(prompt)
	var state := {"flying": true, "skip": false}
	prompt.skipped.connect(func(): state["skip"] = true)
	(func():
		await lake.fly_into_cabin(FLIGHT_SECONDS)
		state["flying"] = false).call()
	while state["flying"] and not state["skip"]:
		await get_tree().process_frame
	if state["skip"]:
		GameSettings.new_game = false
		GameSettings.intro_skipped = true
		var cut := CanvasLayer.new()
		cut.layer = 120
		add_child(cut)
		var black := ColorRect.new()
		black.color = Color.BLACK
		black.set_anchors_preset(Control.PRESET_FULL_RECT)
		black.modulate.a = 0.0
		cut.add_child(black)
		await create_tween().tween_property(black, "modulate:a", 1.0, 0.35).finished
	elif _glow.modulate.a < 1.0:
		await glow.finished
	var scene: PackedScene = ResourceLoader.load_threaded_get(GAME_SCENE) as PackedScene if loading else null
	if scene:
		get_tree().change_scene_to_packed(scene)
	else:
		get_tree().change_scene_to_file(GAME_SCENE)


func quit() -> void:
	if _leaving:
		return
	_leaving = true
	await _fade(0.0, 1.0, 0.8)
	get_tree().quit()


func _fade(from: float, to: float, seconds: float) -> void:
	_black.modulate.a = from
	var tw := create_tween()
	tw.tween_property(_black, "modulate:a", to, seconds).set_trans(Tween.TRANS_SINE)
	var music := MusicDirector.of(get_tree())
	if to > from:
		if music:
			music.stop(seconds)
		for p in _ambience:
			tw.parallel().tween_property(p, "volume_db", p.volume_db - 40.0, seconds)
	await tw.finished
