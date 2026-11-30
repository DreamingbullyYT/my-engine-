extends RefCounted
class_name CityBudgetSystem

## Daily city budget: employed residents pay taxes into their district, operating buildings
## cost upkeep. An unpaid upkeep bill makes buildings wear out faster. Rules only; the colony
## owns the stock and applies the results.

var tax_levels: Dictionary = {}
var upkeep_default := 0.3
var upkeep_categories: Dictionary = {}
var deficit_decay := 0.02
var tax_level := "normal"
var default_level := "normal"


func configure(data: Dictionary) -> void:
    tax_levels = data.get("tax_levels", {})
    var upkeep: Dictionary = data.get("upkeep", {})
    upkeep_default = maxf(0.0, float(upkeep.get("default", 0.3)))
    upkeep_categories = upkeep.get("categories", {})
    deficit_decay = clampf(float(data.get("deficit_decay_per_day", 0.02)), 0.0, 0.2)
    default_level = String(data.get("default_tax_level", "normal"))
    if not tax_levels.has(default_level) and not tax_levels.is_empty():
        default_level = String(tax_levels.keys()[0])
    tax_level = default_level


func reset() -> void:
    tax_level = default_level


func set_tax_level(level: String) -> bool:
    if not tax_levels.has(level):
        return false
    tax_level = level
    return true


func tax_per_worker() -> float:
    return maxf(0.0, float(tax_levels.get(tax_level, {}).get("tax_per_worker", 0.0)))


func happiness_effect() -> float:
    return clampf(float(tax_levels.get(tax_level, {}).get("happiness", 0.0)), -0.3, 0.3)


## Daily upkeep of one finished, working building.
func upkeep_of(building: Dictionary) -> float:
    if int(building.get("construction_days_remaining", 0)) > 0 or not bool(building.get("operational", true)):
        return 0.0
    return maxf(0.0, float(upkeep_categories.get(String(building.get("category", "")), upkeep_default)))


## Income and bills per district. Returns {districts: {id: {income, due}}, income, due}.
func assess(buildings: Array, citizens: Array) -> Dictionary:
    var districts: Dictionary = {}
    var rate := tax_per_worker()
    for citizen in citizens:
        if String(citizen.get("job_building_id", "")).is_empty() or String(citizen.get("status", "")) == "sick":
            continue
        var district := String(citizen.get("district_id", ""))
        if district.is_empty():
            continue
        var entry: Dictionary = districts.get(district, {"income": 0.0, "due": 0.0})
        entry["income"] = float(entry["income"]) + rate
        districts[district] = entry
    for building in buildings:
        var cost := upkeep_of(building)
        if cost <= 0.0:
            continue
        var district := String(building.get("district_id", ""))
        var entry: Dictionary = districts.get(district, {"income": 0.0, "due": 0.0})
        entry["due"] = float(entry["due"]) + cost
        districts[district] = entry
    var income := 0.0
    var due := 0.0
    for district in districts:
        income += float(districts[district]["income"])
        due += float(districts[district]["due"])
    return {"districts": districts, "income": income, "due": due}


## Extra wear for a building when only part of the bill could be paid.
func deficit_wear(due: float, paid: float) -> float:
    if due <= 0.0:
        return 0.0
    return deficit_decay * clampf(1.0 - paid / due, 0.0, 1.0)


func get_snapshot() -> Dictionary:
    return {"tax_level": tax_level}


func restore_snapshot(data: Dictionary) -> void:
    var level := String(data.get("tax_level", default_level))
    tax_level = level if tax_levels.has(level) else default_level
