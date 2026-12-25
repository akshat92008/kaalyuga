extends SceneTree
func _initialize():
	call_deferred("exercise")
func exercise():
	var g=load("res://bell/Sanctum.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	g.set_process(false)
	g.begin(3)
	g.state="fight"
	g.hero.position=g.boss.position+Vector3.BACK
	for i in 16:
		g.blood_lock=0.
		g.bleed(g.boss)
		g.hazards(2.1)
	assert(g.copies()==2 and g.pool.is_empty())
	g.fire()
	for a in g.foes:
		if a.role==5:assert(a.life<=0)
	g.hero.inv=.2
	g.incoming(g.boss)
	assert(g.hero.life==300.)
	g.hero.inv=0.
	g.hero.mode="parry"
	g.hero.age=.16
	g.incoming(g.boss)
	assert(g.parries==1 and g.hero.life==300.)
	g.hero.inv=0.
	g.hero.age=.18
	g.incoming(g.boss)
	assert(g.hero.life==276.)
	g.harm(g.boss,12000.,0.,false)
	assert(g.phase_due and g.boss.life==5100.)
	print("PASS clone cap, burn, invulnerability, early and late guard, phase gate")
	quit()
