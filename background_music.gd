extends AudioStreamPlayer


var typed_stream: AudioStreamInteractive
var playback: AudioStreamPlaybackInteractive

func _ready() -> void:
	Game.scene_changed.connect(_on_scene_changed)
	typed_stream = stream
	playback = get_stream_playback()


func _on_scene_changed(new_scene) -> void:
	if "music" in new_scene:
		var clip = new_scene.get("music")
		Log.info(self, "changing music to", clip)
		playback.switch_to_clip_by_name(clip)
	else:
		Log.info(self, "changing music to bounce")
		playback.switch_to_clip_by_name("bounce")
