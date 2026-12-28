extends Node
## Persistent one-shot SFX, independent of the existing Audio_Manager music player.
## Install the SoundManager.tscn autoload with exact name Sound_Manager.

@export_group("Sound Output")
@export var enabled: bool = true
@export_range(1, 64, 1) var max_voices: int = 24
@export_range(-60.0, 12.0, 0.5, "suffix:dB") var volume_offset_db: float = 0.0

var _players: Array[AudioStreamPlayer] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _last_ms: Dictionary = {}
var _weapons_by_name: Dictionary = {}
var _equipment_timer: float = 0.0

func _ready() -> void:
    _rng.randomize()
    process_mode = Node.PROCESS_MODE_ALWAYS

## One shared pool for short effects. Playing the same cue twice is rate-limited.
func play_cue(cue: SoundCue) -> bool:
    if not enabled or cue == null:
        return false
    var usable: Array[AudioStream] = []
    for candidate in cue.clips:
        if candidate != null:
            usable.append(candidate)
    if usable.is_empty():
        return false
    var now_ms: int = Time.get_ticks_msec()
    var key: int = cue.get_instance_id()
    if now_ms - int(_last_ms.get(key, -1000000)) < roundi(cue.cooldown_seconds * 1000.0):
        return false
    var player: AudioStreamPlayer = _free_player()
    if player == null:
        return false
    _last_ms[key] = now_ms
    player.stream = usable[_rng.randi_range(0, usable.size() - 1)]
    player.volume_db = minf(12.0, cue.level_for(player.stream) + volume_offset_db)
    player.pitch_scale = maxf(0.1, 1.0 + _rng.randf_range(-cue.random_pitch, cue.random_pitch))
    player.bus = cue.bus if AudioServer.get_bus_index(cue.bus) >= 0 else &"Master"
    player.play()
    return true

func _free_player() -> AudioStreamPlayer:
    for player in _players:
        if not player.playing:
            return player
    if _players.size() >= max_voices:
        return null
    var player := AudioStreamPlayer.new()
    player.name = "Sfx_%02d" % _players.size()
    add_child(player)
    _players.append(player)
    return player

## Equipped ItemData follows the hero into BattleMap even when EquipScreen
## is removed during scene changes.
func get_weapon(hero_name: String) -> ItemData:
    return _weapons_by_name.get(hero_name) as ItemData

func _process(delta: float) -> void:
    _equipment_timer -= delta
    if _equipment_timer > 0.0:
        return
    _equipment_timer = 0.35
    var scene: Node = get_tree().current_scene
    if scene == null:
        return
    var screen: Node = scene.find_child("EquipScreen", true, false)
    if screen == null:
        return
    var party: PartyData = screen.get("party") as PartyData
    var equipped_variant: Variant = screen.get("_equipped")
    if party == null or not (equipped_variant is Dictionary):
        return
    var equipped: Dictionary = equipped_variant
    # The screen stores equipment by party index and ItemData.EquipSlot key.
    for i in range(party.heroes.size()):
        var hero: HeroData = party.heroes[i] as HeroData
        if hero == null:
            continue
        var weapon: ItemData = null
        var slots: Variant = equipped.get(i, {})
        if slots is Dictionary:
            weapon = (slots as Dictionary).get(ItemData.EquipSlot.WEAPON) as ItemData
        _weapons_by_name[hero.hero_name] = weapon
