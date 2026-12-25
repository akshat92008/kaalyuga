extends Node

# Generate short original noise transients and damped resonances once.
var sounds={}
var rack=[]
var cursor:=0
func _ready():
	if DisplayServer.get_name()=="headless":return
	var rng=RandomNumberGenerator.new()
	rng.seed=743
	for key in ["bell","air","cleave","iron","flesh","guard","dust","hall","drum"]:
		var wave=AudioStreamWAV.new()
		wave.mix_rate=24000
		wave.format=AudioStreamWAV.FORMAT_16_BITS
		var n=144000 if key=="hall" else 18000
		var data=PackedByteArray()
		data.resize(2*n)
		var lo=0.
		var mid=0.
		for i in n:
			var t=i/24000.
			var x=rng.randf_range(-1.,1.)
			lo=lerpf(lo,x,.033)
			mid=lerpf(mid,x,.25)
			var v=0.
			match key:
				"air","cleave":v=(mid+lo*3.)*exp(-pow((t-.096)/.067,2))
				"iron":v=(sin(3700*t)+sin(6213*t))*.24*exp(-18*t)+mid*exp(-28*t)
				"flesh","drum":v=(sin(380*t+6.*sin(41.*t))*.75+mid)*exp(-13*t)
				"bell":v=(sin(1560*t)+.6*sin(3270*t)+.3*sin(4550*t))*.36*exp(-4*t)
				"guard":v=(sin(8612*t)+sin(12980*t)+sin(17211*t))*.23*exp(-6*t)+x*exp(-85*t)
				"dust":v=mid*1.6*exp(-12*t)
				"hall":v=(lo*.6+sin(TAU*46*t)*.027)*sin(PI*i/n)
			data.encode_s16(i*2,int(clampf(v,-1.,1.)*30000))
		wave.data=data
		if key=="hall":
			wave.loop_mode=AudioStreamWAV.LOOP_FORWARD
			wave.loop_end=n
		sounds[key]=wave
	for i in 11:
		var a=AudioStreamPlayer.new()
		add_child(a)
		rack.append(a)
	rack[10].stream=sounds.hall
	rack[10].volume_db=-14
	rack[10].play()

func cue(key,pitch:=1.):
	if rack.is_empty():return
	var p=rack[cursor]
	cursor=(cursor+1)%10
	p.stream=sounds[key]
	p.volume_db=-8
	p.pitch_scale=pitch*randf_range(.96,1.04)
	p.play()
