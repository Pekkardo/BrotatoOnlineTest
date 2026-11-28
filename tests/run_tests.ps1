# Corre los tests GDScript del mod.
# Usa $env:GODOT3 si apunta a un binario de Godot 3; si no, el Brotato.exe instalado
# con un paquete vacio, para que no cargue el juego, el ModLoader ni Steam.
param(
    [string]$BrotatoExe = "C:\Program Files (x86)\Steam\steamapps\common\Brotato\Brotato.exe"
)

$ErrorActionPreference = "Stop"
$runner = Join-Path $PSScriptRoot "run_tests.gd"

if ($env:GODOT3) {
    & $env:GODOT3 --no-window -s $runner
    exit $LASTEXITCODE
}

if (-not (Test-Path $BrotatoExe)) {
    Write-Error "No encontre Godot 3 ni Brotato.exe. Defini `$env:GODOT3 o pasa -BrotatoExe."
}

# Paquete .pck minimo (formato 1, Godot 3.x) con un project.binary vacio.
$pck = Join-Path ([System.IO.Path]::GetTempPath()) "bo_tests_empty.pck"
$path = [System.Text.Encoding]::ASCII.GetBytes("res://project.binary")
$data = [byte[]](0x45, 0x43, 0x46, 0x47, 0, 0, 0, 0)  # "ECFG" + 0 entradas
$stream = New-Object System.IO.MemoryStream
$writer = New-Object System.IO.BinaryWriter($stream)
$writer.Write([System.Text.Encoding]::ASCII.GetBytes("GDPC"))
foreach ($v in 1, 3, 7, 0) { $writer.Write([uint32]$v) }
$writer.Write((New-Object byte[] 64))
$writer.Write([uint32]1)
$headerLength = 4 + 16 + 64 + 4
$entryLength = 4 + $path.Length + 8 + 8 + 16
$writer.Write([uint32]$path.Length)
$writer.Write($path)
$writer.Write([uint64]($headerLength + $entryLength))
$writer.Write([uint64]$data.Length)
$writer.Write((New-Object byte[] 16))
$writer.Write($data)
$writer.Flush()
[System.IO.File]::WriteAllBytes($pck, $stream.ToArray())

& $BrotatoExe --main-pack $pck --no-window -s $runner
exit $LASTEXITCODE
