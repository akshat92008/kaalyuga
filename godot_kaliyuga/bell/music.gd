extends Node
var duck=false
var layers=[]
var selected=-1
func _ready():
	if DisplayServer.get_name()=="headless":return
	for i in 5:
		var player=AudioStreamPlayer.new()
		add_child(player)
		var path="res://bell/audio/cue%d.wav"%i
		if ResourceLoader.exists(path):
			player.stream=load(path)
			player.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
			player.stream.loop_end=int(player.stream.get_length()*player.stream.mix_rate)
		player.volume_db=-65.
		layers.append(player)
func change(i):
	selected=i
	if i>=0 and layers.size()>i and layers[i].stream and not layers[i].playing:layers[i].play()
func _process(dt):
	for i in layers.size():
		var p=layers[i]
		var v=(-13. if duck else -7.) if selected==i else -65.
		p.volume_db=move_toward(p.volume_db,v,dt*28.)
		if selected!=i and p.volume_db<=-64. and p.playing:p.stop()
