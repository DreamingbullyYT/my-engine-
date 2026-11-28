extends RefCounted
class_name UndergroundGrid

const World = preload("res://world/home_world_definition.gd")
const SNAPSHOT_SCHEMA := 1

var surface_cell_arc_length := 12.0
var depth_cell_units := 12.0
var max_depth_cells := 512
var _world_seed := 40721
var _entrances: Dictionary = {}
var _cells: Dictionary = {}

func configure(configuration: Dictionary) -> void:
    surface_cell_arc_length = maxf(1.0, float(configuration.get("surface_cell_arc_length", World.TILE_ARC_LENGTH)))
    depth_cell_units = maxf(1.0, float(configuration.get("underground_cell_depth", World.TILE_ARC_LENGTH)))
    max_depth_cells = maxi(1, int(configuration.get("max_depth_cells", 512)))

func reset(world_seed: int) -> void:
    _world_seed = world_seed
    _entrances.clear()
    _cells.clear()

func sector_for_angle(angle: float) -> int:
    var arc_offset := (angle - World.CITY_CENTER_ANGLE) * World.RADIUS
    return _normalize_sector(int(round(arc_offset / surface_cell_arc_length)))

func create_surface_entrance(sector: int, shaft_id: String) -> bool:
    var normalized := _normalize_sector(sector)
    var key := str(normalized)
    if shaft_id.is_empty() or _entrances.has(key):
        return false
    _entrances[key] = {"sector": normalized, "shaft_id": shaft_id, "created": true}
    return true

func remove_surface_entrance(sector: int, shaft_id: String) -> bool:
    var normalized := _normalize_sector(sector)
    var key := str(normalized)
    if not _entrances.has(key):
        return false
    if String(_entrances[key].get("shaft_id", "")) != shaft_id:
        return false
    _entrances.erase(key)
    return true

func has_surface_entrance(sector: int, shaft_id: String = "") -> bool:
    var key := str(_normalize_sector(sector))
    if not _entrances.has(key):
        return false
    return shaft_id.is_empty() or String(_entrances[key].get("shaft_id", "")) == shaft_id

func has_entrance(sector: int) -> bool:
    return _entrances.has(str(_normalize_sector(sector)))

func can_excavate(sector: int, depth: int) -> bool:
    var normalized := _normalize_sector(sector)
    if depth < 1 or depth > max_depth_cells:
        return false
    var target_key := _cell_key(normalized, depth)
    if _cells.has(target_key):
        return false
    if depth == 1 and has_entrance(normalized):
        return true
    var reachable: Dictionary = _get_reachable_cells()
    var candidates: Array[Vector2i] = [
        Vector2i(normalized - 1, depth),
        Vector2i(normalized + 1, depth),
        Vector2i(normalized, depth - 1),
        Vector2i(normalized, depth + 1)
    ]
    for candidate in candidates:
        if candidate.y >= 1 and reachable.has(_cell_key(_normalize_sector(candidate.x), candidate.y)):
            return true
    return false

func excavate(sector: int, depth: int) -> Dictionary:
    var normalized := _normalize_sector(sector)
    if not can_excavate(normalized, depth):
        return {"success": false, "reason": "The cell must connect to an entrance or an excavated passage."}
    var key := _cell_key(normalized, depth)
    var deposit := _generate_deposit(normalized, depth)
    var cell := {
        "sector": normalized,
        "depth": depth,
        "excavated": true,
        "deposit_resource": String(deposit.get("resource", "")),
        "deposit_remaining": float(deposit.get("amount", 0.0)),
        "created_seed": _world_seed
    }
    _cells[key] = cell
    return {"success": true, "cell": cell.duplicate(true)}

func extract_deposit(sector: int, depth: int, amount: float) -> Dictionary:
    if amount <= 0.0:
        return {"resource": "", "amount": 0.0, "remaining": 0.0}
    var key := _cell_key(_normalize_sector(sector), depth)
    if not _cells.has(key):
        return {"resource": "", "amount": 0.0, "remaining": 0.0}
    var cell: Dictionary = _cells[key]
    var available := maxf(0.0, float(cell.get("deposit_remaining", 0.0)))
    var taken := minf(available, amount)
    cell["deposit_remaining"] = available - taken
    _cells[key] = cell
    return {
        "resource": String(cell.get("deposit_resource", "")),
        "amount": taken,
        "remaining": float(cell["deposit_remaining"])
    }

func return_deposit(sector: int, depth: int, resource_id: String, amount: float) -> bool:
    if amount <= 0.0:
        return false
    var key := _cell_key(_normalize_sector(sector), depth)
    if not _cells.has(key):
        return false
    var cell: Dictionary = _cells[key]
    if String(cell.get("deposit_resource", "")) != resource_id:
        return false
    cell["deposit_remaining"] = float(cell.get("deposit_remaining", 0.0)) + amount
    _cells[key] = cell
    return true

func get_cell(sector: int, depth: int) -> Dictionary:
    var key := _cell_key(_normalize_sector(sector), depth)
    if not _cells.has(key):
        return {}
    return _cells[key].duplicate(true)

func get_cells_for_view(center_sector: int, half_width: int = 32, max_depth: int = 6) -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    var center := _normalize_sector(center_sector)
    for value in _cells.values():
        var cell: Dictionary = value
        if int(cell.get("depth", 0)) > max_depth:
            continue
        var distance := _sector_distance(center, int(cell.get("sector", 0)))
        if distance <= half_width:
            result.append(cell.duplicate(true))
    result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
        if int(a.get("sector", 0)) == int(b.get("sector", 0)):
            return int(a.get("depth", 0)) < int(b.get("depth", 0))
        return int(a.get("sector", 0)) < int(b.get("sector", 0))
    )
    return result

func get_all_cells() -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    for value in _cells.values():
        result.append(value.duplicate(true))
    return result

func get_entrances() -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    for value in _entrances.values():
        result.append(value.duplicate(true))
    result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
        return int(a.get("sector", 0)) < int(b.get("sector", 0))
    )
    return result

func get_frontier_cells(max_results: int = 48) -> Array[Dictionary]:
    var frontier: Dictionary = {}
    for value in _entrances.values():
        var sector := int(value.get("sector", 0))
        var key := _cell_key(sector, 1)
        if not _cells.has(key):
            frontier[key] = {"sector": sector, "depth": 1}
    var reachable: Dictionary = _get_reachable_cells()
    for key in reachable:
        var cell: Dictionary = _cells[key]
        var sector := int(cell.get("sector", 0))
        var depth := int(cell.get("depth", 0))
        var candidates: Array[Vector2i] = [
            Vector2i(sector - 1, depth),
            Vector2i(sector + 1, depth),
            Vector2i(sector, depth - 1),
            Vector2i(sector, depth + 1)
        ]
        for candidate in candidates:
            if candidate.y < 1 or candidate.y > max_depth_cells:
                continue
            var normalized := _normalize_sector(candidate.x)
            var candidate_key := _cell_key(normalized, candidate.y)
            if not _cells.has(candidate_key):
                frontier[candidate_key] = {"sector": normalized, "depth": candidate.y}
    var result: Array[Dictionary] = []
    for value in frontier.values():
        result.append(value)
    result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
        if int(a.get("depth", 0)) == int(b.get("depth", 0)):
            return int(a.get("sector", 0)) < int(b.get("sector", 0))
        return int(a.get("depth", 0)) < int(b.get("depth", 0))
    )
    if result.size() > max_results:
        result.resize(max_results)
    return result

func get_snapshot() -> Dictionary:
    return {
        "schema_version": SNAPSHOT_SCHEMA,
        "world_seed": _world_seed,
        "surface_cell_arc_length": surface_cell_arc_length,
        "depth_cell_units": depth_cell_units,
        "max_depth_cells": max_depth_cells,
        "entrances": _entrances.duplicate(true),
        "cells": _cells.duplicate(true)
    }

func restore_snapshot(snapshot: Dictionary) -> bool:
    var version := int(snapshot.get("schema_version", 0))
    if version != SNAPSHOT_SCHEMA:
        return false
    var restored_arc := float(snapshot.get("surface_cell_arc_length", surface_cell_arc_length))
    var restored_depth_units := float(snapshot.get("depth_cell_units", depth_cell_units))
    var restored_max_depth := int(snapshot.get("max_depth_cells", max_depth_cells))
    if is_nan(restored_arc) or is_inf(restored_arc) or restored_arc <= 0.0:
        return false
    if is_nan(restored_depth_units) or is_inf(restored_depth_units) or restored_depth_units <= 0.0:
        return false
    if restored_max_depth < 1 or restored_max_depth > 100000:
        return false
    surface_cell_arc_length = restored_arc
    depth_cell_units = restored_depth_units
    max_depth_cells = restored_max_depth
    var restored_entrances: Variant = snapshot.get("entrances", {})
    var restored_cells: Variant = snapshot.get("cells", {})
    if not (restored_entrances is Dictionary) or not (restored_cells is Dictionary):
        return false
    var validated_entrances: Dictionary = {}
    for key in restored_entrances:
        var entrance: Variant = restored_entrances[key]
        if not (entrance is Dictionary):
            return false
        var sector := _normalize_sector(int(entrance.get("sector", 0)))
        var shaft_id := String(entrance.get("shaft_id", ""))
        if shaft_id.is_empty():
            return false
        validated_entrances[str(sector)] = {"sector": sector, "shaft_id": shaft_id, "created": true}
    var validated_cells: Dictionary = {}
    for key in restored_cells:
        var cell: Variant = restored_cells[key]
        if not (cell is Dictionary):
            return false
        var sector := _normalize_sector(int(cell.get("sector", 0)))
        var depth := int(cell.get("depth", 0))
        if depth < 1 or depth > max_depth_cells or not bool(cell.get("excavated", false)):
            return false
        if String(key) != _cell_key(sector, depth):
            return false
        var resource_id := String(cell.get("deposit_resource", ""))
        if not resource_id.is_empty() and not ["ore", "stone", "metal"].has(resource_id):
            return false
        var remaining := float(cell.get("deposit_remaining", 0.0))
        if is_nan(remaining) or is_inf(remaining) or remaining < 0.0 or remaining > 1000000000.0:
            return false
        validated_cells[_cell_key(sector, depth)] = {
            "sector": sector,
            "depth": depth,
            "excavated": true,
            "deposit_resource": resource_id,
            "deposit_remaining": remaining,
            "created_seed": int(cell.get("created_seed", snapshot.get("world_seed", 0)))
        }
    for value in validated_cells.values():
        var cell: Dictionary = value
        var depth := int(cell.get("depth", 0))
        if depth > 1 and not _has_neighbor_in(validated_cells, int(cell.get("sector", 0)), depth):
            return false
    _world_seed = int(snapshot.get("world_seed", 40721))
    _entrances = validated_entrances
    _cells = validated_cells
    return true

func _has_neighbor_in(cells: Dictionary, sector: int, depth: int) -> bool:
    var candidates: Array[Vector2i] = [
        Vector2i(sector - 1, depth),
        Vector2i(sector + 1, depth),
        Vector2i(sector, depth - 1),
        Vector2i(sector, depth + 1)
    ]
    for candidate in candidates:
        if candidate.y >= 1 and cells.has(_cell_key(_normalize_sector(candidate.x), candidate.y)):
            return true
    return false

func _get_reachable_cells() -> Dictionary:
    var reachable: Dictionary = {}
    var queue: Array[String] = []
    for entrance in _entrances.values():
        var sector := int(entrance.get("sector", 0))
        var first_key := _cell_key(sector, 1)
        if _cells.has(first_key) and not reachable.has(first_key):
            reachable[first_key] = true
            queue.append(first_key)
    while not queue.is_empty():
        var current_key: String = queue.pop_front()
        var cell: Dictionary = _cells[current_key]
        var sector := int(cell.get("sector", 0))
        var depth := int(cell.get("depth", 0))
        var candidates: Array[Vector2i] = [
            Vector2i(sector - 1, depth),
            Vector2i(sector + 1, depth),
            Vector2i(sector, depth - 1),
            Vector2i(sector, depth + 1)
        ]
        for candidate in candidates:
            if candidate.y < 1 or candidate.y > max_depth_cells:
                continue
            var candidate_key := _cell_key(_normalize_sector(candidate.x), candidate.y)
            if _cells.has(candidate_key) and not reachable.has(candidate_key):
                reachable[candidate_key] = true
                queue.append(candidate_key)
    return reachable

func _generate_deposit(sector: int, depth: int) -> Dictionary:
    # Deterministic independent channels; deposits are finite and saved on first excavation.
    var ore_roll := _stable_roll(sector, depth, 17) % 100
    var stone_roll := _stable_roll(sector, depth, 41) % 100
    var metal_roll := _stable_roll(sector, depth, 73) % 100
    if ore_roll < 24:
        return {"resource": "ore", "amount": 55.0 + float(_stable_roll(sector, depth, 89) % 146)}
    if metal_roll < 8:
        return {"resource": "metal", "amount": 18.0 + float(_stable_roll(sector, depth, 97) % 43)}
    if stone_roll < 36:
        return {"resource": "stone", "amount": 70.0 + float(_stable_roll(sector, depth, 101) % 181)}
    return {"resource": "", "amount": 0.0}

func _stable_roll(sector: int, depth: int, channel: int) -> int:
    var value := int(posmod(
        int(_world_seed) * 48271
        + int(sector) * 69621
        + int(depth) * 104729
        + channel * 13007,
        2147483647
    ))
    return value

func _cell_key(sector: int, depth: int) -> String:
    return "%d:%d" % [sector, depth]

func _normalize_sector(sector: int) -> int:
    var sector_count := maxi(1, int(round(TAU * World.RADIUS / surface_cell_arc_length)))
    var half := int(sector_count / 2)
    return int(posmod(sector + half, sector_count)) - half

func _sector_distance(a: int, b: int) -> int:
    var sector_count := maxi(1, int(round(TAU * World.RADIUS / surface_cell_arc_length)))
    var direct := absi(a - b)
    return mini(direct, sector_count - direct)
