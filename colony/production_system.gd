extends RefCounted
class_name ColonyProductionSystem

const Ledger = preload("res://colony/resource_ledger.gd")

func run_day(buildings: Array, citizens: Array, ledger, recipes: Dictionary, priorities: Dictionary = {}) -> Dictionary:
    var produced: Dictionary = {}
    var consumed: Dictionary = {}
    var warnings: Array[String] = []
    for index in range(buildings.size()):
        var building: Dictionary = buildings[index]
        var recipe_id := String(building.get("recipe_id", ""))
        if not bool(building.get("operational", true)) or float(building.get("condition", 1.0)) < 0.25:
            continue
        if recipe_id.is_empty():
            continue
        var recipe: Dictionary = recipes.get(recipe_id, {})
        if recipe.is_empty():
            continue
        var slots := int(building.get("worker_slots", 0))
        var workers := int(building.get("workers", 0))
        if slots > 0 and workers <= 0:
            warnings.append("%s has no workers." % String(building.get("label", recipe_id)))
            continue
        var district_id := String(building.get("district_id", ""))
        var output_factor := 1.0 if slots <= 0 else clampf(float(workers) / float(slots), 0.0, 1.0)
        var happiness_total := 0.0
        var worker_count := 0
        for citizen in citizens:
            if String(citizen.get("job_building_id", "")) == String(building.get("id", "")):
                happiness_total += float(citizen.get("happiness", 0.5))
                worker_count += 1
        if worker_count > 0:
            output_factor *= 0.75 + 0.5 * (happiness_total / float(worker_count))
        output_factor *= float(priorities.get(String(building.get("type", "")), 1.0))
        output_factor *= clampf(float(building.get("condition", 1.0)), 0.0, 1.0)
        output_factor *= 1.0 + float(building.get("upgrade_level", 0)) * 0.15
        output_factor *= float(recipe.get("base_output", 1.0))
        var inputs: Dictionary = recipe.get("inputs", {})
        var input_ratio := 1.0
        for resource_id in inputs:
            var required := float(inputs[resource_id]) * output_factor
            var available: float = ledger.total(buildings, String(resource_id), district_id)
            if available <= 0.0:
                input_ratio = 0.0
                break
            input_ratio = minf(input_ratio, minf(1.0, available / maxf(required, 0.0001)))
        output_factor *= input_ratio
        if output_factor <= 0.0001:
            warnings.append("%s is waiting for inputs or utilities." % String(building.get("label", recipe_id)))
            continue
        for resource_id in inputs:
            var required := float(inputs[resource_id]) * output_factor
            var consumed_amount: float = ledger.withdraw(buildings, district_id, String(resource_id), required)
            consumed[String(resource_id)] = float(consumed.get(String(resource_id), 0.0)) + consumed_amount
        var outputs: Dictionary = recipe.get("outputs", {})
        for resource_id in outputs:
            var amount := float(outputs[resource_id]) * output_factor
            var accepted: float = ledger.deposit(buildings, district_id, String(resource_id), amount)
            produced[String(resource_id)] = float(produced.get(String(resource_id), 0.0)) + accepted
            if accepted + 0.0001 < amount:
                warnings.append("%s is blocked by storage capacity." % String(building.get("label", recipe_id)))
        buildings[index] = building
    return {"produced": produced, "consumed": consumed, "warnings": warnings}
