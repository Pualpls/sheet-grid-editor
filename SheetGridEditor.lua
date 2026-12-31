-- Vista_Cuadricula_Pyxel.lua (v3 — Todo en Uno, Jerarquia Exacta, Atajos Dinamicos Aseprite)
-- Editor en Cuadricula por Tags + Recorte Visual X/Y con Zoom + 5 Selecciones + Playback Real
-- Para Aseprite 1.3+

--------------------------------------------------------------------------------
-- Limpieza de sesiones previas y Toggle con el mismo atajo (ej. Shift+F5)
--------------------------------------------------------------------------------
local F = {} -- Tabla de funciones (evita el limite de 200 variables locales de Lua)

if _G.__VISTA_CUADRICULA_PYXEL_SESSION then
  local oldSess = _G.__VISTA_CUADRICULA_PYXEL_SESSION
  _G.__VISTA_CUADRICULA_PYXEL_SESSION = nil
  pcall(function() if oldSess.finishAndClose then oldSess.finishAndClose(true) end end)
end
if _G.__VISTA_CUADRICULA_PYXEL_SETUP_DLG then
  local oldSetup = _G.__VISTA_CUADRICULA_PYXEL_SETUP_DLG
  _G.__VISTA_CUADRICULA_PYXEL_SETUP_DLG = nil
  pcall(function() oldSetup:close() end)
end

if _G.__VISTA_CUADRICULA_PYXEL_DLG then
  -- Un cierre y reapertura rapidos son normales. Reservar el rescate para dos ciclos.
  local now=os.time()
  local lastOpen=_G.__VISTA_CUADRICULA_PYXEL_REOPENED
  _G.__VISTA_CUADRICULA_PYXEL_CLOSED_AT=now
  _G.__VISTA_CUADRICULA_PYXEL_RESCUE=lastOpen and now-lastOpen<=2
  _G.__VISTA_CUADRICULA_PYXEL_REOPENED=nil
  if _G.__VISTA_CUADRICULA_PYXEL_SAVE then
    pcall(_G.__VISTA_CUADRICULA_PYXEL_SAVE)
  end
  local prev = _G.__VISTA_CUADRICULA_PYXEL_DLG
  _G.__VISTA_CUADRICULA_PYXEL_DLG = nil
  _G.__VISTA_CUADRICULA_PYXEL_SAVE = nil
  pcall(function() prev:close() end)
  return
end
local closedAt=_G.__VISTA_CUADRICULA_PYXEL_CLOSED_AT
local quickOpen=closedAt and os.time()-closedAt<=2
local recoverWindow=quickOpen and _G.__VISTA_CUADRICULA_PYXEL_RESCUE
_G.__VISTA_CUADRICULA_PYXEL_REOPENED=quickOpen and not recoverWindow and os.time() or nil
_G.__VISTA_CUADRICULA_PYXEL_CLOSED_AT=nil
_G.__VISTA_CUADRICULA_PYXEL_RESCUE=nil


--------------------------------------------------------------------------------
-- Idioma compartido entre scripts de GoblinD (ES / EN)
--------------------------------------------------------------------------------
local LANG_FILE = (app.fs and app.fs.userConfigPath and app.fs.joinPath)
  and app.fs.joinPath(app.fs.userConfigPath, "goblind_lang.txt") or nil

local function readSharedLang()
  if not LANG_FILE then return "es" end
  local ok, f = pcall(io.open, LANG_FILE, "r")
  if ok and f then
    local txt = (f:read("*a") or ""):lower()
    f:close()
    if txt:find("en", 1, true) then return "en" end
    if txt:find("es", 1, true) then return "es" end
  end
  return nil
end

local function writeSharedLang(code)
  local v = (code == "en") and "en" or "es"
  if LANG_FILE then
    pcall(function()
      local f = io.open(LANG_FILE, "w")
      if f then f:write(v); f:close() end
    end)
  end
  return v
end

local LANG = readSharedLang()
if not LANG then
  local chosen = "es"
  local ld = Dialog{ title="Language / Idioma" }
  ld:label{ text="Choose your language / Elige tu idioma:" }
  ld:newrow()
  ld:button{ text="English", onclick=function() chosen = "en"; ld:close() end }
  ld:button{ text="Espanol", onclick=function() chosen = "es"; ld:close() end }
  ld:newrow()
  ld:label{ text="by GoblinD" }
  ld:show()
  LANG = writeSharedLang(chosen)
end

local function tr(es, en)
  return (LANG == "en") and en or es
end

if not app.activeSprite then
  return app.alert(tr("Abre primero un sprite en Aseprite.", "Open a sprite in Aseprite first."))
end

--------------------------------------------------------------------------------
-- Persistencia en paperdoll_windows.json
--------------------------------------------------------------------------------
local WIN_PREF_KEY = "cuadricula_pyxel_allinone"
local CROP_PREF_KEY = "cuadricula_pyxel_crops"

function F.toPlainTable(v)
  local t = type(v)
  if t ~= "table" and t ~= "userdata" then return v end
  local out = {}
  local ok = pcall(function()
    for k, val in pairs(v) do out[k] = F.toPlainTable(val) end
  end)
  return ok and out or {}
end

function F.getWinPrefsPath()
  local ok, base = pcall(function() return app.fs.userConfigPath end)
  if ok and base and base ~= "" then
    return app.fs.joinPath(base, "paperdoll_windows.json")
  end
  return nil
end

function F.loadAllWinPrefs()
  if type(_G.__PAPERDOLL_WIN_PREFS) == "table" then
    return _G.__PAPERDOLL_WIN_PREFS
  end
  local tbl = {}
  pcall(function()
    local path = F.getWinPrefsPath()
    if path and json and json.decode and app.fs.isFile(path) then
      local f = io.open(path, "r")
      if f then
        local raw = f:read("*a")
        f:close()
        if raw and raw ~= "" then
          tbl = F.toPlainTable(json.decode(raw))
        end
      end
    end
  end)
  _G.__PAPERDOLL_WIN_PREFS = tbl
  return tbl
end

function F.loadWinPrefs(key)
  local all = F.loadAllWinPrefs()
  local p = all[key]
  return (type(p) == "table") and p or nil
end

function F.saveWinPrefs(key, entry)
  if type(entry) ~= "table" then return end
  local all = F.loadAllWinPrefs()
  all[key] = entry
  _G.__PAPERDOLL_WIN_PREFS = all
  pcall(function()
    local path = F.getWinPrefsPath()
    if path and json and json.encode then
      local f = io.open(path, "w")
      if f then
        f:write(json.encode(all))
        f:close()
      end
    end
  end)
end

function F.clampSavedBounds(x, y, w, h, minW, minH)
  if type(x) ~= "number" or type(y) ~= "number" or type(w) ~= "number" or type(h) ~= "number" then
    return nil
  end
  if x < -16000 or x > 16000 or y < -16000 or y > 16000 then return nil end
  w = math.max(minW or 480, math.min(4000, math.floor(w + 0.5)))
  h = math.max(minH or 300, math.min(4000, math.floor(h + 0.5)))
  return Rectangle(math.floor(x + 0.5), math.floor(y + 0.5), w, h)
end

function F.isSpriteAlive(spr)
  if not spr then return false end
  local ok, found = pcall(function()
    for _, s in ipairs(app.sprites) do
      if s == spr then return true end
    end
    return false
  end)
  return ok and found == true
end

--------------------------------------------------------------------------------
-- Paleta Oscura Estilo Pyxel Edit, Mezcla Suave de Colores de Tag y Helpers UI
--------------------------------------------------------------------------------
function F.clampByte(v)
  return math.max(0, math.min(255, math.floor(v + 0.5)))
end

function F.mixColor(c1, c2, t)
  return Color{
    r = F.clampByte(c1.red   * (1 - t) + c2.red   * t),
    g = F.clampByte(c1.green * (1 - t) + c2.green * t),
    b = F.clampByte(c1.blue  * (1 - t) + c2.blue  * t),
    a = 255
  }
end

function F.isMeaningfulTagColor(c)
  if not c then return false end
  local ok, valid = pcall(function()
    return (c.alpha or 255) > 0 and (c.red > 14 or c.green > 14 or c.blue > 14)
  end)
  return ok and valid == true
end

local PAL = {
  bg_window   = Color{ r = 42,  g = 42,  b = 42,  a = 255 },
  bg_toolbar  = Color{ r = 52,  g = 52,  b = 52,  a = 255 },
  bg_subbar   = Color{ r = 45,  g = 45,  b = 45,  a = 255 },
  bg_canvas   = Color{ r = 27,  g = 27,  b = 27,  a = 255 },
  bg_label    = Color{ r = 37,  g = 37,  b = 37,  a = 255 },
  bg_label_on = Color{ r = 52,  g = 76,  b = 112, a = 255 },
  btn_bg      = Color{ r = 64,  g = 64,  b = 64,  a = 255 },
  btn_hover   = Color{ r = 84,  g = 84,  b = 84,  a = 255 },
  btn_active  = Color{ r = 62,  g = 124, b = 204, a = 255 },
  btn_crop_on = Color{ r = 204, g = 132, b = 38,  a = 255 },
  btn_onion   = Color{ r = 166, g = 78,  b = 132, a = 255 },
  btn_green   = Color{ r = 48,  g = 136, b = 84,  a = 255 },
  border      = Color{ r = 22,  g = 22,  b = 22,  a = 255 },
  border_grid = Color{ r = 84,  g = 84,  b = 84,  a = 255 },
  border_px   = Color{ r = 64,  g = 64,  b = 64,  a = 95  },
  border_play = Color{ r = 98,  g = 174, b = 252, a = 255 },
  border_hov  = Color{ r = 240, g = 192, b = 76,  a = 255 },
  crop_line   = Color{ r = 255, g = 186, b = 46,  a = 255 },
  crop_axis   = Color{ r = 90,  g = 190, b = 255, a = 255 },
  crop_shade  = Color{ r = 12,  g = 12,  b = 12,  a = 180 },
  sel_line    = Color{ r = 72,  g = 222, b = 255, a = 255 },
  sel_sub     = Color{ r = 255, g = 120, b = 90,  a = 255 },
  splitter    = Color{ r = 56,  g = 56,  b = 56,  a = 255 },
  splitter_hv = Color{ r = 98,  g = 174, b = 252, a = 255 },
  text        = Color{ r = 232, g = 232, b = 232, a = 255 },
  text_dim    = Color{ r = 162, g = 162, b = 162, a = 255 },
  accent      = Color{ r = 98,  g = 174, b = 252, a = 255 },
  chk_light_a = Color{ r = 228, g = 228, b = 228, a = 255 },
  chk_light_b = Color{ r = 204, g = 204, b = 204, a = 255 },
  chk_dark_a  = Color{ r = 48,  g = 48,  b = 48,  a = 255 },
  chk_dark_b  = Color{ r = 38,  g = 38,  b = 38,  a = 255 },
  mid_grey    = Color{ r = 116, g = 116, b = 116, a = 255 },
  hatch_bg    = Color{ r = 33,  g = 33,  b = 33,  a = 255 },
  hatch_line  = Color{ r = 46,  g = 46,  b = 46,  a = 255 },
  sb_track    = Color{ r = 31,  g = 31,  b = 31,  a = 255 },
  sb_thumb    = Color{ r = 88,  g = 88,  b = 88,  a = 255 },
}

function F.prevUtf8Boundary(str, idx)
  idx = idx - 1
  while idx > 0 do
    local b = str:byte(idx)
    if not b or b < 128 or b >= 192 then return idx - 1 end
    idx = idx - 1
  end
  return 0
end

function F.fitText(gc, str, maxW)
  if not str or str == "" or maxW <= 6 then return "" end
  if gc:measureText(str).width <= maxW then return str end
  local len = #str
  while len > 0 do
    local nxt = F.prevUtf8Boundary(str, len + 1)
    if nxt >= len then nxt = len - 1 end
    len = nxt
    if len <= 0 then break end
    local cand = str:sub(1, len) .. ".."
    if gc:measureText(cand).width <= maxW then return cand end
  end
  return ".."
end

function F.drawCenteredText(gc, str, rect, col)
  if not str or str == "" or not rect then return end
  local txt = F.fitText(gc, str, rect.width - 4)
  if txt == "" then return end
  local sz = gc:measureText(txt)
  local tx = rect.x + math.max(1, math.floor((rect.width - sz.width) / 2))
  local ty = rect.y + math.floor((rect.height - sz.height) / 2)
  gc.color = col or PAL.text
  gc:fillText(txt, tx, ty)
end

function F.drawLeftText(gc, str, x, y, maxW, col)
  if not str or str == "" or maxW <= 4 then return end
  local txt = F.fitText(gc, str, maxW)
  if txt == "" then return end
  gc.color = col or PAL.text
  gc:fillText(txt, x, y)
end

function F.ptInRect(px, py, r)
  return r and px >= r.x and px < (r.x + r.width) and py >= r.y and py < (r.y + r.height)
end

function F.drawBtn(gc, rect, label, bgCol, borderCol, txtCol)
  if not rect then return end
  gc.color = bgCol or PAL.btn_bg
  gc:fillRect(rect)
  gc.color = borderCol or PAL.border
  gc:strokeRect(rect)
  if label and label ~= "" then
    F.drawCenteredText(gc, label, rect, txtCol or PAL.text)
  end
end

function F.drawCheckerRect(gc, rect, cA, cB, tileSz)
  gc.color = cA
  gc:fillRect(rect)
  local t = math.max(4, tileSz or 8)
  gc.color = cB
  for y = 0, rect.height - 1, t do
    local th = math.min(t, rect.height - y)
    local rp = math.floor(y / t) % 2
    for x = 0, rect.width - 1, t do
      if (math.floor(x / t) % 2) ~= rp then
        local tw = math.min(t, rect.width - x)
        gc:fillRect(Rectangle(rect.x + x, rect.y + y, tw, th))
      end
    end
  end
end

--------------------------------------------------------------------------------
-- Lector Dinamico de Atajos Reales de Aseprite (gui.xml + user.aseprite-keys)
-- Se actualiza automaticamente si el usuario cambia sus teclas en Aseprite
--------------------------------------------------------------------------------
local SUPPORTED_TOOLS_MAP = {
  pencil              = "pencil",
  eraser              = "eraser",
  eyedropper          = "eyedropper",
  paint_bucket        = "bucket",
  hand                = "hand",
  move                = "move_sel",
  rectangular_marquee = "rect_marquee",
  elliptical_marquee  = "ellipse_marquee",
  lasso               = "lasso",
  polygonal_lasso     = "poly_lasso",
  magic_wand          = "magic_wand",
}

local keyBindings = {
  tools = {},      -- normCombo -> internalToolName
  toolLabels = {}, -- internalToolName -> first display shortcut string (ej. "Z", "Alt+Q")
  brushInc = {},   -- normCombo -> true
  brushDec = {},   -- normCombo -> true
  zoomIn = {},
  zoomOut = {},
  clearSel = {},
  flipH = {},
  flipV = {},
  moveLeft = {},
  moveRight = {},
  moveUp = {},
  moveDown = {},
}
local lastUserKeysSignature = nil
local lastKeymapCheckClock = -100

function F.normalizeShortcutString(raw)
  if not raw or raw == "" then return nil end
  local ctrl, shift, alt = false, false, false
  local keyToken = nil

  for part in raw:gmatch("[^%+]+") do
    local p = part:match("^%s*(.-)%s*$")
    local low = p:lower()
    if low == "ctrl" or low == "cmd" then
      ctrl = true
    elseif low == "shift" then
      shift = true
    elseif low == "alt" then
      alt = true
    elseif low ~= "win" and low ~= "" then
      keyToken = low
    end
  end

  if not keyToken then return nil end
  if keyToken == "del" then keyToken = "delete"
  elseif keyToken == "esc" then keyToken = "escape"
  elseif keyToken == "space" then keyToken = "space"
  elseif keyToken == "+ pad" then keyToken = "+"
  elseif keyToken == "- pad" then keyToken = "-"
  elseif keyToken == "&apos;" then keyToken = "'"
  end

  local prefix = ""
  if ctrl then prefix = prefix .. "C+" end
  if alt then prefix = prefix .. "A+" end
  if shift then prefix = prefix .. "S+" end
  return prefix .. keyToken
end

function F.parseXmlAttrs(tagLine)
  local attrs = {}
  for k, v in tagLine:gmatch('([%w_%-]+)%s*=%s*"([^"]*)"') do
    attrs[k] = v
  end
  return attrs
end

function F.applyKeyXmlContent(xmlText, rawTable)
  if not xmlText or xmlText == "" then return end

  -- 1. <tools>
  local toolsBlock = xmlText:match("<tools>(.-)</tools>")
  if toolsBlock then
    for line in toolsBlock:gmatch("<key[^>]*/?>") do
      local a = F.parseXmlAttrs(line)
      if a.tool and a.shortcut and SUPPORTED_TOOLS_MAP[a.tool] then
        local norm = F.normalizeShortcutString(a.shortcut)
        if norm then
          if a.removed == "true" then
            if rawTable.tools[norm] == SUPPORTED_TOOLS_MAP[a.tool] then
              rawTable.tools[norm] = nil
            end
          else
            rawTable.tools[norm] = SUPPORTED_TOOLS_MAP[a.tool]
            rawTable.rawDisplay[norm] = a.shortcut
          end
        end
      end
    end
  end

  -- 2. <commands> (con o sin <param .../> internos)
  local cmdsBlock = xmlText:match("<commands>(.-)</commands>")
  if cmdsBlock then
    -- Etiquetas con cuerpo <key ...> ... </key>
    for head, body in cmdsBlock:gmatch("(<key[^>]-)>%s*(.-)%s*</key>") do
      local a = F.parseXmlAttrs(head)
      local norm = a.shortcut and F.normalizeShortcutString(a.shortcut) or nil
      if a.command and norm then
        local removed = (a.removed == "true")
        local params = {}
        for pline in body:gmatch("<param[^>]*/?>") do
          local pa = F.parseXmlAttrs(pline)
          if pa.name and pa.value then params[pa.name] = pa.value end
        end

        if a.command == "ChangeBrush" then
          if params.change == "increment-size" then
            rawTable.brushInc[norm] = (not removed) and true or nil
          elseif params.change == "decrement-size" then
            rawTable.brushDec[norm] = (not removed) and true or nil
          end
        elseif a.command == "Zoom" then
          if params.action == "in" then
            rawTable.zoomIn[norm] = (not removed) and true or nil
          elseif params.action == "out" then
            rawTable.zoomOut[norm] = (not removed) and true or nil
          end
        elseif a.command == "Flip" and params.target == "mask" then
          if params.orientation == "horizontal" then
            rawTable.flipH[norm] = (not removed) and true or nil
          elseif params.orientation == "vertical" then
            rawTable.flipV[norm] = (not removed) and true or nil
          end
        elseif a.command == "MoveMask" and params.target == "content" then
          if params.direction == "left" then rawTable.moveLeft[norm] = (not removed) and true or nil
          elseif params.direction == "right" then rawTable.moveRight[norm] = (not removed) and true or nil
          elseif params.direction == "up" then rawTable.moveUp[norm] = (not removed) and true or nil
          elseif params.direction == "down" then rawTable.moveDown[norm] = (not removed) and true or nil
          end
        end
      end
    end

    -- Etiquetas simples autocerradas <key .../>
    for line in cmdsBlock:gmatch("<key[^>]-/>") do
      local a = F.parseXmlAttrs(line)
      local norm = a.shortcut and F.normalizeShortcutString(a.shortcut) or nil
      if a.command and norm then
        local removed = (a.removed == "true")
        if a.command == "Clear" then
          rawTable.clearSel[norm] = (not removed) and true or nil
        elseif a.command == "DeselectMask" then
          rawTable.deselect[norm] = (not removed) and true or nil
        end
      end
    end
  end
end

function F.reloadAsepriteKeymapIfChanged(force)
  local now = os.clock()
  if not force and (now - lastKeymapCheckClock) < 2.0 then return end
  lastKeymapCheckClock = now

  local userKeysPath = nil
  local guiXmlPath = nil
  pcall(function()
    userKeysPath = app.fs.joinPath(app.fs.userConfigPath, "user.aseprite-keys")
    local appDir = app.fs.filePath(app.fs.appPath)
    guiXmlPath = app.fs.joinPath(appDir, "data", "gui.xml")
  end)

  local sig = "base"
  if userKeysPath and app.fs.isFile(userKeysPath) then
    local f = io.open(userKeysPath, "rb")
    if f then
      local content = f:read("*a")
      f:close()
      -- Firma rapida por longitud + suma simple de bytes finales para detectar cualquier cambio
      local tailSum = 0
      local startIdx = math.max(1, #content - 256)
      for i = startIdx, #content do tailSum = (tailSum + content:byte(i)) % 1000003 end
      sig = tostring(#content) .. ":" .. tostring(tailSum)
    end
  end

  if not force and sig == lastUserKeysSignature then return end
  lastUserKeysSignature = sig

  local raw = {
    tools = {},
    rawDisplay = {},
    brushInc = {},
    brushDec = {},
    zoomIn = {},
    zoomOut = {},
    clearSel = { ["delete"] = true, ["backspace"] = true },
    deselect = { ["C+d"] = true, ["escape"] = true },
    flipH = {},
    flipV = {},
    moveLeft = { ["left"] = true },
    moveRight = { ["right"] = true },
    moveUp = { ["up"] = true },
    moveDown = { ["down"] = true },
  }

  -- 1) Leer valores por defecto de gui.xml de Aseprite
  if guiXmlPath and app.fs.isFile(guiXmlPath) then
    local fg = io.open(guiXmlPath, "r")
    if fg then
      local gtxt = fg:read("*a")
      fg:close()
      F.applyKeyXmlContent(gtxt, raw)
    end
  else
    -- Respaldo estandar si gui.xml no estuviera accesible
    raw.tools["b"]   = "pencil";          raw.rawDisplay["b"]   = "B"
    raw.tools["e"]   = "eraser";          raw.rawDisplay["e"]   = "E"
    raw.tools["i"]   = "eyedropper";      raw.rawDisplay["i"]   = "I"
    raw.tools["g"]   = "bucket";          raw.rawDisplay["g"]   = "G"
    raw.tools["h"]   = "hand";            raw.rawDisplay["h"]   = "H"
    raw.tools["m"]   = "rect_marquee";    raw.rawDisplay["m"]   = "M"
    raw.tools["S+m"] = "ellipse_marquee"; raw.rawDisplay["S+m"] = "Shift+M"
    raw.tools["q"]   = "lasso";           raw.rawDisplay["q"]   = "Q"
    raw.tools["S+q"] = "poly_lasso";      raw.rawDisplay["S+q"] = "Shift+Q"
    raw.tools["w"]   = "magic_wand";      raw.rawDisplay["w"]   = "W"
  end

  -- 2) Superponer las asignaciones personalizadas del usuario en user.aseprite-keys
  if userKeysPath and app.fs.isFile(userKeysPath) then
    local fu = io.open(userKeysPath, "r")
    if fu then
      local utxt = fu:read("*a")
      fu:close()
      F.applyKeyXmlContent(utxt, raw)
    end
  end

  local labels = {}
  for norm, tName in pairs(raw.tools) do
    if not labels[tName] then
      labels[tName] = raw.rawDisplay[norm] or norm:upper()
    end
  end

  keyBindings = {
    tools      = raw.tools,
    toolLabels = labels,
    brushInc   = raw.brushInc,
    brushDec   = raw.brushDec,
    zoomIn     = raw.zoomIn,
    zoomOut    = raw.zoomOut,
    clearSel   = raw.clearSel,
    deselect   = raw.deselect,
    flipH      = raw.flipH,
    flipV      = raw.flipV,
    moveLeft   = raw.moveLeft,
    moveRight  = raw.moveRight,
    moveUp     = raw.moveUp,
    moveDown   = raw.moveDown,
  }
end

function F.keyEventToNormCandidates(ev)
  local list = {}
  local prefix = ""
  if ev.ctrlKey or (app.os and app.os.macos and ev.metaKey) then prefix = prefix .. "C+" end
  if ev.altKey then prefix = prefix .. "A+" end
  if ev.shiftKey then prefix = prefix .. "S+" end

  local code = tostring(ev.code or "")
  local baseFromCode = nil
  if code:match("^Key([A-Z])$") then
    baseFromCode = code:match("^Key([A-Z])$"):lower()
  elseif code:match("^Digit([0-9])$") then
    baseFromCode = code:match("^Digit([0-9])$")
  elseif code:match("^Numpad([0-9])$") then
    baseFromCode = code:match("^Numpad([0-9])$")
  elseif code:match("^F([0-9]+)$") then
    baseFromCode = code:lower()
  elseif code == "ArrowLeft" then baseFromCode = "left"
  elseif code == "ArrowRight" then baseFromCode = "right"
  elseif code == "ArrowUp" then baseFromCode = "up"
  elseif code == "ArrowDown" then baseFromCode = "down"
  elseif code == "Delete" then baseFromCode = "delete"
  elseif code == "Backspace" then baseFromCode = "backspace"
  elseif code == "Escape" then baseFromCode = "escape"
  elseif code == "Enter" or code == "NumpadEnter" then baseFromCode = "enter"
  elseif code == "Space" then baseFromCode = "space"
  elseif code == "Minus" or code == "NumpadSubtract" then baseFromCode = "-"
  elseif code == "Equal" then baseFromCode = "="
  elseif code == "NumpadAdd" then baseFromCode = "+"
  end

  if baseFromCode then
    list[#list + 1] = prefix .. baseFromCode
  end

  -- Tambien evaluar el caracter real producido por el teclado (ej. '+', '-', ')', '=' en teclado en espanol)
  local ch = ev.key or ev.character
  if type(ch) == "string" and #ch == 1 and ch:byte(1) >= 33 then
    local lowCh = ch:lower()
    local cand1 = prefix .. lowCh
    if cand1 ~= list[1] then list[#list + 1] = cand1 end
    -- En Aseprite un caracter como "+" sin Shift explicito en el string (ej. shortcut="+")
    local prefixNoShift = ""
    if ev.ctrlKey or (app.os and app.os.macos and ev.metaKey) then prefixNoShift = prefixNoShift .. "C+" end
    if ev.altKey then prefixNoShift = prefixNoShift .. "A+" end
    local cand2 = prefixNoShift .. lowCh
    if cand2 ~= list[1] and cand2 ~= list[2] then
      list[#list + 1] = cand2
    end
  end

  return list
end

--------------------------------------------------------------------------------
-- Estado Principal de la Aplicacion Todo-en-Uno (v3)
--------------------------------------------------------------------------------
local savedWin = F.loadWinPrefs(WIN_PREF_KEY)
local lastValidBounds = savedWin and F.clampSavedBounds(savedWin.x, savedWin.y, savedWin.w, savedWin.h, 360, 240) or nil
local isReadyForBounds = false
local isClosing = false
local boundsTimer = nil
local boundsDirtyTicks = 0

local dlg = nil
local animTimer = nil
local attachedSprite = nil
local spriteChangeListener = nil
local siteChangeListener = nil
local afterCmdListener = nil
local isInternalChange = false
local lastObservedAseToolId = nil
local lastObservedFrameNum = nil
local lastVisSignature = nil
local lastVisCheckClock = 0
local cursorInsideCanvas = false

-- Herramientas soportadas:
-- "pencil", "eraser", "eyedropper", "bucket", "hand",
-- y las 5 variantes de seleccion: "rect_marquee", "ellipse_marquee", "lasso", "poly_lasso", "magic_wand"
local activeTool = "pencil"
local lastSelectVariant = (savedWin and savedWin.lastSelectVariant) or "rect_marquee"
local wandContiguous = true

-- Tamanos independientes y practicos para Lapiz y Borrador + Forma
local pencilSize = (savedWin and type(savedWin.pencilSize) == "number") and savedWin.pencilSize or 1
local eraserSize = (savedWin and type(savedWin.eraserSize) == "number") and savedWin.eraserSize or 4
local brushShape = (savedWin and savedWin.brushShape == "square") and "square" or "circle"
local isDraggingSizeSlider = false

local refMode = (savedWin and type(savedWin.refMode) == "number") and savedWin.refMode or 1
-- refMode: 1 = Ref 80% respetando jerarquia, 2 = Ref 100% real, 3 = Solo capa activa
local showRowLabels = (not savedWin or savedWin.showRowLabels ~= false)
local labelsOnRight = (savedWin and savedWin.labelsOnRight == true) or false
local tagBoxWidth = (savedWin and type(savedWin.tagBoxWidth) == "number") and math.max(54, math.min(280, savedWin.tagBoxWidth)) or 116
local showPlaybackDock = (not savedWin or savedWin.showPlaybackDock ~= false)
local dockWidth = (savedWin and type(savedWin.dockWidth) == "number") and math.max(148, math.min(380, savedWin.dockWidth)) or 196
local bgMode = (savedWin and type(savedWin.bgMode) == "number") and savedWin.bgMode or 1

local draggingTagSplitter = false
local draggingDockSplitter = false
local splitterDragStartX = 0
local splitterOrigWidth = 0

-- Vistas: "grid", "crop", "tags"
local viewMode = "grid"
local cropShowGhost = true
local cropZoom = nil -- nil = auto-ajustar al abrir modo recorte, luego libre 1x..24x con rueda
local cropPanX = 0
local cropPanY = 0
local isCropPanning = false
local cropPanStartMX, cropPanStartMY = 0, 0
local cropPanOrigX, cropPanOrigY = 0, 0

-- Zoom y scroll de la cuadricula
local gridZoom = (savedWin and type(savedWin.gridZoom) == "number") and savedWin.gridZoom or 2
local gridScrollX = 0
local gridScrollY = 0

-- Filtro de Tags
local tagScope = (savedWin and type(savedWin.tagScope) == "string") and savedWin.tagScope or "all"
local allGroups = {}
local allLeafRows = {}
local activeRows = {}
local customCheckedGroups = {}

-- Recorte por sprite
if type(_G.__PYXEL_CROP_BY_SPRITE) ~= "table" then
  _G.__PYXEL_CROP_BY_SPRITE = {}
end
local cropX, cropY, cropW, cropH = 0, 0, 32, 32
local cropOriginalRect = nil
local cropUndoStack = {}
local cropRedoStack = {}

-- Caches perezosos respetando jerarquia exacta + Onion Skin tintado
local visibleLayersCache = nil
local activeEditLayer = nil
local cacheActByFrame = {}
local cacheComp80ByFrame = {}
local cacheComp100ByFrame = {}
local cacheOnionRedByFrame = {}
local cacheOnionBlueByFrame = {}
local cropGhostCache = nil

-- Onion Skin: 0 = OFF, 1 = Anterior (Rojo), 2 = Anterior + Siguiente (Rojo + Azul)
local onionMode = (savedWin and type(savedWin.onionMode) == "number") and savedWin.onionMode or 0

-- Estado de Playback con reloj real os.clock()
local playRowIdx = 1
local playColIdx = 1
local playPingDir = 1
local isPlaying = true
local loopPingPong = false
local elapsedSec = 0
local lastTickClock = os.clock()
local previewZoom = nil
local flipX = false
local autoFollowRow = true
local statusNotice = nil
local statusNoticeUntil = 0

-- Interaccion y Proteccion de Doble Clic limpio
local hoverZone = nil
local hoverCellInfo = nil
local spaceHeld = false
local isPaintingStroke = false
local strokeIsErase = false
local strokePixelVal = 0
local strokeBuffers = {}
local strokePreImages = {}
local strokeDraggedPixels = 0
local strokeLastCell = nil
local lastSingleTapInfo = nil -- { clock, frameNum, preImg } para revertir puntito accidental en doble clic

local isPanning = false
local panStartMouseX, panStartMouseY = 0, 0
local panStartScrollX, panStartScrollY = 0, 0
local vSbDragging = false
local vSbDragOffset = 0
local hSbDragging = false
local hSbDragOffset = 0
local tagPickerScrollY = 0

-- Sistema de Mascara de Seleccion Pixel-Exacta (soporta Rect, Elipse, Lazo, Poligono y Varita + Shift/Alt)
local selMask = nil     -- tabla hash: selMask[gy * 65536 + gx] = true
local selBounds = nil   -- { gx1, gy1, gx2, gy2 }
local selCombineMode = "replace" -- "replace", "add" (Shift), "sub" (Alt)
local isDraggingShapeSel = false
local selStartGX, selStartGY = 0, 0
local selCurGX, selCurGY = 0, 0
local lassoPoints = {}  -- { {gx, gy}, ... } para Lazo libre y Lazo poligonal
local isPolyLassoActive = false

local isMovingSelection = false
local moveDragStartGX, moveDragStartGY = 0, 0
local floatingSel = nil -- { baseGX, baseGY, offsetX, offsetY, w, h, img=Image, maskRel={}, clearedBuffers={} }
local clipboardData = nil -- { w, h, img=Image, maskRel={} }

-- Estado de arrastre de tiradores de Recorte X/Y
local cropDragMode = nil
local cropDragStartMX, cropDragStartMY = 0, 0
local cropDragOrigRect = nil
local cropDragBefore = nil
local cropViewOriginX, cropViewOriginY = 0, 0

local uiZones = {}

function F.isSelectionTool(t)
  return t == "rect_marquee" or t == "ellipse_marquee" or t == "lasso" or t == "poly_lasso" or t == "magic_wand"
end

function F.currentBrushSize()
  if activeTool == "eraser" then return eraserSize end
  return pencilSize
end

function F.setCurrentBrushSize(v)
  v = math.max(1, math.min(32, math.floor(v + 0.5)))
  if activeTool == "eraser" then
    eraserSize = v
  else
    pencilSize = v
  end
end

function F.showTempNotice(msg, durationSec)
  statusNotice = msg
  statusNoticeUntil = os.clock() + (durationSec or 2.2)
end

--------------------------------------------------------------------------------
-- Utilidades de Color, Imagen y Cache con Jerarquia Real de Capas + zIndex
--------------------------------------------------------------------------------
function F.getClearColor(spr)
  if spr and spr.colorMode == ColorMode.INDEXED then
    return spr.transparentColor or 0
  end
  return 0
end

function F.makeSpec(spr, w, h)
  local spec = ImageSpec(spr.spec)
  spec.width = math.max(1, w)
  spec.height = math.max(1, h)
  return spec
end

function F.colorToPixel(spr, col, isErase)
  if isErase then return F.getClearColor(spr) end
  col = col or app.fgColor
  if spr.colorMode == ColorMode.INDEXED then
    local idx = 0
    pcall(function() idx = col.index end)
    return idx or 0
  elseif spr.colorMode == ColorMode.GRAYSCALE then
    local g, a = 255, 255
    pcall(function() g = col.gray; a = col.alpha end)
    if (a or 255) == 0 then return 0 end
    return app.pixelColor.graya(g or 255, a or 255)
  else
    local r, g, b, a = 255, 255, 255, 255
    pcall(function() r = col.red; g = col.green; b = col.blue; a = col.alpha end)
    if (a or 255) == 0 then return 0 end
    return app.pixelColor.rgba(r or 255, g or 255, b or 255, a or 255)
  end
end

function F.pixelToColor(spr, pxVal)
  if spr.colorMode == ColorMode.INDEXED then
    return Color{ index = pxVal }
  elseif spr.colorMode == ColorMode.GRAYSCALE then
    return Color{ gray = app.pixelColor.grayaV(pxVal), alpha = app.pixelColor.grayaA(pxVal) }
  else
    return Color{
      r = app.pixelColor.rgbaR(pxVal),
      g = app.pixelColor.rgbaG(pxVal),
      b = app.pixelColor.rgbaB(pxVal),
      a = app.pixelColor.rgbaA(pxVal)
    }
  end
end

function F.invalidateFrameCache(frameNum)
  if frameNum then
    cacheActByFrame[frameNum] = nil
    cacheComp80ByFrame[frameNum] = nil
    cacheComp100ByFrame[frameNum] = nil
    cacheOnionRedByFrame[frameNum] = nil
    cacheOnionBlueByFrame[frameNum] = nil
  else
    visibleLayersCache = nil
    cacheActByFrame = {}
    cacheComp80ByFrame = {}
    cacheComp100ByFrame = {}
    cacheOnionRedByFrame = {}
    cacheOnionBlueByFrame = {}
    cropGhostCache = nil
  end
end

-- Recorre la jerarquia exactamente de abajo hacia arriba (orden real de renderizado de Aseprite)
-- NOTA: Los grupos/carpetas NO multiplican opacidad 0 (en .ase los grupos no usan layer.opacity)
function F.collectVisibleLayers(container, parentVis, out)
  for i = 1, #container.layers do
    local lyr = container.layers[i]
    local vis = parentVis and lyr.isVisible
    if lyr.isGroup then
      if vis then
        F.collectVisibleLayers(lyr, vis, out)
      end
    else
      local isTm = false
      pcall(function() isTm = (lyr.isTilemap == true) end)
      if vis and not isTm then
        local op = 255
        pcall(function() if lyr.opacity then op = lyr.opacity end end)
        out[#out + 1] = {
          layer = lyr,
          orderIndex = #out + 1,
          layerOpacity = op,
          blendMode = lyr.blendMode or BlendMode.NORMAL,
        }
      end
    end
  end
end

function F.findTopImageLayerInGroup(grp, requireVis)
  for i = #grp.layers, 1, -1 do
    local ch = grp.layers[i]
    if not requireVis or ch.isVisible then
      if ch.isGroup then
        local f = F.findTopImageLayerInGroup(ch, requireVis)
        if f then return f end
      else
        local isTm = false
        pcall(function() isTm = (ch.isTilemap == true) end)
        if not isTm then return ch end
      end
    end
  end
  return nil
end

function F.resolveEditableLayer(spr)
  if not spr then return nil end
  local cand = app.activeLayer
  if cand and cand.sprite == spr then
    if not cand.isGroup then
      local isTm = false
      pcall(function() isTm = (cand.isTilemap == true) end)
      if not isTm then return cand end
    else
      local v = F.findTopImageLayerInGroup(cand, true)
      if v then return v end
      local any = F.findTopImageLayerInGroup(cand, false)
      if any then return any end
    end
  end
  local topV = F.findTopImageLayerInGroup(spr, true)
  if topV then return topV end
  return F.findTopImageLayerInGroup(spr, false)
end

function F.ensureLayersResolved()
  if not F.isSpriteAlive(attachedSprite) then return end
  local curAct = F.resolveEditableLayer(attachedSprite)
  if curAct ~= activeEditLayer or not visibleLayersCache then
    activeEditLayer = curAct
    visibleLayersCache = {}
    F.collectVisibleLayers(attachedSprite, true, visibleLayersCache)
    cacheActByFrame = {}
    cacheComp80ByFrame = {}
    cacheComp100ByFrame = {}
    cacheOnionRedByFrame = {}
    cacheOnionBlueByFrame = {}
    cropGhostCache = nil
  end
end

function F.getActiveCellImage(frameNum)
  if strokeBuffers[frameNum] then return strokeBuffers[frameNum] end
  local cached = cacheActByFrame[frameNum]
  if cached then return cached end

  F.ensureLayersResolved()
  local spr = attachedSprite
  local img = Image(F.makeSpec(spr, cropW, cropH))
  img:clear(F.getClearColor(spr))

  if activeEditLayer and frameNum >= 1 and frameNum <= #spr.frames then
    local cel = activeEditLayer:cel(frameNum)
    if cel and cel.image then
      img:drawImage(
        cel.image,
        Point(cel.position.x - cropX, cel.position.y - cropY),
        255,
        BlendMode.SRC
      )
    end
  end
  cacheActByFrame[frameNum] = img
  return img
end

-- Compositor con JERARQUIA REAL + cel.zIndex:
-- La capa activa se dibuja en su posicion jerarquica verdadera (debajo de cabello/herramientas si corresponde,
-- y encima de torso/piernas si corresponde), atenuando unicamente las capas de referencia al 80% en modo 1.
function F.getDisplayCellImage(frameNum, modeOverride)
  local mode = modeOverride or refMode
  local hasLiveStroke = (strokeBuffers[frameNum] ~= nil)

  if mode == 3 then
    return F.getActiveCellImage(frameNum)
  end

  if not hasLiveStroke then
    if mode == 1 and cacheComp80ByFrame[frameNum] then
      return cacheComp80ByFrame[frameNum]
    elseif mode == 2 and cacheComp100ByFrame[frameNum] then
      return cacheComp100ByFrame[frameNum]
    end
  end

  F.ensureLayersResolved()
  local spr = attachedSprite
  local comp = Image(F.makeSpec(spr, cropW, cropH))
  comp:clear(F.getClearColor(spr))

  if frameNum >= 1 and frameNum <= #spr.frames then
    -- Si es modo 100% sin trazo vivo en curso, usar el renderizador C++ nativo de Aseprite (100% identico al lienzo)
    if mode == 2 and not hasLiveStroke then
      pcall(function()
        comp:drawSprite(spr, frameNum, Point(-cropX, -cropY))
      end)
      cacheComp100ByFrame[frameNum] = comp
      return comp
    end

    -- Construir plan de render respetando orden exacto de capas + cel.zIndex
    local plan = {}
    local seenActiveInVis = false

    for _, entry in ipairs(visibleLayersCache or {}) do
      local isAct = (entry.layer == activeEditLayer)
      if isAct then seenActiveInVis = true end

      if isAct and hasLiveStroke then
        local z = 0
        local origCel = entry.layer:cel(frameNum)
        local celOp = 255
        if origCel then
          pcall(function()
            z = origCel.zIndex or 0
            celOp = origCel.opacity or 255
          end)
        end
        local op = math.floor((entry.layerOpacity * celOp) / 255 + 0.5)
        plan[#plan + 1] = {
          sortKey = entry.orderIndex + z,
          tieKey = entry.orderIndex,
          liveImg = strokeBuffers[frameNum],
          opacity = op,
          blendMode = entry.blendMode,
        }
      else
        local cel = entry.layer:cel(frameNum)
        if cel and cel.image then
          local z = 0
          local celOp = 255
          pcall(function()
            z = cel.zIndex or 0
            celOp = cel.opacity or 255
          end)
          local op = math.floor((entry.layerOpacity * celOp) / 255 + 0.5)
          if not isAct and mode == 1 then
            op = math.floor(op * 0.80 + 0.5)
          end
          if op > 0 then
            plan[#plan + 1] = {
              sortKey = entry.orderIndex + z,
              tieKey = entry.orderIndex,
              cel = cel,
              opacity = op,
              blendMode = entry.blendMode,
            }
          end
        end
      end
    end

    -- Si la capa activa estaba oculta pero el usuario esta pintando en ella, mostrar su trazo vivo
    if hasLiveStroke and not seenActiveInVis and activeEditLayer then
      plan[#plan + 1] = {
        sortKey = 9999,
        tieKey = 9999,
        liveImg = strokeBuffers[frameNum],
        opacity = 255,
        blendMode = BlendMode.NORMAL,
      }
    end

    table.sort(plan, function(a, b)
      if a.sortKey ~= b.sortKey then return a.sortKey < b.sortKey end
      return a.tieKey < b.tieKey
    end)

    for _, item in ipairs(plan) do
      if item.liveImg then
        comp:drawImage(item.liveImg, Point(0, 0), item.opacity, item.blendMode)
      else
        comp:drawImage(
          item.cel.image,
          Point(item.cel.position.x - cropX, item.cel.position.y - cropY),
          item.opacity,
          item.blendMode
        )
      end
    end
  end

  if not hasLiveStroke then
    if mode == 1 then
      cacheComp80ByFrame[frameNum] = comp
    else
      cacheComp100ByFrame[frameNum] = comp
    end
  end
  return comp
end

-- Generador con cache de silueta tintada para Onion Skin (Rojo = frame anterior, Azul = frame siguiente)
function F.getTintedOnionImage(frameNum, isNextBlue)
  local cacheTbl = isNextBlue and cacheOnionBlueByFrame or cacheOnionRedByFrame
  if not strokeBuffers[frameNum] and cacheTbl[frameNum] then
    return cacheTbl[frameNum]
  end

  local src = F.getDisplayCellImage(frameNum, (refMode == 3) and 3 or 2)
  local spr = attachedSprite
  if spr.colorMode ~= ColorMode.RGB then
    return src
  end

  local tinted = Image(F.makeSpec(spr, cropW, cropH))
  tinted:clear(0)
  local tr = isNextBlue and 55  or 235
  local tg = isNextBlue and 165 or 68
  local tb = isNextBlue and 250 or 85

  if not src:isEmpty() then
    for y = 0, cropH - 1 do
      for x = 0, cropW - 1 do
        local px = src:getPixel(x, y)
        local a = app.pixelColor.rgbaA(px)
        if a > 0 then
          local r = math.floor(app.pixelColor.rgbaR(px) * 0.35 + tr * 0.65)
          local g = math.floor(app.pixelColor.rgbaG(px) * 0.35 + tg * 0.65)
          local b = math.floor(app.pixelColor.rgbaB(px) * 0.35 + tb * 0.65)
          local outA = math.floor(a * 0.45)
          tinted:drawPixel(x, y, app.pixelColor.rgba(r, g, b, outA))
        end
      end
    end
  end

  if not strokeBuffers[frameNum] then
    cacheTbl[frameNum] = tinted
  end
  return tinted
end

function F.composeCellWithOnion(row, colIdx, baseMode)
  local fNum = row.from + (colIdx - 1)
  local baseImg = F.getDisplayCellImage(fNum, baseMode)
  if onionMode == 0 or row.length <= 1 then
    return baseImg
  end

  local spr = attachedSprite
  local clearCol = F.getClearColor(spr)
  local onionBuf = Image(F.makeSpec(spr, cropW, cropH))
  onionBuf:clear(clearCol)

  local prevCol = (colIdx > 1) and (colIdx - 1) or row.length
  if prevCol ~= colIdx then
    local prevOnion = F.getTintedOnionImage(row.from + prevCol - 1, false)
    onionBuf:drawImage(prevOnion, Point(0, 0), (spr.colorMode == ColorMode.RGB) and 255 or 95, BlendMode.NORMAL)
  end

  if onionMode == 2 then
    local nextCol = (colIdx < row.length) and (colIdx + 1) or 1
    if nextCol ~= colIdx and nextCol ~= prevCol then
      local nextOnion = F.getTintedOnionImage(row.from + nextCol - 1, true)
      onionBuf:drawImage(nextOnion, Point(0, 0), (spr.colorMode == ColorMode.RGB) and 255 or 75, BlendMode.NORMAL)
    end
  end

  -- Aplicar Onion SOLO fuera del personaje actual (donde baseImg es 100% transparente)
  -- para que nunca multiplique ni tina los colores internos del personaje (ni en Ref:80%).
  local out = Image(F.makeSpec(spr, cropW, cropH))
  out:clear(clearCol)
  local isRGB = (spr.colorMode == ColorMode.RGB)
  local isGray = (spr.colorMode == ColorMode.GRAYSCALE)

  for y = 0, cropH - 1 do
    for x = 0, cropW - 1 do
      local bPx = baseImg:getPixel(x, y)
      local hasBase = false
      if isRGB then
        hasBase = (app.pixelColor.rgbaA(bPx) > 0)
      elseif isGray then
        hasBase = (app.pixelColor.grayaA(bPx) > 0)
      else
        hasBase = (bPx ~= clearCol)
      end

      if hasBase then
        out:drawPixel(x, y, bPx)
      else
        local oPx = onionBuf:getPixel(x, y)
        if oPx ~= clearCol then
          out:drawPixel(x, y, oPx)
        end
      end
    end
  end

  return out
end

function F.commitFrameBuffersToSprite(buffersByFrame, txLabel)
  if not F.isSpriteAlive(attachedSprite) then return false end
  F.ensureLayersResolved()
  if not activeEditLayer then return false end

  local hasAny = false
  for _ in pairs(buffersByFrame) do hasAny = true; break end
  if not hasAny then return false end

  local spr = attachedSprite
  local clearCol = F.getClearColor(spr)
  isInternalChange = true

  local layer = activeEditLayer
  local prevEditable = layer.isEditable
  local ok, err = pcall(function()
    if not prevEditable then layer.isEditable = true end

    app.transaction(txLabel or "Editar en Cuadricula Pyxel", function()
      for frameNum, cellImg in pairs(buffersByFrame) do
        if frameNum >= 1 and frameNum <= #spr.frames then
          -- Conservar tambien los pixeles de la cel que sobresalen del lienzo.
          local existing = layer:cel(frameNum)
          local x, y = cropX, cropY
          local right, bottom = cropX + cropW, cropY + cropH
          if existing then
            local rect = existing.bounds
            x, y = math.min(x, rect.x), math.min(y, rect.y)
            right = math.max(right, rect.x + rect.width)
            bottom = math.max(bottom, rect.y + rect.height)
          end
          local fullImg = Image(F.makeSpec(spr, right - x, bottom - y))
          fullImg:clear(clearCol)
          if existing then
            fullImg:drawImage(existing.image, Point(existing.position.x - x, existing.position.y - y), 255, BlendMode.SRC)
          end

          fullImg:clear(Rectangle(cropX - x, cropY - y, cropW, cropH), clearCol)
          fullImg:drawImage(cellImg, Point(cropX - x, cropY - y), 255, BlendMode.SRC)

          if fullImg:isEmpty() then
            if existing then spr:deleteCel(layer, frameNum) end
          else
            local sb = fullImg:shrinkBounds(clearCol)
            if sb and sb.width > 0 and sb.height > 0 then
              local trimmed = Image(fullImg, sb)
              spr:newCel(layer, frameNum, trimmed, Point(x + sb.x, y + sb.y))
            elseif existing then
              spr:deleteCel(layer, frameNum)
            end
          end
        end
      end
    end)
  end)

  -- Restaurar el bloqueo incluso si la transaccion se revierte.
  local restored, restoreError = true, nil
  if not prevEditable then
    restored, restoreError = pcall(function() layer.isEditable = false end)
  end
  isInternalChange = false
  if not ok or not restored then
    F.invalidateFrameCache()
    local message = not ok and tr("No se pudo editar la cuadricula.", "Grid edit failed.") or ""
    if not ok then message = message .. " " .. tostring(err) end
    if not restored then
      message = message .. tr(" No se pudo bloquear la capa. ", " Could not lock the layer. ") .. tostring(restoreError)
    end
    app.alert(message)
    return false
  end

  for frameNum, cellImg in pairs(buffersByFrame) do
    F.invalidateFrameCache(frameNum)
    cacheActByFrame[frameNum] = Image(cellImg)
  end
  cropGhostCache = nil
  pcall(function() app.refresh() end)
  return true
end

--------------------------------------------------------------------------------
-- Jerarquia de Tags con Herencia de Color del Grupo Padre
--------------------------------------------------------------------------------
function F.rebuildTagsAndRows()
  allGroups = {}
  allLeafRows = {}
  activeRows = {}
  if not F.isSpriteAlive(attachedSprite) then return end
  local spr = attachedSprite

  if #spr.tags == 0 then
    local single = {
      name = "Timeline",
      groupName = "Timeline",
      groupId = "Timeline",
      displayPath = "Timeline",
      shortLabel = "Timeline",
      from = 1,
      to = #spr.frames,
      length = #spr.frames,
      color = PAL.accent,
      aniDir = AniDir.FORWARD,
    }
    allGroups = { { id = "Timeline", name = "Timeline", count = 1, color = PAL.accent } }
    allLeafRows = { single }
    activeRows = { single }
    return
  end

  local rawNodes = {}
  local hasNamedTags = false
  for i = 1, #spr.tags do
    local t = spr.tags[i]
    local ok, fr, to, nm = pcall(function()
      return t.fromFrame.frameNumber, t.toFrame.frameNumber, t.name
    end)
    if ok and fr and to then
      nm = (nm and nm ~= "") and nm or "Tag"
      if nm:lower() ~= "tag" then hasNamedTags = true end
      local rawCol = nil
      local adir = AniDir.FORWARD
      pcall(function()
        rawCol = t.color
        if t.aniDir then adir = t.aniDir end
      end)
      rawNodes[#rawNodes + 1] = {
        tag = t,
        name = nm,
        from = fr,
        to = to,
        length = to - fr + 1,
        origIndex = i,
        rawColor = rawCol,
        aniDir = adir,
        children = {},
        parent = nil,
      }
    end
  end

  local nodes = {}
  for _, n in ipairs(rawNodes) do
    if (not hasNamedTags) or (n.name:lower() ~= "tag") then
      nodes[#nodes + 1] = n
    end
  end

  for _, child in ipairs(nodes) do
    local bestParent = nil
    for _, cand in ipairs(nodes) do
      if cand ~= child and cand.from <= child.from and cand.to >= child.to then
        local valid = (cand.length > child.length) or
                      (cand.length == child.length and cand.origIndex < child.origIndex)
        if valid then
          if not bestParent or cand.length < bestParent.length or
             (cand.length == bestParent.length and cand.origIndex > bestParent.origIndex) then
            bestParent = cand
          end
        end
      end
    end
    if bestParent then
      child.parent = bestParent
      bestParent.children[#bestParent.children + 1] = child
    end
  end

  local function resolveInheritedColor(node)
    local cur = node
    while cur do
      if F.isMeaningfulTagColor(cur.rawColor) then
        return cur.rawColor
      end
      cur = cur.parent
    end
    return PAL.accent
  end

  local function sortList(list)
    table.sort(list, function(a, b)
      if a.from ~= b.from then return a.from < b.from end
      if a.length ~= b.length then return a.length > b.length end
      return a.origIndex < b.origIndex
    end)
    for _, n in ipairs(list) do sortList(n.children) end
  end

  local roots = {}
  for _, n in ipairs(nodes) do
    if not n.parent then roots[#roots + 1] = n end
  end
  sortList(roots)

  local groupOrder = {}
  local groupMap = {}

  local function traverse(list, rootGroup, prefix)
    for _, n in ipairs(list) do
      local topGrp = rootGroup or n
      local gid = topGrp.name .. ":" .. tostring(topGrp.from)
      if not groupMap[gid] then
        local gCol = resolveInheritedColor(topGrp)
        groupMap[gid] = {
          id = gid,
          name = topGrp.name,
          from = topGrp.from,
          to = topGrp.to,
          count = 0,
          color = gCol,
        }
        groupOrder[#groupOrder + 1] = groupMap[gid]
        if customCheckedGroups[gid] == nil then
          customCheckedGroups[gid] = true
        end
      end

      local path = (prefix ~= "") and (prefix .. " / " .. n.name) or n.name
      if #n.children == 0 then
        groupMap[gid].count = groupMap[gid].count + 1
        allLeafRows[#allLeafRows + 1] = {
          name = n.name,
          groupName = topGrp.name,
          groupId = gid,
          displayPath = path,
          shortLabel = path,
          from = n.from,
          to = n.to,
          length = n.length,
          color = resolveInheritedColor(n),
          aniDir = n.aniDir,
        }
      else
        traverse(n.children, topGrp, path)
      end
    end
  end
  traverse(roots, nil, "")
  allGroups = groupOrder

  if tagScope == "all" then
    for _, r in ipairs(allLeafRows) do activeRows[#activeRows + 1] = r end
  elseif tagScope == "group" then
    local curF = (app.activeFrame and app.activeFrame.sprite == spr) and app.activeFrame.frameNumber or 1
    local curGid = nil
    for _, r in ipairs(allLeafRows) do
      if curF >= r.from and curF <= r.to then curGid = r.groupId; break end
    end
    if not curGid and #allGroups > 0 then curGid = allGroups[1].id end
    for _, r in ipairs(allLeafRows) do
      if r.groupId == curGid then activeRows[#activeRows + 1] = r end
    end
  else
    for _, r in ipairs(allLeafRows) do
      if customCheckedGroups[r.groupId] then activeRows[#activeRows + 1] = r end
    end
    if #activeRows == 0 and #allLeafRows > 0 then
      activeRows[1] = allLeafRows[1]
    end
  end

  if playRowIdx > #activeRows then playRowIdx = math.max(1, #activeRows) end
  if activeRows[playRowIdx] and playColIdx > activeRows[playRowIdx].length then
    playColIdx = 1
  end
end

--------------------------------------------------------------------------------
-- Auto-Recorte y Configuracion de Recorte
--------------------------------------------------------------------------------
function F.computeAutoCrop(rowsToScan, marginPx)
  if not F.isSpriteAlive(attachedSprite) then return Rectangle(0, 0, 32, 32) end
  F.ensureLayersResolved()
  local spr = attachedSprite
  local clearCol = F.getClearColor(spr)
  local minX, minY = spr.width, spr.height
  local maxX, maxY = -1, -1

  local list = (rowsToScan and #rowsToScan > 0) and rowsToScan or activeRows
  local visited = {}
  local count = 0

  for _, r in ipairs(list) do
    for f = r.from, r.to do
      if not visited[f] and f >= 1 and f <= #spr.frames then
        visited[f] = true
        count = count + 1
        if count <= 180 then
          for _, entry in ipairs(visibleLayersCache or {}) do
            local cel = entry.layer:cel(f)
            if cel and cel.image and not cel.image:isEmpty() then
              local sb = cel.image:shrinkBounds(clearCol)
              if sb and sb.width > 0 and sb.height > 0 then
                local x1 = cel.position.x + sb.x
                local y1 = cel.position.y + sb.y
                local x2 = x1 + sb.width - 1
                local y2 = y1 + sb.height - 1
                if x1 < minX then minX = x1 end
                if y1 < minY then minY = y1 end
                if x2 > maxX then maxX = x2 end
                if y2 > maxY then maxY = y2 end
              end
            end
          end
        end
      end
    end
  end

  if maxX < minX or maxY < minY then
    return Rectangle(0, 0, spr.width, spr.height)
  end

  local m = marginPx or 3
  local rx1 = math.max(0, minX - m)
  local ry1 = math.max(0, minY - m)
  local rx2 = math.min(spr.width - 1, maxX + m)
  local ry2 = math.min(spr.height - 1, maxY + m)
  return Rectangle(rx1, ry1, math.max(1, rx2 - rx1 + 1), math.max(1, ry2 - ry1 + 1))
end

function F.clearSelectionState()
  selMask = nil
  selBounds = nil
  isDraggingShapeSel = false
  lassoPoints = {}
  isPolyLassoActive = false
  floatingSel = nil
end

function F.setCropRect(nx, ny, nw, nh)
  if not F.isSpriteAlive(attachedSprite) then return end
  local spr = attachedSprite
  nx = math.max(0, math.min(spr.width - 1, math.floor(nx + 0.5)))
  ny = math.max(0, math.min(spr.height - 1, math.floor(ny + 0.5)))
  nw = math.max(1, math.min(spr.width - nx, math.floor(nw + 0.5)))
  nh = math.max(1, math.min(spr.height - ny, math.floor(nh + 0.5)))

  if nx ~= cropX or ny ~= cropY or nw ~= cropW or nh ~= cropH then
    cropX, cropY, cropW, cropH = nx, ny, nw, nh
    cacheActByFrame = {}
    cacheComp80ByFrame = {}
    cacheComp100ByFrame = {}
    cacheOnionRedByFrame = {}
    cacheOnionBlueByFrame = {}
    previewZoom = nil
    F.clearSelectionState()
  end
end

function F.currentCropRect()
  return { x = cropX, y = cropY, w = cropW, h = cropH }
end

function F.validCropRect(r)
  return type(r) == "table"
    and type(r.x) == "number" and r.x == r.x and math.abs(r.x) < math.huge
    and type(r.y) == "number" and r.y == r.y and math.abs(r.y) < math.huge
    and type(r.w) == "number" and r.w > 0 and r.w < math.huge
    and type(r.h) == "number" and r.h > 0 and r.h < math.huge
end

function F.sameCropRect(a, b)
  return F.validCropRect(a) and F.validCropRect(b)
    and a.x == b.x and a.y == b.y and a.w == b.w and a.h == b.h
end

function F.getCropFileKey(spr)
  local filename = spr.filename
  if not filename or filename == "" or not app.fs.isFile(filename) then return nil end
  if app.os and app.os.windows then
    filename = filename:gsub("\\", "/"):lower()
    if not filename:match("^%a:/") and filename:sub(1, 2) ~= "//" then return nil end
  elseif filename:sub(1, 1) ~= "/" then
    return nil
  end
  return filename
end

function F.rememberCrop(spr)
  if not F.isSpriteAlive(spr) then return end
  local rect = F.currentCropRect()
  -- La identidad de userdata cambia entre aperturas; sprite.id es estable.
  _G.__PYXEL_CROP_BY_SPRITE[spr.id] = rect
  local fileKey = F.getCropFileKey(spr)
  if fileKey then
    local savedFiles = F.loadWinPrefs(CROP_PREF_KEY) or {}
    if not F.sameCropRect(savedFiles[fileKey], rect) then
      savedFiles[fileKey] = rect
      F.saveWinPrefs(CROP_PREF_KEY, savedFiles)
    end
  end
end

function F.initCropForSprite(spr)
  local sessionCrops = _G.__PYXEL_CROP_BY_SPRITE
  local saved = sessionCrops[spr.id]
  if not F.validCropRect(saved) then
    -- Migrar el recorte de las versiones que usaban userdata como clave.
    for key, rect in pairs(sessionCrops) do
      if type(key) == "userdata" and F.validCropRect(rect) then
        local ok, same = pcall(function() return key == spr end)
        if ok and same then
          saved = rect
          break
        end
      end
    end
  end
  if not F.validCropRect(saved) then
    local savedFiles = F.loadWinPrefs(CROP_PREF_KEY)
    local fileKey = F.getCropFileKey(spr)
    if savedFiles and fileKey then saved = savedFiles[fileKey] end
  end

  cropX, cropY, cropW, cropH = 0, 0, spr.width, spr.height
  previewZoom = nil
  if F.validCropRect(saved) then
    F.setCropRect(saved.x, saved.y, saved.w, saved.h)
  else
    local usedSel = false
    pcall(function()
      if spr.selection and not spr.selection.isEmpty then
        local sb = spr.selection.bounds
        if sb.width > 0 and sb.height > 0 and (sb.width < spr.width or sb.height < spr.height) then
          F.setCropRect(sb.x, sb.y, sb.width, sb.height)
          usedSel = true
        end
      end
    end)
    if not usedSel then
      local autoR = F.computeAutoCrop(activeRows, 3)
      F.setCropRect(autoR.x, autoR.y, autoR.width, autoR.height)
    end
  end
  F.rememberCrop(spr)
end

function F.beginCrop()
  if floatingSel then F.commitFloatingSelection() end
  F.clearSelectionState()
  cropOriginalRect = F.currentCropRect()
  cropUndoStack = {}
  cropRedoStack = {}
  cropDragBefore = nil
  cropDragMode = nil
  cropDragOrigRect = nil
  spaceHeld = false
  isCropPanning = false
  cropGhostCache = nil
  viewMode = "crop"
end

function F.recordCropChange(before)
  if before and not F.sameCropRect(before, F.currentCropRect()) then
    cropUndoStack[#cropUndoStack + 1] = before
    cropRedoStack = {}
  end
end

function F.undoCrop(redo)
  -- Deshacer durante el arrastre revierte todo ese gesto.
  if cropDragBefore then
    local before = cropDragBefore
    cropDragBefore = nil
    cropDragMode = nil
    cropDragOrigRect = nil
    F.setCropRect(before.x, before.y, before.w, before.h)
    return
  end
  local source = redo and cropRedoStack or cropUndoStack
  local destination = redo and cropUndoStack or cropRedoStack
  local rect = table.remove(source)
  if rect then
    destination[#destination + 1] = F.currentCropRect()
    F.setCropRect(rect.x, rect.y, rect.w, rect.h)
  end
end

function F.finishCrop(accept)
  if viewMode ~= "crop" then return end
  if not accept and cropOriginalRect then
    local r = cropOriginalRect
    F.setCropRect(r.x, r.y, r.w, r.h)
  end
  cropOriginalRect = nil
  cropUndoStack = {}
  cropRedoStack = {}
  cropDragBefore = nil
  cropDragMode = nil
  cropDragOrigRect = nil
  isCropPanning = false
  spaceHeld = false
  viewMode = "grid"
  F.rememberCrop(attachedSprite)
end

--------------------------------------------------------------------------------
-- Pinceles (Cuadrado y Circular), Bote y Las 5 Variantes de Seleccion con Mascara
--------------------------------------------------------------------------------
function F.stampBrush(img, cx, cy, sz, pxVal)
  if sz <= 1 then
    if cx >= 0 and cy >= 0 and cx < img.width and cy < img.height then
      img:drawPixel(cx, cy, pxVal)
    end
    return
  end

  local half = math.floor((sz - 1) / 2)
  local x1 = cx - half
  local y1 = cy - half
  local x2 = x1 + sz - 1
  local y2 = y1 + sz - 1

  if brushShape == "square" then
    for y = math.max(0, y1), math.min(img.height - 1, y2) do
      for x = math.max(0, x1), math.min(img.width - 1, x2) do
        img:drawPixel(x, y, pxVal)
      end
    end
  else
    local centerX = (x1 + x2) * 0.5
    local centerY = (y1 + y2) * 0.5
    local radSq = (sz * 0.5) * (sz * 0.5) + 0.15
    for y = math.max(0, y1), math.min(img.height - 1, y2) do
      local dy = y - centerY
      for x = math.max(0, x1), math.min(img.width - 1, x2) do
        local dx = x - centerX
        if (dx * dx + dy * dy) <= radSq then
          img:drawPixel(x, y, pxVal)
        end
      end
    end
  end
end

function F.drawBresenhamLine(img, x0, y0, x1, y1, sz, pxVal)
  local dx = math.abs(x1 - x0)
  local sx = (x0 < x1) and 1 or -1
  local dy = -math.abs(y1 - y0)
  local sy = (y0 < y1) and 1 or -1
  local err = dx + dy
  while true do
    F.stampBrush(img, x0, y0, sz, pxVal)
    if x0 == x1 and y0 == y1 then break end
    local e2 = 2 * err
    if e2 >= dy then err = err + dy; x0 = x0 + sx end
    if e2 <= dx then err = err + dx; y0 = y0 + sy end
  end
end

function F.floodFillCell(frameNum, startX, startY, fillPx)
  if startX < 0 or startY < 0 or startX >= cropW or startY >= cropH then return end
  local baseImg = Image(F.getActiveCellImage(frameNum))
  local targetPx = baseImg:getPixel(startX, startY)
  if targetPx == fillPx then return end

  local w, h = cropW, cropH
  local qx, qy = { startX }, { startY }
  local head, tail = 1, 1
  baseImg:drawPixel(startX, startY, fillPx)

  while head <= tail do
    local x, y = qx[head], qy[head]
    head = head + 1
    if x > 0 and baseImg:getPixel(x - 1, y) == targetPx then
      baseImg:drawPixel(x - 1, y, fillPx); tail = tail + 1; qx[tail] = x - 1; qy[tail] = y
    end
    if x + 1 < w and baseImg:getPixel(x + 1, y) == targetPx then
      baseImg:drawPixel(x + 1, y, fillPx); tail = tail + 1; qx[tail] = x + 1; qy[tail] = y
    end
    if y > 0 and baseImg:getPixel(x, y - 1) == targetPx then
      baseImg:drawPixel(x, y - 1, fillPx); tail = tail + 1; qx[tail] = x; qy[tail] = y - 1
    end
    if y + 1 < h and baseImg:getPixel(x, y + 1) == targetPx then
      baseImg:drawPixel(x, y + 1, fillPx); tail = tail + 1; qx[tail] = x; qy[tail] = y + 1
    end
  end

  F.commitFrameBuffersToSprite({ [frameNum] = baseImg }, "Bote en Cuadricula Pyxel")
end

function F.gridPixelToCell(gx, gy)
  if gx < 0 or gy < 0 or cropW <= 0 or cropH <= 0 then return nil end
  local rIdx = math.floor(gy / cropH) + 1
  local colIdx = math.floor(gx / cropW) + 1
  local row = activeRows[rIdx]
  if not row or colIdx < 1 or colIdx > row.length then return nil end
  return {
    rIdx = rIdx,
    colIdx = colIdx,
    frameNum = row.from + (colIdx - 1),
    lx = gx % cropW,
    ly = gy % cropH,
  }
end

-- Sistema de Mascara de Seleccion (clave entera = gy * 65536 + gx)
local MASK_STRIDE = 65536
function F.maskKey(gx, gy)
  return gy * MASK_STRIDE + gx
end

function F.recomputeSelBounds()
  if not selMask then selBounds = nil; return end
  local minX, minY = 999999, 999999
  local maxX, maxY = -1, -1
  local count = 0
  for k in pairs(selMask) do
    local gy = math.floor(k / MASK_STRIDE)
    local gx = k - gy * MASK_STRIDE
    if gx < minX then minX = gx end
    if gy < minY then minY = gy end
    if gx > maxX then maxX = gx end
    if gy > maxY then maxY = gy end
    count = count + 1
  end
  if count == 0 then
    selMask = nil
    selBounds = nil
  else
    selBounds = { gx1 = minX, gy1 = minY, gx2 = maxX, gy2 = maxY }
  end
end

function F.mergeNewMask(newShapeMask, mode)
  if mode == "replace" or not selMask then
    selMask = newShapeMask
  elseif mode == "add" then
    for k in pairs(newShapeMask) do selMask[k] = true end
  elseif mode == "sub" then
    for k in pairs(newShapeMask) do selMask[k] = nil end
  end
  F.recomputeSelBounds()
end

function F.buildRectMask(x1, y1, x2, y2)
  local m = {}
  local ax1, ax2 = math.max(0, math.min(x1, x2)), math.max(0, math.max(x1, x2))
  local ay1, ay2 = math.max(0, math.min(y1, y2)), math.max(0, math.max(y1, y2))
  for gy = ay1, ay2 do
    local base = gy * MASK_STRIDE
    for gx = ax1, ax2 do
      m[base + gx] = true
    end
  end
  return m
end

function F.buildEllipseMask(x1, y1, x2, y2)
  local m = {}
  local ax1, ax2 = math.max(0, math.min(x1, x2)), math.max(0, math.max(x1, x2))
  local ay1, ay2 = math.max(0, math.min(y1, y2)), math.max(0, math.max(y1, y2))
  local cx = (ax1 + ax2) * 0.5
  local cy = (ay1 + ay2) * 0.5
  local rx = math.max(0.5, (ax2 - ax1 + 1) * 0.5)
  local ry = math.max(0.5, (ay2 - ay1 + 1) * 0.5)
  for gy = ay1, ay2 do
    local dy = (gy - cy) / ry
    local base = gy * MASK_STRIDE
    for gx = ax1, ax2 do
      local dx = (gx - cx) / rx
      if (dx * dx + dy * dy) <= 1.02 then
        m[base + gx] = true
      end
    end
  end
  return m
end

function F.buildPolygonMask(pts)
  local m = {}
  if not pts or #pts < 3 then
    if pts and #pts >= 1 then
      for _, p in ipairs(pts) do
        if p[1] >= 0 and p[2] >= 0 then m[F.maskKey(p[1], p[2])] = true end
      end
    end
    return m
  end

  local minY, maxY = 999999, -1
  for _, p in ipairs(pts) do
    if p[2] < minY then minY = p[2] end
    if p[2] > maxY then maxY = p[2] end
  end
  minY = math.max(0, minY)

  local n = #pts
  for gy = minY, maxY do
    local ySample = gy + 0.5
    local nodesX = {}
    local j = n
    for i = 1, n do
      local xi, yi = pts[i][1] + 0.5, pts[i][2] + 0.5
      local xj, yj = pts[j][1] + 0.5, pts[j][2] + 0.5
      if (yi < ySample and yj >= ySample) or (yj < ySample and yi >= ySample) then
        local interX = xi + (ySample - yi) / (yj - yi) * (xj - xi)
        nodesX[#nodesX + 1] = interX
      end
      j = i
    end
    table.sort(nodesX)
    local base = gy * MASK_STRIDE
    for k = 1, #nodesX - 1, 2 do
      local xStart = math.max(0, math.floor(nodesX[k]))
      local xEnd = math.max(0, math.floor(nodesX[k + 1]))
      for gx = xStart, xEnd do
        m[base + gx] = true
      end
    end
  end

  -- Incluir tambien los bordes exactos del trazo poligonal
  for i = 1, n do
    local p1 = pts[i]
    local p2 = pts[(i % n) + 1]
    local dx = math.abs(p2[1] - p1[1])
    local sx = (p1[1] < p2[1]) and 1 or -1
    local dy = -math.abs(p2[2] - p1[2])
    local sy = (p1[2] < p2[2]) and 1 or -1
    local err = dx + dy
    local cx, cy = p1[1], p1[2]
    while true do
      if cx >= 0 and cy >= 0 then m[F.maskKey(cx, cy)] = true end
      if cx == p2[1] and cy == p2[2] then break end
      local e2 = 2 * err
      if e2 >= dy then err = err + dy; cx = cx + sx end
      if e2 <= dx then err = err + dx; cy = cy + sy end
    end
  end

  return m
end

function F.buildMagicWandMask(cellInfo, contiguous)
  local m = {}
  if not cellInfo or not F.isSpriteAlive(attachedSprite) then return m end
  local img = F.getActiveCellImage(cellInfo.frameNum)
  local targetPx = img:getPixel(cellInfo.lx, cellInfo.ly)
  local baseGX = (cellInfo.colIdx - 1) * cropW
  local baseGY = (cellInfo.rowIdx or cellInfo.rIdx - 1) * cropH
  baseGY = (cellInfo.rIdx - 1) * cropH

  if not contiguous then
    for ly = 0, cropH - 1 do
      local rowKey = (baseGY + ly) * MASK_STRIDE
      for lx = 0, cropW - 1 do
        if img:getPixel(lx, ly) == targetPx then
          m[rowKey + baseGX + lx] = true
        end
      end
    end
    return m
  end

  local visited = {}
  local qx, qy = { cellInfo.lx }, { cellInfo.ly }
  local head, tail = 1, 1
  visited[cellInfo.ly * cropW + cellInfo.lx] = true

  while head <= tail do
    local x, y = qx[head], qy[head]
    head = head + 1
    m[F.maskKey(baseGX + x, baseGY + y)] = true

    local function tryPush(nx, ny)
      if nx >= 0 and nx < cropW and ny >= 0 and ny < cropH then
        local vk = ny * cropW + nx
        if not visited[vk] and img:getPixel(nx, ny) == targetPx then
          visited[vk] = true
          tail = tail + 1; qx[tail] = nx; qy[tail] = ny
        end
      end
    end
    tryPush(x - 1, y); tryPush(x + 1, y); tryPush(x, y - 1); tryPush(x, y + 1)
  end
  return m
end

function F.isPixelInSelMask(gx, gy)
  if not selMask or gx < 0 or gy < 0 then return false end
  return selMask[gy * MASK_STRIDE + gx] == true
end

-- Operaciones sobre la Mascara Seleccionada (Mover, Borrar, Copiar, Pegar, Voltear H/V)
function F.liftSelectionIfNeeded()
  if floatingSel or not selMask or not selBounds or not F.isSpriteAlive(attachedSprite) then return end
  local x1, y1, x2, y2 = selBounds.gx1, selBounds.gy1, selBounds.gx2, selBounds.gy2
  local sw = math.max(1, x2 - x1 + 1)
  local sh = math.max(1, y2 - y1 + 1)

  local spr = attachedSprite
  local clearCol = F.getClearColor(spr)
  local floatImg = Image(F.makeSpec(spr, sw, sh))
  floatImg:clear(clearCol)
  local maskRel = {}
  local clearedBuffers = {}

  for gy = y1, y2 do
    local rowKey = gy * MASK_STRIDE
    for gx = x1, x2 do
      if selMask[rowKey + gx] then
        local rx, ry = gx - x1, gy - y1
        maskRel[ry * MASK_STRIDE + rx] = true
        local ci = F.gridPixelToCell(gx, gy)
        if ci then
          local buf = clearedBuffers[ci.frameNum]
          if not buf then
            buf = Image(F.getActiveCellImage(ci.frameNum))
            clearedBuffers[ci.frameNum] = buf
          end
          floatImg:drawPixel(rx, ry, buf:getPixel(ci.lx, ci.ly))
          buf:drawPixel(ci.lx, ci.ly, clearCol)
        end
      end
    end
  end

  floatingSel = {
    baseGX = x1,
    baseGY = y1,
    offsetX = 0,
    offsetY = 0,
    w = sw,
    h = sh,
    img = floatImg,
    maskRel = maskRel,
    clearedBuffers = clearedBuffers,
  }
end

function F.rebuildSelMaskFromFloating()
  if not floatingSel then return end
  local newM = {}
  local dstX = floatingSel.baseGX + floatingSel.offsetX
  local dstY = floatingSel.baseGY + floatingSel.offsetY
  for iy = 0, floatingSel.h - 1 do
    local relBase = iy * MASK_STRIDE
    local gy = dstY + iy
    if gy >= 0 then
      local gBase = gy * MASK_STRIDE
      for ix = 0, floatingSel.w - 1 do
        local gx = dstX + ix
        if gx >= 0 and floatingSel.maskRel[relBase + ix] then
          newM[gBase + gx] = true
        end
      end
    end
  end
  selMask = newM
  F.recomputeSelBounds()
end

function F.updateFloatingPreviewBuffers()
  strokeBuffers = {}
  if not floatingSel or not F.isSpriteAlive(attachedSprite) then return end
  local clearCol = F.getClearColor(attachedSprite)

  for fNum, cBuf in pairs(floatingSel.clearedBuffers) do
    strokeBuffers[fNum] = Image(cBuf)
  end

  local dstX1 = floatingSel.baseGX + floatingSel.offsetX
  local dstY1 = floatingSel.baseGY + floatingSel.offsetY
  for iy = 0, floatingSel.h - 1 do
    local relBase = iy * MASK_STRIDE
    for ix = 0, floatingSel.w - 1 do
      if floatingSel.maskRel[relBase + ix] then
        local px = floatingSel.img:getPixel(ix, iy)
        if px ~= clearCol then
          local ci = F.gridPixelToCell(dstX1 + ix, dstY1 + iy)
          if ci then
            local buf = strokeBuffers[ci.frameNum]
            if not buf then
              buf = Image(F.getActiveCellImage(ci.frameNum))
              strokeBuffers[ci.frameNum] = buf
            end
            buf:drawPixel(ci.lx, ci.ly, px)
          end
        end
      end
    end
  end
end

function F.commitFloatingSelection()
  if not floatingSel then return end
  F.updateFloatingPreviewBuffers()
  local toCommit = strokeBuffers
  strokeBuffers = {}
  floatingSel = nil
  F.commitFrameBuffersToSprite(toCommit, "Mover Seleccion en Cuadricula")
end

function F.deleteSelectedPixels()
  if floatingSel then
    local toCommit = floatingSel.clearedBuffers
    strokeBuffers = {}
    F.clearSelectionState()
    F.commitFrameBuffersToSprite(toCommit, "Borrar Seleccion en Cuadricula")
    return
  end
  if not selMask or not selBounds or not F.isSpriteAlive(attachedSprite) then return end
  local clearCol = F.getClearColor(attachedSprite)
  local bufs = {}
  for k in pairs(selMask) do
    local gy = math.floor(k / MASK_STRIDE)
    local gx = k - gy * MASK_STRIDE
    local ci = F.gridPixelToCell(gx, gy)
    if ci then
      local b = bufs[ci.frameNum]
      if not b then
        b = Image(F.getActiveCellImage(ci.frameNum))
        bufs[ci.frameNum] = b
      end
      b:drawPixel(ci.lx, ci.ly, clearCol)
    end
  end
  F.clearSelectionState()
  F.commitFrameBuffersToSprite(bufs, "Borrar Seleccion en Cuadricula")
end

function F.nudgeSelection(dx, dy)
  if not selMask then return end
  F.liftSelectionIfNeeded()
  if not floatingSel then return end
  floatingSel.offsetX = floatingSel.offsetX + dx
  floatingSel.offsetY = floatingSel.offsetY + dy
  F.rebuildSelMaskFromFloating()
  F.updateFloatingPreviewBuffers()
  if dlg then dlg:repaint() end
end

function F.flipSelectionMask(horizontal)
  if not selMask or not F.isSpriteAlive(attachedSprite) then return end
  F.liftSelectionIfNeeded()
  if not floatingSel then return end
  local w, h = floatingSel.w, floatingSel.h
  local newImg = Image(F.makeSpec(attachedSprite, w, h))
  newImg:clear(F.getClearColor(attachedSprite))
  local newRel = {}
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      local tx = horizontal and (w - 1 - x) or x
      local ty = horizontal and y or (h - 1 - y)
      newImg:drawPixel(tx, ty, floatingSel.img:getPixel(x, y))
      if floatingSel.maskRel[y * MASK_STRIDE + x] then
        newRel[ty * MASK_STRIDE + tx] = true
      end
    end
  end
  floatingSel.img = newImg
  floatingSel.maskRel = newRel
  F.rebuildSelMaskFromFloating()
  F.updateFloatingPreviewBuffers()
  if dlg then dlg:repaint() end
end

function F.copySelectionToClipboard()
  if floatingSel then
    local mCopy = {}
    for k, v in pairs(floatingSel.maskRel) do mCopy[k] = v end
    clipboardData = { w = floatingSel.w, h = floatingSel.h, img = Image(floatingSel.img), maskRel = mCopy }
    F.showTempNotice("Seleccion copiada")
    return
  end
  if not selMask or not selBounds or not F.isSpriteAlive(attachedSprite) then return end
  local x1, y1, x2, y2 = selBounds.gx1, selBounds.gy1, selBounds.gx2, selBounds.gy2
  local sw, sh = math.max(1, x2 - x1 + 1), math.max(1, y2 - y1 + 1)
  local cp = Image(F.makeSpec(attachedSprite, sw, sh))
  cp:clear(F.getClearColor(attachedSprite))
  local mRel = {}
  for gy = y1, y2 do
    local rBase = gy * MASK_STRIDE
    for gx = x1, x2 do
      if selMask[rBase + gx] then
        local rx, ry = gx - x1, gy - y1
        mRel[ry * MASK_STRIDE + rx] = true
        local ci = F.gridPixelToCell(gx, gy)
        if ci then
          cp:drawPixel(rx, ry, F.getActiveCellImage(ci.frameNum):getPixel(ci.lx, ci.ly))
        end
      end
    end
  end
  clipboardData = { w = sw, h = sh, img = cp, maskRel = mRel }
  F.showTempNotice("Seleccion copiada")
end

function F.pasteClipboardAtActiveCell()
  if not clipboardData or not F.isSpriteAlive(attachedSprite) then return end
  if floatingSel then F.commitFloatingSelection() end
  local targetGX = (playColIdx - 1) * cropW
  local targetGY = (playRowIdx - 1) * cropH
  if selBounds then
    targetGX = selBounds.gx1
    targetGY = selBounds.gy1
  end
  if not F.isSelectionTool(activeTool) then
    activeTool = lastSelectVariant
  end
  local mCopy = {}
  for k, v in pairs(clipboardData.maskRel) do mCopy[k] = v end
  floatingSel = {
    baseGX = targetGX,
    baseGY = targetGY,
    offsetX = 0,
    offsetY = 0,
    w = clipboardData.w,
    h = clipboardData.h,
    img = Image(clipboardData.img),
    maskRel = mCopy,
    clearedBuffers = {},
  }
  F.rebuildSelMaskFromFloating()
  F.updateFloatingPreviewBuffers()
  if dlg then dlg:repaint() end
end

--------------------------------------------------------------------------------
-- Imagen Completa para el Editor Visual de Recorte X / Y con Zoom
--------------------------------------------------------------------------------
function F.getFullFrameComposite(frameNum)
  F.ensureLayersResolved()
  local spr = attachedSprite
  local full = Image(F.makeSpec(spr, spr.width, spr.height))
  full:clear(F.getClearColor(spr))
  if frameNum >= 1 and frameNum <= #spr.frames then
    pcall(function()
      full:drawSprite(spr, frameNum, Point(0, 0))
    end)
  end
  return full
end

function F.getAnimationGhostFullImage()
  if cropGhostCache then return cropGhostCache end
  if not F.isSpriteAlive(attachedSprite) then return nil end
  local spr = attachedSprite
  local ghost = Image(F.makeSpec(spr, spr.width, spr.height))
  ghost:clear(F.getClearColor(spr))

  local row = activeRows[playRowIdx] or activeRows[1]
  if row then
    for f = row.from, row.to do
      if f >= 1 and f <= #spr.frames then
        ghost:drawImage(F.getFullFrameComposite(f), Point(0, 0), 70, BlendMode.NORMAL)
      end
    end
  end
  cropGhostCache = ghost
  return ghost
end

--------------------------------------------------------------------------------
-- Layout Principal, Contorno de Seleccion, Splitters Arrastrables y Pintado UI
--------------------------------------------------------------------------------
local TOP_ROW1_H = 24
local TOP_ROW2_H = 22
local TOP_ROW3_H = 20 -- Sub-barra contextual cuando una variante de Seleccion esta activa
local STATUS_H   = 18
local SB_SIZE    = 10
local SPLITTER_W = 5

function F.getMaxCols()
  local mc = 1
  for _, r in ipairs(activeRows) do
    if r.length > mc then mc = r.length end
  end
  return mc
end

function F.clampGridScroll(availW, availH)
  local totalW = F.getMaxCols() * cropW * gridZoom
  local totalH = #activeRows * cropH * gridZoom
  gridScrollX = math.max(0, math.min(math.max(0, totalW - math.max(16, availW)), math.floor(gridScrollX)))
  gridScrollY = math.max(0, math.min(math.max(0, totalH - math.max(16, availH)), math.floor(gridScrollY)))
end

function F.captureLiveBounds()
  if isClosing or not isReadyForBounds or not dlg then return false end
  local okB, b = pcall(function() return dlg.bounds end)
  if okB and b and b.width >= 360 and b.height >= 240 then
    if not lastValidBounds
       or b.x ~= lastValidBounds.x or b.y ~= lastValidBounds.y
       or b.width ~= lastValidBounds.width or b.height ~= lastValidBounds.height then
      lastValidBounds = Rectangle(b.x, b.y, b.width, b.height)
      boundsDirtyTicks = 2
      return true
    end
  end
  return false
end

function F.flushWindowPrefs()
  local entry = {
    gridZoom = gridZoom,
    pencilSize = pencilSize,
    eraserSize = eraserSize,
    brushShape = brushShape,
    lastSelectVariant = lastSelectVariant,
    refMode = refMode,
    onionMode = onionMode,
    bgMode = bgMode,
    tagScope = tagScope,
    showRowLabels = showRowLabels,
    labelsOnRight = labelsOnRight,
    tagBoxWidth = tagBoxWidth,
    showPlaybackDock = showPlaybackDock,
    dockWidth = dockWidth,
  }
  if lastValidBounds then
    entry.x = lastValidBounds.x; entry.y = lastValidBounds.y
    entry.w = lastValidBounds.width; entry.h = lastValidBounds.height
  elseif savedWin then
    entry.x = savedWin.x; entry.y = savedWin.y
    entry.w = savedWin.w; entry.h = savedWin.h
  end
  F.saveWinPrefs(WIN_PREF_KEY, entry)
end

function F.toolShortHint(tName, baseText)
  local k = keyBindings.toolLabels[tName]
  if k and k ~= "" then
    return baseText .. " (" .. k .. ")"
  end
  return baseText
end

-- Dibuja el contorno exacto por bordes de pixeles de cualquier mascara (Rect, Elipse, Lazo, Varita)
function F.drawPixelMaskContour(gc, mask, bounds, vp, col)
  if not mask or not bounds then return end
  gc.color = col or PAL.sel_line
  local vx1, vy1 = vp.x, vp.y
  local vx2, vy2 = vp.x + vp.width, vp.y + vp.height

  local minGX = math.max(bounds.gx1, math.floor(gridScrollX / gridZoom) - 1)
  local maxGX = math.min(bounds.gx2, math.ceil((gridScrollX + vp.width) / gridZoom) + 1)
  local minGY = math.max(bounds.gy1, math.floor(gridScrollY / gridZoom) - 1)
  local maxGY = math.min(bounds.gy2, math.ceil((gridScrollY + vp.height) / gridZoom) + 1)

  for gy = minGY, maxGY do
    local rBase = gy * MASK_STRIDE
    local sy = vp.y + gy * gridZoom - gridScrollY
    if sy + gridZoom > vy1 and sy < vy2 then
      for gx = minGX, maxGX do
        if mask[rBase + gx] then
          local sx = vp.x + gx * gridZoom - gridScrollX
          if sx + gridZoom > vx1 and sx < vx2 then
            local x1 = math.max(vx1, sx)
            local y1 = math.max(vy1, sy)
            local x2 = math.min(vx2, sx + gridZoom)
            local y2 = math.min(vy2, sy + gridZoom)
            if x2 > x1 and y2 > y1 then
              -- Borde superior
              if not mask[(gy - 1) * MASK_STRIDE + gx] and sy >= vy1 then
                gc:fillRect(Rectangle(x1, sy, x2 - x1, 1))
              end
              -- Borde inferior
              if not mask[(gy + 1) * MASK_STRIDE + gx] and (sy + gridZoom - 1) < vy2 then
                gc:fillRect(Rectangle(x1, sy + gridZoom - 1, x2 - x1, 1))
              end
              -- Borde izquierdo
              if not mask[rBase + (gx - 1)] and sx >= vx1 then
                gc:fillRect(Rectangle(sx, y1, 1, y2 - y1))
              end
              -- Borde derecho
              if not mask[rBase + (gx + 1)] and (sx + gridZoom - 1) < vx2 then
                gc:fillRect(Rectangle(sx + gridZoom - 1, y1, 1, y2 - y1))
              end
            end
          end
        end
      end
    end
  end
end

function F.onPaintMain(ev)
  F.reloadAsepriteKeymapIfChanged(false)
  F.captureLiveBounds()
  local gc = ev.context
  local W, H = gc.width, gc.height
  uiZones = {}

  gc.color = PAL.bg_window
  gc:fillRect(Rectangle(0, 0, W, H))

  if not F.isSpriteAlive(attachedSprite) then
    F.drawCenteredText(gc, tr("Abre o selecciona un sprite en Aseprite.", "Open or select a sprite in Aseprite."), Rectangle(0, 0, W, H), PAL.text_dim)
    return
  end

  F.ensureLayersResolved()

  -- 1. BARRA SUPERIOR FILA 1: Herramientas + Control Practico de Tamano (Lapiz/Borrador) + Onion + Preview
  gc.color = PAL.bg_toolbar
  gc:fillRect(Rectangle(0, 0, W, TOP_ROW1_H))

  local x = 3
  local function addTopBtn(id, lbl, w, isOn, customCol)
    local r = Rectangle(x, 3, w, 18)
    uiZones[id] = r
    local bg = isOn and (customCol or PAL.btn_active) or (hoverZone == id and PAL.btn_hover or PAL.btn_bg)
    F.drawBtn(gc, r, lbl, bg, PAL.border)
    x = x + w + 2
  end

  local isSelActive = (viewMode == "grid") and F.isSelectionTool(activeTool)
  addTopBtn("tool_pencil", tr("Lapiz",  "Pencil"), 40, viewMode == "grid" and activeTool == "pencil")
  addTopBtn("tool_eraser", tr("Borrar", "Eraser"), 42, viewMode == "grid" and activeTool == "eraser")
  addTopBtn("tool_picker", tr("Gotero", "Picker"), 42, viewMode == "grid" and activeTool == "eyedropper")
  addTopBtn("tool_bucket", tr("Bote",   "Fill"),   34, viewMode == "grid" and activeTool == "bucket")
  addTopBtn("tool_select", tr("Selec",  "Select"), 40, isSelActive)
  addTopBtn("tool_hand",   tr("Mano",   "Hand"),   36, viewMode == "grid" and activeTool == "hand")

  -- Muestra de Color Frontal + Barra Deslizadora Practica de Tamano de Lapiz / Borrador
  local swatchR = Rectangle(x + 1, 4, 16, 16)
  gc.color = app.fgColor or PAL.text
  gc:fillRect(swatchR)
  gc.color = PAL.border
  gc:strokeRect(swatchR)
  x = x + 20

  local curSz = F.currentBrushSize()
  addTopBtn("sz_dec", "-", 16, false)

  -- Barra deslizadora interactiva 1..16 px (o hasta 32 con + y rueda)
  local sliderW = 66
  local sliderR = Rectangle(x, 3, sliderW, 18)
  uiZones.sz_slider = sliderR
  gc.color = PAL.bg_canvas
  gc:fillRect(sliderR)
  local fillRatio = math.max(0, math.min(1, (math.min(16, curSz) - 1) / 15))
  local fillW = math.max(4, math.floor(fillRatio * (sliderW - 2)))
  gc.color = (activeTool == "eraser") and PAL.btn_crop_on or PAL.btn_active
  gc:fillRect(Rectangle(sliderR.x + 1, sliderR.y + 1, fillW, sliderR.height - 2))
  gc.color = PAL.border
  gc:strokeRect(sliderR)
  local szPrefix = (activeTool == "eraser") and "B:" or "L:"
  F.drawCenteredText(gc, szPrefix .. tostring(curSz) .. "px", sliderR, PAL.text)
  x = x + sliderW + 2

  addTopBtn("sz_inc", "+", 16, false)
  addTopBtn("btn_shape", (brushShape == "circle") and "Cir" or tr("Cua", "Sqr"), 26, brushShape == "square")

  -- Onion Skin (funciona directo en celdas y en Playback) + Modo Referencia
  local onionLbl = (onionMode == 0 and tr("Onion:NO", "Onion:OFF")) or (onionMode == 1 and tr("Onion:Ant", "Onion:Prv")) or "Onion:2"
  addTopBtn("btn_onion_main", onionLbl, 60, onionMode > 0, PAL.btn_onion)

  local refLbl = (refMode == 1 and "Ref:80%") or (refMode == 2 and "Ref:100%") or tr("SoloCapa", "LayerOnly")
  addTopBtn("btn_ref_mode", refLbl, 56, refMode ~= 3)

  local pbToggleW = 58
  if x + pbToggleW + 4 < W then
    uiZones.btn_toggle_pb = Rectangle(W - pbToggleW - 3, 3, pbToggleW, 18)
    F.drawBtn(
      gc, uiZones.btn_toggle_pb,
      showPlaybackDock and tr("Prev:SI", "Prev:ON") or tr("Prev:NO", "Prev:OFF"),
      showPlaybackDock and PAL.btn_active or PAL.btn_bg,
      PAL.border
    )
  end

  -- 2. BARRA SUPERIOR FILA 2: Filtro de Tags + Recorte Visual X/Y + Zoom + Posicion de Cuadros de Tag
  local r2Y = TOP_ROW1_H
  gc.color = PAL.bg_subbar
  gc:fillRect(Rectangle(0, r2Y, W, TOP_ROW2_H))

  local x2 = 3
  local function addSubBtn(id, lbl, w, isOn, customCol)
    local r = Rectangle(x2, r2Y + 2, w, 18)
    uiZones[id] = r
    local bg = isOn and (customCol or PAL.btn_active) or (hoverZone == id and PAL.btn_hover or PAL.btn_bg)
    F.drawBtn(gc, r, lbl, bg, PAL.border)
    x2 = x2 + w + 2
  end

  addSubBtn("scope_all",    tr("Todos (", "All (") .. tostring(#allLeafRows) .. ")", 68, viewMode == "grid" and tagScope == "all")
  addSubBtn("scope_group",  tr("Grupo",   "Group"), 46, viewMode == "grid" and tagScope == "group")
  addSubBtn("scope_custom", tr("Elegir",  "Pick"),  48, viewMode == "tags" or (viewMode == "grid" and tagScope == "custom"))

  x2 = x2 + 3
  addSubBtn(
    "btn_crop_mode",
    string.format(tr("Recortar X/Y (%dx%d)", "Crop X/Y (%dx%d)"), cropW, cropH),
    124,
    viewMode == "crop",
    PAL.btn_crop_on
  )

  x2 = x2 + 3
  if viewMode == "crop" then
    addSubBtn("crop_z_out", "-", 18, false)
    addSubBtn("crop_z_fit", tostring(cropZoom or 1) .. "x", 32, false)
    addSubBtn("crop_z_in",  "+", 18, false)
  else
    addSubBtn("btn_z_out", "-", 18, false)
    addSubBtn("btn_z_lbl", tostring(gridZoom) .. "x", 28, false)
    addSubBtn("btn_z_in",  "+", 18, false)
  end

  addSubBtn("btn_labels", showRowLabels and (labelsOnRight and tr("Tags:Der", "Tags:R") or tr("Tags:Izq", "Tags:L")) or tr("Tags:NO", "Tags:OFF"), 58, showRowLabels)
  addSubBtn("btn_bg_mode", tr("Fondo", "BG"), 40, false)
  addSubBtn("btn_lang", (LANG == "en") and "EN" or "ES", 24, false)

  -- 3. SUB-BARRA CONTEXTUAL FILA 3 (Visible cuando hay herramienta de Seleccion o seleccion activa)
  local showRow3 = (viewMode == "grid") and (isSelActive or selMask ~= nil or clipboardData ~= nil)
  local bodyY = TOP_ROW1_H + TOP_ROW2_H + 1
  if showRow3 then
    local r3Y = TOP_ROW1_H + TOP_ROW2_H
    gc.color = PAL.bg_toolbar
    gc:fillRect(Rectangle(0, r3Y, W, TOP_ROW3_H))
    local x3 = 3
    local function addSelBarBtn(id, lbl, w, isOn, col)
      local r = Rectangle(x3, r3Y + 1, w, 18)
      uiZones[id] = r
      F.drawBtn(gc, r, lbl, isOn and (col or PAL.btn_active) or (hoverZone == id and PAL.btn_hover or PAL.btn_bg), PAL.border)
      x3 = x3 + w + 2
    end

    -- Las 5 variantes de seleccion
    addSelBarBtn("sv_rect",    tr("Cuadro",   "Rect"),    46, activeTool == "rect_marquee")
    addSelBarBtn("sv_ellipse", tr("Elipse",   "Ellipse"), 44, activeTool == "ellipse_marquee")
    addSelBarBtn("sv_lasso",   tr("Lazo",     "Lasso"),   38, activeTool == "lasso")
    addSelBarBtn("sv_poly",    tr("Poligono", "Poly"),    54, activeTool == "poly_lasso")
    addSelBarBtn("sv_wand",    tr("Varita",   "Wand"),    44, activeTool == "magic_wand")

    if activeTool == "magic_wand" then
      addSelBarBtn("sv_contig", wandContiguous and tr("Contiguo:SI", "Contig:ON") or tr("Contiguo:NO", "Contig:OFF"), 72, wandContiguous)
    end

    if selMask then
      x3 = x3 + 4
      addSelBarBtn("sel_left",  "<", 16, false)
      addSelBarBtn("sel_up",    "^", 16, false)
      addSelBarBtn("sel_down",  "v", 16, false)
      addSelBarBtn("sel_right", ">", 16, false)
      addSelBarBtn("sel_fliph", "FlipH", 38, false)
      addSelBarBtn("sel_flipv", "FlipV", 38, false)
      addSelBarBtn("sel_copy",  tr("Copiar", "Copy"),  44, false)
      addSelBarBtn("sel_del",   tr("Supr",   "Del"),   34, false)
      addSelBarBtn("sel_drop",  tr("Soltar", "Drop"),  42, true, PAL.btn_green)
    end
    if clipboardData then
      addSelBarBtn("sel_paste", tr("Pegar", "Paste"), 40, false)
    end

    bodyY = bodyY + TOP_ROW3_H
  end

  -- Calculo de areas con Divisor Arrastrable para el Panel Derecho (dockWidth)
  local bodyH = math.max(80, H - bodyY - STATUS_H)
  local effDockW = showPlaybackDock and math.min(math.floor(W * 0.48), math.max(148, dockWidth)) or 0
  local splitDockW = (effDockW > 0) and SPLITTER_W or 0
  local mainW = math.max(120, W - effDockW - splitDockW)

  local mainRect = Rectangle(0, bodyY, mainW, bodyH)
  local dockSplitRect = (effDockW > 0) and Rectangle(mainW, bodyY, SPLITTER_W, bodyH) or nil
  local dockRect = (effDockW > 0) and Rectangle(mainW + SPLITTER_W, bodyY, effDockW, bodyH) or nil
  uiZones.mainRect = mainRect
  uiZones.dockSplitRect = dockSplitRect
  uiZones.dockRect = dockRect

  if dockSplitRect then
    local isHov = (hoverZone == "dock_splitter") or draggingDockSplitter
    gc.color = isHov and PAL.splitter_hv or PAL.splitter
    gc:fillRect(dockSplitRect)
  end

  ------------------------------------------------------------------------------
  -- MODO A: EDITOR VISUAL INTERACTIVO DE RECORTE X / Y CON ZOOM Y PANEO
  ------------------------------------------------------------------------------
  if viewMode == "crop" then
    gc.color = PAL.bg_canvas
    gc:fillRect(mainRect)

    local cBarH = 24
    gc.color = PAL.bg_toolbar
    gc:fillRect(Rectangle(mainRect.x, mainRect.y, mainRect.width, cBarH))

    local cx, cy = mainRect.x + 4, mainRect.y + 3
    local function addCropBtn(id, lbl, w, isOn, col, enabled)
      if cx + w > mainRect.x + mainRect.width - 3 and cx > mainRect.x + 4 then
        cx = mainRect.x + 4
        cy = cy + 21
        cBarH = cBarH + 21
        gc.color = PAL.bg_toolbar
        gc:fillRect(Rectangle(mainRect.x, cy - 3, mainRect.width, 24))
      end
      local r = Rectangle(cx, cy, w, 18)
      uiZones[id] = r
      F.drawBtn(gc, r, lbl, isOn and (col or PAL.btn_active) or PAL.btn_bg, PAL.border, enabled == false and PAL.text_dim or nil)
      cx = cx + w + 3
    end

    addCropBtn("crop_done", tr("Listo", "Done"), 46, true, PAL.btn_green)
    addCropBtn("crop_cancel", tr("Cancelar", "Cancel"), 64, false)
    addCropBtn("crop_undo", tr("Deshacer", "Undo"), 65, false, nil, #cropUndoStack > 0 or cropDragBefore ~= nil)
    addCropBtn("crop_auto",  tr("Auto-Ajustar", "Auto-Fit"),  86, false)
    addCropBtn("crop_full",  tr("Todo", "Full"),          42, false)
    addCropBtn("crop_reset_view", tr("Encajar Zoom", "Fit Zoom"), 82, false)
    addCropBtn("crop_ghost", tr("Fantasma:", "Ghost:") .. (cropShowGhost and tr("SI", "ON") or tr("NO", "OFF")), 80, cropShowGhost)

    local spr = attachedSprite
    local stageArea = Rectangle(mainRect.x + 2, mainRect.y + cBarH + 2, mainRect.width - 4, math.max(1, mainRect.height - cBarH - 20))
    uiZones.cropStage = stageArea

    if not cropZoom then
      local fitS = math.floor(math.min((stageArea.width - 16) / math.max(1, spr.width), (stageArea.height - 16) / math.max(1, spr.height)))
      cropZoom = math.max(1, math.min(16, fitS))
      cropPanX = 0
      cropPanY = 0
    end

    local fullDrawW = spr.width * cropZoom
    local fullDrawH = spr.height * cropZoom
    cropViewOriginX = stageArea.x + math.floor((stageArea.width - fullDrawW) / 2) + cropPanX
    cropViewOriginY = stageArea.y + math.floor((stageArea.height - fullDrawH) / 2) + cropPanY

    -- Recortar dibujo del lienzo completo dentro de stageArea para soportar Zoom 24x limpio
    local visX1 = math.max(stageArea.x, cropViewOriginX)
    local visY1 = math.max(stageArea.y, cropViewOriginY)
    local visX2 = math.min(stageArea.x + stageArea.width, cropViewOriginX + fullDrawW)
    local visY2 = math.min(stageArea.y + stageArea.height, cropViewOriginY + fullDrawH)

    local previewFull = Image(F.makeSpec(spr, spr.width, spr.height))
    previewFull:clear(F.getClearColor(spr))
    if cropShowGhost then
      local gh = F.getAnimationGhostFullImage()
      if gh then previewFull:drawImage(gh, Point(0, 0), 115, BlendMode.NORMAL) end
    end
    local curRow = activeRows[playRowIdx] or activeRows[1]
    local curF = curRow and (curRow.from + (playColIdx - 1)) or 1
    previewFull:drawImage(F.getFullFrameComposite(curF), Point(0, 0), 255, BlendMode.NORMAL)

    if visX2 > visX1 and visY2 > visY1 then
      local visClip = Rectangle(visX1, visY1, visX2 - visX1, visY2 - visY1)
      F.drawCheckerRect(gc, visClip, PAL.chk_dark_a, PAL.chk_dark_b, math.max(6, cropZoom * 2))

      local sx1 = math.max(0, math.floor((visX1 - cropViewOriginX) / cropZoom))
      local sy1 = math.max(0, math.floor((visY1 - cropViewOriginY) / cropZoom))
      local sx2 = math.min(spr.width, math.ceil((visX2 - cropViewOriginX) / cropZoom))
      local sy2 = math.min(spr.height, math.ceil((visY2 - cropViewOriginY) / cropZoom))
      if sx2 > sx1 and sy2 > sy1 then
        local dx = cropViewOriginX + sx1 * cropZoom
        local dy = cropViewOriginY + sy1 * cropZoom
        local dw = (sx2 - sx1) * cropZoom
        local dh = (sy2 - sy1) * cropZoom
        pcall(function()
          gc:drawImage(previewFull, Rectangle(sx1, sy1, sx2 - sx1, sy2 - sy1), Rectangle(dx, dy, dw, dh))
        end)

        -- Cuadricula de pixeles fina cuando el zoom es alto (>= 6x) para recorte milimetrico
        if cropZoom >= 6 then
          gc.color = PAL.border_px
          for px = sx1, sx2 do
            local gxLine = cropViewOriginX + px * cropZoom
            if gxLine >= visX1 and gxLine <= visX2 then
              gc:fillRect(Rectangle(gxLine, visY1, 1, visY2 - visY1))
            end
          end
          for py = sy1, sy2 do
            local gyLine = cropViewOriginY + py * cropZoom
            if gyLine >= visY1 and gyLine <= visY2 then
              gc:fillRect(Rectangle(visX1, gyLine, visX2 - visX1, 1))
            end
          end
        end
      end

      -- Sombreado oscuro fuera del area recortada (recortado a visClip)
      local rx = cropViewOriginX + cropX * cropZoom
      local ry = cropViewOriginY + cropY * cropZoom
      local rw = cropW * cropZoom
      local rh = cropH * cropZoom

      local crX1 = math.max(visX1, rx)
      local crY1 = math.max(visY1, ry)
      local crX2 = math.min(visX2, rx + rw)
      local crY2 = math.min(visY2, ry + rh)

      gc.color = PAL.crop_shade
      if crY1 > visY1 then gc:fillRect(Rectangle(visX1, visY1, visX2 - visX1, crY1 - visY1)) end
      if crY2 < visY2 then gc:fillRect(Rectangle(visX1, crY2, visX2 - visX1, visY2 - crY2)) end
      if crY2 > crY1 then
        if crX1 > visX1 then gc:fillRect(Rectangle(visX1, crY1, crX1 - visX1, crY2 - crY1)) end
        if crX2 < visX2 then gc:fillRect(Rectangle(crX2, crY1, visX2 - crX2, crY2 - crY1)) end
      end

      -- Ejes X e Y y tiradores del cuadro de recorte
      gc.color = PAL.crop_axis
      if rx >= visX1 and rx <= visX2 then gc:fillRect(Rectangle(rx, visY1, 1, visY2 - visY1)) end
      if (rx + rw - 1) >= visX1 and (rx + rw - 1) <= visX2 then gc:fillRect(Rectangle(rx + rw - 1, visY1, 1, visY2 - visY1)) end
      if ry >= visY1 and ry <= visY2 then gc:fillRect(Rectangle(visX1, ry, visX2 - visX1, 1)) end
      if (ry + rh - 1) >= visY1 and (ry + rh - 1) <= visY2 then gc:fillRect(Rectangle(visX1, ry + rh - 1, visX2 - visX1, 1)) end

      if crX2 > crX1 and crY2 > crY1 then
        gc.color = PAL.crop_line
        gc:strokeRect(Rectangle(crX1, crY1, crX2 - crX1, crY2 - crY1))
      end

      local midX = rx + math.floor(rw / 2)
      local midY = ry + math.floor(rh / 2)
      for _, pt in ipairs({
        { rx, ry }, { midX, ry }, { rx + rw, ry },
        { rx, midY },             { rx + rw, midY },
        { rx, ry + rh }, { midX, ry + rh }, { rx + rw, ry + rh }
      }) do
        if pt[1] >= stageArea.x and pt[1] <= stageArea.x + stageArea.width and
           pt[2] >= stageArea.y and pt[2] <= stageArea.y + stageArea.height then
          local hr = Rectangle(pt[1] - 4, pt[2] - 4, 8, 8)
          gc.color = PAL.crop_line
          gc:fillRect(hr)
          gc.color = PAL.border
          gc:strokeRect(hr)
        end
      end

      -- Tirador central [+] para mover todo el recorte sin redimensionarlo
      if rw >= 24 and rh >= 24 and
         midX >= stageArea.x and midX <= stageArea.x + stageArea.width and
         midY >= stageArea.y and midY <= stageArea.y + stageArea.height then
        local cGrip = Rectangle(midX - 5, midY - 5, 10, 10)
        gc.color = PAL.bg_toolbar
        gc:fillRect(cGrip)
        gc.color = PAL.crop_axis
        gc:strokeRect(cGrip)
        gc:fillRect(Rectangle(midX - 3, midY, 7, 1))
        gc:fillRect(Rectangle(midX, midY - 3, 1, 7))
      end
    end

    local footerTxt = string.format(
      "X:%d..%d (%dpx) Y:%d..%d (%dpx) | Zoom:%dx | Ctrl+Z: Deshacer  Ctrl+Shift+Z: Rehacer  Esc: Cancelar",
      cropX, cropX + cropW - 1, cropW, cropY, cropY + cropH - 1, cropH, cropZoom
    )
    F.drawLeftText(gc, footerTxt, mainRect.x + 6, mainRect.y + mainRect.height - 16, mainRect.width - 12, PAL.crop_line)

  ------------------------------------------------------------------------------
  -- MODO B: SELECTOR DE GRUPOS DE TAGS (Con Tinte Suave del Color de cada Tag)
  ------------------------------------------------------------------------------
  elseif viewMode == "tags" then
    gc.color = PAL.bg_canvas
    gc:fillRect(mainRect)

    local hdrH = 24
    gc.color = PAL.bg_toolbar
    gc:fillRect(Rectangle(mainRect.x, mainRect.y, mainRect.width, hdrH))
    local tx = mainRect.x + 4
    uiZones.tp_all  = Rectangle(tx, mainRect.y + 3, 86, 18); tx = tx + 90
    uiZones.tp_none = Rectangle(tx, mainRect.y + 3, 82, 18); tx = tx + 86
    uiZones.tp_done = Rectangle(tx, mainRect.y + 3, 126, 18)

    F.drawBtn(gc, uiZones.tp_all,  tr("Marcar Todos", "Select All"),  PAL.btn_bg, PAL.border)
    F.drawBtn(gc, uiZones.tp_none, tr("Desmarcar",    "Clear All"),   PAL.btn_bg, PAL.border)
    F.drawBtn(gc, uiZones.tp_done, tr("Aplicar Filtro", "Apply Filter"), PAL.btn_green, PAL.border)

    local listR = Rectangle(mainRect.x + 4, mainRect.y + hdrH + 4, mainRect.width - 8, mainRect.height - hdrH - 8)
    uiZones.tp_list = listR
    uiZones.tp_items = {}

    local itemH = 22
    local maxScr = math.max(0, #allGroups * itemH - listR.height)
    tagPickerScrollY = math.max(0, math.min(maxScr, tagPickerScrollY))

    for idx, grp in ipairs(allGroups) do
      local iy = listR.y + (idx - 1) * itemH - tagPickerScrollY
      if iy + itemH > listR.y and iy < listR.y + listR.height then
        local r = Rectangle(listR.x, math.max(listR.y, iy), listR.width, math.min(itemH - 2, listR.y + listR.height - iy))
        uiZones.tp_items[#uiZones.tp_items + 1] = { gid = grp.id, rect = r }
        local on = customCheckedGroups[grp.id] == true
        local tCol = grp.color or PAL.accent
        gc.color = on and F.mixColor(PAL.bg_label, tCol, 0.28) or F.mixColor(PAL.bg_canvas, tCol, 0.10)
        gc:fillRect(r)
        gc.color = F.mixColor(PAL.border, tCol, on and 0.45 or 0.20)
        gc:strokeRect(r)
        gc.color = tCol
        gc:fillRect(Rectangle(r.x + 2, r.y + 2, 4, math.max(4, r.height - 4)))
        local lbl = string.format("[%s]  %s   (%d fila%s · F%d-%d)",
          on and "x" or " ", grp.name, grp.count, grp.count == 1 and "" or "s", grp.from or 1, grp.to or 1)
        F.drawLeftText(gc, lbl, r.x + 10, r.y + 3, r.width - 16, PAL.text)
      end
    end

  ------------------------------------------------------------------------------
  -- MODO C: CUADRICULA EDITABLE POR FILAS + CUADROS DE TAG REDIMENSIONABLES
  ------------------------------------------------------------------------------
  else
    gc.color = PAL.bg_canvas
    gc:fillRect(mainRect)

    local effLabelW = showRowLabels and math.min(math.floor(mainRect.width * 0.45), math.max(54, tagBoxWidth)) or 0
    local splitTagW = showRowLabels and SPLITTER_W or 0
    local gridAreaW = math.max(32, mainRect.width - effLabelW - splitTagW - SB_SIZE)
    local gridAreaH = math.max(32, mainRect.height - SB_SIZE)

    local gridX, labelX, splitTagX
    if not showRowLabels then
      gridX = mainRect.x
    elseif labelsOnRight then
      gridX = mainRect.x
      splitTagX = mainRect.x + gridAreaW + SB_SIZE
      labelX = splitTagX + splitTagW
    else
      labelX = mainRect.x
      splitTagX = mainRect.x + effLabelW
      gridX = splitTagX + splitTagW
    end

    local gridViewport = Rectangle(gridX, mainRect.y, gridAreaW, gridAreaH)
    uiZones.gridViewport = gridViewport
    uiZones.rowLabelRects = {}

    if showRowLabels and splitTagX then
      local tagSplitR = Rectangle(splitTagX, mainRect.y, splitTagW, mainRect.height)
      uiZones.tagSplitRect = tagSplitR
      local isHov = (hoverZone == "tag_splitter") or draggingTagSplitter
      gc.color = isHov and PAL.splitter_hv or PAL.splitter
      gc:fillRect(tagSplitR)
    end

    F.clampGridScroll(gridViewport.width, gridViewport.height)

    local cellDrawW = cropW * gridZoom
    local cellDrawH = cropH * gridZoom
    local maxCols = F.getMaxCols()

    local firstRow = math.max(1, math.floor(gridScrollY / math.max(1, cellDrawH)) + 1)
    local lastRow = math.min(#activeRows, math.floor((gridScrollY + gridViewport.height) / math.max(1, cellDrawH)) + 1)
    local firstCol = math.max(1, math.floor(gridScrollX / math.max(1, cellDrawW)) + 1)
    local lastCol = math.min(maxCols, math.floor((gridScrollX + gridViewport.width) / math.max(1, cellDrawW)) + 1)

    local cA = (bgMode == 1) and PAL.chk_light_a or PAL.chk_dark_a
    local cB = (bgMode == 1) and PAL.chk_light_b or PAL.chk_dark_b
    local chkTile = math.max(4, math.min(16, gridZoom * 4))

    for rIdx = firstRow, lastRow do
      local row = activeRows[rIdx]
      local rowScreenY = gridViewport.y + (rIdx - 1) * cellDrawH - gridScrollY

      for colIdx = firstCol, lastCol do
        local colScreenX = gridViewport.x + (colIdx - 1) * cellDrawW - gridScrollX
        local rawCellRect = Rectangle(colScreenX, rowScreenY, cellDrawW, cellDrawH)

        local vx1 = math.max(gridViewport.x, rawCellRect.x)
        local vy1 = math.max(gridViewport.y, rawCellRect.y)
        local vx2 = math.min(gridViewport.x + gridViewport.width, rawCellRect.x + rawCellRect.width)
        local vy2 = math.min(gridViewport.y + gridViewport.height, rawCellRect.y + rawCellRect.height)

        if vx2 > vx1 and vy2 > vy1 then
          local clippedRect = Rectangle(vx1, vy1, vx2 - vx1, vy2 - vy1)

          if colIdx <= row.length then
            if bgMode == 3 then
              gc.color = PAL.mid_grey; gc:fillRect(clippedRect)
            else
              F.drawCheckerRect(gc, clippedRect, cA, cB, chkTile)
            end

            local cellImg = F.composeCellWithOnion(row, colIdx)

            local sx1 = math.max(0, math.floor((vx1 - rawCellRect.x) / gridZoom))
            local sy1 = math.max(0, math.floor((vy1 - rawCellRect.y) / gridZoom))
            local sx2 = math.min(cropW, math.ceil((vx2 - rawCellRect.x) / gridZoom))
            local sy2 = math.min(cropH, math.ceil((vy2 - rawCellRect.y) / gridZoom))
            if sx2 > sx1 and sy2 > sy1 then
              local dx = rawCellRect.x + sx1 * gridZoom
              local dy = rawCellRect.y + sy1 * gridZoom
              local dw = (sx2 - sx1) * gridZoom
              local dh = (sy2 - sy1) * gridZoom
              pcall(function()
                gc:drawImage(cellImg, Rectangle(sx1, sy1, sx2 - sx1, sy2 - sy1), Rectangle(dx, dy, dw, dh))
              end)
            end

            gc.color = PAL.border_grid
            gc:strokeRect(clippedRect)

            local cellFrameNum = row.from + (colIdx - 1)
            local isAseSelected = (lastObservedFrameNum ~= nil and cellFrameNum == lastObservedFrameNum)
            if isAseSelected then
              gc.color = PAL.border_hov
              gc:strokeRect(clippedRect)
              if clippedRect.width >= 4 and clippedRect.height >= 4 then
                gc:strokeRect(Rectangle(clippedRect.x + 1, clippedRect.y + 1, clippedRect.width - 2, clippedRect.height - 2))
              end
            end

            if rIdx == playRowIdx and colIdx == playColIdx then
              gc.color = PAL.border_play
              gc:strokeRect(clippedRect)
            end
          else
            gc.color = PAL.hatch_bg
            gc:fillRect(clippedRect)
            gc.color = PAL.hatch_line
            for hy = clippedRect.y, clippedRect.y + clippedRect.height - 1, 6 do
              gc:fillRect(Rectangle(clippedRect.x + 1, hy, math.max(1, clippedRect.width - 2), 2))
            end
            gc.color = PAL.border
            gc:strokeRect(clippedRect)
          end
        end
      end

      -- Cuadro de Informacion del Tag de esta Fila (con color del Tag suave no invasivo y ancho ajustable)
      if showRowLabels and labelX then
        local ly1 = math.max(mainRect.y, rowScreenY)
        local ly2 = math.min(mainRect.y + gridViewport.height, rowScreenY + cellDrawH)
        if ly2 > ly1 then
          local lblRect = Rectangle(labelX, ly1, effLabelW, ly2 - ly1)
          uiZones.rowLabelRects[#uiZones.rowLabelRects + 1] = { rIdx = rIdx, rect = lblRect }

          local isCurRow = (rIdx == playRowIdx)
          local tCol = row.color or PAL.accent
          -- Tinte suave no invasivo (17% normal, 30% cuando es la fila activa)
          local bgTint = F.mixColor(PAL.bg_label, tCol, isCurRow and 0.30 or 0.17)
          local brdTint = F.mixColor(PAL.border, tCol, isCurRow and 0.55 or 0.28)
          gc.color = bgTint
          gc:fillRect(lblRect)
          gc.color = brdTint
          gc:strokeRect(lblRect)

          if ly2 - ly1 >= 11 then
            gc.color = F.mixColor(PAL.bg_label, tCol, 0.85)
            gc:fillRect(Rectangle(lblRect.x + 2, lblRect.y + 2, 3, math.max(4, lblRect.height - 4)))
            F.drawLeftText(gc, row.shortLabel, lblRect.x + 8, lblRect.y + 3, effLabelW - 11, isCurRow and PAL.text or F.mixColor(PAL.text, tCol, 0.15))
            if ly2 - ly1 >= 26 then
              local sub = string.format("%df · F%d-%d", row.length, row.from, row.to)
              F.drawLeftText(gc, sub, lblRect.x + 8, lblRect.y + 15, effLabelW - 11, PAL.text_dim)
            end
          end
        end
      end
    end

    -- Vista previa del cursor del pincel / borrador (Cuadrado o Circular)
    if hoverCellInfo and not spaceHeld and (activeTool == "pencil" or activeTool == "eraser" or activeTool == "eyedropper") then
      local hc = hoverCellInfo
      local sz = (activeTool == "eyedropper") and 1 or F.currentBrushSize()
      local half = math.floor((sz - 1) / 2)
      local pxX = gridViewport.x + ((hc.colIdx - 1) * cropW + (hc.lx - half)) * gridZoom - gridScrollX
      local pxY = gridViewport.y + ((hc.rIdx - 1) * cropH + (hc.ly - half)) * gridZoom - gridScrollY
      local boxSz = sz * gridZoom
      local vx1 = math.max(gridViewport.x, pxX)
      local vy1 = math.max(gridViewport.y, pxY)
      local vx2 = math.min(gridViewport.x + gridViewport.width, pxX + boxSz)
      local vy2 = math.min(gridViewport.y + gridViewport.height, pxY + boxSz)
      if vx2 > vx1 and vy2 > vy1 then
        gc.color = PAL.border_hov
        gc:strokeRect(Rectangle(vx1, vy1, vx2 - vx1, vy2 - vy1))
      end
    end

    -- Contorno de Seleccion confirmada
    if selMask and selBounds then
      F.drawPixelMaskContour(gc, selMask, selBounds, gridViewport, PAL.sel_line)
    end

    -- Previsualizacion en vivo mientras se traza una nueva seleccion (Cuadro, Elipse, Lazo o Poligono)
    if isDraggingShapeSel then
      local lineCol = (selCombineMode == "sub") and PAL.sel_sub or PAL.sel_line
      if activeTool == "rect_marquee" then
        local tempM = F.buildRectMask(selStartGX, selStartGY, selCurGX, selCurGY)
        local b = {
          gx1 = math.min(selStartGX, selCurGX), gy1 = math.min(selStartGY, selCurGY),
          gx2 = math.max(selStartGX, selCurGX), gy2 = math.max(selStartGY, selCurGY)
        }
        F.drawPixelMaskContour(gc, tempM, b, gridViewport, lineCol)
      elseif activeTool == "ellipse_marquee" then
        local tempM = F.buildEllipseMask(selStartGX, selStartGY, selCurGX, selCurGY)
        local b = {
          gx1 = math.min(selStartGX, selCurGX), gy1 = math.min(selStartGY, selCurGY),
          gx2 = math.max(selStartGX, selCurGX), gy2 = math.max(selStartGY, selCurGY)
        }
        F.drawPixelMaskContour(gc, tempM, b, gridViewport, lineCol)
      elseif activeTool == "lasso" and #lassoPoints >= 2 then
        gc.color = lineCol
        for i = 1, #lassoPoints - 1 do
          local p1, p2 = lassoPoints[i], lassoPoints[i + 1]
          local sx1 = gridViewport.x + p1[1] * gridZoom + math.floor(gridZoom / 2) - gridScrollX
          local sy1 = gridViewport.y + p1[2] * gridZoom + math.floor(gridZoom / 2) - gridScrollY
          local sx2 = gridViewport.x + p2[1] * gridZoom + math.floor(gridZoom / 2) - gridScrollX
          local sy2 = gridViewport.y + p2[2] * gridZoom + math.floor(gridZoom / 2) - gridScrollY
          if F.ptInRect(sx1, sy1, gridViewport) then
            gc:fillRect(Rectangle(math.min(sx1, sx2), math.min(sy1, sy2), math.max(2, math.abs(sx2 - sx1) + 1), math.max(2, math.abs(sy2 - sy1) + 1)))
          end
        end
      end
    end

    if isPolyLassoActive and #lassoPoints >= 1 then
      gc.color = PAL.sel_line
      for i = 1, #lassoPoints do
        local p = lassoPoints[i]
        local sx = gridViewport.x + p[1] * gridZoom - gridScrollX
        local sy = gridViewport.y + p[2] * gridZoom - gridScrollY
        if F.ptInRect(sx, sy, gridViewport) then
          gc:strokeRect(Rectangle(sx, sy, math.max(4, gridZoom), math.max(4, gridZoom)))
        end
      end
    end

    -- Barras de Scroll de la Cuadricula
    local totalGridW = math.max(1, maxCols * cellDrawW)
    local totalGridH = math.max(1, #activeRows * cellDrawH)

    local vTrack = Rectangle(gridViewport.x + gridViewport.width, gridViewport.y, SB_SIZE, gridViewport.height)
    gc.color = PAL.sb_track; gc:fillRect(vTrack)
    local vThumbH = math.max(18, math.floor((gridViewport.height / math.max(gridViewport.height, totalGridH)) * gridViewport.height))
    local vMaxScr = math.max(1, totalGridH - gridViewport.height)
    local vThumbY = vTrack.y + math.floor((gridScrollY / vMaxScr) * (gridViewport.height - vThumbH))
    uiZones.vTrack = vTrack
    uiZones.vThumb = Rectangle(vTrack.x + 1, vThumbY, SB_SIZE - 2, vThumbH)
    gc.color = PAL.sb_thumb; gc:fillRect(uiZones.vThumb)

    local hTrack = Rectangle(gridViewport.x, gridViewport.y + gridViewport.height, gridViewport.width, SB_SIZE)
    gc.color = PAL.sb_track; gc:fillRect(hTrack)
    local hThumbW = math.max(18, math.floor((gridViewport.width / math.max(gridViewport.width, totalGridW)) * gridViewport.width))
    local hMaxScr = math.max(1, totalGridW - gridViewport.width)
    local hThumbX = hTrack.x + math.floor((gridScrollX / hMaxScr) * (gridViewport.width - hThumbW))
    uiZones.hTrack = hTrack
    uiZones.hThumb = Rectangle(hThumbX, hTrack.y + 1, hThumbW, SB_SIZE - 2)
    gc.color = PAL.sb_thumb; gc:fillRect(uiZones.hThumb)
  end

  ------------------------------------------------------------------------------
  -- PANEL DERECHO DE PLAYBACK E INFORMACION (Con Color Suave del Tag y Ancho Ajustable)
  ------------------------------------------------------------------------------
  if dockRect then
    local pRow = activeRows[playRowIdx] or activeRows[1]
    local tagCol = (pRow and pRow.color) or PAL.accent

    gc.color = F.mixColor(PAL.bg_subbar, tagCol, 0.08)
    gc:fillRect(dockRect)
    gc.color = F.mixColor(PAL.border, tagCol, 0.30)
    gc:strokeRect(dockRect)

    -- Encabezado informativo con tinte suave no invasivo del color del Tag
    local hdrBox = Rectangle(dockRect.x + 3, dockRect.y + 3, dockRect.width - 6, 20)
    gc.color = F.mixColor(PAL.bg_label, tagCol, 0.24)
    gc:fillRect(hdrBox)
    gc.color = F.mixColor(PAL.border, tagCol, 0.45)
    gc:strokeRect(hdrBox)
    gc.color = tagCol
    gc:fillRect(Rectangle(hdrBox.x + 2, hdrBox.y + 2, 3, hdrBox.height - 4))
    local hdrTxt = pRow and pRow.shortLabel or "Playback"
    F.drawLeftText(gc, hdrTxt, hdrBox.x + 8, hdrBox.y + 3, hdrBox.width - 12, PAL.text)

    -- Controles rapidos del visor
    local py = dockRect.y + 26
    local px = dockRect.x + 4
    uiZones.pb_z_out = Rectangle(px, py, 16, 16); px = px + 17
    uiZones.pb_z_in  = Rectangle(px, py, 16, 16); px = px + 19
    uiZones.pb_onion = Rectangle(px, py, 42, 16); px = px + 44
    uiZones.pb_flip  = Rectangle(px, py, 24, 16); px = px + 26
    uiZones.pb_auto  = Rectangle(px, py, math.max(32, dockRect.x + dockRect.width - px - 4), 16)

    F.drawBtn(gc, uiZones.pb_z_out, "-", PAL.btn_bg, PAL.border)
    F.drawBtn(gc, uiZones.pb_z_in,  "+", PAL.btn_bg, PAL.border)
    F.drawBtn(gc, uiZones.pb_onion, "Onion", onionMode > 0 and PAL.btn_onion or PAL.btn_bg, PAL.border)
    F.drawBtn(gc, uiZones.pb_flip,  "<->",   flipX and PAL.btn_active or PAL.btn_bg, PAL.border)
    F.drawBtn(gc, uiZones.pb_auto,  "Auto",  autoFollowRow and PAL.btn_active or PAL.btn_bg, PAL.border)

    -- Escenario animado
    local stgY = py + 19
    local stgH = math.max(58, dockRect.height - 71)
    local stgRect = Rectangle(dockRect.x + 4, stgY, dockRect.width - 8, stgH)
    uiZones.pbStage = stgRect
    gc.color = PAL.bg_canvas
    gc:fillRect(stgRect)
    gc.color = PAL.border
    gc:strokeRect(stgRect)

    if pRow then
      if playColIdx < 1 or playColIdx > pRow.length then playColIdx = 1 end

      if not previewZoom then
        local fit = math.floor(math.min((stgRect.width - 8) / math.max(1, cropW), (stgRect.height - 8) / math.max(1, cropH)))
        previewZoom = math.max(1, math.min(10, fit))
      end
      local dw = cropW * previewZoom
      local dh = cropH * previewZoom
      local dx = stgRect.x + math.floor((stgRect.width - dw) / 2)
      local dy = stgRect.y + math.floor((stgRect.height - dh) / 2)
      local fRect = Rectangle(dx, dy, dw, dh)

      if bgMode == 3 then
        gc.color = PAL.mid_grey; gc:fillRect(fRect)
      else
        local ca = (bgMode == 1) and PAL.chk_light_a or PAL.chk_dark_a
        local cb = (bgMode == 1) and PAL.chk_light_b or PAL.chk_dark_b
        F.drawCheckerRect(gc, fRect, ca, cb, math.max(4, previewZoom * 4))
      end

      local pbMode = (refMode == 3) and 3 or 2
      local stageImg = F.composeCellWithOnion(pRow, playColIdx, pbMode)

      pcall(function()
        if not flipX then
          gc:drawImage(stageImg, Rectangle(0, 0, cropW, cropH), fRect)
        else
          for sx = 0, cropW - 1 do
            gc:drawImage(
              stageImg,
              Rectangle(sx, 0, 1, cropH),
              Rectangle(dx + (cropW - 1 - sx) * previewZoom, dy, previewZoom, dh)
            )
          end
        end
      end)
      gc.color = PAL.border_grid
      gc:strokeRect(fRect)
    end

    -- Transporte (reproduccion con la duracion real de cada frame)
    local ty = stgRect.y + stgRect.height + 4
    local tx = dockRect.x + 4
    uiZones.pb_prev = Rectangle(tx, ty, 20, 18); tx = tx + 22
    uiZones.pb_play = Rectangle(tx, ty, 26, 18); tx = tx + 28
    uiZones.pb_next = Rectangle(tx, ty, 20, 18); tx = tx + 22
    uiZones.pb_loop = Rectangle(tx, ty, 40, 18)

    F.drawBtn(gc, uiZones.pb_prev, "<", PAL.btn_bg, PAL.border)
    -- Iconos de Play y Pausa dibujados en pixeles, independientes de la fuente.
    F.drawBtn(gc, uiZones.pb_play, "", isPlaying and PAL.btn_active or PAL.btn_bg, PAL.border)
    local playCX = uiZones.pb_play.x + math.floor(uiZones.pb_play.width / 2)
    local playCY = uiZones.pb_play.y + math.floor(uiZones.pb_play.height / 2)
    gc.color = PAL.text
    if isPlaying then
      gc:fillRect(Rectangle(playCX - 4, playCY - 5, 3, 10))
      gc:fillRect(Rectangle(playCX + 1, playCY - 5, 3, 10))
    else
      for i = 0, 7 do
        local halfH = math.floor((7 - i) * 5 / 7)
        gc:fillRect(Rectangle(playCX - 4 + i, playCY - halfH, 1, 2 * halfH + 1))
      end
    end
    F.drawBtn(gc, uiZones.pb_next, ">", PAL.btn_bg, PAL.border)
    F.drawBtn(gc, uiZones.pb_loop, loopPingPong and "Ping" or "Loop", loopPingPong and PAL.btn_active or PAL.btn_bg, PAL.border)

    if pRow then
      local fInfo = string.format("F%d/%d", playColIdx, pRow.length)
      F.drawLeftText(gc, fInfo, tx + 44, ty + 3, dockRect.x + dockRect.width - (tx + 46), PAL.text_dim)
    end
  end

  ------------------------------------------------------------------------------
  -- BARRA DE ESTADO INFERIOR
  ------------------------------------------------------------------------------
  local stRect = Rectangle(0, H - STATUS_H, W, STATUS_H)
  gc.color = PAL.bg_toolbar
  gc:fillRect(stRect)

  local infoTxt
  if statusNotice and os.clock() < statusNoticeUntil then
    infoTxt = statusNotice
  else
    statusNotice = nil
    local lyrName = activeEditLayer and activeEditLayer.name or tr("(Sin capa)", "(No layer)")
    local tHint = F.toolShortHint(activeTool, activeTool)
    infoTxt = string.format(
      tr("Capa: %s  |  Herramienta: %s  |  Doble clic = Ir al frame real",
         "Layer: %s  |  Tool: %s  |  Double-click = Jump to frame"),
      lyrName, tHint
    )
    if hoverCellInfo then
      local hc = hoverCellInfo
      local rName = activeRows[hc.rIdx] and activeRows[hc.rIdx].shortLabel or ""
      infoTxt = string.format(
        tr("Capa: %s  |  %s [Col %d -> Frame %d]  |  Pos: (%d, %d)",
           "Layer: %s  |  %s [Col %d -> Frame %d]  |  Pos: (%d, %d)"),
        lyrName, rName, hc.colIdx, hc.frameNum, hc.sx, hc.sy
      )
    end
  end
  local credTxt = tr("por GoblinD", "by GoblinD")
  local csz = gc:measureText(credTxt)
  F.drawLeftText(gc, infoTxt, 6, H - STATUS_H + 3, math.max(40, W - csz.width - 18), statusNotice and PAL.accent or PAL.text_dim)
  gc.color = Color{r=120, g=124, b=132, a=255}
  gc:fillText(credTxt, W - csz.width - 6, H - STATUS_H + 3)
end

--------------------------------------------------------------------------------
-- Hit-Testing, Eventos de Raton, Doble Clic al Lienzo Real y Teclado Aseprite
--------------------------------------------------------------------------------
local ALL_BTN_IDS = {
  "tool_pencil", "tool_eraser", "tool_picker", "tool_bucket", "tool_select", "tool_hand",
  "sz_dec", "sz_slider", "sz_inc", "btn_shape", "btn_onion_main", "btn_ref_mode", "btn_toggle_pb",
  "scope_all", "scope_group", "scope_custom", "btn_crop_mode",
  "crop_z_out", "crop_z_fit", "crop_z_in",
  "btn_z_out", "btn_z_lbl", "btn_z_in", "btn_labels", "btn_bg_mode", "btn_lang",
  "sv_rect", "sv_ellipse", "sv_lasso", "sv_poly", "sv_wand", "sv_contig",
  "sel_left", "sel_up", "sel_down", "sel_right", "sel_fliph", "sel_flipv",
  "sel_copy", "sel_del", "sel_drop", "sel_paste",
  "crop_auto", "crop_full", "crop_reset_view", "crop_ghost", "crop_done", "crop_cancel", "crop_undo",
  "tp_all", "tp_none", "tp_done",
  "pb_z_out", "pb_z_in", "pb_onion", "pb_flip", "pb_auto",
  "pb_prev", "pb_play", "pb_next", "pb_loop",
}

function F.hitTestZone(mx, my)
  if F.ptInRect(mx, my, uiZones.dockSplitRect) then return "dock_splitter" end
  if F.ptInRect(mx, my, uiZones.tagSplitRect) then return "tag_splitter" end
  for _, id in ipairs(ALL_BTN_IDS) do
    if F.ptInRect(mx, my, uiZones[id]) then return id end
  end
  return nil
end

function F.screenToGridCoords(mx, my)
  local vp = uiZones.gridViewport
  if not vp or not F.ptInRect(mx, my, vp) then return nil end
  local gx = math.floor((mx - vp.x + gridScrollX) / gridZoom)
  local gy = math.floor((my - vp.y + gridScrollY) / gridZoom)
  return gx, gy, F.gridPixelToCell(gx, gy)
end

function F.setSizeFromSliderX(mx)
  local r = uiZones.sz_slider
  if not r then return end
  local ratio = math.max(0, math.min(1, (mx - r.x) / math.max(1, r.width)))
  F.setCurrentBrushSize(1 + math.floor(ratio * 15 + 0.5))
end

function F.detectCropHandle(mx, my, shiftKey)
  local z = cropZoom or 1
  local rx = cropViewOriginX + cropX * z
  local ry = cropViewOriginY + cropY * z
  local rw = cropW * z
  local rh = cropH * z
  local tol = 10

  local nearL = math.abs(mx - rx) <= tol and my >= (ry - tol) and my <= (ry + rh + tol)
  local nearR = math.abs(mx - (rx + rw)) <= tol and my >= (ry - tol) and my <= (ry + rh + tol)
  local nearT = math.abs(my - ry) <= tol and mx >= (rx - tol) and mx <= (rx + rw + tol)
  local nearB = math.abs(my - (ry + rh)) <= tol and mx >= (rx - tol) and mx <= (rx + rw + tol)

  if nearL and nearT then return "tl" end
  if nearR and nearT then return "tr" end
  if nearL and nearB then return "bl" end
  if nearR and nearB then return "br" end
  if nearL then return "left" end
  if nearR then return "right" end
  if nearT then return "top" end
  if nearB then return "bottom" end

  -- Solo mover el cuadro completo desde el tirador central [+] o con Shift+Arrastrar adentro;
  -- en cualquier otro punto del lienzo, arrastrar con clic izquierdo dibuja un recorte nuevo limpio.
  local midX = rx + math.floor(rw / 2)
  local midY = ry + math.floor(rh / 2)
  if rw >= 24 and rh >= 24 and math.abs(mx - midX) <= 8 and math.abs(my - midY) <= 8 then
    return "move"
  end
  if shiftKey and mx >= rx and mx < (rx + rw) and my >= ry and my < (ry + rh) then
    return "move"
  end
  return "new"
end

function F.applyStrokeSample(cellInfo)
  if not cellInfo or not F.isSpriteAlive(attachedSprite) then return end
  local fNum = cellInfo.frameNum
  local buf = strokeBuffers[fNum]
  if not buf then
    local orig = F.getActiveCellImage(fNum)
    strokePreImages[fNum] = Image(orig)
    buf = Image(orig)
    strokeBuffers[fNum] = buf
  end

  local sz = F.currentBrushSize()
  if strokeLastCell then
    if strokeLastCell.rIdx ~= cellInfo.rIdx or strokeLastCell.colIdx ~= cellInfo.colIdx or
       strokeLastCell.lx ~= cellInfo.lx or strokeLastCell.ly ~= cellInfo.ly then
      strokeDraggedPixels = strokeDraggedPixels + 1
    end
  end

  if strokeLastCell and strokeLastCell.rIdx == cellInfo.rIdx and strokeLastCell.colIdx == cellInfo.colIdx then
    F.drawBresenhamLine(buf, strokeLastCell.lx, strokeLastCell.ly, cellInfo.lx, cellInfo.ly, sz, strokePixelVal)
  else
    F.stampBrush(buf, cellInfo.lx, cellInfo.ly, sz, strokePixelVal)
  end

  strokeLastCell = { rIdx = cellInfo.rIdx, colIdx = cellInfo.colIdx, lx = cellInfo.lx, ly = cellInfo.ly }

  if autoFollowRow and cellInfo.rIdx ~= playRowIdx then
    playRowIdx = cellInfo.rIdx
    if playColIdx > activeRows[playRowIdx].length then playColIdx = 1 end
    loopPingPong = (activeRows[playRowIdx].aniDir == AniDir.PING_PONG)
  end
end

function F.switchInternalTool(newTool)
  if floatingSel and not F.isSelectionTool(newTool) and newTool ~= "move_sel" then
    F.commitFloatingSelection()
  end
  if newTool == "move_sel" then
    activeTool = lastSelectVariant
    return
  end
  if F.isSelectionTool(newTool) then
    lastSelectVariant = newTool
  end
  isPolyLassoActive = false
  lassoPoints = {}
  activeTool = newTool
end

function F.jumpRealCanvasToFrame(frameNum, rIdx, colIdx)
  if not F.isSpriteAlive(attachedSprite) or not frameNum then return end
  if frameNum < 1 or frameNum > #attachedSprite.frames then return end

  -- Si el primer clic del doble clic acaba de poner 1 solo puntito sin arrastrar (< 0.38s), revertirlo limpio
  if lastSingleTapInfo and (os.clock() - lastSingleTapInfo.clock) < 0.40 and lastSingleTapInfo.frameNum == frameNum then
    F.commitFrameBuffersToSprite({ [frameNum] = lastSingleTapInfo.preImg }, "Revertir toque de doble clic")
    lastSingleTapInfo = nil
  end

  if rIdx then
    playRowIdx = rIdx
    playColIdx = colIdx or 1
    loopPingPong = (activeRows[playRowIdx] and activeRows[playRowIdx].aniDir == AniDir.PING_PONG) or false
    elapsedSec = 0
  end

  pcall(function()
    if app.activeSprite ~= attachedSprite then
      app.activeSprite = attachedSprite
    end
    app.activeFrame = frameNum
    app.refresh()
  end)
  F.showTempNotice("Lienzo real enviado al Frame " .. tostring(frameNum))
  if dlg then dlg:repaint() end
end

function F.onMouseDownMain(ev)
  local mx, my = ev.x, ev.y
  local zone = F.hitTestZone(mx, my)

  -- Arrastre de divisores de ancho (Cuadros de Tags y Panel Derecho)
  if zone == "dock_splitter" then
    draggingDockSplitter = true
    splitterDragStartX = mx
    splitterOrigWidth = dockWidth
    return
  elseif zone == "tag_splitter" then
    draggingTagSplitter = true
    splitterDragStartX = mx
    splitterOrigWidth = tagBoxWidth
    return
  elseif zone == "sz_slider" then
    isDraggingSizeSlider = true
    F.setSizeFromSliderX(mx)
    if dlg then dlg:repaint() end
    return
  end

  if zone then
    -- Los accesos a otra vista conservan el recorte visible, como Listo.
    if viewMode == "crop" and (zone:match("^tool_") or zone:match("^scope_")) then
      F.finishCrop(true)
    end
    if zone == "tool_pencil" then viewMode = "grid"; F.switchInternalTool("pencil")
    elseif zone == "tool_eraser" then viewMode = "grid"; F.switchInternalTool("eraser")
    elseif zone == "tool_picker" then viewMode = "grid"; F.switchInternalTool("eyedropper")
    elseif zone == "tool_bucket" then viewMode = "grid"; F.switchInternalTool("bucket")
    elseif zone == "tool_select" then viewMode = "grid"; F.switchInternalTool(lastSelectVariant)
    elseif zone == "tool_hand"   then viewMode = "grid"; F.switchInternalTool("hand")
    elseif zone == "sz_dec"      then F.setCurrentBrushSize(F.currentBrushSize() - 1)
    elseif zone == "sz_inc"      then F.setCurrentBrushSize(F.currentBrushSize() + 1)
    elseif zone == "btn_shape"   then brushShape = (brushShape == "circle") and "square" or "circle"
    elseif zone == "btn_onion_main" or zone == "pb_onion" then onionMode = (onionMode + 1) % 3
    elseif zone == "btn_ref_mode" then refMode = (refMode % 3) + 1
    elseif zone == "btn_toggle_pb" then showPlaybackDock = not showPlaybackDock
    elseif zone == "scope_all" then
      if floatingSel then F.commitFloatingSelection() end
      F.clearSelectionState(); viewMode = "grid"; tagScope = "all"; F.rebuildTagsAndRows()
    elseif zone == "scope_group" then
      if floatingSel then F.commitFloatingSelection() end
      F.clearSelectionState(); viewMode = "grid"; tagScope = "group"; F.rebuildTagsAndRows()
    elseif zone == "scope_custom" then
      if floatingSel then F.commitFloatingSelection() end
      F.clearSelectionState()
      if viewMode == "tags" then
        viewMode = "grid"; tagScope = "custom"; F.rebuildTagsAndRows()
      else
        viewMode = "tags"
      end
    elseif zone == "btn_crop_mode" then
      if viewMode == "crop" then F.finishCrop(true)
      else F.beginCrop() end
    elseif zone == "crop_z_out" then cropZoom = math.max(1, (cropZoom or 2) - 1)
    elseif zone == "crop_z_fit" or zone == "crop_reset_view" then cropZoom = nil; cropPanX = 0; cropPanY = 0
    elseif zone == "crop_z_in"  then cropZoom = math.min(24, (cropZoom or 2) + 1)
    elseif zone == "btn_z_out"  then gridZoom = math.max(1, gridZoom - 1)
    elseif zone == "btn_z_lbl"  then gridZoom = 2; gridScrollX = 0; gridScrollY = 0
    elseif zone == "btn_z_in"   then gridZoom = math.min(16, gridZoom + 1)
    elseif zone == "btn_labels" then
      -- Ciclar: Izquierda -> Derecha -> Oculto -> Izquierda
      if not showRowLabels then
        showRowLabels = true; labelsOnRight = false
      elseif not labelsOnRight then
        labelsOnRight = true
      else
        showRowLabels = false; labelsOnRight = false
      end
    elseif zone == "btn_bg_mode" then bgMode = (bgMode % 3) + 1
    elseif zone == "btn_lang" then LANG = writeSharedLang((LANG == "en") and "es" or "en")
    elseif zone == "sv_rect"    then F.switchInternalTool("rect_marquee")
    elseif zone == "sv_ellipse" then F.switchInternalTool("ellipse_marquee")
    elseif zone == "sv_lasso"   then F.switchInternalTool("lasso")
    elseif zone == "sv_poly"    then F.switchInternalTool("poly_lasso")
    elseif zone == "sv_wand"    then F.switchInternalTool("magic_wand")
    elseif zone == "sv_contig"  then wandContiguous = not wandContiguous
    elseif zone == "sel_left"   then F.nudgeSelection(-1, 0)
    elseif zone == "sel_up"     then F.nudgeSelection(0, -1)
    elseif zone == "sel_down"   then F.nudgeSelection(0, 1)
    elseif zone == "sel_right"  then F.nudgeSelection(1, 0)
    elseif zone == "sel_fliph"  then F.flipSelectionMask(true)
    elseif zone == "sel_flipv"  then F.flipSelectionMask(false)
    elseif zone == "sel_copy"   then F.copySelectionToClipboard()
    elseif zone == "sel_del"    then F.deleteSelectedPixels()
    elseif zone == "sel_drop"   then F.commitFloatingSelection(); F.clearSelectionState()
    elseif zone == "sel_paste"  then F.pasteClipboardAtActiveCell()
    elseif zone == "crop_auto"  then
      local before = F.currentCropRect()
      local r = F.computeAutoCrop(activeRows, 3)
      F.setCropRect(r.x, r.y, r.width, r.height)
      F.recordCropChange(before)
    elseif zone == "crop_full"  then
      if F.isSpriteAlive(attachedSprite) then
        local before = F.currentCropRect()
        F.setCropRect(0, 0, attachedSprite.width, attachedSprite.height)
        F.recordCropChange(before)
      end
    elseif zone == "crop_ghost" then cropShowGhost = not cropShowGhost
    elseif zone == "crop_done"  then F.finishCrop(true)
    elseif zone == "crop_cancel" then F.finishCrop(false)
    elseif zone == "crop_undo" then F.undoCrop(false)
    elseif zone == "tp_all"     then for _, g in ipairs(allGroups) do customCheckedGroups[g.id] = true end
    elseif zone == "tp_none"    then for _, g in ipairs(allGroups) do customCheckedGroups[g.id] = false end
    elseif zone == "tp_done"    then tagScope = "custom"; viewMode = "grid"; F.rebuildTagsAndRows()
    elseif zone == "pb_z_out"   then previewZoom = math.max(1, (previewZoom or 2) - 1)
    elseif zone == "pb_z_in"    then previewZoom = math.min(16, (previewZoom or 2) + 1)
    elseif zone == "pb_flip"    then flipX = not flipX
    elseif zone == "pb_auto"    then autoFollowRow = not autoFollowRow
    elseif zone == "pb_prev"    then
      isPlaying = false
      local len = (activeRows[playRowIdx] and activeRows[playRowIdx].length) or 1
      playColIdx = (playColIdx > 1) and (playColIdx - 1) or len
    elseif zone == "pb_play"    then isPlaying = not isPlaying; elapsedSec = 0; lastTickClock = os.clock()
    elseif zone == "pb_next"    then
      isPlaying = false
      local len = (activeRows[playRowIdx] and activeRows[playRowIdx].length) or 1
      playColIdx = (playColIdx < len) and (playColIdx + 1) or 1
    elseif zone == "pb_loop"    then loopPingPong = not loopPingPong; playPingDir = 1
    end
    if dlg then dlg:repaint() end
    return
  end

  -- Selector de grupos de Tags
  if viewMode == "tags" and uiZones.tp_items then
    for _, it in ipairs(uiZones.tp_items) do
      if F.ptInRect(mx, my, it.rect) then
        customCheckedGroups[it.gid] = not customCheckedGroups[it.gid]
        if dlg then dlg:repaint() end
        return
      end
    end
    return
  end

  -- Editor Visual de Recorte X / Y:
  -- Clic izquierdo SIEMPRE recorta (nunca se bloquea con la herramienta Mano);
  -- Clic derecho, clic central o Espacio mueven la vista al hacer zoom.
  if viewMode == "crop" and F.ptInRect(mx, my, uiZones.cropStage) then
    if ev.button == MouseButton.MIDDLE or ev.button == MouseButton.RIGHT or spaceHeld then
      isCropPanning = true
      cropPanStartMX, cropPanStartMY = mx, my
      cropPanOrigX, cropPanOrigY = cropPanX, cropPanY
      return
    end

    local z = cropZoom or 1
    F.recordCropChange(cropDragBefore)
    cropDragBefore = F.currentCropRect()
    cropDragMode = F.detectCropHandle(mx, my, ev.shiftKey)
    cropDragStartMX, cropDragStartMY = mx, my
    cropDragOrigRect = Rectangle(cropX, cropY, cropW, cropH)
    if cropDragMode == "new" and F.isSpriteAlive(attachedSprite) then
      local sx = math.max(0, math.min(attachedSprite.width - 1, math.floor((mx - cropViewOriginX) / z)))
      local sy = math.max(0, math.min(attachedSprite.height - 1, math.floor((my - cropViewOriginY) / z)))
      cropDragOrigRect = Rectangle(sx, sy, 1, 1)
      F.setCropRect(sx, sy, 1, 1)
      if dlg then dlg:repaint() end
    end
    return
  end

  -- Vista de Cuadricula Editable
  if viewMode == "grid" then
    if F.ptInRect(mx, my, uiZones.vTrack) then
      if F.ptInRect(mx, my, uiZones.vThumb) then
        vSbDragging = true; vSbDragOffset = my - uiZones.vThumb.y
      else
        local vp = uiZones.gridViewport
        local totalH = #activeRows * cropH * gridZoom
        gridScrollY = math.floor(((my - uiZones.vTrack.y) / math.max(1, uiZones.vTrack.height)) * math.max(0, totalH - vp.height))
        if dlg then dlg:repaint() end
      end
      return
    end
    if F.ptInRect(mx, my, uiZones.hTrack) then
      if F.ptInRect(mx, my, uiZones.hThumb) then
        hSbDragging = true; hSbDragOffset = mx - uiZones.hThumb.x
      else
        local vp = uiZones.gridViewport
        local totalW = F.getMaxCols() * cropW * gridZoom
        gridScrollX = math.floor(((mx - uiZones.hTrack.x) / math.max(1, uiZones.hTrack.width)) * math.max(0, totalW - vp.width))
        if dlg then dlg:repaint() end
      end
      return
    end

    -- Clic en Cuadros de Informacion de Tag
    for _, rl in ipairs(uiZones.rowLabelRects or {}) do
      if F.ptInRect(mx, my, rl.rect) then
        playRowIdx = rl.rIdx
        playColIdx = 1
        loopPingPong = (activeRows[playRowIdx].aniDir == AniDir.PING_PONG)
        elapsedSec = 0
        if dlg then dlg:repaint() end
        return
      end
    end

    local gx, gy, cellInfo = F.screenToGridCoords(mx, my)
    if gx then
      if ev.button == MouseButton.MIDDLE or spaceHeld or activeTool == "hand" then
        isPanning = true
        panStartMouseX, panStartMouseY = mx, my
        panStartScrollX, panStartScrollY = gridScrollX, gridScrollY
        return
      end

      -- Gotero (Alt+Clic cuando no estamos en herramienta de seleccion, o herramienta Gotero)
      if activeTool == "eyedropper" or (ev.altKey and not F.isSelectionTool(activeTool)) then
        if cellInfo and F.isSpriteAlive(attachedSprite) then
          local px = F.getDisplayCellImage(cellInfo.frameNum):getPixel(cellInfo.lx, cellInfo.ly)
          pcall(function() app.fgColor = F.pixelToColor(attachedSprite, px) end)
          if dlg then dlg:repaint() end
        end
        return
      end

      -- Bote de Pintura
      if activeTool == "bucket" then
        if cellInfo and F.isSpriteAlive(attachedSprite) then
          local fillPx = F.colorToPixel(attachedSprite, app.fgColor, ev.button == MouseButton.RIGHT)
          F.floodFillCell(cellInfo.frameNum, cellInfo.lx, cellInfo.ly, fillPx)
          if dlg then dlg:repaint() end
        end
        return
      end

      -- Las 5 Variantes de Seleccion
      if F.isSelectionTool(activeTool) then
        if ev.button == MouseButton.RIGHT then
          if floatingSel then F.commitFloatingSelection() end
          F.clearSelectionState()
          if dlg then dlg:repaint() end
          return
        end

        local combine = "replace"
        if ev.shiftKey then combine = "add"
        elseif ev.altKey then combine = "sub" end

        -- Si hace clic dentro de una mascara activa (sin Shift/Alt), iniciar arrastre para mover pixeles
        if combine == "replace" and selMask and F.isPixelInSelMask(gx, gy) and not isPolyLassoActive then
          F.liftSelectionIfNeeded()
          isMovingSelection = true
          moveDragStartGX = gx - (floatingSel and floatingSel.offsetX or 0)
          moveDragStartGY = gy - (floatingSel and floatingSel.offsetY or 0)
          return
        end

        if floatingSel and combine == "replace" then
          F.commitFloatingSelection()
          F.clearSelectionState()
        elseif floatingSel then
          F.commitFloatingSelection()
        end

        selCombineMode = combine

        if activeTool == "magic_wand" then
          if cellInfo then
            local m = F.buildMagicWandMask(cellInfo, wandContiguous)
            F.mergeNewMask(m, selCombineMode)
            if dlg then dlg:repaint() end
          end
          return
        elseif activeTool == "poly_lasso" then
          if not isPolyLassoActive then
            isPolyLassoActive = true
            lassoPoints = { { gx, gy } }
          else
            local first = lassoPoints[1]
            if #lassoPoints >= 3 and math.abs(gx - first[1]) <= 1 and math.abs(gy - first[2]) <= 1 then
              F.mergeNewMask(F.buildPolygonMask(lassoPoints), selCombineMode)
              isPolyLassoActive = false
              lassoPoints = {}
            else
              lassoPoints[#lassoPoints + 1] = { gx, gy }
            end
          end
          if dlg then dlg:repaint() end
          return
        elseif activeTool == "lasso" then
          isDraggingShapeSel = true
          lassoPoints = { { gx, gy } }
          if dlg then dlg:repaint() end
          return
        else
          -- rect_marquee o ellipse_marquee
          isDraggingShapeSel = true
          selStartGX, selStartGY = gx, gy
          selCurGX, selCurGY = gx, gy
          if dlg then dlg:repaint() end
          return
        end
      end

      -- Lapiz o Borrador
      if (activeTool == "pencil" or activeTool == "eraser") and cellInfo and F.isSpriteAlive(attachedSprite) then
        isPaintingStroke = true
        strokeIsErase = (activeTool == "eraser") or (ev.button == MouseButton.RIGHT)
        strokePixelVal = F.colorToPixel(attachedSprite, app.fgColor, strokeIsErase)
        strokeBuffers = {}
        strokePreImages = {}
        strokeDraggedPixels = 0
        strokeLastCell = nil
        F.applyStrokeSample(cellInfo)
        if dlg then dlg:repaint() end
        return
      end
    end
  end
end

function F.onDoubleClickMain(ev)
  local mx, my = ev.x, ev.y
  if viewMode ~= "grid" then return end

  -- Si estamos cerrando un Lazo Poligonal con doble clic, completar el poligono sin saltar
  if activeTool == "poly_lasso" and isPolyLassoActive and #lassoPoints >= 2 then
    F.mergeNewMask(F.buildPolygonMask(lassoPoints), selCombineMode)
    isPolyLassoActive = false
    lassoPoints = {}
    if dlg then dlg:repaint() end
    return
  end

  -- Doble clic en un Cuadro de Tag -> envia el lienzo real al primer frame de ese Tag
  for _, rl in ipairs(uiZones.rowLabelRects or {}) do
    if F.ptInRect(mx, my, rl.rect) then
      local row = activeRows[rl.rIdx]
      if row then
        F.jumpRealCanvasToFrame(row.from, rl.rIdx, 1)
      end
      return
    end
  end

  -- Doble clic sobre cualquier celda de frame -> envia el lienzo real a ese frame exacto
  local _, _, cellInfo = F.screenToGridCoords(mx, my)
  if cellInfo then
    F.jumpRealCanvasToFrame(cellInfo.frameNum, cellInfo.rIdx, cellInfo.colIdx)
  end
end

-- Firma numerica ultra-ligera de visibilidad/opacidad de capas (sin leer pixeles ni crear strings)
function F.computeVisibilitySignature(spr)
  if not spr then return 0 end
  local h = 2166136261
  local function walk(container)
    for i = 1, #container.layers do
      local lyr = container.layers[i]
      local visBit = lyr.isVisible and 1 or 0
      local opVal = 255
      if not lyr.isGroup then
        pcall(function() if lyr.opacity then opVal = lyr.opacity end end)
      end
      h = ((h * 33) + visBit * 257 + opVal) % 2147483647
      if lyr.isGroup then
        walk(lyr)
      end
    end
  end
  pcall(function() walk(spr) end)
  return h
end

function F.checkVisibilityChanged(forceRefresh)
  if isInternalChange or isClosing or not F.isSpriteAlive(attachedSprite) then return false end
  local sig = F.computeVisibilitySignature(attachedSprite)
  if forceRefresh or sig ~= lastVisSignature then
    lastVisSignature = sig
    F.invalidateFrameCache(nil)
    if dlg then dlg:repaint() end
    return true
  end
  return false
end

function F.onMouseMoveMain(ev)
  local mx, my = ev.x, ev.y

  if not cursorInsideCanvas then
    cursorInsideCanvas = true
    F.checkVisibilityChanged(false)
  end

  if draggingDockSplitter then
    local delta = splitterDragStartX - mx
    dockWidth = math.max(148, math.min(380, splitterOrigWidth + delta))
    if dlg then dlg:repaint() end
    return
  end

  if draggingTagSplitter then
    local delta = labelsOnRight and (splitterDragStartX - mx) or (mx - splitterDragStartX)
    tagBoxWidth = math.max(54, math.min(280, splitterOrigWidth + delta))
    if dlg then dlg:repaint() end
    return
  end

  if isDraggingSizeSlider then
    F.setSizeFromSliderX(mx)
    if dlg then dlg:repaint() end
    return
  end

  if isCropPanning then
    cropPanX = cropPanOrigX + (mx - cropPanStartMX)
    cropPanY = cropPanOrigY + (my - cropPanStartMY)
    if dlg then dlg:repaint() end
    return
  end

  if viewMode == "crop" and cropDragMode and cropDragOrigRect and F.isSpriteAlive(attachedSprite) then
    local spr = attachedSprite
    local z = cropZoom or 1
    local dx = math.floor((mx - cropDragStartMX) / z + 0.5)
    local dy = math.floor((my - cropDragStartMY) / z + 0.5)
    local ox, oy, ow, oh = cropDragOrigRect.x, cropDragOrigRect.y, cropDragOrigRect.width, cropDragOrigRect.height
    local x1, y1, x2, y2 = ox, oy, ox + ow - 1, oy + oh - 1

    if cropDragMode == "move" then
      F.setCropRect(
        math.max(0, math.min(spr.width - ow, ox + dx)),
        math.max(0, math.min(spr.height - oh, oy + dy)),
        ow, oh
      )
    elseif cropDragMode == "new" then
      local curX = math.max(0, math.min(spr.width - 1, math.floor((mx - cropViewOriginX) / z)))
      local curY = math.max(0, math.min(spr.height - 1, math.floor((my - cropViewOriginY) / z)))
      local nx1, nx2 = math.min(ox, curX), math.max(ox, curX)
      local ny1, ny2 = math.min(oy, curY), math.max(oy, curY)
      F.setCropRect(nx1, ny1, nx2 - nx1 + 1, ny2 - ny1 + 1)
    else
      if cropDragMode == "left" or cropDragMode == "tl" or cropDragMode == "bl" then
        x1 = math.max(0, math.min(x2, ox + dx))
      end
      if cropDragMode == "right" or cropDragMode == "tr" or cropDragMode == "br" then
        x2 = math.min(spr.width - 1, math.max(x1, (ox + ow - 1) + dx))
      end
      if cropDragMode == "top" or cropDragMode == "tl" or cropDragMode == "tr" then
        y1 = math.max(0, math.min(y2, oy + dy))
      end
      if cropDragMode == "bottom" or cropDragMode == "bl" or cropDragMode == "br" then
        y2 = math.min(spr.height - 1, math.max(y1, (oy + oh - 1) + dy))
      end
      F.setCropRect(x1, y1, x2 - x1 + 1, y2 - y1 + 1)
    end
    if dlg then dlg:repaint() end
    return
  end

  if vSbDragging and uiZones.vTrack and uiZones.vThumb and uiZones.gridViewport then
    local vp = uiZones.gridViewport
    local totalH = #activeRows * cropH * gridZoom
    local range = math.max(1, uiZones.vTrack.height - uiZones.vThumb.height)
    local ratio = math.max(0, math.min(1, (my - uiZones.vTrack.y - vSbDragOffset) / range))
    gridScrollY = math.floor(ratio * math.max(0, totalH - vp.height))
    if dlg then dlg:repaint() end
    return
  end
  if hSbDragging and uiZones.hTrack and uiZones.hThumb and uiZones.gridViewport then
    local vp = uiZones.gridViewport
    local totalW = F.getMaxCols() * cropW * gridZoom
    local range = math.max(1, uiZones.hTrack.width - uiZones.hThumb.width)
    local ratio = math.max(0, math.min(1, (mx - uiZones.hTrack.x - hSbDragOffset) / range))
    gridScrollX = math.floor(ratio * math.max(0, totalW - vp.width))
    if dlg then dlg:repaint() end
    return
  end

  if isPanning then
    gridScrollX = panStartScrollX - (mx - panStartMouseX)
    gridScrollY = panStartScrollY - (my - panStartMouseY)
    if dlg then dlg:repaint() end
    return
  end

  if isPaintingStroke then
    local _, _, ci = F.screenToGridCoords(mx, my)
    if ci then
      hoverCellInfo = {
        rIdx = ci.rIdx, colIdx = ci.colIdx, frameNum = ci.frameNum,
        lx = ci.lx, ly = ci.ly, sx = cropX + ci.lx, sy = cropY + ci.ly
      }
      F.applyStrokeSample(ci)
      if dlg then dlg:repaint() end
    else
      strokeLastCell = nil
    end
    return
  end

  if isDraggingShapeSel and uiZones.gridViewport then
    local vp = uiZones.gridViewport
    local gx = math.max(0, math.floor((mx - vp.x + gridScrollX) / gridZoom))
    local gy = math.max(0, math.floor((my - vp.y + gridScrollY) / gridZoom))
    if activeTool == "lasso" then
      local last = lassoPoints[#lassoPoints]
      if not last or last[1] ~= gx or last[2] ~= gy then
        lassoPoints[#lassoPoints + 1] = { gx, gy }
      end
    else
      selCurGX, selCurGY = gx, gy
    end
    if dlg then dlg:repaint() end
    return
  end

  if isMovingSelection and floatingSel and uiZones.gridViewport then
    local vp = uiZones.gridViewport
    local gx = math.floor((mx - vp.x + gridScrollX) / gridZoom)
    local gy = math.floor((my - vp.y + gridScrollY) / gridZoom)
    floatingSel.offsetX = gx - moveDragStartGX
    floatingSel.offsetY = gy - moveDragStartGY
    F.rebuildSelMaskFromFloating()
    F.updateFloatingPreviewBuffers()
    if dlg then dlg:repaint() end
    return
  end

  local newZone = F.hitTestZone(mx, my)
  local newHoverCell = nil
  if viewMode == "grid" then
    local _, _, ci = F.screenToGridCoords(mx, my)
    if ci then
      newHoverCell = {
        rIdx = ci.rIdx, colIdx = ci.colIdx, frameNum = ci.frameNum,
        lx = ci.lx, ly = ci.ly, sx = cropX + ci.lx, sy = cropY + ci.ly
      }
    end
  end

  local changed = (newZone ~= hoverZone)
  if (newHoverCell == nil) ~= (hoverCellInfo == nil) then
    changed = true
  elseif newHoverCell and hoverCellInfo then
    if newHoverCell.frameNum ~= hoverCellInfo.frameNum or newHoverCell.lx ~= hoverCellInfo.lx or newHoverCell.ly ~= hoverCellInfo.ly then
      changed = true
    end
  end

  hoverZone = newZone
  hoverCellInfo = newHoverCell
  if changed and dlg then dlg:repaint() end
end

function F.onMouseUpMain()
  draggingDockSplitter = false
  draggingTagSplitter = false
  isDraggingSizeSlider = false
  isCropPanning = false
  if cropDragBefore then
    F.recordCropChange(cropDragBefore)
    cropDragBefore = nil
    if dlg then dlg:repaint() end
  end
  cropDragMode = nil
  cropDragOrigRect = nil
  vSbDragging = false
  hSbDragging = false
  isPanning = false
  isMovingSelection = false

  if isDraggingShapeSel then
    isDraggingShapeSel = false
    if activeTool == "rect_marquee" then
      F.mergeNewMask(F.buildRectMask(selStartGX, selStartGY, selCurGX, selCurGY), selCombineMode)
    elseif activeTool == "ellipse_marquee" then
      F.mergeNewMask(F.buildEllipseMask(selStartGX, selStartGY, selCurGX, selCurGY), selCombineMode)
    elseif activeTool == "lasso" then
      F.mergeNewMask(F.buildPolygonMask(lassoPoints), selCombineMode)
      lassoPoints = {}
    end
    if dlg then dlg:repaint() end
  end

  if isPaintingStroke then
    isPaintingStroke = false
    strokeLastCell = nil
    local toCommit = strokeBuffers
    local preImgs = strokePreImages
    local dragged = strokeDraggedPixels
    strokeBuffers = {}
    strokePreImages = {}

    -- Si fue un toque puntual sin arrastrar en un unico frame, recordarlo por 0.4s por si es un doble clic
    local onlyFrame = nil
    local fCount = 0
    for fNum in pairs(toCommit) do fCount = fCount + 1; onlyFrame = fNum end
    if fCount == 1 and dragged == 0 and preImgs[onlyFrame] then
      lastSingleTapInfo = { clock = os.clock(), frameNum = onlyFrame, preImg = preImgs[onlyFrame] }
    else
      lastSingleTapInfo = nil
    end

    F.commitFrameBuffersToSprite(toCommit, strokeIsErase and "Borrar en Cuadricula Pyxel" or "Pintar en Cuadricula Pyxel")
    if dlg then dlg:repaint() end
  end
end

function F.onWheelMain(ev)
  local dy = ev.deltaY or 0
  local dx = ev.deltaX or 0
  if dy == 0 and dx == 0 then return end

  -- Rueda encima del slider de tamano = cambiar tamano de Lapiz/Borrador rapidamente
  if F.ptInRect(ev.x, ev.y, uiZones.sz_slider) then
    F.setCurrentBrushSize(F.currentBrushSize() + ((dy < 0) and 1 or -1))
    if dlg then dlg:repaint() end
    return
  end

  -- Rueda encima del visor de Playback = Zoom del preview
  if uiZones.pbStage and F.ptInRect(ev.x, ev.y, uiZones.pbStage) then
    previewZoom = math.max(1, math.min(16, (previewZoom or 2) + ((dy < 0) and 1 or -1)))
    if dlg then dlg:repaint() end
    return
  end

  -- Rueda en el Modo de Recorte Visual X/Y = Zoom centrado exactamente bajo el cursor (1x..24x)
  if viewMode == "crop" and uiZones.cropStage and F.ptInRect(ev.x, ev.y, uiZones.cropStage) then
    local oldZ = cropZoom or 1
    local newZ = math.max(1, math.min(24, oldZ + ((dy < 0) and 1 or -1)))
    if newZ ~= oldZ and F.isSpriteAlive(attachedSprite) then
      local spr = attachedSprite
      local stg = uiZones.cropStage
      local oldOriginX = stg.x + math.floor((stg.width - spr.width * oldZ) / 2) + cropPanX
      local oldOriginY = stg.y + math.floor((stg.height - spr.height * oldZ) / 2) + cropPanY
      -- Mantener fijo bajo el cursor el punto de imagen (imgX, imgY)
      local imgX = (ev.x - oldOriginX) / oldZ
      local imgY = (ev.y - oldOriginY) / oldZ
      local baseNewOriginX = stg.x + math.floor((stg.width - spr.width * newZ) / 2)
      local baseNewOriginY = stg.y + math.floor((stg.height - spr.height * newZ) / 2)
      cropPanX = math.floor(ev.x - imgX * newZ - baseNewOriginX + 0.5)
      cropPanY = math.floor(ev.y - imgY * newZ - baseNewOriginY + 0.5)
      cropZoom = newZ
      if dlg then dlg:repaint() end
    end
    return
  end

  if viewMode == "tags" then
    tagPickerScrollY = tagPickerScrollY + dy * 22
    if dlg then dlg:repaint() end
    return
  end

  if viewMode == "grid" then
    if ev.ctrlKey or (app.os and app.os.macos and ev.metaKey) then
      gridZoom = math.max(1, math.min(16, gridZoom + ((dy < 0) and 1 or -1)))
    elseif ev.altKey then
      -- Alt + Rueda tambien ajusta el tamano de pincel/borrador al vuelo
      F.setCurrentBrushSize(F.currentBrushSize() + ((dy < 0) and 1 or -1))
    elseif ev.shiftKey then
      gridScrollX = gridScrollX + (dy ~= 0 and dy or dx) * math.max(24, cropW * gridZoom)
    else
      gridScrollY = gridScrollY + dy * math.max(24, math.floor(cropH * gridZoom * 0.75))
      if dx ~= 0 then gridScrollX = gridScrollX + dx * math.max(24, cropW * gridZoom) end
    end
    if dlg then dlg:repaint() end
  end
end

function F.onKeyDownMain(ev)
  F.reloadAsepriteKeymapIfChanged(false)
  if ev.code == "Space" then
    spaceHeld = true
    return
  end

  local ctrl = ev.ctrlKey or (app.os and app.os.macos and ev.metaKey)

  -- En recorte, el historial es de la vista y no de los pixeles del sprite.
  if viewMode == "crop" then
    local handled = true
    if ev.code == "Escape" then
      F.finishCrop(false)
    elseif ev.code == "Enter" or ev.code == "NumpadEnter" then
      F.finishCrop(true)
    elseif ctrl and ev.code == "KeyZ" then
      F.undoCrop(ev.shiftKey)
    elseif ctrl and (ev.code == "KeyY" or ev.code == "KeyC" or ev.code == "KeyV" or ev.code == "KeyD") then
      -- Evitar que los atajos de la cuadricula modifiquen el sprite durante el recorte.
    else
      handled = false
    end
    if handled then
      pcall(function() ev:stopPropagation() end)
      if dlg then dlg:repaint() end
      return
    end
  end

  -- Cerrar poligono activo con Enter o cancelar con Escape
  if isPolyLassoActive then
    if ev.code == "Enter" or ev.code == "NumpadEnter" then
      if #lassoPoints >= 2 then F.mergeNewMask(F.buildPolygonMask(lassoPoints), selCombineMode) end
      isPolyLassoActive = false; lassoPoints = {}
      pcall(function() ev:stopPropagation() end)
      if dlg then dlg:repaint() end
      return
    elseif ev.code == "Escape" then
      isPolyLassoActive = false; lassoPoints = {}
      pcall(function() ev:stopPropagation() end)
      if dlg then dlg:repaint() end
      return
    end
  end

  -- Atajos universales Ctrl+Z / Ctrl+Y / Ctrl+C / Ctrl+V / Ctrl+D
  if ctrl and ev.code == "KeyZ" then
    if floatingSel then F.commitFloatingSelection(); F.clearSelectionState() end
    pcall(function() if ev.shiftKey then app.command.Redo() else app.command.Undo() end end)
    F.invalidateFrameCache(nil)
    pcall(function() ev:stopPropagation() end)
    if dlg then dlg:repaint() end
    return
  elseif ctrl and ev.code == "KeyY" then
    if floatingSel then F.commitFloatingSelection(); F.clearSelectionState() end
    pcall(function() app.command.Redo() end)
    F.invalidateFrameCache(nil)
    pcall(function() ev:stopPropagation() end)
    if dlg then dlg:repaint() end
    return
  elseif ctrl and ev.code == "KeyC" and selMask then
    F.copySelectionToClipboard()
    pcall(function() ev:stopPropagation() end)
    if dlg then dlg:repaint() end
    return
  elseif ctrl and ev.code == "KeyV" and clipboardData then
    F.pasteClipboardAtActiveCell()
    pcall(function() ev:stopPropagation() end)
    return
  end

  local candidates = F.keyEventToNormCandidates(ev)
  for _, norm in ipairs(candidates) do
    -- 1. Si hay una seleccion activa, priorizar comandos de contexto Selection (ej. W/A/S/D mover, 1 borrar, 0/9 flip)
    if selMask then
      if keyBindings.deselect and keyBindings.deselect[norm] then
        if floatingSel then F.commitFloatingSelection() end
        F.clearSelectionState()
        pcall(function() ev:stopPropagation() end)
        if dlg then dlg:repaint() end
        return
      elseif keyBindings.clearSel[norm] then
        F.deleteSelectedPixels()
        pcall(function() ev:stopPropagation() end)
        if dlg then dlg:repaint() end
        return
      elseif keyBindings.flipH[norm] then
        F.flipSelectionMask(true)
        pcall(function() ev:stopPropagation() end)
        return
      elseif keyBindings.flipV[norm] then
        F.flipSelectionMask(false)
        pcall(function() ev:stopPropagation() end)
        return
      elseif keyBindings.moveLeft[norm] then
        F.nudgeSelection(-1, 0); pcall(function() ev:stopPropagation() end); return
      elseif keyBindings.moveRight[norm] then
        F.nudgeSelection(1, 0); pcall(function() ev:stopPropagation() end); return
      elseif keyBindings.moveUp[norm] then
        F.nudgeSelection(0, -1); pcall(function() ev:stopPropagation() end); return
      elseif keyBindings.moveDown[norm] then
        F.nudgeSelection(0, 1); pcall(function() ev:stopPropagation() end); return
      end
    end

    -- 2. Tamano de pincel / borrador segun teclas reales de Aseprite
    if keyBindings.brushInc[norm] then
      F.setCurrentBrushSize(F.currentBrushSize() + 1)
      pcall(function() ev:stopPropagation() end)
      if dlg then dlg:repaint() end
      return
    elseif keyBindings.brushDec[norm] then
      F.setCurrentBrushSize(F.currentBrushSize() - 1)
      pcall(function() ev:stopPropagation() end)
      if dlg then dlg:repaint() end
      return
    end

    -- 3. Zoom segun teclas reales de Aseprite
    if keyBindings.zoomIn[norm] then
      if viewMode == "crop" then cropZoom = math.min(24, (cropZoom or 2) + 1)
      else gridZoom = math.min(16, gridZoom + 1) end
      pcall(function() ev:stopPropagation() end)
      if dlg then dlg:repaint() end
      return
    elseif keyBindings.zoomOut[norm] then
      if viewMode == "crop" then cropZoom = math.max(1, (cropZoom or 2) - 1)
      else gridZoom = math.max(1, gridZoom - 1) end
      pcall(function() ev:stopPropagation() end)
      if dlg then dlg:repaint() end
      return
    end

    -- 4. Herramientas (incluyendo las 5 variantes de seleccion!) segun teclas reales de Aseprite
    local mappedTool = keyBindings.tools[norm]
    if mappedTool then
      F.switchInternalTool(mappedTool)
      pcall(function() ev:stopPropagation() end)
      if dlg then dlg:repaint() end
      return
    end
  end
end

function F.onKeyUpMain(ev)
  if ev.code == "Space" then
    spaceHeld = false
  end
end

--------------------------------------------------------------------------------
-- Enlace en Vivo con Sprite y Barra de Herramientas Nativa de Aseprite
--------------------------------------------------------------------------------
function F.detachSpriteEvents()
  if spriteChangeListener and F.isSpriteAlive(attachedSprite) then
    local lst = spriteChangeListener
    pcall(function() attachedSprite.events:off(lst) end)
  end
  spriteChangeListener = nil
end

function F.focusGridOnFrame(frameNum, scrollIntoView)
  if not frameNum or not activeRows or #activeRows == 0 then return false end
  for rIdx, row in ipairs(activeRows) do
    if frameNum >= row.from and frameNum <= row.to then
      local colIdx = frameNum - row.from + 1
      playRowIdx = rIdx
      playColIdx = colIdx
      loopPingPong = (row.aniDir == AniDir.PING_PONG)
      elapsedSec = 0

      if scrollIntoView and uiZones.gridViewport then
        local vp = uiZones.gridViewport
        local cellW = cropW * gridZoom
        local cellH = cropH * gridZoom
        local cellY1 = (rIdx - 1) * cellH
        local cellY2 = cellY1 + cellH
        local cellX1 = (colIdx - 1) * cellW
        local cellX2 = cellX1 + cellW

        if cellY1 < gridScrollY then
          gridScrollY = cellY1
        elseif cellY2 > gridScrollY + vp.height then
          gridScrollY = math.max(0, cellY2 - vp.height)
        end

        if cellX1 < gridScrollX then
          gridScrollX = cellX1
        elseif cellX2 > gridScrollX + vp.width then
          gridScrollX = math.max(0, cellX2 - vp.width)
        end
        F.clampGridScroll(vp.width, vp.height)
      end
      return true
    end
  end
  return false
end

function F.syncActiveSpriteBinding()
  if isInternalChange or isClosing then return end
  local spr = app.activeSprite
  if not spr then return end

  local curF = (app.activeFrame and app.activeFrame.sprite == spr) and app.activeFrame.frameNumber or 1

  if spr ~= attachedSprite then
    if viewMode == "crop" then F.finishCrop(true)
    else F.rememberCrop(attachedSprite) end
    F.clearSelectionState()
    strokeBuffers = {}
    F.detachSpriteEvents()
    attachedSprite = spr
    F.invalidateFrameCache(nil)
    F.rebuildTagsAndRows()
    F.initCropForSprite(spr)
    gridScrollX = 0
    gridScrollY = 0
    playRowIdx = 1
    playColIdx = 1
    cropZoom = nil
    lastObservedFrameNum = curF
    lastVisSignature = F.computeVisibilitySignature(spr)
    F.focusGridOnFrame(curF, true)

    pcall(function()
      spriteChangeListener = spr.events:on("change", function()
        if isInternalChange or isClosing then return end
        F.invalidateFrameCache(nil)
        F.rebuildTagsAndRows()
        if dlg then dlg:repaint() end
      end)
    end)
  else
    -- Tambien registra la ruta cuando un sprite sin guardar recibe un nombre.
    if viewMode ~= "crop" then F.rememberCrop(spr) end
    local newEdit = F.resolveEditableLayer(spr)
    if newEdit ~= activeEditLayer then
      if floatingSel then F.commitFloatingSelection() end
      F.invalidateFrameCache(nil)
    end
    if tagScope == "group" then
      F.rebuildTagsAndRows()
    end
    if curF ~= lastObservedFrameNum then
      lastObservedFrameNum = curF
      F.focusGridOnFrame(curF, true)
    end
  end

  if dlg then dlg:repaint() end
end

function F.saveStateBeforeClose(captureBounds)
  if isClosing then return end
  -- Con ventanas multiples, onclose puede recibir bounds antiguos porque ownDisplay
  -- ya fue destruido. Solo capturar directamente antes de cerrar por atajo.
  if captureBounds then F.captureLiveBounds() end
  isClosing = true
  if boundsTimer then
    local t = boundsTimer
    boundsTimer = nil
    pcall(function() t:stop() end)
  end
  if floatingSel then pcall(F.commitFloatingSelection) end
  if viewMode == "crop" then F.finishCrop(true)
  else F.rememberCrop(attachedSprite) end
  if animTimer then
    local t = animTimer
    animTimer = nil
    pcall(function() t:stop() end)
  end
  F.detachSpriteEvents()
  if siteChangeListener then
    local sl = siteChangeListener
    siteChangeListener = nil
    pcall(function() app.events:off(sl) end)
  end
  if afterCmdListener then
    local ac = afterCmdListener
    afterCmdListener = nil
    pcall(function() app.events:off(ac) end)
  end
  if _G.__VISTA_CUADRICULA_NOTIFY_VISIBILITY then
    _G.__VISTA_CUADRICULA_NOTIFY_VISIBILITY = nil
  end
  F.flushWindowPrefs()
end

--------------------------------------------------------------------------------
-- Inicializacion de Ventana y Reloj de Alta Precision (Tiempo Real de Frames)
--------------------------------------------------------------------------------
F.reloadAsepriteKeymapIfChanged(true)
pcall(function()
  if app.activeTool and app.activeTool.id then
    lastObservedAseToolId = app.activeTool.id
    local mapped = SUPPORTED_TOOLS_MAP[lastObservedAseToolId]
    if mapped then F.switchInternalTool(mapped) end
  end
end)

dlg = Dialog{
  title = tr("Cuadricula Pyxel - Editor por Tags", "Sheet Grid Editor"),
  onclose = function()
    F.saveStateBeforeClose(false)
    if _G.__VISTA_CUADRICULA_PYXEL_DLG == dlg then
      _G.__VISTA_CUADRICULA_PYXEL_DLG = nil
      _G.__VISTA_CUADRICULA_PYXEL_SAVE = nil
    end
    dlg = nil
  end
}

local initW = lastValidBounds and math.max(344, lastValidBounds.width - 16) or 740
local initH = lastValidBounds and math.max(208, lastValidBounds.height - 32) or 440

dlg:canvas{
  id = "pyxel_allinone_canvas",
  width = initW,
  height = initH,
  hexpand = true,
  vexpand = true,
  focus = true,
  onpaint = F.onPaintMain,
  onmousedown = F.onMouseDownMain,
  ondblclick = F.onDoubleClickMain,
  onmousemove = F.onMouseMoveMain,
  onmouseup = F.onMouseUpMain,
  onkeydown = F.onKeyDownMain,
  onkeyup = F.onKeyUpMain,
  onmouseleave = function()
    spaceHeld = false
    cursorInsideCanvas = false
    if hoverZone or hoverCellInfo then
      hoverZone = nil
      hoverCellInfo = nil
      if dlg and not isPaintingStroke then dlg:repaint() end
    end
  end,
  onwheel = F.onWheelMain,
}

lastTickClock = os.clock()
animTimer = Timer{
  interval = 0.016,
  ontick = function()
    if isClosing or not dlg or not F.isSpriteAlive(attachedSprite) then return end

    -- Espejar cambios de herramienta y de frame hechos en el timeline o en otros scripts (ej. Grupos_de_Frames)
    pcall(function()
      if app.activeTool and app.activeTool.id and app.activeTool.id ~= lastObservedAseToolId then
        lastObservedAseToolId = app.activeTool.id
        local mapped = SUPPORTED_TOOLS_MAP[lastObservedAseToolId]
        if mapped and mapped ~= activeTool then
          F.switchInternalTool(mapped)
          dlg:repaint()
        end
      end
      if app.activeSprite == attachedSprite and app.activeFrame then
        local fNow = app.activeFrame.frameNumber
        if fNow and fNow ~= lastObservedFrameNum then
          lastObservedFrameNum = fNow
          if tagScope == "group" then F.rebuildTagsAndRows() end
          F.focusGridOnFrame(fNow, true)
          dlg:repaint()
        end
      end
    end)

    local now = os.clock()
    local dt = now - lastTickClock
    lastTickClock = now
    if dt <= 0.0005 or dt > 0.5 then dt = 0.016 end

    if statusNotice and now >= statusNoticeUntil then
      statusNotice = nil
      dlg:repaint()
    end

    if not showPlaybackDock or not isPlaying then return end

    -- Solo mientras el Playback corre en vivo, revisar ojitos cada 0.40s (~0.03ms)
    if (now - lastVisCheckClock) >= 0.40 then
      lastVisCheckClock = now
      F.checkVisibilityChanged(false)
    end

    local row = activeRows[playRowIdx]
    if not row or row.length <= 1 then return end

    elapsedSec = elapsedSec + dt

    local advanced = false
    local safety = 0
    while safety < 512 do
      safety = safety + 1
      local realDur = 0.10
      local fNum = row.from + (playColIdx - 1)
      if fNum >= 1 and fNum <= #attachedSprite.frames then
        local fd = attachedSprite.frames[fNum].duration
        if fd and fd > 0 then realDur = fd end
      end
      local targetDur = realDur
      if elapsedSec < targetDur then break end

      elapsedSec = elapsedSec - targetDur
      advanced = true
      if not loopPingPong then
        playColIdx = (playColIdx < row.length) and (playColIdx + 1) or 1
      else
        local nxt = playColIdx + playPingDir
        if nxt > row.length then
          playPingDir = -1
          nxt = math.max(1, row.length - 1)
        elseif nxt < 1 then
          playPingDir = 1
          nxt = math.min(row.length, 2)
        end
        playColIdx = nxt
      end
    end
    if elapsedSec > 1.0 then elapsedSec = 0 end
    if advanced then dlg:repaint() end
  end
}

pcall(function()
  siteChangeListener = app.events:on("sitechange", F.syncActiveSpriteBinding)
end)
pcall(function()
  afterCmdListener = app.events:on("aftercommand", function()
    F.checkVisibilityChanged(false)
  end)
end)

_G.__VISTA_CUADRICULA_NOTIFY_VISIBILITY = function()
  F.checkVisibilityChanged(true)
end

F.syncActiveSpriteBinding()

_G.__VISTA_CUADRICULA_PYXEL_DLG = dlg
_G.__VISTA_CUADRICULA_PYXEL_SAVE = function() F.saveStateBeforeClose(true) end

-- Una posicion fuera del editor puede corresponder a un segundo monitor.
local function fitSavedWindow(win, recover)
  local ok,single=pcall(function() return app.preferences.experimental.multiple_windows==false end)
  if not recover and not (ok and single) then return end
  local b=win.bounds
  local w,h=app.window.width,app.window.height
  if not b or w<=0 or h<=0 then return end
  if b.x>=0 and b.y>=0 and b.x+b.width<=w and b.y+b.height<=h then return end
  win.bounds=Rectangle(math.max(0,(w-b.width)//2),math.max(0,(h-b.height)//2),b.width,b.height)
end
if lastValidBounds then
  dlg:show{ wait = false, autoscrollbars = false, bounds = lastValidBounds }
  pcall(function() dlg.bounds = lastValidBounds end)
  pcall(fitSavedWindow,dlg,recoverWindow)
else
  dlg:show{ wait = false, autoscrollbars = false }
end
-- Capturar la posicion aun cuando la ventana esta quieta en pausa o no repinta
-- al arrastrar su barra de titulo. Guardar cuando deja de cambiar (~0.3 s).
boundsTimer = Timer{
  interval = 0.15,
  ontick = function()
    if isClosing or not dlg then return end
    isReadyForBounds = true
    if not F.captureLiveBounds() and boundsDirtyTicks > 0 then
      boundsDirtyTicks = boundsDirtyTicks - 1
      if boundsDirtyTicks == 0 then F.flushWindowPrefs() end
    end
  end
}
boundsTimer:start()
animTimer:start()
