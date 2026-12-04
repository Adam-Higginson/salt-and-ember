@tool
class_name SePickerItem
extends RefCounted
## One thing a [SePicker] offers.

var id: String
var label: String
## The heading it goes under, or "".
var group: String
## Small text at the side, such as the real id.
var detail: String


func _init(item_id: String, item_label: String, item_group: String = "",
		item_detail: String = "") -> void:
	id = item_id
	label = item_label
	group = item_group
	detail = item_detail
