class_name Hitbox
extends Area2D
## Short-lived damage area. Hits each enemy hurtbox once (or every
## `multi_interval` physics frames). Reports landed damage to `owner_entity`.
##
## hit dictionary keys: damage, dir (+1/-1), knockback (Vector2, x forward),
## hitstun, hitstop, knockdown, element, crit (bool, set by attacker), slow,
## poise, sfx, fx

var team := "hero"
var hit: Dictionary = {}
var life := 6
var multi_interval := 0
var owner_entity: Node = null
var _hits: Dictionary = {}


static func spawn(parent: Node2D, owner_node: Node, team_name: String, rect: Rect2, hit_data: Dictionary,
		frames := 6, interval := 0) -> Hitbox:
	var hb := Hitbox.new()
	hb.team = team_name
	hb.hit = hit_data
	hb.life = frames
	hb.multi_interval = interval
	hb.owner_entity = owner_node
	hb.monitorable = false
	hb.collision_layer = 0
	hb.collision_mask = Hurtbox.LAYER_ENEMY if team_name == "hero" else Hurtbox.LAYER_HERO
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = rect.size
	cs.shape = r
	cs.position = rect.get_center()
	hb.add_child(cs)
	parent.add_child(hb)
	return hb


func _physics_process(_delta: float) -> void:
	var f := Engine.get_physics_frames()
	for a in get_overlapping_areas():
		if not (a is Hurtbox):
			continue
		var hurt := a as Hurtbox
		if hurt.team == team or not hurt.enabled:
			continue
		var id := hurt.get_instance_id()
		if _hits.has(id) and (multi_interval <= 0 or f - int(_hits[id]) < multi_interval):
			continue
		_hits[id] = f
		var dealt := hurt.receive(hit, self)
		if dealt > 0.0 and is_instance_valid(owner_entity) and owner_entity.has_method("on_hit_landed"):
			owner_entity.on_hit_landed(dealt, hit, hurt.entity)
	life -= 1
	if life <= 0:
		queue_free()
