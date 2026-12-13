extends Reference

const EXOSUIT = preload("res://scenes/basic_exosuit.tscn")
const SUIT_MODEL = preload("res://scenes/exosuit.gd")
const IMPLANTS = preload("res://scenes/implant_profiles.gd")
const FIREARM = preload("res://scenes/firearm.gd")
const SUITS = [
    {"name": "Лёгкий", "color": SUIT_MODEL.COLORS[SUIT_MODEL.Frame.LIGHT], "speed": 4.65, "strength": 1.0, "damage": -1.0,
            "detail": "Быстрая ходьба · урон −1"},
    {"name": "Базовый", "color": SUIT_MODEL.COLORS[SUIT_MODEL.Frame.STANDARD], "speed": 3.5, "strength": 2.0, "damage": 0.0,
            "detail": "Средняя скорость · базовый урон"},
    {"name": "Тяжёлый", "color": SUIT_MODEL.COLORS[SUIT_MODEL.Frame.HEAVY], "speed": 2.95, "strength": 4.0, "damage": 3.0,
            "detail": "Медленная ходьба · урон +3"}
]
const GLOVES = [
    {"name": "Накладки", "color": Color("f6c86e"), "reach": 2.30, "damage": 4.0, "tempo": 1.24,
            "detail": "+4 к урону · быстро · 2,3 м"},
    {"name": "Ударник", "color": Color("67dbc8"), "reach": 2.85, "damage": 7.0, "tempo": 0.92,
            "detail": "+7 к урону · 2,85 м"},
    {"name": "Таран", "color": Color("ef9764"), "reach": 2.55, "damage": 12.0, "tempo": 0.69,
            "detail": "+12 к урону · медленно · 2,55 м"}
]
const FIREARMS = [
    {"name": "Пистолет", "color": Color("e6eafb"), "firearm": FIREARM.Kind.PISTOL,
            "detail": "7 патронов · 30 урона за попадание"},
    {"name": "ПП", "color": FIREARM.SMG_ACCENT, "firearm": FIREARM.Kind.SMG,
            "detail": "12 патронов · очередь из 3 · 12 урона за попадание"},
    {"name": "Дробовик", "color": FIREARM.SHOTGUN_ACCENT, "firearm": FIREARM.Kind.SHOTGUN,
            "detail": "4 патрона · до 70 урона вблизи · долгий интервал"}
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
    suit.frame = frame
    suit.translation = point
    suit.scale = Vector3.ONE * 1.48
    suit.facing_yaw = PI - 0.16
    parent.add_child(suit)

func install_striker(fighter):
    var elbow = fighter.get_node("BasicExosuit").right_elbow_joint
    add_weapon(elbow, 1, Vector3(0, -0.22, -0.12), 0.84)
    fighter.attack_damage += 6.0
    fighter.attack_reach += 0.35
    fighter.attack_speed *= 0.85

func add_weapon(parent, index, point, size, rotation_x = 0.0):
    var module = Spatial.new()
    module.name = "RangeWeapon"
    module.translation = point
    module.scale = Vector3.ONE * size
    module.rotation.x = rotation_x
    parent.add_child(module)
    var accent = GLOVES[index].color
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
