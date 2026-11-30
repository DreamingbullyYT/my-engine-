extends Node

signal changed
signal message_changed(message: String)
signal day_advanced(day: int)
signal routines_updated(phase: String)

const World = preload("res://world/home_world_definition.gd")
const Placement = preload("res://colony/placement.gd")
const CitizenModel = preload("res://colony/citizens/citizen_model.gd")
const LedgerScript = preload("res://colony/resource_ledger.gd")
const RouteScript = preload("res://colony/route_system.gd")
const WorkforceScript = preload("res://colony/workforce_system.gd")
const ServiceScript = preload("res://colony/service_system.gd")
const RoutineScript = preload("res://colony/routine_system.gd")
const LogisticsScript = preload("res://colony/logistics_system.gd")
const ProductionScript = preload("res://colony/production_system.gd")
const ResearchScript = preload("res://colony/research_system.gd")
const GovernanceScript = preload("res://colony/governance_system.gd")
const PopulationScript = preload("res://colony/population_system.gd")
const AnalyticsScript = preload("res://colony/analytics_system.gd")
const TutorialScript = preload("res://colony/tutorial_system.gd")
const SurfaceDepositsScript = preload("res://mining/surface_deposit_system.gd")
const UndergroundGridScript = preload("res://terrain/underground_grid.gd")

const DAY_LENGTH_SECONDS := 75.0
const STARTER_NAMES := ["Mira","Noah","Iris","Leo","Ada","Milo","Sana","Theo","Rhea","Arin","Lina","Kai"]

var day := 1
var world_seed := 40721
var city_name := "New Horizon"
var paused := false
var day_fraction := 0.0
var citizens: Array[Dictionary] = []
var buildings: Array[Dictionary] = []
var building_catalog: Dictionary = {}
var resource_catalog: Dictionary = {}
var recipe_catalog: Dictionary = {}
var technology_catalog: Dictionary = {}
var service_catalog: Dictionary = {}
var message := "A new settlement is ready."
var last_production: Dictionary = {}
var last_consumption: Dictionary = {}
var last_warnings: Array[String] = []
var id_sequence := 100
var worker_priorities: Dictionary = {"generator":1.0,"farm":1.2,"well":1.25,"clinic":1.1}
var _timer: Timer
var _ledger
var _routes
var _workforce
var _services
var _routines
var _logistics
var last_logistics: Dictionary = {}
var _routine_phase := ""
var _production
var _research
var _governance
var _population
var _analytics
var _tutorial
var _surface_deposits
var _underground
var _terrain_config: Dictionary = {}

func _init() -> void:
    _ledger = LedgerScript.new()
    _routes = RouteScript.new()
    _workforce = WorkforceScript.new()
    _services = ServiceScript.new()
    _routines = RoutineScript.new()
    _logistics = LogisticsScript.new()
    _production = ProductionScript.new()
    _research = ResearchScript.new()
    _governance = GovernanceScript.new()
    _population = PopulationScript.new()
    _analytics = AnalyticsScript.new()
    _tutorial = TutorialScript.new()
    _surface_deposits = SurfaceDepositsScript.new()
    _underground = UndergroundGridScript.new()

func _ready() -> void:
    _load_definitions()
    start_new_game()
    _timer = Timer.new()
    _timer.wait_time = DAY_LENGTH_SECONDS
    _timer.one_shot = false
    _timer.timeout.connect(advance_day)
    add_child(_timer)
    _timer.start()

func _load_definitions() -> void:
    building_catalog = _read_json("res://colony/data/buildings.json").get("buildings", {})
    resource_catalog = _read_json("res://colony/data/resources.json").get("resources", {})
    recipe_catalog = _read_json("res://colony/data/recipes.json").get("recipes", {})
    technology_catalog = _read_json("res://colony/data/technology.json").get("technologies", {})
    _terrain_config = _read_json("res://terrain/data/terrain_config.json")
    _underground.configure(_terrain_config)
    _logistics.configure(_read_json("res://colony/data/logistics.json"), resource_catalog)
    service_catalog.clear()
    for building_id in building_catalog:
        var definition: Dictionary = building_catalog[building_id]
        if definition.has("service_need"):
            service_catalog[String(building_id)] = {
                "need": String(definition.get("service_need", "")),
                "radius_tiles": float(definition.get("service_radius_tiles", 8.0)),
                "quality": float(definition.get("service_quality", 1.0))
            }

func _read_json(path: String) -> Dictionary:
    if not FileAccess.file_exists(path):
        push_error("Missing game data: " + path)
        return {}
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
    return parsed if parsed is Dictionary else {}

func start_new_game(seed_value: int = 40721) -> void:
    day = 1
    world_seed = seed_value
    city_name = "New Horizon"
    day_fraction = 0.0
    id_sequence = 100
    _surface_deposits.reset(world_seed)
    _underground.reset(world_seed)
    citizens.clear()
    buildings.clear()
    _research = ResearchScript.new()
    _governance = GovernanceScript.new()
    _population = PopulationScript.new()
    _analytics = AnalyticsScript.new()
    _tutorial = TutorialScript.new()
    _logistics.reset()
    last_logistics = {}
    buildings.append(_make_building("habitat-1", "habitat", World.tile_to_angle(-8.0), true))
    buildings.append(_make_building("generator-1", "generator", World.tile_to_angle(-4.0), true))
    buildings.append(_make_building("farm-1", "farm", World.tile_to_angle(0.0), true))
    buildings.append(_make_building("well-1", "well", World.tile_to_angle(4.0), true))
    buildings.append(_make_building("warehouse-1", "warehouse", World.tile_to_angle(8.0), true))
    var warehouse_index := buildings.size() - 1
    buildings[warehouse_index]["inventory"] = {
        "credits": 260.0, "food": 110.0, "water": 100.0, "energy": 40.0,
        "timber": 45.0, "stone": 30.0, "metal": 55.0, "medical_supplies": 8.0
    }
    for index in range(STARTER_NAMES.size()):
        citizens.append(CitizenModel.create_citizen("citizen-%03d" % (index + 1), STARTER_NAMES[index], 19 + ((index * 7) % 31)))
    _routes.assign_districts(buildings)
    _assign_homes()
    _assign_workforce()
    _set_message("Settlement founded. Keep food, water, energy and public services connected.")
    _record_analytics({}, {})
    refresh_routines()
    changed.emit()

func _make_building(building_id: String, building_type: String, angle: float, completed: bool = false, elevation: int = 0) -> Dictionary:
    var definition: Dictionary = building_catalog.get(building_type, {})
    var construction_days := 0 if completed else int(definition.get("construction_days", 1))
    return {
        "id": building_id,
        "type": building_type,
        "label": String(definition.get("label", building_type)),
        "category": String(definition.get("category", "other")),
        "angle": angle,
        "width_tiles": float(definition.get("width_tiles", 2.0)),
        "height_tiles": int(definition.get("height_tiles", 1)),
        "elevation_tiles": elevation,
        "supports_stacking": bool(definition.get("supports_stacking", false)),
        "housing_capacity": int(definition.get("housing_capacity", 0)),
        "worker_slots": int(definition.get("worker_slots", 0)),
        "workers": 0,
        "recipe_id": String(definition.get("recipe_id", "")),
        "service_id": building_type if definition.has("service_need") else "",
        "district_id": "district-1",
        "inventory": {},
        "outbox": {},
        "storage_capacity": float(definition.get("storage_capacity", 0.0)),
        "accepts_inventory": bool(definition.get("accepts_inventory", not String(definition.get("recipe_id", "")).is_empty() or bool(definition.get("is_storage", false)))),
        "is_storage": bool(definition.get("is_storage", false)),
        "is_path": bool(definition.get("is_path", false)),
        "construction_days_remaining": construction_days,
        "operational": construction_days <= 0,
        "condition": 1.0,
        "upgrade_level": 0,
        "manual_priority": 1.0,
        "last_bottleneck": "",
        "construction_cost": definition.get("cost", {}).duplicate(true)
    }

func set_paused(value: bool) -> void:
    paused = value
    if paused:
        day_fraction = 0.0
    changed.emit()

func set_day_fraction(value: float) -> void:
    day_fraction = clampf(value, 0.0, 1.0)
    refresh_routines()

## Publishes every citizen's current activity and target building for this point in the day.
func refresh_routines() -> void:
    if _routines == null:
        return
    _routine_phase = RoutineScript.phase_at(day_fraction)
    _routines.apply(citizens, buildings, service_catalog, day_fraction)
    routines_updated.emit(_routine_phase)

func get_routine_summary() -> Dictionary:
    return {"phase": RoutineScript.phase_at(day_fraction), "counts": RoutineScript.summarize(citizens)}

func _process(delta: float) -> void:
    if paused:
        return
    day_fraction = fposmod(day_fraction + delta / DAY_LENGTH_SECONDS, 1.0)
    if RoutineScript.phase_at(day_fraction) != _routine_phase:
        refresh_routines()

func _assign_homes() -> void:
    var homes: Array[Dictionary] = []
    for building in buildings:
        if String(building.get("type", "")) == "habitat" and bool(building.get("operational", true)):
            homes.append(building)
    for citizen in citizens:
        citizen["home_id"] = ""
    var home_index := 0
    var occupied := 0
    for citizen_index in range(citizens.size()):
        while home_index < homes.size() and occupied >= int(homes[home_index].get("housing_capacity", 0)):
            home_index += 1
            occupied = 0
        if home_index < homes.size():
            citizens[citizen_index]["home_id"] = String(homes[home_index].get("id", ""))
            citizens[citizen_index]["district_id"] = String(homes[home_index].get("district_id", "district-1"))
            citizens[citizen_index]["position_angle"] = float(homes[home_index].get("angle", 0.0))
            occupied += 1

func _assign_workforce() -> void:
    for citizen in citizens:
        var home := _find_building(String(citizen.get("home_id", "")))
        if not home.is_empty():
            citizen["district_id"] = String(home.get("district_id", ""))
    _workforce.assign(buildings, citizens, worker_priorities)

func can_build(building_type: String) -> bool:
    if not building_catalog.has(building_type):
        return false
    var definition: Dictionary = building_catalog[building_type]
    var tech := String(definition.get("requires_tech", ""))
    if not tech.is_empty() and not (tech in _research.completed or tech in _research.unlocked):
        return false
    return true

func can_place_at(building_type: String, angle: float, elevation: int = 0) -> bool:
    if not can_build(building_type):
        return false
    var definition: Dictionary = building_catalog[building_type]
    var width := float(definition.get("width_tiles", 2.0))
    var height := float(definition.get("height_tiles", 1))
    return Placement.can_place(angle, width, height, float(elevation), buildings) and _routes.is_accessible(angle, width, buildings)

func build_at(building_type: String, angle: float, elevation: int = 0) -> bool:
    if not can_build(building_type):
        _set_message("That building is not unlocked yet.")
        return false
    var definition: Dictionary = building_catalog[building_type]
    var width := float(definition.get("width_tiles", 2.0))
    var height := float(definition.get("height_tiles", 1))
    if not Placement.is_free_2d(angle, width, height, float(elevation), buildings):
        _set_message("There is not enough clear space at that position.")
        return false
    if not Placement.is_supported(angle, width, float(elevation), buildings):
        _set_message("Stacked buildings need a flat, solid roof directly underneath.")
        return false
    if not _routes.is_accessible(angle, width, buildings):
        _set_message("Connect the site to a public path first.")
        return false
    var district: String = _routes.district_at(angle, buildings, width)
    var costs: Dictionary = definition.get("cost", {})
    for resource_id in costs:
        if _ledger.total(buildings, String(resource_id), district) < float(costs[resource_id]):
            _set_message("Not enough %s in this connected district." % String(resource_id))
            return false
    for resource_id in costs:
        _ledger.withdraw(buildings, district, String(resource_id), float(costs[resource_id]))
    id_sequence += 1
    var new_building := _make_building("%s-%04d" % [building_type, id_sequence], building_type, angle, false, elevation)
    new_building["district_id"] = district
    buildings.append(new_building)
    _routes.assign_districts(buildings)
    _assign_homes()
    _assign_workforce()
    _set_message("%s construction started." % String(definition.get("label", building_type)))
    changed.emit()
    return true

func build_near_center(building_type: String) -> bool:
    if not can_build(building_type):
        return false
    var definition: Dictionary = building_catalog[building_type]
    var angle := Placement.nearest_free_angle(0.0, float(definition.get("width_tiles", 2.0)), buildings)
    return false if is_nan(angle) else build_at(building_type, angle)

func set_worker_priority(building_type: String, priority: float) -> void:
    worker_priorities[building_type] = clampf(priority, 0.1, 3.0)
    _assign_workforce()
    changed.emit()

func assign_worker(citizen_id: String, building_id: String, manual: bool = true) -> bool:
    var building := _find_building(building_id)
    if building.is_empty() or not bool(building.get("operational", true)):
        return false
    var assigned := 0
    for citizen in citizens:
        if String(citizen.get("job_building_id", "")) == building_id and String(citizen.get("id", "")) != citizen_id:
            assigned += 1
    if assigned >= int(building.get("worker_slots", 0)):
        _set_message("That workplace has no free positions.")
        return false
    for citizen in citizens:
        if String(citizen.get("id", "")) == citizen_id:
            citizen["job_building_id"] = building_id
            citizen["manual_job"] = manual
            citizen["status"] = "employed"
            _assign_workforce()
            changed.emit()
            return true
    return false

func upgrade_building(building_id: String) -> bool:
    var index := _building_index(building_id)
    if index < 0:
        return false
    var building: Dictionary = buildings[index]
    var level := int(building.get("upgrade_level", 0))
    if level >= 3:
        return false
    var district := String(building.get("district_id", ""))
    var costs := {"metal": 10 + level * 8, "credits": 18 + level * 15}
    for resource_id in costs:
        if _ledger.total(buildings, String(resource_id), district) < float(costs[resource_id]):
            _set_message("Not enough resources for this upgrade.")
            return false
    for resource_id in costs:
        _ledger.withdraw(buildings, district, String(resource_id), float(costs[resource_id]))
    building["upgrade_level"] = level + 1
    buildings[index] = building
    _set_message("%s upgraded to level %d." % [String(building.get("label", "Building")), level + 1])
    changed.emit()
    return true

func repair_building(building_id: String) -> bool:
    var index := _building_index(building_id)
    if index < 0:
        return false
    var building: Dictionary = buildings[index]
    var district := String(building.get("district_id", ""))
    if _ledger.total(buildings, "metal", district) < 6.0:
        _set_message("Repair requires 6 metal.")
        return false
    _ledger.withdraw(buildings, district, "metal", 6.0)
    building["condition"] = 1.0
    building["operational"] = int(building.get("construction_days_remaining", 0)) <= 0
    buildings[index] = building
    _set_message("Building repaired.")
    changed.emit()
    return true

func demolish_building(building_id: String) -> bool:
    var index := _building_index(building_id)
    if index < 0:
        return false
    var building: Dictionary = buildings[index]
    if not Placement.dependents_of(building, buildings).is_empty():
        _set_message("Remove the buildings on top of this one first.")
        return false
    if bool(building.get("is_storage", false)) and _count_type("warehouse") <= 1:
        _set_message("Keep at least one warehouse in the settlement.")
        return false
    if String(building.get("type", "")) == "habitat" and _residents_in_building(building_id) > 0:
        _set_message("Move residents before demolishing this habitat.")
        return false
    var district := String(building.get("district_id", ""))
    if not _logistics.evacuate(buildings, index, _ledger):
        _set_message("Free storage space before demolishing this building.")
        return false
    var removed: Dictionary = buildings[index].duplicate(true)
    buildings.remove_at(index)
    var moved: Dictionary = {}
    for resource_id in removed.get("inventory", {}):
        var amount := float(removed["inventory"][resource_id])
        var accepted: float = _ledger.deposit(buildings, district, String(resource_id), amount)
        moved[String(resource_id)] = accepted
        if accepted + 0.0001 < amount:
            for moved_id in moved:
                _ledger.withdraw(buildings, district, String(moved_id), float(moved[moved_id]))
            buildings.insert(index, removed)
            _set_message("Free storage space before demolishing this building.")
            return false
    var removed_type := String(removed.get("type", ""))
    if removed_type == "access_shaft" and bool(removed.get("operational", false)):
        var removed_sector: int = _underground.sector_for_angle(float(removed.get("angle", 0.0)))
        _underground.remove_surface_entrance(removed_sector, building_id)
    var definition: Dictionary = building_catalog.get(removed_type, {})
    for resource_id in definition.get("cost", {}):
        _ledger.deposit(buildings, district, String(resource_id), float(definition["cost"][resource_id]) * 0.35)
    _routes.assign_districts(buildings)
    _assign_homes()
    _assign_workforce()
    _set_message("Building demolished. Salvage returned to the district.")
    changed.emit()
    return true

func cancel_construction(building_id: String) -> bool:
    var index := _building_index(building_id)
    if index < 0:
        return false
    var building: Dictionary = buildings[index]
    if int(building.get("construction_days_remaining", 0)) <= 0:
        return false
    if not Placement.dependents_of(building, buildings).is_empty():
        _set_message("Remove the buildings on top of this one first.")
        return false
    var district := String(building.get("district_id", ""))
    var refund: Dictionary = building.get("construction_cost", {})
    var moved: Dictionary = {}
    for resource_id in refund:
        var amount := float(refund[resource_id]) * 0.7
        var accepted: float = _ledger.deposit(buildings, district, String(resource_id), amount)
        moved[String(resource_id)] = accepted
        if accepted + 0.0001 < amount:
            for moved_id in moved:
                _ledger.withdraw(buildings, district, String(moved_id), float(moved[moved_id]))
            _set_message("Free storage space before cancelling construction.")
            return false
    buildings.remove_at(index)
    _routes.assign_districts(buildings)
    _assign_homes()
    _assign_workforce()
    _set_message("Construction cancelled; 70% of unused materials were recovered.")
    changed.emit()
    return true

func relocate_building(building_id: String, new_angle: float, new_elevation: int = -1) -> bool:
    var index := _building_index(building_id)
    if index < 0:
        return false
    var building: Dictionary = buildings[index]
    if not Placement.dependents_of(building, buildings).is_empty():
        _set_message("Remove the buildings on top before moving this one.")
        return false
    var elevation := int(building.get("elevation_tiles", 0)) if new_elevation < 0 else new_elevation
    var copy := buildings.duplicate(true)
    copy.remove_at(index)
    if not Placement.can_place(new_angle, float(building.get("width_tiles", 1.0)), float(building.get("height_tiles", 1)), float(elevation), copy):
        return false
    if not _routes.is_accessible(new_angle, float(building.get("width_tiles", 1.0)), copy):
        return false
    var old_angle := float(building.get("angle", World.CITY_CENTER_ANGLE))
    var is_shaft := String(building.get("type", "")) == "access_shaft" and bool(building.get("operational", false))
    var old_sector: int = _underground.sector_for_angle(old_angle) if is_shaft else 0
    var new_sector: int = _underground.sector_for_angle(new_angle) if is_shaft else 0
    if is_shaft and new_sector != old_sector and _underground.has_entrance(new_sector):
        _set_message("Another access shaft already occupies that underground sector.")
        return false
    building["angle"] = new_angle
    building["elevation_tiles"] = elevation
    buildings[index] = building
    if is_shaft and new_sector != old_sector:
        _underground.remove_surface_entrance(old_sector, building_id)
        _underground.create_surface_entrance(new_sector, building_id)
    _routes.assign_districts(buildings)
    _set_message("Building relocated.")
    changed.emit()
    return true

func start_research(technology_id: String) -> bool:
    var ok: bool = _research.start(technology_id, technology_catalog, buildings, _ledger)
    if ok:
        _set_message("Research started: %s." % String(technology_catalog[technology_id].get("label", technology_id)))
        changed.emit()
    else:
        _set_message("Research needs an operating institute, prerequisites and resources.")
    return ok

func set_policy(policy_id: String, enabled: bool) -> bool:
    var ok: bool = _governance.set_policy(policy_id, enabled, day)
    if ok:
        _set_message("City policy updated.")
        changed.emit()
    return ok

func set_mayor_delegation(level: int) -> void:
    _governance.set_delegation(level, day)
    changed.emit()

func open_city_event() -> void:
    if not _governance.active_event.is_empty():
        return
    _governance.open_event("community_festival", "Community gathering", "Residents propose a local festival. It costs supplies but improves social life and morale.", [
        {"id":"hold","label":"Hold festival — 25 credits, 15 food"},
        {"id":"cancel","label":"Save supplies"}
    ])
    changed.emit()

func resolve_city_event(choice_id: String) -> bool:
    if _governance.active_event.is_empty():
        return false
    if choice_id == "hold":
        var district := _primary_district()
        if _ledger.total(buildings, "credits", district) < 25.0 or _ledger.total(buildings, "food", district) < 15.0:
            _set_message("The district cannot afford the festival.")
            return false
        _ledger.withdraw(buildings, district, "credits", 25.0)
        _ledger.withdraw(buildings, district, "food", 15.0)
        for citizen in citizens:
            var needs: Dictionary = citizen.get("needs", {})
            needs["social"] = minf(1.0, float(needs.get("social", 0.5)) + 0.18)
            needs["recreation"] = minf(1.0, float(needs.get("recreation", 0.5)) + 0.18)
            citizen["needs"] = needs
    _governance.resolve_event(choice_id, day)
    _set_message("Community event resolved.")
    changed.emit()
    return true

func advance_day() -> void:
    if paused or buildings.is_empty():
        return
    day += 1
    for index in range(buildings.size()):
        var building: Dictionary = buildings[index]
        var remaining := int(building.get("construction_days_remaining", 0))
        if remaining > 0:
            remaining -= 1
            building["construction_days_remaining"] = remaining
            if remaining == 0:
                building["operational"] = true
                if String(building.get("type", "")) == "access_shaft":
                    var shaft_sector: int = _underground.sector_for_angle(float(building.get("angle", 0.0)))
                    _underground.create_surface_entrance(shaft_sector, String(building.get("id", "")))
        var condition := maxf(0.0, float(building.get("condition", 1.0)) - 0.001)
        building["condition"] = condition
        if condition < 0.25:
            building["operational"] = false
            building["last_bottleneck"] = "Maintenance required"
        buildings[index] = building
    _routes.assign_districts(buildings)
    _assign_homes()
    _assign_workforce()
    if int(_governance.delegation_level) >= 1:
        _workforce.assign(buildings, citizens, worker_priorities)
    var production_result: Dictionary = _production.run_day(buildings, citizens, _ledger, recipe_catalog, worker_priorities, _surface_deposits, _logistics)
    last_production = production_result.get("produced", {})
    last_consumption = production_result.get("consumed", {})
    last_warnings = production_result.get("warnings", [])
    last_logistics = _logistics.run_day(buildings, _ledger, day)
    for district_id in last_logistics.get("districts", {}):
        var district_report: Dictionary = last_logistics["districts"][district_id]
        if float(district_report.get("waiting_for_capacity", 0.0)) > 0.5:
            last_warnings.append("Transport capacity limits deliveries in %s (%d units waiting). Build warehouses or paths." % [String(district_id), int(float(district_report["waiting_for_capacity"]))])
        if float(district_report.get("waiting_for_storage", 0.0)) > 0.5:
            last_warnings.append("Storage is full in %s (%d units waiting at producers). Build warehouses." % [String(district_id), int(float(district_report["waiting_for_storage"]))])
    var district_population: Dictionary = {}
    for citizen in citizens:
        var district := String(citizen.get("district_id", ""))
        district_population[district] = int(district_population.get(district, 0)) + 1
    var resource_service: Dictionary = {}
    for district in district_population:
        resource_service[district] = _services.daily_resource_service(_ledger, buildings, String(district), int(district_population[district]))
    var happiness_total := 0.0
    var service_ok := true
    for index in range(citizens.size()):
        var citizen: Dictionary = citizens[index]
        var district := String(citizen.get("district_id", ""))
        var coverage: Dictionary = _services.calculate_coverage(citizen, buildings, service_catalog)
        var supplies: Dictionary = resource_service.get(district, {"food":0.0,"water":0.0})
        coverage["food"] = float(supplies.get("food", 0.0))
        coverage["water"] = float(supplies.get("water", 0.0))
        var home := _find_building(String(citizen.get("home_id", "")))
        coverage["housing"] = 1.0 if not home.is_empty() else 0.0
        if bool(_governance.policies.get("education_fund", false)):
            coverage["education"] = minf(1.0, float(coverage.get("education", 0.0)) * 1.15)
        var updated := CitizenModel.update_daily(citizen, coverage, _governance.policies)
        citizens[index] = updated
        happiness_total += float(updated.get("happiness", 0.0))
        if float(supplies.get("food", 0.0)) < 0.75 or float(supplies.get("water", 0.0)) < 0.75:
            service_ok = false
    var average_happiness := happiness_total / maxf(1.0, float(citizens.size()))
    var migration: Dictionary = _population.update_daily(citizens, buildings, average_happiness, service_ok, id_sequence + 1)
    if bool(migration.get("arrived", false)):
        id_sequence += 1
        var new_citizen := CitizenModel.create_citizen(String(migration["id"]), "Newcomer %d" % id_sequence, int(migration.get("age", 24)))
        citizens.append(new_citizen)
        _assign_homes()
        _assign_workforce()
        _set_message("A new resident has joined the settlement.")
    if day % 365 == 0:
        for citizen in citizens:
            citizen["age"] = int(citizen.get("age", 20)) + 1
    var research_finished: bool = _research.advance_day(buildings, technology_catalog)
    if research_finished:
        _set_message("Research completed: new capabilities are available.")
    _governance.record_faction_approval(average_happiness, _employment_ratio(), _research.progress)
    _governance.run_mayor_day(buildings, citizens, day)
    if int(_governance.delegation_level) >= 3:
        var district := _primary_district()
        var food_stock: float = _ledger.total(buildings, "food", district)
        if food_stock < float(citizens.size()) * 1.2:
            _governance.policies["rationing"] = true
        elif food_stock > float(citizens.size()) * 4.0:
            _governance.policies["rationing"] = false
    _record_analytics(last_production, last_consumption)
    _tutorial.update_progress(get_summary())
    day_fraction = 0.0
    refresh_routines()
    day_advanced.emit(day)
    changed.emit()

func get_summary() -> Dictionary:
    var stock := get_resource_summary()
    var housed := 0
    var employed := 0
    var happiness := 0.0
    var total_housing := 0
    for building in buildings:
        if bool(building.get("operational", true)):
            total_housing += int(building.get("housing_capacity", 0))
    for citizen in citizens:
        if not String(citizen.get("home_id", "")).is_empty():
            housed += 1
        if not String(citizen.get("job_building_id", "")).is_empty():
            employed += 1
        happiness += float(citizen.get("happiness", 0.0))
    return {
        "day": day, "population": citizens.size(), "housed": housed,
        "unhoused": maxi(0, citizens.size() - housed), "housing_capacity": total_housing,
        "employed": employed, "unemployed": maxi(0, citizens.size() - employed),
        "happiness": happiness / maxf(1.0, float(citizens.size())),
        "food": float(stock.get("food", 0.0)), "water": float(stock.get("water", 0.0)),
        "energy": float(stock.get("energy", 0.0)), "credits": float(stock.get("credits", 0.0)),
        "completed_research": _research.completed.size(),
        "research_progress": _research.progress,
        "tutorial": _tutorial.current_step()
    }

func get_resource_summary() -> Dictionary:
    var result: Dictionary = {}
    for resource_id in resource_catalog:
        result[String(resource_id)] = 0.0
    var districts: Dictionary = {}
    for building in buildings:
        districts[String(building.get("district_id", ""))] = true
    for resource_id in result.keys():
        for district in districts:
            result[resource_id] = float(result[resource_id]) + _ledger.total(buildings, String(resource_id), String(district))
    return result

func get_building_report(building_id: String) -> Dictionary:
    var building := _find_building(building_id)
    if building.is_empty():
        return {}
    var definition: Dictionary = building_catalog.get(String(building.get("type", "")), {})
    var recipe: Dictionary = recipe_catalog.get(String(building.get("recipe_id", "")), {})
    var district := String(building.get("district_id", ""))
    var inventory: Dictionary = building.get("inventory", {})
    var stock: Dictionary = {}
    for resource_id in inventory:
        stock[String(resource_id)] = float(inventory[resource_id])
    var production_status := "Operating"
    var deposit_info: Dictionary = {}
    var deposit_spec: Dictionary = recipe.get("deposit", {})
    if not deposit_spec.is_empty():
        deposit_info = inspect_surface_deposit(float(building.get("angle", 0.0)), String(deposit_spec.get("resource", "")))
        if float(deposit_info.get("remaining", 0.0)) <= 0.0001:
            production_status = "No local %s deposit or deposit exhausted" % String(deposit_spec.get("resource", "resource"))
    if not bool(building.get("operational", true)):
        production_status = "Under construction or needs repair"
    elif int(building.get("worker_slots", 0)) > 0 and int(building.get("workers", 0)) == 0:
        production_status = "No assigned workers"
    elif not recipe.is_empty():
        for resource_id in recipe.get("inputs", {}):
            if _ledger.total(buildings, String(resource_id), district) <= 0.0:
                production_status = "Waiting for " + String(resource_id)
                break
    return {
        "id": building_id, "label": String(building.get("label", "")),
        "type": String(building.get("type", "")), "category": String(building.get("category", "")),
        "workers": int(building.get("workers", 0)), "worker_slots": int(building.get("worker_slots", 0)),
        "housing_capacity": int(building.get("housing_capacity", 0)), "condition": float(building.get("condition", 1.0)),
        "upgrade_level": int(building.get("upgrade_level", 0)), "construction_days": int(building.get("construction_days_remaining", 0)),
        "status": production_status, "inventory": stock, "outbox": building.get("outbox", {}).duplicate(true), "inputs": recipe.get("inputs", {}),
        "outputs": recipe.get("outputs", {}), "cost": definition.get("cost", {}),
        "deposit": deposit_info,
        "underground_sector": _underground.sector_for_angle(float(building.get("angle", 0.0))) if String(building.get("type", "")) == "access_shaft" else -1,
        "underground_entrance": _underground.has_surface_entrance(_underground.sector_for_angle(float(building.get("angle", 0.0))), building_id) if String(building.get("type", "")) == "access_shaft" else false,
        "service_need": String(definition.get("service_need", "")), "district_id": district,
        "angle": float(building.get("angle", 0.0))
    }

## Haul capacity, speed, goods waiting and in transit, per district (read-only).
func get_logistics_report() -> Dictionary:
    var districts: Dictionary = {}
    for building in buildings:
        var district_id := String(building.get("district_id", ""))
        if district_id.is_empty() or districts.has(district_id):
            continue
        districts[district_id] = {
            "capacity": _logistics.haul_capacity(buildings, district_id),
            "speed_tiles_per_day": _logistics.travel_speed(buildings, district_id),
            "waiting": _logistics.outbox_total(buildings, "", district_id),
            "in_transit": _logistics.in_transit_total("", district_id),
            "last": last_logistics.get("districts", {}).get(district_id, {})
        }
    return {"districts": districts, "shipments": _logistics.shipments.duplicate(true), "last": last_logistics.duplicate(true)}

func get_citizen_report(citizen_id: String) -> Dictionary:
    for citizen in citizens:
        if String(citizen.get("id", "")) == citizen_id:
            var result: Dictionary = citizen.duplicate(true)
            result["happiness_breakdown"] = CitizenModel.happiness_breakdown(citizen)
            result["home"] = _find_building(String(citizen.get("home_id", ""))).get("label", "No home")
            result["workplace"] = _find_building(String(citizen.get("job_building_id", ""))).get("label", "Unassigned")
            result["activity_target"] = _find_building(String(citizen.get("activity_target_id", ""))).get("label", "")
            return result
    return {}

func get_available_buildings() -> Array[String]:
    var result: Array[String] = []
    for building_type in building_catalog:
        if can_build(String(building_type)):
            result.append(String(building_type))
    return result

func get_available_research() -> Array[String]:
    return _research.available(technology_catalog)

func get_research_state() -> Dictionary:
    return _research.get_snapshot()

func get_governance_state() -> Dictionary:
    return {"policies": _governance.policies.duplicate(true), "delegation": _governance.delegation_level,
        "log": _governance.action_log.duplicate(true), "event": _governance.active_event.duplicate(true),
        "faction_approval": _governance.faction_approval.duplicate(true), "advice": _governance.advise(buildings, citizens)}

func get_analytics() -> Array[Dictionary]:
    return _analytics.get_recent()

func get_forecast(resource_id: String, horizon: int = 7) -> Dictionary:
    return _analytics.forecast(resource_id, horizon)

func inspect_surface_deposit(angle: float, resource_id: String) -> Dictionary:
    var sector: int = _surface_deposits.sector_for_angle(angle)
    return _surface_deposits.inspect(sector, resource_id)

func get_underground_state() -> Dictionary:
    var cells: Array[Dictionary] = _underground.get_all_cells()
    var entrances: Array[Dictionary] = _underground.get_entrances()
    var frontier: Array[Dictionary] = _underground.get_frontier_cells()
    return {
        "cells": cells,
        "entrances": entrances,
        "frontier": frontier,
        "cell_count": cells.size(),
        "max_depth_cells": _underground.max_depth_cells,
        "depth_cell_units": _underground.depth_cell_units
    }

func excavate_underground(sector: int, depth: int) -> bool:
    var result: Dictionary = _underground.excavate(sector, depth)
    if not bool(result.get("success", false)):
        _set_message(String(result.get("reason", "Excavation could not be completed.")))
        return false
    var cell: Dictionary = result.get("cell", {})
    _set_message("Excavated underground cell %d / depth %d." % [int(cell.get("sector", sector)), int(cell.get("depth", depth))])
    changed.emit()
    return true

func inspect_underground_cell(sector: int, depth: int) -> Dictionary:
    return _underground.get_cell(sector, depth)

func extract_underground_deposit(sector: int, depth: int, amount: float) -> Dictionary:
    return _underground.extract_deposit(sector, depth, amount)

func replay_tutorial() -> void:
    _tutorial.replay()
    changed.emit()

func skip_tutorial() -> void:
    _tutorial.skip()
    changed.emit()

func get_tutorial_step() -> Dictionary:
    return _tutorial.current_step()

func set_city_name(value: String) -> void:
    var cleaned := value.strip_edges()
    if not cleaned.is_empty():
        city_name = cleaned.left(32)
        changed.emit()

func get_snapshot() -> Dictionary:
    return {
        "schema_version": 7, "world_seed": world_seed, "city_name": city_name, "day": day,
        "surface_deposits": _surface_deposits.get_snapshot(),
        "underground": _underground.get_snapshot(),
        "id_sequence": id_sequence, "citizens": citizens.duplicate(true), "buildings": buildings.duplicate(true),
        "research": _research.get_snapshot(), "governance": {
            "policies": _governance.policies.duplicate(true), "delegation_level": _governance.delegation_level,
            "action_log": _governance.action_log.duplicate(true), "faction_approval": _governance.faction_approval.duplicate(true)
        },
        "population": {"immigration_cooldown": _population.immigration_cooldown},
        "analytics": _analytics.get_recent(), "tutorial": _tutorial.get_snapshot(),
        "worker_priorities": worker_priorities.duplicate(true),
        "logistics": _logistics.get_snapshot()
    }

func restore_snapshot(snapshot: Dictionary) -> bool:
    var version := int(snapshot.get("schema_version", 1))
    if version < 1 or version > 7:
        return false
    var restored_logistics = LogisticsScript.new()
    if version >= 7 and snapshot.has("logistics"):
        if not restored_logistics.restore_snapshot(snapshot.get("logistics", {}), resource_catalog):
            return false
    var restored_seed := int(snapshot.get("world_seed", 40721))
    var restored_deposits = SurfaceDepositsScript.new()
    if version >= 4 and snapshot.has("surface_deposits"):
        if not restored_deposits.restore_snapshot(snapshot.get("surface_deposits", {})):
            return false
    else:
        restored_deposits.reset(restored_seed)
    var restored_underground = UndergroundGridScript.new()
    restored_underground.configure(_terrain_config)
    if version >= 5 and snapshot.has("underground"):
        if not restored_underground.restore_snapshot(snapshot.get("underground", {})):
            return false
    else:
        restored_underground.reset(restored_seed)
    world_seed = restored_seed
    _surface_deposits = restored_deposits
    city_name = String(snapshot.get("city_name", "New Horizon"))
    day = maxi(1, int(snapshot.get("day", 1)))
    id_sequence = int(snapshot.get("id_sequence", 100))
    citizens.clear()
    for citizen in snapshot.get("citizens", []):
        if citizen is Dictionary and not String(citizen.get("id", "")).is_empty():
            citizens.append(citizen.duplicate(true))
    buildings.clear()
    for saved in snapshot.get("buildings", []):
        if saved is Dictionary and building_catalog.has(String(saved.get("type", ""))):
            var restored: Dictionary = saved.duplicate(true)
            var definition: Dictionary = building_catalog[String(restored["type"])]
            restored["width_tiles"] = float(definition.get("width_tiles", restored.get("width_tiles", 2.0)))
            restored["height_tiles"] = int(definition.get("height_tiles", restored.get("height_tiles", 1)))
            restored["supports_stacking"] = bool(definition.get("supports_stacking", false))
            restored["elevation_tiles"] = maxi(0, int(restored.get("elevation_tiles", 0)))
            restored["storage_capacity"] = float(definition.get("storage_capacity", restored.get("storage_capacity", 0.0)))
            restored["accepts_inventory"] = bool(definition.get("accepts_inventory", not String(definition.get("recipe_id", "")).is_empty() or bool(definition.get("is_storage", false))))
            restored["inventory"] = restored.get("inventory", {})
            var restored_outbox: Dictionary = {}
            var saved_outbox: Variant = restored.get("outbox", {})
            if saved_outbox is Dictionary:
                for outbox_resource in saved_outbox:
                    var outbox_amount := float(saved_outbox[outbox_resource])
                    if resource_catalog.has(String(outbox_resource)) and outbox_amount > 0.0 and not is_nan(outbox_amount) and not is_inf(outbox_amount):
                        restored_outbox[String(outbox_resource)] = outbox_amount
            restored["outbox"] = restored_outbox
            restored["condition"] = clampf(float(restored.get("condition", 1.0)), 0.0, 1.0)
            restored["operational"] = bool(restored.get("operational", true))
            buildings.append(restored)
    if version == 1 and buildings.size() > 0:
        var warehouse_index := -1
        for index in range(buildings.size()):
            if bool(buildings[index].get("is_storage", false)):
                warehouse_index = index
                break
        if warehouse_index >= 0 and snapshot.has("resources"):
            buildings[warehouse_index]["inventory"] = snapshot.get("resources", {}).duplicate(true)
    if buildings.is_empty() or citizens.is_empty():
        return false
    if not Placement.layout_is_valid(buildings):
        return false
    if version < 5:
        for building in buildings:
            if String(building.get("type", "")) == "access_shaft" and bool(building.get("operational", false)):
                var sector: int = restored_underground.sector_for_angle(float(building.get("angle", 0.0)))
                restored_underground.create_surface_entrance(sector, String(building.get("id", "")))
    else:
        for entrance in restored_underground.get_entrances():
            var shaft_found := false
            for building in buildings:
                if String(building.get("id", "")) == String(entrance.get("shaft_id", "")) and String(building.get("type", "")) == "access_shaft" and bool(building.get("operational", false)):
                    var expected_sector: int = restored_underground.sector_for_angle(float(building.get("angle", 0.0)))
                    if expected_sector != int(entrance.get("sector", -999)):
                        return false
                    shaft_found = true
                    break
            if not shaft_found:
                return false
    _underground = restored_underground
    _research.restore_snapshot(snapshot.get("research", {}))
    var governance: Dictionary = snapshot.get("governance", {})
    _governance.policies = governance.get("policies", _governance.policies).duplicate(true)
    _governance.delegation_level = clampi(int(governance.get("delegation_level", 0)), 0, 3)
    _governance.action_log = governance.get("action_log", [])
    _governance.faction_approval = governance.get("faction_approval", _governance.faction_approval).duplicate(true)
    _population.immigration_cooldown = int(snapshot.get("population", {}).get("immigration_cooldown", 0))
    _analytics.history = snapshot.get("analytics", [])
    _tutorial.restore_snapshot(snapshot.get("tutorial", {}))
    worker_priorities = snapshot.get("worker_priorities", worker_priorities).duplicate(true)
    _logistics.shipments = restored_logistics.shipments
    _logistics.next_shipment = restored_logistics.next_shipment
    last_logistics = {}
    _routes.assign_districts(buildings)
    _assign_homes()
    _assign_workforce()
    refresh_routines()
    changed.emit()
    return true

func _record_analytics(produced: Dictionary, consumed: Dictionary) -> void:
    var ids: Array[String] = []
    for resource_id in resource_catalog:
        ids.append(String(resource_id))
    _analytics.record(day, buildings, _ledger, ids, produced, consumed, last_warnings)

func _primary_district() -> String:
    return String(buildings[0].get("district_id", "district-1")) if not buildings.is_empty() else ""

func _employment_ratio() -> float:
    var employed := 0
    for citizen in citizens:
        if not String(citizen.get("job_building_id", "")).is_empty():
            employed += 1
    return float(employed) / maxf(1.0, float(citizens.size()))

func _find_building(building_id: String) -> Dictionary:
    for building in buildings:
        if String(building.get("id", "")) == building_id:
            return building
    return {}

func _building_index(building_id: String) -> int:
    for index in range(buildings.size()):
        if String(buildings[index].get("id", "")) == building_id:
            return index
    return -1

func _residents_in_building(building_id: String) -> int:
    var amount := 0
    for citizen in citizens:
        if String(citizen.get("home_id", "")) == building_id:
            amount += 1
    return amount

func _count_type(building_type: String) -> int:
    var amount := 0
    for building in buildings:
        if String(building.get("type", "")) == building_type:
            amount += 1
    return amount

func _set_message(value: String) -> void:
    message = value
    message_changed.emit(message)
