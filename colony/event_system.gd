extends RefCounted
class_name CityEventSystem

## Deterministic random events (storms, droughts, fires, traders ...). Rolls depend only on
## the world seed and the day, so a replay or a reload gives the same history.

var events: Array = []
var base_daily_chance := 0.14
var min_day := 5
var prices: Dictionary = {}
var trade: Dictionary = {}
var active: Array[Dictionary] = []
var log: Array[Dictionary] = []


func configure(data: Dictionary) -> void:
    events = data.get("events", [])
    base_daily_chance = clampf(float(data.get("base_daily_chance", base_daily_chance)), 0.0, 1.0)
    min_day = maxi(1, int(data.get("min_day", min_day)))
    prices = data.get("prices", {})
    trade = data.get("trade", {})


func reset() -> void:
    active.clear()
    log.clear()


func definition(event_id: String) -> Dictionary:
    for entry in events:
        if String(entry.get("id", "")) == event_id:
            return entry
    return {}


## Event id rolled for a day, or "". Same seed + day + rate always give the same answer.
func roll(world_seed: int, day: int, rate: float) -> String:
    if day < min_day or events.is_empty():
        return ""
    var rng := RandomNumberGenerator.new()
    rng.seed = hash([world_seed, day, 7919])
    if rng.randf() >= clampf(base_daily_chance * rate, 0.0, 1.0):
        return ""
    var total := 0.0
    for entry in events:
        total += float(entry.get("weight", 1.0))
    var pick := rng.randf() * total
    for entry in events:
        pick -= float(entry.get("weight", 1.0))
        if pick <= 0.0:
            return String(entry.get("id", ""))
    return String(events[events.size() - 1].get("id", ""))


## Starts an event: lasting ones become active, all are logged.
func start(event_id: String, day: int) -> Dictionary:
    var entry := definition(event_id)
    if entry.is_empty():
        return {}
    var duration := int(entry.get("duration", 0))
    if duration > 0:
        var replaced := false
        for item in active:
            if String(item["id"]) == event_id:
                item["days_left"] = duration
                replaced = true
        if not replaced:
            active.append({"id": event_id, "days_left": duration})
    log.append({"day": day, "id": event_id})
    while log.size() > 24:
        log.pop_front()
    return entry


## Product of all active output modifiers, per resource.
func output_modifiers() -> Dictionary:
    var result: Dictionary = {}
    for item in active:
        var entry := definition(String(item["id"]))
        var output: Dictionary = entry.get("output", {})
        for resource_id in output:
            result[String(resource_id)] = float(result.get(String(resource_id), 1.0)) * float(output[resource_id])
    return result


func advance_day() -> void:
    var remaining: Array[Dictionary] = []
    for item in active:
        item["days_left"] = int(item["days_left"]) - 1
        if int(item["days_left"]) > 0:
            remaining.append(item)
    active = remaining


func get_snapshot() -> Dictionary:
    return {"active": active.duplicate(true), "log": log.duplicate(true)}


func restore_snapshot(data: Dictionary) -> void:
    active.clear()
    log.clear()
    for item in data.get("active", []):
        if item is Dictionary and not definition(String(item.get("id", ""))).is_empty() and int(item.get("days_left", 0)) > 0:
            active.append({"id": String(item["id"]), "days_left": mini(int(item["days_left"]), 30)})
    for entry in data.get("log", []):
        if entry is Dictionary and not definition(String(entry.get("id", ""))).is_empty():
            log.append({"day": int(entry.get("day", 0)), "id": String(entry["id"])})
