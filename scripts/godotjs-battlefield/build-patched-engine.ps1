param([ValidateSet('editor','template_release')][string]$Target='editor')
$root='C:/Users/james/Tools/GodotJS-evaluation'
$env:PATH="$root/templates/node/node-v24.23.0-win-x64;$root/build/tooling/node_modules/.bin;"+$env:PATH
Push-Location "C:/Users/james/Tools/GodotJS-upgrade-4.7.2/godot"
try {
 & 'C:/Users/james/AppData/Local/Programs/Python/Python313/python.exe' -m SCons platform=windows "target=$Target" arch=x86_64 d3d12=no accesskit=no debug_symbols=no skip_js_runtime=yes -j8
 if($LASTEXITCODE -ne 0){throw "GodotJS build failed: $LASTEXITCODE"}
} finally { Pop-Location }

