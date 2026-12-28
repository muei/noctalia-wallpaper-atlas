local function send(event)
  -- Fixed IPC words only; no remote metadata is interpolated into commands.
  noctalia.runAsync("noctalia msg plugin muei/wallpaper-atlas:service all " .. event)
end

local function render()
  local catalog = noctalia.state.get("catalog") or { items = {}, selected = 1 }
  local state = noctalia.state.get("status") or { kind = "loading", message = "" }
  local previews = noctalia.state.get("previews") or {}
  local item = catalog.items[catalog.selected]
  local busy = state.kind == "loading" or state.kind == "downloading"
  local rows = {
    ui.row({ align = "center", gap = 8 }, {
      ui.label({ text = "Wallpaper Atlas", fontSize = 18, fontWeight = "bold", flexGrow = 1 }),
      ui.button({ text = noctalia.tr("action.refresh"), glyph = "refresh", enabled = not busy, onClick = "onRefresh" }),
      ui.button({ glyph = "close", onClick = "onCloseClicked" }),
    }),
    ui.label({ text = (catalog.source or "Bing") .. " · " .. noctalia.tr("panel.recent"), opacity = 0.7 }),
  }
  if item then
    if previews[item.id] then
      rows[#rows + 1] = ui.image({ path = previews[item.id], height = 280, fit = "contain", radius = 8 })
    else
      rows[#rows + 1] = ui.box({ height = 280, fill = "surface_container", radius = 8 })
    end
    rows[#rows + 1] = ui.label({ text = item.title, fontSize = 16, maxWidth = 580, maxLines = 2 })
    rows[#rows + 1] = ui.label({ text = item.credit, maxWidth = 580, maxLines = 2, opacity = 0.7 })
    rows[#rows + 1] = ui.label({ text = item.date .. " · " .. catalog.selected .. "/" .. #catalog.items })
    rows[#rows + 1] = ui.row({ gap = 8 }, {
      ui.button({ text = noctalia.tr("action.previous"), enabled = not busy, onClick = "onPrevious" }),
      ui.button({ text = noctalia.tr("action.next"), enabled = not busy, onClick = "onNext" }),
      ui.button({ text = noctalia.tr("action.apply"), variant = "primary", enabled = not busy, onClick = "onApply" }),
      ui.button({ text = noctalia.tr("action.source"), enabled = item.link ~= "", onClick = "onSource" }),
    })
  end
  rows[#rows + 1] = ui.label({ text = state.message, maxWidth = 580, opacity = 0.7 })
  panel.render(ui.scroll({ padding = 16, gap = 10, flexGrow = 1 }, rows))
end

function onOpen() render() end
function onRefresh() send("refresh") end
function onNext() send("next") end
function onPrevious() send("previous") end
function onApply() send("apply") end
function onCloseClicked() panel.close() end
function onSource()
  local catalog = noctalia.state.get("catalog")
  local item = catalog and catalog.items[catalog.selected]
  if item and item.link ~= "" then
    local quoted = "'" .. item.link:gsub("'", "'\\''") .. "'"
    noctalia.runAsync("xdg-open " .. quoted)
  end
end
noctalia.state.watch("catalog", render)
noctalia.state.watch("status", render)
noctalia.state.watch("previews", render)
