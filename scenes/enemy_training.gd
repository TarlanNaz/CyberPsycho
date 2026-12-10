extends NavigationMeshInstance

const OPPONENTS = [
    {"name": "Обычный человек", "scene": preload("res://scenes/human_enemy.tscn")},
    {"name": "Боец в экзокостюме", "scene": preload("res://scenes/enemy.tscn")},
    {"name": "Человек с имплантом", "scene": preload("res://scenes/implant_enemy.tscn")}
]
const SELECTION = "training_opponent"
const GUIDED_LESSON = -1

var selection = 0
var opponent_index = 0
var opponent

func _ready():
    var tree = get_tree()
    if tree.has_meta(SELECTION):
        selection = tree.get_meta(SELECTION)
        tree.remove_meta(SELECTION)
    if not is_guided():
        opponent_index = selection
    opponent = OPPONENTS[opponent_index].scene.instance()
    if is_guided():
        opponent.max_health = 24.0
        opponent.health_floor = 1.0
    opponent.target_path = NodePath("../Player")
    opponent.translation = $OpponentStart.translation
    opponent.rotation_degrees.y = 180.0
    add_child(opponent)
    var pivot = $Player/ViewPivot
    pivot.opponent = opponent
    pivot.minimum_duel_size = 11.5
    pivot.get_node("Camera").size = 13.0
    pivot.global_transform.origin = pivot.follow_target().linear_interpolate(opponent.global_transform.origin + Vector3.UP, 0.5)

func opponent_name():
    return OPPONENTS[opponent_index].name

func is_guided():
    return selection == GUIDED_LESSON
