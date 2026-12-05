$engine='C:/Users/james/Tools/GodotJS-evaluation/build/godot/bin/godot.windows.editor.x86_64.exe'
$project='C:/Users/james/Tools/GodotJS-evaluation/battlefield'
if (!(Test-Path -LiteralPath $engine) -or !(Test-Path -LiteralPath "$project/project.godot")) { throw 'Prepare the isolated GodotJS battlefield first.' }
Start-Process -FilePath $engine -ArgumentList @('--path', $project) -WindowStyle Normal

