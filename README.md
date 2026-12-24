# Harusaka widgets

**English** · [Español](README.es.md)

The community catalog for [Harusaka](https://github.com/darieeldl/harusaka),
the desktop widget manager for Windows 11. Whatever is published here shows up
in **Harusaka Studio > Widgets**, where it installs with one click.

Each widget is a folder in [`widgets/`](widgets/) with its `widget.json`, its
`preview.png` and, if it uses any, its images in `assets/`. Widgets run no
code, and only connect to the domains they declare.

## Propose a widget

You need a GitHub account (free). You don’t have to connect it to Harusaka:
everything happens here, on the web.

1. Make your widget and try it on your desktop. You can make it in Harusaka
   Studio, with “Create widget”: the file that “Share…” saves is a zip with
   everything in step 3 (rename `.hwidget` to `.zip` to open it). Or by hand,
   following
   [Your first widget](https://github.com/darieeldl/harusaka/blob/main/docs/first-widget.md).
2. Make a copy of this repository (the **Fork** button) and create the folder
   `widgets/<id>/` in it, named after your widget’s `id`. For example,
   `widgets/dev.ana.big-clock/`.
3. Put `widget.json`, `preview.png` and, if you use it, `assets/` inside.
   Nothing else.
4. Open a **pull request** to this repository.

An automatic check packages your widget and validates it with the same code
Harusaka uses to install it. If something fails, it tells you what and where
(with the line and column). Once it passes, a person reviews it and accepts it
or asks for changes. After it’s accepted, it shows up in Studio in a few
minutes.

## Reviews

Every published widget has its own thread in
[Discussions](../../discussions/categories/widgets), in the “Widgets”
category. That’s the place to vote (with the ⬆ arrow), comment, report
problems and suggest improvements. Harusaka Studio opens it in your browser
with “Reviews”, on the widget’s card. Harusaka doesn’t count or send anything:
votes and comments are GitHub’s, with your account on the web.

## Catalog rules

On top of those of the
[`.hwidget` format](https://github.com/darieeldl/harusaka/blob/main/docs/hwidget-v1.md)
(in Spanish for now):

- The folder is named after the widget’s `id`.
- `description`, `author` and `license` are required. The license must let
  others use and share the widget (for example `MIT`, `Apache-2.0` or
  `CC-BY-4.0`).
- `preview.png` shows the widget as it really looks, up to 1 MB, with
  transparent corners (not the background caught in the screenshot). To trim
  them: `./herramientas/redondear-vista-previa.ps1 -Carpeta widgets/<id>`.
- Write it in English if you can, and add other languages with `translations`
  ([how to](https://github.com/darieeldl/harusaka/blob/main/docs/first-widget.md#more-than-one-language)).
  This is a suggestion: widgets in any language are welcome.
- To publish a change, raise `version` (`1.0.0` → `1.0.1`). A published version
  can’t be changed.
- No font files in `assets/`: Harusaka doesn’t use them, and most can’t be
  redistributed. Choose one with `font`.
- Only a widget’s author proposes changes to it.
- Any `id` starting with `dev.harusaka.` belongs to the official widgets.
- A pull request only adds or changes folders inside `widgets/`.
- Nothing misleading or harmful: a widget that poses as another one, asks for
  domains it doesn’t need or has offensive content won’t be accepted.

## How it works

- [`herramientas/validar.ps1`](herramientas/validar.ps1) checks the rules,
  packages each folder as a `.hwidget` and validates it with
  `harusaka.exe --check`.
- When a pull request is accepted,
  [`herramientas/publicar.ps1`](herramientas/publicar.ps1) uploads the new
  packages to the [`catalogo`](../../releases/tag/catalogo) release and
  rebuilds `indice.json`, the index Harusaka Studio downloads. Each package
  carries its SHA-256 hash, which Harusaka checks before installing it.
- The first time a widget is published, `publicar.ps1` opens its thread in the
  “Widgets” category and puts its address in the index (`discussion`). Only
  threads opened by the repository’s owner or by the automation count.
- Once a day the automation publishes again and copies each thread’s votes (⬆)
  into the index (`votes`). Studio shows them next to the name.

## License

The tools in this repository: [Apache-2.0](LICENSE). Each widget has the
license stated in its `widget.json`.
