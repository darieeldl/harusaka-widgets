# Publica lo que validó validar.ps1 en la publicación «catalogo» del
# repositorio y rehace indice.json, el índice que descarga Harusaka Studio.
#
# Una versión ya publicada nunca se vuelve a subir: su paquete y su SHA-256 no
# cambian. Solo se suben las versiones nuevas. Necesita `gh` con GH_TOKEN.
#
#   -Salida  la carpeta de validar.ps1 (resultado.json, paquetes y vistas previas)
#   -Repo    dueño/nombre del repositorio
param(
    [Parameter(Mandatory)][string]$Salida,
    [Parameter(Mandatory)][string]$Repo
)
$ErrorActionPreference = "Stop"
$tag = "catalogo"
$base = "https://github.com/$Repo/releases/download/$tag"

function Invoke-Gh {
    $out = & gh.exe @args
    if ($LASTEXITCODE -ne 0) { throw "gh $($args -join ' ') falló" }
    $out
}

& gh release view $tag -R $Repo --json name 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) {
    Invoke-Gh release create $tag -R $Repo --title "Catálogo de widgets" --latest=false `
        --notes "Paquetes de los widgets del catálogo e indice.json, el índice que descarga Harusaka Studio. Lo mantiene la integración continua: no se edita a mano." | Out-Null
}
$subidos = @(Invoke-Gh release view $tag -R $Repo --json assets -q ".assets[].name")

# El índice anterior: de ahí salen las huellas de lo ya publicado.
$antes = @{}
$tmp = Join-Path ([IO.Path]::GetTempPath()) "catalogo-$PID"
New-Item -ItemType Directory -Force $tmp | Out-Null
if ($subidos -contains "indice.json") {
    Invoke-Gh release download $tag -R $Repo -p indice.json -D $tmp --clobber | Out-Null
    foreach ($w in (Get-Content (Join-Path $tmp "indice.json") -Raw -Encoding UTF8 | ConvertFrom-Json).widgets) {
        $antes["$($w.id)@$($w.version)"] = $w.package
    }
}

$widgets = New-Object System.Collections.Generic.List[object]
foreach ($w in (Get-Content (Join-Path $Salida "resultado.json") -Raw -Encoding UTF8 | ConvertFrom-Json)) {
    $nombre = "$($w.id)-$($w.version)"
    $paquete = Join-Path $Salida "$nombre.hwidget"
    $vista = Join-Path $Salida "$nombre.png"
    if ($subidos -notcontains "$nombre.hwidget") {
        Invoke-Gh release upload $tag -R $Repo $paquete $vista --clobber | Out-Null
        $pkg = [ordered]@{
            url = "$base/$nombre.hwidget"
            sha256 = (Get-FileHash $paquete -Algorithm SHA256).Hash.ToLower()
            bytes = (Get-Item $paquete).Length
        }
        Write-Host "subido: $nombre"
    } elseif ($antes.ContainsKey("$($w.id)@$($w.version)")) {
        $pkg = $antes["$($w.id)@$($w.version)"]
    } else {
        # Publicado, pero sin índice anterior: la huella del que ya está subido.
        Invoke-Gh release download $tag -R $Repo -p "$nombre.hwidget" -D $tmp --clobber | Out-Null
        $f = Join-Path $tmp "$nombre.hwidget"
        $pkg = [ordered]@{
            url = "$base/$nombre.hwidget"
            sha256 = (Get-FileHash $f -Algorithm SHA256).Hash.ToLower()
            bytes = (Get-Item $f).Length
        }
    }
    $widgets.Add([ordered]@{
        id = $w.id; name = $w.name; version = $w.version
        description = $w.description; author = $w.author; license = $w.license
        homepage = $w.homepage; format = $w.format; size = $w.size
        action = $w.action; network = @($w.network)
        preview = "$base/$nombre.png"
        source = "https://github.com/$Repo/tree/main/widgets/$($w.id)"
        package = $pkg
    })
}

$indice = [ordered]@{
    catalog = 1
    updated = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
    widgets = $widgets.ToArray()
}
$ruta = Join-Path $tmp "indice.json"
[IO.File]::WriteAllText($ruta, (ConvertTo-Json -InputObject $indice -Depth 8), (New-Object Text.UTF8Encoding $false))
Invoke-Gh release upload $tag -R $Repo $ruta --clobber | Out-Null
Remove-Item $tmp -Recurse -Force
Write-Host "indice.json: $($widgets.Count) widgets."

exit 0
