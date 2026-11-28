extends Node

signal save_completed(success: bool, message: String)
signal load_completed(success: bool, message: String)

const SAVE_PATH := "user://saves/slot_1.json"
const TEMP_PATH := "user://saves/slot_1.tmp"
const BACKUP_PATH := "user://saves/slot_1.bak"
const SAVE_INTERVAL := 60.0
var _elapsed := 0.0
var last_status := "No save loaded."

func _ready() -> void:
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://saves"))
    if FileAccess.file_exists(SAVE_PATH):
        load_game()

func _process(delta: float) -> void:
    _elapsed += delta
    if _elapsed >= SAVE_INTERVAL:
        _elapsed = 0.0
        save_now()

func save_now() -> bool:
    var snapshot: Dictionary = ColonySimulation.get_snapshot()
    if snapshot.is_empty():
        return false
    var payload := JSON.stringify(snapshot)
    var checksum := _sha256(payload)
    var envelope := JSON.stringify({"format":1,"checksum":checksum,"payload":snapshot})
    var file := FileAccess.open(TEMP_PATH, FileAccess.WRITE)
    if file == null:
        _report_save(false, "Could not open temporary save.")
        return false
    file.store_string(envelope)
    file.flush()
    file.close()
    if FileAccess.file_exists(SAVE_PATH):
        var previous := FileAccess.get_file_as_bytes(SAVE_PATH)
        var backup := FileAccess.open(BACKUP_PATH, FileAccess.WRITE)
        if backup != null:
            backup.store_buffer(previous)
            backup.flush()
            backup.close()
    var target := ProjectSettings.globalize_path(SAVE_PATH)
    var temporary := ProjectSettings.globalize_path(TEMP_PATH)
    if FileAccess.file_exists(SAVE_PATH):
        DirAccess.remove_absolute(target)
    var error := DirAccess.rename_absolute(temporary, target)
    if error != OK:
        _report_save(false, "Atomic save replacement failed: %s" % error_string(error))
        return false
    _report_save(true, "Saved day %d." % int(snapshot.get("day", 1)))
    return true

func load_game() -> bool:
    var result := _read_save(SAVE_PATH)
    if bool(result.get("valid", false)):
        var restored := ColonySimulation.restore_snapshot(result["payload"])
        _report_load(restored, "Save loaded." if restored else "Save data could not be migrated.")
        return restored
    if FileAccess.file_exists(BACKUP_PATH):
        var backup_result := _read_save(BACKUP_PATH)
        if bool(backup_result.get("valid", false)):
            var restored_backup := ColonySimulation.restore_snapshot(backup_result["payload"])
            _report_load(restored_backup, "Recovered from backup." if restored_backup else "Backup could not be migrated.")
            return restored_backup
    _report_load(false, "No valid save was found; a new settlement is available.")
    return false

func has_save() -> bool:
    return FileAccess.file_exists(SAVE_PATH) or FileAccess.file_exists(BACKUP_PATH)

func _read_save(path: String) -> Dictionary:
    if not FileAccess.file_exists(path):
        return {"valid":false}
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null:
        return {"valid":false}
    var raw := file.get_as_text()
    file.close()
    var parsed: Variant = JSON.parse_string(raw)
    if not (parsed is Dictionary):
        return {"valid":false}
    if parsed.has("payload") and parsed.has("checksum"):
        var payload: Dictionary = parsed.get("payload", {})
        var canonical := JSON.stringify(payload)
        if _sha256(canonical) != String(parsed.get("checksum", "")):
            return {"valid":false}
        return {"valid":true,"payload":payload}
    # Legacy plain JSON save from schema 1/2.
    return {"valid":true,"payload":parsed}

func _sha256(value: String) -> String:
    var context := HashingContext.new()
    context.start(HashingContext.HASH_SHA256)
    context.update(value.to_utf8_buffer())
    return context.finish().hex_encode()

func _report_save(success: bool, message: String) -> void:
    last_status = message
    save_completed.emit(success, message)

func _report_load(success: bool, message: String) -> void:
    last_status = message
    load_completed.emit(success, message)
