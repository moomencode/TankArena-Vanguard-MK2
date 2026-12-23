extends Node
## Music + SFX playback with Master/Music/SFX buses. Autoload "AudioManager".

const BUS_MUSIC := "Music"
const BUS_SFX := "SFX"

var _music_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _current_music: String = ""
var _sfx_volume: float = 0.8
var _music_volume: float = 0.7


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_buses()
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = BUS_MUSIC
	add_child(_music_player)
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = BUS_SFX
		add_child(p)
		_sfx_pool.append(p)
	apply_volumes()


func _setup_buses() -> void:
	for bus_name in [BUS_MUSIC, BUS_SFX]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")


func apply_volumes() -> void:
	var sm := get_node_or_null("/root/SaveManager")
	if sm != null:
		_music_volume = float(sm.get_setting("music", 0.7))
		_sfx_volume = float(sm.get_setting("sfx", 0.8))
	_set_bus_volume(BUS_MUSIC, _music_volume)
	_set_bus_volume(BUS_SFX, _sfx_volume)


func _set_bus_volume(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, linear <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(clampf(linear, 0.001, 1.0)))


func play_music(key: String) -> void:
	if key == _current_music and _music_player.playing:
		return
	_current_music = key
	var stream := AssetRegistry.audio(key)
	if stream == null:
		_music_player.stop()
		return
	if stream is AudioStreamWAV:
		var wav: AudioStreamWAV = stream
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.get_length() * wav.mix_rate)
	_music_player.stream = stream
	_music_player.play()


func stop_music() -> void:
	_current_music = ""
	_music_player.stop()


func play_sfx(key: String, volume_scale: float = 1.0, pitch_jitter: float = 0.08) -> void:
	var stream := AssetRegistry.audio(key)
	if stream == null:
		return
	for p in _sfx_pool:
		if not p.playing:
			p.stream = stream
			p.volume_db = linear_to_db(clampf(volume_scale, 0.01, 1.0))
			p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
			p.play()
			return
	# all busy: reuse the first
	var p0 := _sfx_pool[0]
	p0.stream = stream
	p0.volume_db = linear_to_db(clampf(volume_scale, 0.01, 1.0))
	p0.pitch_scale = 1.0
	p0.play()
