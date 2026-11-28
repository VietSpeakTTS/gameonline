extends Area2D
## Weapon / item pickup: drops from the sky, bobs on the street, blinks then expires.

var kind := "item"  # "weapon" or "item"
var id := "heal"
var _t := 0.0
var _landed := false
var _vy := 0.0
var sprite: Sprite2D
const LIFE := 12.0


func setup(k: String, item_id: String, x: float) -> void:
	kind = k
	id = item_id
	position = Vector2(x, -80)


func _ready() -> void:
	monitorable = false
	collision_layer = 0
	collision_mask = Hurtbox.LAYER_HERO
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 60.0
	cs.shape = c
	cs.position = Vector2(0, -60)
	add_child(cs)
	sprite = Sprite2D.new()
	var p := "res://assets/%s/%s.png" % ["weapons" if kind == "weapon" else "items", id]
	sprite.texture = load(p) if ResourceLoader.exists(p) else VFXManager.square_tex
	sprite.scale = Vector2(3, 3)
	sprite.position = Vector2(0, -70)
	add_child(sprite)
	z_index = 8


func _physics_process(delta: float) -> void:
	_t += delta
	if not _landed:
		_vy = minf(_vy + 1800.0 * delta, 900.0)
		position.y += _vy * delta
		if position.y >= GameManager.GROUND_Y:
			position.y = GameManager.GROUND_Y
			_landed = true
			VFXManager.burst(global_position, "dust", 0.5)
			AudioManager.play_sfx("land", -10.0)
	sprite.position.y = -70.0 + sin(_t * 4.0) * 8.0
	sprite.rotation = sin(_t * 2.0) * 0.08
	if _t > LIFE - 3.0:
		sprite.visible = int(_t * 10.0) % 2 == 0
	if _t > LIFE:
		queue_free()
		return
	for a in get_overlapping_areas():
		if a is Hurtbox and (a as Hurtbox).team == "hero":
			_collect((a as Hurtbox).entity)
			return
	queue_redraw()


func _collect(hero: Node) -> void:
	if hero == null:
		return
	var b = GameManager.battle
	if kind == "weapon":
		hero.pickup_weapon(id)
		VFXManager.text_pop(global_position + Vector2(0, -170), str(GameManager.weapons[id].name), Color(1, 0.9, 0.4), 40)
	else:
		if id == "score":
			if b:
				b.add_score(int(GameManager.items.score.value), global_position + Vector2(0, -120))
			AudioManager.play_sfx("pickup")
		else:
			hero.apply_item(id)
		VFXManager.text_pop(global_position + Vector2(0, -170), str(GameManager.items[id].name), Color(0.6, 1, 0.6), 38)
	VFXManager.ring(global_position + Vector2(0, -70), Color(3, 2.6, 0.8), 160, 0.35, 8)
	VFXManager.burst(global_position + Vector2(0, -70), "gold", 0.8)
	queue_free()


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_t * 6.0)
	draw_set_transform(Vector2(0, 0), 0.0, Vector2(1.0, 0.25))
	draw_circle(Vector2.ZERO, 50.0, Color(0, 0, 0, 0.3))
	draw_arc(Vector2.ZERO, 56.0 + pulse * 6.0, 0.0, TAU, 32, Color(2.5, 2.0, 0.6, 0.5 + 0.3 * pulse), 4.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not _landed:
		draw_line(Vector2(-40, -150), Vector2(0, -95), Color(1, 1, 1, 0.6), 2.0)
		draw_line(Vector2(40, -150), Vector2(0, -95), Color(1, 1, 1, 0.6), 2.0)
		draw_arc(Vector2(0, -150), 46.0, PI, TAU, 16, Color(1, 0.3, 0.3), 8.0)
