extends StaticBody

signal damage_recorded(amount, total, hits)

const GEOMETRY = preload("res://scenes/scene_geometry.gd")
const RUBBER = Color("272d34")
const METAL = Color("687680")
const PAD = Color("b97642")
const PISTOL_DAMAGE = 30.0

var combat_enabled = true
var total_damage = 0.0
var hit_count = 0
var impact_left = 0.0
var frame
var chest_mark

func _ready():
    add_to_group("fighters")
    var geo = GEOMETRY.new()
    geo.collider(self, Vector3(0, 1.15, 0), Vector3(1.05, 2.3, 0.82))
    geo.drum(self, Vector3(0, 0.09, 0), 0.64, 0.18, RUBBER)
    geo.drum(self, Vector3(0, 0.24, 0), 0.42, 0.18, METAL)
    geo.drum(self, Vector3(0, 0.66, 0), 0.16, 0.96, METAL)

    frame = Spatial.new()
    frame.translation.y = 0.89
    add_child(frame)
    geo.box(frame, Vector3(0, 0.18, 0), Vector3(0.56, 0.34, 0.40), RUBBER)
    geo.box(frame, Vector3(0, 0.64, 0), Vector3(0.82, 0.66, 0.46), PAD)
    geo.box(frame, Vector3(0, 1.06, 0), Vector3(0.19, 0.21, 0.18), METAL)
    geo.drum(frame, Vector3(0, 1.27, 0), 0.25, 0.34, PAD, 8)
    for side in [-1, 1]:
        geo.box(frame, Vector3(side * 0.52, 0.79, 0), Vector3(0.24, 0.32, 0.40), METAL)
        var arm = geo.box(frame, Vector3(side * 0.63, 0.45, 0.06), Vector3(0.23, 0.57, 0.29), RUBBER)
        arm.rotation.z = side * 0.18
    chest_mark = geo.drum(frame, Vector3(0, 0.69, 0.24), 0.25, 0.045, RUBBER, 16)
    chest_mark.rotation.x = PI * 0.5
    chest_mark.material_override = geo.material(RUBBER).duplicate()
    var center = geo.drum(frame, Vector3(0, 0.69, 0.267), 0.14, 0.04, Color("f5c46b"), 16)
    center.rotation.x = PI * 0.5
    set_process(false)

func receive_pistol_hit(attacker):
    receive_hit(attacker, PISTOL_DAMAGE)

func receive_hit(attacker, amount):
    if amount <= 0.0:
        return false
    total_damage += amount
    hit_count += 1
    var offset = attacker.global_transform.origin - global_transform.origin
    frame.rotation.y = atan2(offset.x, offset.z)
    impact_left = 0.32
    chest_mark.material_override.emission_enabled = true
    chest_mark.material_override.emission = Color("eaa042")
    set_process(true)
    emit_signal("damage_recorded", amount, total_damage, hit_count)
    return false

func _process(delta):
    impact_left = max(0.0, impact_left - delta)
    frame.rotation.x = -sin(PI * impact_left / 0.32) * 0.20
    if impact_left == 0.0:
        chest_mark.material_override.emission_enabled = false
        set_process(false)
