# Sheet Grid Editor (para Aseprite 1.3+)

[Español](#español) | [English](#english)

---

## Español

Editor en **cuadrícula editable por Tags** + **recortador visual X/Y con zoom** + **Playback en vivo** estilo Pyxel Edit, directamente dentro de una sola ventana de **Aseprite 1.3+**.

### ¿Qué hace?
- **Edición directa:** La cuadrícula trabaja sobre la capa activa del sprite abierto y conserva el soporte de deshacer nativo de Aseprite. Los píxeles que quedan fuera del recorte se conservan.
- **Todos tus Tags acomodados por filas:** Cada fila es un Tag y cada columna es un frame recortado puesto lado a lado, con filtros rápidos (`Todos`, `Grupo`, `Elegir`) y cuadros de información con los colores suaves del Tag y ancho redimensionable arrastrando el borde.
- **Herramientas integradas sobre la cuadrícula:**
  - **Lápiz** y **Borrador** con tamaños independientes, forma circular/cuadrada y barra deslizadora directa.
  - **Gotero** (`Alt + Clic`) y **Bote de pintura**.
  - **Las 5 variantes de selección** (`Cuadro`, `Elipse`, `Lazo`, `Polígono` y `Varita mágica`) con soporte de `Shift` (sumar), `Alt` (restar), mover píxeles incluso entre varios frames, voltear H/V, copiar y pegar.
  - **Sincronización automática con tus atajos reales de Aseprite** (`gui.xml` + `user.aseprite-keys`).
- **Recorte visual X/Y con zoom (`1x–24x`):** Arrastra bordes, esquinas o dibuja un recorte nuevo sobre la imagen, con la opción de visualizar el fantasma de la animación completa. El recorte se recuerda por sprite y se guarda por ruta para documentos guardados.
- **Historial del recorte:** `Ctrl+Z` deshace un ajuste y `Ctrl+Shift+Z` lo rehace. `Cancelar` o `Esc` recuperan el recorte anterior a la edición. `Listo` o `Enter` confirman el recorte.
- **Visibilidad de capas en vivo:** Se actualiza al recibir un aviso de Paperdoll Browser, al detectar un cambio tras un comando de Aseprite o al volver a entrar con el ratón en la cuadrícula. Durante el Playback se comprueba una firma de visibilidad y opacidad cada 0.4 segundos e invalida la caché cuando cambia.
- **Memoria de ventana:** Recuerda posición, dimensiones, zoom y preferencias de la cuadrícula.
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
   - Arrastra los bordes X/Y, esquinas o dibuja un rectángulo nuevo alrededor de tu personaje.
   - Usa **`Ctrl+Z`** para deshacer, **`Ctrl+Shift+Z`** para rehacer, **`Cancelar`** (`Esc`) para restaurar el recorte previo o **`Listo`** (`Enter`) para confirmarlo. El área se conserva al reabrir el script.
4. **Edita lado a lado y navega:**
   - Dibuja, borra o selecciona directamente sobre cualquier celda de la cuadrícula.
   - Haz **doble clic** en cualquier frame para enviar el lienzo principal de Aseprite a ese frame exacto.
   - Arrastra las barras divisorias verticales para ajustar el ancho de los cuadros de Tags o del panel de Preview.

## Otros scripts de esta colección (Aseprite 1.3+)

- **[paperdoll-browser](https://github.com/Pualpls/paperdoll-browser)** — Navegador jerárquico de prendas, cabello y capas con miniaturas en vivo para Aseprite 1.3+.
- **[tag-navigator](https://github.com/Pualpls/tag-navigator)** — Navegador en árbol de Tags anidados con despliegue inline y salto rápido de frames para Aseprite 1.3+.
- **[8dir-turntable](https://github.com/Pualpls/8dir-turntable)** — Comparador de perspectivas en 8 direcciones, giro de pose (turntable) y exportación GIF con espejo automático para Aseprite 1.3+.
- **[color-ramps](https://github.com/Pualpls/color-ramps)** — Generador unificado de rampas de color (`Shade`, `Light`, `Sat`, `Hue`, `Puente OKLab`) + Mapa de Paleta conectado e interactivo para Aseprite 1.3+.

## Comunidad Latina de Pixel Art (Discord)

¿Haces pixel art, animaciones o videojuegos 2D? Únete a la **Comunidad Latina de Pixel Art** en Discord para compartir avances, pedir feedback, resolver dudas de Aseprite y conectar con otros artistas:

👉 **Únete aquí:** https://discord.gg/8zXN2X75T


## Actualizaciones (`v1.0.0`)

Para enterarte automáticamente cuando salga una nueva versión sin que el script ejecute comandos externos, haz clic en **`Watch` → `Custom` → marca `Releases`** en la parte superior de este repositorio.

## Autor y contacto

- **Portafolio:** [GoblinDl Portfolio](https://pualpls.github.io/goblind/)
- **X (Twitter):** [@GoblinDl](https://x.com/GoblinDl)
- **Reportar errores o sugerencias:** Abre un Issue en este repositorio.


---

## English

A **Pyxel Edit-style cropped tag-grid editor**, **interactive visual X/Y cropper with zoom**, and **real-time playback panel** running directly inside **Aseprite 1.3+** in a single script window.

### Features
- **Direct editing:** The grid edits the active layer in your open sprite with native Aseprite undo support. Pixels outside the crop rectangle are preserved.
- **All Tags laid out in rows:** Each row represents a Tag and each column shows its cropped frames side-by-side, with quick scope filters (`All`, `Group`, `Pick`), soft non-invasive Tag-colored info boxes, and draggable splitter widths.
- **Built-in grid editing tools:**
  - **Pencil** & **Eraser** with independent brush sizes, circle/square shape toggle, and interactive size slider.
  - **Eyedropper** (`Alt + Click`) & **Paint Bucket**.
  - **All 5 selection variants** (`Rectangle`, `Ellipse`, `Freehand Lasso`, `Polygonal Lasso`, `Magic Wand`) with `Shift` (add), `Alt` (subtract), multi-frame pixel moving, H/V flip, copy & paste.
  - **Live Aseprite keybinding sync:** Reads your actual `gui.xml` + `user.aseprite-keys` automatically.
- **Interactive X/Y Visual Cropper (`1x–24x` zoom):** Drag X/Y edges, corners, or draw a fresh crop rectangle directly over the character, with an optional full-animation ghost silhouette. Crop bounds are remembered per sprite and saved by file path for saved documents.
- **Crop history:** `Ctrl+Z` undoes the last crop adjustment and `Ctrl+Shift+Z` redoes it. `Cancelar` (Cancel) or `Esc` restores the crop from before editing. `Listo` (Done) or `Enter` confirms it.
- **Live layer visibility:** Refreshes when notified by Paperdoll Browser, when a change is detected after an Aseprite command, or when the mouse returns to the grid. During playback, a visibility and opacity signature is checked every 0.4 seconds and the cache is invalidated if it changes.
- **Persistent window settings:** Remembers window position, dimensions, zoom, and grid preferences.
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
   - Drag edges/corners or draw a tight crop box around your sprite.
   - Press **`Ctrl+Z`** to undo, **`Ctrl+Shift+Z`** to redo, **`Cancelar`** (Cancel, `Esc`) to restore the previous crop, or **`Listo`** (Done, `Enter`) to confirm it. The crop is remembered when reopening the script.
4. **Edit & navigate:**
   - Paint, erase, or select directly across side-by-side frames.
   - **Double-click** any frame cell to jump Aseprite's main canvas to that exact frame.
   - Drag the vertical splitters to resize the Tag info column or the Playback dock.

## Related Aseprite Scripts

- **[paperdoll-browser](https://github.com/Pualpls/paperdoll-browser)** — Hierarchical outfit, hair & layer browser with live thumbnails and slot exclusivity for Aseprite 1.3+.
- **[tag-navigator](https://github.com/Pualpls/tag-navigator)** — Hierarchical tag tree navigator with inline expand, drill-down and quick frame jump for Aseprite 1.3+.
- **[8dir-turntable](https://github.com/Pualpls/8dir-turntable)** — 8-direction perspective comparator, pose turntable by frame index & auto-mirrored GIF preview/export for Aseprite 1.3+.
- **[color-ramps](https://github.com/Pualpls/color-ramps)** — Unified pixel-art color ramp generator (`Shade`, `Light`, `Sat`, `Hue`, `OKLab Bridge`) + interactive connected Palette Map for Aseprite 1.3+.

## Updates (`v1.0.0`)

To get notified automatically when a new version is released without the script running external commands, click **`Watch` → `Custom` → check `Releases`** at the top of this repository.

## Author & Contact

- **Portfolio:** [GoblinDl Portfolio](https://pualpls.github.io/goblind/)
- **X (Twitter):** [@GoblinDl](https://x.com/GoblinDl)
- **Bug reports & feature requests:** Please open an Issue in this repository.

