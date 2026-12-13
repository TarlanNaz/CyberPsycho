extends CanvasLayer

const UI = preload("res://scenes/interface_style.gd")
const MENU = preload("res://scenes/menu_style.gd")
const MENU_PHOTO = preload("res://scenes/menu_photo.gd")
const PARKING_PHOTO = preload("res://assets/menu/arena.png")
const PARKING_DIALOGUE = preload("res://scenes/parking_dialogue.gd")
const TRAINING = preload("res://scenes/enemy_training.gd")
const TOUCH = preload("res://scenes/touch_controls.gd")
const IMPLANT_BUTTON_SIZE = 72.0
const IMPLANT_BUTTON_GAP = 12.0
const TIME_STOP_STEP = 7
const TIME_STOP_ACTIVE_STEP = 8
const SPARRING_STEP = 9
const IMPLANTS = preload("res://scenes/implant_profiles.gd")
const PARKING_NOTE = "Лера: «Я полезла помочь бойцу после гонга. Артём снова включил его раму с пульта. Меня задело. Я скопировала журнал, а теперь меня заперли. Жду тебя в четвёртой»."
const HOUSE_NOTE = "Лера: «Я в квартире № 4, на втором. Ключ у охранника здесь, со мной. В моей мастерской этажом выше есть рама. Ею ты выбьешь дверь»."

const YARD_NOTE = "Лера: «Я пройду за ограждением слева. Разберись с охраной и встретимся у ворот. Журнал со мной»."
onready var player = get_parent()
var yard = null
var house = null
var boss = null
var training = null
var training_range = null
var opponent = null
var opponent_label
var player_label
var finished = false
var mode = "menu"
var level_number = 1
var overlay
var content
var time_stop_filter = ColorRect.new()
var implant_status
var implant_button
var firearm_status
var pause_button
var interaction_button
var house_objective
var range_panel
var range_damage
var range_total
var range_popup
var range_popup_left = 0.0
var range_loadout_panel
var range_suit_and_gloves
var range_firearm
var range_chip
var range_detail
var lesson_panel
var lesson_title
var lesson_quote
var lesson_hint
var step = -1
var turn_origin = 0.0
var mobile = false
var last_device_mobile = false
var movement_step = 0
var movement_progress = 0.0
var previous_position = Vector3.ZERO
const MOVE_DIRECTIONS = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]

func _ready():
    pause_mode = Node.PAUSE_MODE_PROCESS
    mobile = OS.has_touchscreen_ui_hint() or OS.has_feature("mobile") or OS.get_name().to_lower() == "sailfish"
    last_device_mobile = mobile
    build_interface()
    $TouchControls.pause_mode = Node.PAUSE_MODE_STOP
    call_deferred("bind_fighters")

func build_interface():
    time_stop_filter.mouse_filter = Control.MOUSE_FILTER_IGNORE
    time_stop_filter.material = ShaderMaterial.new()
    time_stop_filter.material.shader = preload("res://scenes/time_stop.shader")
    add_child(time_stop_filter)
    move_child(time_stop_filter, 0)
    time_stop_filter.set_anchors_and_margins_preset(Control.PRESET_WIDE)
    time_stop_filter.hide()
    opponent_label = UI.label($BossVitals, "ПРОТИВНИК / ЭКЗОКОСТЮМ", 15)
    player_label = UI.label($PlayerVitals, "ПИЛОТ / БЕЗ КОСТЮМА", 15)
    player_label.set_anchors_and_margins_preset(Control.PRESET_TOP_RIGHT)
    pause_button = UI.button(self, "", self, "pause_battle")
    pause_button.set_script(preload("res://scenes/pause_icon.gd"))
    pause_button.hint_tooltip = "Пауза"
    pause_button.set_anchors_and_margins_preset(Control.PRESET_CENTER_TOP)
    pause_button.rect_min_size = Vector2(76, 60)
    pause_button.margin_left = -38
    pause_button.margin_right = 38
    pause_button.margin_top = 20
    pause_button.margin_bottom = 80
    implant_button = UI.button(self, "", self, "request_time_stop")
    implant_button.set_script(preload("res://scenes/time_stop_icon.gd"))
    implant_button.hint_tooltip = "Остановка времени (Q)"
    implant_button.focus_mode = Control.FOCUS_NONE
    implant_button.set_anchors_and_margins_preset(Control.PRESET_BOTTOM_RIGHT)
    implant_button.margin_right = -TOUCH.INSET - 2.0 * TOUCH.RADIUS - IMPLANT_BUTTON_GAP
    implant_button.margin_left = implant_button.margin_right - IMPLANT_BUTTON_SIZE
    implant_button.margin_top = -TOUCH.INSET - TOUCH.RADIUS - IMPLANT_BUTTON_SIZE * 0.5
    implant_button.margin_bottom = implant_button.margin_top + IMPLANT_BUTTON_SIZE
    firearm_status = UI.label($PlayerVitals, "", 16, UI.GOLD)
    firearm_status.set_anchors_and_margins_preset(Control.PRESET_TOP_RIGHT)
    firearm_status.margin_left = -164
    firearm_status.margin_right = 0
    firearm_status.margin_top = 57
    firearm_status.align = Label.ALIGN_RIGHT
    firearm_status.hide()
    implant_status = UI.label(self, "", 16, UI.GOLD)
    implant_status.align = Label.ALIGN_CENTER
    implant_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
    implant_status.set_anchors_and_margins_preset(Control.PRESET_CENTER_TOP)
    implant_status.margin_left = -228
    implant_status.margin_right = 228
    implant_status.margin_top = 87
    implant_status.hide()
    interaction_button = UI.button(self, "", self, "request_interaction", true)
    interaction_button.focus_mode = Control.FOCUS_NONE
    # Кнопка не перемещается под пальцем при смене способа ввода.
    interaction_button.set_anchors_and_margins_preset(Control.PRESET_BOTTOM_RIGHT)
    interaction_button.margin_right = -TOUCH.INSET
    interaction_button.margin_left = -TOUCH.INSET - 268
    interaction_button.margin_bottom = -TOUCH.INSET - 2 * TOUCH.RADIUS - 14
    interaction_button.margin_top = interaction_button.margin_bottom - 62
    interaction_button.hide()
    house_objective = UI.label(self, "", 18)
    house_objective.rect_position = Vector2(34, 20)
    house_objective.rect_size.x = 334
    var note = UI.box(Color(0.04, 0.09, 0.12, 0.88), MENU.TEAL)
    note.content_margin_left = 12
    note.content_margin_right = 12
    note.content_margin_top = 7
    note.content_margin_bottom = 7
    note.set_border_width_all(0)
    note.border_width_left = 4
    house_objective.add_stylebox_override("normal", note)
    for caption in [opponent_label, player_label, implant_status, firearm_status]:
        caption.get_font("font").outline_size = 2
        caption.get_font("font").outline_color = Color("101920")
    house_objective.autowrap = true
    house_objective.mouse_filter = Control.MOUSE_FILTER_IGNORE
    house_objective.hide()
    lesson_panel = PanelContainer.new()
    lesson_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(lesson_panel)
    lesson_panel.set_anchors_and_margins_preset(Control.PRESET_TOP_LEFT)
    lesson_panel.margin_left = 24
    lesson_panel.margin_right = 384
    lesson_panel.margin_top = 82
    lesson_panel.add_stylebox_override("panel", UI.box(Color("101d27"), Color("736044")))
    var column = VBoxContainer.new()
    column.mouse_filter = Control.MOUSE_FILTER_IGNORE
    column.add_constant_override("separation", 6)
    lesson_panel.add_child(column)
    var speakers = HBoxContainer.new()
    speakers.mouse_filter = Control.MOUSE_FILTER_IGNORE
    column.add_child(speakers)
    lesson_title = UI.label(speakers, "", 13, UI.GOLD)
    lesson_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    UI.label(speakers, "ПИЛОТ", 13, UI.MUTED)
    lesson_quote = UI.label(column, "", 19)
    lesson_quote.autowrap = true
    lesson_quote.rect_min_size.y = 58
    lesson_hint = UI.label(column, "", 14, UI.MUTED)
    lesson_hint.autowrap = true
    lesson_hint.rect_min_size.y = 38
    overlay = ColorRect.new()
    overlay.color = Color(0.025, 0.045, 0.065, 0.88)
    overlay.set_anchors_and_margins_preset(Control.PRESET_WIDE)
    add_child(overlay)
    var margin = MarginContainer.new()
    margin.set_anchors_and_margins_preset(Control.PRESET_WIDE)
    margin.add_constant_override("margin_left", 54)
    margin.add_constant_override("margin_right", 54)
    margin.add_constant_override("margin_top", 28)
    margin.add_constant_override("margin_bottom", 28)
    overlay.add_child(margin)
    var center = CenterContainer.new()
    margin.add_child(center)
    content = VBoxContainer.new()
    content.rect_min_size.x = 680
    content.add_constant_override("separation", 12)
    center.add_child(content)
    lesson_panel.hide()

func bind_fighters():
    player.connect("health_changed", self, "update_player_health")
    player.connect("defeated", self, "finish_battle", [false])
    player.connect("attack_started", self, "on_player_attack")
    player.connect("hit_received", self, "on_player_hit")
    player.connect("dashed", self, "on_player_dash")
    player.connect("firearm_ammo_changed", self, "update_firearm_status")
    update_player_health(player.health, player.max_health)
    if player.get_parent().is_in_group("training_range"):
        training_range = player.get_parent()
        build_range_display()
        start_battle()
        return
    var training_rooms = get_tree().get_nodes_in_group("enemy_training")
    if not training_rooms.empty():
        training = training_rooms[0]
        player.apply_implant_profile(IMPLANTS.OPTIONS[IMPLANTS.current(get_tree())])
        bind_opponent(training.opponent)
        opponent_label.text = "СПАРРИНГ-ПАРТНЁР" if training.is_guided() else training.opponent_name().to_upper()
        if training.is_guided():
            start_tutorial()
        else:
            start_battle()
        return
    if player.get_parent().is_in_group("service_yard"):
        yard = player.get_parent()
        opponent_label.text = "ОХРАННИК / ТЯЖЁЛАЯ РАМА"
        house_objective.rect_position.y = 80
    var bosses = get_tree().get_nodes_in_group("bosses")
    if not bosses.empty():
        boss = bosses[0]
        player.view_pivot.opponent = boss
        bind_opponent(boss)
    else:
        $BossVitals.hide()
    if yard:
        show_briefing()
        return
    var houses = get_tree().get_nodes_in_group("tenement")
    if not houses.empty():
        house = houses[0]
        show_briefing()
        return
    if get_tree().has_meta("parking_start"):
        get_tree().remove_meta("parking_start")
        show_briefing()
    else:
        show_menu()

func bind_opponent(fighter):
    opponent = fighter
    opponent.connect("health_changed", self, "update_opponent_health")
    if not yard:
        opponent.connect("defeated", self, "finish_battle", [true])
    update_opponent_health(opponent.health, opponent.max_health)

func clear_content(kicker, title, subtitle, menu_screen = false):
    for child in content.get_children():
        content.remove_child(child)
        child.queue_free()
    overlay.color = Color("0b1216") if menu_screen else Color(0.025, 0.045, 0.065, 0.88)
    content.rect_min_size.x = 820 if menu_screen else 680
    if kicker != "":
        UI.label(content, kicker, 14, MENU.TEAL if menu_screen else UI.GOLD)
    if title != "":
        UI.label(content, title, 40, MENU.PAPER if menu_screen else Color("edf2f4"))
    if subtitle != "":
        UI.label(content, subtitle, 17, UI.MUTED).autowrap = true
    if title != "" and not menu_screen:
        content.add_child(HSeparator.new())
    overlay.show()
    implant_button.hide()
    pause_button.hide()
    interaction_button.hide()
    house_objective.hide()
    lesson_panel.hide()
    $TouchControls.hide()
    $PlayerVitals.hide()
    $BossVitals.hide()
    if range_panel:
        range_panel.hide()
        range_popup.hide()
        range_loadout_panel.hide()
        range_detail.hide()

func show_menu(focused = "Начать"):
    mode = "menu"
    freeze_world()
    clear_content("", "", "", true)

    var row = HBoxContainer.new()
    row.add_constant_override("separation", 36)
    MENU.frame(content).add_child(row)
    var title = VBoxContainer.new()
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    title.rect_min_size.y = 308
    title.alignment = BoxContainer.ALIGN_CENTER
    title.add_constant_override("separation", 4)
    row.add_child(title)
    UI.label(title, "ГЛАВНОЕ МЕНЮ", 15, MENU.TEAL)
    UI.label(title, "CyberPsycho", 62, MENU.PAPER)

    var column = VBoxContainer.new()
    column.rect_min_size.x = 286
    column.alignment = BoxContainer.ALIGN_CENTER
    column.add_constant_override("separation", 8)
    row.add_child(column)
    MENU.button(column, "Начать", self, "show_levels", true)
    MENU.button(column, "Управление", self, "show_help")
    MENU.button(column, "Кастомизация", self, "show_customization")
    if get_tree().current_scene.has_method("flip_display"):
        MENU.button(column, "Повернуть экран на 180°", self, "flip_display")
    MENU.exit_button(column, self, "quit_game")
    for button in column.get_children():
        if button.text == focused:
            button.grab_focus()
            break

func menu_column():
    var column = VBoxContainer.new()
    column.add_constant_override("separation", 8)
    MENU.frame(content).add_child(column)
    return column

func show_customization(preview = -1):
    mode = "customization"
    var installed = IMPLANTS.current(get_tree())
    var selected = installed if preview < 0 else preview
    clear_content("", "Кастомизация", "Остановка времени · профиль для тренировки", true)
    var column = menu_column()
    UI.label(column, "Установлен: %s" % IMPLANTS.OPTIONS[installed].name, 16, MENU.TEAL)
    for index in range(IMPLANTS.OPTIONS.size()):
        var profile = IMPLANTS.OPTIONS[index]
        var caption = "%s   ·   %d с действия / %d с восстановления" % [profile.name, profile.duration, profile.recovery]
        var button = MENU.button(column, caption, self, "show_customization", index == selected, [index])
        if index == selected:
            button.grab_focus()
    var confirm = MENU.button(column, "Подтвердить", self, "confirm_implant", false, [selected])
    confirm.disabled = selected == installed
    MENU.button(column, "Назад", self, "show_menu", false, ["Кастомизация"])

func confirm_implant(index):
    get_tree().set_meta(IMPLANTS.SELECTION, index)
    show_menu("Кастомизация")

func show_levels(selected = 1):
    mode = "levels"
    clear_content("", "Уровни", "", true)
    var column = menu_column()
    var parking = MENU.button(column, "1  /  Парковка", self, "show_level", false, [1])
    var tenement = MENU.button(column, "2  /  Жилой дом", self, "show_level", false, [2])
    var service_yard = MENU.button(column, "3  /  Служебный двор", self, "show_level", false, [3])
    var practice = MENU.button(column, "Тренировка", self, "show_training")
    MENU.button(column, "Назад", self, "show_menu")
    var options = [practice, parking, tenement, service_yard]
    options[selected].grab_focus()

func show_training():
    mode = "training_select"
    clear_content("", "Тренировка", "Испытай сборку на полигоне, пройди обучение или выбери соперника.", true)
    var column = menu_column()
    MENU.button(column, "Тренировочный полигон", self, "open_training_range", true).grab_focus()
    MENU.button(column, "Обучение", self, "open_training", false, [TRAINING.GUIDED_LESSON])
    for index in range(TRAINING.OPPONENTS.size()):
        MENU.button(column, TRAINING.OPPONENTS[index].name, self, "open_training", false, [index])
    MENU.button(column, "Назад", self, "show_levels", false, [0])

func open_training_range():
    reset_input()
    get_tree().paused = false
    change_level("res://scenes/training_range.tscn")

func open_training(index):
    reset_input()
    get_tree().set_meta(TRAINING.SELECTION, index)
    get_tree().paused = false
    change_level("res://scenes/enemy_training.tscn")

func show_level(number):
    mode = "level"
    level_number = number
    var parking = number == 1
    var title = ["Бой на парковке", "Жилой дом", "Служебный двор"][number - 1]
    clear_content("УРОВЕНЬ %02d" % number, title, "", true)
    var row = HBoxContainer.new()
    row.add_constant_override("separation", 28)
    MENU.frame(content).add_child(row)
    var photo = MENU_PHOTO.new()
    photo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(photo)
    var texture = PARKING_PHOTO if parking else preload("res://assets/menu/tenement.png")
    if number == 3:
        texture = preload("res://assets/menu/yard.png")
    photo.mount(texture, "АРЕНА   /   01" if parking else "МЕСТО МИССИИ", 262)

    var column = VBoxContainer.new()
    column.rect_min_size.x = 300
    column.alignment = BoxContainer.ALIGN_CENTER
    column.add_constant_override("separation", 8)
    row.add_child(column)
    var description = UI.label(column, "Сестра зовёт на помощь. У подъезда Артём в тяжёлой раме преграждает тебе дорогу." if parking else "Артём остался на парковке. Леру держат в квартире № 4. В её мастерской есть рама, способная выбить дверь.", 20, MENU.PAPER)
    description.autowrap = true
    if number == 3:
        description.text = "Лера выбралась из квартиры с журналом. Охранник в тяжёлой раме перекрыл служебный двор. Помоги ей добраться до ворот."
    if parking:
        MENU.button(column, "Начать с обучения", self, "open_training", true, [TRAINING.GUIDED_LESSON]).grab_focus()
        MENU.button(column, "Сразу в бой", self, "show_briefing")
    else:
        MENU.button(column, "Начать уровень", self, "open_yard" if number == 3 else "open_house", true).grab_focus()
    MENU.button(column, "Назад", self, "show_levels", false, [number])

func mission_tasks():
    if yard:
        return [yard.mission_objective()]
    if house:
        return [house.mission_objective()]
    return ["Найди Артёма между рядами машин.", "Победи его, чтобы пройти к Лере."]

func show_mission_note():
    UI.label(content, "СООБЩЕНИЕ ЛЕРЫ", 14, UI.GOLD)
    UI.label(content, YARD_NOTE if yard else (HOUSE_NOTE if house else PARKING_NOTE), 17).autowrap = true

func show_briefing():
    mode = "briefing"
    freeze_world()
    if yard:
        clear_content("МИССИЯ 03", "Служебный двор", "Охранник бросает машины. Когда он поднимет машину, отойди в сторону.")
    elif house:
        clear_content("МИССИЯ 02", "Жилой дом", "После боя на парковке ты вошёл в дом. Леру заперли за то, что она скопировала журнал рамы.")
    else:
        clear_content("МИССИЯ 01", "Парковка", "У тебя семь патронов. Когда они кончатся, добей босса кулаками.")
    show_mission_note()
    UI.label(content, "ЗАДАЧИ", 14, UI.GOLD)
    for task in mission_tasks():
        UI.label(content, "•  " + task, 19)
    if not house and not yard:
        UI.button(content, "Разговор с Артёмом", self, "show_parking_dialogue")
    UI.button(content, "Начать", self, "start_battle", true).grab_focus()

func show_parking_dialogue():
    mode = "dialogue"
    clear_content("МИССИЯ 01", "Парковка", "")
    var dialogue = PARKING_DIALOGUE.new()
    dialogue.connect("closed", self, "start_battle")
    content.add_child(dialogue)

func freeze_world():
    reset_input()
    get_tree().paused = true
    update_implant_display()

func reset_input():
    $TouchControls.notification(NOTIFICATION_PAUSED)
    player.notification(NOTIFICATION_PAUSED)
    player.mouse_aim = false

func resume_world():
    overlay.hide()
    reset_input()
    get_tree().paused = false
    update_implant_button_visibility()
    update_firearm_status()
    pause_button.show()
    $PlayerVitals.show()
    $BossVitals.visible = is_instance_valid(opponent) and opponent.combat_enabled
    if range_panel:
        range_panel.show()
        range_loadout_panel.show()
    $TouchControls.set_process_unhandled_input(true)
    $TouchControls.visible = mobile
    lesson_panel.visible = step >= 0

func start_tutorial():
    mode = "play"
    step = 0
    previous_position = player.global_transform.origin
    movement_step = 0
    movement_progress = 0.0
    opponent.target = null
    update_lesson()
    resume_world()

func start_battle():
    mode = "play"
    step = -1
    resume_world()

func finish_tutorial():
    mode = "training_complete"
    step = -1
    freeze_world()
    clear_content("ТРЕНИРОВКА", "Обучение завершено", "Ты готов к бою на парковке.")
    UI.button(content, "Перейти на парковку", self, "open_parking", true).grab_focus()
    UI.button(content, "Повторить обучение", self, "restart_level")
    UI.button(content, "В главное меню", self, "return_to_menu")

func open_parking():
    reset_input()
    get_tree().set_meta("parking_start", true)
    get_tree().paused = false
    clear_hit_effects()
    change_level("res://scenes/arena.tscn")

func pause_battle():
    if mode != "play" or finished:
        return
    mode = "pause"
    freeze_world()
    if training_range:
        clear_content("ТРЕНИРОВКА  /  ПАУЗА", "Тренировочный полигон", "")
    elif training:
        var title = "Обучение" if training.is_guided() else "Поединок"
        var subtitle = "" if training.is_guided() else training.opponent_name()
        clear_content("ТРЕНИРОВКА  /  ПАУЗА", title, subtitle)
    else:
        var place = "СЛУЖЕБНЫЙ ДВОР" if yard else ("ЖИЛОЙ ДОМ" if house else "ПАРКОВКА")
        clear_content(place + "  /  ПАУЗА", "Задачи миссии", PoolStringArray(mission_tasks()).join("  •  "))
        show_mission_note()
    UI.button(content, "Продолжить", self, "continue_battle", true).grab_focus()
    UI.button(content, "Управление", self, "show_help")
    if get_tree().current_scene.has_method("flip_display"):
        UI.button(content, "Повернуть экран на 180°", self, "flip_display")
    if step >= 0:
        UI.button(content, "Пропустить обучение", self, "open_parking")
    UI.button(content, "Начать заново", self, "restart_level")
    UI.button(content, "В главное меню", self, "return_to_menu")

func continue_battle():
    mode = "play"
    resume_world()

func show_help():
    var from_menu = mode == "menu"
    mode = "menu_help" if from_menu else "pause_help"
    var subtitle = "Подойди к образцу и нажми E или коснись кнопки установки." if training_range else "Защита работает автоматически, пока ты смотришь на удар."
    clear_content("", "Управление", subtitle, from_menu)
    var row = HBoxContainer.new()
    row.add_constant_override("separation", 24)
    content.add_child(row)
    for device in ["ТЕЛЕФОН", "КЛАВИАТУРА И МЫШЬ"]:
        var panel = PanelContainer.new()
        panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        panel.add_stylebox_override("panel", MENU.box(MENU.SURFACE) if from_menu else UI.box(Color("15232e")))
        row.add_child(panel)
        var column = VBoxContainer.new()
        column.add_constant_override("separation", 12)
        panel.add_child(column)
        UI.label(column, device, 13, UI.GOLD)
        var lines = ["Веди пальцем внизу слева, чтобы идти", "Коснись справа для атаки ближней цели", "Потяни справа для ручного прицела", "Держи у края для серии атак", "Рывок — два отклонения левого стика"] if device == "ТЕЛЕФОН" else ["Движение — WASD / стрелки", "Направление — курсор мыши", "Атака — левая кнопка мыши", "Рывок — два нажатия направления"]
        for line in lines:
            UI.label(column, line, 16)
    if house:
        UI.label(content, "Канистра в правой руке. Потяни правый стик и отпусти для броска.", 16, UI.MUTED)
    elif training_range:
        UI.label(content, "Остановка времени — Q или иконка под сборкой.", 16, UI.MUTED)
    else:
        UI.label(content, "Блок пропускает часть урона. После блока сразу ударь для контратаки.", 16, UI.MUTED)
    UI.label(content, "Рывок: отпусти направление между двумя быстрыми нажатиями. Пауза — Esc или кнопка сверху.", 14, UI.MUTED)
    var back = MENU.button(content, "Назад", self, "back_from_help", true) if from_menu else UI.button(content, "Назад", self, "back_from_help", true)
    back.grab_focus()

func back_from_help():
    if mode == "menu_help":
        show_menu("Управление")
    else:
        mode = "play"
        pause_battle()

func return_to_menu():
    if yard and get_tree().has_meta("yard_loadout"):
        get_tree().remove_meta("yard_loadout")
    if house or yard or training or training_range:
        get_tree().paused = false
        clear_hit_effects()
        change_level("res://scenes/arena.tscn")
        return
    # Пересоздание уровня также сбрасывает здоровье, ИИ и этап обучения.
    retry()

func quit_game():
    reset_input()
    get_tree().quit()

func restart_level():
    if training:
        get_tree().set_meta(TRAINING.SELECTION, training.selection)
    elif not house and not yard and not training_range:
        get_tree().set_meta("parking_start", true)
    retry()

func retry():
    get_tree().paused = false
    clear_hit_effects()
    var scene = get_tree().current_scene
    if scene.has_method("reload_level"):
        scene.reload_level()
    else:
        get_tree().reload_current_scene()

func change_level(path: String) -> void:
    var scene = get_tree().current_scene
    if scene.has_method("change_level"):
        scene.change_level(path)
    else:
        get_tree().change_scene(path)

func flip_display() -> void:
    reset_input()
    get_tree().current_scene.flip_display()

func clear_hit_effects():
    for effect in get_tree().get_nodes_in_group("hit_effects"):
        effect.queue_free()

func _input(event):
    if event is InputEventScreenTouch:
        mobile = true
    elif event is InputEventMouse and event.device != -1 and OS.get_ticks_msec() >= player.ignore_mouse_until:
        mobile = false
    if last_device_mobile != mobile:
        last_device_mobile = mobile
        if step >= 0:
            update_lesson()
    if pause_button.visible and event is InputEventScreenTouch and event.pressed \
            and pause_button.get_global_rect().has_point(event.position):
        pause_battle()
        get_tree().set_input_as_handled()
        return
    if implant_button.visible and event is InputEventScreenTouch and event.pressed \
            and implant_button.get_global_rect().has_point(event.position):
        $TouchControls.show()
        request_time_stop()
        get_tree().set_input_as_handled()
        return
    if implant_button.visible and event is InputEventKey and event.pressed and not event.echo \
            and (event.scancode == KEY_Q or event.physical_scancode == KEY_Q):
        request_time_stop()
        get_tree().set_input_as_handled()
    if interaction_button.visible:
        var action_key = event is InputEventKey and event.pressed and not event.echo \
                and (event.scancode == KEY_E or event.physical_scancode == KEY_E)
        var action_touch = event is InputEventScreenTouch and event.pressed and interaction_button.get_global_rect().has_point(event.position)
        if action_key or action_touch:
            request_interaction()
            get_tree().set_input_as_handled()
    if event.is_action_pressed("ui_cancel"):
        get_tree().set_input_as_handled()
        if mode == "play":
            pause_battle()
        elif mode in ["menu_help", "pause_help"]:
            back_from_help()
        elif mode == "customization":
            show_menu("Кастомизация")
        elif mode == "levels":
            show_menu()
        elif mode == "level":
            show_levels(level_number)
        elif mode == "training_select":
            show_levels(0)
        elif mode == "dialogue":
            show_briefing()
        elif mode == "pause":
            continue_battle()

func _process(delta):
    if house or yard:
        update_mission_controls(yard if yard else house)
    if training_range and mode == "play":
        update_range_popup(delta)
        update_range_interaction()
    update_implant_display()
    if mode != "play" or get_tree().paused or step < 0:
        return
    if step == 0:
        var travel = player.global_transform.origin - previous_position
        previous_position = player.global_transform.origin
        var local_travel = player.view_pivot.global_transform.basis.xform_inv(travel)
        var screen_travel = Vector2(local_travel.x, local_travel.z)
        movement_progress += max(0.0, screen_travel.dot(MOVE_DIRECTIONS[movement_step]))
        if movement_progress >= 1.0:
            movement_step += 1
            movement_progress = 0.0
            if movement_step == 4:
                advance_lesson()
            else:
                update_lesson()
    elif step == 1 and abs(wrapf(player.get_node("Pilot").facing_yaw - turn_origin, -PI, PI)) > 0.65:
        advance_lesson()
    elif step == 6 and player.attack_time < 0.0:
        advance_lesson()
    elif step == TIME_STOP_ACTIVE_STEP and player.time_stop_left <= 0.0:
        advance_lesson()

func update_implant_button_visibility():
    implant_button.visible = player.has_implant and (step < 0 or step >= TIME_STOP_STEP)

func request_time_stop():
    if implant_button.visible and player.activate_time_stop() and step == TIME_STOP_STEP:
        advance_lesson()

func update_implant_display():
    var status = ""
    if mode != "play" or get_tree().paused:
        time_stop_filter.hide()
        implant_status.hide()
        return
    var owner = player.time_stop_owner()
    time_stop_filter.visible = owner != null
    implant_button.set_implant_state(player.time_stop_left, player.recovery_left, player.neural_recovery)
    if owner != null:
        var elapsed = owner.time_stop_duration - owner.time_stop_left
        time_stop_filter.material.set_shader_param("elapsed", elapsed)
        time_stop_filter.material.set_shader_param("strength", smoothstep(0.0, 0.18, owner.time_stop_left))
        if owner != player:
            status = "Враг остановил время · %.1f с" % owner.time_stop_left
            if player.time_stop_waiting:
                status += " · отсчёт с первого действия"
            elif player.time_stop_left > 0.0:
                status += " · твой ход %.1f с" % min(player.time_stop_left, owner.time_stop_left)
            elif player.has_implant and player.recovery_left <= 0.0 and player.stun_time <= 0.0:
                status += " · ответь имплантом" if mobile else " · ответь по Q"
        elif not get_tree().get_nodes_in_group("countering_time_stop").empty():
            status = "Враг тоже движется"
    elif not get_tree().get_nodes_in_group("charging_time_stop").empty():
        status = "Враг готовит остановку времени"
    implant_status.margin_top = 140 if house else 87
    implant_status.text = status
    implant_status.visible = not status.empty()

func advance_lesson():
    step += 1
    turn_origin = player.get_node("Pilot").facing_yaw
    if step == 4:
        opponent.target = player
    elif step == TIME_STOP_STEP:
        opponent.target = null
        update_implant_button_visibility()
    elif step == SPARRING_STEP:
        opponent.target = player
        opponent.health_floor = 0.0
        opponent.health = opponent.max_health
        opponent.emit_signal("health_changed", opponent.health, opponent.max_health)
    update_lesson()

func update_lesson():
    if step == TIME_STOP_STEP or step == TIME_STOP_ACTIVE_STEP:
        lesson_title.text = "ТРЕНИРОВКА  /  ИМПЛАНТ"
        if step == TIME_STOP_STEP:
            lesson_quote.text = "«Имплант на миг останавливает время. Ты сможешь двигаться и атаковать.»"
            lesson_hint.text = "Коснись иконки слева от круга атаки." if mobile else "Нажми Q или щёлкни по иконке внизу справа."
        else:
            lesson_quote.text = "«Я замер. Попробуй сдвинуться или ударить, пока время стоит.»"
            lesson_hint.text = "Когда время пойдёт, иконка посереет на время восстановления."
        return
    var titles = ["ДВИЖЕНИЕ", "НАПРАВЛЕНИЕ", "УДАР", "РЫВОК", "БЛОК", "КОНТРАТАКА", "КОНТРАТАКА", "СПАРРИНГ"]
    var quotes = ["«Начнём с движения.»", "«Развернись в другую сторону.»", "«Попробуй удар. Пока можно в воздух.»", "«Теперь резко смени позицию.»", "«Я иду. Смотри на меня и встреть удар защитой.»", "«Выдержал? Теперь отвечай сразу после блока!»", "«Хороший ответ!»", "«А теперь короткий бой. Попробуй меня победить!»"]
    var hints = ["", "Потяни пальцем справа, чтобы развернуть бойца.", "Отпусти для удара. Касание справа без свайпа выбирает ближайшую цель.", "Дважды отклони левый стик в одну сторону, возвращая в центр.", "Повернись к сопернику и не атакуй. Блок сработает автоматически.", "Прими удар в блок, затем сразу отпусти правый палец для ответа.", "", "Победи спарринг-партнёра."] if mobile else ["", "Переведи курсор в сторону — боец повернётся за ним.", "Нажми левую кнопку мыши. Можно ударить в воздух.", "Дважды быстро нажми одно направление, отпуская между нажатиями.", "Наведи курсор на соперника и не атакуй. Блок сработает автоматически.", "Прими удар в блок и сразу нажми левую кнопку мыши.", "", "Победи спарринг-партнёра."]
    var lesson_index = 7 if step == SPARRING_STEP else step
    lesson_title.text = "ТРЕНИРОВКА  /  %s" % titles[lesson_index]
    lesson_quote.text = quotes[lesson_index]
    lesson_hint.text = hints[lesson_index]
    if step == 0:
        var names = ["влево", "вправо", "вверх", "вниз"]
        var keys = ["A", "D", "W", "S"]
        var opening = "Веди пальцем внизу слева, чтобы идти." if mobile else "Двигайся клавишами WASD или стрелками."
        var movement_quotes = ["«%s Для начала пройди влево.»" % opening, "«Уже лучше. А теперь вправо.»", "«Хорошо. Теперь пройди вверх.»", "«И обратно — вниз. Не стой столбом.»"]
        lesson_quote.text = movement_quotes[movement_step]
        var instruction = "Отклони левый джойстик " + names[movement_step] if mobile else "Нажми %s или стрелку %s" % [keys[movement_step], names[movement_step]]
        lesson_hint.text = "Направление %d из 4  ·  %s" % [movement_step + 1, instruction]

func on_player_attack(kind):
    if mode != "play":
        return
    if step == 2 or (step == 5 and kind == 3):
        advance_lesson()

func on_player_dash():
    if mode == "play" and step == 3:
        advance_lesson()

func on_player_hit(blocked):
    if mode == "play" and step == 4 and blocked:
        advance_lesson()

func update_firearm_status():
    var weapon = player.firearm
    firearm_status.visible = player.starts_with_pistol or (weapon and weapon.rounds > 0)
    firearm_status.text = "ПАТРОНЫ  %d / %d" % [weapon.rounds, weapon.profile.capacity] \
            if weapon and weapon.rounds > 0 else "КУЛАКИ"

func update_player_health(current, maximum):
    $PlayerVitals/Bar.max_value = maximum
    $PlayerVitals/Bar.value = current

func update_opponent_health(current, maximum):
    $BossVitals/Bar.max_value = maximum
    $BossVitals/Bar.value = current

func update_mission_controls(mission):
    var exploring = mode == "play" and not get_tree().paused
    house_objective.visible = exploring
    var offer = mission.interaction() if exploring else {}
    interaction_button.visible = not offer.empty()
    if not exploring:
        return
    var objective = mission.mission_objective()
    if $TouchControls.carrying_canister:
        objective = "Веди правый стик и отпусти для броска. Коснись для удара левой." if mobile else "Потяни мышью и отпусти для броска. Щелчок — удар левой."
    if house_objective.text != objective:
        house_objective.text = objective
        house_objective.rect_size.y = 0
    if player.has_node("BasicExosuit"):
        player_label.text = "ПИЛОТ / ЭКЗОКОСТЮМ"
    if not offer.empty():
        interaction_button.text = offer.text if mobile else offer.text + " · E"

func request_interaction():
    if mode != "play" or get_tree().paused or interaction_button.disabled:
        return
    if is_instance_valid(training_range):
        training_range.action_requested = true
    elif is_instance_valid(house):
        house.action_requested = true
    elif is_instance_valid(yard):
        yard.action_requested = true

func build_range_display():
    range_panel = PanelContainer.new()
    range_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    range_panel.rect_position = Vector2(24, 16)
    range_panel.rect_min_size.x = 218
    range_panel.add_stylebox_override("panel", MENU.box(Color("15232b"), Color("566e77")))
    add_child(range_panel)
    var lines = VBoxContainer.new()
    lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
    range_panel.add_child(lines)
    UI.label(lines, "МАНЕКЕН", 13, MENU.TEAL)
    range_damage = UI.label(lines, "Последний удар  —", 19)
    range_total = UI.label(lines, "Всего  0   /   Попаданий  0", 14, UI.MUTED)
    range_popup = UI.label(self, "", 34, UI.GOLD)
    range_popup.get_font("font").outline_size = 3
    range_popup.get_font("font").outline_color = Color("10171c")
    range_popup.hide()
    training_range.dummy.connect("damage_recorded", self, "show_range_damage")

    $PlayerVitals/Bar.hide()
    player_label.hide()
    firearm_status.margin_left = -241
    firearm_status.margin_right = -62
    firearm_status.margin_top = 110
    range_loadout_panel = PanelContainer.new()
    range_loadout_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    range_loadout_panel.add_stylebox_override("panel", MENU.box(Color("15232b"), Color("566e77")))
    add_child(range_loadout_panel)
    range_loadout_panel.set_anchors_and_margins_preset(Control.PRESET_TOP_RIGHT)
    range_loadout_panel.margin_left = -253
    range_loadout_panel.margin_right = -24
    range_loadout_panel.margin_top = 16
    var loadout_lines = VBoxContainer.new()
    loadout_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
    range_loadout_panel.add_child(loadout_lines)
    range_suit_and_gloves = UI.label(loadout_lines, "", 16)
    range_firearm = UI.label(loadout_lines, "", 14)
    range_chip = UI.label(loadout_lines, "", 14, UI.MUTED)
    for line in [range_suit_and_gloves, range_firearm, range_chip]:
        line.align = Label.ALIGN_RIGHT
    training_range.connect("loadout_changed", self, "update_range_loadout")
    update_range_loadout()

    interaction_button.set_anchors_and_margins_preset(Control.PRESET_CENTER_BOTTOM)
    interaction_button.margin_left = -207
    interaction_button.margin_right = 135
    interaction_button.margin_top = -90
    interaction_button.margin_bottom = -28
    interaction_button.add_stylebox_override("disabled", MENU.box(Color("253239"), Color("566e77")))
    interaction_button.add_color_override("font_color_disabled", UI.MUTED)
    range_detail = UI.label(self, "", 15)
    range_detail.align = Label.ALIGN_CENTER
    range_detail.get_font("font").outline_size = 3
    range_detail.get_font("font").outline_color = Color("10171c")
    range_detail.set_anchors_and_margins_preset(Control.PRESET_CENTER_BOTTOM)
    range_detail.margin_left = -254
    range_detail.margin_right = 180
    range_detail.margin_top = -113
    range_detail.margin_bottom = -88
    range_detail.hide()

func update_range_loadout():
    var items = training_range.loadout()
    range_suit_and_gloves.text = "%s  /  %s" % [items.suit, items.gloves]
    range_firearm.text = items.firearm
    range_chip.text = "Имплант  ·  " + items.chip

func update_range_interaction():
    var offer = training_range.interaction()
    interaction_button.visible = not offer.empty()
    range_detail.visible = interaction_button.visible
    if interaction_button.visible:
        interaction_button.disabled = offer.blocked or player.attack_time >= 0.0
        interaction_button.text = offer.text if mobile or offer.blocked else offer.text + " · E"
        range_detail.text = offer.detail

func show_range_damage(amount, total, hits):
    range_damage.text = "Последний удар  %s" % format_damage(amount)
    range_total.text = "Всего  %s   /   Попаданий  %d" % [format_damage(total), hits]
    range_popup.text = "-" + format_damage(amount)
    range_popup_left = 0.95
    update_range_popup(0.0)

func format_damage(value):
    return ("%.1f" % value).trim_suffix(".0")

func update_range_popup(delta):
    range_popup_left = max(0.0, range_popup_left - delta)
    range_popup.visible = range_popup_left > 0.0
    if range_popup.visible:
        var target = training_range.dummy.global_transform.origin + Vector3.UP * 2.45
        var screen_position = player.camera.unproject_position(target)
        range_popup.rect_position = screen_position - Vector2(range_popup.get_minimum_size().x * 0.5,
                24.0 + (0.95 - range_popup_left) * 55.0)
        range_popup.modulate.a = min(1.0, range_popup_left * 4.0)

func finish_battle(attacker, victory):
    if finished:
        return
    finished = true
    mode = "finishing"
    lesson_panel.hide()
    implant_button.hide()
    firearm_status.hide()
    pause_button.hide()
    for fighter in get_tree().get_nodes_in_group("fighters"):
        fighter.disable_combat()
    reset_input()
    $TouchControls.set_process_unhandled_input(false)
    $TouchControls.hide()
    var loser = opponent if victory else player
    yield(loser.play_defeat(attacker), "completed")
    if training and training.is_guided() and victory and step == SPARRING_STEP:
        finish_tutorial()
        return
    mode = "result"
    if training and training.is_guided():
        clear_content("ТРЕНИРОВКА", "Обучение прервано", "Повтори урок, чтобы отработать оставшиеся приёмы.")
        UI.button(content, "Повторить обучение", self, "restart_level", true).grab_focus()
        UI.button(content, "В главное меню", self, "return_to_menu")
        return
    elif yard:
        clear_content("СЛУЖЕБНЫЙ ДВОР", "Ты повержен", "Смени позицию во время замаха. Остановка времени поможет подойти вплотную.")
    elif training:
        clear_content("ТРЕНИРОВКА  /  ИТОГ БОЯ", "Победа" if victory else "Ты повержен", training.opponent_name())
    else:
        clear_content("ПАРКОВКА  /  ИТОГ БОЯ", "Босс побеждён" if victory else "Ты повержен", "Артём повержен. У входа в подъезд приходит сообщение." if victory else "Следи за замахом. Принимай удар в блок и отвечай.")
        if victory:
            UI.label(content, HOUSE_NOTE, 17).autowrap = true
            UI.button(content, "Продолжить · Жилой дом", self, "open_house", true).grab_focus()
    var continue_story = victory and not training
    var retry = UI.button(content, "Повторить бой", self, "restart_level", not continue_story)
    if not continue_story:
        retry.grab_focus()
    UI.button(content, "В главное меню", self, "return_to_menu")

func _notification(what):
    if what == MainLoop.NOTIFICATION_WM_FOCUS_OUT and mode == "play":
        pause_battle()




func open_yard():
    reset_input()
    get_tree().paused = false
    clear_hit_effects()
    change_level("res://scenes/service_yard.tscn")

func finish_yard():
    finished = true
    mode = "result"
    freeze_world()
    clear_content("МИССИЯ 03   /   ВЫПОЛНЕНО", "Лера в безопасности", "Вы вышли через служебный двор. Журнал рамы у Леры.")
    UI.button(content, "В главное меню", self, "return_to_menu", true).grab_focus()
    UI.button(content, "Повторить уровень", self, "restart_level")

func open_house():
    reset_input()
    get_tree().paused = false
    change_level("res://scenes/tenement.tscn")
