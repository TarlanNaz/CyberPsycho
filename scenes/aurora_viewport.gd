extends Control

const BASE_SIZE = Vector2(960, 600)
const FIRST_LEVEL = "res://scenes/arena.tscn"

onready var game_surface = $GameSurface
onready var game_viewport = $GameSurface/GameViewport

var level: Node
var next_level: PackedScene
var flipped = false

func _ready():
    get_viewport().connect("size_changed", self, "_fit_game")
    _fit_game()
    change_level(FIRST_LEVEL)

func change_level(path: String) -> void:
    var scene = load(path) as PackedScene
    if scene == null:
        push_error("Не удалось открыть игровую сцену: " + path)
        return
    if next_level == null:
        call_deferred("_replace_level")
    next_level = scene

func reload_level() -> void:
    if level != null:
        change_level(level.filename)

func flip_display() -> void:
    flipped = not flipped
    _fit_game()

func _replace_level() -> void:
    var new_level = next_level.instance()
    next_level = null
    if level != null:
        game_viewport.remove_child(level)
        level.queue_free()
    level = new_level
    game_viewport.add_child(level)

func _fit_game() -> void:
    var screen_rect = get_viewport().get_visible_rect()
    var screen_size = screen_rect.size
    if screen_size.x <= 0.0 or screen_size.y <= 0.0:
        return
    var portrait = screen_size.y > screen_size.x
    var landscape_size = Vector2(screen_size.y, screen_size.x) if portrait else screen_size
    var scale_to_base = min(landscape_size.x / BASE_SIZE.x, landscape_size.y / BASE_SIZE.y)
    var render_size = (landscape_size / scale_to_base).ceil()
    var output_scale = min(landscape_size.x / render_size.x, landscape_size.y / render_size.y)

    game_surface.rect_size = render_size
    game_surface.rect_pivot_offset = render_size * 0.5
    game_surface.rect_position = screen_rect.get_center() - render_size * 0.5
    game_surface.rect_scale = Vector2.ONE * output_scale
    game_surface.rect_rotation = (90.0 if portrait else 0.0) + (180.0 if flipped else 0.0)
