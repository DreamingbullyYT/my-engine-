extends RefCounted
class_name ColonyTutorialSystem

const STEPS := [
    {"id":"build_homes","title":"A place to live","body":"Check housing capacity and give every new resident a home.","goal":"house_all"},
    {"id":"stabilize_supplies","title":"Keep supplies stable","body":"Connect a food producer, water source and power supply to your district.","goal":"essential_stocks"},
    {"id":"create_jobs","title":"Build a working city","body":"Add productive buildings and assign workers where they matter.","goal":"employed"},
    {"id":"research","title":"Plan the next generation","body":"Build a research institute and unlock a technology branch.","goal":"research"}
]

var enabled := true
var step_index := 0
var completed := false

func current_step() -> Dictionary:
    if completed or step_index >= STEPS.size():
        return {}
    var result: Dictionary = STEPS[step_index].duplicate(true)
    result["step_index"] = step_index
    return result

func skip() -> void:
    enabled = false
    completed = true

func replay() -> void:
    enabled = true
    completed = false
    step_index = 0

func update_progress(summary: Dictionary) -> bool:
    if not enabled or completed:
        return false
    var goal := String(STEPS[step_index].get("goal", ""))
    var done := false
    match goal:
        "house_all":
            done = int(summary.get("unhoused", 1)) == 0
        "essential_stocks":
            done = float(summary.get("food", 0.0)) > 20.0 and float(summary.get("water", 0.0)) > 20.0
        "employed":
            done = int(summary.get("employed", 0)) >= 3
        "research":
            done = int(summary.get("completed_research", 0)) > 0
    if done:
        step_index += 1
        if step_index >= STEPS.size():
            completed = true
        return true
    return false

func get_snapshot() -> Dictionary:
    return {"enabled": enabled, "step_index": step_index, "completed": completed}

func restore_snapshot(data: Dictionary) -> void:
    enabled = bool(data.get("enabled", true))
    step_index = clampi(int(data.get("step_index", 0)), 0, STEPS.size())
    completed = bool(data.get("completed", false)) or step_index >= STEPS.size()
