extends Spatial

signal loadout_changed

const GEOMETRY = preload("res://scenes/scene_geometry.gd")
const DUMMY = preload("res://scenes/training_dummy.gd")
const EQUIPMENT = preload("res://scenes/training_equipment.gd")
const GRAPHITE = Color("202a31")
const STEEL = Color("465964")
const FLOOR = Color("344149")
const GOLD = Color("f2bb5b")
const TEAL = Color("66dece")
const BLUE = Color("8baeff")
enum Slot { SUIT, GLOVES, FIREARM, CHIP }

var geo = GEOMETRY.new()
var kit = EQUIPMENT.new(geo)
var dummy
var samples = []
var selection = [1, -1, -1, 1]
var action_requested = false
var base_damage
var base_reach
var base_tempo
onready var player = $Player

func _ready():
    build_hall()
    build_tables()
    build_suit_bay()
    build_target()
    player.view_pivot.follow_bounds = Rect2(-0.9, -1.6, 1.8, 0.6)
    player.view_pivot.global_transform.origin = player.view_pivot.follow_target()
    player.camera.rotation_degrees.x = -54.0
    player.camera.translation = Vector3(0, 18.7, 13.59)
    player.camera.size = 17.6
    base_damage = player.attack_damage
    base_reach = player.attack_reach
    base_tempo = player.attack_speed
    fit_suit()
    update_attack()
    player.connect("firearm_discarded", self, "on_firearm_discarded")

func _physics_process(_delta):
    if action_requested:
        action_requested = false
        equip_sample()

func build_hall():
    var hall = $Hall
    geo.solid(hall, Vector3(0, -0.24, 0), Vector3(24, 0.48, 17), FLOOR)
    for row in range(-4, 5):
        geo.box(hall, Vector3(0, 0.006, row * 1.85), Vector3(23.6, 0.012, 0.027), GRAPHITE)
    for column in range(-5, 6):
        geo.box(hall, Vector3(column * 2.12, 0.006, 0), Vector3(0.025, 0.012, 16.8), GRAPHITE)
    geo.solid(hall, Vector3(0, 1.65, -8.5), Vector3(24, 3.3, 0.44), GRAPHITE)
    geo.box(hall, Vector3(0, 0.09, 8.5), Vector3(24, 0.18, 0.36), STEEL)
    var front = StaticBody.new()
    hall.add_child(front)
    geo.collider(front, Vector3(0, 1.5, 8.5), Vector3(24, 3, 0.36))
    for side in [-1, 1]:
        geo.solid(hall, Vector3(side * 12, 1.05, 0), Vector3(0.36, 2.1, 17), GRAPHITE)
        geo.box(hall, Vector3(side * 11.77, 1.56, 0), Vector3(0.12, 0.12, 16.8), STEEL)
        for z in [-6, -2, 2, 6]:
            geo.box(hall, Vector3(side * 11.67, 1.05, z), Vector3(0.32, 2.1, 0.34), STEEL)
            geo.box(hall, Vector3(side * 11.5, 1.5, z), Vector3(0.04, 0.78, 0.105), TEAL, false)
        geo.box(hall, Vector3(side * 5.85, 0.013, 1.7), Vector3(0.06, 0.02, 10.1), STEEL)
        geo.box(hall, Vector3(side * 9.55, 1.68, -8.22), Vector3(3.2, 2.75, 0.13), STEEL)
        for slat in range(5):
            geo.box(hall, Vector3(side * 9.55, 0.66 + slat * 0.41, -8.14),
                    Vector3(2.84, 0.08, 0.04), GRAPHITE)
    geo.box(hall, Vector3(0, 2.91, -8.18), Vector3(15, 0.29, 0.43), STEEL)
    geo.box(hall, Vector3(0, 2.77, -7.94), Vector3(13.2, 0.055, 0.12), TEAL, false)
    for i in range(-7, 8):
        var stripe = geo.box(hall, Vector3(i * 0.32, 0.018, 7.5),
                Vector3(0.16, 0.018, 0.42), GOLD)
        stripe.rotation.y = -0.5

func build_tables():
    for side in [-1, 1]:
        var color = GOLD if side == -1 else BLUE
        var caption = "ПЕРЧАТКИ И ОРУЖИЕ" if side == -1 else "ИМПЛАНТЫ"
        var table = Spatial.new()
        table.name = "Weapons" if side == -1 else "Implants"
        table.translation.x = side * 8.55
        $Hall.add_child(table)
        var table_length = 11.25 if side == -1 else 7.58
        var end = table_length * 0.5
        geo.box(table, Vector3(0, 0.014, 0), Vector3(3.7, 0.02, table_length + 0.77), GRAPHITE)
        geo.solid(table, Vector3(0, 0.99, 0), Vector3(2.52, 0.19, table_length), STEEL)
        for z in [-end + 0.58, 0, end - 0.58]:
            geo.solid(table, Vector3(0, 0.47, z), Vector3(2.18, 0.94, 0.32), GRAPHITE)
        geo.box(table, Vector3(-side * 1.255, 0.99, 0), Vector3(0.055, 0.08, table_length - 0.23), color, false)
        geo.box(table, Vector3(0, 1.18, -end + 0.12), Vector3(2.52, 0.23, 0.16), GRAPHITE)
        geo.sign(table, Vector3(0, 1.6, -end + 0.04), caption, color, 0.029)
        var items = EQUIPMENT.GLOVES + EQUIPMENT.FIREARMS if side == -1 else EQUIPMENT.CHIPS
        var spacing = 1.75 if side == -1 else 2.23
        for position in range(items.size()):
            var item = items[position]
            var slot = Slot.CHIP if side == 1 else (Slot.FIREARM if item.has("firearm") else Slot.GLOVES)
            var index = position - EQUIPMENT.GLOVES.size() if slot == Slot.FIREARM else position
            var z = (position - (items.size() - 1) * 0.5) * spacing
            var point = Vector3(0, 1.12, z)
            var caption_item = item.profile.name if slot == Slot.CHIP else item.name
            geo.box(table, point, Vector3(1.93, 0.08, 1.60), GRAPHITE)
            var marker = geo.box(table, point + Vector3(-side * 0.93, 0.049, 0),
                    Vector3(0.055, 0.019, 1.54), STEEL, false)
            if slot == Slot.CHIP:
                kit.add_chip(table, index, point + Vector3(0, 0.035, -0.14))
            elif slot == Slot.FIREARM:
                var model = EQUIPMENT.FIREARM.new(item.firearm)
                model.name = "FirearmSample%d" % item.firearm
                model.translation = point + Vector3(-0.25, 0.16, -0.25)
                model.scale = Vector3.ONE * 1.85
                model.rotation = Vector3(0, -PI * 0.5, PI * 0.5)
                table.add_child(model)
            else:
                kit.add_weapon(table, index, point + Vector3(0, 0.32, -0.28), 1.75, -PI * 0.5)
            geo.sign(table, point + Vector3(0, 0.19, 0.60), caption_item, item.color, 0.024)
            add_sample(slot, index, caption_item, item, Vector3(side * 6.5, 0, z), marker)

func build_suit_bay():
    var bay = $Hall
    geo.box(bay, Vector3(0, 0.018, -5.9), Vector3(10.3, 0.023, 3.7), GRAPHITE)
    geo.box(bay, Vector3(0, 0.034, -4.08), Vector3(10.3, 0.018, 0.055), TEAL, false)
    geo.sign(bay, Vector3(0, 3.3, -7.03), "ЭКЗОКОСТЮМЫ", TEAL, 0.031)
    for index in range(3):
        var x = (index - 1) * 3.35
        var item = EQUIPMENT.SUITS[index]
        var stand = StaticBody.new()
        bay.add_child(stand)
        geo.collider(stand, Vector3(x, 0.24, -5.85), Vector3(1.99, 0.48, 1.93))
        geo.drum(bay, Vector3(x, 0.13, -5.85), 1.19, 0.25, STEEL, 8)
        geo.drum(bay, Vector3(x, 0.27, -5.85), 1.08, 0.055, GRAPHITE, 8)
        geo.box(bay, Vector3(x, 1.35, -7.19), Vector3(2.2, 2.66, 0.19), STEEL)
        for side in [-1, 1]:
            geo.box(bay, Vector3(x + side * 1.01, 1.4, -7.06), Vector3(0.065, 2.33, 0.085), item.color, false)
        geo.box(bay, Vector3(x, 1.19, -6.42), Vector3(0.14, 1.8, 0.17), GRAPHITE)
        kit.display_suit(index, bay, Vector3(x, 0.31, -5.85))
        var marker = geo.box(bay, Vector3(x, 0.05, -4.58), Vector3(1.35, 0.03, 0.075), STEEL, false)
        geo.sign(bay, Vector3(x, 0.41, -4.67), item.name, item.color, 0.027)
        add_sample(Slot.SUIT, index, item.name, item, Vector3(x, 0, -4.25), marker)

func build_target():
    var target = $Hall
    var outer = geo.drum(target, Vector3(0, 0.023, 0), 3.55, 0.037, STEEL, 24)
    var first_ring = geo.drum(target, Vector3(0, 0.032, 0), 3.36, 0.025, GOLD, 24)
    var inner = geo.drum(target, Vector3(0, 0.043, 0), 3.30, 0.014, GRAPHITE, 24)
    var ring = geo.drum(target, Vector3(0, 0.051, 0), 2.44, 0.007, STEEL, 24)
    var ring_center = geo.drum(target, Vector3(0, 0.058, 0), 2.39, 0.007, GRAPHITE, 24)
    for disc in [outer, first_ring, inner, ring, ring_center]:
        disc.rotation.y = PI / 24.0
    for i in range(8):
        var angle = i * TAU / 8.0
        var point = Vector3(sin(angle) * 3.1, 0.063, cos(angle) * 3.1)
        var tick = geo.box(target, point, Vector3(0.072, 0.013, 0.27), GOLD)
        tick.rotation.y = angle

    dummy = DUMMY.new()
    dummy.name = "Dummy"
    add_child(dummy)

func add_sample(slot, index, caption, item, point, marker):
    var sample = {"slot": slot, "index": index, "name": caption, "detail": item.detail,
            "color": item.color, "point": point, "marker": marker}
    samples.append(sample)
    mark_sample(sample)

func mark_sample(sample):
    var equipped = selection[sample.slot] == sample.index
    sample.marker.material_override = geo.material(sample.color if equipped else STEEL, not equipped)

func interaction():
    var point = Vector3(player.translation.x, 0, player.translation.z)
    var nearest = {}
    var distance = 1.14 * 1.14
    for sample in samples:
        var candidate = point.distance_squared_to(sample.point)
        if candidate < distance:
            nearest = sample
            distance = candidate
    if nearest.empty():
        return {}
    var slot = nearest.slot
    var index = nearest.index
    var already_equipped = selection[slot] == index
    var text = ["Надеть: ", "Надеть: ", "Взять: ", "Вставить чип: "][slot] + nearest.name
    var blocked = false
    if slot == Slot.FIREARM:
        text = ("Вернуть: " if already_equipped else "Взять: ") + nearest.name
    elif already_equipped:
        text = ("Снять: " if slot == Slot.GLOVES else "Уже выбран: ") + nearest.name
        blocked = slot != Slot.GLOVES
    elif slot == Slot.CHIP and player.time_stop_left + player.recovery_left > 0.0:
        text = "Имплант занят"
        blocked = true
    if slot == Slot.FIREARM and player.firearm and player.firearm.rounds == 0:
        blocked = true
    return {"text": text, "detail": nearest.detail, "blocked": blocked, "slot": slot, "index": index}

func equip_sample():
    var offer = interaction()
    if offer.empty() or offer.blocked or not player.combat_enabled or player.attack_time >= 0.0:
        return
    var slot = offer.slot
    selection[slot] = -1 if selection[slot] == offer.index else offer.index
    match slot:
        Slot.SUIT:
            fit_suit()
            fit_gloves()
        Slot.GLOVES:
            fit_gloves()
        Slot.FIREARM:
            var index = selection[slot]
            if index >= 0:
                player.equip_firearm(EQUIPMENT.FIREARMS[index].firearm)
            else:
                player.unequip_firearm()
        Slot.CHIP:
            player.apply_implant_profile(EQUIPMENT.CHIPS[selection[Slot.CHIP]].profile)
    refresh_loadout(slot)

func on_firearm_discarded():
    selection[Slot.FIREARM] = -1
    refresh_loadout(Slot.FIREARM)

func refresh_loadout(slot):
    update_attack()
    update_glove_visibility()
    for sample in samples:
        if sample.slot == slot:
            mark_sample(sample)
    emit_signal("loadout_changed")

func fit_suit():
    var index = selection[Slot.SUIT]
    var frame = EQUIPMENT.SUITS[index]
    var suit = EQUIPMENT.EXOSUIT.instance()
    suit.frame = index
    player.mount_exosuit(suit, frame.strength, frame.speed)

func fit_gloves():
    var index = selection[Slot.GLOVES]
    var suit = player.get_node("BasicExosuit")
    for elbow in [suit.left_elbow_joint, suit.right_elbow_joint]:
        var previous = elbow.get_node_or_null("RangeWeapon")
        if previous:
            previous.queue_free()
            elbow.remove_child(previous)
        if index >= 0:
            kit.add_weapon(elbow, index, Vector3(0, -0.22, -0.12), 0.84)

func update_glove_visibility():
    var suit = player.get_node("BasicExosuit")
    for elbow in [suit.left_elbow_joint, suit.right_elbow_joint]:
        var glove = elbow.get_node_or_null("RangeWeapon")
        if glove:
            glove.visible = player.firearm == null

func update_attack():
    var index = selection[Slot.GLOVES]
    var frame = EQUIPMENT.SUITS[selection[Slot.SUIT]]
    player.attack_damage = base_damage + frame.damage
    player.attack_reach = base_reach
    player.attack_speed = base_tempo
    if index >= 0:
        var gloves = EQUIPMENT.GLOVES[index]
        player.attack_damage += gloves.damage
        player.attack_reach = gloves.reach
        player.attack_speed *= gloves.tempo

func loadout():
    var gloves = selection[Slot.GLOVES]
    var firearm = selection[Slot.FIREARM]
    return {
        "suit": EQUIPMENT.SUITS[selection[Slot.SUIT]].name,
        "gloves": EQUIPMENT.GLOVES[gloves].name if gloves >= 0 else "Без перчаток",
        "firearm": EQUIPMENT.FIREARMS[firearm].name if firearm >= 0 else "Без оружия",
        "chip": EQUIPMENT.CHIPS[selection[Slot.CHIP]].profile.name
    }
