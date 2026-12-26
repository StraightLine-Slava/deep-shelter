extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var definition: BunkerDef = load("res://data/bunker/dispatch.res" if "--dispatch" in OS.get_cmdline_user_args() else "res://data/bunker/world.tres") as BunkerDef
	var issues: PackedStringArray = BunkerValidator.validate(definition)
	if not issues.is_empty():
		printerr("\n".join(issues))
		quit(1)
		return
	var counts: Dictionary = {"types": definition.catalog.items.size(), "rooms": definition.rooms.size(), "required": definition.required_items, "robots": definition.collectible_count, "lore": definition.lore_count}
	if "--playthrough" in OS.get_cmdline_user_args():
		var model: BunkerOrganizingSession = BunkerOrganizingSession.new(20)
		for room: BunkerRoomDef in definition.rooms:
			for section: ShelfSectionDef in room.room.sections:
				if not model.register_section(section):
					quit(1)
					return
			var items: Dictionary[int, ItemDef] = room.instance_definitions()
			for id: int in items:
				if not model.register_item(id, items[id]):
					quit(1)
					return
		var bunker: BunkerSession = BunkerSession.new()
		issues = bunker.configure(model, definition.rooms, definition.progression_catalog, definition.destinations)
		if not issues.is_empty():
			printerr("\n".join(issues))
			quit(1)
			return
		if not definition.destinations.is_empty():
			var foreign: int = 0
			var across: int = 0
			var sources: Dictionary = {}
			for room: BunkerRoomDef in definition.rooms:
				var targets: Dictionary = {}
				for id: int in room.instance_definitions():
					if not model.item_rooms.has(id):
						continue
					var target: StringName = model.item_rooms[id]
					targets[target] = true
					foreign += int(target != room.room.id)
					across += int(room.floor_index != bunker.room_defs[target].floor_index)
				sources[room.room.id] = targets.size()
				if targets.size() != definition.rooms.size():
					printerr("Missing room in mixed supplies at ", room.room.id)
					quit(1)
					return
			counts["destinations_by_spawn"] = sources
			counts["other_room"] = foreign
			counts["other_floor"] = across
		for id: int in model.item_rooms:
			if not model.pickup(id).succeeded() or not bunker.record_pickup(id):
				printerr("Failed pickup ", id)
				quit(1)
				return
			var placed: bool = false
			for section: StringName in bunker.rooms[model.item_rooms[id]].sections:
				var result: InteractionResult = model.place_next(section)
				if result.succeeded():
					placed = bunker.record_placement(section, id)
					break
			if not placed:
				printerr("No authored slot for item ", id)
				quit(1)
				return
		if not bunker.enter_daylight() or model.completed_sections != model.sections.size():
			printerr("Required-only playthrough did not unlock the complete bunker")
			quit(1)
			return
		counts["earned_stars"] = bunker.progression.earned
		counts["placed"] = model.placed_count
		counts["sections"] = model.completed_sections
		for id: int in bunker.optional_ids:
			if not bunker.discover_optional(id):
				quit(1)
				return
		if model.conserved_count() != model.instances.size() or not model.world.is_empty() or bunker.progression.collectibles.size() != definition.collectible_count or bunker.progression.lore.size() != definition.lore_count:
			printerr("Optional archive/conservation failed")
			quit(1)
			return
		counts["conserved"] = model.conserved_count()
	DirAccess.make_dir_recursive_absolute("res://.artifacts/m5")
	var report: FileAccess = FileAccess.open("res://.artifacts/m5/content.json", FileAccess.WRITE)
	report.store_string(JSON.stringify(counts, "\t"))
	report.close()
	print("BUNKER_CONTENT_OK ", JSON.stringify(counts))
	quit()
