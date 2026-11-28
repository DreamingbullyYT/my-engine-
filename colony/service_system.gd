extends RefCounted
class_name ColonyServiceSystem

const Routes = preload("res://colony/route_system.gd")

func calculate_coverage(citizen: Dictionary, buildings: Array, service_catalog: Dictionary) -> Dictionary:
    var result: Dictionary = {}
    var citizen_district := String(citizen.get("district_id", ""))
    var citizen_angle := float(citizen.get("position_angle", 0.0))
    var route := Routes.new()
    for need in ["safety", "healthcare", "sanitation", "education", "recreation", "social"]:
        var effective_capacity := 0.0
        for building in buildings:
            if String(building.get("district_id", "")) != citizen_district:
                continue
            var service_id := String(building.get("service_id", ""))
            if service_id.is_empty():
                continue
            var service: Dictionary = service_catalog.get(service_id, {})
            if String(service.get("need", "")) != need:
                continue
            if not bool(building.get("operational", true)):
                continue
            var radius := float(service.get("radius_tiles", 8.0))
            var distance := route.route_distance_tiles(citizen_angle, float(building.get("angle", 0.0)))
            if distance > radius:
                continue
            var slots := int(building.get("worker_slots", 0))
            var workers := int(building.get("workers", 0))
            if slots > 0 and workers <= 0:
                continue
            var staff_capacity := 1.0 if slots <= 0 else minf(1.0, float(workers) / float(slots))
            var distance_factor := 1.0 - 0.35 * (distance / maxf(1.0, radius))
            var condition := clampf(float(building.get("condition", 1.0)), 0.0, 1.0)
            effective_capacity += staff_capacity * float(service.get("quality", 1.0)) * distance_factor * condition
        result[need] = clampf(effective_capacity / 1.35, 0.0, 1.0)
    return result

func daily_resource_service(ledger, buildings: Array, district_id: String, citizen_count: int) -> Dictionary:
    if citizen_count <= 0:
        return {"food": 1.0, "water": 1.0}
    var food_required := float(citizen_count) * 0.45
    var water_required := float(citizen_count) * 0.35
    var food_given: float = ledger.withdraw(buildings, district_id, "food", food_required)
    var water_given: float = ledger.withdraw(buildings, district_id, "water", water_required)
    return {
        "food": clampf(food_given / food_required, 0.0, 1.0),
        "water": clampf(water_given / water_required, 0.0, 1.0),
        "food_consumed": food_given,
        "water_consumed": water_given
    }
