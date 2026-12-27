class_name Sfx
extends Node
## Âm thanh của game (mục 22 GDD). Một nút duy nhất do GameRoot tạo; mọi nơi gọi `Sfx.play("tên")`, không có nút thì bỏ qua.
## File ở assets/audio, sinh bằng tools/gen_audio.py.

const DIR := "res://assets/audio/"
const EFFECTS := ["click", "hit", "death", "ultimate", "ink_gain", "ink_spend", "buy", "craft", "attach", "win", "lose", "warning"]
const MUSIC := ["music_menu", "music_battle", "music_boss", "music_stage1", "music_stage2", "music_stage3", "music_stage4", "music_stage5", "music_battle1", "music_battle2", "music_battle3", "music_battle4", "music_battle5", "music_boss1", "music_boss2", "music_boss3", "music_boss4", "music_boss5"]
const POOL := 6

static var instance: Sfx = null

var _players: Array = []
var _next := 0
var _music: AudioStreamPlayer
var _streams: Dictionary = {}
var current_music := ""
var played: Array = []   # tên các hiệu ứng đã phát (để kiểm tra)
var _last_ms: Dictionary = {}


func _init() -> void:
	instance = self


func _ready() -> void:
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.volume_db = -6.0
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -8.0
	add_child(_music)


func _exit_tree() -> void:
	if instance == self:
		instance = null


func _stream(name: String) -> AudioStream:
	if not _streams.has(name):
		var path := DIR + name + ".ogg"
		_streams[name] = load(path) if ResourceLoader.exists(path) else null
	return _streams[name]


static func play(name: String, min_gap_ms: int = 0) -> void:
	if instance != null:
		instance._play(name, min_gap_ms)


func _play(name: String, min_gap_ms: int) -> void:
	var now := Time.get_ticks_msec()
	if min_gap_ms > 0 and now - int(_last_ms.get(name, -100000)) < min_gap_ms:
		return
	_last_ms[name] = now
	played.append(name)
	if played.size() > 200:
		played.pop_front()
	var s := _stream(name)
	if s == null or _players.is_empty():
		return
	var p: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % POOL
	p.stream = s
	p.play()


static func music(name: String) -> void:
	if instance != null:
		instance._set_music(name)


func _set_music(name: String) -> void:
	if name == current_music:
		return
	current_music = name
	if _music == null:
		return
	if name == "":
		_music.stop()
		return
	var s := _stream(name)
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	_music.stream = s
	if s != null:
		_music.play()
