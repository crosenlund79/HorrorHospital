class_name AssetResolver
extends RefCounted
## Resolves logical asset names to user overrides or packaged template_ fallbacks.
##
## Contract: assets/README.md. Overrides live in <override_root>/audio/<name>.ogg|.wav|.mp3
## and <override_root>/graphics/<name>.png, are loaded at runtime (never imported) and
## cached for the session. Missing or invalid overrides fall back to
## res://assets/<kind>/template_<name>.<ext>.
##
## Variation sets ([method get_audio_set]): a logical sound "door_open" is any of
## door_open.<ext> and door_open_<n>.<ext>. A numbered override replaces the packaged
## variation with the same number and adds new numbers; an un-numbered override
## replaces the whole packaged set. Any number of variations works, including one.

const AUDIO_FALLBACK_DIR := "res://assets/audio/"
## Packaged audio delivered by the user (plain logical names, no template_ prefix). It
## ranks above the template_ defaults and below custom/ overrides.
const AUDIO_DELIVERED_DIR := "res://assets/audio/_inbox/"
const GRAPHICS_FALLBACK_DIR := "res://assets/graphics/"
const FALLBACK_PREFIX := "template_"
const AUDIO_FALLBACK_EXTS: PackedStringArray = ["ogg", "wav", "mp3"]
## Runtime-loadable override formats, in order of preference for the same name.
const AUDIO_OVERRIDE_EXTS: PackedStringArray = ["ogg", "wav", "mp3"]
const GRAPHICS_FALLBACK_EXTS: PackedStringArray = ["png", "jpg"]

static var _shared: AssetResolver

var override_root: String
var _cache: Dictionary = {}
var _override_audio_files: Variant = null   # PackedStringArray, listed once
var _fallback_audio_files: Variant = null
var _delivered_audio_files: Variant = null


func _init(p_override_root: String = "") -> void:
	override_root = p_override_root if p_override_root != "" else default_override_root()


## Single shared instance using the default override root.
static func shared() -> AssetResolver:
	if _shared == null:
		_shared = AssetResolver.new()
	return _shared


## Editor/dev: the project's custom/ folder. Exported game: custom/ next to the executable.
static func default_override_root() -> String:
	if OS.has_feature("editor") or not OS.has_feature("template"):
		return ProjectSettings.globalize_path("res://custom")
	return OS.get_executable_path().get_base_dir().path_join("custom")


func get_audio(logical_name: String) -> AudioStream:
	var key := "audio:" + logical_name
	if _cache.has(key):
		return _cache[key]
	var stream: AudioStream = _load_audio_override(logical_name)
	if stream == null:
		stream = _load_fallback(AUDIO_FALLBACK_DIR, logical_name, AUDIO_FALLBACK_EXTS) as AudioStream
	if stream == null:
		push_warning("AssetResolver: no audio for '%s'" % logical_name)
	_cache[key] = stream
	return stream


## Every variation of a logical sound (see the class description), ordered by number.
## Empty when nothing exists; callers then stay silent.
func get_audio_set(logical_name: String) -> Array[AudioStream]:
	var key := "audioset:" + logical_name
	if _cache.has(key):
		return _cache[key]
	var picked := {}    # variation key ("" or "<n>") -> stream
	var custom := {}
	for f in _variation_files(_override_files(), logical_name, ""):
		var s := _load_audio_file(override_root.path_join("audio").path_join(f))
		if s != null:
			custom[_variation_key(f, logical_name, "")] = s
	var delivered := {}
	if not custom.has(""):
		for f in _variation_files(_delivered_files(), logical_name, ""):
			var r = load(AUDIO_DELIVERED_DIR + f)
			if r is AudioStream:
				delivered[_variation_key(f, logical_name, "")] = r
	if not custom.has("") and not delivered.has(""):
		for f in _variation_files(_fallback_files(), logical_name, FALLBACK_PREFIX):
			var k := _variation_key(f, logical_name, FALLBACK_PREFIX)
			if not picked.has(k):
				var r = load(AUDIO_FALLBACK_DIR + f)
				if r is AudioStream:
					picked[k] = r
	for k in delivered:
		picked[k] = delivered[k]
	for k in custom:
		picked[k] = custom[k]
	var keys := picked.keys()
	keys.sort_custom(func(a, b): return (int(a) if a != "" else -1) < (int(b) if b != "" else -1))
	var out: Array[AudioStream] = []
	for k in keys:
		out.append(picked[k])
	_cache[key] = out
	return out


## Files in [param files] that are variations of [param logical_name] (with prefix).
static func _variation_files(files: PackedStringArray, logical_name: String, prefix: String) -> PackedStringArray:
	var out := PackedStringArray()
	var seen := {}
	var base := prefix + logical_name
	for f in files:
		var ext := f.get_extension().to_lower()
		if not AUDIO_OVERRIDE_EXTS.has(ext):
			continue
		var stem := f.get_basename()
		var ok := stem == base
		if not ok and stem.begins_with(base + "_"):
			ok = stem.substr(base.length() + 1).is_valid_int()
		if ok and not seen.has(stem):
			seen[stem] = true
			out.append(f)
	return out


static func _variation_key(file: String, logical_name: String, prefix: String) -> String:
	var stem := file.get_basename()
	var base := prefix + logical_name
	return "" if stem == base else str(int(stem.substr(base.length() + 1)))


func _override_files() -> PackedStringArray:
	if _override_audio_files == null:
		var dir := override_root.path_join("audio")
		var files := DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray()
		# prefer ogg over wav over mp3 when one name exists in several formats
		var by_stem := {}
		for f in files:
			var ext := f.get_extension().to_lower()
			if not AUDIO_OVERRIDE_EXTS.has(ext):
				continue
			var stem := f.get_basename()
			if not by_stem.has(stem) or AUDIO_OVERRIDE_EXTS.find(ext) < AUDIO_OVERRIDE_EXTS.find(by_stem[stem].get_extension().to_lower()):
				by_stem[stem] = f
		_override_audio_files = PackedStringArray(by_stem.values())
	return _override_audio_files


func _delivered_files() -> PackedStringArray:
	if _delivered_audio_files == null:
		var out := PackedStringArray()
		if DirAccess.dir_exists_absolute(AUDIO_DELIVERED_DIR):
			for f in DirAccess.get_files_at(AUDIO_DELIVERED_DIR):
				var name := f.trim_suffix(".import").trim_suffix(".remap")
				if not out.has(name):
					out.append(name)
		_delivered_audio_files = out
	return _delivered_audio_files


func _fallback_files() -> PackedStringArray:
	if _fallback_audio_files == null:
		var out := PackedStringArray()
		# exported packs list "x.ogg.import"/"x.remap" entries, not the source files
		for f in DirAccess.get_files_at(AUDIO_FALLBACK_DIR):
			var name := f.trim_suffix(".import").trim_suffix(".remap")
			if name.begins_with(FALLBACK_PREFIX) and not out.has(name):
				out.append(name)
		_fallback_audio_files = out
	return _fallback_audio_files


func get_texture(logical_name: String) -> Texture2D:
	var key := "graphics:" + logical_name
	if _cache.has(key):
		return _cache[key]
	var tex: Texture2D = _load_texture_override(logical_name)
	if tex == null:
		tex = _load_fallback(GRAPHICS_FALLBACK_DIR, logical_name, GRAPHICS_FALLBACK_EXTS) as Texture2D
	if tex == null:
		push_warning("AssetResolver: no texture for '%s'" % logical_name)
	_cache[key] = tex
	return tex


## Returns the override texture for a logical name, or null when none exists/decodes.
## Used to swap template_ textures that are referenced directly by imported materials.
func get_texture_override(logical_name: String) -> Texture2D:
	var key := "graphics_override:" + logical_name
	if _cache.has(key):
		return _cache[key]
	var tex := _load_texture_override(logical_name)
	_cache[key] = tex
	return tex


static func logical_name_from_path(resource_path: String) -> String:
	var base := resource_path.get_file().get_basename()
	if base.begins_with(FALLBACK_PREFIX):
		return base.substr(FALLBACK_PREFIX.length())
	return ""


func _load_audio_override(logical_name: String) -> AudioStream:
	for ext in AUDIO_OVERRIDE_EXTS:
		var path := override_root.path_join("audio").path_join(logical_name + "." + ext)
		if FileAccess.file_exists(path):
			var s := _load_audio_file(path)
			if s != null:
				return s
	return null


## Runtime decode of an OGG Vorbis, WAV or MP3 file; null (with a warning) when invalid.
static func _load_audio_file(path: String) -> AudioStream:
	var stream: AudioStream = null
	match path.get_extension().to_lower():
		"ogg":
			stream = AudioStreamOggVorbis.load_from_file(path)
		"wav":
			stream = AudioStreamWAV.load_from_file(path)
		"mp3":
			stream = AudioStreamMP3.load_from_file(path)
	if stream == null or stream.get_length() <= 0.0:
		push_warning("AssetResolver: invalid audio override '%s', ignored" % path)
		return null
	return stream


func _load_texture_override(logical_name: String) -> Texture2D:
	var path := override_root.path_join("graphics").path_join(logical_name + ".png")
	if not FileAccess.file_exists(path):
		return null
	var img := Image.new()
	if img.load(path) != OK or img.is_empty():
		push_warning("AssetResolver: invalid graphics override '%s', using fallback" % path)
		return null
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _load_fallback(dir: String, logical_name: String, exts: PackedStringArray) -> Resource:
	for ext in exts:
		var path := dir + FALLBACK_PREFIX + logical_name + "." + ext
		if ResourceLoader.exists(path):
			return load(path)
	return null
