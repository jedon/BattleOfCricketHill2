param(
    [switch]$Editor
)

# Prefer Voxel Tools custom editor; fall back to Godot 4.7 console build.
$VoxelGodot = "G:\Programming\BattleOfCricketHill2\tools\godot-voxel\godot.windows.editor.x86_64.exe"
$StockGodot = "G:\Godot_v4.7-stable_mono_win64\Godot_v4.7-stable_mono_win64_console.exe"
$Project = "G:\Programming\BattleOfCricketHill2"

if (Test-Path $VoxelGodot) {
    $Godot = $VoxelGodot
} elseif (Test-Path $StockGodot) {
    $Godot = $StockGodot
    Write-Warning "Voxel Godot not found; using stock Godot 4.7 console."
} else {
    Write-Error "No Godot executable found. Expected:`n  $VoxelGodot`n  $StockGodot"
    exit 1
}

$argList = @("--path", $Project)
if ($Editor) {
    $argList += "--editor"
}

Write-Host ("Starting: {0} {1}" -f $Godot, ($argList -join " "))
& $Godot @argList
