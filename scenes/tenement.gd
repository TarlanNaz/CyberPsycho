extends Spatial

const STOREY = 4.4
var floors = []
const WALL = Color("b7a78f")
const WOOD = Color("86583c")
const FLOORS = [Color("997458"), Color("838b65"), Color("687e8d")]
const EXOSUIT = preload("res://scenes/basic_exosuit.tscn")
var floor_index = 0
var materials = {}
var doors = []
var previous_position = Vector3.ZERO
var stairs = []
var exosuit_pickup
onready var hud = $Player/HUD

func _ready():
    var pivot = $Player/ViewPivot
    pivot.get_node("Camera").size = 13.5
    pivot.follow_bounds = Rect2(-1.2, -3.6, 2.4, 5.4)
    pivot.global_transform.origin = pivot.follow_target()
    for index in range(FLOORS.size()):
        build_floor(index)
    update_visibility()

    previous_position = $Player.translation

func add_door(rooms, side, index, interior):
    for jamb in [-1, 1]:
        block(rooms, Vector3(side*3,1.15,jamb*1.17), Vector3(0.25,2.3,0.68), WALL)
    var hinge = Spatial.new()
    rooms.add_child(hinge)
    hinge.translation = Vector3(side*3,0,0.83)
    var body = block(hinge, Vector3(0,1.12,-0.83), Vector3(0.12,2.24,1.66), WOOD)
    for face in [-1, 1]:
        block(body, Vector3(face*0.09,-0.08,-0.63), Vector3(0.08,0.06,0.21), Color("ddbc82"), false)
    var cover = block(rooms, Vector3(side*7,0.04,0), Vector3(7.8,0.06,15.8), Color("262930"), false)
    interior.hide()
    doors.append({"hinge": hinge, "angle": -side*PI/2, "origin": body.global_transform.origin, "interior": interior,
            "cover": cover, "locked": index == 1, "open": false})

func update_doors(delta):
    var position = $Player.translation
    var travel_x = position.x - previous_position.x
    previous_position = position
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

func block(parent, pos, size, color, solid = true):
    var mesh = MeshInstance.new()
    mesh.mesh = CubeMesh.new()
    mesh.mesh.size = size
    if not materials.has(color):
        var material = SpatialMaterial.new()
        material.albedo_color = color
        materials[color] = material
    mesh.material_override = materials[color]
    if solid:
        var body = StaticBody.new()
        parent.add_child(body)
        body.translation = pos
        body.add_child(mesh)
        var collider = CollisionShape.new()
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
    sign_at(rooms, Vector3(0,1.1,5.8), "ЭТАЖ %d" % (index + 1))
    for z in [-8, 8]:
        block(rooms, Vector3(0,0.75,z), Vector3(22,1.5,0.3), WALL)
    for side in [-1, 1]:
        block(rooms, Vector3(side*11,0.75,0), Vector3(0.3,1.5,16), WALL)
        for z in [-4.75, 4.75]:
            block(rooms, Vector3(side*3,0.75,z), Vector3(0.25,1.5,6.5), WALL)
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
        if number == 6:
            var stand = block(interior, Vector3(7, 0.06, -2.4), Vector3(1.6, 0.12, 1.4), Color("293843"))
            exosuit_pickup = EXOSUIT.instance()
            exosuit_pickup.translation.y = 0.06
            exosuit_pickup.rotation_degrees.y = 120.0
            exosuit_pickup.scale = $Player/Pilot.scale
            stand.add_child(exosuit_pickup)
    if index < 2:
        build_stairwell(index)
    if index == 2:
        block(rooms, Vector3(-1.5,0.55,-1.55), Vector3(3,1.1,0.12), WALL)

func can_equip_exosuit():
    return is_instance_valid(exosuit_pickup) and exosuit_pickup.is_visible_in_tree() \
            and $Player.global_transform.origin.distance_to(exosuit_pickup.global_transform.origin) <= 1.65

func equip_exosuit():
    if get_tree().paused or not can_equip_exosuit() or not $Player.equip_exosuit():
        return false
    exosuit_pickup.hide()
    exosuit_pickup.queue_free()
    exosuit_pickup = null
    return true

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

func _physics_process(delta):
    update_doors(delta)
    var next = int(clamp(floor(($Player.translation.y + 0.15) / STOREY), 0, 2))
    if next != floor_index:
        floor_index = next
        update_visibility()
