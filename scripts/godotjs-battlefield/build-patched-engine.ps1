param([ValidateSet('editor','template_release')][string]$Target='editor')
$root='C:/Users/james/Tools/GodotJS-evaluation'
$env:PATH="$root/templates/node/node-v24.23.0-win-x64;$root/build/tooling/node_modules/.bin;"+$env:PATH
Push-Location "$root/build/godot"
try {
 & 'C:/Users/james/AppData/Local/Programs/Python/Python313/python.exe' -m SCons platform=windows "target=$Target" arch=x86_64 d3d12=no accesskit=no debug_symbols=no -j8
 if($LASTEXITCODE -ne 0){throw "GodotJS build failed: $LASTEXITCODE"}
} finally { Pop-Location }
