$ErrorActionPreference='Stop'
$d=Join-Path $PSScriptRoot Finish
$ff='C:/Program Files/Reallusion/Character Creator 5/Bin64/ffmpeg.exe'
$names='AustrianLong','AustrianRoll','HoneyLong','HoneyRoll'
$labels='AUSTRIAN     /     LONG','AUSTRIAN     /     ROLLED','HONEY     /     LONG','HONEY     /     ROLLED'
Push-Location C:/Windows/Fonts
try {
$params=@('-v','error','-y')
$filt=''
for($i=0;$i -lt 4;$i++){
 $params+=@('-framerate','22','-i',"$d/$($names[$i])-Combat-%03d.png")
 $filt+="[$i`:v]scale=348:348:flags=lanczos,pad=350:382:1:0:color=0x142535,drawtext=fontfile=segoeuib.ttf:text='$($labels[$i])':x=14:y=357:fontsize=13:fontcolor=0xffdfab[o$i];"
}
$filt+='[o0][o1][o2][o3]xstack=inputs=4:layout=0_0|350_0|0_382|350_382,split[scene][src];[src]palettegen=max_colors=255:reserve_transparent=0[palette];[scene][palette]paletteuse=dither=bayer:bayer_scale=4[out]'
& $ff @params -filter_complex $filt -map '[out]' -loop 0 -an "$d/Tunics-Combat.gif"
if($LASTEXITCODE -ne 0){throw 'Check GIF'}
& $ff -v error -y -ss 1.36 -i "$d/Tunics-Combat.gif" -frames:v 1 "$d/Preview.png"
& $ff -hide_banner -xerror -i "$d/Tunics-Combat.gif" -f null - 2>&1|Select-String 'Duration|frame= *138'
}finally{Pop-Location}
