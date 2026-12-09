extends Spatial

const GEOMETRY = preload("res://scenes/scene_geometry.gd")
const CAPACITY = 7
const SHOT_INTERVAL = 0.30
const REACH = 36.0
const FLASH_DURATION = 0.08

var rounds = CAPACITY
var flash_time = 0.0
var flash

func _ready():
    var geometry = GEOMETRY.new()
    geometry.box(self, Vector3(0, 0.08, -0.07), Vector3(0.13, 0.12, 0.32), Color("9bafb9"))
    geometry.box(self, Vector3(0, -0.01, 0.03), Vector3(0.12, 0.19, 0.14), Color("242e37"))
    flash = geometry.box(self, Vector3(0, 0.08, -0.31), Vector3(0.16, 0.16, 0.19), Color("ffe182"), false)
    flash.hide()

func fire(player, direction):
    rounds -= 1
    flash_time = FLASH_DURATION
    flash.show()
    var origin = player.global_transform.origin + Vector3.UP * 1.2
    var hit = get_world().direct_space_state.intersect_ray(origin, origin + direction * REACH, [player])
    var target = hit.get("collider")
    if target and target.has_method("receive_pistol_hit"):
        target.receive_pistol_hit(player)

func advance(delta):
    flash_time = max(0.0, flash_time - delta)
    flash.visible = flash_time > 0.0

func discard(player):
    var pose = global_transform
    var body = RigidBody.new()
    body.name = "DiscardedPistol"
    body.collision_layer = 0
    GEOMETRY.new().collider(body, Vector3(0, 0.03, -0.06), Vector3(0.16, 0.30, 0.40))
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
