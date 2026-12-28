-- Only this entry owns networking, files, selection and wallpaper changes.
local bing = require("./providers/bing.luau")
local providers = { bing = bing }
local provider = providers[noctalia.getConfig("source")] or bing
local market = bing.market(noctalia.getConfig("market"))
local root = noctalia.pluginDataDir()
local items, selected = {}, 1
local listing, applying = false, false
local generation = 0
local previews = {}
local previewPending = {}

local function status(kind, message)
  noctalia.state.set("status", { kind = kind, message = message or "" })
end

local function publish()
  noctalia.state.set("catalog", { items = items, selected = selected, source = provider.label })
end

local function validFile(path)
  local info = noctalia.fileInfo(path)
  return info and not info.isDir and info.size > 0
end

local function preview()
  local item = items[selected]
  if not item or not root then return end
  local path = root .. "/preview-" .. item.id .. ".jpg"
  if validFile(path) then
    previews[item.id] = path
    noctalia.state.set("previews", previews)
    return
  end
  local id, token = item.id, generation
  if previewPending[id] == token then return end
  previewPending[id] = token
  local part = path .. "." .. token .. ".part"
  local accepted = noctalia.download(item.thumbnailUrl, part, function(ok)
    if token ~= generation then noctalia.removeFile(part); return end
    previewPending[id] = nil
    if ok and validFile(part) and noctalia.renameFile(part, path) then
      previews[id] = path
      noctalia.state.set("previews", previews)
    else
      noctalia.removeFile(part)
      if not applying and not listing and items[selected] and items[selected].id == id then
        status("error", noctalia.tr("error.preview"))
      end
    end
  end)
  if not accepted then
    previewPending[id] = nil
    if not applying and not listing then status("error", noctalia.tr("error.preview")) end
  end
end

local function refresh()
  if listing or applying then return end
  listing = true
  generation = generation + 1
  local token = generation
  local oldId = items[selected] and items[selected].id
  status("loading", noctalia.tr("status.loading"))
  local accepted = noctalia.http({ url = provider.listUrl(market) }, function(res)
    if token ~= generation then return end
    listing = false
    if not res.ok or res.status < 200 or res.status >= 300 then
      status("error", noctalia.tr("error.list") .. " (HTTP " .. tostring(res.status) .. ")")
      return
    end
    local data = noctalia.json.decode(res.body)
    local nextItems, err = provider.parse(data)
    if not nextItems then status("error", err); return end
    items, selected = nextItems, 1
    for i, item in ipairs(items) do if item.id == oldId then selected = i end end
    publish()
    noctalia.log("Catalog ready: " .. #items .. " images; selected " .. selected)
    status("ready", noctalia.tr("status.ready"))
    preview() -- Thumbnail only: refresh NEVER applies or downloads originals.
  end)
  if not accepted then
    listing = false
    status("error", noctalia.tr("error.list"))
  end
end

local function move(delta)
  if applying or listing or #items == 0 then return end
  selected = ((selected - 1 + delta) % #items) + 1
  publish()
  noctalia.log("Browsing " .. selected .. "/" .. #items .. " (wallpaper unchanged)")
  preview() -- Browsing NEVER changes the desktop wallpaper.
end

local function apply()
  if applying or listing or not root or not items[selected] then return end
  applying = true
  local item = items[selected]
  local path = root .. "/image-" .. item.id .. ".jpg"
  local token = generation
  local part = path .. "." .. token .. ".part"
  local function finish()
    if token ~= generation then return end
    applying = false
    noctalia.setWallpaper(path)
    status("applied", noctalia.tr("status.applied"))
  end
  if validFile(path) then finish(); return end
  status("downloading", noctalia.tr("status.downloading"))
  local function download(url, fallback)
    local accepted = noctalia.download(url, part, function(ok)
      if token ~= generation then noctalia.removeFile(part); return end
      if ok and validFile(part) and noctalia.renameFile(part, path) then
        finish()
      elseif fallback then
        noctalia.removeFile(part)
        download(item.fallbackUrl, false)
      else
        applying = false
        noctalia.removeFile(part)
        status("error", noctalia.tr("error.download"))
      end
    end)
    if not accepted then
      applying = false
      status("error", noctalia.tr("error.download"))
    end
  end
  download(item.imageUrl, true)
end

function onIpc(event)
  if event == "refresh" then refresh()
  elseif event == "next" then move(1)
  elseif event == "previous" then move(-1)
  elseif event == "apply" then apply()
  end
end

-- Settings changes invalidate callbacks; never apply an old market's image.
function onConfigChanged()
  generation = generation + 1
  provider = providers[noctalia.getConfig("source")] or bing
  market = bing.market(noctalia.getConfig("market"))
  items, selected, previews = {}, 1, {}
  previewPending = {}
  listing, applying = false, false
  publish()
  noctalia.state.set("previews", previews)
  refresh()
end

noctalia.setUpdateInterval(3600000)
function update() end -- Manual refresh only; no timed wallpaper changes.
publish()
if root then refresh() else status("error", noctalia.tr("error.cache")) end
