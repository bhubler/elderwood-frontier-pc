extends CanvasLayer

const ElderwoodType := preload("res://scripts/elderwood_type.gd")
## Frontier village interactions: NPCs, inn interior, dialogue, and starter inventory.
@export var inventory_only := false

const PanelHeader := preload("res://scripts/panel_header.gd")
const AreaTransition := preload("res://scripts/area_transition.gd")
const BACKPACK_CAPACITY := 24
const INTERACT_DISTANCE := 115.0
const FORSAKEN_CHAPTER := "res://scenes/frontier/forsaken_chapter.tscn"
const PINEWOOD_SCRIPT := "res://scripts/pinewood_forest.gd"
const EAST_PINEWOOD_TEST_SIGN := Vector2(-255, 56)
const EAST_PINEWOOD_TEST_TITLE := "East Pinewood · Test Shortcut"
const BLACK_HAND_TEST_SIGN := Vector2(-505, 56)
const BLACK_HAND_TEST_TITLE := "Black Hand · Test Shortcut"
const PINEWOOD_ENTRANCE := Vector2(4, -670)
const PINEWOOD_APPROACH_DISTANCE := 440.0
const PINEWOOD_RELEASE_DISTANCE := 580.0
const PINEWOOD_MAX_HEALTH := 100
const PINEWOOD_MAX_MANA := 100.0
const PINEWOOD_ENTRY_DISTANCE := 175.0
const ROAD_REWARD := 35
const RITE_WOLF_COUNT := 4
enum RoadQuest { OFFERED, ACTIVE, COMPLETE }

const VillageNPC := preload("res://scripts/village_npc.gd")
var player: CharacterBody2D
var ui: PanelContainer
var message: Label
var quest_offer: CenterContainer
var accept_quest: Button
var quest_title: Label
var quest_details: Label
var decline_quest: Button
var turning_in_quest := false
var dialogue_continue_only := false
const DialoguePanel := preload("res://scripts/dialogue_panel.gd")
const DialoguePortrait := preload("res://scripts/dialogue_portrait.gd")
var quest_rewards: HBoxContainer
var quest_accept_action: Callable
var guild_referral_accepted := false
const GOLD_REWARD := {"name": "Gold", "kind": "currency", "rarity": "Common", "description": "Spend gold with merchants throughout the frontier."}
const RITE_POTIONS := {
    "rite_health_potions": {"name": "Health Potion x2", "kind": "consumable", "rarity": "Common", "description": "Restores health during an adventure.", "charges": 2},
    "rite_mana_potions": {"name": "Mana Potion x2", "kind": "consumable", "rarity": "Common", "description": "Restores mana during an adventure.", "charges": 2},
}
var quest_portrait: DialoguePortrait
var health_bar: ProgressBar
var mana_bar: ProgressBar
var health_text: Label
var mana_text: Label
var travel_button: Button
var offered_route: Dictionary = {}
const InventoryFinish := preload("res://scripts/inventory_finish.gd")
const InventorySlot := preload("res://scripts/inventory_slot.gd")
const InventoryPortrait := preload("res://scripts/inventory_portrait.gd")
var inventory_portrait: InventoryPortrait
var inventory_stats: Label
var item_action: Button
var second_accessory_action: Button
var inspected_item := ""
const CharacterMenuPanel := preload("res://scripts/character_menu_panel.gd")
const FILTERS := ["All", "Weapons", "Armor", "Food", "Potions", "Miscellaneous"]
const CONSUMABLE_FILTERS := {
    "bread": "Food", "healing_potion": "Potions",
    "rite_health_potions": "Potions", "rite_mana_potions": "Potions",
}
var visible_backpack: Array[String] = []
var backpack_filter := "All"
const Spellbook := preload("res://scripts/spellbook.gd")
var spellbook: Spellbook
var inventory_page: HBoxContainer
var spells_page: PanelContainer
var menu_tabs: ButtonGroup
var inventory_tab: Button
var inventory_panel: PanelContainer
var pinewood_script: GDScript
var notice_timer: Timer
var inventory_grid: GridContainer
var equipment_slots: Dictionary = {}
var gold_label: Label
var item_details: Label
const DEFAULT_EQUIPMENT := {
    "weapon": "rusty_sword", "armor": "cloak", "accessory": "", "accessory_2": "",
    "shield": "", "helmet": "", "boots": "", "belt": "",
}
const EQUIPMENT_COLUMNS := [
    ["helmet", "armor", "belt", "boots"],
    ["weapon", "shield", "accessory", "accessory_2"],
]
var equipment: Dictionary = DEFAULT_EQUIPMENT.duplicate()
var backpack: Array[String] = ["old_map", "bread", "healing_potion"]
var item_data: Dictionary = {
    "rusty_sword": {"name": "Worn Iron Sword", "kind": "weapon", "icon": "⚔", "rarity": "Common", "description": "A battered but reliable blade.", "attack": 3},
    "cloak": {"name": "Traveler\u0027s Cloak", "kind": "armor", "icon": "◈", "rarity": "Common", "description": "A weathered cloak for the long road.", "defense": 1},
    "old_map": {"name": "Old Frontier Map", "kind": "quest", "icon": "▤", "rarity": "Uncommon", "description": "A faded map marking the old forest trails."},
    "bread": {"name": "Bread x2", "kind": "consumable", "icon": "●", "rarity": "Common", "description": "Simple provisions for a journey."},
    "healing_potion": {"name": "Minor Healing Potion", "kind": "consumable", "icon": "◆", "rarity": "Uncommon", "description": "A crimson restorative draught."}
}
var prompt: Label
var forest: Node2D
var pinewood_requested := false
var chapter: Node2D
var stonehaven_terrain_cache: TileMapLayer
var gate_resources := Vector2(100, 100)
const TravelMap := preload("res://scripts/frontier/travel_map.gd")
const MapData := preload("res://scripts/frontier/travel_map_data.gd")
var travel_map: TravelMap
var map_host: CanvasLayer
var map_delay := 0.0
var playthrough_progress := ConfigFile.new()
var defeated_wolves: Array[int] = []
var road_quest := RoadQuest.OFFERED
var opening_greeting_shown := false

var inventory_open := false
var inside_inn := false
var conversation_open := false
var gold := 25
var items := ["Traveler's Cloak", "Old Map", "Bread x2"]
var people := [
    {"name": "Mara", "role": "Innkeeper", "pos": Vector2(-285, -165),
        "route": [Vector2(-240, -107), Vector2(-330, -115)], "wait": 2.5, "speed": 39.0,
        "words": "Welcome to the Wayfarer Inn! Travelers are always welcome. Come inside and rest by the hearth."},
    {"name": "Elden", "role": "Village Elder", "pos": Vector2(40, -80),
        "route": [Vector2(40, -80), Vector2(65, -104)], "wait": 5.0, "speed": 31.0,
        "words": "You have taken your first steps into adulthood. There is much more for you to discover in Stonehaven."},
    {"name": "Pip", "role": "Merchant", "pos": Vector2(290, 30),
        "route": [Vector2(347, 30), Vector2(221, 35)], "wait": 1.0, "speed": 44.0,
        "words": "Fresh supplies! The wilderness rewards those who come prepared."},
    {"name": "Rowan", "role": "Villager", "pos": Vector2(-360, 250),
        "route": [Vector2(-285, 173), Vector2(-141, 83), Vector2(-245, 104)],
        "wait": 3.5, "speed": 53.0,
        "words": "The forest is beautiful, but I wouldn't wander too far after dusk."}
]
var villagers: Array[VillageNPC] = []
var speaker: VillageNPC
var interior: Node2D
var innkeeper: VillageNPC
var inn_patrons: Array[VillageNPC] = []
const INN_PATRONS := [
    {"name": "Darin", "role": "Traveling adventurer", "position": Vector2(4020, -48), "words": "A warm meal and a dry bed. Better than another night beneath the pines."},
    {"name": "Lysa", "role": "Village resident", "position": Vector2(4330, -92), "words": "Mara keeps a fine hearth. I come here whenever the evenings grow cold."}
]
const INNKEEPER_POSITION := Vector2(4478, -73)
const INNKEEPER_SERVICE := Vector2(4478, 23)
const INN_EXIT := Vector2(4200, 199)
var return_position := Vector2.ZERO
var previous_camera_zoom := Vector2.ONE

func _ready() -> void:
    player = get_parent().get_node_or_null("Player") as CharacterBody2D
    if player == null:
        return
    _make_interface()
    _make_inventory_window()
    _make_travel_map()
    if player.has_method("set_equipment"):
        player.set_equipment(equipment, item_data)
    if inventory_only:
        return
    _make_villagers()
    if OS.has_feature("editor"):
        var sign := Label.new()
        sign.text = EAST_PINEWOOD_TEST_TITLE
        sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
        sign.position = EAST_PINEWOOD_TEST_SIGN - Vector2(112, 28)
        sign.size.x = 224
        sign.z_index = 12
        sign.add_theme_color_override("font_color", Color("#ffda91"))
        sign.add_theme_constant_override("outline_size", 5)
        get_parent().add_child.call_deferred(sign)
        var black_hand_sign := sign.duplicate() as Label
        black_hand_sign.text = BLACK_HAND_TEST_TITLE
        black_hand_sign.position = BLACK_HAND_TEST_SIGN - Vector2(112, 28)
        get_parent().add_child.call_deferred(black_hand_sign)
    _show_message("Welcome to Elderwood Village. WASD to move, E to interact, I for inventory.", 5.0)

func _make_interface() -> void:
    var holder := Control.new()
    holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(holder)
    prompt = Label.new()
    prompt.position = Vector2(24, 18)
    prompt.add_theme_font_size_override("font_size", 18)
    prompt.add_theme_color_override("font_color", Color("#ffe5ad"))
    holder.add_child(prompt)
    ui = PanelContainer.new()
    holder.add_child(ui)
    ui.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
    ui.offset_left = 22
    ui.offset_right = 432
    ui.offset_top = -24
    ui.offset_bottom = -24
    ui.grow_vertical = Control.GROW_DIRECTION_BEGIN
    ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.075, 0.09, 0.09, 0.95)
    style.border_color = Color("#9a774b")
    style.set_border_width_all(2)
    style.set_corner_radius_all(6)
    style.set_content_margin_all(12)
    InventoryFinish.style_dialog(ui)
    message = Label.new()
    message.custom_minimum_size = Vector2(382, 0)
    message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    message.add_theme_font_size_override("font_size", 15)
    message.add_theme_color_override("font_color", Color("#f4e8ce"))
    ui.add_child(message)
    ui.hide()
    _make_status_bars(holder, style)
    travel_button = Button.new()
    travel_button.focus_mode = Control.FOCUS_NONE
    travel_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    travel_button.pressed.connect(_activate_offered_route)
    holder.add_child(travel_button)
    travel_button.hide()
    _make_quest_offer(holder)
    notice_timer = Timer.new()
    notice_timer.one_shot = true
    notice_timer.timeout.connect(_on_notice_timeout)
    add_child(notice_timer)

func _make_status_bars(holder: Control, style: StyleBoxFlat) -> void:
    var panel := PanelContainer.new()
    holder.add_child(panel)
    panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    panel.offset_left = -248
    panel.offset_right = -24
    panel.offset_top = 18
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    panel.add_theme_stylebox_override("panel", style)
    var bars := VBoxContainer.new()
    bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
    panel.add_child(bars)
    health_text = Label.new()
    bars.add_child(health_text)
    health_bar = _make_bar(bars, Color("#a84144"), PINEWOOD_MAX_HEALTH)
    mana_text = Label.new()
    bars.add_child(mana_text)
    mana_bar = _make_bar(bars, Color("#486dbb"), PINEWOOD_MAX_MANA)

func update_resource_bars(health: float, max_health: float, mana: float, max_mana: float) -> void:
    health_bar.max_value = max_health
    mana_bar.max_value = max_mana
    health_bar.value = health
    mana_bar.value = mana
    health_text.text = "Health   %d / %d" % [health, max_health]
    mana_text.text = "Mana     %d / %d" % [mana, max_mana]

func _make_bar(parent: Control, color: Color, maximum: float) -> ProgressBar:
    var bar := ProgressBar.new()
    bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
    bar.max_value = maximum
    bar.step = 0
    bar.show_percentage = false
    bar.custom_minimum_size.y = 10
    var fill := StyleBoxFlat.new()
    fill.bg_color = color
    fill.set_corner_radius_all(3)
    bar.add_theme_stylebox_override("fill", fill)
    parent.add_child(bar)
    return bar

func _make_quest_offer(holder: Control) -> void:
    quest_offer = CenterContainer.new()
    holder.add_child(quest_offer)
    quest_offer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var panel := DialoguePanel.new()
    quest_offer.add_child(panel)
    panel.build(_close_quest_offer)
    quest_title = panel.title
    quest_portrait = panel.portrait
    quest_details = panel.details
    quest_rewards = HBoxContainer.new()
    quest_rewards.add_theme_constant_override("separation", 8)
    panel.content.add_child(quest_rewards)
    var actions := HBoxContainer.new()
    actions.alignment = BoxContainer.ALIGNMENT_END
    panel.content.add_child(actions)
    decline_quest = Button.new()
    decline_quest.pressed.connect(_close_quest_offer)
    actions.add_child(decline_quest)
    InventoryFinish.style_dialog_action(decline_quest)
    accept_quest = Button.new()
    accept_quest.custom_minimum_size.y = 36
    accept_quest.pressed.connect(_confirm_road_quest)
    actions.add_child(accept_quest)
    InventoryFinish.style_dialog_action(accept_quest)
    quest_offer.hide()

func _show_intro_objective() -> void:
    show_person_dialogue("Speak to the Village Elder",
        "Find Elder Elden in Elderwood Village. Look for the gold quest marker above his head, then press E when you’re near him.",
        null, VillageNPC.ART[&"Elden"])

func show_person_dialogue(title: String, words: String, actor: Node, fallback: Texture2D = null) -> void:
    quest_accept_action = Callable()
    _show_quest_rewards({})
    dialogue_continue_only = true
    conversation_open = true
    quest_title.text = title
    quest_details.text = words
    quest_portrait.show_speaker(actor, fallback, true)
    accept_quest.text = "Continue"
    decline_quest.hide()
    notice_timer.stop()
    ui.hide()
    quest_offer.show()
    player.set_physics_process(false)
    accept_quest.grab_focus()

func _show_quest_offer(turn_in := false) -> void:
    quest_accept_action = Callable()
    _show_quest_rewards(_rite_rewards())
    quest_portrait.show_speaker(speaker, VillageNPC.ART[&"Elden"], true)
    dialogue_continue_only = false
    decline_quest.show()
    turning_in_quest = turn_in
    quest_title.text = "Rite of Manhood — Complete" if turn_in else "Your Fifteenth Birthday — Rite of Manhood"
    quest_details.text = ("Elden — Village Elder:\n\nYou have returned safely and protected our sheep. You have passed your rite of manhood, and I am proud of you. Take %d gold, two health potions, and two mana potions." if turn_in else "Elden — Village Elder:\n\nHappy fifteenth birthday! We have trained you for this day. You have become a young man, proficient with the sword and skilled with magic, and now you are ready to set out on your own.\n\nFour wolves in Pinewood Forest have been threatening our sheep. Go into the forest, defeat all four, and return to me. This will be your first quest, and your rite of manhood.\n\nReward: %d gold, two health potions, and two mana potions.") % ROAD_REWARD
    accept_quest.text = "Claim reward" if turn_in else "Accept quest"
    decline_quest.text = "Later" if turn_in else "Decline"
    notice_timer.stop()
    ui.hide()
    quest_offer.show()
    player.set_physics_process(false)
    accept_quest.grab_focus()

func _close_quest_offer() -> void:
    quest_offer.hide()
    quest_accept_action = Callable()
    dialogue_continue_only = false
    player.set_physics_process(true)
    conversation_open = false

func show_quest_handoff(title: String, words: String, actor: Node, on_accept: Callable,
        fallback: Texture2D = null, rewards: Dictionary = {}) -> void:
    show_person_dialogue(title, words, actor, fallback)
    dialogue_continue_only = false
    quest_accept_action = on_accept
    accept_quest.text = "Accept"
    decline_quest.text = "Later"
    decline_quest.show()
    _show_quest_rewards(rewards)

func _show_quest_rewards(rewards: Dictionary) -> void:
    for child in quest_rewards.get_children():
        quest_rewards.remove_child(child)
        child.queue_free()
    quest_rewards.visible = not rewards.is_empty()
    for id: String in rewards:
        var slot := InventorySlot.new()
        slot.show_item(id, rewards[id])
        slot.focus_mode = Control.FOCUS_NONE
        quest_rewards.add_child(slot)
        var label := Label.new()
        label.text = rewards[id]["name"]
        quest_rewards.add_child(label)

func _rite_rewards() -> Dictionary:
    var coin := GOLD_REWARD.duplicate()
    coin["name"] = "%d gold" % ROAD_REWARD
    return {"quest_gold": coin}.merged(RITE_POTIONS)

func _show_guild_referral(reward_just_claimed := false) -> void:
    var opening := "You’ve earned your place on the road, and I’m proud of you. " if reward_just_claimed else ""
    show_quest_handoff("Join the Adventurer’s Guild",
        opening + "Travel to Stonehaven and register with the Adventurer’s Guild as a D-rank adventurer.",
        speaker, _accept_guild_referral, VillageNPC.ART[&"Elden"],
        _rite_rewards() if reward_just_claimed else {})

func _accept_guild_referral() -> void:
    guild_referral_accepted = true
    _update_pip_marker()

func _confirm_road_quest() -> void:
    if quest_accept_action.is_valid():
        var action := quest_accept_action
        _close_quest_offer()
        action.call()
    elif dialogue_continue_only:
        _close_quest_offer()
    elif not turning_in_quest:
        _accept_road_quest()
    elif quest_offer.visible and _road_ready_to_turn_in():
        var needed := 0
        for id: String in RITE_POTIONS:
            if id not in backpack:
                needed += 1
        if backpack.size() + needed > BACKPACK_CAPACITY:
            quest_details.text = "Make room in your backpack for the potions, then claim your reward."
            return
        road_quest = RoadQuest.COMPLETE
        gold += ROAD_REWARD
        for id: String in RITE_POTIONS:
            grant_item(id, RITE_POTIONS[id].duplicate())
        _update_pip_marker()
        _show_guild_referral(true)

func _accept_road_quest() -> void:
    if not quest_offer.visible or road_quest != RoadQuest.OFFERED:
        return
    road_quest = RoadQuest.ACTIVE
    _update_pip_marker()
    _close_quest_offer()
    var already_clear := defeated_wolves.size() >= RITE_WOLF_COUNT
    var objective := "Return to Elder Elden for your reward." if already_clear else "Defeat four wolves threatening the village sheep in Pinewood Forest."
    _show_message("Quest accepted — Rite of Manhood\n" + objective, 5.0)

func _make_inventory_window() -> void:
    var panel := CharacterMenuPanel.new()
    panel.process_mode = Node.PROCESS_MODE_ALWAYS
    panel.close_requested.connect(_close_inventory)
    inventory_panel = panel
    add_child(panel)
    panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    inventory_panel.add_theme_stylebox_override("panel",
        InventoryFinish.surface(InventoryFinish.CHARCOAL, InventoryFinish.BRASS, 14, false, true))
    var layout := VBoxContainer.new()
    layout.add_theme_constant_override("separation", 8)
    inventory_panel.add_child(layout)
    var header := PanelContainer.new()
    header.add_theme_stylebox_override("panel",
        InventoryFinish.surface(Color("#363638"), InventoryFinish.BRASS, 9))
    layout.add_child(header)
    var top := HBoxContainer.new()
    top.add_theme_constant_override("separation", 14)
    header.add_child(top)
    var heading := Label.new()
    ElderwoodType.heading(heading)
    heading.text = "Character & Inventory"
    heading.add_theme_font_size_override("font_size", 22)
    heading.add_theme_color_override("font_color", Color("#e7c589"))
    heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    top.add_child(heading)
    gold_label = Label.new()
    gold_label.add_theme_color_override("font_color", Color("#e7c589"))
    top.add_child(gold_label)
    PanelHeader.add_close_button(top, _close_inventory)
    InventoryFinish.style_button(top.get_node("CloseButton"), InventoryFinish.RECESS, InventoryFinish.BRASS, 4)
    var tabs := HBoxContainer.new()
    layout.add_child(tabs)
    menu_tabs = ButtonGroup.new()
    inventory_tab = _menu_tab(tabs, "Inventory", false)
    inventory_tab.button_pressed = true
    _menu_tab(tabs, "Spells", true)
    var skills := _menu_tab(tabs, "🔒 Skills", false)
    skills.disabled = true
    skills.tooltip_text = "Skills are locked."
    var columns := HBoxContainer.new()
    inventory_page = columns
    columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
    columns.add_theme_constant_override("separation", 9)
    layout.add_child(columns)
    var left := VBoxContainer.new()
    left.custom_minimum_size = Vector2(330, 0)
    left.add_theme_constant_override("separation", 9)
    _inventory_well(columns, left)
    var loadout := HBoxContainer.new()
    loadout.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    loadout.add_theme_constant_override("separation", 8)
    left.add_child(loadout)
    _add_equipment_column(loadout, EQUIPMENT_COLUMNS[0])
    inventory_portrait = InventoryPortrait.new()
    inventory_portrait.custom_minimum_size = Vector2(146, 222)
    inventory_portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    inventory_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    loadout.add_child(inventory_portrait)
    _add_equipment_column(loadout, EQUIPMENT_COLUMNS[1])
    inventory_stats = Label.new()
    inventory_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    inventory_stats.add_theme_color_override("font_color", Color("#dfc08a"))
    left.add_child(inventory_stats)
    var right := VBoxContainer.new()
    right.custom_minimum_size = Vector2(420, 0)
    right.add_theme_constant_override("separation", 9)
    _inventory_well(columns, right)
    var bag_title := Label.new()
    ElderwoodType.heading(bag_title)
    bag_title.text = "Backpack"
    bag_title.add_theme_color_override("font_color", Color("#dfc08a"))
    right.add_child(bag_title)
    var filter := OptionButton.new()
    filter.accessibility_name = "Backpack filter"
    for category in FILTERS:
        filter.add_item(category)
    filter.item_selected.connect(_filter_backpack)
    InventoryFinish.style_button(filter, InventoryFinish.RECESS, InventoryFinish.BRASS, 7)
    right.add_child(filter)
    inventory_grid = GridContainer.new()
    inventory_grid.columns = 6
    inventory_grid.add_theme_constant_override("h_separation", 5)
    inventory_grid.add_theme_constant_override("v_separation", 5)
    right.add_child(inventory_grid)
    var details_frame := PanelContainer.new()
    details_frame.custom_minimum_size = Vector2(420, 106)
    details_frame.add_theme_stylebox_override("panel",
        InventoryFinish.surface(Color("#242425"), InventoryFinish.BRASS.darkened(0.25), 11, true))
    right.add_child(details_frame)
    item_details = Label.new()
    item_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    item_details.add_theme_color_override("font_color", Color("#e6d4b0"))
    details_frame.add_child(item_details)
    item_action = Button.new()
    item_action.pressed.connect(_apply_inspected_item)
    right.add_child(item_action)
    InventoryFinish.style_button(item_action, Color("#3a3228"), InventoryFinish.BRASS, 7, false)
    second_accessory_action = Button.new()
    second_accessory_action.text = "Equip in Accessory 2"
    second_accessory_action.pressed.connect(_apply_inspected_item.bind("accessory_2"))
    right.add_child(second_accessory_action)
    InventoryFinish.style_button(second_accessory_action, Color("#3a3228"), InventoryFinish.BRASS, 7, false)
    spells_page = PanelContainer.new()
    spells_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
    spells_page.add_theme_stylebox_override("panel",
        InventoryFinish.surface(InventoryFinish.RECESS, InventoryFinish.BRASS, 25, true))
    layout.add_child(spells_page)
    spellbook = Spellbook.new()
    spells_page.add_child(spellbook)
    spells_page.hide()
    var footer := Label.new()
    footer.text = "Paused  ·  I or Esc to close"
    footer.add_theme_font_size_override("font_size", 13)
    footer.add_theme_color_override("font_color", Color("#ad9c80"))
    layout.add_child(footer)
    _refresh_inventory()
    inventory_panel.hide()

func _menu_tab(parent: HBoxContainer, title: String, spells: bool) -> Button:
    var tab := Button.new()
    tab.text = title
    tab.toggle_mode = true
    tab.button_group = menu_tabs
    tab.custom_minimum_size.x = 116
    tab.pressed.connect(_show_character_page.bind(spells))
    InventoryFinish.style_button(tab, InventoryFinish.CHARCOAL, InventoryFinish.BRASS, 8, false)
    parent.add_child(tab)
    return tab

func _show_character_page(spells: bool) -> void:
    inventory_page.visible = not spells
    spells_page.visible = spells
    if spells:
        var learned := bool(playthrough_progress.get_value("chapter", "spell_learned", false))
        if inventory_only:
            learned = get_parent().state.spell_learned
        spellbook.show_progress(learned)

func _filter_backpack(index: int) -> void:
    backpack_filter = FILTERS[index]
    _refresh_inventory()

func _item_category(item_id: String) -> String:
    var data: Dictionary = item_data.get(item_id, {})
    var kind: String = data.get("kind", "")
    if kind == "weapon":
        return "Weapons"
    if kind in ["armor", "shield", "helmet", "boots", "belt"]:
        return "Armor"
    return data.get("category", CONSUMABLE_FILTERS.get(item_id, "Miscellaneous"))

func _add_equipment_column(parent: HBoxContainer, kinds: Array) -> void:
    var column := VBoxContainer.new()
    parent.add_child(column)
    for kind: String in kinds:
        var slot := InventorySlot.new()
        slot.pressed.connect(_inspect_equipped.bind(kind))
        column.add_child(slot)
        equipment_slots[kind] = slot
        var title := Label.new()
        title.text = _equipment_label(kind)
        title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        title.add_theme_font_size_override("font_size", 12)
        column.add_child(title)

func _equipment_label(kind: String) -> String:
    match kind:
        "accessory": return "Accessory 1"
        "accessory_2": return "Accessory 2"
        _: return kind.capitalize()

func _inventory_well(parent: HBoxContainer, content: Control) -> void:
    var panel := PanelContainer.new()
    panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    panel.add_theme_stylebox_override("panel",
        InventoryFinish.surface(InventoryFinish.RECESS, InventoryFinish.BRASS.darkened(0.20), 10, true))
    parent.add_child(panel)
    panel.add_child(content)

func _refresh_inventory() -> void:
    gold_label.text = "%d GOLD" % gold
    if is_instance_valid(player):
        inventory_portrait.show_character(player, equipment.get("weapon", ""))
        inventory_stats.text = "%s  ·  Attack +%d  ·  Defense +%d" % [
            player.race, player.attack_bonus, player.defense_bonus]
    for kind in equipment_slots:
        var item_id: String = equipment[kind]
        var slot: InventorySlot = equipment_slots[kind]
        slot.show_item(item_id, item_data.get(item_id, {}), "Empty %s slot" % _equipment_label(kind).to_lower())
    if inventory_grid.get_child_count() == 0:
        for i in range(BACKPACK_CAPACITY):
            var button := InventorySlot.new()
            button.pressed.connect(_select_backpack_slot.bind(i))
            inventory_grid.add_child(button)
    visible_backpack.clear()
    for item_id in backpack:
        if backpack_filter == "All" or _item_category(item_id) == backpack_filter:
            visible_backpack.append(item_id)
    if inspected_item in backpack and inspected_item not in visible_backpack:
        inspected_item = ""
    for i in range(BACKPACK_CAPACITY):
        var button := inventory_grid.get_child(i) as InventorySlot
        var item_id := visible_backpack[i] if i < visible_backpack.size() else ""
        button.show_item(item_id, item_data.get(item_id, {}))
    _select_item(inspected_item)

func copy_items_from(source: CanvasLayer) -> void:
    equipment = DEFAULT_EQUIPMENT.merged(source.equipment, true)
    backpack.assign(source.backpack)
    item_data = source.item_data.duplicate(true)
    gold = source.gold
    if is_instance_valid(player):
        player.set_equipment(equipment, item_data)
        _refresh_inventory()

func grant_item(item_id: String, definition: Dictionary) -> bool:
    if item_id in backpack:
        return true
    if backpack.size() >= BACKPACK_CAPACITY:
        return false
    item_data[item_id] = definition
    backpack.append(item_id)
    _refresh_inventory()
    return true

func remove_item(item_id: String) -> void:
    if item_id in backpack:
        backpack.erase(item_id)
        _refresh_inventory()

func _select_backpack_slot(index: int) -> void:
    if index < visible_backpack.size():
        _select_item(visible_backpack[index])

func _inspect_equipped(kind: String) -> void:
    _select_item(equipment.get(kind, ""))

func _select_item(item_id: String) -> void:
    second_accessory_action.hide()
    var equipped_slot: String = str(equipment.find_key(item_id)) if not item_id.is_empty() and item_id in equipment.values() else ""
    var equipped := not equipped_slot.is_empty()
    if not item_data.has(item_id) or (not equipped and item_id not in backpack):
        inspected_item = ""
        item_details.text = "Select an item to inspect it."
        item_action.hide()
        return
    inspected_item = item_id
    var data: Dictionary = item_data[item_id]
    var kind: String = data["kind"]
    item_details.text = "%s  ·  %s\n%s" % [data["name"], data["rarity"], data["description"]]
    item_action.hide()
    if kind in equipment:
        var current: Dictionary = item_data.get(equipment[kind], {})
        for stat in ["attack", "defense"]:
            if data.has(stat) or current.has(stat):
                var value := int(data.get(stat, 0))
                var change := value - int(current.get(stat, 0))
                item_details.text += "\n%s +%d" % [stat.capitalize(), value]
                if not equipped:
                    if kind == "accessory":
                        var other: Dictionary = item_data.get(equipment["accessory_2"], {})
                        item_details.text += " (%+d vs. slot 1, %+d vs. slot 2)" % [change, value - int(other.get(stat, 0))]
                    else:
                        item_details.text += " (%+d vs. equipped)" % change
        item_action.text = "Unequip" if equipped else ("Equip in Accessory 1" if kind == "accessory" else "Equip")
        second_accessory_action.visible = not equipped and kind == "accessory"
        item_action.show()
    elif item_id in ["rite_health_potions", "rite_mana_potions"]:
        item_action.text = "Drink potion"
        item_action.show()

func _apply_inspected_item(target_slot := "") -> void:
    if inspected_item.is_empty():
        return
    if inspected_item in ["rite_health_potions", "rite_mana_potions"]:
        _drink_rite_potion(inspected_item)
        return
    var kind: String = item_data[inspected_item]["kind"]
    var equipped_slot: Variant = equipment.find_key(inspected_item)
    if equipped_slot != null:
        if backpack.size() >= BACKPACK_CAPACITY:
            item_details.text = "Your backpack is full. Make room before unequipping this item."
            return
        _unequip(str(equipped_slot))
    elif inspected_item in backpack:
        _equip(inspected_item, target_slot if kind == "accessory" and target_slot == "accessory_2" else kind)

func _drink_rite_potion(item_id: String) -> void:
    var is_health := item_id == "rite_health_potions"
    var key := "health" if is_health else "mana"
    var charges := int(item_data[item_id].get("charges", 0))
    if charges <= 0:
        return
    var restored := 0.0
    if inventory_only:
        var chapter := get_parent()
        var cap := float(chapter.call("_effective_max_health")) if is_health else 100.0
        var old := float(chapter.get(key))
        var now := minf(cap, old + (25.0 if is_health else 30.0))
        chapter.set(key, int(now) if is_health else now)
        restored = now - old
    elif is_instance_valid(forest) and forest.active:
        var maximum := float(PINEWOOD_MAX_HEALTH) if is_health else PINEWOOD_MAX_MANA
        var old := float(forest.get(key))
        var now := minf(maximum, old + (25.0 if is_health else 30.0))
        forest.set(key, int(now) if is_health else now)
        restored = now - old
    else:
        item_details.text = "Save this potion for when you need to recover during an adventure."
        return
    if restored <= 0.0:
        item_details.text = "Already at full %s." % key
        return
    charges -= 1
    if charges == 0:
        backpack.erase(item_id)
    else:
        item_data[item_id]["charges"] = charges
        item_data[item_id]["name"] = ("%s Potion x%d" % ["Health" if is_health else "Mana", charges])
    _refresh_inventory()
    item_details.text = "Restored %d %s. %d potion(s) remaining." % [int(ceilf(restored)), key, charges]

func _equip(item_id: String, kind: String) -> void:
    var old_id: String = equipment[kind]
    equipment[kind] = item_id
    backpack.erase(item_id)
    if old_id != "":
        backpack.append(old_id)
    if player.has_method("set_equipment"):
        player.set_equipment(equipment, item_data)
    _refresh_inventory()
    item_details.text = "EQUIPPED: %s\n%s" % [item_data[item_id]["name"], item_data[item_id]["description"]]

func _unequip(kind: String) -> void:
    var item_id: String = equipment[kind]
    if item_id == "" or backpack.size() >= BACKPACK_CAPACITY:
        return
    equipment[kind] = ""
    backpack.append(item_id)
    if player.has_method("set_equipment"):
        player.set_equipment(equipment, item_data)
    _refresh_inventory()
    item_details.text = "UNEQUIPPED: %s" % item_data[item_id]["name"]

func _on_notice_timeout() -> void:
    ui.hide()
    conversation_open = false

func _make_villagers() -> void:
    for person in people:
        var npc := VillageNPC.new()
        npc.name = str(person["name"])
        npc.quest_available = npc.name == &"Elden" and _elden_has_offer()
        npc.position = person["pos"]
        npc.z_index = player.z_index
        npc.artwork_height = player.character_art_height
        npc.player = player
        npc.route = PackedVector2Array(person["route"])
        npc.route.append(npc.position)
        if npc.name == &"Mara":
            innkeeper = npc
            npc.position = INNKEEPER_POSITION
            npc.route = PackedVector2Array()
            npc.z_index = player.z_index - 2
            npc.artwork_height *= 1.3
            npc.solid_patron = true
            npc.hide()
            npc.process_mode = Node.PROCESS_MODE_DISABLED
        npc.pause_time = person["wait"]
        npc.walk_speed = person["speed"]
        villagers.append(npc)
        get_parent().call_deferred("add_child", npc)

func _make_interior() -> void:
    interior = Node2D.new()
    interior.name = "InnInterior"
    interior.position = Vector2(4200, 0)
    interior.z_index = 0
    interior.set_script(load("res://scripts/inn_interior.gd"))
    interior.set("player", player)
    get_parent().add_child(interior)

func _process(_delta: float) -> void:
    if player == null:
        return
    map_delay -= _delta
    if map_delay <= 0.0 and not player.choosing_race:
        map_delay = 0.22
        _reveal_map_position()
    if inventory_only:
        return
    _update_pinewood_loading()
    if not opening_greeting_shown and not player.choosing_race and road_quest == RoadQuest.OFFERED:
        opening_greeting_shown = true
        _show_intro_objective()
    if is_instance_valid(speaker) and not conversation_open:
        speaker.talking = false
        speaker = null
    var in_forest: bool = is_instance_valid(forest) and forest.active
    if in_forest:
        forest.combat_paused = inventory_open or conversation_open
        forest.armor = player.defense_bonus
        var gate_position: Vector2 = forest.to_local(player.global_position)
        if not forest.combat_paused and gate_position.y < -846.0 and absf(gate_position.x) < 95.0:
            _enter_stonehaven_district()

    update_resource_bars(forest.health if in_forest else PINEWOOD_MAX_HEALTH, PINEWOOD_MAX_HEALTH,
        forest.mana if in_forest else PINEWOOD_MAX_MANA, PINEWOOD_MAX_MANA)
    _update_travel_button()

    if inventory_open:
        prompt.text = "Inventory open — press I to close"
    elif quest_offer.visible:
        prompt.text = quest_title.text
    elif conversation_open:
        prompt.text = "Press E or Esc to close dialogue"
    elif in_forest:
        prompt.text = _pinewood_prompt()
    elif inside_inn:
        if is_instance_valid(innkeeper):
            innkeeper.z_index = player.z_index - 2
        for patron in inn_patrons:
            patron.z_index = player.z_index + (1 if patron.position.y > player.position.y else -1)
        var nearby_patron := _nearest_inn_patron()
        if nearby_patron >= 0:
            prompt.text = "E — Talk to %s" % INN_PATRONS[nearby_patron]["name"]
        elif _near_innkeeper():
            prompt.text = "E — Talk to Mara (Innkeeper)"
        elif _near_inn_exit():
            prompt.text = "E — Return to Elderwood Village"
        else:
            prompt.text = ""
    else:
        var nearby := _nearest_person()
        if _near_pinewood_entrance():
            prompt.text = "Click the gate or press E — Pinewood Forest"
        elif player.position.distance_to(Vector2(-390, -190)) < 105.0:
            prompt.text = "E — Enter the Wayfarer Inn"
        elif nearby >= 0:
            prompt.text = "E — Talk to %s (%s)" % [people[nearby]["name"], people[nearby]["role"]]
        elif player.position.distance_to(Vector2(-390, -190)) < 155.0:
            prompt.text = "E — Enter the Wayfarer Inn"
        elif _elden_has_offer() and opening_greeting_shown:
            prompt.text = "Objective: Speak to Elder Elden"
        elif guild_referral_accepted and playthrough_progress.get_value("chapter", "guild_rank", "") == "":
            prompt.text = "Objective: Join the Adventurer’s Guild in Stonehaven"
        else:
            prompt.text = ""

func _route(anchor: Vector2, hit: Rect2, destination: String, action: Callable) -> Dictionary:
    return {"anchor": anchor, "hit": hit, "destination": destination, "action": action}

func _nearby_route() -> Dictionary:
    if player.choosing_race or inventory_open or conversation_open:
        return {}
    if is_instance_valid(forest) and forest.active:
        if forest.in_stonehaven():
            var district_sign: Vector2 = forest.to_global(forest.STONEHAVEN_DISTRICT_SIGN)
            return _route(forest.to_global(Vector2(0, -826)),
                Rect2(forest.to_global(Vector2(-280, -988)), Vector2(560, 364)).merge(
                    Rect2(district_sign - Vector2(55, 158), Vector2(110, 167))),
                "Enter Stonehaven", _enter_stonehaven_district)
        if _near_forest_exit():
            return _route(forest.to_global(forest.SOUTH_GATE),
                Rect2(forest.to_global(forest.SOUTH_GATE - Vector2(114, 178)), Vector2(228, 178)), "Elderwood Village", _leave_pinewood)
        if forest.to_local(player.global_position).distance_to(Vector2(0, -666)) < 178.0:
            return _route(forest.to_global(Vector2(0, -624)),
                Rect2(forest.to_global(Vector2(-280, -962)), Vector2(560, 338)),
                "Enter Stonehaven", _enter_stonehaven_district)
    elif inside_inn:
        if _near_inn_exit():
            return _route(Vector2(4200, 205), Rect2(4125, 156, 150, 75), "Elderwood Village", _leave_inn)
    elif _near_black_hand_test_sign():
        return _route(BLACK_HAND_TEST_SIGN,
            Rect2(BLACK_HAND_TEST_SIGN - Vector2(112, 32), Vector2(224, 42)),
            BLACK_HAND_TEST_TITLE, _enter_black_hand_test)
    elif _near_east_pinewood_test_sign():
        return _route(EAST_PINEWOOD_TEST_SIGN,
            Rect2(EAST_PINEWOOD_TEST_SIGN - Vector2(112, 32), Vector2(224, 42)),
            EAST_PINEWOOD_TEST_TITLE, _enter_east_pinewood_test)
    elif _near_pinewood_entrance():
        return _route(PINEWOOD_ENTRANCE, Rect2(PINEWOOD_ENTRANCE - Vector2(114, 178), Vector2(228, 178)), "Pinewood Forest", _enter_pinewood)
    elif player.position.distance_to(Vector2(-390, -190)) < 155.0:
        return _route(Vector2(-390, -145), Rect2(-443, -263, 111, 122), "Wayfarer Inn", _enter_inn)
    return {}

func _update_travel_button() -> void:
    offered_route = _nearby_route()
    travel_button.visible = not offered_route.is_empty()
    if not travel_button.visible:
        return
    var keyboard_hint := "   [E]"
    if offered_route.destination == "Wayfarer Inn" and _nearest_person() >= 0 \
            and player.position.distance_to(Vector2(-390, -190)) >= 105.0:
        keyboard_hint = ""
    travel_button.text = "➜  %s%s" % [offered_route.destination, keyboard_hint]
    travel_button.reset_size()
    var screen_position: Vector2 = player.get_canvas_transform() * offered_route.anchor
    travel_button.position = screen_position + Vector2(-travel_button.size.x * 0.5, 13)

func _activate_offered_route() -> void:
    var route := _nearby_route()
    if not route.is_empty():
        route.action.call()

func _enter_stonehaven_district() -> void:
    AreaTransition.run(get_tree(), _enter_stonehaven_district_now)

func _enter_stonehaven_district_now() -> void:
    if is_instance_valid(chapter):
        return
    var scene := load(FORSAKEN_CHAPTER) as PackedScene
    if scene == null:
        return
    chapter = scene.instantiate()
    _mount_chapter()

func _mount_chapter() -> void:
    var world := get_parent() as Node2D
    if is_instance_valid(forest):
        gate_resources = Vector2(forest.health, forest.mana)
        forest.queue_free()
        forest = null
    world.hide()
    world.process_mode = Node.PROCESS_MODE_DISABLED
    hide()
    chapter.linked_from_gate = true
    chapter.playthrough_progress = playthrough_progress
    chapter.rite_completed = road_quest == RoadQuest.COMPLETE
    chapter.guild_referral_accepted = guild_referral_accepted
    chapter.return_to_gate.connect(_restore_stonehaven_gate, CONNECT_DEFERRED)
    var chapter_inventory := chapter.get_node("Inventory")
    chapter_inventory.copy_items_from(self)
    chapter_inventory.map_host = self
    chapter_inventory.playthrough_progress = playthrough_progress
    if is_instance_valid(stonehaven_terrain_cache):
        stonehaven_terrain_cache.reparent(chapter.get_node("Props"), false)
        chapter.stonehaven_terrain = stonehaven_terrain_cache
        stonehaven_terrain_cache = null
    get_tree().root.add_child(chapter)
    chapter.health = clampi(int(gate_resources.x), 1, chapter._effective_max_health())
    chapter.mana = clampf(gate_resources.y, 0.0, 100.0)
    chapter.player.necromancer_appearance_enabled = player.necromancer_appearance_enabled
    chapter.player._choose_race(player.race)
    chapter.player.get_node("Camera2D").make_current()

func _restore_stonehaven_gate() -> void:
    AreaTransition.run(get_tree(), _restore_stonehaven_gate_now)

func _restore_stonehaven_gate_now() -> void:
    if not is_instance_valid(chapter):
        return
    gate_resources = Vector2(chapter.health, chapter.mana)
    _unmount_chapter()
    _prepare_pinewood(load(PINEWOOD_SCRIPT) as GDScript)
    forest.health = int(gate_resources.x)
    forest.mana = gate_resources.y
    forest.active = true
    forest.show()
    player.global_position = forest.to_global(forest.STONEHAVEN_DISTRICT_SIGN + Vector2(-55, 14))
    (player.get_node("Camera2D") as Camera2D).reset_smoothing()

func _unmount_chapter() -> void:
    chapter.state.write_progress(playthrough_progress)
    playthrough_progress.set_value("map", "chapter_resources", Vector2(chapter.health, chapter.mana))
    copy_items_from(chapter.inventory)
    player.necromancer_appearance_enabled = chapter.player.necromancer_appearance_enabled
    player._choose_race(chapter.player.race)
    if is_instance_valid(chapter.stonehaven_terrain):
        stonehaven_terrain_cache = chapter.stonehaven_terrain
        stonehaven_terrain_cache.hide()
        stonehaven_terrain_cache.collision_enabled = false
        stonehaven_terrain_cache.navigation_enabled = false
        stonehaven_terrain_cache.process_mode = Node.PROCESS_MODE_DISABLED
        stonehaven_terrain_cache.reparent(get_parent(), false)
    chapter.queue_free()
    chapter = null
    var world := get_parent() as Node2D
    world.process_mode = Node.PROCESS_MODE_INHERIT
    world.show()
    show()
    var camera := player.get_node("Camera2D") as Camera2D
    camera.make_current()
    camera.reset_smoothing()

func _unhandled_input(event: InputEvent) -> void:
    if inventory_only or not event is InputEventMouseButton or not event.pressed:
        return
    if event.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
        return
    if event.button_index == MOUSE_BUTTON_LEFT:
        var route := _nearby_route()
        var world_cursor: Vector2 = player.get_canvas_transform().affine_inverse() * event.position
        if not route.is_empty() and route.hit.has_point(world_cursor):
            route.action.call()
            get_viewport().set_input_as_handled()
            return
    if inside_inn and event.button_index == MOUSE_BUTTON_LEFT and not inventory_open and not conversation_open:
        var patron_cursor: Vector2 = player.get_canvas_transform().affine_inverse() * event.position
        for i in range(inn_patrons.size()):
            var patron := inn_patrons[i]
            if player.position.distance_to(patron.position) < 95.0 and Rect2(patron.position - Vector2(35, 85), Vector2(70, 105)).has_point(patron_cursor):
                _talk_to_patron(i)
                get_viewport().set_input_as_handled()
                return
    if inside_inn and event.button_index == MOUSE_BUTTON_LEFT and _near_innkeeper() and not inventory_open and not conversation_open:
        var cursor_inn: Vector2 = player.get_canvas_transform().affine_inverse() * event.position
        if Rect2(INNKEEPER_POSITION - Vector2(40, 80), Vector2(80, 100)).has_point(cursor_inn) or Rect2(INNKEEPER_SERVICE - Vector2(80, 90), Vector2(160, 100)).has_point(cursor_inn):
            _talk_to_innkeeper()
            get_viewport().set_input_as_handled()
            return
    if not is_instance_valid(forest) or not forest.active or inventory_open or conversation_open:
        return
    var cursor: Vector2 = forest.get_global_transform_with_canvas().affine_inverse() * event.position
    var melee: bool = event.button_index == MOUSE_BUTTON_LEFT
    _pinewood_combat_input(melee, forest.cursor_aim(cursor, melee), cursor)
    get_viewport().set_input_as_handled()

func _pinewood_combat_input(melee: bool, aim: Vector2, cursor := Vector2.INF) -> void:
    if melee:
        forest.attack(2 + player.attack_bonus, aim, cursor == Vector2.INF)
    elif not forest.cast_fireball(aim, cursor) and not forest.in_stonehaven() and forest.mana < forest.FIREBALL_COST:
        _show_message("Not enough mana. Give it a moment to recover.", 3.0)

func _make_travel_map() -> void:
    travel_map = TravelMap.new()
    travel_map.travel_requested.connect(_request_fast_travel)
    add_child(travel_map)
    var button := Button.new()
    button.text = "Map [M]"
    button.focus_mode = Control.FOCUS_NONE
    button.pressed.connect(_open_travel_map)
    InventoryFinish.style_dialog_action(button)
    add_child(button)
    button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
    button.offset_left = -114
    button.offset_top = -56
    button.offset_right = -18
    button.offset_bottom = -18

func _map_region() -> String:
    if inventory_only:
        return get_parent().region
    if inside_inn:
        return "inn"
    if is_instance_valid(forest) and forest.active:
        return "pinewood"
    return "village"

func _map_position() -> Vector2:
    if _map_region() == "pinewood":
        return forest.to_local(player.global_position)
    return player.position

func _reveal_map_position() -> void:
    var region := _map_region()
    if MapData.REGIONS.has(region):
        MapData.reveal(playthrough_progress, region, _map_position())

func _open_travel_map() -> bool:
    if player.choosing_race or quest_offer.visible or inventory_open or get_tree().paused:
        return false
    if inventory_only:
        var active_chapter := get_parent()
        if active_chapter.guild_dialog.visible or active_chapter.mentor_dialog.visible \
                or active_chapter.grimoire_dialog.visible or active_chapter.journal_panel.visible:
            return false
    _reveal_map_position()
    travel_map.open(playthrough_progress, _map_region(), _map_position(), _fast_travel_block())
    return true

func _fast_travel_block() -> String:
    if inventory_only and not is_instance_valid(map_host):
        return "Fast travel is available from the main game."
    if not MapData.REGIONS.has(_map_region()):
        return "Step outside to fast travel."
    if inventory_only:
        var enemy: Node2D = get_parent().enemy
        if is_instance_valid(enemy) and enemy.position.distance_to(player.position) < 270.0:
            return "Move away from nearby enemies to fast travel."
    elif _map_region() == "pinewood":
        for wolf in forest.wolves:
            if wolf.position.distance_to(_map_position()) < 270.0:
                return "Move away from nearby enemies to fast travel."
    return ""

func _request_fast_travel(id: String) -> void:
    if not travel_map.visible or not MapData.LANDMARKS.has(id) \
            or not MapData.discovered(playthrough_progress).has(id) or not _fast_travel_block().is_empty():
        return
    var host := map_host if inventory_only else self
    AreaTransition.run(get_tree(), _finish_fast_travel.bind(host, id))

func _finish_fast_travel(host: CanvasLayer, id: String) -> void:
    travel_map.close()
    host._fast_travel_to(id)

func _fast_travel_to(id: String) -> void:
    var entry: Array = MapData.LANDMARKS[id]
    var target: String = entry[0]
    var landing: Vector2 = entry[3]
    if target in ["village", "pinewood"]:
        if is_instance_valid(chapter):
            if target == "village":
                _unmount_chapter()
            else:
                _restore_stonehaven_gate_now()
        if target == "village":
            if is_instance_valid(forest) and forest.active:
                _leave_pinewood_now()
            player.position = landing
        else:
            if not is_instance_valid(forest) or not forest.active:
                _enter_pinewood_now()
            player.global_position = forest.to_global(landing)
        player.velocity = Vector2.ZERO
        player.get_node("Camera2D").reset_smoothing()
        _reveal_map_position()
    elif is_instance_valid(chapter):
        chapter.resume_position = landing
        chapter._load_region(target)
        chapter.player.velocity = Vector2.ZERO
        chapter.inventory._reveal_map_position()
    else:
        var scene := load(FORSAKEN_CHAPTER) as PackedScene
        chapter = scene.instantiate()
        chapter.resume_region = target
        chapter.resume_position = landing
        _mount_chapter()
        var resources: Vector2 = playthrough_progress.get_value("map", "chapter_resources", Vector2(chapter.health, chapter.mana))
        chapter.health = int(resources.x)
        chapter.mana = resources.y
        chapter.inventory._reveal_map_position()

func _close_inventory() -> void:
    if not inventory_open:
        return
    inventory_open = false
    inventory_panel.hide()
    get_tree().paused = false

func _unhandled_key_input(event: InputEvent) -> void:
    if not event is InputEventKey or not event.pressed or event.echo:
        return
    if quest_offer.visible:
        if event.keycode == KEY_ESCAPE or (dialogue_continue_only and event.keycode == KEY_E):
            _close_quest_offer()
        get_viewport().set_input_as_handled()
        return
    if event.keycode == KEY_M and _open_travel_map():
        get_viewport().set_input_as_handled()
    elif event.keycode == KEY_I:
        if player.choosing_race:
            return
        inventory_open = true
        conversation_open = false
        _refresh_inventory()
        notice_timer.stop()
        ui.hide()
        inventory_tab.set_pressed_no_signal(true)
        _show_character_page(false)
        inventory_panel.show()
        get_tree().paused = true
        get_viewport().set_input_as_handled()
    elif event.keycode == KEY_ESCAPE and conversation_open:
        conversation_open = false
        ui.hide()
        notice_timer.stop()
        get_viewport().set_input_as_handled()
    elif inventory_only:
        return
    elif event.keycode == KEY_K and is_instance_valid(forest) and forest.active:
        if not inventory_open and not conversation_open and not player.choosing_race:
            var phase: String = forest.cycle_lighting()
            if not phase.is_empty():
                _show_message("%s lighting preview (K to cycle)." % phase, 2.5)
        get_viewport().set_input_as_handled()
    elif event.keycode in [KEY_SPACE, KEY_F] and is_instance_valid(forest) and forest.active:
        if not inventory_open and not conversation_open:
            _pinewood_combat_input(event.keycode == KEY_SPACE, player.facing)
        get_viewport().set_input_as_handled()
    elif event.keycode == KEY_E:
        if inventory_open:
            _close_inventory()
        elif conversation_open:
            conversation_open = false
            ui.hide()
        elif is_instance_valid(forest) and forest.active:
            _activate_offered_route()
        elif inside_inn:
            if _near_inn_exit():
                _leave_inn()
            elif _nearest_inn_patron() >= 0:
                _talk_to_patron(_nearest_inn_patron())
            elif _near_innkeeper():
                _talk_to_innkeeper()
        else:
            var nearest := _nearest_person()
            if _near_black_hand_test_sign():
                _enter_black_hand_test()
            elif _near_east_pinewood_test_sign():
                _enter_east_pinewood_test()
            elif _near_pinewood_entrance() and not player.choosing_race:
                _enter_pinewood()
            elif player.position.distance_to(Vector2(-390, -190)) < 105.0:
                _enter_inn()
            elif nearest >= 0:
                speaker = villagers[nearest]
                speaker.talking = true
                conversation_open = true
                var words: String = people[nearest]["words"]
                if speaker.name == &"Elden" and road_quest == RoadQuest.COMPLETE and not guild_referral_accepted:
                    _show_guild_referral()
                    get_viewport().set_input_as_handled()
                    return
                var road_dialogue := speaker.name == &"Elden" and road_quest != RoadQuest.COMPLETE
                if road_dialogue and (road_quest == RoadQuest.OFFERED or _road_ready_to_turn_in()):
                    _show_quest_offer(_road_ready_to_turn_in())
                    get_viewport().set_input_as_handled()
                    return
                if road_dialogue:
                    words = _pip_road_dialogue()
                show_person_dialogue("%s · %s" % [people[nearest]["name"], people[nearest]["role"]], words, speaker)
            elif player.position.distance_to(Vector2(-390, -190)) < 155.0:
                _enter_inn()
        get_viewport().set_input_as_handled()

func _road_ready_to_turn_in() -> bool:
    return road_quest == RoadQuest.ACTIVE and defeated_wolves.size() >= RITE_WOLF_COUNT

func _elden_has_offer() -> bool:
    return road_quest == RoadQuest.OFFERED or (road_quest == RoadQuest.COMPLETE and not guild_referral_accepted)

func _update_pip_marker() -> void:
    for npc in villagers:
        if npc.name == &"Elden":
            npc.quest_available = _elden_has_offer()
            npc.quest_ready = _road_ready_to_turn_in()
            return

func _pip_road_dialogue() -> String:
    var remaining := maxi(0, RITE_WOLF_COUNT - defeated_wolves.size())
    return "%d %s still threatening our sheep in Pinewood Forest. Return when the village is safe." % [
        remaining, "wolf is" if remaining == 1 else "wolves are"
    ]

func _near_black_hand_test_sign() -> bool:
    return OS.has_feature("editor") and not player.choosing_race and not quest_offer.visible \
        and player.global_position.distance_to(BLACK_HAND_TEST_SIGN) < 85.0

func _enter_black_hand_test() -> void:
    if OS.has_feature("editor"):
        AreaTransition.run(get_tree(), _enter_black_hand_test_now)

func _enter_black_hand_test_now() -> void:
    if not OS.has_feature("editor") or is_instance_valid(chapter):
        return
    var scene := load(FORSAKEN_CHAPTER) as PackedScene
    if scene == null:
        return
    chapter = scene.instantiate()
    chapter.resume_region = "hideout"
    chapter.resume_position = Vector2(0, 145)
    _mount_chapter()

func _near_east_pinewood_test_sign() -> bool:
    return OS.has_feature("editor") and not player.choosing_race and not quest_offer.visible \
        and player.global_position.distance_to(EAST_PINEWOOD_TEST_SIGN) < 85.0

func _enter_east_pinewood_test() -> void:
    AreaTransition.run(get_tree(), _fast_travel_to.bind("east_trail"))

func _near_pinewood_entrance() -> bool:
    return player.position.distance_to(PINEWOOD_ENTRANCE) < PINEWOOD_ENTRY_DISTANCE

func _near_forest_exit() -> bool:
    return forest.to_local(player.global_position).distance_to(forest.SOUTH_EXIT) < 135.0

func _update_pinewood_loading() -> void:
    if is_instance_valid(forest) and forest.active:
        return
    var distance := player.position.distance_to(PINEWOOD_ENTRANCE)
    if is_instance_valid(forest) and distance > PINEWOOD_RELEASE_DISTANCE:
        forest.queue_free()
        forest = null
    if distance < PINEWOOD_APPROACH_DISTANCE and not inside_inn and not player.choosing_race \
            and not is_instance_valid(forest) and pinewood_script == null and not pinewood_requested:
        pinewood_requested = ResourceLoader.load_threaded_request(PINEWOOD_SCRIPT, "GDScript") == OK
    if not pinewood_requested:
        return
    var status := ResourceLoader.load_threaded_get_status(PINEWOOD_SCRIPT)
    if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
        return
    pinewood_requested = false
    if status == ResourceLoader.THREAD_LOAD_LOADED:
        pinewood_script = ResourceLoader.load_threaded_get(PINEWOOD_SCRIPT) as GDScript

func _prepare_pinewood(script: GDScript) -> void:
    forest = script.new()
    forest.name = "PinewoodForest"
    forest.position = Vector2(7800, 0)
    forest.player = player
    forest.defeated_wolves.assign(defeated_wolves)
    forest.hide()
    forest.player_fell.connect(_on_pinewood_fall)
    forest.wolf_defeated.connect(_on_wolf_defeated)
    get_parent().add_child(forest)

func _enter_pinewood() -> void:
    AreaTransition.run(get_tree(), _enter_pinewood_now)

func _enter_pinewood_now() -> void:
    if not is_instance_valid(forest):
        if pinewood_requested:
            pinewood_script = ResourceLoader.load_threaded_get(PINEWOOD_SCRIPT) as GDScript
            pinewood_requested = false
        if pinewood_script == null:
            pinewood_script = load(PINEWOOD_SCRIPT) as GDScript
        if pinewood_script == null:
            _show_message("Pinewood Forest could not be loaded.", 3.0)
            return
        _prepare_pinewood(pinewood_script)
    forest.show()
    forest.active = true
    forest.recover_at_trailhead()
    _show_message("Pinewood Forest. Follow the road north to Stonehaven. Left click to swing. Right click to cast Fireball.", 5.0)

func _leave_pinewood() -> void:
    AreaTransition.run(get_tree(), _leave_pinewood_now)

func _leave_pinewood_now() -> void:
    forest.active = false
    forest.clear_fireballs()
    forest.hide()
    player.position = PINEWOOD_ENTRANCE + Vector2(0, 49)
    player.get_node("Camera2D").reset_smoothing()
    _show_message("You return to Elderwood Village.", 3.0)

func _on_pinewood_fall() -> void:
    _show_message("You recover at the trailhead. Defeated wolves stay down.", 5.0)

func _on_wolf_defeated(variant: int) -> void:
    if not defeated_wolves.has(variant):
        defeated_wolves.append(variant)
    _update_pip_marker()
    if _road_ready_to_turn_in():
        _show_message("Rite of Manhood — return to Elder Elden for your reward.", 5.0)
    else:
        _show_message("Briar wolf defeated.", 3.0)

func _pinewood_prompt() -> String:
    if forest.in_stonehaven():
        return "E — Enter Stonehaven"
    if _near_forest_exit():
        return "E — Elderwood Village"
    if forest.to_local(player.global_position).distance_to(Vector2(0, -666)) < 178.0:
        return "E — Enter Stonehaven"
    if road_quest == RoadQuest.ACTIVE:
        if forest.wolves.is_empty():
            return "Return to Elder Elden"
        return "Rite of Manhood (%d/4)" % (RITE_WOLF_COUNT - forest.wolves.size())
    return ""

func _nearest_person() -> int:
    if inside_inn:
        return -1
    var best := -1
    var distance := INTERACT_DISTANCE
    for i in range(villagers.size()):
        var d := player.position.distance_to(villagers[i].position)
        if d < distance:
            distance = d
            best = i
    return best

func _spawn_inn_patrons() -> void:
    for data: Dictionary in INN_PATRONS:
        var npc := VillageNPC.new()
        npc.name = str(data["name"])
        npc.position = data["position"]
        npc.artwork_height = player.character_art_height * 1.3
        npc.player = player
        npc.route = PackedVector2Array()
        npc.solid_patron = true
        npc.z_index = player.z_index - 1
        get_parent().add_child(npc)
        inn_patrons.append(npc)

func _nearest_inn_patron() -> int:
    var best := -1
    var distance := 95.0
    for i in range(inn_patrons.size()):
        var d := player.position.distance_to(inn_patrons[i].position)
        if d < distance:
            best = i
            distance = d
    return best

func _talk_to_patron(index: int) -> void:
    var data: Dictionary = INN_PATRONS[index]
    speaker = inn_patrons[index]
    speaker.talking = true
    show_person_dialogue("%s · %s" % [data["name"], data["role"]], str(data["words"]), speaker, VillageNPC.ART.get(speaker.name))

func _near_innkeeper() -> bool:
    return inside_inn and is_instance_valid(innkeeper) and (player.position.distance_to(INNKEEPER_SERVICE) < 100.0 or player.position.distance_to(INNKEEPER_POSITION) < 100.0)

func _near_inn_exit() -> bool:
    return inside_inn and player.position.distance_to(INN_EXIT) < 90.0

func _talk_to_innkeeper() -> void:
    if not _near_innkeeper():
        return
    speaker = innkeeper
    speaker.talking = true
    show_person_dialogue("Mara · Innkeeper", "Make yourself at home. The fire is warm and the road can wait.", speaker, VillageNPC.ART[&"Mara"])

func _enter_inn() -> void:
    AreaTransition.run(get_tree(), _enter_inn_now)

func _enter_inn_now() -> void:
    _make_interior()
    inside_inn = true
    return_position = player.position
    player.position = Vector2(4200, 105)
    player.set_interior_visual_scale(1.3)
    if is_instance_valid(innkeeper):
        innkeeper.show()
        innkeeper.process_mode = Node.PROCESS_MODE_INHERIT
    _spawn_inn_patrons()
    _show_message("The Wayfarer Inn — a warm refuge on the frontier. Walk south to the doorway and press E to leave.", 5.0)

func _leave_inn() -> void:
    AreaTransition.run(get_tree(), _leave_inn_now)

func _leave_inn_now() -> void:
    inside_inn = false
    player.set_interior_visual_scale(1.0)
    if is_instance_valid(innkeeper):
        innkeeper.hide()
        innkeeper.process_mode = Node.PROCESS_MODE_DISABLED
    for patron in inn_patrons:
        patron.queue_free()
    inn_patrons.clear()
    interior.queue_free()
    interior = null
    player.position = Vector2(-390, -140)
    _show_message("You step back into Elderwood Village.", 3.0)

func _show_inventory() -> void:
    _show_message("INVENTORY   •   %d gold\n\nEquipment: Traveler's Cloak\n%s\n\n[I] Close" % [gold, "\n".join(items)], 0.0)

func _show_message(value: String, _seconds: float) -> void:
    if inventory_open:
        return
    message.text = value
    ui.show()
    notice_timer.start(5.0)
