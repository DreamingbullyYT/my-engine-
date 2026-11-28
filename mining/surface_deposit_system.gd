extends RefCounted
class_name SurfaceDepositSystem

const World = preload("res://world/home_world_definition.gd")
const SNAPSHOT_SCHEMA := 1
const SUPPORTED_RESOURCES := ["timber", "stone", "ore"]
const HASH_MODULUS := 2147483647

var _world_seed := 40721
var _sectors: Dictionary = {}

func reset(world_seed: int) -> void:
    _world_seed = world_seed
    _sectors.clear()

func sector_for_angle(angle: float) -> int:
    return _normalize_sector(int(round(World.angle_to_tile(angle))))

func get_available(sector: int, resource_id: String) -> float:
    if not SUPPORTED_RESOURCES.has(resource_id):
        return 0.0
    var normalized := _normalize_sector(sector)
    _ensure_sector(normalized)
    var record: Dictionary = _sectors[str(normalized)]
    var deposits: Dictionary = record.get("deposits", {})
    return maxf(0.0, float(deposits.get(resource_id, 0.0)))

func extract(sector: int, resource_id: String, requested: float) -> float:
    if requested <= 0.0 or not SUPPORTED_RESOURCES.has(resource_id):
        return 0.0
    var normalized := _normalize_sector(sector)
    _ensure_sector(normalized)
    var record: Dictionary = _sectors[str(normalized)]
    var deposits: Dictionary = record.get("deposits", {})
    var available := maxf(0.0, float(deposits.get(resource_id, 0.0)))
    var taken := minf(available, requested)
    deposits[resource_id] = available - taken
    record["deposits"] = deposits
    _sectors[str(normalized)] = record
    return taken

func return_unstored(sector: int, resource_id: String, amount: float) -> bool:
    if amount <= 0.0 or not SUPPORTED_RESOURCES.has(resource_id):
        return false
    var normalized := _normalize_sector(sector)
    _ensure_sector(normalized)
    var record: Dictionary = _sectors[str(normalized)]
    var deposits: Dictionary = record.get("deposits", {})
    deposits[resource_id] = maxf(0.0, float(deposits.get(resource_id, 0.0))) + amount
    record["deposits"] = deposits
    _sectors[str(normalized)] = record
    return true

func inspect(sector: int, resource_id: String) -> Dictionary:
    if not SUPPORTED_RESOURCES.has(resource_id):
        return {"sector": _normalize_sector(sector), "resource": resource_id, "known": false, "remaining": 0.0}
    var normalized := _normalize_sector(sector)
    _ensure_sector(normalized)
    var record: Dictionary = _sectors[str(normalized)]
    var deposits: Dictionary = record.get("deposits", {})
    var amount := maxf(0.0, float(deposits.get(resource_id, 0.0)))
    return {
        "sector": normalized,
        "resource": resource_id,
        "known": true,
        "remaining": amount,
        "exhausted": amount <= 0.0001
    }

func get_snapshot() -> Dictionary:
    return {
        "schema_version": SNAPSHOT_SCHEMA,
        "world_seed": _world_seed,
        "sectors": _sectors.duplicate(true)
    }

func restore_snapshot(snapshot: Dictionary) -> bool:
    if int(snapshot.get("schema_version", 0)) != SNAPSHOT_SCHEMA:
        return false
    var raw_sectors: Variant = snapshot.get("sectors", {})
    if not (raw_sectors is Dictionary):
        return false
    var restored: Dictionary = {}
    for key in raw_sectors:
        var raw_record: Variant = raw_sectors[key]
        if not (raw_record is Dictionary):
            return false
        var sector := _normalize_sector(int(raw_record.get("sector", int(key))))
        var raw_deposits: Variant = raw_record.get("deposits", {})
        if not (raw_deposits is Dictionary):
            return false
        var deposits: Dictionary = {}
        for resource_id in raw_deposits:
            var id := String(resource_id)
            if not SUPPORTED_RESOURCES.has(id):
                return false
            var amount := float(raw_deposits[resource_id])
            if not (amount >= 0.0 and amount <= 1000000000.0):
                return false
            deposits[id] = amount
        restored[str(sector)] = {"sector": sector, "deposits": deposits}
    _world_seed = int(snapshot.get("world_seed", 40721))
    _sectors = restored
    return true

func _ensure_sector(sector: int) -> void:
    var key := str(sector)
    if _sectors.has(key):
        return
    var deposits: Dictionary = {}
    var timber_roll := _stable_roll(sector, 17) % 100
    var stone_roll := _stable_roll(sector, 41) % 100
    var ore_roll := _stable_roll(sector, 73) % 100
    # Surface timber represents a finite patch of harvestable vegetation.
    # Stone and ore are independent finite geological deposits.
    if timber_roll < 48:
        deposits["timber"] = 80.0 + float(_stable_roll(sector, 89) % 121)
    if stone_roll < 38:
        deposits["stone"] = 100.0 + float(_stable_roll(sector, 97) % 181)
    if ore_roll < 24:
        deposits["ore"] = 50.0 + float(_stable_roll(sector, 101) % 131)
    _sectors[key] = {"sector": sector, "deposits": deposits}

func _stable_roll(sector: int, channel: int) -> int:
    return int(posmod(
        int(_world_seed) * 48271
        + int(sector) * 69621
        + channel * 13007,
        HASH_MODULUS
    ))

func _normalize_sector(sector: int) -> int:
    var sector_count := maxi(1, int(round(TAU * World.RADIUS / World.TILE_ARC_LENGTH)))
    var half := int(sector_count / 2)
    return int(posmod(sector + half, sector_count)) - half
