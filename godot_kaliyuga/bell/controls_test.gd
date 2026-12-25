extends SceneTree

var game
func _initialize():
	call_deferred("test")

func key(k):
	var ev=InputEventKey.new()
	ev.keycode=k
	ev.pressed=true
	game._input(ev)

func ticks(n):
	for i in n:game._physics_process(1./60.)

func test():
	game=load("res://bell/Sanctum.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	assert(not game.auto_test)
	key(KEY_ESCAPE)
	ticks(12)
	assert(game.elapsed==0.)
	key(KEY_ESCAPE)
	while game.state=="film":key(KEY_ENTER)
	assert(game.state=="fight")
	var p=game.hero.position
	Input.action_press("move_up")
	ticks(6)
	Input.action_release("move_up")
	assert(p.distance_to(game.hero.position)>.5)
	key(KEY_SPACE)
	ticks(1)
	assert(game.hero.mode=="dash" and game.hero.inv>.19)
	ticks(21)
	key(KEY_F)
	ticks(1)
	assert(game.hero.mode=="parry")
	game.state="seek"
	ticks(26)
	for i in 3:
		key(KEY_J)
		ticks(1)
		assert(game.hero.mode=="light" and game.combo==i+1)
		ticks(35)
	Input.action_press("heavy_attack")
	game.push("charge")
	ticks(52)
	Input.action_release("heavy_attack")
	ticks(1)
	assert(game.hero.mode=="heavy" and game.power>.9)
	print("PASS pause, dialogue advance, movement, evade, deflect, J chain, charged release")
	quit()
