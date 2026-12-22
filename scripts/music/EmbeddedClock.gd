extends RefCounted

const Charts = preload("res://scripts/music/VideoCharts.gd")
const PREFIX := "youtube://"
const PAGE := """<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<style>html,body,#yt{width:100%;height:100%;background:#090918;margin:0;border:0}</style>
<div id="yt"></div><script>
let p;
function onYouTubeIframeAPIReady(){
 p=new YT.Player('yt',{width:'100%',height:'100%',videoId:'VIDEO_ID',
 events:{onError:e=>document.title='error:'+e.data,onReady:()=>{
 setInterval(()=>{if(!document.title.startsWith('error:'))
 document.title='clock:'+p.getPlayerState()+':'+p.getCurrentTime()+':'+p.getDuration()},40);
 }}});
}
</script><script src="https://www.youtube.com/iframe_api"></script>"""

var bridge

static func recording(path: String) -> Dictionary:
	if not path.begins_with(PREFIX):
		return {}
	return Charts.TRACKS.get(path.trim_prefix(PREFIX), {})

static func make_map(difficulty: String, path: String) -> Array[NoteData]:
	var track := recording(path)
	if track.is_empty() or track.bpm <= 0:
		return []
	var times: Array[float] = []
	var stride := 2 if difficulty in ["Practice", "Fàcil"] else 1
	var beat_seconds: float = 60.0 / track.bpm
	for beat in range(ceili(3.0 / beat_seconds), int((track.seconds - 3.0) / beat_seconds), stride):
		times.append(beat * beat_seconds)
	return SongMap.create_energy_map(times, difficulty, path, track.seconds)

func open(height: int, path: String) -> void:
	if recording(path).is_empty():
		return
	var video := path.trim_prefix(PREFIX)
	if video.length() != 11 or not ("v" + video.replace("-", "_")).is_valid_identifier():
		return
	var activity = Engine.get_singleton("AndroidRuntime").getActivity()
	var player = Engine.get_singleton("JavaClassWrapper").wrap("org.songit.EmbeddedPlayer")
	if player != null:
		bridge = player.EmbeddedPlayer()
		bridge.mount(activity, height, PAGE.replace("VIDEO_ID", video))

func poll() -> String:
	return str(bridge.sample()) if bridge != null else "error:bridge"

func pause() -> void:
	if bridge != null:
		bridge.pause()

func close() -> void:
	if bridge != null:
		bridge.close()
		bridge = null
