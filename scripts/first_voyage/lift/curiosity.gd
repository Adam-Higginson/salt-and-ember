extends RefCounted
## Direct the VRoid shapes independently. The twins notice things a beat apart.
var face: MeshInstance3D
var keys: Dictionary[StringName,int] = {}


func bind(actor: CharacterModel) -> void:
	var idle := actor.get_node_or_null(^"Face")
	if idle:
		idle.set_process(false)
	for node: Node in actor.find_children("*","MeshInstance3D",true,false):
		var part := node as MeshInstance3D
		if part.get_blend_shape_count() < 1 or part.find_blend_shape_by_name("Fcl_EYE_Close") < 0:
			continue
		face = part
		for shape: StringName in [&"BRW_Surprised",&"BRW_Sorrow",&"EYE_Close",&"EYE_Surprised",
				&"EYE_Fun",&"MTH_A",&"MTH_O",&"MTH_Fun",&"MTH_Close",&"MTH_Down"]:
			keys[shape] = part.find_blend_shape_by_name("Fcl_" + String(shape))
		return


func _shape(key: StringName, weight: float) -> void:
	if keys[key] >= 0:
		face.set_blend_shape_value(keys[key],clampf(weight,0.,1.))


func _pulse(t: float, a: float, b: float, length: float) -> float:
	return smoothstep(a,b,t)*(1.-smoothstep(b,b+length,t))


func play(seconds: float, watching: bool, reading: float = 0.) -> void:
	if not face:
		return
	var t := seconds - (.19 if watching else 0.)
	var blink := 0.
	var beats := [-4.18,-.48,2.88,6.22,10.9,14.1] if watching else [-3.21,-1.4,2.57,5.88,9.5,12.22]
	for at: float in beats:
		blink = maxf(blink,_pulse(seconds,at,at+.067,.116))
	var pull := _pulse(t,1.7,2.82,.64)
	var wonder := _pulse(t,2.95,3.55,2.66) + _pulse(t,6.96,8.74,2.1)
	var study := _pulse(t,-6.,-3.25,3.14) + _pulse(t,5.2,6.73,1.45)
	if reading > 0.:
		var cycle := fmod(reading + (1.4 if watching else 0.), 3.95)
		blink = maxf(blink, _pulse(cycle,2.5,2.567,.116))
	var wick := _pulse(t,7.1,8.28,3.88) if watching else 0.
	var smile := _pulse(t,8.95,10.6,3.9) * (1.-wick)
	_shape(&"MTH_Close",.38*(1.-wonder)*(1.-smile))
	_shape(&"MTH_Down",.45*(1.-smile))
	_shape(&"EYE_Close",blink)
	_shape(&"BRW_Surprised",.17+.46*study+.57*wonder)
	_shape(&"BRW_Sorrow",.42*pull+.16*study+.32*wick)
	_shape(&"EYE_Surprised",(.08+.24*study+.52*wonder)*(1.-blink))
	_shape(&"EYE_Fun",(.28*pull+.2*smile)*(1.-blink))
	_shape(&"MTH_O",(.035*study+.17*wonder)* (1.32 if watching else .85))
	_shape(&"MTH_A",.016+.02*pull+.08*wonder)
	_shape(&"MTH_Fun",smile*(.54 if watching else .29))
