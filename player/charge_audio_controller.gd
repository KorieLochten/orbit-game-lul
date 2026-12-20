class_name ChargeAudioController
extends AudioStreamPlayer

@export_range(0.5, 2.0, 0.05) var start_pitch: float = 0.85
@export_range(0.5, 2.0, 0.05) var full_pitch: float = 1.25
@export_range(-40.0, 0.0, 1.0) var start_volume_db: float = -18.0
@export_range(-40.0, 0.0, 1.0) var full_volume_db: float = -9.0
@export_range(0.0, 0.5, 0.01) var stop_fade_time: float = 0.12

var _player: Player
var _flight: FlightController
var _stop_tween: Tween

func setup(player: Player, flight: FlightController) -> void:
	_player = player
	_flight = flight
	_flight.flight_state_updated.connect(_on_flight_state_updated)
	_player.died.connect(_on_player_died)
	_on_flight_state_updated(_flight.flight_state)

func _process(delta: float) -> void:
	if not is_instance_valid(_flight) or not is_instance_valid(_player):
		return
	if _player.is_dead or _flight.flight_state != FlightController.FlightState.CHARGING:
		return
	var charge: float = _flight.get_charge_fraction()
	var step: float = clampf(8.0 * delta, 0.0, 1.0)
	pitch_scale = lerpf(pitch_scale, lerpf(start_pitch, full_pitch, charge), step)
	volume_db = lerpf(volume_db, lerpf(start_volume_db, full_volume_db, charge), step)

func _on_flight_state_updated(state: FlightController.FlightState) -> void:
	if state != FlightController.FlightState.CHARGING or _player.is_dead:
		_stop_charge_sound()
		return
	if _stop_tween != null and _stop_tween.is_running():
		_stop_tween.kill()
	if stream == null:
		return
	pitch_scale = start_pitch
	volume_db = start_volume_db
	play()

func _on_player_died(_impact_velocity: Vector2, _cause: int) -> void:
	_stop_charge_sound()

func _stop_charge_sound() -> void:
	if _stop_tween != null and _stop_tween.is_running():
		_stop_tween.kill()
	if not playing:
		return
	if stop_fade_time <= 0.0:
		stop()
		return
	_stop_tween = create_tween()
	_stop_tween.tween_property(self, "volume_db", -40.0, stop_fade_time)
	_stop_tween.tween_callback(stop)
