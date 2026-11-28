extends RefCounted
class_name GameplayRegistry

# Data-driven extension point for .dmod content. Mod scripts remain trusted code
# under PMCS; this registry validates IDs and keeps the base domain authoritative.

var building_definitions: Dictionary = {}
var resource_definitions: Dictionary = {}
var technology_definitions: Dictionary = {}
var registered_by_mod: Dictionary = {}

func register_building(mod_id: String, definition: Dictionary) -> bool:
    var item_id := String(definition.get("id", ""))
    if mod_id.is_empty() or item_id.is_empty() or building_definitions.has(item_id):
        return false
    if float(definition.get("width_tiles", 0.0)) <= 0.0:
        return false
    building_definitions[item_id] = definition.duplicate(true)
    _record(mod_id, "building", item_id)
    return true

func register_resource(mod_id: String, definition: Dictionary) -> bool:
    var item_id := String(definition.get("id", ""))
    if mod_id.is_empty() or item_id.is_empty() or resource_definitions.has(item_id):
        return false
    resource_definitions[item_id] = definition.duplicate(true)
    _record(mod_id, "resource", item_id)
    return true

func register_technology(mod_id: String, definition: Dictionary) -> bool:
    var item_id := String(definition.get("id", ""))
    if mod_id.is_empty() or item_id.is_empty() or technology_definitions.has(item_id):
        return false
    technology_definitions[item_id] = definition.duplicate(true)
    _record(mod_id, "technology", item_id)
    return true

func unregister_mod(mod_id: String) -> void:
    var entries: Array = registered_by_mod.get(mod_id, [])
    for entry in entries:
        match String(entry.get("type", "")):
            "building":
                building_definitions.erase(String(entry.get("id", "")))
            "resource":
                resource_definitions.erase(String(entry.get("id", "")))
            "technology":
                technology_definitions.erase(String(entry.get("id", "")))
    registered_by_mod.erase(mod_id)

func _record(mod_id: String, kind: String, item_id: String) -> void:
    if not registered_by_mod.has(mod_id):
        registered_by_mod[mod_id] = []
    registered_by_mod[mod_id].append({"type": kind, "id": item_id})
