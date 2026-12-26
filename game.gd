extends Node3D

const SAVE_PATH := "user://moi_malysh_save.cfg"
const ROOM_NAMES := ["Комната", "Кухня", "Ванная", "Спальня"]
const FOOD_NAMES := ["Банан 🍌", "Яблоко 🍎", "Морковь 🥕", "Клубника 🍓"]
const OUTFIT_NAMES := ["Голубой комбинезон", "Розовый костюм", "Зайчик", "Звёздочка"]

var camera: Camera3D
var baby: Node3D
var baby_head: Node3D
var baby_body: MeshInstance3D
var baby_collision: StaticBody3D
var left_arm: Node3D
var right_arm: Node3D
var left_leg: Node3D
var right_leg: Node3D
var eye_left: MeshInstance3D
var eye_right: MeshInstance3D
var mouth: MeshInstance3D
var eyelid_left: MeshInstance3D
var eyelid_right: MeshInstance3D
var room_root: Node3D
var room_decor: Array[Node3D] = []
var ui: CanvasLayer
var stats_label: Label
var speech_label: Label
var coins_label: Label
var overlay_panel: PanelContainer
var overlay_title: Label
var overlay_grid: GridContainer

var room_index := 0
var action := "idle"
var action_timer := 0.0
var blink_timer := 0.0
var blink_scale := 1.0
var mood := 100.0
var hunger := 85.0
var hygiene := 92.0
var energy := 90.0
var coins := 1200
var level := 1
var outfit := 0
var bubble := "Привет! Я твой малыш! 💗"
var overlay := ""
var food_object: Node3D
var food_tween: Tween

func _ready() -> void:
    _load_save()
    _make_world()
    _make_room()
    _make_baby()
    _make_ui()
    _switch_room(room_index)
    _refresh_ui()
    set_process(true)

func _process(delta: float) -> void:
    action_timer += delta
    blink_timer += delta
    if blink_timer > 3.5:
        blink_timer = 0.0
        blink_scale = 0.12
    elif blink_scale < 1.0:
        blink_scale = minf(1.0, blink_scale + delta * 8.0)

    if is_instance_valid(baby):
        var t := float(Time.get_ticks_msec()) / 1000.0
        baby.position.y = 0.02 + sin(t * 2.2) * 0.035
        baby.rotation.y = sin(t * 0.55) * 0.09
        baby_head.rotation.x = sin(t * 1.5) * 0.025
        # Idle breathing and subtle facial life
        baby_body.scale.y = 1.0 + sin(t * 2.4) * 0.012
        if is_instance_valid(eye_left) and is_instance_valid(eye_right):
            eye_left.scale.y = 0.20 * blink_scale
            eye_right.scale.y = 0.20 * blink_scale
        if is_instance_valid(mouth):
            mouth.scale.y = 0.07 + (0.035 if action == "food" else 0.0) + absf(sin(t * 2.0)) * 0.008
        if action == "play":
            baby.position.y += absf(sin(action_timer * 7.0)) * 0.20
            left_arm.rotation.z = sin(action_timer * 8.0) * 0.65
            right_arm.rotation.z = -sin(action_timer * 8.0) * 0.65
            left_leg.rotation.x = sin(action_timer * 8.0) * 0.38
            right_leg.rotation.x = -sin(action_timer * 8.0) * 0.38
        elif action == "sleep":
            baby_head.rotation.x = -0.22
            baby.rotation.z = 0.08
            left_arm.rotation.z = -0.22
            right_arm.rotation.z = 0.22
        elif action == "food":
            baby_head.rotation.x = sin(action_timer * 10.0) * 0.10
        elif action == "bath":
            baby.rotation.z = sin(action_timer * 12.0) * 0.025
        else:
            baby.rotation.z = lerpf(baby.rotation.z, 0.0, delta * 3.0)
            left_arm.rotation.z = lerpf(left_arm.rotation.z, 0.0, delta * 4.0)
            right_arm.rotation.z = lerpf(right_arm.rotation.z, 0.0, delta * 4.0)
            left_leg.rotation.x = lerpf(left_leg.rotation.x, 0.0, delta * 4.0)
            right_leg.rotation.x = lerpf(right_leg.rotation.x, 0.0, delta * 4.0)

    if action != "sleep":
        hunger = maxf(0.0, hunger - delta * 0.055)
        energy = maxf(0.0, energy - delta * 0.035)
        hygiene = maxf(0.0, hygiene - delta * 0.018)
    else:
        energy = minf(100.0, energy + delta * 3.5)

    if action_timer > 3.0 and action not in ["idle", "sleep"]:
        action = "idle"
        baby.rotation.z = 0.0

    _refresh_stats_only()

func _material(color: Color, roughness: float = 0.82) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.roughness = roughness
    return m

func _sphere(parent: Node3D, label: String, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
    var node := MeshInstance3D.new()
    node.name = label
    var mesh := SphereMesh.new()
    mesh.radius = 0.5
    mesh.height = 1.0
    node.mesh = mesh
    node.position = pos
    node.scale = size
    node.material_override = _material(color)
    parent.add_child(node)
    return node

func _box(parent: Node3D, label: String, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
    var node := MeshInstance3D.new()
    node.name = label
    var mesh := BoxMesh.new()
    mesh.size = size
    node.mesh = mesh
    node.position = pos
    node.material_override = _material(color)
    parent.add_child(node)
    return node

func _capsule(parent: Node3D, label: String, pos: Vector3, radius: float, height: float, color: Color) -> MeshInstance3D:
    var node := MeshInstance3D.new()
    node.name = label
    var mesh := CapsuleMesh.new()
    mesh.radius = radius
    mesh.height = height
    node.mesh = mesh
    node.position = pos
    node.material_override = _material(color)
    parent.add_child(node)
    return node

func _make_world() -> void:
    var world := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_SKY
    var sky := Sky.new()
    var sky_mat := ProceduralSkyMaterial.new()
    sky_mat.sky_top_color = Color("#54447F")
    sky_mat.sky_horizon_color = Color("#D8A8D9")
    sky_mat.ground_bottom_color = Color("#49365D")
    sky_mat.ground_horizon_color = Color("#C58BB5")
    sky.sky_material = sky_mat
    env.sky = sky
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color("#D9C8FF")
    env.ambient_light_energy = 0.8
    world.environment = env
    add_child(world)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48, -28, 0)
    sun.light_energy = 1.25
    sun.shadow_enabled = true
    add_child(sun)

    var fill := OmniLight3D.new()
    fill.position = Vector3(-2.8, 3.2, 2.0)
    fill.light_color = Color("#FFC9E8")
    fill.light_energy = 1.1
    fill.omni_range = 9.0
    add_child(fill)

    camera = Camera3D.new()
    camera.position = Vector3(0, 2.5, 8.2)
    camera.look_at(Vector3(0, 1.35, 0), Vector3.UP)
    camera.fov = 43.0
    add_child(camera)

func _make_room() -> void:
    room_root = Node3D.new()
    room_root.name = "Room"
    add_child(room_root)
    _box(room_root, "Floor", Vector3(0, -0.18, 0), Vector3(10, 0.35, 10), Color("#9A6D88"))
    _box(room_root, "Back wall", Vector3(0, 2.4, -3.1), Vector3(10, 5.2, 0.25), Color("#8C79B8"))
    _box(room_root, "Window glass", Vector3(-2.6, 2.7, -2.94), Vector3(1.8, 1.7, 0.08), Color("#A9DDF4"))
    _box(room_root, "Window frame vertical", Vector3(-2.6, 2.7, -2.86), Vector3(0.08, 1.8, 0.1), Color("#FFF0F5"))
    _box(room_root, "Window frame horizontal", Vector3(-2.6, 2.7, -2.86), Vector3(1.9, 0.08, 0.1), Color("#FFF0F5"))

    var bed := Node3D.new()
    bed.name = "Bed"
    room_root.add_child(bed)
    _box(bed, "Bed base", Vector3(2.45, 0.28, -1.65), Vector3(2.2, 0.55, 1.4), Color("#745A9E"))
    _box(bed, "Mattress", Vector3(2.45, 0.62, -1.65), Vector3(2.25, 0.22, 1.45), Color("#E7CDEB"))
    _box(bed, "Blanket", Vector3(2.45, 0.77, -1.05), Vector3(2.25, 0.12, 0.55), Color("#4C78B7"))
    _box(bed, "Pillow", Vector3(2.45, 0.78, -2.05), Vector3(0.8, 0.14, 0.55), Color("#FFF1F6"))
    room_decor.append(bed)

    var kitchen := Node3D.new()
    kitchen.name = "Kitchen"
    room_root.add_child(kitchen)
    _box(kitchen, "Counter", Vector3(-2.5, 0.75, -1.8), Vector3(2.2, 0.8, 0.8), Color("#E9B77E"))
    _box(kitchen, "Counter top", Vector3(-2.5, 1.18, -1.8), Vector3(2.3, 0.12, 0.9), Color("#FFF0D8"))
    _sphere(kitchen, "Fruit bowl", Vector3(-2.5, 1.35, -1.8), Vector3(0.65, 0.18, 0.45), Color("#E8A6B8"))
    room_decor.append(kitchen)

    var bathroom := Node3D.new()
    bathroom.name = "Bathroom"
    room_root.add_child(bathroom)
    _box(bathroom, "Bath tub", Vector3(2.35, 0.42, -1.6), Vector3(2.2, 0.7, 1.1), Color("#E8FBFF"))
    _box(bathroom, "Bath water", Vector3(2.35, 0.80, -1.6), Vector3(1.9, 0.06, 0.8), Color("#8EDAF1"))
    room_decor.append(bathroom)

    var bedroom := Node3D.new()
    bedroom.name = "Bedroom"
    room_root.add_child(bedroom)
    _box(bedroom, "Night rug", Vector3(0, 0.015, 0), Vector3(4.0, 0.04, 3.0), Color("#8065A8"))
    _sphere(bedroom, "Moon lamp", Vector3(-2.3, 1.5, -1.4), Vector3(0.45, 0.45, 0.45), Color("#FFE6A5"))
    room_decor.append(bedroom)

    var teddy := Node3D.new()
    teddy.name = "Teddy bear"
    room_root.add_child(teddy)
    _sphere(teddy, "Teddy body", Vector3(-2.3, 0.35, -1.1), Vector3(0.55, 0.55, 0.45), Color("#A97852"))
    _sphere(teddy, "Teddy head", Vector3(-2.3, 0.78, -1.1), Vector3(0.48, 0.48, 0.42), Color("#B98760"))
    _sphere(teddy, "Teddy ear left", Vector3(-2.58, 1.0, -1.1), Vector3(0.2, 0.2, 0.2), Color("#A97852"))
    _sphere(teddy, "Teddy ear right", Vector3(-2.02, 1.0, -1.1), Vector3(0.2, 0.2, 0.2), Color("#A97852"))

func _make_baby() -> void:
    baby = Node3D.new()
    baby.name = "Baby"
    add_child(baby)

    var body_group := Node3D.new()
    body_group.position = Vector3(0, 0.70, 0)
    baby.add_child(body_group)
    baby_body = _sphere(body_group, "Body", Vector3(0, 0, 0), Vector3(1.0, 1.12, 0.68), Color("#F5C4A9"))
    _sphere(body_group, "Pink outfit", Vector3(0, -0.12, -0.025), Vector3(1.07, 1.0, 0.72), Color("#D85D98"))
    _sphere(body_group, "Bib", Vector3(0, 0.30, -0.39), Vector3(0.48, 0.38, 0.08), Color("#F7E7D5"))

    baby_head = Node3D.new()
    baby_head.position = Vector3(0, 1.75, 0)
    baby.add_child(baby_head)
    _sphere(baby_head, "Head", Vector3.ZERO, Vector3(1.34, 1.27, 1.04), Color("#F7CDB4"))
    _sphere(baby_head, "Ear left", Vector3(-0.66, -0.04, 0), Vector3(0.29, 0.40, 0.25), Color("#F2B99E"))
    _sphere(baby_head, "Ear right", Vector3(0.66, -0.04, 0), Vector3(0.29, 0.40, 0.25), Color("#F2B99E"))
    eye_left = _sphere(baby_head, "Eye left", Vector3(-0.25, 0.12, -0.48), Vector3(0.15, 0.20, 0.075), Color("#536B7D"))
    eye_right = _sphere(baby_head, "Eye right", Vector3(0.25, 0.12, -0.48), Vector3(0.15, 0.20, 0.075), Color("#536B7D"))
    _sphere(baby_head, "Eye shine left", Vector3(-0.28, 0.19, -0.545), Vector3(0.045, 0.055, 0.025), Color.WHITE)
    _sphere(baby_head, "Eye shine right", Vector3(0.22, 0.19, -0.545), Vector3(0.045, 0.055, 0.025), Color.WHITE)
    _sphere(baby_head, "Nose", Vector3(0, -0.08, -0.53), Vector3(0.12, 0.085, 0.07), Color("#E99F8D"))
    mouth = _sphere(baby_head, "Smile", Vector3(0, -0.28, -0.49), Vector3(0.20, 0.07, 0.045), Color("#9B5361"))
    _sphere(baby_head, "Cheek left", Vector3(-0.43, -0.16, -0.44), Vector3(0.16, 0.09, 0.035), Color("#F19B9D"))
    _sphere(baby_head, "Cheek right", Vector3(0.43, -0.16, -0.44), Vector3(0.16, 0.09, 0.035), Color("#F19B9D"))
    _sphere(baby_head, "Hair cap", Vector3(0, 0.54, 0.05), Vector3(0.83, 0.34, 0.75), Color("#D8B477"))
    for i in range(5):
        _sphere(baby_head, "Hair tuft", Vector3(-0.38 + i * 0.19, 0.72 + sin(float(i)) * 0.05, 0.0), Vector3(0.22, 0.20, 0.25), Color("#D8B477"))

    # Shoulder pivots: arms swing from the shoulder instead of rotating as loose props.
    left_arm = Node3D.new()
    left_arm.name = "LeftShoulder_Joint"
    left_arm.position = Vector3(-0.48, 1.0, 0)
    baby.add_child(left_arm)
    _capsule(left_arm, "Upper arm", Vector3(-0.16, -0.20, -0.02), 0.16, 0.58, Color("#F5C4A9"))
    _sphere(left_arm, "Palm", Vector3(-0.17, -0.48, -0.05), Vector3(0.25, 0.20, 0.22), Color("#F5C4A9"))
    for finger in range(4):
        _capsule(left_arm, "Finger_%d" % finger, Vector3(-0.27 + finger * 0.065, -0.60, -0.08), 0.035, 0.13, Color("#F5C4A9"))

    right_arm = Node3D.new()
    right_arm.name = "RightShoulder_Joint"
    right_arm.position = Vector3(0.48, 1.0, 0)
    baby.add_child(right_arm)
    _capsule(right_arm, "Upper arm", Vector3(0.16, -0.20, -0.02), 0.16, 0.58, Color("#F5C4A9"))
    _sphere(right_arm, "Palm", Vector3(0.17, -0.48, -0.05), Vector3(0.25, 0.20, 0.22), Color("#F5C4A9"))
    for finger in range(4):
        _capsule(right_arm, "Finger_%d" % finger, Vector3(0.27 - finger * 0.065, -0.60, -0.08), 0.035, 0.13, Color("#F5C4A9"))

    # Hip pivots allow separate leg kicks and a seated pose.
    left_leg = Node3D.new()
    left_leg.name = "LeftHip_Joint"
    left_leg.position = Vector3(-0.27, 0.28, 0.02)
    baby.add_child(left_leg)
    _capsule(left_leg, "Left leg", Vector3(0, -0.20, 0), 0.19, 0.56, Color("#D85D98"))
    _sphere(left_leg, "Left foot", Vector3(0, -0.46, -0.16), Vector3(0.38, 0.19, 0.43), Color("#F5C4A9"))

    right_leg = Node3D.new()
    right_leg.name = "RightHip_Joint"
    right_leg.position = Vector3(0.27, 0.28, 0.02)
    baby.add_child(right_leg)
    _capsule(right_leg, "Right leg", Vector3(0, -0.20, 0), 0.19, 0.56, Color("#D85D98"))
    _sphere(right_leg, "Right foot", Vector3(0, -0.46, -0.16), Vector3(0.38, 0.19, 0.43), Color("#F5C4A9"))

    baby_collision = StaticBody3D.new()
    baby_collision.name = "BabyTouchCollider"
    baby_collision.input_ray_pickable = true
    baby_collision.add_to_group("baby")
    var shape_node := CollisionShape3D.new()
    var shape := SphereShape3D.new()
    shape.radius = 1.25
    shape_node.shape = shape
    shape_node.position = Vector3(0, 1.3, 0)
    baby_collision.add_child(shape_node)
    baby.add_child(baby_collision)

func _make_ui() -> void:
    ui = CanvasLayer.new()
    add_child(ui)
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    ui.add_child(root)

    var top := PanelContainer.new()
    top.position = Vector2(12, 12)
    top.size = Vector2(696, 68)
    root.add_child(top)
    var top_row := HBoxContainer.new()
    top.add_child(top_row)
    var title := Label.new()
    title.text = "  МОЙ МАЛЫШ 3D"
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    title.add_theme_font_size_override("font_size", 25)
    top_row.add_child(title)
    coins_label = Label.new()
    coins_label.add_theme_font_size_override("font_size", 22)
    top_row.add_child(coins_label)

    speech_label = Label.new()
    speech_label.position = Vector2(25, 95)
    speech_label.size = Vector2(670, 50)
    speech_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    speech_label.add_theme_font_size_override("font_size", 20)
    speech_label.add_theme_color_override("font_color", Color("#493176"))
    root.add_child(speech_label)

    var stats := PanelContainer.new()
    stats.position = Vector2(12, 160)
    stats.size = Vector2(250, 190)
    root.add_child(stats)
    var stat_box := VBoxContainer.new()
    stats.add_child(stat_box)
    stats_label = Label.new()
    stats_label.add_theme_font_size_override("font_size", 17)
    stat_box.add_child(stats_label)

    var side := VBoxContainer.new()
    side.position = Vector2(520, 160)
    side.size = Vector2(188, 240)
    side.add_theme_constant_override("separation", 8)
    root.add_child(side)
    _button(side, "👕 Гардероб", "wardrobe")
    _button(side, "🛍 Магазин", "shop")
    _button(side, "🎁 Подарки", "gift")
    _button(side, "🪑 Мебель", "furniture")

    var care := GridContainer.new()
    care.columns = 3
    care.position = Vector2(10, 930)
    care.size = Vector2(700, 160)
    care.add_theme_constant_override("h_separation", 8)
    care.add_theme_constant_override("v_separation", 8)
    root.add_child(care)
    _button(care, "🍓 Кормить", "food")
    _button(care, "🛁 Купать", "bath")
    _button(care, "🌙 Спать", "sleep")
    _button(care, "🧸 Играть", "play")
    _button(care, "🚽 Горшок", "potty")
    _button(care, "🎤 Голос", "talk")

    var rooms := HBoxContainer.new()
    rooms.position = Vector2(8, 1110)
    rooms.size = Vector2(704, 58)
    root.add_child(rooms)
    for i in range(4):
        var b := Button.new()
        b.text = ROOM_NAMES[i]
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b.pressed.connect(_switch_room.bind(i))
        rooms.add_child(b)

    overlay_panel = PanelContainer.new()
    overlay_panel.visible = false
    overlay_panel.set_anchors_preset(Control.PRESET_CENTER)
    overlay_panel.position = Vector2(-270, -230)
    overlay_panel.size = Vector2(540, 460)
    root.add_child(overlay_panel)
    var overlay_box := VBoxContainer.new()
    overlay_panel.add_child(overlay_box)
    overlay_title = Label.new()
    overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    overlay_title.add_theme_font_size_override("font_size", 25)
    overlay_box.add_child(overlay_title)
    overlay_grid = GridContainer.new()
    overlay_grid.columns = 2
    overlay_box.add_child(overlay_grid)
    var close := Button.new()
    close.text = "Закрыть"
    close.pressed.connect(_close_overlay)
    overlay_box.add_child(close)

func _button(parent: Node, title: String, id: String) -> void:
    var b := Button.new()
    b.text = title
    b.custom_minimum_size = Vector2(0, 48)
    b.add_theme_font_size_override("font_size", 17)
    b.pressed.connect(_on_button.bind(id))
    parent.add_child(b)

func _refresh_ui() -> void:
    if not is_instance_valid(ui):
        return
    coins_label.text = "🪙 %d   ⭐ %d  " % [coins, level]
    speech_label.text = bubble
    stats_label.text = "😊 Настроение: %d%%\\n🍎 Сытость: %d%%\\n🫧 Чистота: %d%%\\n⚡ Энергия: %d%%" % [int(mood), int(hunger), int(hygiene), int(energy)]
    overlay_panel.visible = overlay != ""
    if overlay == "":
        return
    var titles := {"food":"Выбери еду", "wardrobe":"Гардероб малыша", "shop":"Магазин", "gift":"Подарки", "furniture":"Мебель"}
    overlay_title.text = titles.get(overlay, "Малыш")
    for child in overlay_grid.get_children():
        child.queue_free()
    var items: Array = []
    match overlay:
        "food": items = FOOD_NAMES
        "wardrobe": items = OUTFIT_NAMES
        "shop": items = ["Мишка — 80 🪙", "Бантик — 50 🪙", "Игрушка — 60 🪙", "Ночник — 90 🪙"]
        "gift": items = ["Подарок дня 🎁", "+50 монет 🪙"]
        "furniture": items = ["Кроватка — 120 🪙", "Обои — 100 🪙", "Игрушки — 80 🪙", "Ночник — 90 🪙"]
    for i in range(items.size()):
        var b := Button.new()
        b.text = str(items[i])
        b.custom_minimum_size = Vector2(205, 58)
        b.pressed.connect(_choose_overlay.bind(i))
        overlay_grid.add_child(b)

func _refresh_stats_only() -> void:
    if is_instance_valid(stats_label):
        stats_label.text = "😊 Настроение: %d%%\\n🍎 Сытость: %d%%\\n🫧 Чистота: %d%%\\n⚡ Энергия: %d%%" % [int(mood), int(hunger), int(hygiene), int(energy)]
    if is_instance_valid(coins_label):
        coins_label.text = "🪙 %d   ⭐ %d  " % [coins, level]

func _on_button(id: String) -> void:
    action_timer = 0.0
    match id:
        "food":
            overlay = "food"
            bubble = "Что будем кушать? 🍎"
        "bath":
            _switch_room(2)
            hygiene = minf(100.0, hygiene + 24.0)
            action = "bath"
            bubble = "Буль-буль! Как приятно! 🫧"
        "sleep":
            _switch_room(3)
            action = "sleep"
            bubble = "Спокойной ночи, малыш… 🌙"
        "play":
            mood = minf(100.0, mood + 18.0)
            energy = maxf(0.0, energy - 12.0)
            hunger = maxf(0.0, hunger - 6.0)
            coins += 8
            action = "play"
            bubble = "Ура! Давай ещё! 🎈"
        "potty":
            hygiene = minf(100.0, hygiene + 4.0)
            bubble = "Всё получилось! ⭐"
        "talk":
            bubble = "Я слушаю тебя! 💗"
            _speak("Привет! Я твой малыш!")
        "wardrobe", "shop", "gift", "furniture":
            overlay = id
    _refresh_ui()
    _save_game()

func _choose_overlay(i: int) -> void:
    match overlay:
        "food":
            hunger = minf(100.0, hunger + [14.0, 16.0, 10.0, 20.0][i])
            mood = minf(100.0, mood + 3.0)
            coins += 2
            action = "food"
            action_timer = 0.0
            bubble = "Ням-ням! Очень вкусно! 😋"
            _spawn_food()
            _speak("Ням-ням!")
        "wardrobe":
            outfit = i
            var colors := [Color("#D85D98"), Color("#D977A8"), Color("#69A66A"), Color("#E0B64B")]
            baby_body.material_override = _material(colors[i])
            bubble = "Мне очень идёт этот наряд! 💗"
        "shop":
            var costs := [80, 50, 60, 90]
            if coins >= costs[i]:
                coins -= costs[i]
                bubble = "Покупка сделана! 🎉"
            else:
                bubble = "Пока не хватает монеток"
        "gift":
            coins += 50 if i == 1 else 25
            mood = minf(100.0, mood + 5.0)
            bubble = "Ура! Спасибо за подарок! 🎁"
        "furniture":
            var costs := [120, 100, 80, 90]
            if coins >= costs[i]:
                coins -= costs[i]
                bubble = "Комната становится уютнее! 🏠"
            else:
                bubble = "Пока не хватает монеток"
    overlay = ""
    level = 1 + int(coins / 500)
    _refresh_ui()
    _save_game()

func _spawn_food() -> void:
    if is_instance_valid(food_object):
        food_object.queue_free()
    food_object = Node3D.new()
    food_object.position = Vector3(0, 1.15, 1.0)
    add_child(food_object)
    var snack := MeshInstance3D.new()
    var mesh := SphereMesh.new()
    mesh.radius = 0.16
    mesh.height = 0.32
    snack.mesh = mesh
    snack.material_override = _material(Color("#E9A64C"))
    food_object.add_child(snack)
    var tw := create_tween()
    tw.tween_property(food_object, "position", Vector3(0, 2.0, 0.0), 0.65)
    tw.tween_interval(0.3)
    tw.tween_callback(func():
        if is_instance_valid(food_object):
            food_object.queue_free()
    )

func _switch_room(i: int) -> void:
    room_index = i
    for j in range(room_decor.size()):
        room_decor[j].visible = (j == i - 1) if i > 0 else false
    var wall_colors := [Color("#8C79B8"), Color("#D9A56F"), Color("#8BC9DC"), Color("#555078")]
    var wall := room_root.get_node_or_null("Back wall") as MeshInstance3D
    if wall:
        wall.material_override = _material(wall_colors[i])
    bubble = "Мы в комнате: " + ROOM_NAMES[i]
    if i == 2:
        action = "bath"
    elif i == 3:
        action = "sleep"
    else:
        action = "idle"
    action_timer = 0.0
    _refresh_ui()

func _close_overlay() -> void:
    overlay = ""
    _refresh_ui()

func _unhandled_input(event: InputEvent) -> void:
    if overlay != "":
        return
    if event is InputEventScreenTouch and event.pressed:
        _touch_world(event.position)
    elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        _touch_world(event.position)

func _touch_world(screen_pos: Vector2) -> void:
    var from := camera.project_ray_origin(screen_pos)
    var to := from + camera.project_ray_normal(screen_pos) * 100.0
    var query := PhysicsRayQueryParameters3D.create(from, to)
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    if not hit.is_empty() and hit.collider.is_in_group("baby"):
        mood = minf(100.0, mood + 3.0)
        action = "play"
        action_timer = 0.0
        bubble = "Хи-хи! Щекотно! 💗"
        _speak("Хи-хи! Щекотно!")
        _refresh_ui()

func _speak(words: String) -> void:
    if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
        DisplayServer.tts_speak(words, "ru")

func _save_game() -> void:
    var cfg := ConfigFile.new()
    cfg.set_value("pet", "mood", mood)
    cfg.set_value("pet", "hunger", hunger)
    cfg.set_value("pet", "hygiene", hygiene)
    cfg.set_value("pet", "energy", energy)
    cfg.set_value("pet", "coins", coins)
    cfg.set_value("pet", "level", level)
    cfg.set_value("pet", "room", room_index)
    cfg.set_value("pet", "outfit", outfit)
    cfg.save(SAVE_PATH)

func _load_save() -> void:
    var cfg := ConfigFile.new()
    if cfg.load(SAVE_PATH) == OK:
        mood = cfg.get_value("pet", "mood", mood)
        hunger = cfg.get_value("pet", "hunger", hunger)
        hygiene = cfg.get_value("pet", "hygiene", hygiene)
        energy = cfg.get_value("pet", "energy", energy)
        coins = cfg.get_value("pet", "coins", coins)
        level = cfg.get_value("pet", "level", level)
        room_index = cfg.get_value("pet", "room", room_index)
        outfit = cfg.get_value("pet", "outfit", outfit)
