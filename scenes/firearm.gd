extends Spatial

const GEOMETRY = preload("res://scenes/scene_geometry.gd")
const BULLET_TRACER = preload("res://scenes/bullet_tracer.tscn")
enum Kind { PISTOL, SMG, SHOTGUN }
const PROFILES = [
    {"capacity": 7, "cooldown": 0.30, "reach": 36.0, "damage": 30.0, "burst": 1, "spread": [0]},
    {"capacity": 12, "cooldown": 0.42, "reach": 16.0, "damage": 12.0, "burst": 3, "spread": [0]},
    {"capacity": 4, "cooldown": 0.76, "reach": 7.0, "damage": 14.0, "burst": 1,
        "spread": [-10, -5, 0, 5, 10]}
]
const BURST_INTERVAL = 0.10
const FLASH_DURATION = 0.08
const METAL = Color("9bafb9")
const DARK = Color("242e37")
const SMG_ACCENT = Color("56b8ae")
const SHOTGUN_ACCENT = Color("c48857")

var kind
var profile
var rounds
var flash_time = 0.0
var flash
var muzzle
var muzzle_height = 0.08

func _init(model = Kind.PISTOL):
    kind = model
    profile = PROFILES[model]
    rounds = profile.capacity

func _ready():
    var geo = GEOMETRY.new()
    geo.box(self, Vector3(0, -0.01, 0.03), Vector3(0.12, 0.19, 0.14), DARK)
    match kind:
        Kind.PISTOL:
            geo.box(self, Vector3(0, 0.08, -0.07), Vector3(0.13, 0.12, 0.32), METAL)
            muzzle = -0.25
        Kind.SMG:
            geo.box(self, Vector3(0, 0.09, -0.13), Vector3(0.18, 0.17, 0.47), SMG_ACCENT)
            geo.box(self, Vector3(0, 0.08, -0.39), Vector3(0.09, 0.08, 0.18), METAL)
            geo.box(self, Vector3(0, -0.08, -0.21), Vector3(0.11, 0.27, 0.14), DARK)
            geo.box(self, Vector3(0, 0.08, 0.20), Vector3(0.10, 0.09, 0.23), METAL)
            muzzle = -0.49
        Kind.SHOTGUN:
            geo.box(self, Vector3(0, 0.09, -0.10), Vector3(0.17, 0.14, 0.40), METAL)
            geo.box(self, Vector3(0, 0.13, -0.49), Vector3(0.12, 0.10, 0.56), DARK)
            geo.box(self, Vector3(0, 0.03, -0.45), Vector3(0.20, 0.13, 0.27), SHOTGUN_ACCENT)
            geo.box(self, Vector3(0, 0.04, 0.20), Vector3(0.15, 0.16, 0.28), SHOTGUN_ACCENT)
            muzzle = -0.78
            muzzle_height = 0.13
    flash = geo.box(self, Vector3(0, muzzle_height, muzzle - 0.06),
            Vector3(0.16, 0.16, 0.19), Color("ffe182"), false)
    flash.hide()

func fire(player, direction):
    rounds -= 1
    flash_time = FLASH_DURATION
    flash.show()
    var origin = player.global_transform.origin + Vector3.UP * 1.2
    var barrel_tip = to_global(Vector3(0, muzzle_height, muzzle))
    var space = get_world().direct_space_state
    var damage_by_target = {}
    for angle in profile.spread:
        var ray = direction.rotated(Vector3.UP, deg2rad(angle))
        var ray_end = origin + ray * profile.reach
        var hit = space.intersect_ray(origin, ray_end, [player])
        var impact = hit.get("position", ray_end)
        if (impact - barrel_tip).dot(ray) > 0.0:
            var tracer = BULLET_TRACER.instance()
            player.get_parent().add_child(tracer)
            tracer.launch(barrel_tip, impact)
        var target = hit.get("collider")
        if target and target.has_method("receive_firearm_hit"):
            damage_by_target[target] = damage_by_target.get(target, 0.0) + profile.damage
    for target in damage_by_target:
        target.receive_firearm_hit(player, damage_by_target[target])

func advance(delta):
    flash_time = max(0.0, flash_time - delta)
    flash.visible = flash_time > 0.0

func discard(player):
    var pose = global_transform
    var body = RigidBody.new()
    body.name = "DiscardedPistol" if kind == Kind.PISTOL else "DiscardedFirearm"
    body.collision_layer = 0
    var stock_end = 0.14 if kind == Kind.PISTOL else 0.34
    var drop_size = Vector3(0.20, 0.33, stock_end - muzzle)
    GEOMETRY.new().collider(body, Vector3(0, 0.02, (stock_end + muzzle) * 0.5), drop_size)
    player.get_parent().add_child(body)
    for fighter in get_tree().get_nodes_in_group("fighters"):
        body.add_collision_exception_with(fighter)
    body.global_transform = Transform(pose.basis.orthonormalized(), pose.origin)
    get_parent().remove_child(self)
    body.add_child(self)
    transform = Transform(Basis.IDENTITY.scaled(pose.basis.get_scale()), Vector3.ZERO)
    body.linear_velocity = player.facing_forward().cross(Vector3.UP) * 3.2 + Vector3.UP * 1.5
    body.angular_velocity = Vector3(4.0, 2.0, -5.0)
    return body
