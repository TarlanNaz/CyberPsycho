extends Reference

const EXOSUIT = preload("res://scenes/basic_exosuit.tscn")
const IMPLANTS = preload("res://scenes/implant_profiles.gd")
const SUITS = [
    {"name": "Лёгкий", "color": Color("62d9c2"), "speed": 4.65, "strength": 1.0, "damage": -1.0,
            "detail": "Быстрая ходьба · урон −1"},
    {"name": "Базовый", "color": Color("85aaff"), "speed": 3.5, "strength": 2.0, "damage": 0.0,
            "detail": "Средняя скорость · базовый урон"},
    {"name": "Тяжёлый", "color": Color("ef9764"), "speed": 2.95, "strength": 4.0, "damage": 3.0,
            "detail": "Медленная ходьба · урон +3"}
]
const WEAPONS = [
    {"name": "Накладки", "color": Color("f6c86e"), "reach": 2.30, "damage": 4.0, "tempo": 1.24,
            "detail": "+4 к урону · быстро · 2,3 м"},
    {"name": "Ударник", "color": Color("67dbc8"), "reach": 2.85, "damage": 7.0, "tempo": 0.92,
            "detail": "+7 к урону · 2,85 м"},
    {"name": "Таран", "color": Color("ef9764"), "reach": 2.55, "damage": 12.0, "tempo": 0.69,
            "detail": "+12 к урону · медленно · 2,55 м"}
]
const CHIPS = [
    {"profile": IMPLANTS.OPTIONS[1], "color": Color("75e9d3"), "detail": "Остановка времени 2 с · восстановление 8 с"},
    {"profile": IMPLANTS.OPTIONS[0], "color": Color("8baeff"), "detail": "Остановка времени 3 с · восстановление 12 с"},
    {"profile": {"name": "Длительный", "duration": 4.2, "recovery": 18.0}, "color": Color("cb9aff"),
            "detail": "Остановка времени 4,2 с · восстановление 18 с"}
]
const DARK = Color("252f39")
const METAL = Color("8799a6")

var geo

func _init(geometry):
    geo = geometry

func display_suit(frame, parent, point):
    var suit = EXOSUIT.instance()
    suit.translation = point
    suit.scale = Vector3.ONE * 1.48
    suit.facing_yaw = PI - 0.16
    parent.add_child(suit)
    decorate_suit(suit, frame)

func decorate_suit(suit, frame):
    var accent = SUITS[frame].color
    var rig = suit.rig
    var armor = geo.material(Color("5b737e") if frame < 2 else Color("71564e"))
    rig.get_node("FrameMesh").material_override = armor
    if frame == 0:
        # У облегчённой рамы открыты бёдра и плечевые приводы.
        for side in ["Left", "Right"]:
            rig.get_node(side + "Hip/" + side + "ThighFrameMesh").hide()
            rig.get_node(side + "ShoulderPivot/" + side + "UpperFrameMesh").hide()
        rig.get_node("FrameMesh").hide()
        for side in [-1, 1]:
            var rail = geo.box(rig, Vector3(side * 0.16, 1.15, 0.16),
                    Vector3(0.085, 0.60, 0.12), accent)
            rail.rotation.z = side * -0.18
        geo.box(rig, Vector3(0, 1.12, 0.21), Vector3(0.27, 0.18, 0.08), DARK)
    else:
        geo.box(rig, Vector3(0, 1.22, -0.23), Vector3(0.34, 0.28, 0.11), accent)
        geo.box(rig, Vector3(0, 1.20, 0.30), Vector3(0.40, 0.31, 0.15), DARK)
        geo.box(rig, Vector3(0, 1.28, 0.383), Vector3(0.24, 0.055, 0.034), accent, false)

    for side in [-1, 1]:
        var prefix = "Left" if side == -1 else "Right"
        var hip = rig.get_node(prefix + "Hip")
        var shoulder = rig.get_node(prefix + "ShoulderPivot")
        var knee = hip.get_node(prefix + "Knee")
        var elbow = shoulder.get_node(prefix + "Elbow")
        for part in [hip.get_node(prefix + "ThighFrameMesh"), shoulder.get_node(prefix + "UpperFrameMesh"),
                elbow.get_node(prefix + "ForearmFrameMesh"), knee.get_node(prefix + "ShinFrameMesh")]:
            part.material_override = armor
            part.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
        geo.box(knee, Vector3(side * 0.08, -0.14, -0.192), Vector3(0.07, 0.20, 0.045), accent)
        if frame == 0:
            var hinge = geo.drum(shoulder, Vector3(side * 0.06, 0.0, 0), 0.10, 0.10, METAL, 8)
            hinge.rotation.z = PI * 0.5
            geo.box(hip, Vector3(side * 0.10, -0.19, 0.045), Vector3(0.06, 0.45, 0.075), METAL)
            geo.box(shoulder, Vector3(side * 0.076, -0.15, 0), Vector3(0.068, 0.27, 0.08), METAL)
        else:
            var pad = geo.box(shoulder, Vector3(side * 0.12, 0.07, 0), Vector3(0.32, 0.15, 0.34), accent)
            pad.rotation.z = -side * 0.22
        if frame == 2:
            add_heavy_armor(rig, side, shoulder, elbow, knee, accent)

func add_heavy_armor(rig, side, shoulder, elbow, knee, accent):
    var shield = geo.box(shoulder, Vector3(side * 0.24, 0.03, -0.02), Vector3(0.38, 0.27, 0.49), DARK)
    shield.rotation.z = -side * 0.15
    var top = geo.box(shoulder, Vector3(side * 0.24, 0.185, -0.02), Vector3(0.29, 0.09, 0.40), accent)
    top.rotation.z = -side * 0.15
    geo.box(shoulder, Vector3(side * 0.39, 0.065, -0.01), Vector3(0.09, 0.105, 0.33), METAL)
    geo.box(elbow, Vector3(side * 0.12, -0.09, 0.10), Vector3(0.21, 0.28, 0.23), DARK)
    geo.box(knee, Vector3(side * 0.10, -0.23, -0.24), Vector3(0.20, 0.27, 0.19), accent)
    geo.box(knee, Vector3(side * 0.13, -0.31, 0.07), Vector3(0.12, 0.24, 0.12), METAL)
    geo.drum(rig, Vector3(side * 0.19, 1.21, 0.38), 0.103, 0.47, DARK, 8)
    geo.drum(rig, Vector3(side * 0.19, 1.47, 0.38), 0.095, 0.08, accent, 8)
    for vent in range(3):
        geo.box(rig, Vector3(side * 0.19, 1.08 + vent * 0.105, 0.48),
                Vector3(0.12, 0.037, 0.055), METAL)

func add_weapon(parent, index, point, size, rotation_x = 0.0):
    var module = Spatial.new()
    module.name = "RangeWeapon"
    module.translation = point
    module.scale = Vector3.ONE * size
    module.rotation.x = rotation_x
    parent.add_child(module)
    var accent = WEAPONS[index].color
    match index:
        0:
            geo.box(module, Vector3.ZERO, Vector3(0.37, 0.23, 0.25), DARK)
            geo.box(module, Vector3(0, -0.11, 0), Vector3(0.40, 0.09, 0.29), accent)
            for ridge in [-1, 0, 1]:
                geo.box(module, Vector3(ridge * 0.11, -0.18, 0), Vector3(0.055, 0.09, 0.265), METAL)
        1:
            geo.box(module, Vector3(0, 0.03, 0), Vector3(0.23, 0.42, 0.22), DARK)
            geo.drum(module, Vector3(0, -0.13, 0), 0.101, 0.43, METAL, 8)
            geo.drum(module, Vector3(0, -0.36, 0), 0.132, 0.13, accent, 8)
            for rail in [-1, 1]:
                geo.box(module, Vector3(rail * 0.15, 0.025, 0), Vector3(0.055, 0.29, 0.15), accent)
        2:
            geo.box(module, Vector3(0, 0.03, 0), Vector3(0.43, 0.38, 0.32), DARK)
            geo.box(module, Vector3(0, -0.19, 0), Vector3(0.55, 0.15, 0.39), accent)
            for rail in [-1, 1]:
                geo.box(module, Vector3(rail * 0.16, -0.29, 0), Vector3(0.13, 0.10, 0.34), METAL)
                geo.box(module, Vector3(rail * 0.19, 0.15, 0), Vector3(0.11, 0.21, 0.17), accent)
    return module

func add_chip(parent, index, point):
    var chip = Spatial.new()
    chip.translation = point
    chip.scale = Vector3(1.25, 1, 1.25)
    parent.add_child(chip)
    var color = CHIPS[index].color
    var width = [0.58, 0.61, 0.70][index]
    geo.box(chip, Vector3.ZERO, Vector3(width, 0.075, 0.58), Color("254941"))
    for side in [-1, 1]:
        for pin in range(4 + index):
            var z = (pin - (3 + index) * 0.5) * 0.089
            geo.box(chip, Vector3(side * width * 0.52, -0.006, z),
                    Vector3(0.18, 0.043, 0.044), Color("d9b677"))
    geo.box(chip, Vector3.UP * 0.066, Vector3(width * 0.6, 0.095, 0.34), DARK)
    geo.drum(chip, Vector3.UP * 0.124, 0.14, 0.034, color, [4, 6, 8][index])
    geo.box(chip, Vector3(0.0, 0.117, 0.20), Vector3(0.23, 0.024, 0.036), color, false)
