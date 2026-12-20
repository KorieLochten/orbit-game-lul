@tool
extends Line2D



func _ready() -> void:
	await owner.ready
	
	var well: GravityWell = get_parent() as GravityWell
	
	points = well.points
	
	
	pass
