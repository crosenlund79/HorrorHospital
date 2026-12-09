class_name MemoryRegistry
extends RefCounted
## All registered memories (R001): every [MemoryDefinition] `.tres` found under
## [constant ROOT] (folders whose name starts with "_", such as the template, are skipped).
## Registering a memory = adding its folder; nothing else needs changing. Only the small
## definition resources are loaded here, never the scenes.

const ROOT := "res://src/memories/"

var _by_id: Dictionary = {}     # int -> MemoryDefinition


func _init(root := ROOT) -> void:
	_scan(root, 0)


func _scan(dir: String, depth: int) -> void:
	if depth > 4:
		return
	for entry in ResourceLoader.list_directory(dir):
		if entry.ends_with("/"):
			if not entry.begins_with("_"):
				_scan(dir + entry, depth + 1)
		elif entry.ends_with(".tres") or entry.ends_with(".res"):
			var res := ResourceLoader.load(dir + entry)
			if res is MemoryDefinition:
				register(res as MemoryDefinition)


## Adds (or replaces) a definition. Duplicate IDs are reported.
func register(def: MemoryDefinition) -> void:
	if def.id <= 0:
		push_warning("MemoryRegistry: %s has no id" % def.resource_path)
		return
	if _by_id.has(def.id) and _by_id[def.id] != def:
		push_warning("MemoryRegistry: duplicate memory id #%d (%s)" % [def.id, def.resource_path])
	_by_id[def.id] = def


func get_definition(id: int) -> MemoryDefinition:
	return _by_id.get(id)


func has(id: int) -> bool:
	return _by_id.has(id)


func ids() -> Array[int]:
	var out: Array[int] = []
	for k in _by_id:
		out.append(int(k))
	out.sort()
	return out


func on_elevation(elevation: int) -> Array[int]:
	var out: Array[int] = []
	for id in ids():
		if (_by_id[id] as MemoryDefinition).elevation == elevation:
			out.append(id)
	return out


func size() -> int:
	return _by_id.size()
