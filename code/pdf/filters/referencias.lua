-- ============================================================
-- Lista de referencias
--
-- Pandoc deja la bibliografía numerada en un div con id "refs". Se envuelve
-- en #referencias[...] para componerla con un cuerpo más pequeño.
-- ============================================================

-- citeproc ya dejó el texto de la cita (por ejemplo [1]). Se usa ese texto en
-- lugar de la cita nativa de Typst, que requeriría su propia bibliografía.
local function Cite(cite)
  return cite.content
end

local function Div(div)
  if div.identifier ~= "refs" then
    return nil
  end
  local out = { pandoc.RawBlock("typst", "#referencias[") }
  for _, block in ipairs(div.content) do
    table.insert(out, block)
  end
  table.insert(out, pandoc.RawBlock("typst", "]"))
  return out
end

return { { Cite = Cite, Div = Div } }
