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

    # Underground: the dig tool works like building placement.
    sim.start_new_game(40721)
    sim._events.base_daily_chance = 0.0
    for building in sim.buildings:
        if String(building["id"]) == "generator-1":
            building["inventory"]["stone"] = 200.0
            building["inventory"]["timber"] = 60.0
            building["inventory"]["metal"] = 60.0
    screen._show_tab("Underground")
    texts = _side_texts(screen)
    _check(_has(texts, "Build an Access Shaft"), "without a shaft the Underground tab asks for one")
    _check(_buttons_with(screen, "Open the dig tool").is_empty(), "the dig tool is offered only once a shaft exists")
    sim.build_at("access_shaft", World.tile_to_angle(12.0))
    sim.paused = false
    for day_index in range(3):
        sim.advance_day()
    sim.paused = true
    screen._show_tab("Underground")
    var open_tool := _buttons_with(screen, "Open the dig tool")
    _check(open_tool.size() == 1, "with a shaft the tab offers the dig tool")
    open_tool[0].pressed.emit()
    var view = screen._world_view
    _check(view.is_digging() and screen._placement_panel.visible and not screen._bottom_panel.visible, "the dig tool replaces the build bar")
    _check(screen._placement_build.text == "Dig here" and not screen._placement_build.disabled, "the big button digs")
    _check(view.get_dig_cursor() == Vector2i(12, 1), "the cursor starts on the first cell under the shaft")
    screen._placement_build.pressed.emit()
    _check(sim.get_underground_state()["cell_count"] == 1, "pressing the big button digs the cell")
    _check(view.get_dig_cursor() == Vector2i(12, 2), "the cursor moves to the cell below, so repeated presses dig a shaft down")
    view.handle_tap_at(view.dig_cell_screen_position(11, 1))
    _check(view.get_dig_cursor() == Vector2i(11, 1) and sim.get_underground_state()["cell_count"] == 1, "tapping a lit cell only moves the cursor")
    view.handle_tap_at(view.dig_cell_screen_position(11, 1))
    _check(sim.get_underground_state()["cell_count"] == 2, "tapping the cursor cell digs it")
    view.handle_tap_at(view.dig_cell_screen_position(12, 1))
    _check(view.get_dig_cursor_kind() == "cell" and screen._side_panel.visible, "tapping a dug cell opens its options")
    texts = _side_texts(screen)
    _check(_has(texts, "Storm Shelter"), "the cell options list the facilities")
    var facility_buttons := _buttons_with(screen, "Build here:")
    var usable: Button = null
    for button in facility_buttons:
        if not button.disabled and usable == null:
            usable = button
    _check(usable != null, "at least one facility can be built in a dug cell")
    usable.pressed.emit()
    _check(sim.get_underground_facilities().size() == 1, "pressing a facility button builds it")
    _check(_has(_side_texts(screen), "Remove (35% back)"), "a built facility can be removed from the cell options")
    _buttons_with(screen, "Remove (35% back)")[0].pressed.emit()
    _check(sim.get_underground_facilities().is_empty(), "pressing remove takes the facility away")
    _check(_buttons_with(screen, "Remove (35% back)").is_empty(), "the pressed button does not linger after the panel rebuilds")
    view._zoom = 4.0
    view.set_dig_cursor(12, 2, "dig")
    for press in range(14):
        screen._placement_build.pressed.emit()
    var deep_cursor: Vector2i = view.get_dig_cursor()
    var cursor_screen: Vector2 = view.dig_cell_screen_position(deep_cursor.x, deep_cursor.y)
    _check(deep_cursor.y >= 12 and view.get_dig_scroll() > 0.0, "digging down scrolls the view (%.1f)" % view.get_dig_scroll())
    _check(cursor_screen.y > 0.0 and cursor_screen.y < view.size.y - view._inset_bottom, "the cursor stays above the tool bar when digging deep")
    var scroll_before: float = view.get_dig_scroll()
    view._scroll_dig(60.0)
    _check(view.get_dig_scroll() < scroll_before, "dragging down scrolls back up")
    var before_cells: int = sim.get_underground_state()["cell_count"]
    view.handle_tap_at(view.dig_cell_screen_position(30, 2))
    _check(sim.get_underground_state()["cell_count"] == before_cells, "tapping rock that cannot be reached digs nothing")
    screen._placement_cancel.pressed.emit()
    _check(not view.is_digging() and screen._bottom_panel.visible and not screen._placement_panel.visible, "Done returns to the build bar")
    _check(screen._placement_cancel.text == "Cancel" and screen._placement_build.text == "Build here", "the shared bar gets its building labels back")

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
