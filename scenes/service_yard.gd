extends NavigationMeshInstance

const EQUIPMENT = preload("res://scenes/training_equipment.gd")
const APPEARANCE = preload("res://scenes/enemy_appearance.gd")
const TEAL = Color("49f5cf")
const AMBER = Color("ffc264")
const GATE = Vector3(-7, 0, -9)
const WALKWAY_END = Vector3(-11.5, 0, -8.7)
var geo = preload("res://scenes/scene_geometry.gd").new()
var cleared = false
var lifting = false
var motor = AudioStreamPlayer.new()
var gate_sign
var gate_lights = []
var action_requested = false
onready var player = $Player
onready var hud = $Player/HUD

func _ready():
    build_yard()
    add_child(motor)
    motor.stream = lift_sound()
    motor.volume_db = -12
    APPEARANCE.new().apply($Lera, APPEARANCE.Profile.LERA)
    geo.sign($Lera, Vector3.UP * 2.45, "ЛЕРА", TEAL, 0.022)
    player.equip_exosuit()
    if get_tree().has_meta("yard_loadout"):
        var gear = get_tree().get_meta("yard_loadout")
        if gear.striker:
            EQUIPMENT.new(geo).install_striker(player)
        if gear.quick:
            player.apply_implant_profile(EQUIPMENT.CHIPS[0].profile)
    player.view_pivot.minimum_duel_size = 18.0
    player.camera.size = 19.0
    player.view_pivot.global_transform.origin = Vector3(0, 1, 1)
    $Guard.activate_combat()
    $Guard.chasing = true
    $Guard.connect("defeated", self, "clear_route")

func build_yard():
    var steel = Color("263844")
    var asphalt = Color("435363")
    var line = Color("8ba3ab")
    geo.solid(self, Vector3(0, -0.2, 0), Vector3(26, 0.4, 20), asphalt)
    for x in range(-8, 13, 4):
        geo.box(self, Vector3(x, 0.003, 0), Vector3(0.035, 0.006, 20), steel)
    for z in range(-8, 10, 4):
        geo.box(self, Vector3(1.5, 0.003, z), Vector3(23, 0.006, 0.035), steel)
    for x in [-13, 13]:
        geo.solid(self, Vector3(x, 1.1, 0), Vector3(0.35, 2.2, 20), steel)
    geo.solid(self, Vector3(0, 0.38, 10), Vector3(26, 0.76, 0.35), steel)
    geo.solid(self, Vector3(0, 1.65, -10), Vector3(26, 3.3, 0.4), steel)
    # Отдельный проход не пересекается с движущейся машиной.
    geo.solid(self, Vector3(-10, 0.58, 0), Vector3(0.35, 1.16, 20), Color("63717b"))
    geo.box(self, Vector3(-11.5, 0.01, 0), Vector3(2.5, 0.02, 19.6), Color("236566"))
    for z in range(-9, 10, 3):
        geo.box(self, Vector3(-10, 1.18, z), Vector3(0.36, 0.05, 1.6), TEAL, false)
        geo.box(self, Vector3(-4.4, 0.015, z), Vector3(0.13, 0.02, 1.6), line)
        geo.box(self, Vector3(6, 0.015, z), Vector3(0.13, 0.02, 1.6), line)
        geo.box(self, Vector3(12.75, 1.3, z), Vector3(0.28, 2.6, 0.42), AMBER)
    for x in [-7, 0, 7]:
        geo.box(self, Vector3(x, 1.4, -9.74), Vector3(5, 2.8, 0.1), Color("192731"))
        for i in range(6):
            geo.box(self, Vector3(x, 0.25 + 0.42 * i, -9.63), Vector3(4.85, 0.32, 0.1), asphalt)
        var lamp = geo.box(self, Vector3(x, 3, -9.59), Vector3(4.9, 0.14, 0.14), AMBER, false)
        if x == -7:
            gate_lights.append(lamp)
        else:
            geo.sign(self, Vector3(x, 1.5, -9.36), "ДОК  0%d" % (2 + x / 7), AMBER, 0.032)
    gate_sign = geo.sign(self, Vector3(-7, 1.5, -9.36), "ЗАКРЫТО", AMBER, 0.027)
    for side in [-1, 1]:
        gate_lights.append(geo.box(self, Vector3(-7 + 2.4 * side, 0.025, -8.3), Vector3(0.14, 0.04, 2.8), AMBER, false))
        geo.box(self, Vector3(-7 + side * 0.43, 0.03, -7.45), Vector3(1.15, 0.04, 0.19), line).rotation.y = -side * 0.63
    for z in [-6, 0, 6]:
        geo.box(self, Vector3(9.5, 0.015, z), Vector3(6.6, 0.02, 0.12), line)
    # Штриховка разгрузочной зоны и стоп-линии.
    for i in range(10):
        var stripe = geo.box(self, Vector3(9.4, 0.028, -5.3 + i * 1.16), Vector3(4.5, 0.02, 0.32), Color("b19562"))
        stripe.rotation.y = -0.22
    for x in [0, 7]:
        geo.box(self, Vector3(x, 0.015, -8.0), Vector3(5, 0.02, 0.55), steel)
        for i in range(7):
            geo.box(self, Vector3(x - 2.1 + i * 0.7, 0.03, -8.0), Vector3(0.29, 0.018, 0.62), AMBER).rotation.y = -0.43
    for z in [-6, 0, 6]:
        geo.box(self, Vector3(-5, 0.02, z), Vector3(0.62, 0.028, 2.35), steel)
        for i in range(6):
            geo.box(self, Vector3(-5, 0.04, z - 0.97 + i * 0.38), Vector3(0.54, 0.02, 0.11), asphalt)
    for x in range(-9, 13, 2):
        geo.box(self, Vector3(x, 0.79, 10), Vector3(1, 0.06, 0.35), AMBER, false)

# Нарастающий звук привода при подъёме машины.
func lift_sound():
    var clip = AudioStreamSample.new()
    clip.mix_rate = 11025
    clip.format = AudioStreamSample.FORMAT_8_BITS
    var samples = PoolByteArray()
    samples.resize(15435)
    for i in range(samples.size()):
        var t = float(i) / clip.mix_rate
        var phase = TAU * (82.0 * t + 90.0 * t * t)
        var envelope = min(1.0, min(t * 12.0, (1.4 - t) * 5.0))
        samples[i] = int((sin(phase) * 73 + sin(phase * 3.0) * 28) * envelope) & 255
    clip.data = samples
    return clip

func clear_route(_attacker):
    cleared = true
    if player.time_stop_left > 0.0:
        player.end_time_stop()
    player.has_implant = false
    hud.update_implant_button_visibility()
    hud.get_node("BossVitals").hide()
    $Guard.collision_layer = 0
    $Guard.collision_mask = 0
    $Guard.play_defeat(null)
    player.view_pivot.opponent = null
    player.camera.size = 18.0
    for light in gate_lights:
        light.material_override = geo.material(TEAL, false)
    gate_sign.text = "ВЫХОД"
    gate_sign.modulate = TEAL

func mission_objective():
    if not cleared:
        if $Car.holder or $Car.flying:
            return "Бросок! Уходи в сторону."
        return "Победи охранника у ворот."
    if player.translation.distance_to(GATE) > 2.6:
        return "Иди к выходу вверху слева."
    return "Дождись Леру." if not lera_ready() else "Открой ворота для Леры."

func lera_ready():
    return $Lera.translation == WALKWAY_END

func interaction():
    if cleared and lera_ready() and player.translation.distance_to(GATE) <= 2.6:
        return {"text": "Выйти с Лерой"}
    return {}

func _physics_process(delta):
    var carrying = $Car.holder != null
    if carrying != lifting:
        lifting = carrying
        if lifting:
            motor.play()
        else:
            motor.stop()
    motor.stream_paused = player.time_stop_owner() != null
    if not cleared:
        return
    var before = $Lera.translation
    $Lera.translation = before.move_toward(WALKWAY_END, delta * 3.5)
    $Lera/Pilot.advance_walk(before.distance_to($Lera.translation), delta)
    if action_requested:
        action_requested = false
        if hud.mode == "play" and not interaction().empty():
            hud.finish_yard()
