extends Control

## Persistent main game screen: top status bar, build-card bar, tap-to-place
## placement bar, menu sheet and a side panel for inspectors and management tabs.
## It adapts read-only colony state for the WorldView and sends player intent to
## ColonySimulation; it owns no simulation state. All targets are touch-sized and
## respect the device safe area.

const WorldViewScript = preload("res://rendering/world_view.gd")
const ThemeHelper = preload("res://ui/game_theme.gd")
const PixelIcon = preload("res://ui/widgets/pixel_icon.gd")
const SwipeScrollScript = preload("res://ui/widgets/swipe_scroll.gd")
const BuildingCard = preload("res://ui/widgets/building_card.gd")
const StatBar = preload("res://ui/widgets/stat_bar.gd")

const TOP_HEIGHT := 56.0
const BOTTOM_HEIGHT := 112.0
const SIDE_WIDTH := 380.0
const MARGIN := 10.0
const SETTINGS_PATH := "user://settings.cfg"
const CATEGORIES := ["all", "housing", "food", "utilities", "materials", "industry", "services", "logistics", "infrastructure", "research", "governance", "economy", "defense"]
const TABS := ["Build", "Goals", "Underground", "Residents", "Research", "Policies", "Reports", "Tutorial", "Settings"]
const CHIP_RESOURCES := ["food", "water", "energy", "credits", "metal", "timber", "stone"]

var _world_view
var _top_panel: PanelContainer
var _top_content: HBoxContainer
var _bottom_panel: PanelContainer
var _cards_scroll
var _side_scroll
var _cards_content: HBoxContainer
var _category_button: Button
var _category_sheet: PanelContainer
var _placement_panel: PanelContainer
var _placement_title: Label
var _placement_hint: Label
var _placement_build: Button
var _placement_cancel: Button
var _dig_button: Button
var _dig_label: Label
var _dig_active := false
var _dig_cell_panel := Vector2i(0, 0)
var _placement_cost: HBoxContainer
var _menu_panel: PanelContainer
var _side_panel: PanelContainer
var _side_title: Label
var _side_content: VBoxContainer
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_timer: Timer
var _perf_label: Label
var _title_label: Label
var _chip_labels: Dictionary = {}
var _category := "all"
var _active_tab := "Build"
var _selected_building_id := ""
var _selected_citizen_id := ""
var _demolish_armed := false
var _new_game_armed := ""
var _city_ui_active := true
var _ghost_valid := false
var _safe := Vector4.ZERO
var _perf_timer := 0.0
var _show_perf := false
var _reduced_motion := false
var _ui_scale := 1.0


func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _load_settings()
    _world_view = WorldViewScript.new()
    _world_view.name = "WorldView"
    _world_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(_world_view)
    _world_view.building_selected.connect(_on_building_selected)
    _world_view.citizen_selected.connect(_on_citizen_selected)
    _world_view.empty_tapped.connect(_on_empty_tapped)
    _world_view.placement_confirmed.connect(_on_placement_confirmed)
    _world_view.placement_changed.connect(_on_placement_changed)
    _world_view.dig_cell_tapped.connect(_on_dig_cell_tapped)
    _world_view.presentation_context_changed.connect(_on_presentation_context_changed)
    _world_view.set_placement_validator(func(building_type: String, angle: float, elevation: int) -> bool:
        return ColonySimulation.can_place_at(building_type, angle, elevation))
    _world_view.set_reduced_motion(_reduced_motion)
    _create_top_bar()
    _create_bottom_bar()
    _create_placement_bar()
    _create_side_panel()
    _create_menu()
    _create_category_sheet()
    _create_toast()
    _create_perf_label()
    ColonySimulation.changed.connect(_refresh)
    ColonySimulation.routines_updated.connect(_on_routines_updated)
    ColonySimulation.message_changed.connect(_show_toast)
    SaveService.save_completed.connect(_on_save_completed)
    SaveService.load_completed.connect(_on_load_completed)
    LocaleService.locale_changed.connect(func(_locale: String): _refresh())
    get_viewport().size_changed.connect(_apply_layout)
    _apply_ui_scale()
    _apply_layout()
    _refresh()


func _process(delta: float) -> void:
    if not _show_perf:
        return
    _perf_timer += delta
    if _perf_timer < 0.5:
        return
    _perf_timer = 0.0
    _perf_label.text = "%d fps · draw %.1f ms · %d buildings · %d residents (%d visible)" % [
        Engine.get_frames_per_second(), _world_view.get_last_draw_ms(),
        ColonySimulation.buildings.size(), ColonySimulation.citizens.size(), _world_view.get_visible_walker_count()]


# ------------------------------------------------------------------ layout

func _create_top_bar() -> void:
    _top_panel = PanelContainer.new()
    ThemeHelper.apply_panel(_top_panel, true)
    add_child(_top_panel)
    _top_content = HBoxContainer.new()
    _top_content.add_theme_constant_override("separation", 10)
    _top_panel.add_child(_top_content)
    var menu_button := Button.new()
    menu_button.custom_minimum_size = Vector2(52.0, 44.0)
    ThemeHelper.apply_button(menu_button)
    menu_button.custom_minimum_size = Vector2(52.0, 44.0)
    menu_button.focus_mode = Control.FOCUS_NONE
    menu_button.pressed.connect(_toggle_menu)
    var menu_icon := PixelIcon.new()
    menu_icon.kind = "menu"
    menu_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    menu_button.add_child(menu_icon)
    _top_content.add_child(menu_button)
    _title_label = Label.new()
    ThemeHelper.apply_label(_title_label, 17, ThemeHelper.ACCENT)
    _title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    _title_label.clip_text = true
    _title_label.custom_minimum_size.x = 60.0
    _title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _top_content.add_child(_title_label)
    for chip_id in ["people", "happy", "day"]:
        _top_content.add_child(_make_chip(chip_id, chip_id))
    for resource_id in CHIP_RESOURCES:
        _top_content.add_child(_make_chip(resource_id, resource_id))


func _make_chip(chip_id: String, icon_kind: String) -> Control:
    var box := HBoxContainer.new()
    box.add_theme_constant_override("separation", 4)
    box.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var icon := PixelIcon.new()
    icon.kind = icon_kind
    icon.custom_minimum_size = Vector2(22.0, 22.0)
    icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    box.add_child(icon)
    var label := Label.new()
    label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ThemeHelper.apply_label(label, 16)
    box.add_child(label)
    _chip_labels[chip_id] = label
    return box


func _create_bottom_bar() -> void:
    _bottom_panel = PanelContainer.new()
    ThemeHelper.apply_panel(_bottom_panel, true)
    add_child(_bottom_panel)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    _bottom_panel.add_child(row)
    _category_button = Button.new()
    ThemeHelper.apply_button(_category_button)
    _category_button.custom_minimum_size = Vector2(104.0, 90.0)
    _category_button.focus_mode = Control.FOCUS_NONE
    _category_button.pressed.connect(_toggle_category_sheet)
    row.add_child(_category_button)
    _dig_button = Button.new()
    ThemeHelper.apply_button(_dig_button)
    _dig_button.custom_minimum_size = Vector2(92.0, 90.0)
    _dig_button.focus_mode = Control.FOCUS_NONE
    _dig_button.pressed.connect(_start_dig)
    var dig_box := VBoxContainer.new()
    dig_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    dig_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
    dig_box.alignment = BoxContainer.ALIGNMENT_CENTER
    var dig_icon := PixelIcon.new()
    dig_icon.kind = "pickaxe"
    dig_icon.custom_minimum_size = Vector2(40.0, 40.0)
    dig_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    dig_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
    dig_box.add_child(dig_icon)
    _dig_label = Label.new()
    _dig_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _dig_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ThemeHelper.apply_label(_dig_label, 14)
    dig_box.add_child(_dig_label)
    _dig_button.add_child(dig_box)
    row.add_child(_dig_button)
    _cards_scroll = SwipeScrollScript.new()
    _cards_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    _cards_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    _cards_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(_cards_scroll)
    _cards_content = HBoxContainer.new()
    _cards_content.add_theme_constant_override("separation", 8)
    _cards_scroll.add_child(_cards_content)


func _create_placement_bar() -> void:
    _placement_panel = PanelContainer.new()
    ThemeHelper.apply_panel(_placement_panel, true)
    _placement_panel.visible = false
    add_child(_placement_panel)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 10)
    _placement_panel.add_child(row)
    _placement_cancel = _make_button(_t("CANCEL"), _cancel_placement)
    _placement_cancel.custom_minimum_size = Vector2(130.0, 76.0)
    _placement_cancel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    row.add_child(_placement_cancel)
    var info := VBoxContainer.new()
    info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    info.alignment = BoxContainer.ALIGNMENT_CENTER
    row.add_child(info)
    _placement_title = Label.new()
    ThemeHelper.apply_label(_placement_title, 18, ThemeHelper.ACCENT)
    info.add_child(_placement_title)
    _placement_cost = HBoxContainer.new()
    _placement_cost.add_theme_constant_override("separation", 12)
    info.add_child(_placement_cost)
    _placement_hint = Label.new()
    _placement_hint.autowrap_mode = TextServer.AUTOWRAP_WORD
    ThemeHelper.apply_label(_placement_hint, 14, ThemeHelper.TEXT_DIM)
    info.add_child(_placement_hint)
    _placement_build = _make_button(_t("BUILD_HERE"), _on_placement_build_pressed, true)
    _placement_build.custom_minimum_size = Vector2(170.0, 76.0)
    _placement_build.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    row.add_child(_placement_build)


func _create_side_panel() -> void:
    _side_panel = PanelContainer.new()
    ThemeHelper.apply_panel(_side_panel, true)
    _side_panel.visible = false
    add_child(_side_panel)
    var layout := VBoxContainer.new()
    layout.add_theme_constant_override("separation", 6)
    _side_panel.add_child(layout)
    var header := HBoxContainer.new()
    layout.add_child(header)
    _side_title = Label.new()
    ThemeHelper.apply_label(_side_title, 18, ThemeHelper.ACCENT)
    _side_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _side_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    _side_title.clip_text = true
    header.add_child(_side_title)
    var close_button := Button.new()
    ThemeHelper.apply_button(close_button)
    close_button.custom_minimum_size = Vector2(56.0, 48.0)
    close_button.focus_mode = Control.FOCUS_NONE
    close_button.pressed.connect(_close_side)
    var close_icon := PixelIcon.new()
    close_icon.kind = "close"
    close_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    close_button.add_child(close_icon)
    header.add_child(close_button)
    var scroll := SwipeScrollScript.new()
    _side_scroll = scroll
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    layout.add_child(scroll)
    _side_content = VBoxContainer.new()
    _side_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _side_content.add_theme_constant_override("separation", 8)
    scroll.add_child(_side_content)


func _create_menu() -> void:
    _menu_panel = PanelContainer.new()
    ThemeHelper.apply_panel(_menu_panel, true)
    _menu_panel.visible = false
    add_child(_menu_panel)
    var grid := GridContainer.new()
    grid.columns = 2
    grid.add_theme_constant_override("h_separation", 8)
    grid.add_theme_constant_override("v_separation", 8)
    _menu_panel.add_child(grid)
    for tab in TABS:
        var button := _make_button(_tab_label(tab), func(): _on_menu_tab(tab))
        button.custom_minimum_size = Vector2(190.0, ThemeHelper.TOUCH_MIN)
        grid.add_child(button)
    var center := _make_button(_t("CENTER_CITY"), func():
        _world_view.focus_city()
        _menu_panel.visible = false
    )
    center.custom_minimum_size = Vector2(190.0, ThemeHelper.TOUCH_MIN)
    grid.add_child(center)


func _create_category_sheet() -> void:
    _category_sheet = PanelContainer.new()
    ThemeHelper.apply_panel(_category_sheet, true)
    _category_sheet.visible = false
    add_child(_category_sheet)


func _create_toast() -> void:
    _toast_panel = PanelContainer.new()
    ThemeHelper.apply_panel(_toast_panel)
    _toast_panel.visible = false
    _toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(_toast_panel)
    _toast_label = Label.new()
    _toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD
    _toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ThemeHelper.apply_label(_toast_label, 16, ThemeHelper.ACCENT)
    _toast_panel.add_child(_toast_label)
    _toast_timer = Timer.new()
    _toast_timer.one_shot = true
    _toast_timer.wait_time = 3.2
    _toast_timer.timeout.connect(func(): _toast_panel.visible = false)
    add_child(_toast_timer)


func _create_perf_label() -> void:
    _perf_label = Label.new()
    _perf_label.visible = false
    _perf_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ThemeHelper.apply_label(_perf_label, 13, Color(0.7, 1.0, 0.8))
    add_child(_perf_label)


## Positions every panel from the current safe area. Called on resize.
func _apply_layout() -> void:
    if _top_panel == null:
        return
    _safe = _read_safe_insets()
    var left := MARGIN + _safe.x
    var top := MARGIN + _safe.y
    var right := MARGIN + _safe.z
    var bottom := MARGIN + _safe.w
    _set_rect(_top_panel, left, top, right, 0.0, Vector4(0.0, 0.0, 1.0, 0.0), top + TOP_HEIGHT)
    var bar_top := -(BOTTOM_HEIGHT + bottom)
    _anchor_bottom(_bottom_panel, left, right, bar_top, -bottom)
    _anchor_bottom(_placement_panel, left, right, -(92.0 + bottom), -bottom)
    var side_top := top + TOP_HEIGHT + 8.0
    _side_panel.anchor_left = 1.0
    _side_panel.anchor_right = 1.0
    _side_panel.anchor_top = 0.0
    _side_panel.anchor_bottom = 1.0
    _side_panel.offset_left = -(SIDE_WIDTH + right)
    _side_panel.offset_right = -right
    _side_panel.offset_top = side_top
    _side_panel.offset_bottom = bar_top - 8.0
    _menu_panel.anchor_left = 0.0
    _menu_panel.anchor_right = 0.0
    _menu_panel.anchor_top = 0.0
    _menu_panel.anchor_bottom = 0.0
    _menu_panel.offset_left = left
    _menu_panel.offset_top = side_top
    _menu_panel.offset_right = left + 410.0
    _menu_panel.offset_bottom = side_top + 270.0
    _category_sheet.anchor_left = 0.0
    _category_sheet.anchor_right = 0.0
    _category_sheet.anchor_top = 1.0
    _category_sheet.anchor_bottom = 1.0
    _category_sheet.offset_left = left
    _category_sheet.offset_right = left + 420.0
    _category_sheet.offset_bottom = bar_top - 8.0
    _category_sheet.offset_top = bar_top - 8.0 - 250.0
    _toast_panel.anchor_left = 0.5
    _toast_panel.anchor_right = 0.5
    _toast_panel.anchor_top = 0.0
    _toast_panel.anchor_bottom = 0.0
    _toast_panel.offset_left = -300.0
    _toast_panel.offset_right = 300.0
    _toast_panel.offset_top = side_top
    _toast_panel.offset_bottom = side_top + 56.0
    _perf_label.position = Vector2(left + 4.0, side_top + 4.0)
    _world_view.set_ui_insets(top + TOP_HEIGHT, BOTTOM_HEIGHT + bottom)


func _set_rect(panel: Control, left: float, top: float, right: float, _unused: float, _anchors: Vector4, bottom_edge: float) -> void:
    panel.anchor_left = 0.0
    panel.anchor_right = 1.0
    panel.anchor_top = 0.0
    panel.anchor_bottom = 0.0
    panel.offset_left = left
    panel.offset_right = -right
    panel.offset_top = top
    panel.offset_bottom = bottom_edge


func _anchor_bottom(panel: Control, left: float, right: float, top_offset: float, bottom_offset: float) -> void:
    panel.anchor_left = 0.0
    panel.anchor_right = 1.0
    panel.anchor_top = 1.0
    panel.anchor_bottom = 1.0
    panel.offset_left = left
    panel.offset_right = -right
    panel.offset_top = top_offset
    panel.offset_bottom = bottom_offset


## Display cut-outs and gesture bars in logical pixels (left, top, right, bottom).
func _read_safe_insets() -> Vector4:
    var window := DisplayServer.window_get_size()
    var logical := get_viewport_rect().size
    if window.x <= 0 or window.y <= 0 or logical.x <= 0.0:
        return Vector4.ZERO
    var safe := DisplayServer.get_display_safe_area()
    var sx := logical.x / float(window.x)
    var sy := logical.y / float(window.y)
    var left := clampf(float(safe.position.x) * sx, 0.0, 90.0)
    var top := clampf(float(safe.position.y) * sy, 0.0, 60.0)
    var right := clampf(float(window.x - safe.end.x) * sx, 0.0, 90.0)
    var bottom := clampf(float(window.y - safe.end.y) * sy, 0.0, 60.0)
    return Vector4(left, top, right, bottom)


# ------------------------------------------------------------------ refresh

func _refresh() -> void:
    if not is_instance_valid(_world_view):
        return
    var underground_state: Dictionary = ColonySimulation.get_underground_state()
    _world_view.set_world(ColonySimulation.buildings, ColonySimulation.citizens, ColonySimulation.building_catalog, ColonySimulation.day_fraction, underground_state.get("cells", []))
    _refresh_top()
    if _dig_active:
        _dig_sync()
        if _dig_cell_panel.y >= 1 and _side_panel.visible:
            _show_dig_cell_panel(_dig_cell_panel)
        return
    if _active_tab == "Build" and not _world_view.is_placing():
        _refresh_build_cards()
    elif _side_panel.visible and _selected_building_id.is_empty() and _selected_citizen_id.is_empty():
        _show_tab(_active_tab)
    if not _selected_building_id.is_empty():
        _show_building_inspector(_selected_building_id)
    elif not _selected_citizen_id.is_empty():
        _show_citizen_inspector(_selected_citizen_id)


func _refresh_top() -> void:
    var summary: Dictionary = ColonySimulation.get_summary()
    _title_label.text = ColonySimulation.city_name
    _chip_labels["people"].text = "%d" % int(summary.get("population", 0))
    var happiness := float(summary.get("happiness", 0.0))
    _chip_labels["happy"].text = "%d%%" % int(happiness * 100.0)
    _chip_labels["happy"].add_theme_color_override("font_color", ThemeHelper.GOOD if happiness >= 0.6 else (ThemeHelper.WARN if happiness >= 0.35 else ThemeHelper.BAD))
    _chip_labels["day"].text = "%d" % ColonySimulation.day
    var stocks: Dictionary = ColonySimulation.get_resource_summary()
    for resource_id in CHIP_RESOURCES:
        var amount := float(stocks.get(resource_id, 0.0))
        var label: Label = _chip_labels[resource_id]
        label.text = _format_number(amount)
        var low: bool = resource_id in ["food", "water", "energy"] and amount < float(summary.get("population", 1)) * 1.0
        label.add_theme_color_override("font_color", ThemeHelper.BAD if low else _resource_color(resource_id))


func _refresh_build_cards() -> void:
    if not is_instance_valid(_cards_content):
        return
    _dig_label.text = _t("DIG")
    var kept_scroll: int = _cards_scroll.scroll_horizontal
    for child in _cards_content.get_children():
        _cards_content.remove_child(child)
        child.queue_free()
    _category_button.text = "%s\n▾" % _category_label(_category)
    var stocks: Dictionary = ColonySimulation.get_resource_summary()
    for building_type in ColonySimulation.get_available_buildings():
        var definition: Dictionary = ColonySimulation.building_catalog.get(building_type, {})
        if _category != "all" and String(definition.get("category", "other")) != _category:
            continue
        var entries: Array = []
        var costs: Dictionary = definition.get("cost", {})
        for resource_id in costs:
            entries.append({
                "kind": String(resource_id), "amount": int(costs[resource_id]),
                "ok": float(stocks.get(resource_id, 0.0)) >= float(costs[resource_id])
            })
        var card = BuildingCard.new()
        card.setup(String(building_type), String(definition.get("label", building_type)), entries, float(definition.get("width_tiles", 3.0)), int(definition.get("height_tiles", -1)))
        card.tooltip_text = String(definition.get("summary", ""))
        var captured := String(building_type)
        card.pressed.connect(func():
            if not _cards_scroll.just_swiped():
                _start_placement(captured)
        )
        _cards_content.add_child(card)
    if _cards_content.get_child_count() == 0:
        var empty := Label.new()
        empty.text = _t("NO_BUILDINGS")
        ThemeHelper.apply_label(empty, 15)
        _cards_content.add_child(empty)
    _cards_scroll.set_deferred("scroll_horizontal", kept_scroll)


# ------------------------------------------------------------------ menu / sheets

func _toggle_menu() -> void:
    _category_sheet.visible = false
    _menu_panel.visible = not _menu_panel.visible


func _on_menu_tab(tab: String) -> void:
    _menu_panel.visible = false
    _show_tab(tab)


func _toggle_category_sheet() -> void:
    _menu_panel.visible = false
    if _category_sheet.visible:
        _category_sheet.visible = false
        return
    for child in _category_sheet.get_children():
        child.free()
    var grid := GridContainer.new()
    grid.columns = 3
    grid.add_theme_constant_override("h_separation", 8)
    grid.add_theme_constant_override("v_separation", 8)
    _category_sheet.add_child(grid)
    var present: Dictionary = {}
    for building_type in ColonySimulation.get_available_buildings():
        present[String(ColonySimulation.building_catalog.get(building_type, {}).get("category", "other"))] = true
    for category in CATEGORIES:
        if category != "all" and not present.has(category):
            continue
        var captured: String = category
        var button := _make_button(_category_label(category), func():
            _category = captured
            _category_sheet.visible = false
            _refresh_build_cards()
        , category == _category)
        button.custom_minimum_size = Vector2(128.0, 52.0)
        grid.add_child(button)
    _category_sheet.visible = true


# ------------------------------------------------------------------ placement

func _start_placement(building_type: String) -> void:
    _leave_dig_tool()
    _placement_build.text = _t("BUILD_HERE")
    _placement_cancel.text = _t("CANCEL")
    _selected_building_id = ""
    _selected_citizen_id = ""
    _menu_panel.visible = false
    _category_sheet.visible = false
    _side_panel.visible = false
    _world_view.set_selection()
    _world_view.begin_placement(building_type)
    _bottom_panel.visible = false
    _placement_panel.visible = _city_ui_active
    _fill_placement_info(building_type)


func _fill_placement_info(building_type: String) -> void:
    var definition: Dictionary = ColonySimulation.building_catalog.get(building_type, {})
    _placement_title.text = String(definition.get("label", building_type))
    for child in _placement_cost.get_children():
        child.free()
    var stocks: Dictionary = ColonySimulation.get_resource_summary()
    var costs: Dictionary = definition.get("cost", {})
    for resource_id in costs:
        var box := HBoxContainer.new()
        box.add_theme_constant_override("separation", 4)
        var icon := PixelIcon.new()
        icon.kind = String(resource_id)
        icon.custom_minimum_size = Vector2(20.0, 20.0)
        box.add_child(icon)
        var label := Label.new()
        label.text = str(int(costs[resource_id]))
        var ok := float(stocks.get(resource_id, 0.0)) >= float(costs[resource_id])
        ThemeHelper.apply_label(label, 16, ThemeHelper.GOOD if ok else ThemeHelper.BAD)
        box.add_child(label)
        _placement_cost.add_child(box)
    _update_placement_state()


func _update_placement_state() -> void:
    var type_name: String = _world_view.get_placement_type()
    var definition: Dictionary = ColonySimulation.building_catalog.get(type_name, {})
    var stocks: Dictionary = ColonySimulation.get_resource_summary()
    var affordable := true
    for resource_id in definition.get("cost", {}):
        if float(stocks.get(resource_id, 0.0)) < float(definition["cost"][resource_id]):
            affordable = false
    _placement_build.disabled = not (_ghost_valid and affordable)
    if not _ghost_valid:
        _placement_hint.text = _t("PLACE_BLOCKED")
        _placement_hint.add_theme_color_override("font_color", ThemeHelper.BAD)
    elif not affordable:
        _placement_hint.text = _t("PLACE_COST")
        _placement_hint.add_theme_color_override("font_color", ThemeHelper.WARN)
    else:
        _placement_hint.text = _t("PLACE_READY")
        _placement_hint.add_theme_color_override("font_color", ThemeHelper.GOOD)


func _on_placement_changed(valid: bool) -> void:
    _ghost_valid = valid
    if _placement_panel.visible:
        _update_placement_state()


func _cancel_placement() -> void:
    if _dig_active:
        _end_dig()
        return
    _world_view.cancel_placement()
    _placement_panel.visible = false
    _bottom_panel.visible = _city_ui_active
    _refresh_build_cards()


func _on_placement_confirmed(angle: float, building_type: String, elevation: int) -> void:
    var built := ColonySimulation.build_at(building_type, angle, elevation)
    _show_toast(ColonySimulation.message)
    if built:
        if building_type == "path":
            _world_view.repeat_placement()
            _fill_placement_info(building_type)
        else:
            _cancel_placement()
    _refresh()


# ------------------------------------------------------------------ selection / inspectors

func _on_building_selected(building_id: String) -> void:
    _selected_building_id = building_id
    _selected_citizen_id = ""
    _demolish_armed = false
    _menu_panel.visible = false
    _world_view.set_selection(building_id, "")
    _show_building_inspector(building_id)


func _on_citizen_selected(citizen_id: String) -> void:
    _selected_citizen_id = citizen_id
    _selected_building_id = ""
    _menu_panel.visible = false
    _world_view.set_selection("", citizen_id)
    _show_citizen_inspector(citizen_id)


func _on_empty_tapped() -> void:
    _menu_panel.visible = false
    _category_sheet.visible = false
    if _selected_building_id.is_empty() and _selected_citizen_id.is_empty():
        return
    _selected_building_id = ""
    _selected_citizen_id = ""
    _demolish_armed = false
    if _active_tab == "Build":
        _side_panel.visible = false


func _close_side() -> void:
    _dig_cell_panel = Vector2i(0, 0)
    _selected_building_id = ""
    _selected_citizen_id = ""
    _demolish_armed = false
    _world_view.set_selection()
    _side_panel.visible = false
    _active_tab = "Build"
    _refresh_build_cards()


func _show_building_inspector(building_id: String) -> void:
    var report: Dictionary = ColonySimulation.get_building_report(building_id)
    if report.is_empty():
        _side_panel.visible = false
        _selected_building_id = ""
        return
    _open_side(String(report.get("label", "Building")))
    _add_text("%s · %s" % [String(report.get("category", "")).capitalize(), String(report.get("status", ""))])
    _add_bar(_t("CONDITION"), float(report.get("condition", 1.0)))
    if int(report.get("worker_slots", 0)) > 0:
        _add_text("%s: %d / %d" % [_t("WORKERS"), int(report.get("workers", 0)), int(report.get("worker_slots", 0))])
    _add_text("%s: %d / 3" % [_t("UPGRADE"), int(report.get("upgrade_level", 0))])
    if int(report.get("construction_days", 0)) > 0:
        _add_text("%s: %d" % [_t("CONSTRUCTION"), int(report.get("construction_days", 0))])
    elif float(report.get("energy_upkeep", 0.0)) > 0.0:
        _add_text("%s: %d / %s · %s" % [_t("POWER_USE"), int(float(report.get("energy_upkeep", 0.0))), _t("DAY").to_lower(), _t("POWERED") if bool(report.get("powered", false)) else _t("NO_POWER")])
    if float(report.get("shield_radius_tiles", 0.0)) > 0.0:
        _add_text("%s: %d" % [_t("SHIELD_RADIUS"), int(float(report.get("shield_radius_tiles", 0.0)))])
    if float(report.get("teleport_radius_tiles", 0.0)) > 0.0:
        _add_text("%s: %d" % [_t("TELEPORT_RADIUS"), int(float(report.get("teleport_radius_tiles", 0.0)))])
    if float(report.get("haul_capacity_bonus", 0.0)) > 0.0:
        _add_text("%s: +%d" % [_t("HAUL_BONUS"), int(float(report.get("haul_capacity_bonus", 0.0)))])
    if int(report.get("forecast_days", 0)) > 0:
        _add_text("%s: %d %s" % [_t("FORECAST"), int(report.get("forecast_days", 0)), _t("DAYS")])
    if not report.get("inputs", {}).is_empty():
        _add_text(_t("INPUTS") + ": " + _cost_text(report.get("inputs", {})))
        _add_text(_t("OUTPUTS") + ": " + _cost_text(report.get("outputs", {})))
    if not report.get("inventory", {}).is_empty():
        _add_text(_t("LOCAL_STOCK") + ": " + _cost_text(report.get("inventory", {})))
    if not report.get("outbox", {}).is_empty():
        _add_text(_t("WAITING_PICKUP") + ": " + _cost_text(report.get("outbox", {})))
    var deposit: Dictionary = report.get("deposit", {})
    if not deposit.is_empty():
        _add_text("%s: %s" % [_t("LOCAL_DEPOSIT"), _format_number(float(deposit.get("remaining", 0.0)))])
    if String(report.get("type", "")) == "access_shaft":
        _add_text("%s: %s" % [_t("UNDERGROUND_LINK"), _t("OPEN") if bool(report.get("underground_entrance", false)) else _t("UNDER_CONSTRUCTION")])
    if int(report.get("construction_days", 0)) > 0:
        _add_button(_t("CANCEL_BUILD"), func():
            ColonySimulation.cancel_construction(building_id)
            _show_toast(ColonySimulation.message)
            _close_side()
            _refresh()
        )
    else:
        _add_button(_t("UPGRADE_BUILDING"), func():
            ColonySimulation.upgrade_building(building_id)
            _show_toast(ColonySimulation.message)
        , true)
        _add_button(_t("REPAIR_BUILDING"), func():
            ColonySimulation.repair_building(building_id)
            _show_toast(ColonySimulation.message)
        )
    if _demolish_armed:
        _add_button(_t("CONFIRM_DEMOLISH"), func():
            var success := ColonySimulation.demolish_building(building_id)
            _demolish_armed = false
            _show_toast(ColonySimulation.message)
            if success:
                _close_side()
            _refresh()
        , true)
    else:
        _add_button(_t("DEMOLISH"), func():
            _demolish_armed = true
            _show_building_inspector(building_id)
        )


func _show_citizen_inspector(citizen_id: String) -> void:
    var report: Dictionary = ColonySimulation.get_citizen_report(citizen_id)
    if report.is_empty():
        _side_panel.visible = false
        _selected_citizen_id = ""
        return
    _open_side(String(report.get("name", "Resident")))
    _add_text("%s %d · %s" % [_t("AGE"), int(report.get("age", 0)), String(report.get("status", "")).capitalize()])
    var activity := String(report.get("activity", ""))
    if not activity.is_empty():
        _add_text("%s: %s" % [_t("NOW"), _activity_text(activity)])
    _add_text("%s: %s" % [_t("HOME"), String(report.get("home", ""))])
    _add_text("%s: %s" % [_t("WORKPLACE"), String(report.get("workplace", ""))])
    _add_bar(_t("HEALTH"), float(report.get("health", 0.0)))
    _add_bar(_t("HAPPINESS"), float(report.get("happiness", 0.0)))
    _add_heading(_t("NEEDS"))
    var needs: Dictionary = report.get("needs", {})
    for need in needs:
        _add_bar(String(need).capitalize(), float(needs[need]))
    _add_heading(_t("HAPPINESS_FACTORS"))
    var breakdown: Dictionary = report.get("happiness_breakdown", {})
    for factor in breakdown:
        _add_bar(String(factor).capitalize(), float(breakdown[factor]))
    # A plain button list instead of a drop-down: on a phone the drop-down opens a popup window,
    # which takes focus from the game, pauses it and rebuilds this panel while the popup is
    # still opening; that crashed the game.
    _add_heading(_t("ASSIGN_JOB"))
    for building in ColonySimulation.buildings:
        if int(building.get("worker_slots", 0)) <= 0 or not bool(building.get("operational", true)) or int(building.get("construction_days_remaining", 0)) > 0:
            continue
        var building_id := String(building.get("id", ""))
        var is_current := building_id == String(report.get("job_building_id", ""))
        var staffed := int(building.get("workers", 0))
        var slots := int(building.get("worker_slots", 0))
        _add_button("%s%s  %d/%d" % ["> " if is_current else "", String(building.get("label", "")), staffed, slots], func():
            _assign_job(citizen_id, building_id)
        , is_current)


func _assign_job(citizen_id: String, building_id: String) -> void:
    ColonySimulation.assign_worker(citizen_id, building_id, true)
    _show_toast(ColonySimulation.message)
    _refresh()


func _on_routines_updated(_phase: String) -> void:
    if not is_instance_valid(_world_view):
        return
    var underground_state: Dictionary = ColonySimulation.get_underground_state()
    _world_view.set_world(ColonySimulation.buildings, ColonySimulation.citizens, ColonySimulation.building_catalog, ColonySimulation.day_fraction, underground_state.get("cells", []))
    if not _selected_citizen_id.is_empty():
        _show_citizen_inspector(_selected_citizen_id)


func _routine_line() -> String:
    var summary: Dictionary = ColonySimulation.get_routine_summary()
    var parts: Array[String] = []
    var counts: Dictionary = summary.get("counts", {})
    for activity in counts:
        parts.append("%d %s" % [int(counts[activity]), _activity_text(String(activity))])
    return ", ".join(parts)


func _activity_text(activity: String) -> String:
    var ro := LocaleService.current_locale == "ro"
    var names := {
        "sleeping": ["doarme acasă", "sleeping at home"], "working": ["lucrează", "working"],
        "commuting": ["pe drum", "on the way"], "leisure": ["timp liber", "relaxing"],
        "visiting_service": ["la un serviciu", "using a service"], "sick_rest": ["se odihnește bolnav", "resting while sick"],
        "idle": ["fără activitate", "idle"], "resting": ["se odihnește", "resting"],
        "learning": ["la școală", "at school"]
    }
    if names.has(activity):
        return String(names[activity][0] if ro else names[activity][1])
    return activity


# ------------------------------------------------------------------ tabs

func _show_tab(tab: String) -> void:
    _end_dig()
    _active_tab = tab
    _selected_building_id = ""
    _selected_citizen_id = ""
    _world_view.set_selection()
    if _world_view.is_placing():
        _cancel_placement()
    if tab == "Build":
        _side_panel.visible = false
        _refresh_build_cards()
        return
    if tab != "Settings":
        _new_game_armed = ""
    _open_side(_tab_label(tab))
    match tab:
        "Goals": _show_goals_tab()
        "Underground": _show_underground_tab()
        "Residents": _show_residents_tab()
        "Research": _show_research_tab()
        "Policies": _show_policies_tab()
        "Reports": _show_reports_tab()
        "Tutorial": _show_tutorial_tab()
        "Settings": _show_settings_tab()


func _open_side(title: String) -> void:
    _side_panel.visible = _city_ui_active
    _side_title.text = title
    _clear_side()


func _show_underground_tab() -> void:
    var state: Dictionary = ColonySimulation.get_underground_state()
    var entrances: Array = state.get("entrances", [])
    var cells: Array = state.get("cells", [])
    _add_text("%d %s · %d %s" % [cells.size(), _t("EXCAVATED_PASSAGES").to_lower(), entrances.size(), _t("ACCESS_SHAFTS").to_lower()])
    _add_text(_t("TUNNEL_NOTE"))
    if entrances.is_empty():
        _add_text(_t("SHAFT_FIRST"))
        if ColonySimulation.can_build("access_shaft"):
            _add_button(_t("PLACE_SHAFT"), func():
                _category = "infrastructure"
                _close_side()
                _start_placement("access_shaft")
            , true)
    else:
        _add_button(_t("DIG_OPEN"), func(): _start_dig(), true)
        _add_text(_t("DIG_HOWTO"))
        for entrance_variant in entrances:
            var entrance: Dictionary = entrance_variant
            _add_button("%s · #%d" % [_t("FOCUS"), int(entrance.get("sector", 0))], func():
                _world_view.focus_arc(float(int(entrance.get("sector", 0))) * 12.0)
            )
    _show_facilities_section(cells)


func _show_facilities_section(cells: Array) -> void:
    var catalog: Dictionary = ColonySimulation.get_underground_facility_catalog()
    if cells.is_empty() or catalog.is_empty():
        return
    var placed_list: Array = ColonySimulation.get_underground_facilities()
    if placed_list.is_empty():
        return
    _add_heading(_t("FACILITIES"))
    for facility_variant in placed_list:
        var facility: Dictionary = facility_variant
        var placed: Dictionary = catalog.get(String(facility.get("type", "")), {})
        var sector_value := int(facility.get("sector", 0))
        var depth_value := int(facility.get("depth", 1))
        _add_button("%s · #%d · %s %d · %s" % [String(placed.get("label", facility.get("type", ""))), sector_value, _t("DEPTH"), depth_value, _t("REMOVE_REFUND")],
            Callable(self, "_on_facility_removed").bind(sector_value, depth_value))


# ------------------------------------------------------------------ dig tool

## The dig tool works like building placement: pick the tool, tap a lit cell, press the big
## button. Tapping a cell that is already dug opens its facility options.
func _start_dig() -> void:
    if _dig_active:
        return
    if _world_view.is_placing():
        _world_view.cancel_placement()
    _selected_building_id = ""
    _selected_citizen_id = ""
    _menu_panel.visible = false
    _category_sheet.visible = false
    _side_panel.visible = false
    _world_view.set_selection()
    _dig_active = true
    _dig_cell_panel = Vector2i(0, 0)
    _world_view.begin_dig()
    _bottom_panel.visible = false
    _placement_panel.visible = _city_ui_active
    _placement_title.text = _t("DIG")
    for child in _placement_cost.get_children():
        child.free()
    _placement_cancel.text = _t("DIG_DONE")
    _dig_sync()


func _end_dig() -> void:
    if not _dig_active:
        return
    _dig_active = false
    _dig_cell_panel = Vector2i(0, 0)
    _world_view.end_dig()
    _placement_cancel.text = _t("CANCEL")
    _placement_build.text = _t("BUILD_HERE")
    _placement_build.disabled = false
    _placement_panel.visible = false
    _side_panel.visible = false
    _bottom_panel.visible = _city_ui_active
    _refresh_build_cards()


## Leaves the dig tool without touching the panels a new placement is about to set up.
func _leave_dig_tool() -> void:
    if not _dig_active:
        return
    _dig_active = false
    _dig_cell_panel = Vector2i(0, 0)
    _world_view.end_dig()


func _on_placement_build_pressed() -> void:
    if _dig_active:
        _dig_primary_action()
    else:
        _world_view.confirm_placement()


func _dig_cell_kind(state: Dictionary, cell: Vector2i) -> String:
    if cell.y < 1:
        return "none"
    for option_variant in state.get("frontier", []):
        var option: Dictionary = option_variant
        if int(option.get("sector", 0)) == cell.x and int(option.get("depth", 0)) == cell.y:
            return "dig"
    for cell_variant in state.get("cells", []):
        var existing: Dictionary = cell_variant
        if int(existing.get("sector", 0)) == cell.x and int(existing.get("depth", 0)) == cell.y:
            return "cell"
    return "none"


## Nearest diggable cell to `from` (a cell straight below is preferred); with no cursor the
## cell closest to the camera, shallowest first.
func _pick_dig_cursor(frontier: Array, from: Vector2i) -> Vector2i:
    var anchor_sector := from.x
    var anchor_depth := from.y
    if from.y < 1:
        anchor_sector = int(roundf(_world_view.get_camera_arc() / 12.0))
        anchor_depth = 1
    var best := Vector2i(0, 0)
    var best_score := INF
    for option_variant in frontier:
        var option: Dictionary = option_variant
        var sector := int(option.get("sector", 0))
        var depth := int(option.get("depth", 0))
        var score := float(absi(sector - anchor_sector) + absi(depth - anchor_depth))
        if from.y >= 1 and sector == from.x and depth == from.y + 1:
            score = 0.5
        score += float(depth) * 0.001
        if score < best_score:
            best_score = score
            best = Vector2i(sector, depth)
    return best


## Brings the tool bar and the cell outlines in line with the colony.
func _dig_sync() -> void:
    if not _dig_active:
        return
    var state: Dictionary = ColonySimulation.get_underground_state()
    var frontier: Array = state.get("frontier", [])
    _world_view.set_dig_frontier(frontier)
    _placement_title.text = _t("DIG")
    if (state.get("entrances", []) as Array).is_empty():
        _world_view.clear_dig_cursor()
        _placement_build.text = _t("PLACE_SHAFT")
        _placement_build.disabled = not ColonySimulation.can_build("access_shaft")
        _placement_hint.text = _t("SHAFT_FIRST")
        _placement_hint.add_theme_color_override("font_color", ThemeHelper.WARN)
        return
    var cursor: Vector2i = _world_view.get_dig_cursor()
    var kind := _dig_cell_kind(state, cursor)
    if kind == "none":
        var pick := _pick_dig_cursor(frontier, Vector2i(0, 0))
        if pick.y >= 1:
            _world_view.set_dig_cursor(pick.x, pick.y, "dig")
            cursor = pick
            kind = "dig"
        else:
            _world_view.clear_dig_cursor()
    elif kind != _world_view.get_dig_cursor_kind():
        _world_view.set_dig_cursor(cursor.x, cursor.y, kind, false)
    match kind:
        "dig":
            _placement_build.text = _t("DIG_HERE")
            _placement_build.disabled = false
            _placement_hint.text = "%s #%d · %s %d. %s" % [_t("CELL"), cursor.x, _t("DEPTH"), cursor.y, _t("DIG_HINT")]
            _placement_hint.add_theme_color_override("font_color", ThemeHelper.GOOD)
        "cell":
            _placement_build.text = _t("CELL_OPTIONS")
            _placement_build.disabled = false
            _placement_hint.text = "%s #%d · %s %d" % [_t("CELL"), cursor.x, _t("DEPTH"), cursor.y]
            _placement_hint.add_theme_color_override("font_color", ThemeHelper.TEXT_DIM)
        _:
            _placement_build.text = _t("DIG_HERE")
            _placement_build.disabled = true
            _placement_hint.text = _t("NO_FRONTIER")
            _placement_hint.add_theme_color_override("font_color", ThemeHelper.WARN)


func _dig_primary_action() -> void:
    var state: Dictionary = ColonySimulation.get_underground_state()
    if (state.get("entrances", []) as Array).is_empty():
        _end_dig()
        _category = "infrastructure"
        _start_placement("access_shaft")
        return
    var cursor: Vector2i = _world_view.get_dig_cursor()
    match _dig_cell_kind(state, cursor):
        "dig": _dig_confirm()
        "cell": _show_dig_cell_panel(cursor)


func _on_dig_cell_tapped(sector: int, depth: int) -> void:
    var state: Dictionary = ColonySimulation.get_underground_state()
    var cell := Vector2i(sector, depth)
    match _dig_cell_kind(state, cell):
        "dig":
            if _world_view.get_dig_cursor() == cell and _world_view.get_dig_cursor_kind() == "dig":
                _dig_confirm()
                return
            _world_view.set_dig_cursor(sector, depth, "dig", false)
            if _dig_cell_panel.y >= 1:
                _dig_cell_panel = Vector2i(0, 0)
                _side_panel.visible = false
        "cell":
            _world_view.set_dig_cursor(sector, depth, "cell", false)
            _show_dig_cell_panel(cell)
        _:
            if (state.get("entrances", []) as Array).is_empty():
                _show_toast(_t("SHAFT_FIRST"))
            else:
                _show_toast(_t("DIG_UNREACHABLE"))
    _dig_sync()


func _dig_confirm() -> void:
    var cursor: Vector2i = _world_view.get_dig_cursor()
    if cursor.y < 1:
        return
    if ColonySimulation.excavate_underground(cursor.x, cursor.y):
        var state: Dictionary = ColonySimulation.get_underground_state()
        var next := _pick_dig_cursor(state.get("frontier", []), cursor)
        if next.y >= 1:
            _world_view.set_dig_cursor(next.x, next.y, "dig")
        _dig_sync()
    else:
        _show_toast(ColonySimulation.message)


## Facility options for one dug cell, in the side panel.
func _show_dig_cell_panel(cell: Vector2i) -> void:
    var info: Dictionary = ColonySimulation.inspect_underground_cell(cell.x, cell.y)
    if info.is_empty():
        _dig_cell_panel = Vector2i(0, 0)
        _side_panel.visible = false
        return
    _dig_cell_panel = cell
    _open_side("%s #%d · %s %d" % [_t("CELL"), cell.x, _t("DEPTH"), cell.y])
    var deposit_resource := String(info.get("deposit_resource", ""))
    var deposit_left := float(info.get("deposit_remaining", 0.0))
    if not deposit_resource.is_empty() and deposit_left > 0.0:
        _add_text("%s: %s %d" % [_t("DEPOSIT"), _resource_short(deposit_resource), int(deposit_left)])
    var catalog: Dictionary = ColonySimulation.get_underground_facility_catalog()
    for facility_variant in ColonySimulation.get_underground_facilities():
        var facility: Dictionary = facility_variant
        if int(facility.get("sector", 0)) == cell.x and int(facility.get("depth", 0)) == cell.y:
            var placed: Dictionary = catalog.get(String(facility.get("type", "")), {})
            _add_heading(String(placed.get("label", facility.get("type", ""))))
            _add_text(String(placed.get("summary", "")))
            _add_button(_t("REMOVE_REFUND"), Callable(self, "_on_facility_removed").bind(cell.x, cell.y))
            return
    for type_id in catalog:
        var definition: Dictionary = catalog[type_id]
        _add_heading(String(definition.get("label", type_id)))
        _add_text("%s (%s)" % [String(definition.get("summary", "")), _cost_text(definition.get("cost", {}))])
        _add_button("%s: %s" % [_t("BUILD_HERE"), String(definition.get("label", type_id))],
            Callable(self, "_on_facility_pressed").bind(String(type_id), cell.x, cell.y))
        var button: Button = _side_content.get_child(_side_content.get_child_count() - 1)
        button.disabled = not ColonySimulation.can_build_underground_facility(String(type_id), cell.x, cell.y)


func _on_facility_pressed(facility_type: String, sector: int, depth: int) -> void:
    if ColonySimulation.build_underground_facility(facility_type, sector, depth):
        _after_facility_change(sector, depth)
    else:
        _show_toast(ColonySimulation.message)


func _on_facility_removed(sector: int, depth: int) -> void:
    if ColonySimulation.remove_underground_facility(sector, depth):
        _after_facility_change(sector, depth)
    else:
        _show_toast(ColonySimulation.message)


func _after_facility_change(sector: int, depth: int) -> void:
    if _dig_active:
        _show_dig_cell_panel(Vector2i(sector, depth))
    else:
        _show_tab("Underground")


func _show_goals_tab() -> void:
    var report: Dictionary = ColonySimulation.get_progress_report()
    _add_heading("%s: %s" % [_t("ERA"), String(report.get("era_label", ""))])
    var next_era: Dictionary = report.get("next_era", {})
    if next_era.is_empty():
        _add_text(_t("LAST_ERA"))
    else:
        _add_text("%s %s:" % [_t("NEXT_ERA"), String(next_era.get("label", ""))])
        for row_variant in next_era.get("rows", []):
            var row: Dictionary = row_variant
            _add_text("%s %s: %s / %s" % [_check_mark(bool(row.get("met", false))), _requirement_label(String(row.get("label", ""))),
                _progress_number(float(row.get("current", 0.0)), bool(row.get("percent", false))), _progress_number(float(row.get("target", 0.0)), bool(row.get("percent", false)))])
    var scenario: Dictionary = report.get("scenario", {})
    _add_heading(_t("SCENARIO"))
    _add_text("%s — %s" % [String(scenario.get("label", "")), String(scenario.get("summary", ""))])
    var state_text := _t("SCENARIO_" + String(scenario.get("state", "active")).to_upper())
    if String(scenario.get("state", "")) == "active" and int(scenario.get("days_left", -1)) >= 0:
        state_text += " · %d %s" % [int(scenario.get("days_left", 0)), _t("DAYS_LEFT")]
    _add_text(state_text)
    var atmosphere: Dictionary = ColonySimulation.get_atmosphere_report()
    if float(atmosphere.get("exposure", 0.0)) > 0.0:
        _add_text("%s: %s · %d/%d %s · %d/%d %s" % [_t("ATMOSPHERE"), String(atmosphere.get("label", "")), int(atmosphere.get("exposed", 0)), int(atmosphere.get("residents", 0)), _t("EXPOSED"),
            int(atmosphere.get("shields_active", 0)), int(atmosphere.get("shields_total", 0)), _t("SHIELDS")])
    _add_heading(_t("GOALS"))
    for objective_variant in report.get("objectives", []):
        var objective: Dictionary = objective_variant
        var line := "%s %s" % [_check_mark(bool(objective.get("done", false))), String(objective.get("label", ""))]
        if not bool(objective.get("done", false)):
            var percent := bool(objective.get("percent", false))
            line += " (%s / %s) · %s" % [_progress_number(float(objective.get("current", 0.0)), percent), _progress_number(float(objective.get("target", 0.0)), percent), _cost_text(objective.get("reward", {}))]
        _add_text(line)
    _add_heading(_t("EVENTS"))
    var active_events: Array = ColonySimulation.get_active_events()
    if active_events.is_empty():
        _add_text(_t("NO_ACTIVE_EVENTS"))
    for event_variant in active_events:
        var event_entry: Dictionary = event_variant
        _add_text("%s · %d %s — %s" % [String(event_entry.get("label", "")), int(event_entry.get("days_left", 0)), _t("DAYS_LEFT"), String(event_entry.get("text", ""))])
    var log: Array = ColonySimulation.get_event_log()
    var first := maxi(0, log.size() - 5)
    for index in range(log.size() - 1, first - 1, -1):
        _add_text("%s %d: %s" % [_t("DAY"), int(log[index].get("day", 0)), String(log[index].get("label", ""))])
    if ColonySimulation.observatory_forecast_days() <= 0:
        _add_text(_t("NO_FORECAST"))
    else:
        var forecast: Array = ColonySimulation.get_event_forecast()
        if forecast.is_empty():
            _add_text(_t("FORECAST_CLEAR"))
        for forecast_variant in forecast:
            var forecast_entry: Dictionary = forecast_variant
            _add_text("%s: %s · %s %d %s" % [_t("FORECAST"), String(forecast_entry.get("label", "")), _t("IN"), int(forecast_entry.get("in_days", 0)), _t("DAYS")])


func _check_mark(done: bool) -> String:
    return "[x]" if done else "[ ]"


func _progress_number(value: float, percent: bool) -> String:
    return "%d%%" % int(round(value * 100.0)) if percent else str(int(round(value)))


func _requirement_label(id: String) -> String:
    if id == "population":
        return _t("RESIDENTS")
    if id == "happiness":
        return _t("HAPPINESS")
    return String(ColonySimulation.building_catalog.get(id, {}).get("label", id))


func _show_residents_tab() -> void:
    var routine_label := Label.new()
    routine_label.text = _routine_line()
    routine_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    routine_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    ThemeHelper.apply_label(routine_label, 14, ThemeHelper.TEXT_DIM)
    _side_content.add_child(routine_label)
    var search := LineEdit.new()
    search.placeholder_text = _t("SEARCH_RESIDENTS")
    search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    search.custom_minimum_size.y = ThemeHelper.TOUCH_MIN
    _side_content.add_child(search)
    var list := VBoxContainer.new()
    list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    list.add_theme_constant_override("separation", 6)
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


func _show_research_tab() -> void:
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
    var state := ColonySimulation.get_governance_state()
    var policies: Dictionary = state.get("policies", {})
    for policy_id in policies:
        var check := CheckButton.new()
        check.text = _policy_label(String(policy_id))
        check.button_pressed = bool(policies[policy_id])
        check.custom_minimum_size.y = ThemeHelper.TOUCH_MIN
        check.toggled.connect(func(value: bool): ColonySimulation.set_policy(String(policy_id), value))
        _side_content.add_child(check)
    _add_heading(_t("TAXES"))
    var budget: Dictionary = ColonySimulation.get_budget_report()
    for level_id in budget.get("levels", {}):
        var level: Dictionary = budget["levels"][level_id]
        var selected := String(level_id) == String(budget.get("tax_level", ""))
        var level_text := "%s%s · %.1f/%s" % ["> " if selected else "", String(level.get("label", level_id)), float(level.get("tax_per_worker", 0.0)), _t("WORKER")]
        _add_button(level_text, func():
            ColonySimulation.set_tax_level(String(level_id))
            _show_tab("Policies")
        , selected)
    _add_heading(_t("MAYOR"))
    _add_text(_t("DELEGATION"))
    var delegation := HSlider.new()
    delegation.min_value = 0
    delegation.max_value = 3
    delegation.step = 1
    delegation.value = int(state.get("delegation", 0))
    delegation.custom_minimum_size.y = 40.0
    delegation.value_changed.connect(func(value: float): ColonySimulation.set_mayor_delegation(int(value)))
    _side_content.add_child(delegation)
    _add_text("0 — Adviser    1 — Workforce    2 — Priorities    3 — Supply response")
    _add_heading(_t("FACTIONS"))
    var approval: Dictionary = state.get("faction_approval", {})
    for faction in approval:
        _add_bar(String(faction).capitalize(), float(approval[faction]))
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
    var summary := ColonySimulation.get_summary()
    _add_text("%s: %d / %d" % [_t("HOUSING"), int(summary.get("housed", 0)), int(summary.get("housing_capacity", 0))])
    _add_text("%s: %d%%" % [_t("EMPLOYMENT"), int(float(summary.get("employed", 0)) / maxf(1.0, float(summary.get("population", 1))) * 100.0)])
    _add_bar(_t("AVERAGE_HAPPINESS"), float(summary.get("happiness", 0.0)))
    _add_heading(_t("SEVEN_DAY_FORECAST"))
    for resource_id in ["food", "water", "energy", "credits", "metal", "timber", "knowledge"]:
        var forecast := ColonySimulation.get_forecast(resource_id, 7)
        var net := float(forecast.get("daily_net", 0.0))
        var projected := float(forecast.get("projected", 0.0))
        _add_text("%s: %s  (%s/%s) → %s" % [_resource_short(resource_id), _format_number(projected), _format_number(net), _t("DAY").to_lower(), _t("IN_7_DAYS")])
    _add_heading(_t("BUDGET"))
    var budget_report: Dictionary = ColonySimulation.get_budget_report()
    var last_budget: Dictionary = budget_report.get("last", {})
    var projection: Dictionary = budget_report.get("projection", {})
    _add_text("%s: +%.1f · %s: -%.1f · %s: %+.1f" % [_t("INCOME"), float(projection.get("income", 0.0)), _t("UPKEEP"), float(projection.get("due", 0.0)),
        _t("NET"), float(projection.get("income", 0.0)) - float(projection.get("due", 0.0))])
    if not last_budget.is_empty():
        _add_text("%s: %+.1f%s" % [_t("LAST_DAY"), float(last_budget.get("net", 0.0)), (" · %s %d" % [_t("UNPAID"), int(ceil(float(last_budget.get("unpaid", 0.0))))]) if float(last_budget.get("unpaid", 0.0)) > 0.0 else ""])
    _add_heading(_t("LOGISTICS"))
    var logistics: Dictionary = ColonySimulation.get_logistics_report()
    for district_id in logistics.get("districts", {}):
        var info: Dictionary = logistics["districts"][district_id]
        _add_text("%s: %d/%s · %s: %.0f t/%s · %s: %d · %s: %d" % [
            _t("HAUL_CAPACITY"), int(float(info.get("last", {}).get("used", 0.0))), _t("DAY").to_lower(),
            _t("TRANSPORT_SPEED"), float(info.get("speed_tiles_per_day", 0.0)), _t("DAY").to_lower(),
            _t("WAITING_AT_PRODUCERS"), int(float(info.get("waiting", 0.0))), _t("IN_TRANSIT"), int(float(info.get("in_transit", 0.0)))])
        _add_text("%s %d" % [_t("HAUL_LIMIT"), int(float(info.get("capacity", 0.0)))])
        if float(info.get("last", {}).get("supplied", 0.0)) > 0.5:
            _add_text("%s: %d" % [_t("SUPPLIED"), int(float(info.get("last", {}).get("supplied", 0.0)))])
        if float(info.get("last", {}).get("teleported", 0.0)) > 0.5:
            _add_text("%s: %d" % [_t("TELEPORTED"), int(float(info.get("last", {}).get("teleported", 0.0)))])
    _add_heading(_t("BOTTLENECKS"))
    for warning in ColonySimulation.last_warnings:
        _add_text("• " + warning)
    if ColonySimulation.last_warnings.is_empty():
        _add_text(_t("NO_ACTIVE_BOTTLENECKS"))


func _show_tutorial_tab() -> void:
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
    _add_text(_t("CITY_NAME"))
    var name_input := LineEdit.new()
    name_input.text = ColonySimulation.city_name
    name_input.placeholder_text = _t("CITY_NAME")
    name_input.custom_minimum_size.y = ThemeHelper.TOUCH_MIN
    _side_content.add_child(name_input)
    _add_button(_t("APPLY_NAME"), func(): ColonySimulation.set_city_name(name_input.text))
    _add_heading(_t("LANGUAGE"))
    _add_button("Română", func(): LocaleService.set_locale("ro"))
    _add_button("English", func(): LocaleService.set_locale("en"))
    _add_heading(_t("DISPLAY"))
    var large := CheckButton.new()
    large.text = _t("LARGE_UI")
    large.button_pressed = _ui_scale > 1.05
    large.custom_minimum_size.y = ThemeHelper.TOUCH_MIN
    large.toggled.connect(func(value: bool):
        _ui_scale = 1.25 if value else 1.0
        _apply_ui_scale()
        _save_settings()
    )
    _side_content.add_child(large)
    var motion := CheckButton.new()
    motion.text = _t("REDUCED_MOTION")
    motion.button_pressed = _reduced_motion
    motion.custom_minimum_size.y = ThemeHelper.TOUCH_MIN
    motion.toggled.connect(func(value: bool):
        _reduced_motion = value
        _world_view.set_reduced_motion(value)
        _save_settings()
    )
    _side_content.add_child(motion)
    var perf := CheckButton.new()
    perf.text = _t("SHOW_PERF")
    perf.button_pressed = _show_perf
    perf.custom_minimum_size.y = ThemeHelper.TOUCH_MIN
    perf.toggled.connect(func(value: bool):
        _show_perf = value
        _perf_label.visible = value
        _save_settings()
    )
    _side_content.add_child(perf)
    _add_heading(_t("NEW_GAME"))
    var scenarios: Dictionary = ColonySimulation.get_scenarios()
    for scenario_id in scenarios:
        var armed := _new_game_armed == String(scenario_id)
        var scenario_label := String(scenarios[scenario_id].get("label", scenario_id))
        _add_button(("%s: %s" % [_t("CONFIRM_NEW_GAME"), scenario_label]) if armed else scenario_label, func():
            if _new_game_armed == String(scenario_id):
                _new_game_armed = ""
                ColonySimulation.start_new_game(ColonySimulation.world_seed, String(scenario_id))
                _world_view.focus_city()
                _close_side()
                _show_toast(String(scenarios[scenario_id].get("summary", "")))
            else:
                _new_game_armed = String(scenario_id)
                _show_tab("Settings")
        , armed)
    _add_heading(_t("SAVE_SYSTEM"))
    _add_button(_t("SAVE_NOW"), func(): SaveService.save_now())
    _add_button(_t("LOAD_SAVE"), func():
        SaveService.load_game()
        _refresh()
    )


# ------------------------------------------------------------------ settings

func _apply_ui_scale() -> void:
    get_tree().root.content_scale_factor = _ui_scale
    _perf_label.visible = _show_perf
    call_deferred("_apply_layout")


func _load_settings() -> void:
    var config := ConfigFile.new()
    if config.load(SETTINGS_PATH) != OK:
        return
    _ui_scale = float(config.get_value("display", "ui_scale", 1.0))
    _reduced_motion = bool(config.get_value("display", "reduced_motion", false))
    _show_perf = bool(config.get_value("display", "show_perf", false))
    LocaleService.set_locale(String(config.get_value("game", "locale", LocaleService.current_locale)))


func _save_settings() -> void:
    var config := ConfigFile.new()
    config.set_value("display", "ui_scale", _ui_scale)
    config.set_value("display", "reduced_motion", _reduced_motion)
    config.set_value("display", "show_perf", _show_perf)
    config.set_value("game", "locale", LocaleService.current_locale)
    config.save(SETTINGS_PATH)


# ------------------------------------------------------------------ helpers

## Detach first and free later: the button that was just pressed is still emitting its
## signal while the tab rebuilds, and freeing a locked object is an error.
func _clear_side() -> void:
    for child in _side_content.get_children():
        _side_content.remove_child(child)
        child.queue_free()


func _add_heading(value: String) -> void:
    var label := Label.new()
    label.text = value
    ThemeHelper.apply_label(label, 18, ThemeHelper.ACCENT)
    label.autowrap_mode = TextServer.AUTOWRAP_WORD
    _side_content.add_child(label)


func _add_text(value: String) -> void:
    var label := Label.new()
    label.text = value
    label.autowrap_mode = TextServer.AUTOWRAP_WORD
    ThemeHelper.apply_label(label, 15)
    _side_content.add_child(label)


func _add_bar(label_text: String, value: float) -> void:
    var bar = StatBar.new()
    bar.setup(label_text, value)
    _side_content.add_child(bar)


func _add_button(value: String, callback: Callable, primary: bool = false) -> void:
    var button := _make_button(value, func():
        if not _side_scroll.just_swiped():
            callback.call()
    , primary)
    _side_content.add_child(button)


func _make_button(value: String, callback: Callable, primary: bool = false) -> Button:
    var button := Button.new()
    button.text = value
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.focus_mode = Control.FOCUS_NONE
    button.mouse_filter = Control.MOUSE_FILTER_PASS
    ThemeHelper.apply_button(button, primary)
    button.pressed.connect(callback)
    return button


func _on_presentation_context_changed(context: int) -> void:
    _city_ui_active = context == WorldViewScript.PresentationContext.CITY_LOCAL
    var placing: bool = _world_view.is_placing() or _dig_active
    _top_panel.visible = _city_ui_active
    _bottom_panel.visible = _city_ui_active and not placing
    _placement_panel.visible = _city_ui_active and placing
    _side_panel.visible = _city_ui_active and _side_panel.visible
    _menu_panel.visible = false
    _category_sheet.visible = false
    _toast_panel.visible = false
    for panel in [_top_panel, _bottom_panel, _placement_panel, _side_panel]:
        panel.mouse_filter = Control.MOUSE_FILTER_STOP if _city_ui_active else Control.MOUSE_FILTER_IGNORE


func _show_toast(value: String) -> void:
    if not _city_ui_active or value.is_empty():
        return
    _toast_label.text = value
    _place_toast()
    _toast_panel.visible = true
    _toast_timer.start()


## Keeps the toast clear of the side panel: centred normally, in the free left area when
## the side panel is open.
func _place_toast() -> void:
    if _side_panel.visible:
        _toast_panel.anchor_left = 0.0
        _toast_panel.anchor_right = 0.0
        _toast_panel.offset_left = MARGIN + _safe.x
        _toast_panel.offset_right = get_viewport_rect().size.x - (SIDE_WIDTH + MARGIN + _safe.z) - 8.0
    else:
        _toast_panel.anchor_left = 0.5
        _toast_panel.anchor_right = 0.5
        _toast_panel.offset_left = -300.0
        _toast_panel.offset_right = 300.0


func _on_save_completed(_success: bool, value: String) -> void:
    _show_toast(value)


func _on_load_completed(_success: bool, value: String) -> void:
    _show_toast(value)
    _refresh()


func _tab_label(tab: String) -> String:
    return _t(tab.to_upper())


func _category_label(category: String) -> String:
    return _t("ALL") if category == "all" else _t("CAT_" + category.to_upper())


func _t(key: String) -> String:
    var ro := LocaleService.current_locale == "ro"
    var translations := {
        "LOGISTICS":["Logistică","Logistics"],"WAITING_PICKUP":["Așteaptă transport","Waiting for pickup"],"HAUL_CAPACITY":["Transportat","Hauled"],"TRANSPORT_SPEED":["Viteză","Speed"],"WAITING_AT_PRODUCERS":["Așteaptă la producători","Waiting at producers"],"IN_TRANSIT":["În drum","In transit"],"HAUL_LIMIT":["Capacitate zilnică maximă:","Daily haul limit:"],"ALL":["Toate","All"],"BUILD":["Construire","Build"],"GOALS":["Obiective","Goals"],"TAXES":["Taxe","Taxes"],"WORKER":["angajat","worker"],"BUDGET":["Buget zilnic","Daily budget"],"INCOME":["Venit","Income"],"UPKEEP":["Întreținere","Upkeep"],"NET":["Net","Net"],"LAST_DAY":["Ziua trecută","Last day"],"UNPAID":["neplătit","unpaid"],"ERA":["Epocă","Era"],"NEXT_ERA":["Următoarea epocă:","Next era:"],"LAST_ERA":["Ai atins ultima epocă.","You reached the last era."],"SCENARIO":["Scenariu","Scenario"],"SCENARIO_ACTIVE":["În desfășurare","In progress"],"SCENARIO_WON":["Câștigat!","Won!"],"SCENARIO_LOST":["Termen depășit","Deadline passed"],"DAYS_LEFT":["zile rămase","days left"],"EVENTS":["Evenimente","Events"],"NO_ACTIVE_EVENTS":["Niciun eveniment activ.","No active events."],"FACILITIES":["Facilități subterane","Underground facilities"],"REMOVE_REFUND":["Elimină (35% înapoi)","Remove (35% back)"],"NEW_GAME":["Joc nou","New game"],"CONFIRM_NEW_GAME":["Confirmă (pierzi orașul)","Confirm (city is lost)"],"UNDERGROUND":["Subteran","Underground"],"RESIDENTS":["Locuitori","Residents"],"RESEARCH":["Cercetare","Research"],"POLICIES":["Politici","Policies"],"REPORTS":["Rapoarte","Reports"],"TUTORIAL":["Tutorial","Tutorial"],"SETTINGS":["Setări","Settings"],
        "CAT_HOUSING":["Locuințe","Housing"],"CAT_FOOD":["Hrană","Food"],"CAT_UTILITIES":["Utilități","Utilities"],"CAT_MATERIALS":["Materiale","Materials"],"CAT_INDUSTRY":["Industrie","Industry"],"CAT_SERVICES":["Servicii","Services"],"CAT_LOGISTICS":["Logistică","Logistics"],"CAT_INFRASTRUCTURE":["Infrastructură","Infrastructure"],"CAT_RESEARCH":["Cercetare","Research"],"CAT_GOVERNANCE":["Guvernare","Governance"],"CAT_ECONOMY":["Economie","Economy"],"CAT_DEFENSE":["Apărare","Defense"],
        "ATMOSPHERE":["Atmosferă","Atmosphere"],"EXPOSED":["expuși","exposed"],"SHIELDS":["scuturi active","active shields"],"FORECAST":["Prognoză evenimente","Event forecast"],"NO_FORECAST":["Construiește un observator ca să vezi evenimentele din timp.","Build an observatory to see events coming."],"FORECAST_CLEAR":["Cer liniștit în zilele următoare.","Calm skies for the coming days."],"IN":["peste","in"],"DAYS":["zile","days"],
        "POWER_USE":["Consum energie","Energy use"],"POWERED":["alimentat","powered"],"NO_POWER":["fără curent","no power"],"SHIELD_RADIUS":["Rază scut (plăci)","Shield radius (tiles)"],"TELEPORT_RADIUS":["Rază teleport (plăci)","Teleport radius (tiles)"],"HAUL_BONUS":["Transport suplimentar","Extra haul capacity"],"TELEPORTED":["Teleportat azi","Teleported today"],"SUPPLIED":["Livrat la fabrici azi","Delivered to workplaces today"],
        "SAVE":["Salvează","Save"],"POP":["Populație","Pop"],"DAY":["Ziua","Day"],"NO_BUILDINGS":["Nicio clădire în această categorie.","No buildings in this category."],
        "CANCEL":["Anulează","Cancel"],"BUILD_HERE":["Construiește","Build here"],"CENTER_CITY":["Centrează orașul","Center city"],
        "PLACE_BLOCKED":["Loc blocat. Alege lângă o cărare sau clădire, sau atinge un acoperiș plat ca să construiești deasupra.","Blocked. Pick a spot next to a path or building, or tap a flat roof to build on top."],"PLACE_COST":["Resurse insuficiente.","Not enough resources."],"PLACE_READY":["Atinge clădirea sau apasă Construiește.","Tap the building or press Build."],
        "WORKERS":["Lucrători","Workers"],"CONDITION":["Stare","Condition"],"UPGRADE":["Îmbunătățire","Upgrade"],"CONSTRUCTION":["Zile de construcție","Construction days"],"INPUTS":["Intrări","Inputs"],"OUTPUTS":["Ieșiri","Outputs"],"LOCAL_STOCK":["Stoc local","Local stock"],"LOCAL_DEPOSIT":["Zăcământ local rămas","Local deposit left"],"UNDERGROUND_LINK":["Legătură subterană","Underground link"],"OPEN":["Deschisă","Open"],"UNDER_CONSTRUCTION":["În construcție","Under construction"],
        "CANCEL_BUILD":["Anulează construcția","Cancel construction"],"UPGRADE_BUILDING":["Îmbunătățește","Upgrade building"],"REPAIR_BUILDING":["Repară","Repair building"],"CONFIRM_DEMOLISH":["Confirmă demolarea","Confirm demolition"],"DEMOLISH":["Demolare","Demolish"],
        "AGE":["Vârstă","Age"],"NOW":["Acum","Now"],"HOME":["Locuință","Home"],"WORKPLACE":["Loc de muncă","Workplace"],"HEALTH":["Sănătate","Health"],"HAPPINESS":["Fericire","Happiness"],"NEEDS":["Nevoi","Needs"],"HAPPINESS_FACTORS":["Factori fericire","Happiness factors"],"ASSIGN_JOB":["Alocă un loc de muncă","Assign a job"],
        "ACCESS_SHAFTS":["Puțuri de acces","Access shafts"],"EXCAVATED_PASSAGES":["Tuneluri excavate","Excavated passages"],"CONNECTED_EXCAVATION":["Extindere conectată","Connected excavation"],"TUNNEL_NOTE":["Tunelurile sunt stabile: săpatul este uniform, fără grinzi sau prăbușiri.","Passages are stable: digging is uniform, with no supports or collapses."],"SHAFT_FIRST":["Construiește un Puț de acces pentru prima intrare subterană.","Build an Access Shaft to open the first underground entrance."],"PLACE_SHAFT":["Amplasează puț de acces","Place Access Shaft"],"FOCUS":["Mergi la puț","Go to shaft"],"NO_FRONTIER":["Nicio zonă de săpat accesibilă.","No accessible excavation frontier."],"DIG":["Sapă","Dig"],"DEPTH":["adâncime","depth"],"DIG_HERE":["Sapă aici","Dig here"],"DIG_DONE":["Gata","Done"],"DIG_OPEN":["Deschide unealta de săpat","Open the dig tool"],"DIG_HINT":["Atinge o celulă luminată, apoi Sapă.","Tap a lit cell, then press Dig."],"DIG_HOWTO":["Trage ca să derulezi în jos. Atinge o celulă săpată ca să construiești o facilitate.","Drag to scroll down. Tap a dug cell to build a facility."],"DIG_UNREACHABLE":["Sapă lângă o celulă deja deschisă.","Dig next to a cell that is already open."],"CELL":["Celula","Cell"],"CELL_OPTIONS":["Opțiuni","Options"],"DEPOSIT":["Zăcământ","Deposit"],
        "SEARCH_RESIDENTS":["Caută locuitori","Search residents"],"ACTIVE_RESEARCH":["Cercetare activă","Active research"],"SELECT_RESEARCH":["Alege o ramură de cercetare.","Select a research branch."],"NO_RESEARCH":["Nicio cercetare disponibilă.","No research available."],
        "MAYOR":["Primar","Mayor"],"DELEGATION":["Nivel delegare","Delegation level"],"FACTIONS":["Grupuri de interes","Interest groups"],"PROPOSE_EVENT":["Propune un eveniment","Propose an event"],
        "HOUSING":["Locuire","Housing"],"EMPLOYMENT":["Ocupare","Employment"],"AVERAGE_HAPPINESS":["Fericire medie","Average happiness"],"SEVEN_DAY_FORECAST":["Prognoză 7 zile","Seven-day forecast"],"IN_7_DAYS":["în 7 zile","in 7 days"],"BOTTLENECKS":["Blocaje","Bottlenecks"],"NO_ACTIVE_BOTTLENECKS":["Nu sunt blocaje active.","No active bottlenecks."],
        "TUTORIAL_COMPLETE":["Tutorial complet. Sandbox-ul este liber.","Tutorial complete. The sandbox is unrestricted."],"REPLAY_TUTORIAL":["Reia tutorialul","Replay tutorial"],"SKIP_TUTORIAL":["Sari peste tutorial","Skip tutorial"],
        "CITY_NAME":["Numele orașului","City name"],"APPLY_NAME":["Aplică numele","Apply name"],"LANGUAGE":["Limbă","Language"],"DISPLAY":["Afișare","Display"],"LARGE_UI":["Interfață mare","Large interface"],"REDUCED_MOTION":["Mișcare redusă","Reduced motion"],"SHOW_PERF":["Arată performanța","Show performance"],"SAVE_SYSTEM":["Sistem salvare","Save system"],"SAVE_NOW":["Salvează acum","Save now"],"LOAD_SAVE":["Încarcă salvarea","Load save"]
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
    var colors := {"food":Color(0.95,0.8,0.55),"water":Color(0.55,0.82,0.98),"energy":Color(0.99,0.88,0.5),"credits":Color(0.9,0.88,0.6),"timber":Color(0.85,0.68,0.46),"stone":Color(0.82,0.82,0.8),"metal":Color(0.72,0.86,0.9)}
    return colors.get(resource_id, ThemeHelper.TEXT)


func _policy_label(policy_id: String) -> String:
    var labels := {"rationing":"Emergency rationing","safety_first":"Prioritize safety","education_fund":"Education funding"}
    return String(labels.get(policy_id, policy_id.capitalize()))
