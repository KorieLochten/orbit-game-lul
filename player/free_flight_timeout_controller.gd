class_name FreeFlightTimeoutController
extends AudioStreamPlayer

@export_range(0.1, 30.0, 0.1, "or_greater") var free_flight_seconds: float = 3.0

var elapsed_seconds: float = 0.0

var _player: Player
var _warning_active: bool = false

func setup(player: Player) -> void:
	_player = player
	_player.well_controller.well_entered.connect(_on_well_entered)
	finished.connect(_on_sound_finished)
	reset()

func reset() -> void:
	elapsed_seconds = 0.0
	_warning_active = false
	stop()

func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player) or _player.is_dead:
		return
	if _player.well_controller.is_inside_any_well():
		if elapsed_seconds > 0.0 or _warning_active:
			reset()
		return
	if _player.flight_controller.flight_state != FlightController.FlightState.FREE_FLIGHT or _warning_active:
		return
	elapsed_seconds += delta
	if elapsed_seconds < free_flight_seconds:
		return
	_warning_active = true
	if stream == null:
		_player.die(Vector2.ZERO, Player.DeathCause.FREE_FLIGHT_TIMEOUT)
	else:
		play()

func _on_well_entered(_well: GravityWell) -> void:
	reset()

func _on_sound_finished() -> void:
	if _warning_active and is_instance_valid(_player) and not _player.is_dead:
		_player.die(Vector2.ZERO, Player.DeathCause.FREE_FLIGHT_TIMEOUT)
