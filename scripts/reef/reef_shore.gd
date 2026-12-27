class_name ReefShore
extends ShoreGuard
## The shore of a sea you can swim in (#1143): it keeps the splashes, the wakes and the
## climbing onto low ledges, and stops nobody from walking into the water.


func _physics_process(delta: float) -> void:
	_update_wake(delta)


func is_safe(_spot: Vector3) -> bool:
	return true


func guard_motion(flat: Vector3, _seconds: float, _delta: float) -> Vector3:
	return flat


func supported(_spot: Vector3) -> bool:
	return true
