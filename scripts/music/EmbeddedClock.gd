extends RefCounted

const PATH := "youtube://ljAH6jNaApU"
const TITLE := "BbY WOW · KAROL G, Judeline, rusowsky"
const LENGTH := 225.834
# Published tempo (Beatport 30143019). No audio samples are taken from the player.
const BPM := 120.0
const PAGE := """<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<style>html,body,#yt{width:100%;height:100%;background:#090918;margin:0;border:0}</style>
<div id="yt"></div><script>
let p;
function onYouTubeIframeAPIReady(){
 p=new YT.Player('yt',{width:'100%',height:'100%',videoId:'ljAH6jNaApU',
 events:{onError:e=>document.title='error:'+e.data,onReady:()=>{
 setInterval(()=>{if(!document.title.startsWith('error:'))
 document.title='clock:'+p.getPlayerState()+':'+p.getCurrentTime()+':'+p.getDuration()},40);
 }}});
}
</script><script src="https://www.youtube.com/iframe_api"></script>"""

var bridge

static func make_map(difficulty: String) -> Array[NoteData]:
	var times: Array[float] = []
	var stride := 2 if difficulty in ["Practice", "Fàcil"] else 1
	for beat in range(6, int((LENGTH - 3) * BPM / 60), stride):
		times.append(beat * 60.0 / BPM)
	return SongMap.create_energy_map(times, difficulty, PATH, LENGTH)

func open(height: int) -> void:
	var activity = Engine.get_singleton("AndroidRuntime").getActivity()
	var player = Engine.get_singleton("JavaClassWrapper").wrap("org.songit.EmbeddedPlayer")
	if player != null:
		bridge = player.EmbeddedPlayer()
		bridge.mount(activity, height, PAGE)

func poll() -> String:
	return str(bridge.sample()) if bridge != null else "error:bridge"

func pause() -> void:
	if bridge != null:
		bridge.pause()

func close() -> void:
	if bridge != null:
		bridge.close()
		bridge = null
