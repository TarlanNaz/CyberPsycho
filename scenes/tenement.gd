extends Spatial

const STOREY = 4.4
var floors = []
const WALL = Color("b7a78f")
const WOOD = Color("86583c")
const FLOORS = [Color("997458"), Color("838b65"), Color("687e8d")]
const EXOSUIT = preload("res://scenes/basic_exosuit.tscn")
const GEOMETRY = preload("res://scenes/scene_geometry.gd")
const EQUIPMENT = preload("res://scenes/training_equipment.gd")
const HUMAN_ENEMY = preload("res://scenes/human_enemy.tscn")
const IMPLANT_ENEMY = preload("res://scenes/implant_enemy.tscn")
const SUIT_ENEMY = preload("res://scenes/enemy.tscn")
const RESIDENT = preload("res://scenes/tenement_enemy.gd")
const LOOK = preload("res://scenes/enemy_appearance.gd").Profile
const THROWABLE = preload("res://scenes/tenement_throwable.gd")
const DOOR_SIZE = Vector3(0.12, 2.24, 1.66)
const STRIKER = 1
const QUICK_CHIP = 0
const PEDESTAL = Color("293843")
const LANDING_COMBAT = Rect2(-3.15, -1.50, 6.30, 9.40)
const LEFT_APARTMENT_COMBAT = Rect2(-10.85, -7.85, 7.40, 15.70)
const RIGHT_APARTMENT_COMBAT = Rect2(3.45, -7.85, 7.40, 15.70)
var floor_index = 0
var materials = {}
var geo = GEOMETRY.new()
var equipment = EQUIPMENT.new(geo)
var doors = []
var previous_position = Vector3.ZERO
var stairs = []
var exosuit_pickup
var weapon_pickup
var implant_pickup
var breach_door
var breach_complete = false
var lera
var apartment_guard
var props = []
var held_prop
var action_requested = false
onready var player = $Player
onready var hud = $Player/HUD

func _ready():
    player.health_floor = 1.0
    player.touch_controls.connect("throw_requested", self, "throw_canister")
    var pivot = player.view_pivot
    pivot.get_node("Camera").size = 13.5
    pivot.follow_bounds = Rect2(-7.5, -4.4, 15, 8.8)
    pivot.global_transform.origin = pivot.follow_target()
    for index in range(FLOORS.size()):
        build_floor(index)
    update_visibility()

    previous_position = player.translation

func add_door(rooms, side, index, interior):
    for jamb in [-1, 1]:
        block(rooms, Vector3(side*3,1.15,jamb*1.17), Vector3(0.25,2.3,0.68), WALL)
    var hinge = Spatial.new()
    rooms.add_child(hinge)
    hinge.translation = Vector3(side*3,0,0.83)
    var body = block(hinge, Vector3(0,1.12,-0.83), DOOR_SIZE, WOOD)
    for face in [-1, 1]:
        block(body, Vector3(face*0.09,-0.08,-0.63), Vector3(0.08,0.06,0.21), Color("ddbc82"), false)
    var cover = block(rooms, Vector3(side*7,0.04,0), Vector3(7.8,0.06,15.8), Color("262930"), false)
    interior.hide()
    var door = {"hinge": hinge, "body": body, "angle": -side*PI/2, "origin": body.global_transform.origin,
            "interior": interior, "cover": cover, "locked": index == 1, "open": false}
    doors.append(door)
    if index == 1 and side > 0:
        breach_door = door

func update_doors(delta):
    var position = player.translation
    var travel_x = position.x - previous_position.x
    previous_position = position
    if player.time_stop_owner() != null:
        return
    for door in doors:
        if door.locked:
            continue
        var offset = position - door.origin
        if not door.open:
            if abs(offset.y + 1.2) > 0.55 or abs(offset.z) > 0.7:
                continue
            if abs(offset.x) > 1.2 or travel_x * offset.x >= 0:
                continue
            door.open = true
        var hinge = door.hinge
        hinge.rotation.y = move_toward(hinge.rotation.y, door.angle, 2.6*delta)
        if door.cover.visible and abs(hinge.rotation.y) >= PI/4:
            door.cover.hide()
            door.interior.show()

func block(parent, pos, size, color, solid = true, body = null):
    var mesh = MeshInstance.new()
    mesh.mesh = CubeMesh.new()
    mesh.mesh.size = size
    if not materials.has(color):
        var material = SpatialMaterial.new()
        material.albedo_color = color
        materials[color] = material
    mesh.material_override = materials[color]
    if solid:
        if body == null:
            body = StaticBody.new()
        parent.add_child(body)
        body.translation = pos
        mesh.name = "MeshInstance"
        body.add_child(mesh)
        var collider = CollisionShape.new()
        collider.name = "CollisionShape"
        collider.shape = BoxShape.new()
        collider.shape.extents = size * 0.5
        body.add_child(collider)
    else:
        parent.add_child(mesh)
        mesh.translation = pos
    return mesh.get_parent() if solid else mesh

func sign_at(parent, pos, caption):
    var label = Label3D.new()
    parent.add_child(label)
    label.translation = pos
    label.rotation_degrees.x = -55
    label.text = caption
    label.pixel_size = 0.013

func build_floor(index):
    var rooms = Spatial.new()
    add_child(rooms)
    rooms.translation.y = index * STOREY
    floors.append(rooms)
    # По бокам — квартиры, в центре — площадка и открытый проём для маршей.
    for side in [-1, 1]:
        block(rooms, Vector3(side*7,-0.2,0), Vector3(8,0.4,16), FLOORS[index])
    block(rooms, Vector3(0,-0.2,3.25), Vector3(6,0.4,9.5), FLOORS[index])
    if index == 0:
        block(rooms, Vector3(0,-0.2,-4.75), Vector3(6,0.4,6.5), FLOORS[index])
        var lookout = add_resident(rooms, HUMAN_ENEMY, LOOK.LOOKOUT, Vector3(1.65, 0.02, 1.55), 27.0, 3.0)
        lookout.face_point(player.global_transform.origin)
    else:
        var lookout_x = -0.75 if index == 1 else 0.75
        add_resident(rooms, HUMAN_ENEMY, LOOK.SPARRING, Vector3(lookout_x, 0.02, 6.2), 24.0, 3.0)
    add_prop(rooms, Vector3(-1.85, 0.32, 3.15), "канистру", Vector3(0.50, 0.64, 0.34), Color("4c9a9c"), 1.0, true)
    if index > 0:
        add_prop(rooms, Vector3(1.85, 0.42, 3.15), "контейнер", Vector3(0.80, 0.84, 0.65), Color("ad663d"), 3.0)
    sign_at(rooms, Vector3(0,1.1,5.8), "ЭТАЖ %d" % (index + 1))
    for z in [-8, 8]:
        block(rooms, Vector3(0,0.75,z), Vector3(22,1.5,0.3), WALL)
    for side in [-1, 1]:
        block(rooms, Vector3(side*11,0.75,0), Vector3(0.3,1.5,16), WALL)
        for z in [-4.75, 4.75]:
            var wall = block(rooms, Vector3(side*3,0.75,z), Vector3(0.25,1.5,6.5), WALL)
            if z < 0 and index < FLOORS.size() - 1:
                # У лестницы коллизия доходит до следующего этажа. Низкая модель сохраняет обзор.
                var collider = wall.get_node("CollisionShape")
                collider.translation.y = STOREY / 2 - wall.translation.y
                collider.shape.extents.y = STOREY / 2
        var number = index * 2 + (1 if side < 0 else 2)
        var interior = Spatial.new()
        rooms.add_child(interior)
        add_door(rooms, side, index, interior)
        sign_at(rooms, Vector3(side*3,2.35,1.22), "КВ. %d" % number)
        # Кровать с подушкой, стол у окна и цветная полоса остекления.
        block(interior, Vector3(side*8,0.32,4.6), Vector3(2.2,0.64,3.4), WOOD)
        block(interior, Vector3(side*8,0.67,4.6), Vector3(2.1,0.12,3.3), Color("bec0ad"), false)
        block(interior, Vector3(side*8,0.8,5.7), Vector3(1.6,0.2,0.65), WALL, false)
        block(interior, Vector3(side*8,0.45,-5.7), Vector3(3,0.9,1.3), WOOD)
        block(interior, Vector3(side*8,1.15,-7.82), Vector3(3.3,0.65,0.08), Color("8dbfcb"), false)
        furnish_apartment(interior, number)
    if index < 2:
        build_stairwell(index)
    if index == 2:
        block(rooms, Vector3(-1.5,0.55,-1.55), Vector3(3,1.1,0.12), WALL)

func furnish_apartment(interior, number):
    match number:
        1:
            add_resident(interior, HUMAN_ENEMY, LOOK.SPARRING, Vector3(-7.3, 0.02, -2.8), 25.0, 3.0)
        2:
            var enemy = add_resident(interior, IMPLANT_ENEMY, LOOK.RUNNER, Vector3(8.7, 0.02, -1.3), 34.0, 4.0)
            enemy.dash_speed = 7.0
            enemy.dash_duration = 0.22
            enemy.dash_interval = 3.0
            enemy.dash_recovery = 0.7
            enemy.time_stop_duration = 2.0
            enemy.neural_recovery = 16.0
            add_resident(interior, HUMAN_ENEMY, LOOK.LOOKOUT, Vector3(6.7, 0.02, 2.1), 24.0, 3.0)
        4:
            var guard = add_resident(interior, HUMAN_ENEMY, LOOK.GUARD, Vector3(4.65, 0.02, 0), 30.0, 3.0)
            guard.breach_guard = true
            guard.collision_layer |= THROWABLE.BREACH_TARGET_LAYER
            guard.connect("defeated", self, "complete_breach")
            lera = preload("res://scenes/lera.tscn").instance()
            interior.add_child(lera)
            lera.translation = Vector3(9.2, 0, 1.6)
            lera.rotation.y = PI / 2
            preload("res://scenes/enemy_appearance.gd").new().apply(lera, LOOK.LERA)
            geo.sign(lera, Vector3.UP * 2.45, "ЛЕРА", Color("49f5cf"), 0.017)
            apartment_guard = add_resident(interior, HUMAN_ENEMY, LOOK.SPARRING, Vector3(8.7, 0.02, -2.8), 29.0, 4.0)
        5:
            var enemy = add_resident(interior, SUIT_ENEMY, LOOK.MECHANIC, Vector3(-7.3, 0.02, 2.5), 43.0, 6.0)
            equipment.install_striker(enemy)
        6:
            furnish_workshop(interior)

func furnish_workshop(interior):
    exosuit_pickup = add_pickup(interior, Vector3(7, 0.12, -2.4), Vector3(1.6, 0.12, 1.4))
    var suit = EXOSUIT.instance()
    suit.rotation_degrees.y = 120.0
    suit.scale = player.get_node("Pilot").scale
    exosuit_pickup.add_child(suit)
    geo.collider(exosuit_pickup, Vector3.UP * 1.10, Vector3(0.95, 2.20, 0.75))

    weapon_pickup = add_pickup(interior, Vector3(5.15, 0.12, -4.1), Vector3(0.88, 0.12, 1.38))
    equipment.add_weapon(weapon_pickup, STRIKER, Vector3(0, 0.18, -0.13), 1.4, -PI * 0.5)
    geo.collider(weapon_pickup, Vector3(0, 0.18, 0.02), Vector3(0.50, 0.36, 0.94))

    implant_pickup = add_pickup(interior, Vector3(8.85, 0.12, -4.1), Vector3(1.18, 0.12, 0.96))
    equipment.add_chip(implant_pickup, QUICK_CHIP, Vector3.UP * 0.04)
    geo.collider(implant_pickup, Vector3(0, 0.09, 0), Vector3(0.98, 0.18, 0.73))

func add_resident(interior, scene, appearance, pos, health, damage):
    var enemy = scene.instance()
    enemy.set_script(RESIDENT)
    enemy.appearance = appearance
    enemy.max_health = health
    enemy.attack_damage = damage
    enemy.attack_reach = 2.1
    enemy.walk_speed = 2.45
    enemy.combat_area = LANDING_COMBAT
    if pos.x < -3.0:
        enemy.combat_area = LEFT_APARTMENT_COMBAT
    elif pos.x > 3.0:
        enemy.combat_area = RIGHT_APARTMENT_COMBAT
    if enemy.has_node("BasicExosuit"):
        enemy.strength = 4.0
    enemy.translation = pos
    interior.add_child(enemy)
    enemy.target = player
    enemy.face_point(Vector3(0, enemy.global_transform.origin.y, 0))
    return enemy

func add_pickup(interior, pos, pedestal_size):
    block(interior, pos - Vector3.UP * pedestal_size.y * 0.5, pedestal_size, PEDESTAL, false)
    var pickup = StaticBody.new()
    pickup.translation = pos
    interior.add_child(pickup)
    return pickup

func add_prop(rooms, pos, caption, size, color, strength, is_canister = false):
    var body = KinematicBody.new()
    body.set_script(THROWABLE)
    body.caption = caption
    body.is_canister = is_canister
    body.required_strength = strength
    body.impact_damage = 36.0 if strength > 1.0 else 23.0
    block(self, to_local(rooms.to_global(pos)), size, color, true, body)
    block(body, Vector3(0, size.y * 0.5 + 0.045, 0), Vector3(size.x * 0.55, 0.09, 0.14), Color("242f36"), false)
    block(body, Vector3(0, 0.09, size.z * 0.5), Vector3(size.x * 0.64, 0.12, 0.035), Color("e3cb8b"), false)
    props.append(body)

func nearby(item, reach = 1.45):
    if not is_instance_valid(item) or not item.is_visible_in_tree():
        return false
    var offset = item.global_transform.origin - player.global_transform.origin
    return abs(offset.y) < 1.45 and Vector2(offset.x, offset.z).length() <= reach

func interaction():
    if not player.combat_enabled:
        return {}
    if is_instance_valid(held_prop):
        if held_prop.is_canister:
            return {}
        return {"text": "Бросить " + held_prop.caption, "target": held_prop}
    if not breach_door.open and player.has_node("BasicExosuit"):
        var offset = player.global_transform.origin - breach_door.origin
        if abs(offset.y + 1.12) < 0.55 and abs(offset.z) < 0.9 and offset.x < 0 and offset.x >= -1.45:
            return {"text": "Выбить дверь", "target": breach_door.body}
    if breach_complete and not apartment_guard.combat_enabled and nearby(lera, 2.1):
        return {"text": "С Лерой во двор", "target": lera}
    if nearby(exosuit_pickup, 1.65):
        return {"text": "Надеть экзокостюм", "target": exosuit_pickup}
    if player.has_node("BasicExosuit") and nearby(weapon_pickup):
        return {"text": "Установить ударник", "target": weapon_pickup}
    if player.time_stop_left <= 0.0 and nearby(implant_pickup):
        return {"text": "Сменить имплант", "target": implant_pickup}
    var closest = null
    var closest_distance = INF
    for prop in props:
        if prop.is_canister and player.attack_time >= 0.0:
            continue
        if not prop.in_flight and player.strength >= prop.required_strength and nearby(prop):
            var distance = prop.global_transform.origin.distance_squared_to(player.global_transform.origin)
            if distance < closest_distance:
                closest = prop
                closest_distance = distance
    if closest != null:
        return {"text": "Поднять " + closest.caption, "target": closest}
    return {}

func perform_interaction():
    var offer = interaction()
    if offer.empty():
        return
    player.time_stop_waiting = false
    var item = offer.target
    if item == held_prop:
        item.launch(player, player.facing_forward())
        held_prop = null
    elif item == lera:
        get_tree().set_meta("yard_loadout", {"striker": weapon_pickup == null, "quick": implant_pickup == null})
        hud.open_yard()
    elif item == exosuit_pickup:
        if player.equip_exosuit():
            remove_pickup(item)
            exosuit_pickup = null
    elif item == weapon_pickup:
        equipment.install_striker(player)
        remove_pickup(item)
        weapon_pickup = null
    elif item == implant_pickup:
        player.apply_implant_profile(EQUIPMENT.CHIPS[QUICK_CHIP].profile)
        remove_pickup(item)
        implant_pickup = null
    elif item == breach_door.body:
        breach_apartment()
    else:
        if item.is_canister:
            player.touch_controls.set_canister_mode(true)
            player.animate_combat()
        item.pick_up(player)
        held_prop = item

func throw_canister(direction):
    if not is_instance_valid(held_prop) or not held_prop.is_canister or hud.mode != "play":
        return
    if not player.can_act_in_stopped_time() or direction == Vector2.ZERO:
        return
    var forward = player.view_pivot.transform.basis.xform(Vector3(direction.x, 0, direction.y)).normalized()
    player.time_stop_waiting = false
    player.face_point(player.global_transform.origin + forward)
    held_prop.launch(player, forward)
    held_prop = null
    player.touch_controls.set_canister_mode(false)

func remove_pickup(item):
    item.hide()
    item.queue_free()

func breach_apartment():
    breach_door.open = true
    breach_door.cover.hide()
    breach_door.interior.show()
    breach_door.hinge.hide()
    breach_door.body.collision_layer = 0
    breach_door.body.collision_mask = 0
    var panel = KinematicBody.new()
    panel.name = "BreachedDoor"
    panel.set_script(THROWABLE)
    var rooms = floors[1]
    var start = rooms.to_local(breach_door.origin) + Vector3.UP * 0.16
    block(rooms, start, DOOR_SIZE, WOOD, true, panel)
    panel.launch(player, Vector3.RIGHT, true)

func complete_breach(_attacker):
    breach_complete = true

func mission_objective():
    if breach_complete:
        if apartment_guard.combat_enabled:
            return "Победи второго охранника в квартире № 4."
        return "Подойди к Лере в квартире № 4 и выйди во двор."
    if player.has_node("BasicExosuit"):
        return "Выбей дверь квартиры № 4 на втором этаже."
    return "Возьми раму Леры в мастерской № 6 на третьем этаже."

func build_stairwell(index):
    var rooms = Spatial.new()
    add_child(rooms)
    rooms.translation.y = index * STOREY
    stairs.append(rooms)
    var rise = STOREY / 2
    var run = 5.0
    var slope = atan(rise / run)
    for side in [-1, 1]:
        var base = 0 if side < 0 else rise
        # Единая наклонная коллизия поддерживает плавный ход капсулы по ступеням.
        var ramp = block(rooms, Vector3(side*1.5,base+rise/2-0.1/cos(slope),-4), Vector3(3,0.2,sqrt(run*run+rise*rise)), WOOD)
        ramp.rotation.x = -side * slope
        for i in range(12):
            var t = (i+0.5)/12.0
            var z = -1.5-run*t if side < 0 else -6.5+run*t
            block(rooms, Vector3(side*1.5,base+rise*t,z), Vector3(2.96,0.09,run/12), FLOORS[1], false)
        var rail = block(rooms, Vector3(side*0.10,base+rise/2+0.52,-4), Vector3(0.12,1.04,sqrt(run*run+rise*rise)), WALL)
        rail.rotation.x = -side * slope
    block(rooms, Vector3(0,rise-0.15,-7.4), Vector3(6,0.3,1.8), WOOD)
    block(rooms, Vector3(0,rise+0.55,-8.25), Vector3(6,1.1,0.14), WALL)
    for side in [-1, 1]:
        block(rooms, Vector3(side*3,rise,-7.4), Vector3(0.2,2.2,1.8), WALL)

func update_visibility():
    for i in range(floors.size()):
        floors[i].visible = i == floor_index
    for i in range(stairs.size()):
        stairs[i].visible = i == floor_index or i == floor_index - 1
    update_prop_visibility()

func update_prop_visibility():
    for prop in props:
        var prop_floor = floor((prop.translation.y + 0.15) / STOREY)
        prop.visible = prop.holder != null or prop_floor == floor_index

func _process(_delta):
    var controls = player.touch_controls
    if controls.throw_direction != Vector2.ZERO:
        var origin = player.global_transform.origin + Vector3.UP * 1.35
        var direction = controls.throw_direction
        var target = origin + player.view_pivot.transform.basis.xform(Vector3(direction.x, 0, direction.y))
        controls.throw_origin = player.camera.unproject_position(origin)
        controls.throw_screen_axis = (player.camera.unproject_position(target) - controls.throw_origin).normalized()
        controls.update()

func _physics_process(delta):
    update_doors(delta)
    var next = int(clamp(floor((player.translation.y + 0.15) / STOREY), 0, 2))
    if next != floor_index:
        floor_index = next
        update_visibility()
    else:
        update_prop_visibility()
    if action_requested:
        action_requested = false
        if hud.mode == "play" and player.can_act_in_stopped_time():
            perform_interaction()
