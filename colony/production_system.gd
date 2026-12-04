extends RefCounted
class_name ColonyProductionSystem

const World = preload("res://world/home_world_definition.gd")

func run_day(buildings: Array, citizens: Array, ledger, recipes: Dictionary, priorities: Dictionary, deposits, logistics = null, output_modifiers: Dictionary = {}) -> Dictionary:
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
        var missing_deliveries: Array[String] = []
        for resource_id in inputs:
            var required := float(inputs[resource_id]) * output_factor
            var delivered_by_logistics: bool = logistics != null and logistics.is_hauled(String(resource_id))
            # Hauled goods must already be in the building's own input buffer; the rest is network supply.
            var available: float = float(building.get("inventory", {}).get(String(resource_id), 0.0)) if delivered_by_logistics else ledger.total(buildings, String(resource_id), district_id)
            if available <= 0.0:
                input_ratio = 0.0
                if delivered_by_logistics:
                    missing_deliveries.append(String(resource_id))
                    continue
                break
            input_ratio = minf(input_ratio, minf(1.0, available / maxf(required, 0.0001)))
        output_factor *= input_ratio

        var deposit_spec: Dictionary = recipe.get("deposit", {})
        var deposit_resource := String(deposit_spec.get("resource", ""))
        var deposit_rate := float(deposit_spec.get("units_per_day", 0.0))
        var deposit_sector := 0
        var deposit_outputs: Dictionary = recipe.get("outputs", {})
        if not deposit_resource.is_empty():
            if deposit_rate <= 0.0 or not deposit_outputs.has(deposit_resource):
                warnings.append("%s has an invalid deposit recipe." % String(building.get("label", recipe_id)))
                continue
            if absf(float(deposit_outputs.get(deposit_resource, 0.0)) - deposit_rate) > 0.0001:
                warnings.append("%s deposit yield does not match its stored output." % String(building.get("label", recipe_id)))
                continue
            deposit_sector = deposits.sector_for_angle(float(building.get("angle", World.CITY_CENTER_ANGLE)))
            var deposit_available: float = deposits.get_available(deposit_sector, deposit_resource)
            if deposit_available <= 0.0001:
                warnings.append("%s has exhausted its local %s deposit." % [String(building.get("label", recipe_id)), deposit_resource])
                continue
            var requested_deposit := deposit_rate * output_factor
            var deposit_ratio := minf(1.0, deposit_available / maxf(requested_deposit, 0.0001))
            output_factor *= deposit_ratio

        if output_factor <= 0.0001:
            if not missing_deliveries.is_empty():
                warnings.append("%s is waiting for %s to be delivered." % [String(building.get("label", recipe_id)), ", ".join(missing_deliveries)])
            else:
                warnings.append("%s is waiting for inputs or utilities." % String(building.get("label", recipe_id)))
            continue
        for resource_id in inputs:
            var required := float(inputs[resource_id]) * output_factor
            var consumed_amount: float
            if logistics != null and logistics.is_hauled(String(resource_id)):
                var buffer: Dictionary = building.get("inventory", {})
                consumed_amount = minf(required, float(buffer.get(String(resource_id), 0.0)))
                buffer[String(resource_id)] = float(buffer.get(String(resource_id), 0.0)) - consumed_amount
                building["inventory"] = buffer
            else:
                consumed_amount = ledger.withdraw(buildings, district_id, String(resource_id), required)
            consumed[String(resource_id)] = float(consumed.get(String(resource_id), 0.0)) + consumed_amount
        var extracted_amount := 0.0
        if not deposit_resource.is_empty():
            var extraction_amount := deposit_rate * output_factor
            extracted_amount = deposits.extract(deposit_sector, deposit_resource, extraction_amount)
            if extracted_amount + 0.0001 < extraction_amount:
                deposits.return_unstored(deposit_sector, deposit_resource, extracted_amount)
                warnings.append("%s could not complete its local extraction." % String(building.get("label", recipe_id)))
                continue

        var outputs: Dictionary = recipe.get("outputs", {})
        for resource_id in outputs:
            var amount := float(outputs[resource_id]) * output_factor * float(output_modifiers.get(String(resource_id), 1.0))
            var accepted: float
            var network: bool = ledger.is_network(String(resource_id))
            if logistics != null and logistics.is_hauled(String(resource_id)):
                accepted = logistics.stage_output(building, String(resource_id), amount)
            else:
                accepted = ledger.deposit(buildings, district_id, String(resource_id), amount)
                if network:
                    # A full network (batteries full, vault full) wastes the surplus; it blocks nothing.
                    accepted = amount
            if not deposit_resource.is_empty() and String(resource_id) == deposit_resource and accepted + 0.0001 < extracted_amount:
                deposits.return_unstored(deposit_sector, deposit_resource, extracted_amount - accepted)
            produced[String(resource_id)] = float(produced.get(String(resource_id), 0.0)) + accepted
            if accepted + 0.0001 < amount:
                warnings.append("%s is blocked by storage or transport capacity." % String(building.get("label", recipe_id)))
        buildings[index] = building
    return {"produced": produced, "consumed": consumed, "warnings": warnings}
