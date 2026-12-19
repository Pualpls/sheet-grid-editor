# Sheet Grid Editor (para Aseprite 1.3+)

[Español](#español) | [English](#english)

---

## Español

Editor en **cuadrícula editable por Tags** + **recortador visual X/Y con zoom** + **Playback en vivo** estilo Pyxel Edit, directamente dentro de **Aseprite 1.3+** y **sin crear archivos ni pestañas extra**.

### ¿Qué hace?
- **Cero archivos duplicados:** Todo ocurre dentro de la ventana del script y escribe directamente sobre la capa activa de tu sprite abierto (con soporte completo de `Ctrl+Z` y sin alterar nada fuera del área recortada).
- **Todos tus Tags acomodados por filas:** Cada fila es un Tag y cada columna es un frame recortado puesto lado a lado, con filtros rápidos (`Todos`, `Grupo`, `Elegir`) y cuadros de información con los colores suaves del Tag y ancho redimensionable arrastrando el borde.
- **Herramientas integradas sobre la cuadrícula:**
  - **Lápiz** y **Borrador** con tamaños independientes, forma circular/cuadrada y barra deslizadora directa.
  - **Gotero** (`Alt + Clic`) y **Bote de pintura**.
  - **Las 5 variantes de selección** (`Cuadro`, `Elipse`, `Lazo`, `Polígono` y `Varita mágica`) con soporte de `Shift` (sumar), `Alt` (restar), mover píxeles incluso entre varios frames, voltear H/V, copiar y pegar.
  - **Sincronización automática con tus atajos reales de Aseprite** (`gui.xml` + `user.aseprite-keys`).
- **Recorte visual X/Y con zoom (`1x–24x`):** Arrastra bordes, esquinas o dibuja un recorte nuevo directo sobre la imagen (con opción de fantasma de toda la animación para no cortar armas ni cabello).
- **Jerarquía real de capas + Onion Skin externo + Playback a velocidad real (ms):** Respeta el orden exacto de capas y `zIndex`, muestra el papel cebolla únicamente fuera de la silueta del personaje y reproduce usando la duración real de cada frame.

### Tutorial paso a paso (Cómo usarlo)
1. **Instalación:**
   - Descarga `SheetGridEditor.lua`.
   - En Aseprite ve a `File > Scripts > Open Scripts Folder` y pega el archivo ahí.
   - Ejecuta `File > Scripts > Rescan Scripts Folder`.
2. **Asigna un atajo (recomendado):**
   - Ve a `Edit > Keyboard Shortcuts`, busca `SheetGridEditor` y asígnale una tecla rápida (ej. `Shift+F5`).
3. **Ajusta el recorte para no desperdiciar lienzo:**
   - Pulsa **`Recortar X/Y`** en la barra superior.
   - Usa la **rueda del ratón** para hacer zoom de precisión (y clic derecho/central o `Espacio` para mover la vista).
   - Arrastra los bordes X/Y, esquinas o dibuja un rectángulo nuevo alrededor de tu personaje y pulsa **`Listo -> Cuadrícula`**.
4. **Edita lado a lado y navega:**
   - Dibuja, borra o selecciona directamente sobre cualquier celda de la cuadrícula.
   - Haz **doble clic** en cualquier frame para enviar el lienzo principal de Aseprite a ese frame exacto.
   - Arrastra las barras divisorias verticales para ajustar el ancho de los cuadros de Tags o del panel de Preview.

## Otros scripts de esta colección (Aseprite 1.3+)

- **[paperdoll-browser](https://github.com/Pualpls/paperdoll-browser)** — Navegador jerárquico de prendas, cabello y capas con miniaturas en vivo para Aseprite 1.3+.
- **[tag-navigator](https://github.com/Pualpls/tag-navigator)** — Navegador en árbol de Tags anidados con despliegue inline y salto rápido de frames para Aseprite 1.3+.
- **[8dir-turntable](https://github.com/Pualpls/8dir-turntable)** — Comparador de perspectivas en 8 direcciones, giro de pose (turntable) y exportación GIF con espejo automático para Aseprite 1.3+.

## Comunidad Latina de Pixel Art (Discord)

¿Haces pixel art, animaciones o videojuegos 2D? Únete a la **Comunidad Latina de Pixel Art** en Discord para compartir avances, pedir feedback, resolver dudas de Aseprite y conectar con otros artistas:

👉 **Únete aquí:** https://discord.gg/8zXN2X75T


## Actualizaciones (`v1.0.0`)

Para enterarte automáticamente cuando salga una nueva versión sin que el script ejecute comandos externos, haz clic en **`Watch` → `Custom` → marca `Releases`** en la parte superior de este repositorio.

## Autor y contacto

- **X (Twitter):** [@GoblinDl](https://x.com/GoblinDl)
- **Reportar errores o sugerencias:** Abre un Issue en este repositorio.


---

## English

A **Pyxel Edit-style cropped tag-grid editor**, **interactive visual X/Y cropper with zoom**, and **real-time playback panel** running directly inside **Aseprite 1.3+** — **without creating extra tabs or temporary files**.

### Features
- **Zero extra files:** Everything lives inside the script window and writes directly to your active layer in your open sprite (full native `Ctrl+Z` undo support; pixels outside the crop rectangle are never touched).
- **All Tags laid out in rows:** Each row represents a Tag and each column shows its cropped frames side-by-side, with quick scope filters (`All`, `Group`, `Pick`), soft non-invasive Tag-colored info boxes, and draggable splitter widths.
- **Built-in grid editing tools:**
  - **Pencil** & **Eraser** with independent brush sizes, circle/square shape toggle, and interactive size slider.
  - **Eyedropper** (`Alt + Click`) & **Paint Bucket**.
  - **All 5 selection variants** (`Rectangle`, `Ellipse`, `Freehand Lasso`, `Polygonal Lasso`, `Magic Wand`) with `Shift` (add), `Alt` (subtract), multi-frame pixel moving, H/V flip, copy & paste.
  - **Live Aseprite keybinding sync:** Reads your actual `gui.xml` + `user.aseprite-keys` automatically.
- **Interactive X/Y Visual Cropper (`1x–24x` zoom):** Drag X/Y edges, corners, or draw a fresh crop rectangle directly over the character (with optional full-animation ghost silhouette so swinging tools/hair never get clipped).
- **True layer hierarchy, silhouette-only Onion Skin & real-time Playback:** Preserves exact layer z-order and `cel.zIndex`, keeps Onion Skin strictly outside the character silhouette, and plays back at real frame millisecond durations.

### Quick Tutorial
1. **Install:**
   - Download `SheetGridEditor.lua`.
   - In Aseprite, go to `File > Scripts > Open Scripts Folder` and copy the file inside.
   - Run `File > Scripts > Rescan Scripts Folder`.
2. **Assign a shortcut (recommended):**
   - Open `Edit > Keyboard Shortcuts`, search for `SheetGridEditor`, and assign a hotkey (e.g. `Shift+F5`).
3. **Crop out empty canvas space:**
   - Click **`Recortar X/Y`** in the top bar.
   - Scroll the **Mouse Wheel** to zoom in (`1x–24x`) and use Right/Middle drag or `Space` to pan.
   - Drag edges/corners or draw a tight crop box around your sprite, then click **`Listo -> Cuadrícula`**.
4. **Edit & navigate:**
   - Paint, erase, or select directly across side-by-side frames.
   - **Double-click** any frame cell to jump Aseprite's main canvas to that exact frame.
   - Drag the vertical splitters to resize the Tag info column or the Playback dock.

## Related Aseprite Scripts

- **[paperdoll-browser](https://github.com/Pualpls/paperdoll-browser)** — Hierarchical outfit, hair & layer browser with live thumbnails and slot exclusivity for Aseprite 1.3+.
- **[tag-navigator](https://github.com/Pualpls/tag-navigator)** — Hierarchical tag tree navigator with inline expand, drill-down and quick frame jump for Aseprite 1.3+.
- **[8dir-turntable](https://github.com/Pualpls/8dir-turntable)** — 8-direction perspective comparator, pose turntable by frame index & auto-mirrored GIF preview/export for Aseprite 1.3+.

## Updates (`v1.0.0`)

To get notified automatically when a new version is released without the script running external commands, click **`Watch` → `Custom` → check `Releases`** at the top of this repository.

## Author & Contact

- **X (Twitter):** [@GoblinDl](https://x.com/GoblinDl)
- **Bug reports & feature requests:** Please open an Issue in this repository.

