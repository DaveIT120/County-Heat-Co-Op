extends RefCounted
## Nachgebauter YouTube-Player für Tests ohne Internet: drei Videos in einer Playlist, gleiche Schnittstelle wie der echte.
const API := """
window.YT={Player:function(id,o){let v=document.createElement('video'),list=['aaaaaaaaaaa','bbbbbbbbbbb','ccccccccccc'],cur='',pl=null,s=-1,self=this;
v.style='width:100%;height:100%;object-fit:cover';document.getElementById(id).replaceWith(v);
let st=n=>{s=n;o.events.onStateChange({data:n})};v.onplaying=()=>st(1);v.onpause=()=>{if(!v.ended)st(2)};
v.onended=()=>{st(0);if(pl)this.nextVideo()};
let blob=null;let show=(x,t)=>{cur=x;v.style.filter='hue-rotate('+(list.indexOf(x)*110)+'deg)';v.currentTime=t||0;v.play()};
this.loadPlaylist=a=>{pl=list;show(list[a.index||0],a.startSeconds)};this.loadVideoById=(x,t)=>{if(!pl||pl.indexOf(x)<0)pl=null;show(x,t)};
this.getPlaylist=()=>pl;this.getPlaylistIndex=()=>pl?pl.indexOf(cur):-1;this.playVideoAt=i=>show(pl[i],0);
this.nextVideo=()=>{if(pl)show(pl[(pl.indexOf(cur)+1)%3],0)};this.previousVideo=()=>{if(pl)show(pl[(pl.indexOf(cur)+2)%3],0)};
this.seekTo=t=>{v.currentTime=t};this.playVideo=()=>v.play();this.pauseVideo=()=>v.pause();
this.getVideoData=()=>({video_id:cur,title:'Testvideo '+cur[0]});this.getPlayerState=()=>s;this.getCurrentTime=()=>v.currentTime;this.getDuration=()=>v.duration;
fetch('/v.webm').then(r=>r.blob()).then(b=>{v.src=URL.createObjectURL(b);v.onloadeddata=()=>{v.onloadeddata=null;o.events.onReady()}})}};
onYouTubeIframeAPIReady();"""
static func arm(tv: Node3D) -> void:
	tv.api = "/api.js"
	tv.extra = {"/api.js":["text/javascript",API.to_utf8_buffer()],"/v.webm":["video/webm",FileAccess.get_file_as_bytes(OS.get_environment("TV_VIDEO"))]}
