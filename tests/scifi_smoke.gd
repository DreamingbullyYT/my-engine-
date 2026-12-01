extends SceneTree

## Sci-fi services: shield generators (power, meteor cover, atmosphere), observatories
## (forecast, early warning, detection hook), teleporter pads and shuttle bays (logistics),
## the Airless Frontier scenario and save/load of powered services.

const World = preload("res://world/home_world_definition.gd")
const SimulationScript = preload("res://colony/colony_simulation.gd")
const LogisticsScript = preload("res://colony/logistics_system.gd")
const LedgerScript = preload("res://colony/resource_ledger.gd")

var checks := 0
var failures: Array[String] = []
var _catalog: Dictionary = {}
var _resources: Dictionary = {}


func _initialize() -> void:
    call_deferred("_run")


func _read(path: String) -> Dictionary:
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
    return parsed if parsed is Dictionary else {}


func _run() -> void:
    await process_frame
    _catalog = _read("res://colony/data/buildings.json").get("buildings", {})
    _resources = _read("res://colony/data/resources.json").get("resources", {})
    var techs: Dictionary = _read("res://colony/data/technology.json").get("technologies", {})

    # Data: every new building is a uniform 4x4 stackable block behind a technology.
    var wanted := {"shield_generator": "field_projection", "observatory": "sky_survey", "teleporter": "matter_relay", "shuttle_bay": "shuttle_craft"}
    for building_type in wanted:
        var definition: Dictionary = _catalog.get(building_type, {})
        _check(not definition.is_empty(), "%s is defined" % building_type)
        _check(int(definition.get("width_tiles", 0)) == 4 and int(definition.get("height_tiles", 0)) == 4 and bool(definition.get("supports_stacking", false)), "%s is a stackable 4x4 block" % building_type)
        _check(String(definition.get("requires_tech", "")) == String(wanted[building_type]) and techs.has(String(wanted[building_type])), "%s needs %s" % [building_type, wanted[building_type]])
        _check(building_type in techs[String(wanted[building_type])].get("unlocks", []), "%s unlocks %s" % [wanted[building_type], building_type])
    _check("field_projection" in techs["matter_relay"]["prerequisites"] and "shuttle_craft" in techs["matter_relay"]["prerequisites"], "the matter relay needs both field projection and shuttle craft")
    var locked = await _new_sim(40721)
    _check(not locked.can_build("shield_generator") and not locked.can_build("observatory") and not locked.can_build("teleporter") and not locked.can_build("shuttle_bay"), "the new buildings are locked until researched")

    # Shield: power, cover and meteor reduction.
    var shield_sim = await _new_sim(40721)
    shield_sim._research.unlocked.append("field_projection")
    _check(shield_sim.can_build("shield_generator"), "field projection unlocks the shield generator")
    _check(shield_sim.build_at("shield_generator", World.tile_to_angle(12.0)), "a shield generator can be started next to the settlement")
    var habitat := _find(shield_sim, "habitat-1")
    _check(not shield_sim.is_shielded(habitat), "buildings are not shielded before the generator is finished")
    var energy_start := float(shield_sim.get_resource_summary().get("energy", 0.0))
    for day_index in range(4):
        shield_sim.advance_day()
    var shield := _first_of(shield_sim, "shield_generator")
    _check(bool(shield.get("operational", false)) and bool(shield.get("powered", false)), "the finished shield generator is powered")
    _check(shield_sim.is_shielded(habitat), "a powered shield covers buildings inside its radius")
    _check(is_equal_approx(shield_sim.last_power_draw, 8.0), "the shield draws its daily energy upkeep")
    _check(float(shield_sim.last_consumption.get("energy", 0.0)) >= 8.0, "the daily consumption report includes the shield")
    _check(energy_start > 0.0, "the settlement started with energy")
    var far_building := {"angle": World.tile_to_angle(120.0), "type": "habitat"}
    _check(not shield_sim.is_shielded(far_building) and is_zero_approx(shield_sim.shield_reduction(far_building)), "buildings outside the radius are not covered")
    _check(is_equal_approx(shield_sim.shield_reduction(habitat), 0.8), "covered buildings take 80% less meteor damage")
    shield_sim.trigger_event("meteor_shower")
    var worst_drop := 0.0
    var hit := 0
    for building in shield_sim.buildings:
        var drop := 1.0 - float(building["condition"]) - 0.004
        if drop > 0.01:
            hit += 1
        worst_drop = maxf(worst_drop, drop)
    _check(hit == 2 and worst_drop < 0.06, "a meteor shower under the dome does only light damage (worst %.3f)" % worst_drop)
    _check(shield_sim.last_event_texts.back().contains("shield"), "the event text mentions the shield")
    var bare = await _new_sim(40721)
    bare.trigger_event("meteor_shower")
    var bare_worst := 0.0
    for building in bare.buildings:
        bare_worst = maxf(bare_worst, 1.0 - float(building["condition"]))
    _check(bare_worst > 0.2, "the same meteor shower hurts an unshielded settlement (%.3f)" % bare_worst)

    # An unpowered shield protects nothing and reports itself offline.
    var dark = await _new_sim(40721)
    dark._research.unlocked.append("field_projection")
    dark.build_at("shield_generator", World.tile_to_angle(12.0))
    for day_index in range(4):
        dark.advance_day()
    _check(bool(_first_of(dark, "shield_generator").get("powered", false)), "the shield is powered while energy is available")
    for building in dark.buildings:
        building["inventory"]["energy"] = 0.0
    _first_of(dark, "generator")["operational"] = false
    dark.advance_day()
    _check(not bool(_first_of(dark, "shield_generator").get("powered", true)), "a shield without energy goes offline")
    _check(not dark.is_shielded(_find(dark, "habitat-1")), "an offline shield covers nothing")
    var offline_warning := false
    for warning in dark.last_warnings:
        offline_warning = offline_warning or warning.contains("offline")
    _check(offline_warning, "an offline shield is reported as a bottleneck")
    _check(dark.get_building_report(String(_first_of(dark, "shield_generator")["id"]))["status"].begins_with("No power"), "the building report explains the missing power")

    # Atmosphere: Airless Frontier needs a powered shield over the homes.
    var scenarios: Dictionary = shield_sim.get_scenarios()
    _check(scenarios.has("airless") and String(scenarios["airless"].get("atmosphere", "")) == "none", "the Airless Frontier scenario has no atmosphere")
    var airless = await _new_sim(40721, "airless")
    var report: Dictionary = airless.get_atmosphere_report()
    _check(String(report["id"]) == "none" and is_equal_approx(float(report["exposure"]), 1.0), "the airless scenario reports no atmosphere")
    _check(int(report["shields_total"]) == 1 and int(report["shields_active"]) == 1 and int(report["exposed"]) == 0, "the airless start has one working shield over every home")
    _check(_first_of(airless, "shield_generator") != {}, "the airless start includes a shield generator")
    var steady = await _new_sim(40721, "airless")
    var breached = await _new_sim(40721, "airless")
    _first_of(breached, "shield_generator")["condition"] = 0.2
    steady.advance_day()
    breached.advance_day()
    var breach_report: Dictionary = breached.get_atmosphere_report()
    _check(int(breach_report["exposed"]) == int(breach_report["residents"]) and int(breach_report["exposed"]) > 0, "when the shield fails every resident is exposed")
    _check(float(breached.get_summary().get("happiness", 0.0)) < float(steady.get_summary().get("happiness", 0.0)) - 0.08, "exposure lowers happiness")
    _check(float(breached.citizens[0]["health"]) < float(steady.citizens[0]["health"]), "exposure lowers health")
    var exposure_warning := false
    for warning in breached.last_warnings:
        exposure_warning = exposure_warning or warning.contains("exposed")
    _check(exposure_warning, "exposed residents are reported")
    var safe_warning := false
    for warning in steady.last_warnings:
        safe_warning = safe_warning or warning.contains("exposed")
    _check(not safe_warning and int(steady.get_atmosphere_report()["exposed"]) == 0, "residents under a working shield are safe")
    var normal = await _new_sim(40721)
    normal.advance_day()
    _check(is_zero_approx(float(normal.get_atmosphere_report()["exposure"])) and int(normal.get_atmosphere_report()["exposed"]) == 0, "a breathable planet needs no shield")

    # Observatory: forecast, early warning and the detection hook.
    var sky = await _new_sim(40721)
    _check(sky.observatory_forecast_days() == 0 and sky.get_event_forecast().is_empty(), "without an observatory there is no forecast")
    sky._research.unlocked.append("sky_survey")
    _check(sky.build_at("observatory", World.tile_to_angle(12.0)), "an observatory can be started once unlocked")
    for day_index in range(4):
        sky.advance_day()
    var observatory := _first_of(sky, "observatory")
    _check(bool(observatory.get("operational", false)) and int(observatory.get("workers", 0)) > 0, "the finished observatory is staffed")
    _check(sky.observatory_forecast_days() == 4, "a staffed observatory sees four days ahead")
    sky._events.base_daily_chance = 100.0
    var rate := float(sky._progression.scenario().get("event_rate", 1.0))
    var forecast: Array[Dictionary] = sky.get_event_forecast()
    _check(forecast.size() == 4, "with an event every day the forecast lists four days")
    var forecast_matches := true
    for entry in forecast:
        forecast_matches = forecast_matches and String(entry["id"]) == sky._events.roll(sky.world_seed, sky.day + int(entry["in_days"]), rate) and int(entry["day"]) == sky.day + int(entry["in_days"])
    _check(forecast_matches, "forecast entries match the deterministic event rolls")
    var predicted := String(forecast[0]["id"])
    sky.advance_day()
    sky._events.base_daily_chance = 0.0
    _check(String(sky.get_event_log().back()["id"]) == predicted, "tomorrow's forecast event is the one that happens")
    var coverage: Array[Dictionary] = sky.get_detection_coverage()
    _check(coverage.size() == 1 and float(coverage[0]["radius_tiles"]) == 60.0, "the observatory publishes its detection range")
    _check(sky.get_detected_threats().is_empty(), "nothing can be detected yet: no enemies exist")
    var staffless: Dictionary = _first_of(sky, "observatory")
    staffless["workers"] = 0
    _check(sky.observatory_forecast_days() == 0 and sky.get_detection_coverage().is_empty(), "an unstaffed observatory sees nothing")
    staffless["workers"] = 2
    _check(is_equal_approx(sky.observatory_warning_reduction(), 0.4), "early warning softens meteor damage by 40%")
    var before: Dictionary = {}
    for building in sky.buildings:
        before[String(building["id"])] = float(building["condition"])
    sky.trigger_event("meteor_shower")
    var warned_worst := 0.0
    for building in sky.buildings:
        warned_worst = maxf(warned_worst, float(before[String(building["id"])]) - float(building["condition"]))
    _check(warned_worst > 0.13 and warned_worst < 0.16, "a forewarned meteor shower does 15%% damage (%.3f)" % warned_worst)
    _check(sky.last_event_texts.back().contains("observatory"), "the event text credits the observatory")

    # Teleporter pads: same-day freight between two powered pads.
    var catalog := _catalog
    var linked := _teleport_trial(catalog, true, true, 2.0, 78.0)
    _check(is_equal_approx(float(linked["teleported"]), 30.0) and int(linked["shipments"]) == 0 and is_equal_approx(float(linked["stored"]), 30.0), "goods between two powered pads arrive the same day")
    var no_power := _teleport_trial(catalog, false, true, 2.0, 78.0)
    _check(is_zero_approx(float(no_power["teleported"])) and int(no_power["shipments"]) > 0, "unpowered pads move nothing")
    var one_pad := _teleport_trial(catalog, true, false, 2.0, 78.0)
    _check(is_zero_approx(float(one_pad["teleported"])) and int(one_pad["shipments"]) > 0, "a single pad has nobody to link to")
    var out_of_reach := _teleport_trial(catalog, true, true, 30.0, 78.0)
    _check(is_zero_approx(float(out_of_reach["teleported"])), "pads only link buildings within their radius")

    # Shuttle bays: capacity and speed for staffed, powered bays, capped at two.
    var system = _logistics(catalog)
    var warehouse := _plain("w", "warehouse", 0.0, {"is_storage": true})
    var base_capacity: float = system.haul_capacity([warehouse], "district-1")
    var base_speed: float = system.travel_speed([warehouse], "district-1")
    var bay_a := _plain("bay-a", "shuttle_bay", 4.0, {"worker_slots": 2, "workers": 2, "powered": true})
    _check(is_equal_approx(system.haul_capacity([warehouse, bay_a], "district-1"), base_capacity + 90.0), "a working shuttle bay adds 90 haul capacity")
    _check(is_equal_approx(system.travel_speed([warehouse, bay_a], "district-1"), base_speed * 1.5), "a working shuttle bay speeds freight up by half")
    var idle := _plain("bay-b", "shuttle_bay", 8.0, {"worker_slots": 2, "workers": 0, "powered": true})
    var unpowered := _plain("bay-c", "shuttle_bay", 12.0, {"worker_slots": 2, "workers": 2, "powered": false})
    _check(is_equal_approx(system.haul_capacity([warehouse, idle, unpowered], "district-1"), base_capacity), "unstaffed or unpowered bays add nothing")
    var bay_d := _plain("bay-d", "shuttle_bay", 16.0, {"worker_slots": 2, "workers": 2, "powered": true})
    var bay_e := _plain("bay-e", "shuttle_bay", 20.0, {"worker_slots": 2, "workers": 2, "powered": true})
    _check(is_equal_approx(system.haul_capacity([warehouse, bay_a, bay_d, bay_e], "district-1"), base_capacity + 180.0), "only two bays count")
    _check(is_equal_approx(system.travel_speed([warehouse, bay_a, bay_d, bay_e], "district-1"), base_speed * 2.0), "two bays double the speed")

    # Power day end to end: a bay in a real settlement draws its energy and joins the haul capacity.
    var fleet = await _new_sim(40721)
    fleet._research.unlocked.append("shuttle_craft")
    fleet._research.unlocked.append("field_projection")
    _check(fleet.build_at("shuttle_bay", World.tile_to_angle(12.0)), "a shuttle bay can be started")
    _check(fleet.build_at("shield_generator", World.tile_to_angle(16.0)), "a second service block can sit beside it")
    for day_index in range(5):
        fleet.advance_day()
    _check(is_equal_approx(fleet.last_power_draw, 12.0), "the shield (8) and the shuttle bay (4) draw 12 energy a day")
    var logistics_report: Dictionary = fleet.get_logistics_report()
    var capacity_now := float(logistics_report["districts"]["district-1"]["capacity"])
    _check(capacity_now >= 40.0 + 40.0 + 90.0, "the real settlement counts the shuttle bay (%.0f)" % capacity_now)

    # Goals for the new buildings.
    var goal_done := false
    sky.evaluate_progress()
    for row in sky.get_progress_report()["objectives"]:
        if String(row["id"]) == "sky_watch":
            goal_done = bool(row["done"])
    _check(goal_done, "building an observatory completes the sky-watch goal")

    # Save / load keeps powered services, the scenario and the dome.
    var saved: Dictionary = airless.get_snapshot()
    _check(int(saved["schema_version"]) == 7, "sci-fi services keep save schema 7")
    var loaded = await _new_sim(1)
    _check(loaded.restore_snapshot(saved.duplicate(true)), "an airless save restores")
    _check(String(loaded.get_progress_report()["scenario"]["id"]) == "airless", "the scenario survives save/load")
    _check(int(loaded.get_atmosphere_report()["shields_active"]) == 1 and int(loaded.get_atmosphere_report()["exposed"]) == 0, "the shield still covers the homes after loading")
    _check(bool(_first_of(loaded, "shield_generator").get("powered", false)), "the powered flag survives save/load")

    # A long airless run: the shield keeps the city alive and every stock stays sane.
    var long_run = await _new_sim(40721, "airless")
    long_run._events.base_daily_chance = 0.0
    for day_index in range(60):
        long_run.advance_day()
    _check(bool(_first_of(long_run, "shield_generator").get("powered", false)) and int(long_run.get_atmosphere_report()["exposed"]) == 0, "the shield is still up after 60 days")
    var finite := true
    for resource_id in long_run.get_resource_summary():
        var amount := float(long_run.get_resource_summary()[resource_id])
        finite = finite and amount >= 0.0 and not is_nan(amount) and not is_inf(amount)
    _check(finite, "stocks stay finite and non-negative over 60 airless days")

    if failures.is_empty():
        print("SCIFI_SMOKE: PASS — %d assertions" % checks)
        quit(0)
    else:
        for failure in failures:
            push_error(failure)
        push_error("SCIFI_SMOKE: %d / %d checks failed" % [failures.size(), checks])
        quit(1)


func _logistics(catalog: Dictionary) -> Object:
    var system = LogisticsScript.new()
    system.configure(_read("res://colony/data/logistics.json"), _resources)
    system.set_building_catalog(catalog)
    return system


func _plain(id: String, type_name: String, tile: float, extra: Dictionary = {}) -> Dictionary:
    var building := {
        "id": id, "type": type_name, "angle": World.tile_to_angle(tile), "district_id": "district-1",
        "operational": true, "inventory": {}, "outbox": {}, "accepts_inventory": false,
        "is_storage": false, "storage_capacity": 0.0, "worker_slots": 0, "workers": 0
    }
    for key in extra:
        building[key] = extra[key]
    return building


## One logistics day: a woodcutter at tile 0 ships 30 timber to a warehouse at tile 80.
func _teleport_trial(catalog: Dictionary, powered: bool, second_pad: bool, first_pad_tile: float, second_pad_tile: float) -> Dictionary:
    var system = _logistics(catalog)
    var ledger = LedgerScript.new()
    var buildings: Array = [
        _plain("wood", "woodcutter", 0.0, {"outbox": {"timber": 30.0}}),
        _plain("store", "warehouse", 80.0, {"is_storage": true, "accepts_inventory": true, "storage_capacity": 500.0}),
        _plain("pad-1", "teleporter", first_pad_tile, {"powered": powered})
    ]
    if second_pad:
        buildings.append(_plain("pad-2", "teleporter", second_pad_tile, {"powered": powered}))
    var report: Dictionary = system.run_day(buildings, ledger, 1)
    return {"teleported": float(report["teleported"]), "shipments": system.shipments.size(), "stored": float(buildings[1]["inventory"].get("timber", 0.0))}


func _find(sim, building_id: String) -> Dictionary:
    for building in sim.buildings:
        if String(building["id"]) == building_id:
            return building
    return {}


func _first_of(sim, building_type: String) -> Dictionary:
    for building in sim.buildings:
        if String(building["type"]) == building_type:
            return building
    return {}


func _new_sim(seed_value: int, scenario_id: String = "settlement"):
    var sim = SimulationScript.new()
    root.add_child(sim)
    await process_frame
    sim.start_new_game(seed_value, scenario_id)
    sim._events.base_daily_chance = 0.0
    for building in sim.buildings:
        if String(building["id"]) == "warehouse-1":
            building["storage_capacity"] = 2000.0
    return sim


func _check(condition: bool, description: String) -> void:
    checks += 1
    if not condition:
        failures.append(description)
