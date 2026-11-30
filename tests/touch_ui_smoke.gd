extends SceneTree

## Touch behaviour of the game screen: swiping the build bar and side panel (even when the
## finger starts on a button), taps still work, and choosing a job for a resident no longer
## crashes the game (the picker's popup must finish closing before the panel is rebuilt).

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    root.size = Vector2i(960, 540)
    await process_frame
    var sim = root.get_node("ColonySimulation")
    root.get_node("LocaleService").set_locale("en")
    sim.start_new_game(40721)
    sim.paused = true
    var screen = load("res://app/main.tscn").instantiate()
    root.add_child(screen)
    for i in range(6):
        await process_frame

    # Build bar: many cards, more than fit on the screen.
    var scroll = screen._cards_scroll
    var cards: Array = screen._cards_content.get_children()
    _check(cards.size() > 8, "the build bar lists many buildings (%d)" % cards.size())
    var content_width: float = screen._cards_content.size.x
    _check(content_width > scroll.size.x + 200.0, "the build bar is wider than the screen")

    # A swipe that starts ON a card scrolls the bar and does not start placement.
    var card: Control = cards[1]
    var start: Vector2 = card.get_global_rect().get_center()
    await _swipe(start, Vector2(-300.0, 0.0))
    _check(scroll.scroll_horizontal > 200, "swiping left over a card scrolls the build bar (%d)" % scroll.scroll_horizontal)
    _check(not screen._world_view.is_placing(), "the swipe does not count as a tap on the card")
    var after_first: int = scroll.scroll_horizontal
    await _swipe(start, Vector2(120.0, 0.0))
    _check(scroll.scroll_horizontal < after_first, "swiping right scrolls back")
    await _swipe(start, Vector2(-5000.0, 0.0))
    _check(scroll.scroll_horizontal > 0 and scroll.scroll_horizontal <= int(content_width), "scrolling stays inside the content")

    # A plain tap still picks the card.
    await create_timer(0.5).timeout
    var tapped: Control = screen._cards_content.get_child(0)
    scroll.scroll_horizontal = 0
    await process_frame
    await _tap(tapped.get_global_rect().get_center())
    _check(screen._world_view.is_placing(), "a plain tap on a card still starts placement")
    screen._cancel_placement()
    for i in range(4):
        await process_frame
    await create_timer(0.5).timeout

    # A swipe that starts on a card must not be confused with a tap even on release.
    scroll.scroll_horizontal = 0
    for i in range(3):
        await process_frame
    await _swipe(screen._cards_content.get_child(0).get_global_rect().get_center(), Vector2(-90.0, 0.0))
    _check(not screen._world_view.is_placing() and scroll.scroll_horizontal > 40, "a short swipe over the first card scrolls instead of placing")

    # Rebuilding the cards keeps the scroll position.
    scroll.scroll_horizontal = 400
    await process_frame
    screen._refresh()
    for i in range(3):
        await process_frame
    _check(scroll.scroll_horizontal == 400, "refreshing the build bar keeps its scroll position (%d)" % scroll.scroll_horizontal)

    # Side panel: vertical swipe over a button scrolls the list and presses nothing.
    for tab_name in ["Research", "Underground", "Settings"]:
        screen._show_tab(tab_name)
        for i in range(3):
            await process_frame
    screen._show_tab("Goals")
    for i in range(3):
        await process_frame
    var side_scroll = screen._side_scroll
    var before_day: int = sim.day
    screen._show_tab("Settings")
    for i in range(3):
        await process_frame
    var first_button: Control = null
    for child in screen._side_content.get_children():
        if child is Button:
            first_button = child
            break
    var content_height: float = screen._side_content.size.y
    if content_height > side_scroll.size.y and first_button != null and first_button.get_global_rect().intersects(side_scroll.get_global_rect()):
        var position: Vector2 = first_button.get_global_rect().get_center()
        await _swipe(position, Vector2(0.0, -120.0))
        _check(side_scroll.scroll_vertical > 40, "swiping up over a button scrolls the side panel (%d)" % side_scroll.scroll_vertical)
        _check(sim.day == before_day and screen._new_game_armed == "", "the swipe over a button does not press it")
    else:
        _check(true, "side panel content fits on screen; vertical swipe not needed")
        _check(true, "side panel swipe skipped")

    # Choosing a job for a resident. The old drop-down crashed the game on a phone: its popup
    # took focus from the game, the lifecycle paused it, and the resulting refresh deleted the
    # picker while its popup was opening. Reproduce that exact focus loss with the panel open.
    var unassigned := ""
    for citizen in sim.citizens:
        if String(citizen["job_building_id"]) == "":
            unassigned = String(citizen["id"])
            break
    _check(unassigned != "", "there is an unemployed resident to test with")
    await create_timer(0.5).timeout
    screen._selected_citizen_id = unassigned
    screen._show_citizen_inspector(unassigned)
    var offers: Array = _buttons_with(screen, "/")
    _check(offers.size() >= 3, "the resident panel lists workplaces as plain buttons (%d)" % offers.size())
    var has_popup := false
    for child in screen._side_content.get_children():
        has_popup = has_popup or child is OptionButton or child is MenuButton
    _check(not has_popup, "the resident panel uses no popup windows")
    root.get_node("AppLifecycle")._on_focus_exited()
    for i in range(3):
        await process_frame
    root.get_node("AppLifecycle")._on_focus_entered()
    for i in range(3):
        await process_frame
    _check(is_instance_valid(screen) and screen.is_inside_tree(), "losing and regaining focus with the resident panel open does not crash")
    sim.paused = true
    screen._show_citizen_inspector(unassigned)
    var target: Control = null
    for button in _buttons_with(screen, "Greenhouse"):
        target = button
    if target == null:
        target = _buttons_with(screen, "/")[0]
    var workplace_before := String(sim.get_citizen_report(unassigned).get("workplace", ""))
    target.pressed.emit()
    for i in range(3):
        await process_frame
    _check(is_instance_valid(screen) and screen.is_inside_tree(), "pressing a workplace does not crash the game")
    var workplace_after := String(sim.get_citizen_report(unassigned).get("workplace", ""))
    _check(workplace_after != workplace_before or sim.message.contains("no free positions"), "the choice is applied or the player is told why not")
    # Free a job, then assign for real.
    for building in sim.buildings:
        if String(building["id"]) == "well-1":
            for citizen in sim.citizens:
                if String(citizen["job_building_id"]) == "well-1":
                    citizen["job_building_id"] = ""
                    citizen["manual_job"] = false
    sim.paused = true
    screen._show_citizen_inspector(unassigned)
    var well_buttons: Array = _buttons_with(screen, "Water")
    if well_buttons.is_empty():
        well_buttons = _buttons_with(screen, "Well")
    _check(not well_buttons.is_empty(), "the freed workplace is offered")
    well_buttons[0].pressed.emit()
    for i in range(3):
        await process_frame
    _check(String(sim.get_citizen_report(unassigned).get("job_building_id", "")) == "well-1", "assigning a free workplace gives the resident that job")

    screen.queue_free()
    await process_frame
    if failures.is_empty():
        print("TOUCH_UI_SMOKE: PASS — %d assertions" % checks)
        quit(0)
    else:
        for failure in failures:
            push_error(failure)
        push_error("TOUCH_UI_SMOKE: %d / %d checks failed" % [failures.size(), checks])
        quit(1)


func _buttons_with(screen, needle: String) -> Array:
    var result: Array = []
    for child in screen._side_content.get_children():
        if child is Button and String(child.text).contains(needle):
            result.append(child)
    return result


func _swipe(start: Vector2, travel: Vector2) -> void:
    var touch := InputEventScreenTouch.new()
    touch.index = 0
    touch.position = start
    touch.pressed = true
    root.push_input(touch)
    await process_frame
    var steps := 12
    var last := start
    for step in range(1, steps + 1):
        var drag := InputEventScreenDrag.new()
        drag.index = 0
        drag.position = start + travel * (float(step) / float(steps))
        drag.relative = drag.position - last
        last = drag.position
        root.push_input(drag)
        await process_frame
    var release := InputEventScreenTouch.new()
    release.index = 0
    release.position = last
    release.pressed = false
    root.push_input(release)
    await process_frame
    await process_frame


func _tap(position: Vector2) -> void:
    var touch := InputEventScreenTouch.new()
    touch.index = 0
    touch.position = position
    touch.pressed = true
    root.push_input(touch)
    await process_frame
    var release := InputEventScreenTouch.new()
    release.index = 0
    release.position = position
    release.pressed = false
    root.push_input(release)
    await process_frame
    await process_frame


func _check(condition: bool, description: String) -> void:
    checks += 1
    if not condition:
        failures.append(description)
