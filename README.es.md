# Widgets de Harusaka

[English](README.md) · **Español**

El catálogo de la comunidad de [Harusaka](https://github.com/darieeldl/harusaka),
el gestor de widgets de escritorio para Windows 11. Lo que se publica aquí
aparece en **Harusaka Studio > Widgets**, donde se instala con un clic.

Cada widget es una carpeta en [`widgets/`](widgets/) con su `widget.json`, su
`preview.png` y, si las usa, sus imágenes en `assets/`. Los widgets no
ejecutan código, y solo se conectan a los dominios que declaran.

## Proponer un widget

Necesitas una cuenta de GitHub (gratis). No hace falta conectarla a Harusaka:
todo se hace aquí, en la web.

1. Haz tu widget y pruébalo en tu escritorio. Puedes hacerlo en Harusaka
   Studio, con «Crear widget»: el archivo que guarda «Compartir…» es un zip con
   todo lo del paso 3 (cámbiale `.hwidget` por `.zip` para abrirlo). O a mano,
   con la guía
   [«Tu primer widget»](https://github.com/darieeldl/harusaka/blob/main/docs/primer-widget.md).
2. Haz una copia de este repositorio (botón **Fork**) y crea en ella la
   carpeta `widgets/<id>/`, con el `id` de tu widget como nombre. Por ejemplo,
   `widgets/dev.ana.reloj-grande/`.
3. Pon dentro `widget.json`, `preview.png` y, si los usa, `assets/`. Nada más.
4. Abre una propuesta de cambio (**Pull request**) hacia este repositorio.

Una comprobación automática empaqueta tu widget y lo valida con el mismo
código con que Harusaka lo instala. Si algo falla, te dice qué y dónde (con
la línea y la columna). Cuando pase, una persona lo revisa y lo acepta, o te
pide cambios. Al aceptarlo, aparece en Studio en unos minutos.

## Opiniones

Cada widget publicado tiene su hilo en
[Discussions](../../discussions/categories/widgets), en la categoría
«Widgets». Allí se vota (con la flecha ⬆), se comenta, se cuentan
problemas y se proponen mejoras. Harusaka Studio lo abre en el navegador con
«Opiniones», en la tarjeta del widget. Harusaka no cuenta ni envía
nada: los votos y comentarios son los de GitHub, con tu cuenta de la web.

## Reglas del catálogo

Además de las del [formato `.hwidget`](https://github.com/darieeldl/harusaka/blob/main/docs/hwidget-v1.md):

- La carpeta se llama como el `id` del widget.
- `description`, `author` y `license` son obligatorios. La licencia debe
  permitir que otros usen y compartan el widget (por ejemplo `MIT`,
  `Apache-2.0` o `CC-BY-4.0`).
- `preview.png` enseña el widget tal como se ve, de hasta 1 MB, con las
  esquinas transparentes (no el fondo que salió en la captura). Para
  recortarlas: `./herramientas/redondear-vista-previa.ps1 -Carpeta widgets/<id>`.
- Escríbelo en inglés si puedes, y añade otros idiomas con `translations`
  ([cómo se hace](https://github.com/darieeldl/harusaka/blob/main/docs/primer-widget.md#en-más-de-un-idioma)).
  Es una sugerencia: se aceptan widgets en cualquier idioma.
- Para publicar un cambio, sube `version` (`1.0.0` → `1.0.1`). Una versión
  publicada no se puede cambiar.
- Sin archivos de fuentes en `assets/`: Harusaka no los usa, y la mayoría no se
  puede distribuir. Elige una con `font`.
- Solo el autor de un widget propone cambios a su widget.
- Los `id` que empiezan por `dev.harusaka.` son de los widgets oficiales.
- Una propuesta solo añade o cambia carpetas dentro de `widgets/`.
- Nada que engañe o dañe: un widget que se haga pasar por otro, que pida
  dominios que no necesita o con contenido ofensivo no se acepta.

## Cómo funciona

- [`herramientas/validar.ps1`](herramientas/validar.ps1) comprueba las reglas, empaqueta cada carpeta
  como `.hwidget` y la valida con `harusaka.exe --check`.
- Al aceptar una propuesta, [`herramientas/publicar.ps1`](herramientas/publicar.ps1) sube los paquetes nuevos a
  la publicación [`catalogo`](../../releases/tag/catalogo) y rehace
  `indice.json`, el índice que descarga Harusaka Studio. Cada paquete lleva
  su huella SHA-256, que Harusaka comprueba antes de instalarlo.
- La primera vez que se publica un widget, `publicar.ps1` le abre su hilo de
  opiniones en la categoría «Widgets» y pone su dirección en el índice
  (`discussion`). Solo valen los hilos que abrió el dueño del repositorio o
  la integración continua.
- Una vez al día la integración vuelve a publicar y copia al índice los
  votos (⬆) de cada hilo (`votes`), que Studio enseña junto al nombre.

## Licencia

Las herramientas de este repositorio: [Apache-2.0](LICENSE). Cada widget
tiene la licencia que declara su `widget.json`.
