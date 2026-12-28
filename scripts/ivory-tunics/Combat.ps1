param([string[]]$Label=@('AustrianLong','AustrianRoll','HoneyLong','HoneyRoll'))
$ErrorActionPreference='Stop'
$dir=Join-Path $PSScriptRoot Finish
$ff='C:/Program Files/Reallusion/Character Creator 5/Bin64/ffmpeg.exe'
foreach($name in $Label){
 if((Get-ChildItem "$dir" -Filter "$name-Combat-*.png").Count -ne 138){throw "Incomplete capture $name"}
 $infile="$dir/$name-Combat-%03d.png"
 $dest="$dir/$name-Combat.gif"
 & $ff -v error -y -framerate 22 -i $infile -filter_complex "[0:v]split[scene][src];[src]palettegen=max_colors=256:reserve_transparent=0:stats_mode=full[palette];[scene][palette]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle" -loop 0 -an $dest
 if($LASTEXITCODE -ne 0){throw "Palette or capture failure $name"}
 & $ff -hide_banner -xerror -i "$dest" -f null - 2>&1 | Select-String "Duration|frame= *138"
 if($LASTEXITCODE -ne 0){throw "Decode failure $name"}
}
