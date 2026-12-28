$ErrorActionPreference='Stop'
$d=Join-Path $PSScriptRoot Finish
$ff='C:/Program Files/Reallusion/Character Creator 5/Bin64/ffmpeg.exe'
$names='AustrianLong','AustrianRoll','HoneyLong','HoneyRoll'
$labels='AUSTRIAN     /     LONG','AUSTRIAN     /     ROLLED','HONEY     /     LONG','HONEY     /     ROLLED'
$views=@{0='FRONT';48='THREE QUARTER';90='PROFILE';180='REAR'}
$motion=@{1='IDLE';2='WALK';4='RUN'}
$rates=@{1='360/41';2='22236/1000';4='540/17'}
$frames=@{1=24;2=17;4=18}
$repeat=@{1=0;2=2;4=3}
$files=@()
Push-Location C:/Windows/Fonts
try {
 foreach ($clip in 2,4) {
  foreach ($deg in 0,48,90,180) {
   $tag="$($motion[$clip])     /     $($views[$deg])"
   $part="Part-$clip-$deg.mp4"
   $params=@('-v','error','-y')
   $filt='[0:v]trim=end_frame=COUNT[a];[1:v]trim=end_frame=COUNT[b];[2:v]trim=end_frame=COUNT[c];[3:v]trim=end_frame=COUNT[d];[a][b][c][d]hstack=inputs=4,scale=1920:504:flags=lanczos,pad=1920:624:0:70:color=0x172b3c'
   $filt=$filt.Replace('COUNT',[string]$frames[$clip])
   for($i=0;$i -lt 4;$i++){
    $params+=@('-framerate',$rates[$clip],'-i',"$d/$($names[$i])_${clip}_${deg}_%02d.png")
    $filt+=",drawtext=fontfile=segoeui.ttf:text='$($labels[$i])':x=$($i*480+24):y=591:fontsize=16:fontcolor=0xffdfab"
   }
   $filt+=",drawtext=fontfile=segoeuib.ttf:text='IVORY LINEN     /     $tag':fontsize=24:fontcolor=white:x=24:y=19,drawtext=fontfile=segoeui.ttf:text='GODOT     /     CLOTH     /     PLAYBACK':fontsize=17:fontcolor=0xb8d5dc:x=1518:y=25,loop=loop=$($repeat[$clip]):size=$($frames[$clip]):start=0,setpts=N/($($rates[$clip])*TB),fps=30,setsar=1[out]"
   & $ff @params -filter_complex $filt -map '[out]' -threads 6 -c:v libx264 -pix_fmt yuv420p -crf 16 "$d/$part"
   if($LASTEXITCODE -ne 0){throw "Check $part"}
   $files+="file '$part'"
  }
 }
 $files|Set-Content -Encoding ascii "$d/clips.txt"
 & $ff -v error -y -f concat -safe 0 -i "$d/clips.txt" -c copy -movflags +faststart "$d/Tunics-Live.mp4"
 if($LASTEXITCODE -ne 0){throw 'Concatenation failed'}
 & $ff -v error -y -ss 3.4 -i "$d/Tunics-Live.mp4" -frames:v 1 "$d/Walk.png"
} finally {Pop-Location}
