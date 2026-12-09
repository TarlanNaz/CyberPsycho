extends Spatial

const GEOMETRY = preload("res://scenes/training_range_geometry.gd")
const DUMMY = preload("res://scenes/training_dummy.gd")
const GRAPHITE = Color("202a31")
const STEEL = Color("465964")
const FLOOR = Color("344149")
const GOLD = Color("f2bb5b")
const TEAL = Color("66dece")
const BLUE = Color("8baeff")

var geo = GEOMETRY.new()
var dummy
onready var player = $Player

func _ready():
    build_hall()
    build_tables()
    build_suit_bay()
    build_target()
    player.view_pivot.follow_bounds = Rect2(-0.9, -1.6, 1.8, 0.6)
    player.view_pivot.global_transform.origin = player.view_pivot.follow_target()
    player.camera.size = 17.6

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
        var caption = "ОРУЖИЕ" if side == -1 else "ИМПЛАНТЫ"
        var table = Spatial.new()
        table.name = "Weapons" if side == -1 else "Implants"
        table.translation.x = side * 8.55
        $Hall.add_child(table)
        geo.box(table, Vector3(0, 0.014, 0), Vector3(3.7, 0.02, 8.35), GRAPHITE)
        geo.solid(table, Vector3(0, 0.99, 0), Vector3(2.52, 0.19, 7.58), STEEL)
        for z in [-3.21, 0, 3.21]:
            geo.solid(table, Vector3(0, 0.47, z), Vector3(2.18, 0.94, 0.32), GRAPHITE)
        geo.box(table, Vector3(-side * 1.255, 0.99, 0), Vector3(0.055, 0.08, 7.35), color, false)
        geo.box(table, Vector3(0, 1.18, -3.67), Vector3(2.52, 0.23, 0.16), GRAPHITE)
        geo.sign(table, Vector3(0, 1.6, -3.75), caption, color, 0.029)

func build_suit_bay():
    var bay = $Hall
    geo.box(bay, Vector3(0, 0.018, -5.9), Vector3(10.3, 0.023, 3.7), GRAPHITE)
    geo.box(bay, Vector3(0, 0.034, -4.08), Vector3(10.3, 0.018, 0.055), TEAL, false)
    geo.sign(bay, Vector3(0, 3.3, -7.03), "ЭКЗОКОСТЮМЫ", TEAL, 0.031)
    for x in [-3.35, 0.0, 3.35]:
        geo.drum(bay, Vector3(x, 0.13, -5.85), 1.19, 0.25, STEEL, 8)
        geo.drum(bay, Vector3(x, 0.27, -5.85), 1.08, 0.055, GRAPHITE, 8)
        geo.box(bay, Vector3(x, 1.35, -7.19), Vector3(2.2, 2.66, 0.19), STEEL)
        for side in [-1, 1]:
            geo.box(bay, Vector3(x + side * 1.01, 1.4, -7.06), Vector3(0.065, 2.33, 0.085), TEAL, false)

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
