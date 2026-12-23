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

# Una consulta GraphQL. Va en un archivo, no en argumentos: así las comillas y
# los saltos de línea del texto llegan intactos con cualquier PowerShell.
function Invoke-Graphql([string]$Consulta, [hashtable]$Variables) {
    $f = Join-Path ([IO.Path]::GetTempPath()) "graphql-$PID.json"
    $cuerpo = ConvertTo-Json -InputObject @{ query = $Consulta; variables = $Variables } -Depth 8
    [IO.File]::WriteAllText($f, $cuerpo, (New-Object Text.UTF8Encoding $false))
    try { $r = (Invoke-Gh api graphql --input $f) -join "`n" | ConvertFrom-Json }
    finally { Remove-Item $f -ErrorAction SilentlyContinue }
    $r.data
}

# --- Opiniones: un hilo de GitHub Discussions por widget ----------------------
# En la categoría «Widgets» (slug `widgets`), que se crea a mano en la web:
# GitHub no deja crear categorías desde la API. Cada hilo lleva una marca
# invisible con el `id` del widget. Solo cuentan los hilos que abrió el dueño
# del repositorio o esta integración, para que nadie pueda suplantar el de
# otro widget. Si la categoría no existe, se avisa y se publica sin hilos.
$dueno, $nombreRepo = $Repo.Split("/")
$autores = @($dueno, "github-actions", "github-actions[bot]")
$marca = "<!-- harusaka-widget: {0} -->"
$hilos = @{}
$votos = @{}
$repoId = $null
$categoria = $null
$r = Invoke-Graphql 'query($o:String!,$n:String!){repository(owner:$o,name:$n){id hasDiscussionsEnabled discussionCategory(slug:"widgets"){id}}}' @{ o = $dueno; n = $nombreRepo }
if (-not $r.repository.hasDiscussionsEnabled -or -not $r.repository.discussionCategory) {
    Write-Warning "No hay categoría «Widgets» en Discussions: se publica sin hilos de opiniones."
} else {
    $repoId = $r.repository.id
    $categoria = $r.repository.discussionCategory.id
    $tras = $null
    do {
        $r = Invoke-Graphql 'query($o:String!,$n:String!,$c:ID!,$t:String){repository(owner:$o,name:$n){discussions(first:100,after:$t,categoryId:$c){nodes{url body upvoteCount author{login}} pageInfo{hasNextPage endCursor}}}}' @{ o = $dueno; n = $nombreRepo; c = $categoria; t = $tras }
        $pag = $r.repository.discussions
        foreach ($d in $pag.nodes) {
            if ($autores -notcontains $d.author.login) { continue }
            if ($d.body -match "<!-- harusaka-widget: ([a-z0-9.\-]+) -->" -and -not $hilos.ContainsKey($Matches[1])) {
                $hilos[$Matches[1]] = $d.url
                $votos[$Matches[1]] = [int]$d.upvoteCount
            }
        }
        $tras = $pag.pageInfo.endCursor
    } while ($pag.pageInfo.hasNextPage)
}

# El hilo del widget; lo abre si aún no existe.
function Get-Hilo($w) {
    if (-not $categoria) { return $null }
    if ($hilos.ContainsKey($w.id)) { return $hilos[$w.id] }
    $texto = @(
        $(if ($w.description) { "> $($w.description)"; "" })
        "By **$($w.author)** · $($w.license) · [see it in the catalog](https://github.com/$Repo/tree/main/widgets/$($w.id))"
        ""
        "Install it from **Harusaka Studio > Widgets**."
        ""
        "Like it? Vote with this thread’s ⬆ arrow: that’s the count you see in Studio. To comment, report a problem or suggest an improvement, write below, in any language."
        ""
        ($marca -f $w.id)
    ) -join "`n"
    $r = Invoke-Graphql 'mutation($r:ID!,$c:ID!,$t:String!,$b:String!){createDiscussion(input:{repositoryId:$r,categoryId:$c,title:$t,body:$b}){discussion{url}}}' @{ r = $repoId; c = $categoria; t = $w.name; b = $texto }
    $url = $r.createDiscussion.discussion.url
    $hilos[$w.id] = $url
    Write-Host "hilo de opiniones: $($w.id) -> $url"
    $url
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
        # Nombre y descripción en otros idiomas: Studio enseña los del suyo.
        translations = $w.translations
        preview = "$base/$nombre.png"
        source = "https://github.com/$Repo/tree/main/widgets/$($w.id)"
        discussion = Get-Hilo $w
        votes = $(if ($votos.ContainsKey($w.id)) { $votos[$w.id] } else { 0 })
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
