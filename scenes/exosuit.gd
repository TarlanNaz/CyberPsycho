extends "res://scenes/walk_cycle.gd"

const GEOMETRY = preload("res://scenes/scene_geometry.gd")
const DARK = Color("252f39")
const METAL = Color("8799a6")

enum Frame { LIGHT, STANDARD, HEAVY }
const COLORS = [Color("62d9c2"), Color("85aaff"), Color("ef9764")]

export(Frame) var frame = Frame.STANDARD

var geo = GEOMETRY.new()

func set_accent_color(color):
    # Материалы в geo принадлежат конкретному костюму.
    for lit in [true, false]:
        geo.material(COLORS[frame], lit).albedo_color = color

func _ready():
    var accent = COLORS[frame]
    var armor = geo.material(Color("5b737e") if frame != Frame.HEAVY else Color("71564e"))
    rig.get_node("FrameMesh").material_override = armor
    if frame == Frame.LIGHT:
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
        geo.box(knee, Vector3(side * 0.08, -0.14, -0.192), Vector3(0.07, 0.20, 0.045), accent)
        if frame == Frame.LIGHT:
            var hinge = geo.drum(shoulder, Vector3(side * 0.06, 0.0, 0), 0.10, 0.10, METAL, 8)
            hinge.rotation.z = PI * 0.5
            geo.box(hip, Vector3(side * 0.10, -0.19, 0.045), Vector3(0.06, 0.45, 0.075), METAL)
            geo.box(shoulder, Vector3(side * 0.076, -0.15, 0), Vector3(0.068, 0.27, 0.08), METAL)
        else:
            var pad = geo.box(shoulder, Vector3(side * 0.12, 0.07, 0), Vector3(0.32, 0.15, 0.34), accent)
            pad.rotation.z = -side * 0.22
        if frame == Frame.HEAVY:
            add_heavy_armor(side, shoulder, elbow, knee, accent)

func add_heavy_armor(side, shoulder, elbow, knee, accent):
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
