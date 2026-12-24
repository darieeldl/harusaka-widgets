# Valida y empaqueta los widgets del catálogo.
#
# Para cada carpeta de widgets/: comprueba las reglas del catálogo, la
# empaqueta como .hwidget y la pasa por `harusaka.exe --check`, que la valida
# exactamente como al instalarla. Escribe en -Salida los paquetes, las vistas
# previas y resultado.json (lo que usa publicar.ps1). Sale con 1 si algo falla.
# Lo que lee quien propone un widget está en inglés, como la portada.
#
#   -Harusaka   ruta de harusaka.exe
#   -Salida     carpeta donde dejar los paquetes (se crea)
#   -Autor      usuario de GitHub que propone el cambio (en una propuesta)
#   -Indice     indice.json publicado, para exigir que suba la versión
#   -Cambiados  ids de los widgets que cambia la propuesta
param(
    [Parameter(Mandatory)][string]$Harusaka,
    [Parameter(Mandatory)][string]$Salida,
    [string]$Autor = "",
    [string]$Indice = "",
    [string[]]$Cambiados = @()
)
$ErrorActionPreference = "Stop"
# Con -File, una lista llega como un solo texto separado por comas.
$Cambiados = @($Cambiados | ForEach-Object { "$_".Split(",") } | Where-Object { $_ })
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$raiz = Split-Path $PSScriptRoot -Parent
$carpetas = Get-ChildItem (Join-Path $raiz "widgets") -Directory | Sort-Object Name
New-Item -ItemType Directory -Force $Salida | Out-Null
$Salida = (Resolve-Path $Salida).Path
$dueno = "darieeldl"
$publicado = @{}
if ($Indice -and (Test-Path $Indice)) {
    foreach ($w in (Get-Content $Indice -Raw -Encoding UTF8 | ConvertFrom-Json).widgets) {
        $publicado[$w.id] = $w.version
    }
}

function Comparar-Version([string]$a, [string]$b) {
    $x = $a.Split("."); $y = $b.Split(".")
    for ($i = 0; $i -lt 3; $i++) {
        $d = [int64]$x[$i] - [int64]$y[$i]
        if ($d -ne 0) { return [math]::Sign($d) }
    }
    return 0
}

# Un error de Harusaka en una línea, con la ruta del archivo dentro del paquete.
function Limpiar([string]$e) {
    ($e -replace '^.*[\\/]widget\.json', 'widget.json') -replace "\r?\n", " "
}

# Un zip con / como separador, solo con lo que admite el formato.
function Empaquetar([string]$dir, [string]$destino) {
    if (Test-Path $destino) { Remove-Item $destino }
    $zip = [System.IO.Compression.ZipFile]::Open($destino, "Create")
    try {
        Get-ChildItem $dir -Recurse -File | Sort-Object FullName | ForEach-Object {
            $rel = $_.FullName.Substring($dir.Length + 1).Replace("\", "/")
            # Lo que sobra ya se avisa aparte: no entra en el paquete.
            if ($rel -notin @("widget.json", "preview.png") -and -not $rel.StartsWith("assets/")) { return }
            [void][System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $_.FullName, $rel, "Optimal")
        }
    } finally { $zip.Dispose() }
}

$errores = New-Object System.Collections.Generic.List[string]
$resultado = New-Object System.Collections.Generic.List[object]
foreach ($c in $carpetas) {
    $nombre = $c.Name
    $fallos = New-Object System.Collections.Generic.List[string]
    $json = Join-Path $c.FullName "widget.json"

    # Solo widget.json, preview.png y assets/: lo demás no entraría en el paquete.
    Get-ChildItem $c.FullName -Force | Where-Object { $_.Name -notin @("widget.json", "preview.png", "assets") } | ForEach-Object {
        $fallos.Add("unexpected '$($_.Name)': only widget.json, preview.png and the assets folder are allowed")
    }
    # Harusaka no usa archivos de fuentes, y la mayoría no se puede distribuir.
    Get-ChildItem (Join-Path $c.FullName "assets") -Recurse -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Extension -match '^\.(ttf|ttc|otf|otc|woff2?|eot|fon|fnt)$' } | ForEach-Object {
            $fallos.Add("font files aren’t allowed ('$($_.Name)'): Harusaka doesn’t use them. Choose one with 'font' instead")
        }
    if (-not (Test-Path $json)) { $fallos.Add("widget.json is missing") }
    $vista = Join-Path $c.FullName "preview.png"
    if (-not (Test-Path $vista)) {
        $fallos.Add("preview.png is missing: a picture of the widget, up to 1 MB")
    } elseif ($Cambiados -contains $nombre) {
        # El panel de un widget siempre tiene las esquinas redondeadas: una
        # esquina opaca es el fondo que salió en la captura, y en Studio se
        # vería como un pico negro.
        try {
            Add-Type -AssemblyName System.Drawing
            $img = [System.Drawing.Bitmap]::FromFile((Resolve-Path $vista).Path)
            try {
                $opacas = @(@(0, 0), @(($img.Width - 1), 0), @(0, ($img.Height - 1)), @(($img.Width - 1), ($img.Height - 1))) |
                    Where-Object { $img.GetPixel($_[0], $_[1]).A -eq 255 }
            } finally { $img.Dispose() }
            if ($opacas) {
                $fallos.Add("preview.png has opaque corners (the background of the screenshot). Make them transparent with: ./herramientas/redondear-vista-previa.ps1 -Carpeta widgets/$nombre")
            }
        } catch {
            $fallos.Add("preview.png couldn’t be read as an image")
        }
    }
    $w = $null
    if (Test-Path $json) {
        try { $w = Get-Content $json -Raw -Encoding UTF8 | ConvertFrom-Json } catch { }
    }
    if ($w) {
        if ($w.id -ne $nombre) { $fallos.Add("the folder must be named after the id: '$($w.id)'") }
        foreach ($k in @("description", "author", "license")) {
            if (-not ($w.$k -is [string]) -or -not $w.$k.Trim()) {
                $fallos.Add("the catalog requires '$k'")
            }
        }
        if ($Autor -and $Autor -ne $dueno -and $Cambiados -contains $nombre -and "$($w.id)".StartsWith("dev.harusaka.")) {
            $fallos.Add("ids starting with 'dev.harusaka.' belong to the official widgets")
        }
        if ($Cambiados -contains $nombre -and $publicado.ContainsKey($nombre) -and $w.version -is [string] -and $w.version -match '^\d+\.\d+\.\d+$') {
            if ((Comparar-Version $w.version $publicado[$nombre]) -le 0) {
                $fallos.Add("the widget changes, so raise 'version' above the published one ($($publicado[$nombre]))")
            }
        }
    }

    # La validación de Harusaka, con el mismo código que al instalar.
    $check = $null
    if ($w -and $w.id -and $w.version) {
        $paquete = Join-Path $Salida "$($w.id)-$($w.version).hwidget"
        Empaquetar $c.FullName $paquete
        $out = [IO.Path]::GetTempFileName()
        $p = Start-Process $Harusaka -ArgumentList "--check", "`"$paquete`"" -RedirectStandardOutput $out -Wait -PassThru -NoNewWindow
        $texto = [IO.File]::ReadAllText($out, [Text.Encoding]::UTF8)
        Remove-Item $out
        try { $check = $texto | ConvertFrom-Json } catch { }
        if (-not $check) {
            $fallos.Add("harusaka --check didn’t answer (exit code $($p.ExitCode))")
        } elseif (-not $check.ok) {
            $fallos.Add((Limpiar $check.error))
        }
    } elseif (Test-Path $json) {
        # Sin id o sin versión: que Harusaka diga qué falla.
        $paquete = Join-Path $Salida "$nombre.hwidget"
        Empaquetar $c.FullName $paquete
        $out = [IO.Path]::GetTempFileName()
        Start-Process $Harusaka -ArgumentList "--check", "`"$paquete`"" -RedirectStandardOutput $out -Wait -NoNewWindow | Out-Null
        $texto = [IO.File]::ReadAllText($out, [Text.Encoding]::UTF8)
        Remove-Item $out, $paquete
        try { $fallos.Add((Limpiar ($texto | ConvertFrom-Json).error)) } catch { $fallos.Add("widget.json is not valid") }
    }

    if ($fallos.Count) {
        foreach ($f in $fallos) { $errores.Add("widgets/$nombre`: $f") }
        continue
    }
    Copy-Item (Join-Path $c.FullName "preview.png") (Join-Path $Salida "$($w.id)-$($w.version).png")
    $resultado.Add([ordered]@{
        id = $check.id; name = $check.name; version = $check.version
        description = $check.description; author = $check.author; license = $check.license
        homepage = $check.homepage; format = $w.format; size = $check.size
        action = $check.action; network = @($check.network)
        translations = $check.translations
    })
    Write-Host "ok: $nombre $($check.version)"
}

$json = if ($resultado.Count) { ConvertTo-Json -InputObject $resultado.ToArray() -Depth 6 } else { "[]" }
$json | Set-Content (Join-Path $Salida "resultado.json") -Encoding UTF8
if ($errores.Count) {
    Write-Host ""
    foreach ($e in $errores) { Write-Host "ERROR $e" }
    exit 1
}
Write-Host "All widgets are valid ($($resultado.Count))."

exit 0
