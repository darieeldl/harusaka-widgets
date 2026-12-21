# Deja transparentes las esquinas de un preview.png hecho con una captura de
# pantalla (Win + Mayús + S), que trae el fondo de detrás de las esquinas
# redondeadas del widget. Las recorta con la misma forma que dibuja Harusaka:
# esquinas de 14 px a escala 100 %, ajustadas a la escala de la captura (el
# ancho de la imagen entre el `size.w` del widget.json).
#
#   ./herramientas/redondear-vista-previa.ps1 -Carpeta widgets/<id>
#
# Sobrescribe preview.png en la misma carpeta.
param([Parameter(Mandatory)][string]$Carpeta)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing
if (-not ("Esquinas" -as [type])) {
    Add-Type -ReferencedAssemblies System.Drawing @"
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
public static class Esquinas {
    // Cuánto de un punto cae dentro del rectángulo redondeado (0 o 1).
    static bool Dentro(double x, double y, double l, double t, double r, double b, double rad) {
        if (x < l || x > r || y < t || y > b) return false;
        double cx = Math.Min(Math.Max(x, l + rad), r - rad);
        double cy = Math.Min(Math.Max(y, t + rad), b - rad);
        double dx = x - cx, dy = y - cy;
        return dx * dx + dy * dy <= rad * rad;
    }
    public static Bitmap Recortar(Bitmap src, double rad) {
        int w = src.Width, h = src.Height;
        var bmp = new Bitmap(w, h, PixelFormat.Format32bppArgb);
        using (var g = Graphics.FromImage(bmp)) g.DrawImage(src, 0, 0, w, h);
        var data = bmp.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
        var px = new byte[data.Stride * h];
        Marshal.Copy(data.Scan0, px, 0, px.Length);
        double l = 0.5, t = 0.5, r = w - 0.5, b = h - 0.5;
        const int n = 4; // 4 x 4 muestras por píxel: borde suave
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                // Solo cerca de las esquinas o del borde cambia algo.
                bool cerca = (x < rad + 1 || x > w - rad - 2) && (y < rad + 1 || y > h - rad - 2)
                             || x == 0 || y == 0 || x == w - 1 || y == h - 1;
                if (!cerca) continue;
                int dentro = 0;
                for (int sy = 0; sy < n; sy++)
                    for (int sx = 0; sx < n; sx++)
                        if (Dentro(x + (sx + 0.5) / n, y + (sy + 0.5) / n, l, t, r, b, rad)) dentro++;
                int i = y * data.Stride + x * 4 + 3;
                px[i] = (byte)(px[i] * dentro / (n * n));
            }
        }
        Marshal.Copy(px, 0, data.Scan0, px.Length);
        bmp.UnlockBits(data);
        return bmp;
    }
}
"@
}

$json = Get-Content (Join-Path $Carpeta "widget.json") -Raw -Encoding UTF8 | ConvertFrom-Json
$ruta = (Resolve-Path (Join-Path $Carpeta "preview.png")).Path
$src = [System.Drawing.Bitmap]::FromFile($ruta)
try {
    $escala = $src.Width / [double]$json.size.w
    $out = [Esquinas]::Recortar($src, 14 * $escala)
} finally { $src.Dispose() }
$out.Save($ruta, [System.Drawing.Imaging.ImageFormat]::Png)
$out.Dispose()
Write-Host ("{0}: esquinas de {1:N1} px transparentes (escala {2:N2})." -f $ruta, (14 * $escala), $escala)
