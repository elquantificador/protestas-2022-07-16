-- ============================================================
-- Figuras y entrada de cada artículo
--
-- 1. Una imagen sola en su párrafo se convierte en #grafico(...). Si el autor
--    escribió una línea en cursiva "Gráfico N: ..." justo antes, se usa como
--    pie. Si escribió una línea en cursiva "Fuente: ..." o "Nota: ..." justo
--    después, se usa como nota. Sin pie del autor, la revista pone
--    "Gráfico N." con numeración propia por artículo.
-- 2. El primer párrafo, si va antes del primer encabezado, es la entrada
--    (#lead), que se compone en un tamaño mayor.
--
-- Con REVISTA_REF=1 el filtro no produce Typst: deja solo el texto visible
-- (pies, notas, celdas de tabla y notas al pie al final) para que
-- scripts/check.py lo compare con el PDF.
-- ============================================================

local ref_mode = os.getenv("REVISTA_REF") ~= nil
-- Carpeta del artículo respecto a la raíz del proyecto. Las imágenes se
-- escriben con ruta desde la raíz, que Typst resuelve igual en cualquier archivo.
local article_dir = os.getenv("REVISTA_DIR") or ""
local stringify = pandoc.utils.stringify
local footnotes = {}

-- Las citas ya pasaron por citeproc: se usa su texto (por ejemplo [1]) y no la
-- cita nativa de Typst, que requeriría su propia bibliografía.
local function typst_of(blocks)
  local doc = pandoc.Pandoc(blocks):walk({
    Cite = function(cite)
      return cite.content
    end,
  })
  local text = pandoc.write(doc, "typst")
  return (text:gsub("%s+$", ""))
end

local function typst_string(text)
  return '"' .. text:gsub("\\", "\\\\"):gsub('"', '\\"') .. '"'
end

local function single_image(block)
  if block.t ~= "Para" and block.t ~= "Plain" then
    return nil
  end
  local image = nil
  for _, el in ipairs(block.content) do
    if el.t == "Image" then
      if image then
        return nil
      end
      image = el
    elseif el.t ~= "SoftBreak" and el.t ~= "Space" and el.t ~= "LineBreak" then
      return nil
    end
  end
  return image
end

-- Contenido de un párrafo que es solo texto en cursiva, o el párrafo mismo.
local function inner_inlines(block, require_emph)
  if block == nil or (block.t ~= "Para" and block.t ~= "Plain") then
    return nil
  end
  if #block.content == 1 and block.content[1].t == "Emph" then
    return block.content[1].content
  end
  if require_emph then
    return nil
  end
  return block.content
end

local function is_caption(inlines)
  local text = stringify(inlines)
  return text:find("^Gr\u{E1}fico%s*%d") ~= nil or text:find("^Grafico%s*%d") ~= nil
end

local function is_note(inlines)
  local text = stringify(inlines)
  return text:find("^Fuente") ~= nil or text:find("^Nota") ~= nil
end

-- Una imagen de baja resolución no se amplía más allá de 150 ppp. Devuelve el
-- ancho máximo en puntos, o nil si la imagen aguanta el ancho de la columna.
local function max_width(path)
  if path:lower():match("%.svg$") or path:lower():match("%.pdf$") then
    return nil
  end
  local file = io.open(path, "rb")
  if file == nil then
    return nil
  end
  local data = file:read("a")
  file:close()
  local ok, size = pcall(pandoc.image.size, data)
  if not ok or size == nil or size.width == nil then
    return nil
  end
  local points = size.width / 150 * 72
  if points < 430 then
    return string.format("%.1fpt", points)
  end
  return nil
end

local function figure_blocks(blocks)
  local out = {}
  local i = 1
  while i <= #blocks do
    local block = blocks[i]
    local image = single_image(block)
    if image == nil then
      table.insert(out, block)
      i = i + 1
    else
      local caption, note = nil, nil
      local previous = out[#out]
      local before = inner_inlines(previous, true)
      if before and is_caption(before) then
        caption = before
        table.remove(out)
      end
      local after = inner_inlines(blocks[i + 1], false)
      if after and is_note(after) then
        note = after
        i = i + 1
      end
      if ref_mode then
        if caption then
          table.insert(out, pandoc.Para(caption))
        end
        if note then
          table.insert(out, pandoc.Para(note))
        end
      else
        -- Si build_pdf.py copió el gráfico dibujado desde los datos del sitio
        -- (--graficos), se usa ese PDF vectorial en lugar de la imagen de R.
        local src = image.src
        local web = src:gsub("%.%w+$", "-web.pdf")
        local web_file = io.open(article_dir .. "/" .. web, "rb")
        local is_web = false
        if web_file then
          web_file:close()
          src = web
          is_web = true
        end
        local call = "#grafico(" .. typst_string("/" .. article_dir .. "/" .. src)
        local limit = max_width(article_dir .. "/" .. src)
        if limit then
          call = call .. ", ancho-max: " .. limit
        end
        -- Un gráfico dibujado desde los datos del sitio puede crecer hasta
        -- 19 cm de alto antes de reducirse: así no se achica su letra.
        if is_web then
          call = call .. ", alto-max: 19cm"
        end
        call = call .. ", alt: " .. typst_string(stringify(image.caption))
        if caption then
          call = call .. ", caption: [" .. typst_of({ pandoc.Plain(caption) }) .. "]"
        end
        if note then
          call = call .. ", note: [" .. typst_of({ pandoc.Plain(note) }) .. "]"
        end
        table.insert(out, pandoc.RawBlock("typst", call .. ")"))
      end
      i = i + 1
    end
  end
  return out
end

local function lead_blocks(blocks)
  local first_header = nil
  for index, block in ipairs(blocks) do
    if block.t == "Header" then
      first_header = index
      break
    end
  end
  if first_header == nil or first_header == 1 then
    return blocks
  end
  -- La entrada es el primer párrafo antes del primer encabezado que no sea solo
  -- un enlace (el artículo de las protestas abre con un enlace a su versión en
  -- inglés).
  local lead_index = nil
  for index = 1, first_header - 1 do
    local block = blocks[index]
    local link_only = block.t == "Para" and #block.content == 1 and block.content[1].t == "Link"
    if block.t == "Para" and not link_only then
      lead_index = index
      break
    end
  end
  if lead_index == nil then
    return blocks
  end
  local out = {}
  for index, block in ipairs(blocks) do
    if index == lead_index then
      table.insert(out, pandoc.RawBlock("typst", "#lead[" .. typst_of({ block }) .. "]"))
    else
      table.insert(out, block)
    end
  end
  return out
end

-- En el texto de referencia cada nota deja su número en el lugar del marcador
-- y su contenido al final, como las compone la revista.
local note_count = 0

local function Note(note)
  if not ref_mode then
    return nil
  end
  note_count = note_count + 1
  local label = tostring(note_count)
  table.insert(footnotes, pandoc.Para({ pandoc.Str(label .. " " .. stringify(note.content)) }))
  return pandoc.Str(label)
end

local function Table(tbl)
  if not ref_mode then
    return nil
  end
  local rows = {}
  local function add(source_rows)
    for _, row in ipairs(source_rows) do
      for _, cell in ipairs(row.cells) do
        table.insert(rows, pandoc.Para({ pandoc.Str(stringify(cell.contents)) }))
      end
    end
  end
  add(tbl.head.rows)
  for _, body in ipairs(tbl.bodies) do
    add(body.body)
  end
  add(tbl.foot.rows)
  return rows
end

local function Pandoc(doc)
  local blocks = figure_blocks(doc.blocks)
  if not ref_mode then
    blocks = lead_blocks(blocks)
  end
  for _, note in ipairs(footnotes) do
    table.insert(blocks, note)
  end
  return pandoc.Pandoc(blocks, doc.meta)
end

return { { Note = Note, Table = Table }, { Pandoc = Pandoc } }
