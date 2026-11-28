extends Control

const WorldViewScript = preload("res://rendering/world_view.gd")
const ThemeHelper = preload("res://ui/game_theme.gd")

var _world_view
var _top_panel: PanelContainer
var _bottom_panel: PanelContainer
var _side_panel: PanelContainer
var _top_content: HBoxContainer
var _tabs_content: HBoxContainer
var _build_content: HBoxContainer
var _build_scroll: ScrollContainer
var _side_content: VBoxContainer
var _toast_label: Label
var _toast_timer: Timer
var _category := "all"
var _active_tab := "Build"
var _selected_building_id := ""
var _selected_citizen_id := ""
var _demolish_armed := false
var _city_ui_active := true
var _last_summary: Dictionary = {}

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _world_view = WorldViewScript.new()
    _world_view.name = "WorldView"
    _world_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(_world_view)
    _world_view.building_selected.connect(_on_building_selected)
    _world_view.citizen_selected.connect(_on_citizen_selected)
    _world_view.empty_tapped.connect(_on_empty_tapped)
    _world_view.placement_confirmed.connect(_on_placement_confirmed)
    _world_view.presentation_context_changed.connect(_on_presentation_context_changed)
    _create_top_bar()
    _create_bottom_bar()
    _create_side_panel()
    _create_toast()
    ColonySimulation.changed.connect(_refresh)
    ColonySimulation.message_changed.connect(_show_toast)
    SaveService.save_completed.connect(_on_save_completed)
    SaveService.load_completed.connect(_on_load_completed)
    LocaleService.locale_changed.connect(func(_locale: String): _refresh())
    _show_tab("Build")
    _refresh()

func _create_top_bar() -> void:
    _top_panel = PanelContainer.new()
    _top_panel.anchor_left = 0.0
    _top_panel.anchor_right = 1.0
    _top_panel.anchor_top = 0.0
    _top_panel.anchor_bottom = 0.0
    _top_panel.offset_left = 12.0
    _top_panel.offset_right = -12.0
    _top_panel.offset_top = 10.0
    _top_panel.offset_bottom = 78.0
    ThemeHelper.apply_panel(_top_panel, true)
    add_child(_top_panel)
    _top_content = HBoxContainer.new()
    _top_content.add_theme_constant_override("separation", 13)
    _top_panel.add_child(_top_content)

func _create_bottom_bar() -> void:
    _bottom_panel = PanelContainer.new()
    _bottom_panel.anchor_left = 0.0
    _bottom_panel.anchor_right = 1.0
    _bottom_panel.anchor_top = 1.0
    _bottom_panel.anchor_bottom = 1.0
    _bottom_panel.offset_left = 12.0
    _bottom_panel.offset_right = -12.0
    _bottom_panel.offset_top = -142.0
    _bottom_panel.offset_bottom = -10.0
    ThemeHelper.apply_panel(_bottom_panel, true)
    add_child(_bottom_panel)
    var layout := VBoxContainer.new()
    layout.add_theme_constant_override("separation", 7)
    _bottom_panel.add_child(layout)
    var tab_scroll := ScrollContainer.new()
    tab_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    tab_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    tab_scroll.custom_minimum_size.y = 44.0
    layout.add_child(tab_scroll)
    _tabs_content = HBoxContainer.new()
    _tabs_content.add_theme_constant_override("separation", 6)
    tab_scroll.add_child(_tabs_content)
    var category_picker := OptionButton.new()
    category_picker.add_item("All")
    category_picker.set_item_metadata(0, "all")
    var categories := ["housing","food","utilities","materials","industry","services","logistics","infrastructure","research","governance","economy"]
    for category in categories:
        category_picker.add_item(category.capitalize())
        category_picker.set_item_metadata(category_picker.item_count - 1, category)
    category_picker.item_selected.connect(func(index: int):
        _category = String(category_picker.get_item_metadata(index))
        _refresh_build_cards()
    )
    _tabs_content.add_child(category_picker)
    for tab in ["Build","Underground","Residents","Research","Policies","Reports","Tutorial","Settings"]:
        var button := _make_button(_tab_label(tab), func(): _show_tab(tab), tab == "Build")
        button.custom_minimum_size.x = 100.0
        _tabs_content.add_child(button)
    _build_scroll = ScrollContainer.new()
    _build_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    _build_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    _build_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    layout.add_child(_build_scroll)
    _build_content = HBoxContainer.new()
    _build_content.add_theme_constant_override("separation", 8)
    _build_scroll.add_child(_build_content)

func _create_side_panel() -> void:
    _side_panel = PanelContainer.new()
    _side_panel.anchor_left = 1.0
    _side_panel.anchor_right = 1.0
    _side_panel.anchor_top = 0.0
    _side_panel.anchor_bottom = 1.0
    _side_panel.offset_left = -310.0
    _side_panel.offset_right = -12.0
    _side_panel.offset_top = 90.0
    _side_panel.offset_bottom = -160.0
    ThemeHelper.apply_panel(_side_panel, true)
    _side_panel.visible = false
    add_child(_side_panel)
    var scroll := ScrollContainer.new()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    _side_panel.add_child(scroll)
    _side_content = VBoxContainer.new()
    _side_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _side_content.add_theme_constant_override("separation", 8)
    scroll.add_child(_side_content)

func _create_toast() -> void:
    _toast_label = Label.new()
    _toast_label.anchor_left = 0.0
    _toast_label.anchor_right = 0.72
    _toast_label.anchor_top = 0.0
    _toast_label.anchor_bottom = 0.0
    _toast_label.offset_left = 18.0
    _toast_label.offset_right = 0.0
    _toast_label.offset_top = 85.0
    _toast_label.offset_bottom = 120.0
    _toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD
    _toast_label.visible = false
    ThemeHelper.apply_label(_toast_label, 14, Color(1.0, 0.86, 0.58))
    add_child(_toast_label)
    _toast_timer = Timer.new()
    _toast_timer.one_shot = true
    _toast_timer.wait_time = 3.2
    _toast_timer.timeout.connect(func(): _toast_label.visible = false)
    add_child(_toast_timer)

func _refresh() -> void:
    if not is_instance_valid(_world_view):
        return
    var underground_state: Dictionary = ColonySimulation.get_underground_state()
    _world_view.set_world(ColonySimulation.buildings, ColonySimulation.citizens, ColonySimulation.building_catalog, ColonySimulation.day_fraction, underground_state.get("cells", []))
    _refresh_top()
    if _active_tab == "Build":
        _refresh_build_cards()
    elif _side_panel.visible:
        _show_tab(_active_tab)
    if not _selected_building_id.is_empty():
        _show_building_inspector(_selected_building_id)
    elif not _selected_citizen_id.is_empty():
        _show_citizen_inspector(_selected_citizen_id)

func _refresh_top() -> void:
    for child in _top_content.get_children():
        child.free()
    var summary: Dictionary = ColonySimulation.get_summary()
    _last_summary = summary
    var title := Label.new()
    title.text = ColonySimulation.city_name
    ThemeHelper.apply_label(title, 17, Color(0.98, 0.84, 0.54))
    title.custom_minimum_size.x = 145.0
    title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    _top_content.add_child(title)
    var people := Label.new()
    people.text = "%s  %d  ·  %d%%" % [_t("POP"), int(summary.get("population", 0)), int(float(summary.get("happiness", 0.0)) * 100.0)]
    people.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    ThemeHelper.apply_label(people, 14)
    _top_content.add_child(people)
    var day_label := Label.new()
    day_label.text = "%s %d" % [_t("DAY"), ColonySimulation.day]
    day_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    ThemeHelper.apply_label(day_label, 14, Color(0.82, 0.89, 0.83))
    _top_content.add_child(day_label)
    var stocks: Dictionary = ColonySimulation.get_resource_summary()
    for resource_id in ["food","water","energy","credits","timber","stone","metal"]:
        var stock := Label.new()
        stock.text = "%s %s" % [_resource_short(resource_id), _format_number(float(stocks.get(resource_id, 0.0)))]
        stock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        ThemeHelper.apply_label(stock, 13, _resource_color(resource_id))
        _top_content.add_child(stock)
    var spacer := Control.new()
    spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _top_content.add_child(spacer)
    var save_button := _make_button(_t("SAVE"), func(): SaveService.save_now())
    save_button.custom_minimum_size.x = 72.0
    _top_content.add_child(save_button)

func _refresh_build_cards() -> void:
    if not is_instance_valid(_build_content):
        return
    for child in _build_content.get_children():
        child.free()
    for building_type in ColonySimulation.get_available_buildings():
        var definition: Dictionary = ColonySimulation.building_catalog.get(building_type, {})
        var category := String(definition.get("category", "other"))
        if _category != "all" and category != _category:
            continue
        var costs: Dictionary = definition.get("cost", {})
        var cost_text := _cost_text(costs)
        var button := _make_button("%s\n%s" % [String(definition.get("label", building_type)), cost_text], func(): _start_placement(String(building_type)), true)
        button.custom_minimum_size = Vector2(158.0, 65.0)
        _build_content.add_child(button)
    if _build_content.get_child_count() == 0:
        var empty := Label.new()
        empty.text = _t("NO_BUILDINGS")
        ThemeHelper.apply_label(empty, 13)
        _build_content.add_child(empty)

func _start_placement(building_type: String) -> void:
    _selected_building_id = ""
    _selected_citizen_id = ""
    _side_panel.visible = false
    _world_view.set_selection()
    _world_view.begin_placement(building_type)
    _show_toast(_t("TAP_TO_PLACE"))
    _refresh_build_cards()

func _on_placement_confirmed(angle: float, building_type: String) -> void:
    if ColonySimulation.build_at(building_type, angle):
        _world_view.cancel_placement()
        _show_toast(ColonySimulation.message)
    else:
        _show_toast(ColonySimulation.message)
    _refresh()

func _on_building_selected(building_id: String) -> void:
    _selected_building_id = building_id
    _selected_citizen_id = ""
    _world_view.set_selection(building_id, "")
    _show_building_inspector(building_id)

func _on_citizen_selected(citizen_id: String) -> void:
    _selected_citizen_id = citizen_id
    _selected_building_id = ""
    _world_view.set_selection("", citizen_id)
    _show_citizen_inspector(citizen_id)

func _on_empty_tapped() -> void:
    _selected_building_id = ""
    _selected_citizen_id = ""
    if _active_tab == "Build":
        _side_panel.visible = false

func _show_building_inspector(building_id: String) -> void:
    var report: Dictionary = ColonySimulation.get_building_report(building_id)
    if report.is_empty():
        _side_panel.visible = false
        _selected_building_id = ""
        return
    _side_panel.visible = true
    _clear_side()
    _add_heading(String(report.get("label", "Building")))
    _add_text("%s · %s" % [String(report.get("category", "")), String(report.get("status", ""))])
    _add_text("%s: %d / %d" % [_t("WORKERS"), int(report.get("workers", 0)), int(report.get("worker_slots", 0))])
    _add_text("%s: %d%%" % [_t("CONDITION"), int(float(report.get("condition", 1.0)) * 100.0)])
    _add_text("%s: %d / 3" % [_t("UPGRADE"), int(report.get("upgrade_level", 0))])
    if int(report.get("construction_days", 0)) > 0:
        _add_text("%s %d" % [_t("CONSTRUCTION"), int(report.get("construction_days", 0))])
    if not report.get("inputs", {}).is_empty():
        _add_text(_t("INPUTS") + ": " + _cost_text(report.get("inputs", {})))
        _add_text(_t("OUTPUTS") + ": " + _cost_text(report.get("outputs", {})))
    if not report.get("inventory", {}).is_empty():
        _add_text(_t("LOCAL_STOCK") + ": " + _cost_text(report.get("inventory", {})))
    var deposit: Dictionary = report.get("deposit", {})
    if not deposit.is_empty():
        _add_text("Local %s deposit: %s remaining" % [String(deposit.get("resource", "")).capitalize(), _format_number(float(deposit.get("remaining", 0.0)))])
    if String(report.get("type", "")) == "access_shaft":
        _add_text("Underground connection: %s" % ("Open" if bool(report.get("underground_entrance", false)) else "Under construction"))
        _add_text("Sector: %d" % int(report.get("underground_sector", -1)))
    _add_button(_t("UPGRADE_BUILDING"), func(): ColonySimulation.upgrade_building(building_id))
    _add_button(_t("REPAIR_BUILDING"), func(): ColonySimulation.repair_building(building_id))
    if _demolish_armed:
        _add_button(_t("CONFIRM_DEMOLISH"), func():
            var success := ColonySimulation.demolish_building(building_id)
            _demolish_armed = false
            if success:
                _selected_building_id = ""
                _side_panel.visible = false
            _show_toast(ColonySimulation.message)
            _refresh()
        , true)
    else:
        _add_button(_t("DEMOLISH"), func():
            _demolish_armed = true
            _show_building_inspector(building_id)
        )
    _add_button(_t("CLOSE"), func():
        _selected_building_id = ""
        _world_view.set_selection()
        _side_panel.visible = false
    )

func _show_citizen_inspector(citizen_id: String) -> void:
    var report: Dictionary = ColonySimulation.get_citizen_report(citizen_id)
    if report.is_empty():
        _side_panel.visible = false
        _selected_citizen_id = ""
        return
    _side_panel.visible = true
    _clear_side()
    _add_heading(String(report.get("name", "Resident")))
    _add_text("%s %d · %s" % [_t("AGE"), int(report.get("age", 0)), String(report.get("status", ""))])
    _add_text("%s: %s" % [_t("HOME"), String(report.get("home", ""))])
    _add_text("%s: %s" % [_t("WORKPLACE"), String(report.get("workplace", ""))])
    _add_text("%s: %d%%" % [_t("HEALTH"), int(float(report.get("health", 0.0)) * 100.0)])
    _add_text("%s: %d%%" % [_t("HAPPINESS"), int(float(report.get("happiness", 0.0)) * 100.0)])
    _add_heading(_t("NEEDS"))
    var needs: Dictionary = report.get("needs", {})
    for need in needs:
        _add_text("%s  %d%%" % [String(need).capitalize(), int(float(needs[need]) * 100.0)])
    _add_heading(_t("HAPPINESS_FACTORS"))
    var breakdown: Dictionary = report.get("happiness_breakdown", {})
    for factor in breakdown:
        _add_text("%s  %d%%" % [String(factor).capitalize(), int(float(breakdown[factor]) * 100.0)])
    var job_picker := OptionButton.new()
    job_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    job_picker.add_item(_t("UNASSIGNED"))
    var job_ids: Array[String] = [""]
    for building in ColonySimulation.buildings:
        if int(building.get("worker_slots", 0)) > 0 and bool(building.get("operational", true)):
            job_picker.add_item(String(building.get("label", "")))
            job_ids.append(String(building.get("id", "")))
    job_picker.item_selected.connect(func(index: int):
        if index > 0:
            ColonySimulation.assign_worker(citizen_id, job_ids[index], true)
        _refresh()
    )
    _side_content.add_child(job_picker)
    _add_button(_t("CLOSE"), func():
        _selected_citizen_id = ""
        _world_view.set_selection()
        _side_panel.visible = false
    )

func _show_tab(tab: String) -> void:
    _active_tab = tab
    _selected_building_id = ""
    _selected_citizen_id = ""
    _world_view.set_selection()
    _world_view.cancel_placement()
    if tab == "Build":
        _side_panel.visible = false
        _refresh_build_cards()
        return
    _side_panel.visible = true
    _clear_side()
    match tab:
        "Underground":
            _show_underground_tab()
        "Residents":
            _show_residents_tab()
        "Research":
            _show_research_tab()
        "Policies":
            _show_policies_tab()
        "Reports":
            _show_reports_tab()
        "Tutorial":
            _show_tutorial_tab()
        "Settings":
            _show_settings_tab()
    _refresh_build_cards()

func _show_underground_tab() -> void:
    _add_heading(_t("UNDERGROUND_NETWORK"))
    var state: Dictionary = ColonySimulation.get_underground_state()
    var entrances: Array = state.get("entrances", [])
    var cells: Array = state.get("cells", [])
    var frontier: Array = state.get("frontier", [])
    _add_text("%d excavated cells · %d access shafts" % [cells.size(), entrances.size()])
    _add_text("Passages are stable. Digging is uniform and uses no support beams or collapse simulation.")
    if entrances.is_empty():
        _add_text("Build an Access Shaft from the Infrastructure category to open the first underground entrance.")
        if ColonySimulation.can_build("access_shaft"):
            _add_button("Place Access Shaft", func():
                _category = "infrastructure"
                _show_tab("Build")
                _start_placement("access_shaft")
            , true)
    else:
        _add_heading(_t("ACCESS_SHAFTS"))
        for entrance_variant in entrances:
            var entrance: Dictionary = entrance_variant
            _add_text("Sector %d · %s" % [int(entrance.get("sector", 0)), String(entrance.get("shaft_id", ""))])
    _add_heading(_t("EXCAVATED_PASSAGES"))
    if cells.is_empty():
        _add_text("No passages yet. Dig the first cell below a completed shaft.")
    else:
        for cell_variant in cells:
            var cell: Dictionary = cell_variant
            var resource_id := String(cell.get("deposit_resource", ""))
            var deposit_text := ""
            if not resource_id.is_empty() and float(cell.get("deposit_remaining", 0.0)) > 0.0:
                deposit_text = " · %s %d left" % [resource_id.capitalize(), int(round(float(cell.get("deposit_remaining", 0.0))))]
            _add_text("Sector %d · depth %d%s" % [int(cell.get("sector", 0)), int(cell.get("depth", 0)), deposit_text])
    _add_heading(_t("CONNECTED_EXCAVATION"))
    if frontier.is_empty():
        _add_text("No accessible excavation frontier is available.")
    else:
        for option_variant in frontier:
            var option: Dictionary = option_variant
            var sector_value := int(option.get("sector", 0))
            var depth_value := int(option.get("depth", 1))
            _add_button("Excavate sector %d · depth %d" % [sector_value, depth_value],
                Callable(self, "_on_excavate_pressed").bind(sector_value, depth_value))
    _add_button(_t("CLOSE"), func():
        _side_panel.visible = false
        _active_tab = "Build"
        _refresh_build_cards()
    )

func _on_excavate_pressed(sector: int, depth: int) -> void:
    if ColonySimulation.excavate_underground(sector, depth):
        _show_tab("Underground")
    else:
        _show_toast(ColonySimulation.message)

func _show_residents_tab() -> void:
    _add_heading(_t("RESIDENTS"))
    var search := LineEdit.new()
    search.placeholder_text = _t("SEARCH_RESIDENTS")
    search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _side_content.add_child(search)
    var list := VBoxContainer.new()
    list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _side_content.add_child(list)
    var refresh_list := func(query: String):
        for child in list.get_children():
            child.free()
        for citizen in ColonySimulation.citizens:
            var resident_name := String(citizen.get("name", ""))
            if not query.is_empty() and not resident_name.to_lower().contains(query.to_lower()):
                continue
            var id := String(citizen.get("id", ""))
            var label := "%s · %s · %d%%" % [resident_name, String(citizen.get("status", "")), int(float(citizen.get("happiness", 0.0)) * 100.0)]
            list.add_child(_make_button(label, func(): _on_citizen_selected(id)))
    refresh_list.call("")
    search.text_changed.connect(func(value: String): refresh_list.call(value))
    _add_text("%d residents" % ColonySimulation.citizens.size())

func _show_research_tab() -> void:
    _add_heading(_t("RESEARCH"))
    var active := ColonySimulation.get_research_state()
    if not String(active.get("active_id", "")).is_empty():
        _add_text("%s: %s (%d%%)" % [_t("ACTIVE_RESEARCH"), String(ColonySimulation.technology_catalog[active["active_id"]].get("label", active["active_id"])), int(float(active.get("progress", 0.0)) * 100.0)])
    else:
        _add_text(_t("SELECT_RESEARCH"))
    for technology_id in ColonySimulation.get_available_research():
        var tech: Dictionary = ColonySimulation.technology_catalog[technology_id]
        _add_button("%s · %s" % [String(tech.get("label", technology_id)), String(tech.get("branch", ""))], func():
            if ColonySimulation.start_research(technology_id):
                _show_toast(ColonySimulation.message)
            _show_tab("Research")
        )
    if ColonySimulation.get_available_research().is_empty():
        _add_text(_t("NO_RESEARCH"))

func _show_policies_tab() -> void:
    _add_heading(_t("CITY_POLICIES"))
    var state := ColonySimulation.get_governance_state()
    var policies: Dictionary = state.get("policies", {})
    for policy_id in policies:
        var check := CheckButton.new()
        check.text = _policy_label(String(policy_id))
        check.button_pressed = bool(policies[policy_id])
        check.toggled.connect(func(value: bool): ColonySimulation.set_policy(String(policy_id), value))
        _side_content.add_child(check)
    _add_heading(_t("MAYOR"))
    _add_text(_t("DELEGATION"))
    var delegation := HSlider.new()
    delegation.min_value = 0
    delegation.max_value = 3
    delegation.step = 1
    delegation.value = int(state.get("delegation", 0))
    delegation.value_changed.connect(func(value: float): ColonySimulation.set_mayor_delegation(int(value)))
    _side_content.add_child(delegation)
    _add_text("0 — Adviser    1 — Workforce    2 — Priorities    3 — Supply response")
    _add_heading(_t("FACTIONS"))
    var approval: Dictionary = state.get("faction_approval", {})
    for faction in approval:
        _add_text("%s  %d%%" % [String(faction).capitalize(), int(float(approval[faction]) * 100.0)])
    _add_button(_t("PROPOSE_EVENT"), func():
        ColonySimulation.open_city_event()
        _show_tab("Policies")
    )
    var event_data: Dictionary = state.get("event", {})
    if not event_data.is_empty():
        _add_heading(String(event_data.get("title", "")))
        _add_text(String(event_data.get("description", "")))
        for choice in event_data.get("choices", []):
            _add_button(String(choice.get("label", "")), func():
                ColonySimulation.resolve_city_event(String(choice.get("id", "")))
                _show_tab("Policies")
            )

func _show_reports_tab() -> void:
    _add_heading(_t("CITY_REPORT"))
    var summary := ColonySimulation.get_summary()
    _add_text("%s: %d / %d" % [_t("HOUSING"), int(summary.get("housed", 0)), int(summary.get("housing_capacity", 0))])
    _add_text("%s: %d%%" % [_t("EMPLOYMENT"), int(float(summary.get("employed", 0)) / maxf(1.0, float(summary.get("population", 1))) * 100.0)])
    _add_text("%s: %d%%" % [_t("AVERAGE_HAPPINESS"), int(float(summary.get("happiness", 0.0)) * 100.0)])
    _add_heading(_t("SEVEN_DAY_FORECAST"))
    for resource_id in ["food","water","energy","credits","metal","timber","knowledge"]:
        var forecast := ColonySimulation.get_forecast(resource_id, 7)
        var net := float(forecast.get("daily_net", 0.0))
        var projected := float(forecast.get("projected", 0.0))
        _add_text("%s: %s  (%s/day) → %s" % [_resource_short(resource_id), _format_number(projected), _format_number(net), _t("IN_7_DAYS")])
    _add_heading(_t("BOTTLENECKS"))
    for warning in ColonySimulation.last_warnings:
        _add_text("• " + warning)
    if ColonySimulation.last_warnings.is_empty():
        _add_text(_t("NO_ACTIVE_BOTTLENECKS"))

func _show_tutorial_tab() -> void:
    _add_heading(_t("TUTORIAL"))
    var step: Dictionary = ColonySimulation.get_tutorial_step()
    if step.is_empty():
        _add_text(_t("TUTORIAL_COMPLETE"))
    else:
        _add_heading(String(step.get("title", "")))
        _add_text(String(step.get("body", "")))
        _add_text("%d / 4" % (int(step.get("step_index", 0)) + 1))
    _add_button(_t("REPLAY_TUTORIAL"), func():
        ColonySimulation.replay_tutorial()
        _show_tab("Tutorial")
    )
    _add_button(_t("SKIP_TUTORIAL"), func():
        ColonySimulation.skip_tutorial()
        _show_tab("Tutorial")
    )

func _show_settings_tab() -> void:
    _add_heading(_t("SETTINGS"))
    _add_text(_t("CITY_NAME"))
    var name_input := LineEdit.new()
    name_input.text = ColonySimulation.city_name
    name_input.placeholder_text = _t("CITY_NAME")
    _side_content.add_child(name_input)
    _add_button(_t("APPLY_NAME"), func(): ColonySimulation.set_city_name(name_input.text))
    _add_heading(_t("LANGUAGE"))
    _add_button("Română", func(): LocaleService.set_locale("ro"))
    _add_button("English", func(): LocaleService.set_locale("en"))
    _add_heading(_t("SAVE_SYSTEM"))
    _add_button(_t("SAVE_NOW"), func(): SaveService.save_now())
    _add_button(_t("LOAD_SAVE"), func():
        SaveService.load_game()
        _refresh()
    )

func _clear_side() -> void:
    for child in _side_content.get_children():
        child.free()

func _add_heading(value: String) -> void:
    var label := Label.new()
    label.text = value
    ThemeHelper.apply_label(label, 17, Color(0.98, 0.84, 0.54))
    label.autowrap_mode = TextServer.AUTOWRAP_WORD
    _side_content.add_child(label)

func _add_text(value: String) -> void:
    var label := Label.new()
    label.text = value
    label.autowrap_mode = TextServer.AUTOWRAP_WORD
    ThemeHelper.apply_label(label, 13)
    _side_content.add_child(label)

func _add_button(value: String, callback: Callable, primary: bool = false) -> void:
    _side_content.add_child(_make_button(value, callback, primary))

func _make_button(value: String, callback: Callable, primary: bool = false) -> Button:
    var button := Button.new()
    button.text = value
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    ThemeHelper.apply_button(button, primary)
    button.pressed.connect(callback)
    return button

func _on_presentation_context_changed(context: int) -> void:
    _city_ui_active = context == WorldViewScript.PresentationContext.CITY_LOCAL
    _top_panel.visible = _city_ui_active
    _bottom_panel.visible = _city_ui_active
    _side_panel.visible = _city_ui_active and _side_panel.visible
    _toast_label.visible = false
    _top_panel.mouse_filter = Control.MOUSE_FILTER_STOP if _city_ui_active else Control.MOUSE_FILTER_IGNORE
    _bottom_panel.mouse_filter = Control.MOUSE_FILTER_STOP if _city_ui_active else Control.MOUSE_FILTER_IGNORE
    _side_panel.mouse_filter = Control.MOUSE_FILTER_STOP if _city_ui_active else Control.MOUSE_FILTER_IGNORE

func _show_toast(value: String) -> void:
    if not _city_ui_active:
        return
    _toast_label.text = value
    _toast_label.visible = true
    _toast_timer.start()

func _on_save_completed(success: bool, value: String) -> void:
    _show_toast(value)

func _on_load_completed(success: bool, value: String) -> void:
    _show_toast(value)
    _refresh()

func _tab_label(tab: String) -> String:
    return _t(tab.to_upper())

func _t(key: String) -> String:
    var ro := LocaleService.current_locale == "ro"
    var translations := {
        "ALL":["Toate","All"],"BUILD":["Construire","Build"],"UNDERGROUND":["Subteran","Underground"],"RESIDENTS":["Locuitori","Residents"],"RESEARCH":["Cercetare","Research"],"POLICIES":["Politici","Policies"],"REPORTS":["Rapoarte","Reports"],"TUTORIAL":["Tutorial","Tutorial"],"SETTINGS":["Setări","Settings"],"SAVE":["Salvează","Save"],"POP":["Populație","Pop"],"DAY":["Ziua","Day"],"NO_BUILDINGS":["Nicio clădire în această categorie.","No buildings in this category."],"TAP_TO_PLACE":["Atinge solul pentru amplasare.","Tap the ground to place."],"WORKERS":["Lucrători","Workers"],"CONDITION":["Stare","Condition"],"UPGRADE":["Îmbunătățire","Upgrade"],"CONSTRUCTION":["Construcție zile","Construction days"],"INPUTS":["Intrări","Inputs"],"OUTPUTS":["Ieșiri","Outputs"],"LOCAL_STOCK":["Stoc local","Local stock"],"UNDERGROUND_NETWORK":["Rețea subterană","Underground network"],"ACCESS_SHAFTS":["Puțuri de acces","Access shafts"],"EXCAVATED_PASSAGES":["Tuneluri excavate","Excavated passages"],"CONNECTED_EXCAVATION":["Extindere conectată","Connected excavation"],"UPGRADE_BUILDING":["Îmbunătățește","Upgrade building"],"REPAIR_BUILDING":["Repară","Repair building"],"CONFIRM_DEMOLISH":["Confirmă demolarea","Confirm demolition"],"DEMOLISH":["Demolare","Demolish"],"CLOSE":["Închide","Close"],"AGE":["Vârstă","Age"],"HOME":["Locuință","Home"],"WORKPLACE":["Loc de muncă","Workplace"],"HEALTH":["Sănătate","Health"],"HAPPINESS":["Fericire","Happiness"],"NEEDS":["Nevoi","Needs"],"HAPPINESS_FACTORS":["Factori fericire","Happiness factors"],"UNASSIGNED":["Nealocat","Unassigned"],"SEARCH_RESIDENTS":["Caută locuitori","Search residents"],"ACTIVE_RESEARCH":["Cercetare activă","Active research"],"SELECT_RESEARCH":["Alege o ramură de cercetare.","Select a research branch."],"NO_RESEARCH":["Nicio cercetare disponibilă.","No research available."],"CITY_POLICIES":["Politici urbane","City policies"],"MAYOR":["Primar","Mayor"],"DELEGATION":["Nivel delegare","Delegation level"],"FACTIONS":["Grupuri de interes","Interest groups"],"PROPOSE_EVENT":["Propune un eveniment","Propose an event"],"CITY_REPORT":["Raport oraș","City report"],"HOUSING":["Locuire","Housing"],"EMPLOYMENT":["Ocupare","Employment"],"AVERAGE_HAPPINESS":["Fericire medie","Average happiness"],"SEVEN_DAY_FORECAST":["Prognoză 7 zile","Seven-day forecast"],"IN_7_DAYS":["în 7 zile","in 7 days"],"BOTTLENECKS":["Blocaje","Bottlenecks"],"NO_ACTIVE_BOTTLENECKS":["Nu sunt blocaje active.","No active bottlenecks."],"TUTORIAL_COMPLETE":["Tutorial complet. Sandbox-ul este liber.","Tutorial complete. The sandbox is unrestricted."],"REPLAY_TUTORIAL":["Reia tutorialul","Replay tutorial"],"SKIP_TUTORIAL":["Sari peste tutorial","Skip tutorial"],"CITY_NAME":["Numele orașului","City name"],"APPLY_NAME":["Aplică numele","Apply name"],"LANGUAGE":["Limbă","Language"],"SAVE_SYSTEM":["Sistem salvare","Save system"],"SAVE_NOW":["Salvează acum","Save now"],"LOAD_SAVE":["Încarcă salvarea","Load save"]
    }
    if translations.has(key):
        return String(translations[key][0] if ro else translations[key][1])
    return key

func _format_number(value: float) -> String:
    return str(int(round(value)))

func _cost_text(costs: Dictionary) -> String:
    var parts: Array[String] = []
    for resource_id in costs:
        parts.append("%s %s" % [_resource_short(String(resource_id)), _format_number(float(costs[resource_id]))])
    return " · ".join(parts)

func _resource_short(resource_id: String) -> String:
    var labels := {"food":"Food","water":"Water","energy":"Energy","credits":"Cr","timber":"Timber","stone":"Stone","metal":"Metal","ore":"Ore","planks":"Planks","components":"Parts","medical_supplies":"Med","knowledge":"Know"}
    if LocaleService.current_locale == "ro":
        var romanian := {"food":"Hrană","water":"Apă","energy":"Energie","credits":"Credite","timber":"Lemn","stone":"Piatră","metal":"Metal","ore":"Minereu","planks":"Scânduri","components":"Piese","medical_supplies":"Med.","knowledge":"Cunoștințe"}
        return String(romanian.get(resource_id, resource_id))
    return String(labels.get(resource_id, resource_id))

func _resource_color(resource_id: String) -> Color:
    var colors := {"food":Color(0.81,0.78,0.45),"water":Color(0.49,0.78,0.9),"energy":Color(0.97,0.83,0.46),"credits":Color(0.78,0.84,0.61),"timber":Color(0.79,0.62,0.4),"stone":Color(0.75,0.75,0.72),"metal":Color(0.68,0.81,0.84)}
    return colors.get(resource_id, Color(0.88,0.93,0.88))

func _policy_label(policy_id: String) -> String:
    var labels := {"rationing":"Emergency rationing","safety_first":"Prioritize safety","education_fund":"Education funding"}
    return String(labels.get(policy_id, policy_id.capitalize()))
