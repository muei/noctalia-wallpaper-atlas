-- Offline behavior tests. Run from the project root: lua tests/run.lua
local bing = assert(loadfile("providers/bing.luau"))()
local fixture = { images = {
  { urlbase = "/th?id=OHR.First_EN-US123", startdate = "20261228", title = "First",
    copyright = "First (Copyright)", copyrightlink = "https://www.bing.com/search?q=first" },
  { urlbase = "/th?id=OHR.Second_EN-US456", startdate = "20261227", title = "Second" },
} }
assert(bing.market("../../bad") == "en-us")
assert(bing.market("zh-CN") == "zh-cn")
assert(bing.listUrl("en-US"):find("n=8", 1, true))
assert(bing.parse(nil) == nil)
assert(bing.parse({ images = {} }) == nil)
local parsed = assert(bing.parse(fixture))
assert(#parsed == 2 and parsed[1].date == "2026-12-28")
assert(parsed[1].imageUrl:find("_UHD.jpg", 1, true))
assert(parsed[1].link == fixture.images[1].copyrightlink)
local bad = { images = {
  { urlbase = "https://evil.example/image", startdate = "20261228" },
  { urlbase = "/th?id=OHR.../escape", startdate = "20261228" },
  fixture.images[1], fixture.images[1],
} }
assert(#assert(bing.parse(bad)) == 1)
local evilLink = { images = {
  { urlbase = "/th?id=OHR.Safe_EN-US123", startdate = "20261228", copyrightlink = "javascript:bad" },
} }
assert(bing.parse(evilLink)[1].link == "")
print("PASS: provider validation, dates, deduplication, URL restrictions")

local state, files, http, downloads, applied = {}, {}, {}, {}, {}
local failHttpStart, failDownloadStart = false, false
local env = setmetatable({}, { __index = _G })
env.require = function(path) return assert(loadfile(path))() end
env.noctalia = {
  getConfig = function(key) return key == "source" and "bing" or "en-US" end,
  pluginDataDir = function() return "/cache/atlas" end,
  tr = function(key) return key end,
  log = function() end,
  state = { set = function(key, value) state[key] = value end },
  fileInfo = function(path) return files[path] and { size = files[path], isDir = false } end,
  removeFile = function(path) files[path] = nil; return true end,
  renameFile = function(from, to) files[to], files[from] = files[from], nil; return true end,
  setWallpaper = function(path) applied[#applied + 1] = path end,
  setUpdateInterval = function() end,
  json = { decode = function(body) return body == "valid" and fixture or nil end },
  http = function(req, cb)
    if failHttpStart then return false end
    http[#http + 1] = { req = req, cb = cb }; return true
  end,
  download = function(url, path, cb)
    if failDownloadStart then return false end
    downloads[#downloads + 1] = { url = url, path = path, cb = cb }; return true
  end,
}
local function resolveList()
  table.remove(http, 1).cb({ ok = true, status = 200, body = "valid" })
end
local function finishDownload(index, ok)
  local d = table.remove(downloads, index)
  if ok then files[d.path] = 100 end
  d.cb(ok)
end
assert(loadfile("service.luau", "t", env))()
assert(#http == 1 and #applied == 0)
resolveList()
assert(#downloads == 1 and downloads[1].url:find("640x360"))
finishDownload(1, true)
assert(#applied == 0)
env.onIpc("next")
assert(state.catalog.selected == 2 and #applied == 0)
finishDownload(1, true)
env.onIpc("next")
assert(state.catalog.selected == 1 and #downloads == 0)
env.onIpc("previous")
assert(state.catalog.selected == 2)
env.onIpc("refresh")
resolveList()
assert(state.catalog.selected == 2 and #downloads == 0 and #applied == 0)
print("PASS: startup/refresh/browsing never apply originals; selection wraps and survives refresh")

env.onIpc("apply")
assert(#downloads == 1 and downloads[1].url:find("UHD"))
env.onIpc("apply")
assert(#downloads == 1)
finishDownload(1, false)
assert(#downloads == 1 and downloads[1].url:find("1920x1080"))
finishDownload(1, true)
assert(#applied == 1 and applied[1]:find("image%-"))
env.onIpc("apply")
assert(#downloads == 0 and #applied == 2)
print("PASS: explicit apply, duplicate prevention, UHD fallback, original cache reuse")

env.onIpc("next")
env.onIpc("apply")
env.onConfigChanged()
finishDownload(1, true)
assert(#applied == 2)
resolveList()
assert(state.catalog.selected == 1)
print("PASS: stale download after settings change cannot change wallpaper")
failHttpStart = true
env.onIpc("refresh")
assert(state.status.kind == "error")
failHttpStart = false
env.onIpc("refresh")
table.remove(http, 1).cb({ ok = false, status = 500 })
assert(state.status.kind == "error" and #state.catalog.items == 2)
env.onIpc("apply")
finishDownload(1, false)
finishDownload(1, false)
assert(#applied == 2 and state.status.kind == "error")
failDownloadStart = true
env.onIpc("apply")
assert(state.status.kind == "error")
print("PASS: request/download failures retain catalog and existing wallpaper")
