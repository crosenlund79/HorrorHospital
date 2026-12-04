class_name AssetResolver
extends RefCounted
## Resolves logical asset names to user overrides or packaged template_ fallbacks.
##
## Contract: assets/README.md. Overrides live in <override_root>/audio/<name>.ogg and
## <override_root>/graphics/<name>.png, are loaded at runtime (never imported) and
## cached for the session. Missing or invalid overrides fall back to
## res://assets/<kind>/template_<name>.<ext>.

const AUDIO_FALLBACK_DIR := "res://assets/audio/"
const GRAPHICS_FALLBACK_DIR := "res://assets/graphics/"
const FALLBACK_PREFIX := "template_"
const AUDIO_FALLBACK_EXTS: PackedStringArray = ["ogg", "wav"]
const GRAPHICS_FALLBACK_EXTS: PackedStringArray = ["png", "jpg"]

static var _shared: AssetResolver

var override_root: String
var _cache: Dictionary = {}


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
	var path := override_root.path_join("audio").path_join(logical_name + ".ogg")
	if not FileAccess.file_exists(path):
		return null
	var stream := AudioStreamOggVorbis.load_from_file(path)
	if stream == null or stream.get_length() <= 0.0:
		push_warning("AssetResolver: invalid audio override '%s', using fallback" % path)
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
