extends SceneTree

## City events: deterministic rolls, lasting modifiers, fire / meteor / trade effects,
## fire stations, the wind turbine unlock and save/load of active events.

const World = preload("res://world/home_world_definition.gd")
const SimulationScript = preload("res://colony/colony_simulation.gd")
const EventScript = preload("res://colony/event_system.gd")

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    await process_frame
    var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://colony/data/events.json"))
    var system = EventScript.new()
    system.configure(data)
    _check(system.events.size() >= 6, "several event kinds are defined")
    _check(system.roll(40721, 1, 1.0) == "" and system.roll(40721, system.min_day - 1, 100.0) == "", "no events happen before the first quiet days")
    _check(system.roll(40721, 40, 0.0) == "", "a zero event rate never rolls anything")
    var identical := true
    var count := 0
    var seen: Dictionary = {}
    for day_index in range(5, 805):
        var first: String = system.roll(40721, day_index, 1.0)
        identical = identical and first == system.roll(40721, day_index, 1.0)
        if first != "":
            count += 1
            seen[first] = true
            _check(not system.definition(first).is_empty(), "rolled event %s exists" % first)
    _check(identical, "the same seed and day always roll the same event")
    _check(count > 40 and count < 220, "about one day in seven has an event (%d in 800 days)" % count)
    _check(seen.size() >= 5, "a long history shows a variety of events")
    var other_seed := 0
    for day_index in range(5, 205):
        if system.roll(40721, day_index, 1.0) != system.roll(99, day_index, 1.0):
            other_seed += 1
    _check(other_seed > 10, "a different world seed gives a different history")

    system.start("solar_storm", 7)
    _check(system.active.size() == 1 and is_equal_approx(float(system.output_modifiers().get("energy", 0.0)), 0.5), "a lasting event applies its output modifier")
    system.start("solar_storm", 8)
    _check(system.active.size() == 1, "repeating an event refreshes it instead of stacking")
    system.start("drought", 8)
    _check(system.output_modifiers().size() == 2, "different events combine")
    system.advance_day()
    system.advance_day()
    _check(system.output_modifiers().has("energy") == false and system.output_modifiers().has("water"), "events expire after their duration")
    var restored = EventScript.new()
    restored.configure(data)
    restored.restore_snapshot({"active": [{"id": "drought", "days_left": 5}, {"id": "ghost", "days_left": 5}, {"id": "drought", "days_left": 0}], "log": [{"day": 3, "id": "fire"}, {"day": 4, "id": "ghost"}]})
    _check(restored.active.size() == 1 and restored.log.size() == 1, "restoring drops unknown or finished events")

    # Colony: lasting modifier changes real production.
    var calm = await _new_sim(40721)
    var stormy = await _new_sim(40721)
    stormy.trigger_event("solar_storm")
    calm.advance_day()
    stormy.advance_day()
    var normal_energy := float(calm.last_production.get("energy", 0.0))
    var storm_energy := float(stormy.last_production.get("energy", 0.0))
    _check(normal_energy > 0.0 and absf(storm_energy - normal_energy * 0.5) < 0.01, "a solar storm halves the energy actually produced")
    stormy.advance_day()
    stormy.advance_day()
    _check(stormy.get_active_events().is_empty(), "the colony drops the storm after two days")
    _check(not stormy.trigger_event("no_such_event"), "unknown events are refused")

    # Fire without and with a fire station.
    var burning = await _new_sim(40721)
    burning.trigger_event("fire")
    var damaged := 0
    for building in burning.buildings:
        if float(building["condition"]) < 0.9:
            damaged += 1
    _check(damaged == 1 and burning.last_event_texts.size() == 1 and burning.last_event_texts[0].begins_with("Fire damaged"), "an unprotected fire damages exactly one building")

    var guarded = await _new_sim(40721)
    guarded._research.unlocked.append("emergency_services")
    _check(guarded.can_build("fire_station"), "emergency services unlock the fire station")
    var unlocked_none = await _new_sim(40721)
    _check(not unlocked_none.can_build("fire_station") and not unlocked_none.can_build("wind_turbine"), "fire stations and wind turbines need their technologies")
    _check(guarded.build_at("fire_station", World.tile_to_angle(12.0)), "a fire station can be started next to the settlement")
    for day_index in range(3):
        guarded.advance_day()
    var station: Dictionary = {}
    for building in guarded.buildings:
        if String(building["type"]) == "fire_station":
            station = building
    _check(bool(station.get("operational", false)) and int(station.get("workers", 0)) > 0, "the finished fire station is staffed")
    var habitat: Dictionary = {}
    for building in guarded.buildings:
        if String(building["id"]) == "habitat-1":
            habitat = building
    _check(guarded.is_fire_protected(habitat), "a staffed fire station protects buildings in reach")
    var before: Array = []
    for building in guarded.buildings:
        before.append(float(building["condition"]))
    guarded.trigger_event("fire")
    var after: Array = []
    for building in guarded.buildings:
        after.append(float(building["condition"]))
    _check(before == after and guarded.last_event_texts[0].contains("put out"), "a protected fire does no damage")
    guarded.buildings[guarded.buildings.size() - 1]["workers"] = 0
    var empty_station_index := -1
    for index in range(guarded.buildings.size()):
        if String(guarded.buildings[index]["type"]) == "fire_station":
            empty_station_index = index
    guarded.buildings[empty_station_index]["workers"] = 0
    _check(not guarded.is_fire_protected(habitat), "an unstaffed fire station gives no protection")

    # Meteors.
    var rocks = await _new_sim(40721)
    rocks.trigger_event("meteor_shower")
    var hit := 0
    for building in rocks.buildings:
        if float(building["condition"]) < 0.9:
            hit += 1
    _check(hit == 2, "a meteor shower damages two buildings")

    # Trade is value-neutral for goods and limited by storage room.
    var trader = await _new_sim(40721)
    var warehouse_index := -1
    for index in range(trader.buildings.size()):
        if String(trader.buildings[index]["id"]) == "warehouse-1":
            warehouse_index = index
    trader.buildings[warehouse_index]["inventory"]["timber"] = 230.0
    var credits_before := float(trader.get_resource_summary().get("credits", 0.0))
    var timber_before := float(trader.get_resource_summary().get("timber", 0.0))
    trader.trigger_event("trader_visit")
    var timber_sold := timber_before - float(trader.get_resource_summary().get("timber", 0.0))
    var credits_gained := float(trader.get_resource_summary().get("credits", 0.0)) - credits_before
    _check(is_equal_approx(timber_sold, 40.0), "a trader buys at most the configured amount")
    _check(is_equal_approx(credits_gained, timber_sold * 1.6), "the sale pays the listed price")
    var poor = await _new_sim(40721)
    var credits_poor := float(poor.get_resource_summary().get("credits", 0.0))
    poor.trigger_event("trader_visit")
    _check(is_equal_approx(float(poor.get_resource_summary().get("credits", 0.0)), credits_poor) and poor.last_event_texts[0].contains("no surplus"), "a trader finds nothing to buy without a surplus")

    # Morale.
    var party = await _new_sim(40721)
    var needs_before := float(party.citizens[0]["needs"]["social"])
    party.trigger_event("festival")
    _check(float(party.citizens[0]["needs"]["social"]) > needs_before or needs_before >= 0.99, "a street festival lifts social needs")

    # Wind turbine produces energy once unlocked.
    var windy = await _new_sim(40721)
    windy._research.unlocked.append("renewable_engineering")
    _check(windy.build_at("wind_turbine", World.tile_to_angle(12.0)), "a wind turbine can be started once unlocked")
    var energy_before := float(windy.get_resource_summary().get("energy", 0.0))
    for day_index in range(4):
        windy.advance_day()
    var turbine_found := false
    for building in windy.buildings:
        if String(building["type"]) == "wind_turbine" and bool(building["operational"]) and int(building["workers"]) > 0:
            turbine_found = true
    _check(turbine_found, "the wind turbine is built and staffed")
    _check(float(windy.last_production.get("energy", 0.0)) > float(calm.last_production.get("energy", 0.0)), "a wind turbine adds energy on top of the generator")
    _check(energy_before > 0.0, "the settlement started with energy in stock")

    # Save / load keeps lasting events.
    var saving = await _new_sim(40721)
    saving.trigger_event("drought")
    var snapshot: Dictionary = saving.get_snapshot()
    _check(snapshot.has("events") and int(snapshot["schema_version"]) == 7, "events are saved inside schema 7")
    var loaded = await _new_sim(1)
    _check(loaded.restore_snapshot(snapshot.duplicate(true)), "a save with active events restores")
    _check(loaded.get_active_events().size() == 1 and String(loaded.get_active_events()[0]["id"]) == "drought", "an active drought survives save/load")
    _check(loaded.get_event_log().size() == 1, "the event log survives save/load")

    # Normal play: events never break the simulation over a long run.
    var long_run = await _new_sim(40721)
    long_run._events.base_daily_chance = float(data["base_daily_chance"])
    for day_index in range(120):
        long_run.advance_day()
    var finite := true
    for resource_id in long_run.get_resource_summary():
        var amount := float(long_run.get_resource_summary()[resource_id])
        finite = finite and amount >= 0.0 and not is_nan(amount) and not is_inf(amount)
    _check(finite, "stocks stay finite and non-negative over 120 days with events")
    _check(long_run.get_event_log().size() > 3, "events do occur during a long run")

    if failures.is_empty():
        print("EVENTS_SMOKE: PASS — %d assertions" % checks)
        quit(0)
    else:
        for failure in failures:
            push_error(failure)
        push_error("EVENTS_SMOKE: %d / %d checks failed" % [failures.size(), checks])
        quit(1)


func _new_sim(seed_value: int):
    var sim = SimulationScript.new()
    root.add_child(sim)
    await process_frame
    sim.start_new_game(seed_value)
    sim._events.base_daily_chance = 0.0
    for building in sim.buildings:
        if String(building["id"]) == "warehouse-1":
            building["storage_capacity"] = 2000.0
    return sim


func _check(condition: bool, description: String) -> void:
    checks += 1
    if not condition:
        failures.append(description)
