extends MemoryModule
## TEMPLATE - copy this folder to src/memories/<your_memory>/ (a name without a leading
## "_"), rename the files, give memory_XXXX.tres a unique id and point its scene_path at
## your scene. That is all the registration there is: the game finds every
## MemoryDefinition under src/memories/ at start-up. Add the id to an elevation's
## door_memories (src/hall/elevations/elevation_N.tres) to put it behind a door.
##
## Rules (docs/MEMORY_MODULES.md): read [member context], build and run your own
## environment and puzzle, keep your own state, and end the visit with pass_memory(),
## fail_memory() or abandon() - never touch the hallway, items, stress, progression or
## other memories, and never kill Claire. Everything you create under this node is freed
## when the visit ends; sounds started with loop_sound() are stopped for you.


func _on_begin() -> void:
	# 1. the environment (here a plain room from the kit; any scene content works too)
	MemoryKit.environment(self)
	MemoryKit.room(self, Vector3(-2, 0, -2), Vector3(2, 2.6, 2))
	MemoryKit.lamp(self, Vector3(0, 2.2, 0), Color(1.0, 0.85, 0.7), 1.0, 5.0)
	# 2. the puzzle: one usable thing that passes the memory
	var orb := MemoryKit.sphere(self, Vector3(0, 1.0, -1.2), 0.08, MemoryKit.flat(Color.WHITE, 0.3, 0.0, Color(0.7, 0.8, 1.0), 4.0))
	var it := MemoryKit.usable(self, Vector3(0, 1.0, -1.2), Vector3(0.4, 0.4, 0.4), "Touch the light", [orb])
	it.used.connect(func(_by):
		# any result fields are optional: items, grant_access, recovered, clues, stress_delta, elevation_change
		pass_memory({"items": context.setting("items", []), "recovered": ["template_fragment"]}))
	# 3. a way out (walking into it abandons the memory)
	var out := MemoryKit.portal(self, Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, 1.8)))
	out.set_intensity(0.5)
	out.entered.connect(abandon)
