extends SceneTree

## Stacking on the square tile grid: buildings are width x height tile rectangles and
## may rest on flat roofs of buildings that support stacking (Placement + simulation).

const World = preload("res://world/home_world_definition.gd")
const SimulationScript = preload("res://colony/colony_simulation.gd")
const Placement = preload("res://colony/placement.gd")

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    await process_frame
    var sim = SimulationScript.new()
    root.add_child(sim)
    await process_frame
    sim.start_new_game(40721)

    var habitat: Dictionary = _find(sim, "habitat-1")
    var warehouse: Dictionary = _find(sim, "warehouse-1")
    var farm: Dictionary = _find(sim, "farm-1")
    _check(int(habitat.get("height_tiles", 0)) == 4 and int(habitat.get("elevation_tiles", -1)) == 0, "starting buildings carry whole-tile height and sit on the ground")
    _check(bool(habitat.get("supports_stacking", false)) and bool(farm.get("supports_stacking", false)), "flat-roofed building types support stacking")
    var park_definition: Dictionary = sim.building_catalog.get("park", {})
    _check(not bool(park_definition.get("supports_stacking", true)), "open-air buildings do not support stacking")
    for type_name in sim.building_catalog:
        var uniform: Dictionary = sim.building_catalog[type_name]
        _check(float(uniform.get("width_tiles", 0)) == 4.0 and int(uniform.get("height_tiles", 0)) == 4, "%s uses the single uniform 4x4 block size" % type_name)

    var habitat_angle := float(habitat["angle"])
    var warehouse_angle := float(warehouse["angle"])
    var farm_angle := float(farm["angle"])

    # Placement rules (pure functions).
    _check(Placement.can_place(habitat_angle, 4.0, 4.0, 4.0, sim.buildings), "a habitat may rest on the roof of a habitat")
    _check(not Placement.can_place(habitat_angle, 4.0, 4.0, 2.0, sim.buildings), "a building cannot overlap another building's rectangle")
    _check(not Placement.can_place(World.tile_to_angle(-30.0), 4.0, 4.0, 4.0, sim.buildings), "a floating building with nothing below is rejected")
    _check(not Placement.can_place(World.tile_to_angle(-9.5), 4.0, 4.0, 4.0, sim.buildings), "a building overhanging the edge of a roof is rejected")
    _check(Placement.can_place(World.tile_to_angle(-6.0), 4.0, 4.0, 4.0, sim.buildings), "a building may bridge two neighbouring roofs of equal height")
    var open_air: Array = [{"id": "park-x", "type": "park", "angle": World.tile_to_angle(30.0), "width_tiles": 4.0, "height_tiles": 4, "elevation_tiles": 0, "supports_stacking": false}]
    _check(not Placement.can_place(World.tile_to_angle(30.0), 4.0, 4.0, 4.0, open_air), "a building cannot stand on a roof that does not support stacking")
    _check(not Placement.can_place(habitat_angle, 4.0, 4.0, 5.0, sim.buildings), "a stacked building must touch the roof exactly, with no gap")
    _check(Placement.resolve_elevation(habitat_angle, 4.0, 4.0, 4.5, sim.buildings) == 4.0, "tapping a roof selects the roof level")
    _check(Placement.resolve_elevation(World.tile_to_angle(20.0), 4.0, 4.0, 0.5, sim.buildings) == 0.0, "tapping open ground selects the ground level")
    _check(Placement.can_place(World.tile_to_angle(-3.0), 2.0, 3.0, 0.0, []) == true, "empty ground accepts a building")

    # Simulation: building on a roof consumes resources and records the elevation.
    var metal_before := float(sim.get_resource_summary().get("metal", 0.0))
    _check(sim.can_place_at("habitat", habitat_angle, 4), "simulation accepts a habitat stacked on a habitat")
    _check(not sim.can_place_at("habitat", habitat_angle, 5), "simulation rejects a stacked habitat with a gap below it")
    _check(not sim.can_place_at("habitat", farm_angle, 3), "simulation rejects a floating gap above a farm")
    _check(sim.build_at("habitat", habitat_angle, 4), "stacked habitat begins construction")
    _check(float(sim.get_resource_summary().get("metal", 0.0)) < metal_before, "stacked construction pays the real cost")
    var stacked: Dictionary = {}
    for building in sim.buildings:
        if int(building.get("elevation_tiles", 0)) == 4:
            stacked = building
    _check(not stacked.is_empty() and int(stacked.get("elevation_tiles", 0)) == 4, "stacked building stores its elevation in tiles")
    _check(sim.can_place_at("habitat", habitat_angle, 8), "a third level can rest on the second one")
    _check(not sim.can_place_at("habitat", habitat_angle, 16), "buildings cannot rise above the height limit")
    _check(not sim.build_at("habitat", habitat_angle, 4), "the same roof cannot be built on twice")

    # Removal rules.
    _check(not sim.demolish_building("habitat-1"), "a building carrying another one cannot be demolished")
    _check(sim.message.contains("on top"), "the player is told to clear the buildings on top first")
    _check(not sim.relocate_building("habitat-1", World.tile_to_angle(-20.0)), "a building carrying another one cannot be moved")
    _check(sim.cancel_construction(String(stacked.get("id", ""))), "an unfinished stacked building can be cancelled")
    _check(Placement.dependents_of(_find(sim, "habitat-1"), sim.buildings).is_empty(), "cancelling removes the dependent")

    # A completed stacked pair for save checks.
    _check(sim.build_at("clinic", warehouse_angle, 4), "a clinic can be stacked on a warehouse roof")
    var snapshot: Dictionary = sim.get_snapshot()
    _check(int(snapshot.get("schema_version", 0)) == 7, "snapshot uses the elevation-aware schema")
    var saved_elevations: Array[int] = []
    for saved in snapshot.get("buildings", []):
        saved_elevations.append(int(saved.get("elevation_tiles", 0)))
    _check(saved_elevations.has(4), "snapshot stores building elevations")

    var copy = SimulationScript.new()
    root.add_child(copy)
    await process_frame
    _check(copy.restore_snapshot(snapshot.duplicate(true)), "snapshot with stacked buildings restores")
    _check(_elevations(copy) == _elevations(sim), "save/load preserves building elevations")
    _check(Placement.layout_is_valid(copy.buildings), "restored layout is a valid supported layout")

    # Legacy saves had no elevation or height: everything lands on the ground.
    var legacy: Dictionary = sim.get_snapshot()
    legacy["schema_version"] = 5
    var legacy_buildings: Array = []
    for entry in legacy.get("buildings", []):
        var plain: Dictionary = entry.duplicate(true)
        if int(plain.get("elevation_tiles", 0)) == 0:
            plain.erase("elevation_tiles")
            plain.erase("height_tiles")
            plain.erase("supports_stacking")
            legacy_buildings.append(plain)
    legacy["buildings"] = legacy_buildings
    var old_sim = SimulationScript.new()
    root.add_child(old_sim)
    await process_frame
    _check(old_sim.restore_snapshot(legacy), "a save made before stacking still loads")
    var all_ground := true
    var all_tall := true
    for building in old_sim.buildings:
        all_ground = all_ground and int(building.get("elevation_tiles", -1)) == 0
        all_tall = all_tall and int(building.get("height_tiles", 0)) >= 1
    _check(all_ground and all_tall, "legacy buildings are placed on the ground and take their height from the catalogue")

    # A corrupt save with a floating building is refused.
    var corrupt: Dictionary = sim.get_snapshot()
    var tampered: Array = []
    for entry in corrupt.get("buildings", []):
        var edited: Dictionary = entry.duplicate(true)
        if String(edited.get("id", "")) == "farm-1":
            edited["elevation_tiles"] = 6
        tampered.append(edited)
    corrupt["buildings"] = tampered
    var strict = SimulationScript.new()
    root.add_child(strict)
    await process_frame
    _check(not strict.restore_snapshot(corrupt), "a save with a floating building is rejected")

    if failures.is_empty():
        print("STACKING_SMOKE: PASS — %d assertions" % checks)
        quit(0)
    else:
        for failure in failures:
            push_error(failure)
        push_error("STACKING_SMOKE: %d / %d checks failed" % [failures.size(), checks])
        quit(1)


func _find(sim, building_id: String) -> Dictionary:
    for building in sim.buildings:
        if String(building.get("id", "")) == building_id:
            return building
    return {}


func _elevations(sim) -> Dictionary:
    var result: Dictionary = {}
    for building in sim.buildings:
        result[String(building.get("id", ""))] = int(building.get("elevation_tiles", 0))
    return result


func _check(condition: bool, description: String) -> void:
    checks += 1
    if not condition:
        failures.append(description)
