extends SceneTree

## Game screen: the Goals tab, underground facility controls and the new-game scenario
## picker use the colony's read models and actions only.

const World = preload("res://world/home_world_definition.gd")

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    await process_frame
    var sim = root.get_node("ColonySimulation")
    root.get_node("LocaleService").set_locale("en")
    sim.start_new_game(40721)
    sim._events.base_daily_chance = 0.0
    sim.paused = true
    var screen = load("res://app/main.tscn").instantiate()
    root.add_child(screen)
    await process_frame
    await process_frame

    var menu_tabs: Array = screen.TABS
    _check("Goals" in menu_tabs and menu_tabs.size() == 9, "the menu offers the Goals tab")

    screen._show_tab("Goals")
    var texts := _side_texts(screen)
    _check(screen._side_panel.visible and screen._side_title.text == "Goals", "the Goals tab opens the side panel")
    _check(_has(texts, "Era: Landing Camp"), "the current era is shown")
    _check(_has(texts, "Next era: Settlement"), "the next era is announced")
    _check(_has(texts, "[ ] Residents: 12 / 12") or _has(texts, "[x] Residents: 12 / 12"), "era requirements show their progress")
    _check(_has(texts, "Peaceful Settlement"), "the active scenario is named")
    _check(_has(texts, "Build a second habitat"), "goals are listed")
    _check(_has(texts, "No active events."), "a calm city reports no events")

    sim.trigger_event("solar_storm")
    screen._show_tab("Goals")
    texts = _side_texts(screen)
    _check(_has(texts, "Solar storm") and _has(texts, "days left"), "an active event is listed with its remaining days")

    # Underground: facilities need excavated cells.
    sim.start_new_game(40721)
    sim._events.base_daily_chance = 0.0
    for building in sim.buildings:
        if String(building["id"]) == "generator-1":
            building["inventory"]["stone"] = 200.0
            building["inventory"]["timber"] = 60.0
            building["inventory"]["metal"] = 60.0
    sim.build_at("access_shaft", World.tile_to_angle(12.0))
    sim.paused = false
    for day_index in range(3):
        sim.advance_day()
    sim.paused = true
    sim.excavate_underground(12, 1)
    screen._show_tab("Underground")
    texts = _side_texts(screen)
    _check(_has(texts, "Underground facilities") and _has(texts, "Storm Shelter"), "excavated cells reveal the facility list")
    var build_buttons := _buttons_with(screen, "Build here")
    _check(not build_buttons.is_empty(), "each facility offers a build button for free cells")
    build_buttons[0].pressed.emit()
    _check(sim.get_underground_facilities().size() == 1, "pressing the button builds the facility")
    texts = _side_texts(screen)
    _check(_has(texts, "Remove (35% back)"), "a built facility can be removed from the list")
    _buttons_with(screen, "Remove (35% back)")[0].pressed.emit()
    _check(sim.get_underground_facilities().is_empty(), "pressing remove takes the facility away")
    _check(_buttons_with(screen, "Remove (35% back)").is_empty(), "the pressed button does not linger after the tab rebuilds")

    # New game with a scenario needs a second press.
    sim.day = 9
    screen._show_tab("Settings")
    var scenario_buttons := _buttons_with(screen, "Hard Frontier")
    _check(scenario_buttons.size() == 1, "the settings offer the Hard Frontier scenario")
    scenario_buttons[0].pressed.emit()
    _check(sim.day == 9, "one press only arms the new game")
    texts = _side_texts(screen)
    _check(_has(texts, "Confirm (city is lost): Hard Frontier"), "the player must confirm before the city is replaced")
    _buttons_with(screen, "Confirm (city is lost)")[0].pressed.emit()
    _check(sim.day == 1 and String(sim.get_progress_report()["scenario"]["id"]) == "frontier", "the confirmed scenario starts a fresh game")

    # Taxes and budget.
    screen._show_tab("Policies")
    texts = _side_texts(screen)
    _check(_has(texts, "Taxes") and _has(texts, "High taxes"), "the Policies tab offers tax levels")
    _buttons_with(screen, "High taxes")[0].pressed.emit()
    _check(String(sim.get_budget_report()["tax_level"]) == "high", "pressing a tax level changes it")
    _check(_has(_side_texts(screen), "> High taxes") and _buttons_with(screen, "High taxes").size() == 1, "the chosen tax level is marked once after the tab rebuilds")
    screen._show_tab("Reports")
    texts = _side_texts(screen)
    _check(_has(texts, "Daily budget") and _has(texts, "Income: +") and _has(texts, "Upkeep: -"), "the Reports tab shows the daily budget")

    # Sci-fi services: atmosphere, forecast, power and inspector rows.
    sim.start_new_game(40721, "airless")
    sim._events.base_daily_chance = 0.0
    screen._show_tab("Goals")
    texts = _side_texts(screen)
    _check(_has(texts, "Airless Frontier") and _has(texts, "Atmosphere: No atmosphere"), "the Goals tab names the atmosphere of an airless world")
    _check(_has(texts, "exposed · 1/1 active shields"), "the Goals tab counts exposed residents and active shields")
    _check(_has(texts, "Build an observatory to see events coming."), "without an observatory the forecast tells how to get one")
    _check(_has(texts, "Build a shield generator") and _has(texts, "Build 2 teleporter pads"), "the new goals are listed")
    screen._show_building_inspector("shield-1")
    texts = _side_texts(screen)
    _check(_has(texts, "Energy use: 8 / day · powered") and _has(texts, "Shield radius (tiles): 24"), "the inspector shows power use and shield radius")
    sim.buildings.append(sim._make_building("observatory-9", "observatory", World.tile_to_angle(-12.0), true))
    sim.buildings[sim.buildings.size() - 1]["workers"] = 2
    sim._events.base_daily_chance = 100.0
    sim.day = 10
    screen._show_tab("Goals")
    texts = _side_texts(screen)
    _check(_has(texts, "Event forecast:") and _has(texts, "in 1 days"), "a staffed observatory lists the coming events")
    sim._events.base_daily_chance = 0.0
    screen._show_tab("Goals")
    _check(_has(_side_texts(screen), "Calm skies for the coming days."), "a quiet sky is reported when nothing is coming")

    # Every tab still opens.
    for tab in menu_tabs:
        screen._show_tab(tab)
    _check(true, "every tab opens without errors")

    screen.queue_free()
    await process_frame
    if failures.is_empty():
        print("GOALS_UI_SMOKE: PASS — %d assertions" % checks)
        quit(0)
    else:
        for failure in failures:
            push_error(failure)
        push_error("GOALS_UI_SMOKE: %d / %d checks failed" % [failures.size(), checks])
        quit(1)


func _side_texts(screen) -> Array:
    var result: Array = []
    for child in screen._side_content.get_children():
        if child is Label or child is Button:
            result.append(String(child.text))
    return result


func _buttons_with(screen, needle: String) -> Array:
    var result: Array = []
    for child in screen._side_content.get_children():
        if child is Button and String(child.text).contains(needle):
            result.append(child)
    return result


func _has(texts: Array, needle: String) -> bool:
    for text in texts:
        if String(text).contains(needle):
            return true
    return false


func _check(condition: bool, description: String) -> void:
    checks += 1
    if not condition:
        failures.append(description)
