_G.HCV3 = { stage = "boot" }

local Players         = game:GetService("Players")
local RS              = game:GetService("ReplicatedStorage")
local UIS             = game:GetService("UserInputService")
local HttpService     = game:GetService("HttpService")
local TweenService    = game:GetService("TweenService")
local RunService      = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local LP = Players.LocalPlayer

local fs = {
    write = writefile, read = readfile, isfile = isfile, isdir = isfolder,
    mkdir = makefolder, del = delfile, list = listfiles,
}
local hasFS = (fs.write and fs.read and fs.isfile and fs.isdir and fs.mkdir) and true or false
fs.canList = hasFS and fs.list ~= nil
local setclip = setclipboard or (syn and syn.write_clipboard) or function() end
local httpRequest = (syn and syn.request) or (http and http.request) or http_request or request
local getconns = getconnections
local gethuiFn = gethui

local CONFIG = {
    folder       = "HouseCloner",
    housesFolder = "HouseCloner/houses",
    settingsFile = "HouseCloner/settings.json",
    ledgerFile   = "HouseCloner/batch.json",
    codesFile    = "HouseCloner/codes.json",

    instant            = true,
    instantChunk       = 1000,
    buyChunk           = 40,
    buyDelay           = 0.35,
    pushChunk          = 60,
    clearLeftovers     = true,
    reuseExisting      = true,
    applyTextures      = true,
    spendEventCurrency = false,
    keepBucks          = 0,
    trimToBudget       = false,
    verifyAfterPaste   = true,
    saveClones         = true,

    subscribeWait = 2.5,
    enterWait     = 25,
    switchWait    = 8,

    batchKind      = "micro_2023",
    batchCount     = 5,
    batchUseOwned  = false,
    batchSkipDone  = true,
    renameOn       = true,
    renameTemplate = "{layout} #{n}",
    renameGap      = 13,
    listLastHouse  = false,
    houseColor     = "Default",
    houseCap       = 4000,

    scanMinValue = 0,
    scanDelay    = 0.2,
    scanAutoSave = false,

    accent     = "Midnight",
    antiAfk    = true,
    webhookOn  = false,
    webhookUrl = "",
    previewCap = 500,
    maxLog     = 400,
    autoBackup = true,
    lastBackup = "",
    lastBackupHouse = "",
    savedFavorites = {},
    savedRecent = {},
    customTheme = { "101827", "18243A", "263451", "8E9EFF", "EFF4FF", "A0AEC6", "394A66" },
    performanceMode = false,
    animateBackground = false,
    compactMode = false,
}

local PERSIST = {
    "instant", "instantChunk", "buyChunk", "buyDelay", "pushChunk", "clearLeftovers", "reuseExisting",
    "applyTextures", "spendEventCurrency", "keepBucks", "trimToBudget", "verifyAfterPaste",
    "saveClones", "subscribeWait", "enterWait", "batchKind", "batchCount",
    "batchUseOwned", "batchSkipDone", "renameOn", "renameTemplate", "renameGap",
    "listLastHouse", "houseColor", "scanMinValue", "scanDelay", "scanAutoSave", "accent", "antiAfk",
    "webhookOn", "webhookUrl", "previewCap", "autoBackup", "lastBackup", "lastBackupHouse",
    "savedFavorites", "savedRecent", "customTheme", "performanceMode", "animateBackground", "compactMode",
}

local function loadSettings()
    if not hasFS then return false end
    local ok, t = pcall(function()
        if not fs.isfile(CONFIG.settingsFile) then return nil end
        return HttpService:JSONDecode(fs.read(CONFIG.settingsFile))
    end)
    if not ok or type(t) ~= "table" then return false end
    for _, k in ipairs(PERSIST) do
        if t[k] ~= nil and type(t[k]) == type(CONFIG[k]) then CONFIG[k] = t[k] end
    end
    return true
end

local saveQueued = false
local function saveSettings()
    if not hasFS or saveQueued then return end
    saveQueued = true
    task.delay(1, function()
        saveQueued = false
        local t = {}
        for _, k in ipairs(PERSIST) do t[k] = CONFIG[k] end
        pcall(function()
            if not fs.isdir(CONFIG.folder) then fs.mkdir(CONFIG.folder) end
            fs.write(CONFIG.settingsFile, HttpService:JSONEncode(t))
        end)
    end)
end

local function setCfg(k, v)
    CONFIG[k] = v
    saveSettings()
end

local State = {
    layout      = nil,
    layoutName  = "(none)",
    running     = false,
    stopFlag    = false,
    busy        = nil,
    progress    = { done = 0, total = 0, phase = "idle" },
    scanned     = {},
    scanStatus  = "not scanned yet",
    pickedScan  = nil,
    currentSave = "None",
    lastBuy     = nil,
    lastPlan    = nil,
    lastFetch   = nil,
    houseStats  = nil,
    batchLines  = {},
    batchDirty  = true,
    boardRows   = {},
    boardDirty  = true,
}

local uiQueue, uiSlow = {}, {}
local function ui(fn) uiQueue[#uiQueue + 1] = fn end
local function uiLater(fn) uiSlow[#uiSlow + 1] = fn end

local function stamp()
    local ok, s = pcall(os.date, "%H:%M:%S")
    return ok and s or tostring(math.floor(os.clock()))
end

local Log, logDirty = {}, true
local function log(level, fmt, ...)
    local msg = tostring(fmt)
    if select("#", ...) > 0 then
        local ok, s = pcall(string.format, fmt, ...)
        msg = ok and s or (msg .. " (bad format)")
    end
    Log[#Log + 1] = ("%s %s %s"):format(stamp(), level, msg)
    if #Log > CONFIG.maxLog then table.remove(Log, 1) end
    logDirty = true
end
local function info(...) log("·", ...) end
local function okl(...)  log("+", ...) end
local function errl(...) log("!", ...) end

local function bline(fmt, ...)
    local s = tostring(fmt)
    if select("#", ...) > 0 then
        local ok, f = pcall(string.format, fmt, ...)
        s = ok and f or s
    end
    info("[batch] %s", s)
    table.insert(State.batchLines, stamp() .. "  " .. s)
    while #State.batchLines > 12 do table.remove(State.batchLines, 1) end
    State.batchDirty = true
end

local function commas(n)
    n = tonumber(n) or 0
    local s = tostring(math.floor(math.abs(n)))
    s = (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
    return (n < 0 and "-" or "") .. s
end

local function r4(x) return math.floor(x * 10000 + 0.5) / 10000 end

local Game = {}

local API = RS:WaitForChild("API", 10)
assert(API, "[HouseCloner] ReplicatedStorage.API missing — wrong game, or Adopt Me updated.")

local function rem(n)
    local r = API:FindFirstChild(n)
    if not r then warn("[HouseCloner] missing remote: " .. n) end
    return r
end

local REMOTES = {
    GetFurniture = "HousingAPI/GetFurnitureWithinHouse",
    Buy          = "HousingAPI/BuyFurnitures",
    Push         = "HousingAPI/PushFurnitureChanges",
    Remove       = "HousingAPI/SellFurniture",
    Subscribe    = "HousingAPI/SubscribeToHouse",
    Spawn        = "HousingAPI/SpawnHouse",
    BuyTexture   = "HousingAPI/BuyTexture",
    ListHouse    = "HousingAPI/ListHouse",
    UnlistHouse  = "HousingAPI/UnlistHouse",
    BuyHouse     = "HousingAPI/BuyHouseWithAddons",
    Rename       = "HousingAPI/RenameHouse",
    ColorHouse   = "HousingAPI/ColorHouse",
}
local R = {}
for key, name in pairs(REMOTES) do R[key] = rem(name) end

local ClientData  = require(RS.ClientModules.Core.ClientData)
local FurnitureDB = require(RS.ClientDB.Housing.FurnitureDB)
local HouseDB     = require(RS.ClientDB.Housing.HouseDB)

local lazyMods = {}
local function lazy(key, path)
    local m = lazyMods[key]
    if m == nil then
        local ok, res = pcall(function() return require(path()) end)
        m = ok and res or false
        lazyMods[key] = m
    end
    return m or nil
end
local function TexturesDB()     return lazy("tex", function() return RS.ClientDB.Housing.TexturesDB end) end
local function InteriorsM()     return lazy("int", function() return RS.ClientModules.Core.InteriorsM.InteriorsM end) end
local function DownloadClient() return lazy("dl",  function() return RS.ClientModules.Core.DownloadClient end) end

Game.inflight = {}
local function invoke(remote, timeout, ...)
    if not remote then return false, "remote missing", false end
    local args = table.pack(...)
    local done, ok, res = false, false, nil
    local set = Game.inflight[remote] or {}
    Game.inflight[remote] = set
    local tok = {}
    set[tok] = { t0 = os.clock(), limit = (timeout or 20) + 300 }
    task.spawn(function()
        ok, res = pcall(function() return remote:InvokeServer(table.unpack(args, 1, args.n)) end)
        done = true
        set[tok] = nil
    end)
    local t0 = os.clock()
    while not done and os.clock() - t0 < (timeout or 20) do task.wait(0.05) end
    if not done then return false, "no reply after " .. tostring(timeout or 20) .. " s", true end
    return ok, res, false
end

function Game.liveCalls(remote)
    local set, n, now = Game.inflight[remote], 0, os.clock()
    if not set then return 0 end
    for tok, rec in pairs(set) do
        if now - rec.t0 > rec.limit then
            set[tok] = nil
            errl("a purchase sent %d s ago never answered — treating it as lost", math.floor(now - rec.t0))
        else
            n = n + 1
        end
    end
    return n
end

function Game.waitInflight(remote, maxSecs)
    local t0 = os.clock()
    while Game.liveCalls(remote) > 0 and not State.stopFlag and os.clock() - t0 < (maxSecs or 120) do task.wait(0.25) end
    return Game.liveCalls(remote) == 0
end

function Game.buyGate()
    if Game.liveCalls(R.Buy) == 0 then return true end
    State.progress.phase = "waiting for the last purchase to land"
    if Game.waitInflight(R.Buy, 180) then return true end
    if State.stopFlag then return false, "stopped" end
    return false, "the last purchase is still landing on the server — wait a minute, then try again"
end

local Rules = {}

function Rules.buyKind(id)
    local db = FurnitureDB[id]
    if type(db) == "table" and db.interactable_kind and type(FurnitureDB[db.interactable_kind]) == "table" then
        return FurnitureDB[db.interactable_kind].kind or db.interactable_kind
    end
    return (type(db) == "table" and db.kind) or id
end

function Rules.classify(id)
    local db = FurnitureDB[Rules.buyKind(id)]
    if type(db) ~= "table" then return "unknown", 0 end
    if not db.can_use_in_house then return "unusable", 0 end
    if db.gamepass then return "gamepass", 0 end
    if db.off_sale or type(db.cost) ~= "number" then return "offsale", 0 end
    if db.currency_id and db.currency_id ~= "money" then return "event", db.cost end
    return "buy", db.cost
end

function Rules.name(id)
    local db = FurnitureDB[Rules.buyKind(id)]
    return (type(db) == "table" and db.name) or tostring(id)
end

local function cd(key)
    local ok, v = pcall(ClientData.get, key)
    if ok then return v end
end

function Game.houses()
    local hm, out = cd("house_manager"), {}
    if type(hm) == "table" then
        for _, h in pairs(hm) do
            if type(h) == "table" and h.house_id then out[#out + 1] = h end
        end
    end
    table.sort(out, function(a, b) return (a.house_id or 0) < (b.house_id or 0) end)
    return out
end

function Game.house(id)
    for _, h in ipairs(Game.houses()) do
        if h.house_id == id then return h end
    end
end

function Game.activeHouse()
    local hs = Game.houses()
    for _, h in ipairs(hs) do if h.active then return h end end
    return hs[1]
end

function Game.interior()
    local hi = cd("house_interior")
    return type(hi) == "table" and hi or nil
end

function Game.money()
    local v = cd("money")
    return type(v) == "number" and v or 0
end

function Game.storage()
    local s, out = cd("furniture_storage_manager"), {}
    if type(s) == "table" and type(s.storage_plus_temp) == "table" then
        for kind, n in pairs(s.storage_plus_temp) do
            if type(n) == "number" and n > 0 then out[kind] = n end
        end
    end
    return out
end

function Game.exteriors()
    local e, out = cd("house_exteriors"), {}
    if type(e) == "table" then
        for _, v in pairs(e) do
            if type(v) == "table" and v.house_id and v.player then out[#out + 1] = v end
        end
    end
    table.sort(out, function(a, b)
        return tostring(a.player_name):lower() < tostring(b.player_name):lower()
    end)
    return out
end

function Game.houseName(kind)
    local db = HouseDB[kind]
    return (type(db) == "table" and db.name) or tostring(kind)
end

function Game.houseTypes()
    local out = {}
    for kind, db in pairs(HouseDB) do
        if type(db) == "table" and type(db.cost) == "number" and db.is_for_sale
            and not db.off_sale and not db.gamepass then
            out[#out + 1] = { kind = kind, name = db.name or kind, cost = db.cost }
        end
    end
    table.sort(out, function(a, b) return a.cost < b.cost end)
    return out
end

function Game.location()
    local IM = InteriorsM()
    if not IM then return nil end
    local ok, loc = pcall(IM.get_current_location)
    return (ok and type(loc) == "table") and loc or nil
end

function Game.physicalOwner()
    local loc = Game.location()
    if not (loc and loc.destination_id == "housing") then return nil end
    local function find(t, depth)
        for k, v in pairs(t) do
            if k == "house_owner" then
                if typeof(v) == "Instance" and v:IsA("Player") then return v end
                if type(v) == "string" then return Players:FindFirstChild(v) end
                if type(v) == "number" then return Players:GetPlayerByUserId(v) end
            elseif type(v) == "table" and depth < 2 then
                local p = find(v, depth + 1)
                if p then return p end
            end
        end
    end
    local ok, p = pcall(find, loc, 0)
    return ok and p or nil
end

function Game.insideHouseOf(owner, houseId)
    local hi = Game.interior()
    if not (hi and hi.house_id and hi.player == owner) then return false end
    if houseId and hi.house_id ~= houseId then return false end
    local loc = Game.location()
    if loc and loc.destination_id and loc.destination_id ~= "housing" then return false end
    local who = Game.physicalOwner()
    if who and who ~= owner then return false end
    return true
end

function Game.homeOwner()
    local loc = Game.location()
    if not (loc and loc.destination_id == "housing") then return LP end
    local who = Game.physicalOwner()
    if who then return who end
    local hi = Game.interior()
    return (hi and hi.player) or LP
end

local lastSubscribed = nil

function Game.subscribe(owner, houseId)
    owner = owner or LP
    if not R.Subscribe then return false end
    local function there()
        local hi = Game.interior()
        return hi and hi.player == owner and hi.house_id and (houseId == nil or hi.house_id == houseId)
    end
    if there() then
        lastSubscribed = owner
        return true
    end
    local hi = Game.interior()
    if owner == LP and lastSubscribed == LP and houseId == nil and not (hi and hi.player) then return true end
    lastSubscribed = owner
    pcall(function() R.Subscribe:FireServer(owner) end)
    local t0 = os.clock()
    local limit = math.max(CONFIG.subscribeWait, owner == LP and 2.5 or 5)
    while os.clock() - t0 < limit do
        if there() then
            task.wait(0.25)
            return true
        end
        task.wait(0.15)
    end
    return false
end

local function readSubscribed(owner, houseId)
    if Game.physicalOwner() ~= owner or not Game.insideHouseOf(owner, houseId) then
        return nil, "The accessible house is not loaded."
    end
    local hi, last, stableSince, t0 = nil, -1, os.clock(), os.clock()
    while os.clock() - t0 < 8 do
        hi = Game.interior()
        if not (hi and hi.player == owner and (not houseId or hi.house_id == houseId)) or Game.physicalOwner() ~= owner then return nil, "The accessible interior changed mid-read." end
        local n = 0
        for _ in pairs(hi.furniture or {}) do n = n + 1 end
        if n ~= last then last, stableSince = n, os.clock() end
        local want = tonumber(hi.furniture_quantity)
        if (want and want > 0 and n >= want) or os.clock() - stableSince > (n > 0 and 0.8 or 2) then break end
        task.wait(0.2)
    end
    local items = {}
    for unique, d in pairs(hi.furniture or {}) do
        if type(d) == "table" and d.id and typeof(d.cframe) == "CFrame" then
            items[#items + 1] = {
                id = d.id, unique = d.unique or unique, cframe = d.cframe,
                colors = d.colors, scale = tonumber(d.scale) or 1,
                wasDefault = d.was_default and true or false,
            }
        end
    end
    return items
end

function Game.read(houseId, owner)
    owner = owner or LP
    if owner ~= LP then
        local ok, locked = pcall(ClientData.get_server, owner, "door_locked")
        if not ok or locked ~= false or Game.physicalOwner() ~= owner or not Game.insideHouseOf(owner, houseId) then
            return nil, "Visit an accessible house with the owner's permission, or import a shared layout."
        end
        return readSubscribed(owner, houseId)
    end
    if not R.GetFurniture then return nil, "remote missing" end
    Game.subscribe(LP)
    local res, why
    for attempt = 1, 4 do
        local ok, r = invoke(R.GetFurniture, 15, houseId)
        if ok and type(r) == "table" then res = r break end
        why = ok and ("server sent " .. typeof(r)) or tostring(r)
        task.wait(0.4 * attempt)
        if attempt == 2 then
            pcall(function() R.Subscribe:FireServer(LP) end)
            task.wait(0.6)
        end
    end
    if not res then return nil, why or "no reply" end
    local items = {}
    for _, w in pairs(res) do
        local d = type(w) == "table" and (w.data or w) or nil
        if type(d) == "table" and d.id and typeof(d.cframe) == "CFrame" then
            items[#items + 1] = {
                id = d.id, unique = d.unique, cframe = d.cframe,
                colors = d.colors, scale = tonumber(d.scale) or 1,
                wasDefault = d.was_default and true or false,
                wasFree = (d.was_free or d.no_value) and true or false,
            }
        end
    end
    return items
end

local PASTE_MODES = {
    instant = { buy = math.huge, buyDelay = 0,   push = math.huge, pushDelay = 0,    remove = math.huge, fast = true },
    small   = { buy = 50,        buyDelay = 0.3, push = 50,        pushDelay = 0.15, remove = 100,       fast = false },
    fix     = { buy = 8,         buyDelay = 0.4, push = 25,        pushDelay = 0.15, remove = 100,       fast = false },
}

function Game.push(changes, mode)
    if not R.Push then return false, "remote missing" end
    local m = PASTE_MODES[mode] or PASTE_MODES.small
    local size = math.max(1, math.min(#changes, m.push))
    local i = 1
    while i <= #changes do
        if State.stopFlag then return false, "stopped" end
        local chunk = {}
        for j = i, math.min(i + size - 1, #changes) do chunk[#chunk + 1] = changes[j] end
        if not pcall(function() R.Push:FireServer(chunk) end) then return false, "push failed" end
        State.progress.done = State.progress.done + #chunk
        i = i + size
        if m.pushDelay > 0 and i <= #changes then task.wait(m.pushDelay) end
    end
    return true
end

local function buyRequest(it)
    return {
        kind = Rules.buyKind(it.id),
        properties = {
            cframe = it.cframe,
            colors = type(it.colors) == "table" and table.clone(it.colors) or nil,
            scale  = it.scale or 1,
        },
    }
end

local FINAL_STATUS = {
    NO_SPACE = true, PER_FURNITURE_LIMIT_REACHED = true, PER_TAG_LIMIT_REACHED = true,
}

function Game.buy(items, chunk, delay)
    local placed, fails = 0, {}
    if not R.Buy then
        for _, it in ipairs(items) do fails[#fails + 1] = { item = it, status = "remote missing" } end
        return 0, fails
    end
    chunk = math.max(1, math.floor(chunk or 40))
    local blocked, full = {}, false
    local i = 1
    while i <= #items do
        if State.stopFlag then break end
        local batch, reqs = {}, {}
        for j = i, math.min(i + chunk - 1, #items) do
            local it = items[j]
            local kind = Rules.buyKind(it.id)
            if full then
                fails[#fails + 1] = { item = it, status = "NO_SPACE" }
            elseif blocked[kind] then
                fails[#fails + 1] = { item = it, status = blocked[kind] }
            else
                batch[#batch + 1] = it
                reqs[#reqs + 1] = buyRequest(it)
            end
        end
        i = i + chunk
        if #reqs > 0 then
            local ok, res, timedOut = invoke(R.Buy, 45 + math.floor(#reqs / 40), reqs)
            State.lastBuy = res
            if timedOut then
                errl("BuyFurnitures: no answer in time for %d piece(s) — not resending them, the server may still be placing them", #batch)
                for _, it in ipairs(batch) do fails[#fails + 1] = { item = it, status = "TIMEOUT" } end
            elseif not ok then
                errl("BuyFurnitures error: %s", tostring(res))
                for _, it in ipairs(batch) do fails[#fails + 1] = { item = it, status = "ERROR" } end
            elseif type(res) ~= "table" then
                errl("BuyFurnitures: reply was %s", typeof(res))
                for _, it in ipairs(batch) do fails[#fails + 1] = { item = it, status = "NO_REPLY" } end
            else
                local results = type(res.results) == "table" and res.results or {}
                for k, it in ipairs(batch) do
                    local r = results[k]
                    local status = type(r) == "table" and r.status or nil
                    if type(r) == "table" and r.unique and (status == nil or status == "SUCCESS") then
                        placed = placed + 1
                    else
                        status = tostring(status or (res.success and "UNKNOWN" or "REFUSED"))
                        fails[#fails + 1] = { item = it, status = status }
                        if status == "NO_SPACE" then
                            full = true
                        elseif FINAL_STATUS[status] then
                            blocked[Rules.buyKind(it.id)] = status
                        end
                    end
                end
            end
            State.progress.done = State.progress.done + #batch
            if delay and delay > 0 then task.wait(delay) end
        end
    end
    return placed, fails
end

function Game.buyInstant(items)
    local placed, fails = Game.buy(items, math.max(1, #items), 0)
    local uncertain = { TIMEOUT = true, NO_REPLY = true, UNKNOWN = true }
    local retry, final = {}, {}
    for _, f in ipairs(fails) do
        if FINAL_STATUS[f.status] or uncertain[f.status] then final[#final + 1] = f else retry[#retry + 1] = f.item end
    end
    if #retry > 0 and not State.stopFlag then
        info("%d piece(s) didn't take in the big call — retrying 100 at a time", #retry)
        local more, fails2 = Game.buy(retry, 100, 0.1)
        placed = placed + more
        for _, f in ipairs(fails2) do final[#final + 1] = f end
    end
    return placed, final
end

function Game.remove(uniques, mode, fast)
    if not R.Remove or #uniques == 0 then return 0 end
    mode = (mode == "sell") and "sell" or "store"
    local size = fast and math.max(1, #uniques) or 100
    local n = 0
    for i = 1, #uniques, size do
        local chunk = {}
        for j = i, math.min(i + size - 1, #uniques) do chunk[#chunk + 1] = uniques[j] end
        if pcall(function() R.Remove:FireServer(true, chunk, mode) end) then n = n + #chunk end
        State.progress.done = State.progress.done + #chunk
        if not fast then task.wait(0.25) end
    end
    return n
end

function Game.applyTextures(changes, fast)
    if not R.BuyTexture then return 0 end
    local n = 0
    for _, c in ipairs(changes) do
        if State.stopFlag then break end
        if pcall(function() R.BuyTexture:FireServer(c.room, c.ttype, c.id) end) then n = n + 1 end
        State.progress.done = State.progress.done + 1
        if not fast then task.wait(0.15) end
    end
    return n
end

local HOUSE_COLOR_ORDER = {
    "Default", "White", "Cream", "Pastel Pink", "Hot Pink", "Lavender", "Purple", "Sky Blue",
    "Ocean Blue", "Mint", "Forest Green", "Sunshine", "Gold", "Orange", "Coral Red", "Chocolate",
    "Charcoal", "Black",
}
local HOUSE_COLORS = {
    ["White"] = Color3.fromRGB(245, 245, 245), ["Cream"] = Color3.fromRGB(250, 236, 205),
    ["Pastel Pink"] = Color3.fromRGB(255, 196, 214), ["Hot Pink"] = Color3.fromRGB(255, 80, 160),
    ["Lavender"] = Color3.fromRGB(200, 180, 255), ["Purple"] = Color3.fromRGB(140, 90, 220),
    ["Sky Blue"] = Color3.fromRGB(140, 210, 255), ["Ocean Blue"] = Color3.fromRGB(40, 110, 200),
    ["Mint"] = Color3.fromRGB(160, 235, 200), ["Forest Green"] = Color3.fromRGB(50, 130, 70),
    ["Sunshine"] = Color3.fromRGB(255, 225, 90), ["Gold"] = Color3.fromRGB(230, 180, 50),
    ["Orange"] = Color3.fromRGB(255, 150, 60), ["Coral Red"] = Color3.fromRGB(240, 90, 80),
    ["Chocolate"] = Color3.fromRGB(110, 70, 45), ["Charcoal"] = Color3.fromRGB(60, 62, 70),
    ["Black"] = Color3.fromRGB(20, 20, 24),
}

function Game.houseCap(houseId)
    local h = Game.house(houseId)
    local n = math.clamp(math.floor(tonumber(h and h.build_limit_purchases) or 0), 0, 8)
    return (tonumber(CONFIG.houseCap) or 4000) + n * 500
end

function Game.colorHouse(houseId, color)
    if not R.ColorHouse then return false, "ColorHouse remote missing" end
    if typeof(color) ~= "Color3" then return false, "no colour" end
    return pcall(function() R.ColorHouse:FireServer(houseId, color) end)
end

function Game.buyHouse(kind, color)
    local db = HouseDB[kind]
    if type(db) ~= "table" then return nil, "unknown house type " .. tostring(kind) end
    local before = {}
    for _, h in ipairs(Game.houses()) do before[h.house_id] = true end
    local paintWith = (typeof(color) == "Color3" and color) or db.default_color or Color3.new(1, 1, 1)
    local ok, res = invoke(R.BuyHouse, 20, kind, {}, paintWith)
    if not ok then return nil, tostring(res) end
    local t0 = os.clock()
    while os.clock() - t0 < 8 do
        for _, h in ipairs(Game.houses()) do
            if not before[h.house_id] then return h.house_id end
        end
        task.wait(0.25)
    end
    return nil, "no new house showed up (server said " .. tostring(res) .. ")"
end

function Game.setActive(houseId)
    local h = Game.house(houseId)
    if not h then return false, "you don't own house #" .. tostring(houseId) end
    if h.active then return true end
    pcall(function() R.Spawn:FireServer(houseId) end)
    local t0 = os.clock()
    while os.clock() - t0 < CONFIG.switchWait do
        local hh = Game.house(houseId)
        if hh and hh.active then return true end
        task.wait(0.2)
    end
    return false, "house #" .. tostring(houseId) .. " never became active"
end

function Game.doorLocked(owner)
    if owner == LP then return false end
    local ok, locked = pcall(ClientData.get_server, owner, "door_locked")
    if not (ok and locked == true) then return false end
    local okF, friends = pcall(function() return LP:IsFriendsWith(owner.UserId) end)
    return not (okF and friends)
end

function Game.enterHouse(owner, houseId)
    owner = owner or LP
    if Game.doorLocked(owner) then
        return false, "Their door is locked. Ask the owner for access or a shared layout.", false
    end
    local IM = InteriorsM()
    if not IM then return false, "InteriorsM unavailable", false end
    for attempt = 1, 2 do
        local ok = pcall(IM.enter_smooth, "housing", "MainDoor", { house_owner = owner })
        if not ok then pcall(IM.enter, "housing", "MainDoor", { house_owner = owner }) end
        local t0 = os.clock()
        while os.clock() - t0 < CONFIG.enterWait / 2 do
            if Game.insideHouseOf(owner, houseId) then
                task.wait(1)
                return true, nil, true
            end
            task.wait(0.25)
        end
        if attempt == 1 then
            pcall(IM.enter_smooth, "Neighborhood", "MainDoor", {})
            task.wait(3)
        end
    end
    return false, "timed out walking in", true
end

function Game.enterOwnHouse(houseId)
    if houseId then
        local ok, e = Game.setActive(houseId)
        if not ok then return false, e, false end
    end
    if Game.insideHouseOf(LP, houseId) then return true, nil, true end
    return Game.enterHouse(LP, houseId)
end

function Game.rename(houseId, name)
    return pcall(function() R.Rename:FireServer(houseId, name) end)
end

function Game.listForTrade(on)
    local ok, res = invoke(on and R.ListHouse or R.UnlistHouse, 15)
    return ok, ok and (on and "listed for trade" or "unlisted") or tostring(res)
end

function Game.hop()
    local ok, e = pcall(function() TeleportService:Teleport(game.PlaceId, LP) end)
    return ok, ok and "teleporting…" or tostring(e)
end

local Plan = {}

local function near(a, b, tol) return math.abs((a or 1) - (b or 1)) <= (tol or 0.001) end

local function samePose(a, b)
    if typeof(a) ~= "CFrame" or typeof(b) ~= "CFrame" then return false end
    if (a.Position - b.Position).Magnitude > 0.05 then return false end
    return a.LookVector:Dot(b.LookVector) > 0.9995 and a.UpVector:Dot(b.UpVector) > 0.9995
end

local function colorsMatch(want, have)
    if type(want) ~= "table" then return true end
    if type(have) ~= "table" then return false end
    for k, c in pairs(want) do
        if typeof(c) == "Color3" then
            local h = have[k]
            if typeof(h) ~= "Color3" then return false end
            if math.abs(c.R - h.R) > 0.004 or math.abs(c.G - h.G) > 0.004 or math.abs(c.B - h.B) > 0.004 then
                return false
            end
        end
    end
    return true
end

function Plan.build(layout, existing, storage, money, curTex)
    local p = {
        total = #layout.items, keep = 0, move = 0, fromStorage = 0, buy = 0, cost = 0,
        event = 0, moves = {}, buys = {}, skipped = {}, leftovers = {},
        texChanges = {}, texCost = 0, money = money or 0,
    }

    local byKind = {}
    for _, it in ipairs(existing or {}) do
        if it.unique then
            local k = Rules.buyKind(it.id)
            byKind[k] = byKind[k] or {}
            table.insert(byKind[k], it)
        end
    end
    local used = {}

    local pending = {}
    for _, want in ipairs(layout.items) do
        local hit
        for _, have in ipairs(byKind[Rules.buyKind(want.id)] or {}) do
            if not used[have.unique] and near(want.scale, have.scale) and samePose(want.cframe, have.cframe) then
                hit = have
                break
            end
        end
        if hit then
            used[hit.unique] = true
            if colorsMatch(want.colors, hit.colors) then
                p.keep = p.keep + 1
            else
                p.move = p.move + 1
                p.moves[#p.moves + 1] = { unique = hit.unique, cframe = want.cframe, colors = want.colors, scale = want.scale or 1 }
            end
        else
            pending[#pending + 1] = want
        end
    end

    local need = {}
    for _, want in ipairs(pending) do
        local spare
        if CONFIG.reuseExisting then
            for _, have in ipairs(byKind[Rules.buyKind(want.id)] or {}) do
                if not used[have.unique] then spare = have break end
            end
        end
        if spare then
            used[spare.unique] = true
            p.move = p.move + 1
            p.moves[#p.moves + 1] = {
                unique = spare.unique, cframe = want.cframe,
                colors = want.colors or spare.colors, scale = want.scale or 1,
            }
        else
            need[#need + 1] = want
        end
    end

    local store = {}
    for k, n in pairs(storage or {}) do store[k] = n end
    for _, want in ipairs(need) do
        local class, cost = Rules.classify(want.id)
        local kind = Rules.buyKind(want.id)
        if class == "unknown" or class == "unusable" then
            p.skipped[#p.skipped + 1] = { item = want, why = class }
        elseif (store[kind] or 0) > 0 then
            store[kind] = store[kind] - 1
            p.fromStorage = p.fromStorage + 1
            p.buys[#p.buys + 1] = { item = want, via = "storage", cost = 0 }
        elseif class == "buy" then
            p.buy = p.buy + 1
            p.cost = p.cost + (cost or 0)
            p.buys[#p.buys + 1] = { item = want, via = "bucks", cost = cost or 0 }
        elseif class == "event" and CONFIG.spendEventCurrency then
            p.event = p.event + 1
            p.buys[#p.buys + 1] = { item = want, via = "event", cost = 0 }
        else
            p.skipped[#p.skipped + 1] = { item = want, why = (class == "event") and "event currency" or class }
        end
    end

    for _, list in pairs(byKind) do
        for _, have in ipairs(list) do
            if not used[have.unique] then p.leftovers[#p.leftovers + 1] = have end
        end
    end

    if CONFIG.applyTextures and type(layout.textures) == "table" then
        local TDB = TexturesDB()
        for room, t in pairs(layout.textures) do
            if type(t) == "table" then
                local missingRoom = type(curTex) == "table" and curTex[room] == nil
                local cur = (type(curTex) == "table" and type(curTex[room]) == "table") and curTex[room] or {}
                for _, ttype in ipairs({ "floors", "walls" }) do
                    local id = t[ttype]
                    if not missingRoom and type(id) == "string" and id ~= cur[ttype] then
                        local e = TDB and TDB[ttype] and TDB[ttype][id]
                        p.texChanges[#p.texChanges + 1] = { room = room, ttype = ttype, id = id }
                        p.texCost = p.texCost + ((type(e) == "table" and tonumber(e.cost)) or 0)
                    end
                end
            end
        end
    end

    Plan.settle(p)
    return p
end

function Plan.settle(p)
    p.spend = p.cost + p.texCost
    p.after = p.money - p.spend
    p.affordable = p.spend <= 0 or p.after >= (tonumber(CONFIG.keepBucks) or 0)
    p.work = #p.moves + #p.buys + (CONFIG.clearLeftovers and #p.leftovers or 0) + #p.texChanges
end

function Plan.trim(p)
    local budget = p.money - (tonumber(CONFIG.keepBucks) or 0) - p.texCost
    local order = {}
    for i, b in ipairs(p.buys) do if b.via == "bucks" then order[#order + 1] = i end end
    table.sort(order, function(a, b) return p.buys[a].cost > p.buys[b].cost end)
    local drop, dropped = {}, 0
    for _, i in ipairs(order) do
        if p.cost <= budget then break end
        drop[i] = true
        p.cost = p.cost - p.buys[i].cost
        p.buy = p.buy - 1
        dropped = dropped + 1
    end
    local kept = {}
    for i, b in ipairs(p.buys) do
        if drop[i] then p.skipped[#p.skipped + 1] = { item = b.item, why = "budget" }
        else kept[#kept + 1] = b end
    end
    p.buys = kept
    Plan.settle(p)
    return dropped
end

function Plan.fit(p, cap)
    cap = tonumber(cap)
    if not cap or cap <= 0 then return 0 end
    local staying = p.keep + #p.moves + (CONFIG.clearLeftovers and 0 or #p.leftovers)
    local room = math.max(0, cap - staying)
    if #p.buys <= room then return 0 end
    local kept, cut = {}, 0
    for i, b in ipairs(p.buys) do
        if i <= room then
            kept[#kept + 1] = b
        else
            cut = cut + 1
            if b.via == "bucks" then p.cost = p.cost - b.cost ; p.buy = p.buy - 1
            elseif b.via == "storage" then p.fromStorage = p.fromStorage - 1
            else p.event = p.event - 1 end
            p.skipped[#p.skipped + 1] = { item = b.item, why = "house full (" .. cap .. " max)" }
        end
    end
    p.buys = kept
    Plan.settle(p)
    return cut
end

function Plan.describe(p)
    local t = {}
    if p.keep > 0 then t[#t + 1] = p.keep .. " already right" end
    if p.move > 0 then t[#t + 1] = p.move .. " to move" end
    if p.fromStorage > 0 then t[#t + 1] = p.fromStorage .. " from storage" end
    if p.buy > 0 then t[#t + 1] = ("%d to buy ($%s)"):format(p.buy, commas(p.cost)) end
    if p.event > 0 then t[#t + 1] = p.event .. " on event currency" end
    if #p.skipped > 0 then t[#t + 1] = #p.skipped .. " unobtainable" end
    if #p.leftovers > 0 then
        t[#t + 1] = #p.leftovers .. (CONFIG.clearLeftovers and " to store" or " extra (kept)")
    end
    if #p.texChanges > 0 then t[#t + 1] = ("%d texture(s) $%s"):format(#p.texChanges, commas(p.texCost)) end
    if #t == 0 then return "nothing to do — the house already matches" end
    return table.concat(t, " · ")
end

function Plan.skipReasons(p)
    local by, order = {}, {}
    for _, s in ipairs(p.skipped) do
        if not by[s.why] then by[s.why] = 0 ; order[#order + 1] = s.why end
        by[s.why] = by[s.why] + 1
    end
    local t = {}
    for _, why in ipairs(order) do t[#t + 1] = by[why] .. " " .. why end
    return table.concat(t, " · ")
end

local function itemsOf(buys)
    local t = {}
    for _, b in ipairs(buys) do t[#t + 1] = b.item end
    return t
end

local function uniquesOf(list)
    local t = {}
    for _, it in ipairs(list) do if it.unique then t[#t + 1] = it.unique end end
    return t
end

local Txn = { state = "IDLE", houseId = nil, snapshot = nil, takenAt = nil }

function Txn.armFrom(houseId, items)
    local snap = {}
    for _, it in ipairs(items) do
        if it.unique then
            snap[#snap + 1] = { unique = it.unique, id = it.id, cframe = it.cframe, colors = it.colors, scale = it.scale or 1 }
        end
    end
    Txn.state, Txn.houseId, Txn.snapshot, Txn.takenAt = "ARMED", houseId, snap, os.time()
    return #snap
end

function Txn.commit()
    if Txn.state == "ARMED" then Txn.state = "COMMITTED" end
end

function Txn.revert(hard)
    if type(Txn.snapshot) ~= "table" or #Txn.snapshot == 0 then return false, "nothing to undo" end
    local okG, whyG = Game.buyGate()
    if not okG then return false, whyG end
    if not Game.insideHouseOf(LP, Txn.houseId) then
        local ok, e = Game.enterOwnHouse(Txn.houseId)
        if not ok then return false, "can't get back into house #" .. tostring(Txn.houseId) .. ": " .. tostring(e) end
    end
    local now = Game.read(Txn.houseId, LP)
    if not now then return false, "couldn't read the house" end

    local known, present, strays = {}, {}, {}
    for _, s in ipairs(Txn.snapshot) do known[s.unique] = true end
    for _, it in ipairs(now) do
        present[it.unique] = true
        if it.unique and not known[it.unique] then strays[#strays + 1] = it.unique end
    end

    local changes, gone = {}, {}
    for _, s in ipairs(Txn.snapshot) do
        if present[s.unique] then
            changes[#changes + 1] = { unique = s.unique, cframe = s.cframe, colors = s.colors, scale = s.scale }
        else
            gone[#gone + 1] = { id = s.id, cframe = s.cframe, colors = s.colors, scale = s.scale }
        end
    end

    State.progress = { done = 0, total = #changes + #gone + (hard and #strays or 0), phase = "undoing" }
    Game.push(changes, "small")

    local back = 0
    if #gone > 0 then
        local p = Plan.build({ items = gone }, nil, Game.storage(), Game.money(), nil)
        if p.affordable then
            back = Game.buy(itemsOf(p.buys), 10, 0.3)
        else
            errl("undo: bringing back %d removed piece(s) would cost $%s — skipped", #gone, commas(p.spend))
        end
    end
    local stored = hard and Game.remove(strays, "store") or 0
    Txn.state = "REVERTED"

    local msg = ("moved %d back"):format(#changes)
    if #gone > 0 then msg = msg .. (" · restored %d/%d removed"):format(back, #gone) end
    if hard then msg = msg .. (" · stored %d the paste added"):format(stored) end
    return true, msg
end

local Paste = {}

function Paste.apply(plan, mode)
    mode = PASTE_MODES[mode] and mode or (CONFIG.instant == false and "small" or "instant")
    local m = PASTE_MODES[mode]
    local res = { moved = 0, placed = 0, fails = {}, stored = 0, textures = 0 }
    State.progress.total = plan.work
    State.progress.done = 0

    if #plan.moves > 0 and not State.stopFlag then
        State.progress.phase = "moving pieces you own"
        if Game.push(plan.moves, mode) then res.moved = #plan.moves end
    end
    if CONFIG.clearLeftovers and #plan.leftovers > 0 and not State.stopFlag then
        State.progress.phase = "storing leftovers"
        res.stored = Game.remove(uniquesOf(plan.leftovers), "store", m.fast)
    end
    if #plan.texChanges > 0 and not State.stopFlag then
        State.progress.phase = "textures"
        res.textures = Game.applyTextures(plan.texChanges, m.fast)
    end
    if #plan.buys > 0 and not State.stopFlag then
        State.progress.phase = "buying + placing"
        local items = itemsOf(plan.buys)
        if mode == "instant" then
            res.placed, res.fails = Game.buyInstant(items)
        else
            res.placed, res.fails = Game.buy(items, m.buy, m.buyDelay)
        end
        if #res.fails > 0 then
            local by = {}
            for _, f in ipairs(res.fails) do by[f.status] = (by[f.status] or 0) + 1 end
            for status, n in pairs(by) do errl("%d piece(s) refused: %s", n, status) end
        end
    end
    return res
end

function Paste.verify(layout, houseId)
    if State.stopFlag then return nil, "stopped" end
    if not Game.waitInflight(R.Buy, 180) then
        if State.stopFlag then return nil, "stopped" end
        errl("a purchase is still landing on the server — skipped the repair pass so nothing is bought twice")
        return nil, "pending"
    end
    local now = Game.read(houseId, LP)
    if not now then return nil, "unread" end
    local hi = Game.interior() or {}
    local final = Plan.build(layout, now, Game.storage(), Game.money(), hi.textures)
    Plan.fit(final, hi.max_furniture)
    if #final.moves + #final.buys > 0 and not State.stopFlag then
        info("repair pass: %s", Plan.describe(final))
        if final.affordable then Paste.apply(final, "fix") end
        task.wait(1.5)
        local again = Game.read(houseId, LP)
        if again then
            local hi2 = Game.interior() or {}
            final = Plan.build(layout, again, Game.storage(), Game.money(), hi2.textures)
            Plan.fit(final, hi2.max_furniture)
        else
            return nil, "unread"
        end
    end
    return final
end

function Paste.run(layout, houseId, mode, onPasted)
    if not layout or #layout.items == 0 then return false, "no layout loaded" end
    if State.validateLayout then
        local v = State.validateLayout(layout)
        if v.invalid > 0 then return false, "Invalid layout: " .. v.invalid .. " malformed piece(s). See Dashboard." end
    end
    State.progress = { done = 0, total = 0, phase = "getting inside" }
    local okG, whyG = Game.buyGate()
    if not okG then return false, whyG, nil, false, "inflight" end

    if not Game.insideHouseOf(LP, houseId) then
        local target = houseId or (Game.activeHouse() or {}).house_id
        local ok, e = Game.enterOwnHouse(target)
        if not ok then return false, "couldn't get into your house: " .. tostring(e) end
    end
    local hi = Game.interior()
    houseId = hi and hi.house_id
    if not houseId then return false, "no house loaded" end

    State.progress.phase = "reading the house"
    local existing, e = Game.read(houseId, LP)
    if not existing then return false, "read failed: " .. tostring(e) end
    local plan = Plan.build(layout, existing, Game.storage(), Game.money(), hi.textures)
    State.lastPlan = plan
    local cut = Plan.fit(plan, hi.max_furniture)
    if cut > 0 then
        info("this house holds %s pieces — the last %d of the layout won't fit and are skipped",
            tostring(hi.max_furniture), cut)
    end
    if not plan.affordable and CONFIG.trimToBudget then
        info("over budget — dropped the %d priciest piece(s)", Plan.trim(plan))
    end
    if not plan.affordable then
        return false, ("needs $%s, you have $%s (keeping $%s)"):format(
            commas(plan.spend), commas(plan.money), commas(tonumber(CONFIG.keepBucks) or 0)), plan
    end

    local layoutType = layout.buildingType and Game.houseName(layout.buildingType)
    local houseType = Game.houseName(hi.building_type)
    if layoutType and layoutType ~= houseType then
        info("layout is from a %s, this is a %s — pieces outside this shell may be refused", layoutType, houseType)
    end

    info("house #%s: %s", tostring(houseId), Plan.describe(plan))
    if plan.work == 0 then
        return true, ("already matches (%d pieces)"):format(plan.keep), plan, true
    end

    if State.beforeChange then
        local okB, whyB = State.beforeChange(houseId, existing, hi, "paste")
        if not okB then return false, whyB, plan end
    end
    Txn.armFrom(houseId, existing)
    local moneyBefore = Game.money()
    local t0 = os.clock()
    local res = Paste.apply(plan, mode)
    State.pasteMetrics = { startMoney = moneyBefore, started = t0, result = res }
    local took = os.clock() - t0
    if State.stopFlag then return false, "stopped", plan end
    Txn.commit()

    local landed = ("pasted in %.1f s — %d moved, %d placed%s"):format(took, res.moved, res.placed,
        #res.fails > 0 and (", " .. #res.fails .. " refused") or "")
    okl("%s", landed)
    if onPasted then pcall(onPasted, landed) end

    local final, vwhy = plan, nil
    if CONFIG.verifyAfterPaste then
        State.progress.phase = "checking every piece"
        task.wait(1.5)
        local v
        v, vwhy = Paste.verify(layout, houseId)
        final = v or plan
    end
    if State.stopFlag then return false, "stopped", plan end

    if CONFIG.verifyAfterPaste and vwhy then
        local unconfirmed, refused = 0, 0
        for _, f in ipairs(res.fails) do
            if f.status == "TIMEOUT" or f.status == "NO_REPLY" or f.status == "UNKNOWN" then
                unconfirmed = unconfirmed + 1
            else
                refused = refused + 1
            end
        end
        local msg = ("pasted in %.1f s — %d moved, %d placed"):format(took, res.moved, res.placed)
        if unconfirmed > 0 then
            msg = msg .. (" · %d not confirmed yet (the server is still placing them, check again before pressing Fix)"):format(unconfirmed)
        end
        if refused > 0 then msg = msg .. (" · %d refused"):format(refused) end
        if vwhy == "unread" then msg = msg .. " · couldn't re-read the house to check" end
        return false, msg, nil, false, "unverified"
    end
    State.lastPlan = final

    local spent = moneyBefore - Game.money()
    local missing = CONFIG.verifyAfterPaste and (#final.moves + #final.buys) or #res.fails
    local msg = CONFIG.verifyAfterPaste and ("%d/%d in place"):format(final.keep, #layout.items) or landed
    if missing > 0 then msg = msg .. (" · %d missing"):format(missing) end
    if #final.skipped > 0 then msg = msg .. " · skipped " .. Plan.skipReasons(final) end
    if spent > 0 then msg = msg .. (" · spent $%s"):format(commas(spent)) end
    return missing == 0, msg, final
end

local Store = {}

local function cfToT(cf) return { cf:GetComponents() } end

local function tToCF(t)
    if typeof(t) == "CFrame" then return t end
    if typeof(t) == "Vector3" then return CFrame.new(t) end
    if type(t) == "table" then
        if #t >= 12 then return CFrame.new(table.unpack(t, 1, 12)) end
        if #t == 6  then return CFrame.new(table.unpack(t, 1, 6)) end
        if #t == 3  then return CFrame.new(t[1], t[2], t[3]) end
        local x = t.x or t.X ; local y = t.y or t.Y ; local z = t.z or t.Z
        if x and y and z then return CFrame.new(x, y, z) end
    end
    if type(t) == "string" then
        local nums = {}
        for n in t:gmatch("%-?%d+%.?%d*e?%-?%d*") do nums[#nums + 1] = tonumber(n) end
        if #nums >= 12 then return CFrame.new(table.unpack(nums, 1, 12)) end
        if #nums >= 3 then return CFrame.new(nums[1], nums[2], nums[3]) end
    end
    return nil
end

local function colorsOut(c)
    if type(c) ~= "table" then return nil end
    local out, n = {}, 0
    for k, v in pairs(c) do
        if type(k) == "number" and typeof(v) == "Color3" then
            out[k] = { r4(v.R), r4(v.G), r4(v.B) }
            if k > n then n = k end
        end
    end
    if n == 0 then return nil end
    for i = 1, n do if out[i] == nil then out[i] = false end end
    return out
end

local function normalizeColors(c)
    if type(c) ~= "table" then return nil end
    local out, any = {}, false
    for k, v in pairs(c) do
        local key = tonumber(k) or k
        if typeof(v) == "Color3" then
            out[key] = v ; any = true
        elseif type(v) == "table" then
            local r = tonumber(v[1] or v.r or v.R)
            local g = tonumber(v[2] or v.g or v.G)
            local b = tonumber(v[3] or v.b or v.B)
            if r and g and b then
                if r > 1 or g > 1 or b > 1 then out[key] = Color3.fromRGB(r, g, b)
                else out[key] = Color3.new(r, g, b) end
                any = true
            end
        end
    end
    return any and out or nil
end

function Store.serialize(layout)
    local out = {
        version = 3, name = layout.name, buildingType = layout.buildingType,
        savedAt = os.time(), textures = layout.textures, items = {},
    }
    for _, it in ipairs(layout.items) do
        out.items[#out.items + 1] = {
            id = it.id, cframe = cfToT(it.cframe), colors = colorsOut(it.colors), scale = it.scale or 1,
        }
    end
    return out
end

function Store.encode(layout) return HttpService:JSONEncode(Store.serialize(layout)) end

local function fieldId(d) return d.id or d.kind or d.i or d.name or d.Name or d.item or d.furniture end
local function fieldCF(d) return d.cframe or d.CFrame or d.cf or d.position or d.pos or d.Position or d.coords end
local function fieldScale(d) return tonumber(d.scale or d.s) or 1 end
local function fieldColors(d) return d.colors or d.color or d.c end

local function looksLikeFurniture(v)
    if type(v) ~= "table" then return false end
    local d = v.data or v
    return type(d) == "table" and fieldId(d) ~= nil and fieldCF(d) ~= nil
end

local function normalizeTextures(t)
    if type(t) ~= "table" then return nil end
    local out, any = {}, false
    for k, v in pairs(t) do
        if type(v) == "table" then
            if v.room and v.type and v.id then
                out[v.room] = out[v.room] or {}
                out[v.room][v.type] = v.id
                any = true
            elseif v.floors or v.walls then
                out[k] = out[k] or {}
                out[k].floors = out[k].floors or v.floors
                out[k].walls = out[k].walls or v.walls
                any = true
            end
        end
    end
    return any and out or nil
end

local function resolveBuildingType(bt)
    if bt == nil then return nil end
    bt = tostring(bt)
    if HouseDB[bt] then return bt end
    for kind, db in pairs(HouseDB) do
        if type(db) == "table" and db.name == bt then return kind end
    end
    return nil
end

local function findFurnitureArray(root, depth)
    depth = depth or 0
    if depth > 6 or type(root) ~= "table" then return nil end
    local n, hits = 0, 0
    for _, v in pairs(root) do
        n = n + 1
        if looksLikeFurniture(v) then hits = hits + 1 end
    end
    if n > 0 and hits >= math.max(1, math.floor(n * 0.5)) then return root end
    local best, bestN = nil, 0
    for _, v in pairs(root) do
        if type(v) == "table" then
            local found = findFurnitureArray(v, depth + 1)
            if found then
                local c = 0
                for _ in pairs(found) do c = c + 1 end
                if c > bestN then best, bestN = found, c end
            end
        end
    end
    return best
end

local function tryLua(src)
    if not loadstring then return nil, "executor has no loadstring" end
    local env = {
        CFrame  = { new = CFrame.new, Angles = CFrame.Angles, fromEulerAnglesXYZ = CFrame.fromEulerAnglesXYZ,
                    fromMatrix = CFrame.fromMatrix },
        Vector3 = { new = Vector3.new },
        Vector2 = { new = Vector2.new },
        Color3  = { new = Color3.new, fromRGB = Color3.fromRGB, fromHSV = Color3.fromHSV },
        UDim2   = { new = UDim2.new },
        math = math, string = string, table = table,
        tonumber = tonumber, tostring = tostring, type = type, typeof = typeof,
        pairs = pairs, ipairs = ipairs, select = select, unpack = table.unpack,
    }
    local braced = src:match("(%b{})")
    local attempts = { src, "return " .. src, braced and ("return " .. braced) or nil }
    local lastErr
    for i = 1, 3 do
        local chunk = attempts[i]
        if chunk then
            local fn, compileErr = loadstring(chunk)
            if fn then
                if setfenv then pcall(setfenv, fn, env) end
                local ok, res = pcall(fn)
                if ok and type(res) == "table" then return res end
                lastErr = ok and ("returned " .. typeof(res)) or ("runtime: " .. tostring(res):sub(1, 70))
            else
                lastErr = tostring(compileErr):sub(1, 70)
            end
        end
    end
    return nil, "not valid Lua either — " .. tostring(lastErr)
end

function Store.decode(str)
    if type(str) ~= "string" then return nil, "no content" end
    str = str:gsub("^%s+", ""):gsub("%s+$", "")
    if str == "" then return nil, "empty" end
    if str:sub(1, 1) == "<" then
        return nil, "got a web page, not a house — bad paste id, or the paste is private/removed"
    end
    State.lastFetch = str

    local function tryJSON(s)
        local ok, res = pcall(function() return HttpService:JSONDecode(s) end)
        return (ok and type(res) == "table") and res or nil
    end

    local stripped = str
        :gsub("^%-%-%[=*%[.-%]=*%]%s*", "")
        :gsub("^([%-][%-][^\n]*\n)+", "")
        :gsub("^%s+", "")

    local root, source = tryJSON(str), "JSON"
    if not root and stripped ~= str then
        root = tryJSON(stripped)
        if root then source = "JSON (banner stripped)" end
    end
    if not root then
        local luaRes, luaErr = tryLua(str)
        if not luaRes and stripped ~= str then luaRes, luaErr = tryLua(stripped) end
        if not luaRes then
            return nil, ("not JSON and not Lua (%s) — starts: %s"):format(tostring(luaErr), (str:sub(1, 100):gsub("%s+", " ")))
        end
        root, source = luaRes, "Lua"
    end

    local list = findFurnitureArray(root)
    if type(list) ~= "table" then
        local keys = {}
        for k in pairs(root) do keys[#keys + 1] = tostring(k) end
        table.sort(keys)
        return nil, ("parsed the %s but found no furniture list — keys: %s"):format(source, table.concat(keys, ", "):sub(1, 90))
    end

    local items, skipped = {}, 0
    for _, raw in pairs(list) do
        local d = type(raw) == "table" and (raw.data or raw) or nil
        if type(d) == "table" then
            local id, cf = fieldId(d), tToCF(fieldCF(d))
            if id and cf then
                items[#items + 1] = {
                    id = tostring(id), cframe = cf,
                    colors = normalizeColors(fieldColors(d)), scale = fieldScale(d),
                }
            else
                skipped = skipped + 1
            end
        end
    end
    if #items == 0 then
        return nil, ("read %d entr(ies) from the %s, none had a usable id + cframe"):format(skipped, source)
    end

    local kind = resolveBuildingType(root.buildingType or root.building_type or root.houseType or root.house_type or root.bt)
    info("import: %s, %d piece(s)%s%s", source, #items,
        skipped > 0 and (", skipped " .. skipped) or "", kind and (", " .. Game.houseName(kind)) or "")

    return {
        version = 3,
        name = tostring(root.name or root.Name or root.saved_by or "imported"),
        importSkipped = skipped,
        buildingType = kind,
        textures = normalizeTextures(root.textures or root.t),
        items = items,
    }
end

function Store.ensure()
    if not hasFS then return false end
    pcall(function()
        if not fs.isdir(CONFIG.folder) then fs.mkdir(CONFIG.folder) end
        if not fs.isdir(CONFIG.housesFolder) then fs.mkdir(CONFIG.housesFolder) end
    end)
    return true
end

function Store.path(n)
    return CONFIG.housesFolder .. "/" .. (tostring(n):gsub("[^%w%-_ ]", "_")) .. ".json"
end

local LIBRARIES = {
    { tag = nil,                    path = CONFIG.housesFolder },
    { tag = "Imported 1",           path = "Ragesploit/House Cloner/Saved Houses" },
    { tag = "Imported 2", path = "Ragesploit/House Cloner/Pastebins" },
    { tag = "Imported 3",              path = "ZekeHub/HouseSaves" },
    { tag = "Imported 4",             path = "NyxHouse/houses" },
}

function Store.list()
    if not hasFS or not fs.list then return {} end
    Store.ensure()
    local out, seen = {}, {}
    for _, lib in ipairs(LIBRARIES) do
        local okDir, isDir = pcall(fs.isdir, lib.path)
        if okDir and isDir then
            local ok, files = pcall(fs.list, lib.path)
            local mine = {}
            for _, f in ipairs(ok and files or {}) do
                local n = tostring(f):match("([^/\\]+)%.[jJ][sS][oO][nN]$")
                if n then
                    local label = lib.tag and (n .. "  [" .. lib.tag .. "]") or n
                    if not seen[label] then
                        seen[label] = true
                        mine[#mine + 1] = {
                            label = label, name = n, own = lib.tag == nil,
                            path = (tostring(f):gsub("\\", "/")),
                        }
                    end
                end
            end
            table.sort(mine, function(a, b) return a.name:lower() < b.name:lower() end)
            for _, e in ipairs(mine) do out[#out + 1] = e end
        end
    end
    return out
end

function Store.freeName(name)
    name = (tostring(name or "house"):gsub("[^%w%-_ ]", "_"))
    if not hasFS then return name end
    local candidate, n = name, 1
    while true do
        local ok, exists = pcall(fs.isfile, Store.path(candidate))
        if not (ok and exists) then return candidate end
        n = n + 1
        candidate = name .. " " .. n
    end
end

function Store.save(name, layout)
    if not hasFS then return false, "no file API" end
    Store.ensure()
    local copy = {}
    for k, v in pairs(layout) do copy[k] = v end
    copy.name = name
    local ok, e = pcall(function() fs.write(Store.path(name), Store.encode(copy)) end)
    return ok, ok and nil or tostring(e)
end

function Store.load(entry)
    if not hasFS then return nil, "no file API" end
    local path, name
    if type(entry) == "table" then
        path, name = entry.path, entry.name
    else
        name = tostring(entry)
        path = CONFIG.housesFolder .. "/" .. name .. ".json"
        local okE, exists = pcall(fs.isfile, path)
        if not (okE and exists) then path = Store.path(name) end
    end
    local ok, body = pcall(function()
        if not fs.isfile(path) then return nil end
        return fs.read(path)
    end)
    if not ok then return nil, "couldn't read " .. tostring(path) .. ": " .. tostring(body) end
    if not body then return nil, "no file at " .. tostring(path) end
    local l, e = Store.decode(body)
    if l then l.name = name end
    return l, e
end

function Store.delete(entry)
    if not fs.del then return false, "no delfile" end
    if type(entry) == "table" then
        if not entry.own then return false, "only House Cloner's own saves can be deleted here" end
        return pcall(fs.del, entry.path)
    end
    return pcall(fs.del, Store.path(entry))
end

function Store.fromPastebin(raw)
    raw = tostring(raw):gsub("^%s+", ""):gsub("%s+$", "")
    if raw:match("^[%w]+$") and #raw >= 5 and #raw <= 16 then
        raw = "https://pastebin.com/raw/" .. raw
    end
    if not raw:match("^https?://") then return Store.decode(raw) end
    local url = raw
    local id = url:match("pastebin%.com/raw/([%w]+)") or url:match("pastebin%.com/([%w]+)")
    if id then url = "https://pastebin.com/raw/" .. id end
    url = url:gsub("github%.com/(.-)/blob/", "raw.githubusercontent.com/%1/")
    info("fetching %s", url)
    local ok, res = pcall(function() return game:HttpGet(url, true) end)
    if not ok then return nil, "fetch failed: " .. tostring(res):sub(1, 80) end
    return Store.decode(res)
end

function Store.toPastebin(apiKey, pasteName, layout)
    if not httpRequest then return nil, "executor has no http request function" end
    if not apiKey or apiKey == "" then return nil, "pastebin API dev key required" end
    local payload = table.concat({
        "api_dev_key=" .. HttpService:UrlEncode(apiKey),
        "api_option=paste",
        "api_paste_code=" .. HttpService:UrlEncode(Store.encode(layout)),
        "api_paste_name=" .. HttpService:UrlEncode(pasteName ~= "" and pasteName or "House Cloner"),
        "api_paste_format=json",
        "api_paste_private=1",
        "api_paste_expire_date=1M",
    }, "&")
    local ok, res = pcall(function()
        return httpRequest({
            Url = "https://pastebin.com/api/api_post.php", Method = "POST",
            Headers = { ["Content-Type"] = "application/x-www-form-urlencoded" },
            Body = payload,
        })
    end)
    if not ok then return nil, "request failed" end
    local body = type(res) == "table" and (res.Body or res.body) or tostring(res)
    if type(body) == "string" and body:match("^https?://") then return body end
    return nil, tostring(body):sub(1, 120)
end

function Store.loadCodes()
    if not hasFS then return {} end
    local ok, t = pcall(function()
        if not fs.isfile(CONFIG.codesFile) then return {} end
        return HttpService:JSONDecode(fs.read(CONFIG.codesFile))
    end)
    return (ok and type(t) == "table") and t or {}
end

function Store.saveCode(name, codeOrUrl)
    if not hasFS then return false, "no file API" end
    Store.ensure()
    local code = tostring(codeOrUrl):gsub("%s+", "")
    code = code:match("pastebin%.com/raw/([%w]+)") or code:match("pastebin%.com/([%w]+)") or code
    local t = Store.loadCodes()
    t[name] = code
    pcall(function() fs.write(CONFIG.codesFile, HttpService:JSONEncode(t)) end)
    return true, code
end

function Store.deleteCode(name)
    if not hasFS then return false end
    local t = Store.loadCodes()
    t[name] = nil
    pcall(function() fs.write(CONFIG.codesFile, HttpService:JSONEncode(t)) end)
    return true
end

function Store.codeLabels()
    local out = {}
    for name, code in pairs(Store.loadCodes()) do out[#out + 1] = ("%s  ·  %s"):format(name, tostring(code)) end
    table.sort(out)
    return out
end

local Layout = {}

function Layout.new(name, buildingType, items, textures)
    return { version = 3, name = name, buildingType = buildingType, textures = textures, items = items or {} }
end

function Layout.fromRead(name, buildingType, items, textures)
    local out = {}
    for _, it in ipairs(items) do
        out[#out + 1] = {
            id = it.id, cframe = it.cframe, scale = it.scale or 1,
            colors = type(it.colors) == "table" and table.clone(it.colors) or nil,
        }
    end
    local tex
    if type(textures) == "table" then
        tex = {}
        for room, t in pairs(textures) do
            if type(t) == "table" then tex[room] = { floors = t.floors, walls = t.walls } end
        end
    end
    return Layout.new(name, buildingType, out, tex)
end

function Layout.value(layout)
    local total, blocked = 0, 0
    for _, it in ipairs(layout.items) do
        local class, cost = Rules.classify(it.id)
        if class == "buy" then total = total + (cost or 0) else blocked = blocked + 1 end
    end
    return total, blocked
end

function Layout.contents(layout)
    local by, out = {}, {}
    for _, it in ipairs(layout.items) do
        local e = by[it.id]
        if not e then
            local class, cost = Rules.classify(it.id)
            e = { id = it.id, name = Rules.name(it.id), count = 0, unit = cost or 0, class = class }
            by[it.id] = e
            out[#out + 1] = e
        end
        e.count = e.count + 1
    end
    for _, e in ipairs(out) do e.total = e.unit * e.count end
    table.sort(out, function(a, b)
        if a.total ~= b.total then return a.total > b.total end
        return a.name < b.name
    end)
    return out
end

function Layout.without(layout, dropIds)
    local items = {}
    for _, it in ipairs(layout.items) do
        if not dropIds[it.id] then items[#items + 1] = it end
    end
    return Layout.new(layout.name, layout.buildingType, items, layout.textures), #layout.items - #items
end

function Layout.obtainable(layout, storage)
    local store, items = {}, {}
    for k, n in pairs(storage or {}) do store[k] = n end
    for _, it in ipairs(layout.items) do
        local class = Rules.classify(it.id)
        local kind = Rules.buyKind(it.id)
        local ok = class == "buy" or (class == "event" and CONFIG.spendEventCurrency)
        if not ok and class ~= "unknown" and class ~= "unusable" and (store[kind] or 0) > 0 then
            store[kind] = store[kind] - 1
            ok = true
        end
        if ok then items[#items + 1] = it end
    end
    return Layout.new(layout.name, layout.buildingType, items, layout.textures), #layout.items - #items
end

do
    local function finite(v)
        return type(v) == "number" and v == v and math.abs(v) < math.huge
    end
    function State.validateLayout(layout)
        local v = { invalid = 0, unavailable = 0, count = 0, skipped = 0, details = {} }
        if type(layout) ~= "table" or type(layout.items) ~= "table" then
            v.invalid = 1; v.details[1] = "No valid layout loaded."; return v
        end
        v.skipped = tonumber(layout.importSkipped) or 0
        for i, it in ipairs(layout.items) do
            v.count = v.count + 1
            local valid = type(it) == "table" and type(it.id) == "string" and it.id ~= ""
            if valid then
                valid = typeof(it.cframe) == "CFrame" and finite(it.scale or 1) and (it.scale or 1) > 0
                if valid then
                    for _, n in ipairs({it.cframe:GetComponents()}) do if not finite(n) then valid = false; break end end
                end
                if it.colors ~= nil then
                    if type(it.colors) ~= "table" then valid = false else
                        for _, c in pairs(it.colors) do
                            if typeof(c) ~= "Color3" or not finite(c.R) or not finite(c.G) or not finite(c.B) then valid = false; break end
                        end
                    end
                end
            end
            if not valid then
                v.invalid = v.invalid + 1
                if #v.details < 8 then v.details[#v.details + 1] = "Malformed piece #" .. i end
            else
                local class = Rules.classify(it.id)
                if class ~= "buy" then v.unavailable = v.unavailable + 1 end
            end
        end
        return v
    end
    function State.beforeChange(id, items, hi, reason)
        if not CONFIG.autoBackup then return true end
        if not hasFS then
            State.backupStatus = "No file API — local backup unavailable."
            info("backup unavailable: no file API")
            return true
        end
        if #items == 0 then
            State.backupStatus = "Empty house — no restorable furniture backup needed."
            return true
        end
        local h = Game.house(id)
        if not h then return false, "Backup refused: selected house is not yours." end
        local name = Store.freeName(("Backup_%s_%s_%s"):format(tostring(id), tostring(os.time()), reason))
        local tex = hi and hi.player == LP and hi.house_id == id and hi.textures or nil
        local l = Layout.fromRead(name, h.building_type, items, tex)
        local ok, why = Store.save(name, l)
        if not ok then
            State.backupStatus = "Backup failed: " .. tostring(why)
            return false, State.backupStatus .. " — no changes made."
        end
        CONFIG.lastBackup, CONFIG.lastBackupHouse = name, tostring(id)
        saveSettings()
        State.backupStatus = ("%s · %d pieces · house #%s"):format(name, #items, tostring(id))
        info("saved automatic backup %s", name)
        return true
    end
    local originalRun = Paste.run
    function Paste.run(layout, houseId, mode, onPasted)
        State.pasteMetrics = nil
        local started = os.clock()
        local ok, msg, final, untouched, status = originalRun(layout, houseId, mode, onPasted)
        local total = layout and layout.items and #layout.items or 0
        local metrics = State.pasteMetrics
        local lines = { (ok and "Completed" or "Not completed / needs review") .. " · " .. tostring(msg) }
        if untouched or (metrics and CONFIG.verifyAfterPaste and status ~= "unverified" and final and State.lastPlan == final and msg:find("in place",1,true)) then
            local matched = final and final.keep or 0
            lines[#lines+1] = ("Verified in place: %d / %d · %.1f%%"):format(matched,total,total > 0 and matched/total*100 or 0)
            if final then
                lines[#lines+1] = ("Still to move or buy: %d · skipped: %d"):format(#final.moves+#final.buys,#final.skipped)
            end
        elseif metrics then
            lines[#lines+1] = ("First pass: %d reported placed · %d move requests · %d unconfirmed/refused"):format(metrics.result.placed,metrics.result.moved,#metrics.result.fails)
            lines[#lines+1] = "Final placement not verified."
        end
        if metrics then lines[#lines+1] = "Net Bucks change: " .. commas(Game.money()-metrics.startMoney) end
        lines[#lines+1] = ("Elapsed: %.1f s"):format(os.clock()-started)
        State.lastPasteReport = table.concat(lines,"\n")
        return ok,msg,final,untouched,status
    end
end

local Preview = { model = nil, building = false, pending = 0 }
local PREVIEW_TINT = Color3.fromRGB(96, 206, 255)

local function interiorModel()
    local hi = workspace:FindFirstChild("HouseInteriors")
    local bp = hi and hi:FindFirstChild("blueprint")
    return bp and bp:GetChildren()[1]
end

function Preview.clear()
    Preview.pending = 0
    ui(function()
        if Preview.model then Preview.model:Destroy() end
        Preview.model = nil
        local stray = workspace:FindFirstChild("HouseClonerPreview")
        if stray then stray:Destroy() end
    end)
end

function Preview.build(layout)
    if Preview.building then return false, "a preview is still building" end
    local house = interiorModel()
    local sp = house and house:FindFirstChild("SpecialParts")
    local originPart = sp and sp:FindFirstChild("FurnitureOrigin")
    if not originPart then return false, "go inside a house first — no interior is loaded" end
    local origin = originPart.CFrame

    Preview.building = true
    Preview.clear()
    local DL = DownloadClient()
    local templates, jobs = {}, {}
    local cap = math.min(#layout.items, math.max(1, CONFIG.previewCap))
    for i = 1, cap do
        local it = layout.items[i]
        local db = FurnitureDB[Rules.buyKind(it.id)]
        local mn = type(db) == "table" and db.model_name or nil
        if mn and DL and templates[mn] == nil then
            local ok, tpl = pcall(DL.download, "Furniture", mn)
            templates[mn] = (ok and typeof(tpl) == "Instance") and tpl or false
        end
        jobs[#jobs + 1] = { tpl = mn and templates[mn] or nil, cf = origin * it.cframe, scale = it.scale or 1 }
    end

    ui(function()
        local holder = Instance.new("Model")
        holder.Name = "HouseClonerPreview"
        local hl = Instance.new("Highlight")
        hl.FillColor = PREVIEW_TINT
        hl.OutlineColor = PREVIEW_TINT
        hl.FillTransparency = 0.7
        hl.OutlineTransparency = 0.2
        hl.DepthMode = Enum.HighlightDepthMode.Occluded
        hl.Parent = holder
        holder.Parent = workspace
        Preview.model = holder
    end)

    Preview.pending = #jobs
    for _, j in ipairs(jobs) do
        uiLater(function()
            if not Preview.model then return end
            Preview.pending = Preview.pending - 1
            local m = j.tpl and j.tpl:Clone()
            if m then
                local pb = m:FindFirstChild("PlacementBlock")
                if pb then m.PrimaryPart = pb end
                m:PivotTo(j.cf)
                if j.scale ~= 1 then pcall(function() m:ScaleTo(j.scale) end) end
                for _, d in ipairs(m:GetDescendants()) do
                    if d:IsA("BasePart") then
                        d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.CastShadow = true, false, false, false, false
                        d.Transparency = (d == pb) and 1 or math.max(d.Transparency, 0.35)
                    elseif d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Sound")
                        or d:IsA("ProximityPrompt") or d:IsA("ClickDetector") then
                        d:Destroy()
                    end
                end
            else
                m = Instance.new("Part")
                m.Anchored, m.CanCollide, m.CanTouch, m.CanQuery = true, false, false, false
                m.Size = Vector3.new(2, 2, 2) * j.scale
                m.CFrame = j.cf
                m.Color = PREVIEW_TINT
                m.Material = Enum.Material.ForceField
            end
            m.Parent = Preview.model
        end)
    end

    task.spawn(function()
        local t0 = os.clock()
        while Preview.pending > 0 and os.clock() - t0 < 60 do task.wait(0.5) end
        if DL then
            for mn, tpl in pairs(templates) do
                if tpl then pcall(DL.release, "Furniture", mn) end
            end
        end
        Preview.building = false
    end)

    local missing = 0
    for _, j in ipairs(jobs) do if not j.tpl then missing = missing + 1 end end
    return true, ("%d piece(s)%s%s"):format(#jobs,
        #layout.items > cap and (" — capped at " .. cap) or "",
        missing > 0 and (" · " .. missing .. " as boxes (no model)") or "")
end

local Renamer = { queue = {}, lastAt = -math.huge, running = false, wanted = {} }

function Renamer.push(houseId, name)
    Renamer.wanted[houseId] = name
    table.insert(Renamer.queue, houseId)
    Renamer.kick()
end

function Renamer.kick()
    if Renamer.running then return end
    Renamer.running = true
    task.spawn(function()
        while #Renamer.queue > 0 do
            local id = table.remove(Renamer.queue, 1)
            local name = Renamer.wanted[id]
            local wait = CONFIG.renameGap - (os.clock() - Renamer.lastAt)
            if wait > 0 then task.wait(wait) end
            if name then
                Game.rename(id, name)
                Renamer.lastAt = os.clock()
                info("renamed house #%s -> %s", tostring(id), name)
            end
        end
        Renamer.running = false
    end)
end

function Renamer.wrong()
    local bad = {}
    for _, h in ipairs(Game.houses()) do
        local want = Renamer.wanted[h.house_id]
        if want and h.name ~= want then bad[#bad + 1] = h.house_id end
    end
    return bad
end

function Renamer.verify(rounds)
    for r = 1, rounds or 3 do
        while Renamer.running or #Renamer.queue > 0 do task.wait(1) end
        task.wait(25)
        local bad = Renamer.wrong()
        if #bad == 0 then
            okl("all house names check out")
            return true
        end
        info("names round %d: %d masked or wrong — renaming again", r, #bad)
        for _, id in ipairs(bad) do table.insert(Renamer.queue, id) end
        Renamer.kick()
    end
    while Renamer.running or #Renamer.queue > 0 do task.wait(1) end
    local left = #Renamer.wrong()
    if left > 0 then errl("%d house name(s) still masked — the filter may be rejecting a word", left) end
    return left == 0
end

local function webhook(text)
    if not (CONFIG.webhookOn and httpRequest and tostring(CONFIG.webhookUrl):match("^https://")) then return end
    task.spawn(function()
        pcall(httpRequest, {
            Url = CONFIG.webhookUrl, Method = "POST",
            Headers = { ["Content-Type"] = "application/json" },
            Body = HttpService:JSONEncode({
                username = "House Cloner",
                content = ("**%s** · %s"):format(LP.Name, text):sub(1, 1900),
            }),
        })
    end)
end

local function setAntiAfk(on)
    if typeof(getconns) ~= "function" then
        if on then info("anti-AFK needs getconnections — this executor has none") end
        return false
    end
    local n = 0
    for _, c in ipairs(getconns(LP.Idled)) do
        if pcall(function() if on then c:Disable() else c:Enable() end end) then n = n + 1 end
    end
    return n > 0
end

local Batch = {}

function Batch.load()
    local l
    if hasFS then
        local ok, t = pcall(function()
            if not fs.isfile(CONFIG.ledgerFile) then return nil end
            return HttpService:JSONDecode(fs.read(CONFIG.ledgerFile))
        end)
        if ok and type(t) == "table" then l = t end
    end
    l = l or {}
    l.done = type(l.done) == "table" and l.done or {}
    l.created = type(l.created) == "table" and l.created or {}
    return l
end

function Batch.save(l)
    if not hasFS then return end
    Store.ensure()
    pcall(function() fs.write(CONFIG.ledgerFile, HttpService:JSONEncode(l)) end)
end

function Batch.reset()
    Batch.save({ done = {}, created = {} })
end

function Batch.name(layout, n, kind)
    local tpl = (CONFIG.renameTemplate ~= "" and CONFIG.renameTemplate) or "{layout} #{n}"
    local lname = tostring(layout.name or "House")
    local s = tpl:gsub("{layout}", function() return lname end)
    s = s:gsub("{n}", function() return tostring(n) end)
    s = s:gsub("{type}", function() return Game.houseName(kind) end)
    return s:sub(1, 30)
end

function Batch.estimate(layout, kind, count)
    local price = (type(HouseDB[kind]) == "table" and HouseDB[kind].cost) or 0
    local p = Plan.build(layout, nil, {}, 0, nil)
    Plan.fit(p, CONFIG.houseCap)
    local owned = 0
    if CONFIG.batchUseOwned then
        for _, h in ipairs(Game.houses()) do if h.building_type == kind then owned = owned + 1 end end
    end
    owned = math.min(owned, count)
    local per = p.cost + p.texCost
    return {
        price = price, per = per, owned = owned, toBuy = count - owned,
        total = (count - owned) * price + count * per, skipped = #p.skipped,
    }
end

function Batch.inspect(layout, houseId)
    local items, e = Game.read(houseId, LP)
    if not items then return { state = "error", why = tostring(e) } end
    local p = Plan.build(layout, items, Game.storage(), Game.money(), nil)
    Plan.fit(p, Game.houseCap(houseId))
    local missing = #p.moves + #p.buys
    local wanted = p.keep + missing
    local state
    if missing == 0 then
        state = (p.keep > 0) and "done" or "skipped"
    elseif p.keep / wanted >= 0.5 then
        state = "partial"
    else
        state = "empty"
    end
    return {
        state = state, keep = p.keep, missing = missing, wanted = wanted, extra = #p.leftovers,
        unobtainable = #p.skipped, texUnknown = #p.texChanges > 0,
    }
end

local BOARD_ICON = {
    done = "🟢", partial = "🟡", empty = "⚪", pending = "⚪", working = "🔵",
    failed = "🔴", error = "🔴", skipped = "⚫",
}

function Batch.board(n, houseId, state, detail)
    local rows = State.boardRows
    local row
    for _, r in ipairs(rows) do
        if r.id == houseId then row = r break end
    end
    if not row then
        row = { n = n, id = houseId }
        rows[#rows + 1] = row
        table.sort(rows, function(a, b) return (a.n or 0) < (b.n or 0) end)
    end
    row.n, row.state, row.detail = n or row.n, state, detail
    State.boardDirty = true
end

function Batch.boardText()
    if #State.boardRows == 0 then return "Press Check or Start to fill this in" end
    local t, counts = {}, {}
    for _, r in ipairs(State.boardRows) do
        counts[r.state] = (counts[r.state] or 0) + 1
        t[#t + 1] = ("%s  %s  #%s  %s"):format(BOARD_ICON[r.state] or "⚪",
            r.n and ("%2d."):format(r.n) or "  ", tostring(r.id), tostring(r.detail or r.state))
    end
    local hdr = ("🟢 %d pasted   🟡 %d partial   ⚪ %d not yet   🔴 %d failed"):format(
        counts.done or 0, counts.partial or 0, (counts.empty or 0) + (counts.pending or 0),
        (counts.failed or 0) + (counts.error or 0))
    if (counts.skipped or 0) > 0 then hdr = hdr .. ("   ⚫ %d nothing to place"):format(counts.skipped) end
    table.insert(t, 1, hdr)
    return table.concat(t, "\n")
end

function Batch.boardAbort(why)
    for _, r in ipairs(State.boardRows) do
        if r.state == "working" then r.state, r.detail = "failed", why or "stopped by an error" end
    end
    State.boardDirty = true
end

local function inspectText(r)
    if r.state == "error" then return "couldn't read it: " .. tostring(r.why) end
    if r.state == "skipped" then
        return ("nothing to place — %d piece(s) can't be had"):format(r.unobtainable or 0)
    end
    local s = ("%d/%d pieces"):format(r.keep, r.wanted)
    if r.state == "done" then s = s .. " — pasted" end
    if r.extra > 0 then s = s .. (" · %d extra"):format(r.extra) end
    if r.state == "done" and r.texUnknown then s = s .. " · walls/floors checked on Start" end
    return s
end

local function batchTargets(ledger, kind, count, includeOwned)
    local targets, seen = {}, {}
    local function add(id)
        if id and not seen[id] and #targets < count then seen[id] = true ; targets[#targets + 1] = id end
    end
    for _, id in ipairs(ledger.created) do
        local hid = tonumber(id) or id
        if Game.house(hid) then add(hid) end
    end
    if includeOwned then
        for _, h in ipairs(Game.houses()) do if h.building_type == kind then add(h.house_id) end end
    end
    return targets
end

local function paint(houseId)
    local c = HOUSE_COLORS[CONFIG.houseColor]
    if not c then return "skip" end
    local function same(cur)
        return typeof(cur) == "Color3" and math.abs(cur.R - c.R) + math.abs(cur.G - c.G) + math.abs(cur.B - c.B) < 0.01
    end
    local h = Game.house(houseId)
    if h and same(h.color) then return "skip" end
    local ok, e = Game.colorHouse(houseId, c)
    if not ok then
        errl("paint #%s: %s", tostring(houseId), tostring(e))
        return "failed", tostring(e)
    end
    local t0 = os.clock()
    while os.clock() - t0 < 3 do
        task.wait(0.25)
        if same((Game.house(houseId) or {}).color) then return "painted" end
    end
    return "sent"
end

function Batch.check()
    local layout = State.layout
    if not layout or #layout.items == 0 then return false, "load a layout first" end
    local kind = CONFIG.batchKind
    local count = math.clamp(math.floor(CONFIG.batchCount), 1, 50)
    local ledger = Batch.load()
    if ledger.layout ~= layout.name or ledger.kind ~= kind then ledger = { done = {}, created = {} } end

    local targets = batchTargets(ledger, kind, count, CONFIG.batchUseOwned)
    local inBatch, others = {}, {}
    for _, id in ipairs(targets) do inBatch[id] = true end
    for _, h in ipairs(Game.houses()) do
        if h.building_type == kind and not inBatch[h.house_id] then others[#others + 1] = h.house_id end
    end

    State.boardRows = {}
    State.boardDirty = true
    State.progress = { done = 0, total = #targets + #others, phase = "checking houses" }
    if #targets + #others == 0 then
        return true, ("you own no %s yet — Start will buy %d"):format(Game.houseName(kind), count)
    end

    local home = Game.homeOwner()
    local pasted = 0
    local function look(n, id, outside, wouldJoin)
        Batch.board(n, id, "working", "checking…")
        local okI, r = pcall(Batch.inspect, layout, id)
        if not okI then r = { state = "error", why = tostring(r) } end
        local text = inspectText(r)
        if outside then
            text = text .. (wouldJoin and "  (not in the batch — turn on \"Also fill houses I already own\")"
                or "  (past the batch size)")
        end
        Batch.board(n, id, r.state, text)
        State.progress.done = State.progress.done + 1
        return r
    end
    for i, id in ipairs(targets) do
        if State.stopFlag then break end
        if look(i, id, false).state == "done" then pasted = pasted + 1 end
    end
    local free = count - #targets
    for j, id in ipairs(others) do
        if State.stopFlag then break end
        look(#targets + j, id, true, j <= free)
    end
    if home ~= LP then Game.subscribe(home) end

    local msg = ("%d of %d batch house(s) already have '%s'"):format(pasted, #targets, tostring(layout.name))
    if #targets < count then msg = msg .. (" · Start will buy %d more"):format(count - #targets) end
    if #others > 0 then msg = msg .. (" · %d other %s listed below"):format(#others, Game.houseName(kind)) end
    bline("check: %s", msg)
    return true, msg
end

function Batch.run()
    local layout = State.layout
    if not layout or #layout.items == 0 then return false, "load a layout first" end
    local kind = CONFIG.batchKind
    if type(HouseDB[kind]) ~= "table" or type(HouseDB[kind].cost) ~= "number" then
        return false, "pick a house type on the Auto page"
    end
    local count = math.clamp(math.floor(CONFIG.batchCount), 1, 50)
    local keep = tonumber(CONFIG.keepBucks) or 0

    local ledger = Batch.load()
    if ledger.layout ~= layout.name or ledger.kind ~= kind then
        ledger = { layout = layout.name, kind = kind, done = {}, created = {} }
    end
    Batch.save(ledger)

    local targets = batchTargets(ledger, kind, count, CONFIG.batchUseOwned)
    State.boardRows = {}
    State.boardDirty = true
    for i, id in ipairs(targets) do Batch.board(i, id, "pending", "waiting") end

    local est = Batch.estimate(layout, kind, count)
    bline("start: %d × %s · layout '%s' (%d pieces) · worst case $%s, you have $%s",
        count, Game.houseName(kind), tostring(layout.name), #layout.items, commas(est.total), commas(Game.money()))
    webhook(("batch started — %d × %s, layout '%s'"):format(count, Game.houseName(kind), tostring(layout.name)))
    State.progress = { done = 0, total = count, phase = "batch" }

    local home, leftHome = Game.homeOwner(), false
    local filled, pastedNow, failures, lastId = 0, 0, 0, nil
    for i = 1, count do
        if State.stopFlag then bline("stopped by you") break end
        local id = targets[i]
        local fresh = false

        if not id then
            local need = est.price + est.per + keep
            if Game.money() < need then
                bline("stopping: house %d needs up to $%s, you have $%s", i, commas(need), commas(Game.money()))
                break
            end
            bline("house %d/%d: buying a %s ($%s)", i, count, Game.houseName(kind), commas(est.price))
            local newId, e = Game.buyHouse(kind, HOUSE_COLORS[CONFIG.houseColor])
            if not newId then
                bline("house purchase failed: %s", tostring(e))
                break
            end
            table.insert(ledger.created, newId)
            Batch.save(ledger)
            targets[i], id, fresh = newId, newId, true
            Batch.board(i, id, "pending", "just bought")
        end

        local skip = false
        if not fresh and CONFIG.batchSkipDone then
            Batch.board(i, id, "working", "checking…")
            local okI, r = pcall(Batch.inspect, layout, id)
            if not okI then r = { state = "error", why = tostring(r) } end
            Batch.board(i, id, r.state, inspectText(r))
            local trusted = (not r.texUnknown) or ledger.done[tostring(id)]
            if r.state == "done" and trusted then
                skip = true
                filled = filled + 1
                bline("house %d/%d (#%s): already pasted (%d/%d) — skipped", i, count, tostring(id), r.keep, r.wanted)
            elseif r.state == "skipped" then
                skip = true
                bline("house %d/%d (#%s): nothing in the layout can be had — skipped", i, count, tostring(id))
            elseif r.state == "done" then
                bline("house %d/%d (#%s): furniture is in place — going in once to check walls/floors", i, count, tostring(id))
            elseif r.state ~= "error" then
                bline("house %d/%d (#%s): %d/%d pieces there — finishing it", i, count, tostring(id), r.keep, r.wanted)
            end
        end
        if State.stopFlag then bline("stopped by you") break end

        if not skip then
            Batch.board(i, id, "working", "going in…")
            bline("house %d/%d (#%s): going in", i, count, tostring(id))
            if not leftHome and home ~= LP then Game.subscribe(home) end
            local inOk, inErr, moved = Game.enterOwnHouse(id)
            if inOk or moved then leftHome = true end
            if not inOk then
                failures = failures + 1
                Batch.board(i, id, "failed", "couldn't get in: " .. tostring(inErr))
                bline("couldn't get into #%s: %s", tostring(id), tostring(inErr))
                if failures >= 3 then bline("3 houses in a row failed — stopping") break end
            else
                failures = 0
                Batch.board(i, id, "working", "pasting…")
                local good, msg, final, untouched, status = Paste.run(layout, id)
                State.progress = { done = i - 1, total = count, phase = ("batch %d/%d"):format(i, count) }
                bline("house %d/%d: %s", i, count, tostring(msg))
                if status == "inflight" then
                    Batch.board(i, id, "partial", tostring(msg))
                    bline("stopping: the last purchase is still landing on the server — press Start again in a minute")
                    break
                end
                if good then
                    if CONFIG.applyTextures and final and #(final.texChanges or {}) == 0 then
                        ledger.done[tostring(id)] = true
                        Batch.save(ledger)
                    end
                    filled = filled + 1
                    if not untouched then
                        pastedNow = pastedNow + 1
                        lastId = id
                    end
                    Batch.board(i, id, "done", untouched and ("already matched — " .. tostring(msg)) or tostring(msg))
                elseif status == "unverified" then
                    Batch.board(i, id, "partial", tostring(msg))
                else
                    local partial = final and final.keep and final.keep > 0
                    Batch.board(i, id, partial and "partial" or "failed", tostring(msg))
                end
                webhook(("house %d/%d (#%s): %s"):format(i, count, tostring(id), tostring(msg)))
            end
        end

        if not State.stopFlag then
            local st, why = paint(id)
            if st == "painted" then
                bline("house %d/%d (#%s): painted %s", i, count, tostring(id), tostring(CONFIG.houseColor))
            elseif st == "sent" then
                bline("house %d/%d (#%s): paint sent, colour not confirmed yet", i, count, tostring(id))
            elseif st == "failed" then
                bline("house %d/%d (#%s): paint failed — %s", i, count, tostring(id), tostring(why))
            end
        end
        if CONFIG.renameOn and not State.stopFlag then
            local name = Batch.name(layout, i, kind)
            local h = Game.house(id)
            if not h or h.name ~= name then Renamer.push(id, name) end
        end
        State.progress.done = i
    end

    if CONFIG.listLastHouse and lastId and not State.stopFlag then
        Game.setActive(lastId)
        local ok, msg = Game.listForTrade(true)
        bline("last house #%s: %s", tostring(lastId), tostring(msg))
    end
    if home ~= LP then Game.subscribe(leftHome and LP or home) end
    if CONFIG.renameOn then
        task.spawn(function() Renamer.verify(3) end)
        bline("names are being set %d s apart and re-checked after", CONFIG.renameGap)
    end
    bline("finished: %d/%d house(s) have the layout (%d pasted this run)", filled, count, pastedNow)
    webhook(("batch finished — %d/%d house(s) filled, $%s left"):format(filled, count, commas(Game.money())))
    return filled > 0, ("%d/%d house(s) have the layout · %d pasted this run"):format(filled, count, pastedNow)
end

function Batch.buyOnly()
    local kind, count = CONFIG.batchKind, math.clamp(math.floor(CONFIG.batchCount), 1, 50)
    local price = (type(HouseDB[kind]) == "table" and HouseDB[kind].cost) or 0
    local bought = 0
    State.progress = { done = 0, total = count, phase = "buying houses" }
    for i = 1, count do
        if State.stopFlag then break end
        if Game.money() - price < (tonumber(CONFIG.keepBucks) or 0) then
            bline("out of Bucks after %d house(s)", bought)
            break
        end
        local id, e = Game.buyHouse(kind, HOUSE_COLORS[CONFIG.houseColor])
        if not id then bline("purchase %d failed: %s", i, tostring(e)) break end
        bought = bought + 1
        bline("bought %s #%s (%d/%d)", Game.houseName(kind), tostring(id), i, count)
        State.progress.done = i
        task.wait(1.2)
    end
    return bought > 0, ("bought %d house(s)"):format(bought)
end

function Batch.paintAll()
    if not HOUSE_COLORS[CONFIG.houseColor] then return false, "pick a house colour first (not Default)" end
    local painted, unconfirmed, failed = 0, 0, 0
    local money0 = Game.money()
    for _, h in ipairs(Game.houses()) do
        if State.stopFlag then break end
        if h.building_type == CONFIG.batchKind then
            local st = paint(h.house_id)
            if st == "painted" then painted = painted + 1
            elseif st == "sent" then unconfirmed = unconfirmed + 1
            elseif st == "failed" then failed = failed + 1 end
            if st ~= "skip" then
                if Game.money() < money0 then
                    return false, "Bucks went down while painting — stopped to be safe"
                end
                if painted == 0 and unconfirmed + failed >= 2 then
                    return false, "the game isn't taking the paint — stopped after 2 houses"
                end
                task.wait(1)
            end
        end
    end
    local msg = ("painted %d %s %s"):format(painted, Game.houseName(CONFIG.batchKind), tostring(CONFIG.houseColor))
    if unconfirmed > 0 then msg = msg .. (" · %d not confirmed yet"):format(unconfirmed) end
    if failed > 0 then msg = msg .. (" · %d failed"):format(failed) end
    return failed == 0, msg
end

local Scanner = { types = {} }

function Scanner.run(all)
    local exts = Game.exteriors()
    local wantAll = all or next(Scanner.types) == nil or Scanner.types.All
    local rows = {}
    for i, e in ipairs(exts) do
        if State.stopFlag then break end
        State.scanStatus = ("discovering %d/%d · %s"):format(i,#exts,tostring(e.player_name))
        State.progress = {done=i,total=#exts,phase="discovering houses"}
        if wantAll or Scanner.types[e.building_type] then
            local ok, locked = pcall(ClientData.get_server,e.player,"door_locked")
            local lock = ok and type(locked)=="boolean" and (locked and "Locked" or "Unlocked") or "Unknown"
            local value, layout
            if e.player == LP then
                local items = Game.read(e.house_id, LP)
                if items then
                    local hi = Game.interior()
                    layout = Layout.fromRead("My "..Game.houseName(e.building_type).." #"..tostring(e.house_id),e.building_type,items,hi and hi.player==LP and hi.house_id==e.house_id and hi.textures or nil)
                    value = Layout.value(layout)
                    if CONFIG.scanAutoSave and #items > 0 then Store.save(Store.freeName(layout.name),layout) end
                end
            end
            if all or (tonumber(CONFIG.scanMinValue) or 0)<=0 or (value and value>=CONFIG.scanMinValue) then
                rows[#rows+1] = {label=("%s · %s · #%s · %s · %s"):format(tostring(e.player_name),Game.houseName(e.building_type),tostring(e.house_id),lock,value and ("$"..commas(value)) or "value unknown"),owner=e.player,ownerName=e.player_name,houseId=e.house_id,kind=e.building_type,value=value,layout=layout,lock=lock}
            end
        end
        if not all and CONFIG.scanDelay > 0 then task.wait(CONFIG.scanDelay) end
    end
    table.sort(rows,function(a,b)
        if (a.value or -1) ~= (b.value or -1) then return (a.value or -1) > (b.value or -1) end
        return a.label < b.label
    end)
    State.scanned, State.pickedScan = rows,nil
    State.scanStatus = ("%s — %d house(s); private furniture not read"):format(State.stopFlag and "stopped" or "done",#rows)
    return #rows
end

_G.HCV3.stage = "interface"
loadSettings()

if type(_G.HouseClonerKill) == "function" then pcall(_G.HouseClonerKill) end
for _, host in ipairs({ gethuiFn and gethuiFn() or nil, game:GetService("CoreGui") }) do
    if host then
        for _, legacy in ipairs({ "HouseCloner", "NyxHouseV2", "NyxHouse", "CometPasteBox", "CometHowTo", "PawifyPasteBox", "PawifyHowTo", "PawifyHouseCloner" }) do
            local old = host:FindFirstChild(legacy)
            while old do old:Destroy() ; old = host:FindFirstChild(legacy) end
        end
    end
end
do
    local stray = workspace:FindFirstChild("HouseClonerPreview")
    if stray then stray:Destroy() end
end

local UI = { conns = {}, maps = {}, sel = {} }
local function track(c) UI.conns[#UI.conns + 1] = c ; return c end

local pawifyTheme, Window = nil, {}
do
    local roles = { "Background", "Surface", "Button", "Accent", "Text", "Muted", "Stroke" }
    local presets = {
        Pink = { "FFF4FB", "FFFFFF", "FAE0F2", "C775B7", "664170", "96729C", "EBC9E7" },
        Lavender = { "F6F0FF", "FFFCFF", "E7DAFA", "9E7ED2", "5C417D", "8D79A5", "DAC8F2" },
        Cloud = { "FFFBFE", "FFFFFF", "F7E7FA", "CC90CA", "644A74", "9D85AA", "EDDAF4" },
        Midnight = { "101827", "18243A", "263451", "8E9EFF", "EFF4FF", "A0AEC6", "394A66" },
        Graphite = { "17191D", "22252B", "30343D", "9A8CF5", "F5F5F7", "ADB2BF", "454B57" },
        Blue = { "EBF5FF", "F8FCFF", "D8EAFF", "3879CA", "173555", "617E9D", "B8D4F2" },
        Green = { "EEF9F2", "FAFFFC", "D9F0E0", "3F9768", "244B36", "6A8975", "B9DAC5" },
        Red = { "FFF0F1", "FFFAFA", "FAD8DE", "C24960", "642735", "A1707B", "E9B4C0" },
        DarkGreen = { "101E19", "1A2D24", "294335", "70C99A", "EAF8EE", "A0BEAD", "3B6150" },
        DarkRed = { "241317", "341D24", "4B2B35", "E56B80", "FFF0F3", "CEA3AF", "71414E" },
        Cyan = { "EAFBFF", "F8FEFF", "D5F2F9", "328BA8", "184B60", "597F8D", "A9DCE8" },
        Gold = { "FFF8E9", "FFFDFA", "F8E8C6", "A87523", "654819", "92794F", "E8D0A1" },
    }
    local function validHex(v) return type(v)=="string" and v:match("^%x%x%x%x%x%x$") ~= nil end
    local function customColors()
        local result = {}
        for i=1,7 do result[i] = validHex(CONFIG.customTheme[i]) and CONFIG.customTheme[i] or presets.Midnight[i] end
        return result
    end
    presets.Custom = customColors()
    if CONFIG.accent == "Purple" then CONFIG.accent = "Lavender" end
    if not presets[CONFIG.accent] then CONFIG.accent = "Midnight" end
    function pawifyTheme(name)
        local colors = name == "Custom" and customColors() or presets[name] or presets.Pink
        local result = {}
        for i, role in ipairs(roles) do result[role] = Color3.fromHex(colors[i]) end
        local a = result.Accent
        local function linear(v)
            return v <= 0.04045 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4
        end
        local luminance = 0.2126 * linear(a.R) + 0.7152 * linear(a.G) + 0.0722 * linear(a.B)
        result.White = luminance > 0.179 and Color3.new(0,0,0) or Color3.new(1,1,1)
        return result
    end
end
do
local function loadLocalRayfield() return (getgenv and getgenv().__SAMHUB_RAYFIELD) or _G.__SAMHUB_RAYFIELD end

    local function rayTheme(c)
        return {
            WindowColor=ColorSequence.new(c.Background), ElementGradient=ColorSequence.new(c.Surface),
            ElementStroke=c.Stroke, SurfaceStroke=c.Stroke, ElementStrokeGradient=ColorSequence.new(c.Stroke),
            ElementStrokeHover=c.Accent, ContentColor=c.Text, TitlingColor=c.Text, ActionColor=c.Text,
            ElementTextHoverColor=c.Text, TabColor=c.Text, TabBackground=ColorSequence.new(c.Button),
            TabStroke=ColorSequence.new(c.Stroke), AccentColor=c.Accent, AccentStroke=c.Accent,
            StatBackground=c.Surface, FieldBackground=c.Button, PlaceholderColor=c.Muted,
            SliderBackground=c.Button, SliderProgress=ColorSequence.new(c.Accent), ToggleTrack=c.Button,
            ToggleKnobOff=c.Muted, DropdownHighlight=c.Button, LiveAnimation=CONFIG.animateBackground and not CONFIG.performanceMode,
        }
    end
    local rf = loadLocalRayfield():CreateWindow({
        name = "Pawify · House Cloner", subtitle = "ItsWhiteSpray on discord",
        profile = "@" .. LP.Name, theme = rayTheme(pawifyTheme(CONFIG.accent)),
        sidebarLayout = true, locale = "en", showName = "Open UI", showIconOnly = true,
        icon = "rbxassetid://10723407389", showIcon = "rbxassetid://10723407389",
        configuration = {autoSave = false, autoLoad = false},
    })
    local tabs = {}
    local order = {Dashboard=1, Paste=2, Clone=3, Auto=4, Scanner=5, Saved=6, Settings=7}
    local icons = {Dashboard="rbxassetid://10723407389", Paste="rbxassetid://10709798574", Clone="rbxassetid://10709812159", Auto="rbxassetid://10734933966", Scanner="rbxassetid://10734942565", Saved="rbxassetid://10723387563", Settings="rbxassetid://10734950309"}
    local function call(fn,...)
        if not fn or rf.unloaded then return end
        local ok,e = pcall(fn,...)
        if not ok then errl("UI: %s",tostring(e)) end
    end
    function Window:SetVisible(v)
        if rf.unloaded then return end
        if v then
            if rf.hidden then rf:Show() end
        else
            if not rf.hidden then rf:Hide() end
            if UI.box then UI.box.Enabled=false end
            if UI.howto then UI.howto.Enabled=false end
        end
    end
    function Window.ModifyTheme(c)
        if not rf.unloaded then rf:ChangeTheme(rayTheme(c)) end
    end
    function Window.SetCompact(v)
        if rf.unloaded then return end
        rf._pawifySizeFactor = v and 0.85 or 1
        rf:_applyWindowSize()
    end
    Window.SetCompact(CONFIG.compactMode)
    function Window:Destroy()
        if not rf.unloaded then rf:Unload() end
    end
    function Window:Notify(o)
        if not rf.unloaded then rf:Notify({title=tostring(o.Title or "Pawify"),content=tostring(o.Content or ""),duration=o.Duration or 4}) end
    end
    local function asList(v)
        local out={}
        if type(v)=="table" then
            for _,x in ipairs(v) do if type(x)=="string" and x~="" and not table.find(out,x) then out[#out+1]=x end end
        elseif type(v)=="string" and v~="" then out[1]=v end
        return out
    end
    local function same(a,b)
        if #a~=#b then return false end
        for i,v in ipairs(a) do if v~=b[i] then return false end end
        return true
    end
    function Window:CreateTab(name)
        if tabs[name] then return tabs[name] end
        local tab={raw=rf:CreateTab({name=name,icon=icons[name],customOrder=order[name] or 100,forgetState=true})}
        tabs[name]=tab
        function tab:CreateSection(s)
            return self.raw:CreateSection({name=s})
        end
        function tab:CreateButton(o)
            return self.raw:CreateButton({name=o.Name,icon=o.Icon,callback=function() call(o.Callback) end})
        end
        function tab:CreateParagraph(o)
            local title,content=tostring(o.Title or ""),tostring(o.Content or "")
            local raw=self.raw:CreateText({name=title,text=content})
            local h={}
            function h:Set(v)
                local t,c=tostring(v.Title or ""),tostring(v.Content or "")
                if t~=title then raw:SetTitle(t); title=t end
                if c~=content then raw:Set(c); content=c end
            end
            return h
        end
        function tab:CreateToggle(o)
            return self.raw:CreateToggle({name=o.Name,value=o.CurrentValue==true,forgetState=true,callback=function(v) call(o.Callback,v==true) end})
        end
        function tab:CreateInput(o)
            local raw
            raw=self.raw:CreateInput({name=o.Name,placeholder=o.PlaceholderText or "",value=tostring(o.CurrentValue or ""),forgetState=true,callback=function(v)
                if o.RemoveTextAfterFocusLost and raw then raw:Set("",true) end
                call(o.Callback,tostring(v or ""))
            end})
            return raw
        end
        function tab:CreateSlider(o)
            local lo,hi=o.Range[1],o.Range[2]
            return self.raw:CreateSlider({name=o.Name,range=o.Range,increment=o.Increment or 1,value=math.clamp(tonumber(o.CurrentValue) or lo,lo,hi),suffix=o.Suffix or "",forgetState=true,callback=function(v) call(o.Callback,v) end})
        end
        function tab:CreateDropdown(o)
            local opts=asList(o.Options)
            local chosen={}
            local raw
            local function subset(values)
                local out={}
                for _,v in ipairs(asList(values)) do
                    if table.find(opts,v) then out[#out+1]=v; if not o.MultipleOptions then break end end
                end
                return out
            end
            chosen=subset(o.CurrentOption)
            raw=self.raw:CreateDropdown({name=o.Name,options=opts,value=chosen,multiSelect=o.MultipleOptions==true,forgetState=true,callback=function(v)
                chosen=subset(raw and raw.value or v)
                call(o.Callback,table.clone(chosen))
            end})
            local h={}
            function h:Set(values)
                chosen=subset(values)
                raw:Set(chosen,true)
                call(o.Callback,table.clone(chosen))
            end
            function h:Refresh(values,preserve)
                local newOptions=asList(values)
                local old=table.clone(chosen)
                local changed=not same(opts,newOptions)
                opts=newOptions
                local cb=raw.callback
                raw.callback=function() end
                if changed then raw:Refresh(opts) end
                chosen=preserve and subset(old) or {}
                raw:Set(chosen,true)
                raw.callback=cb
                call(o.Callback,table.clone(chosen))
            end
            return h
        end
        return tab
    end
    rf:Connect(rf.collapsedInteract:GetPropertyChangedSignal("Visible"),function()
        if rf.hidden and rf.collapsedInteract.Visible then
            if UI.box then UI.box.Enabled=false end
            if UI.howto then UI.howto.Enabled=false end
        end
    end)
end
local function notify(title,text,dur)
    ui(function() Window:Notify({Title=title,Content=tostring(text),Duration=dur or 4}) end)
end
local function toast(text,kind)
    local title=(kind=="bad" and "Pawify · problem") or (kind=="warn" and "Pawify · check") or "Pawify"
    notify(title,text,kind=="bad" and 6 or 4)
end
local function newTab(name,icon) return Window:CreateTab(name) end

local function go(fn)
    return function(...)
        local args = table.pack(...)
        task.spawn(function()
            local ok, e = pcall(fn, table.unpack(args, 1, args.n))
            if not ok then errl("%s", tostring(e)) end
        end)
    end
end

local function firstOpt(o) if type(o) == "table" then return o[1] end return o end
local function allOpts(o) if type(o) == "table" then return o end return o and { o } or {} end

local function setOptions(dd, labels, placeholder)
    if #labels == 0 then labels = { placeholder or "(none)" } end
    ui(function() dd:Refresh(labels, dd == UI.dSaved or dd == UI.dScanTypes) end)
end

local function para(el, title)
    local last
    return function(content)
        content = tostring(content)
        if content == last then return end
        last = content
        ui(function() el:Set({ Title = title, Content = content }) end)
    end
end

local function job(name, fn)
    if State.running then
        toast("Busy with " .. tostring(State.busy) .. " — press Stop first", "bad")
        return false
    end
    State.running, State.stopFlag, State.busy = true, false, name
    State.progress = { done = 0, total = 0, phase = name }
    if name ~= "sell" then State.sellArm = nil end
    task.spawn(function()
        local ok, e = xpcall(fn, debug.traceback)
        if not ok then
            errl("%s crashed: %s", name, tostring(e):sub(1, 500))
            toast(name .. " failed — see the log in Settings", "bad")
            Batch.boardAbort("stopped by an error — see the log")
        end
        State.running, State.busy = false, nil
        State.progress.phase = "idle"
    end)
    return true
end

local armedAt = {}
local function confirm(key, msg)
    local t = armedAt[key]
    if t and os.clock() - t < 6 then
        armedAt[key] = nil
        return true
    end
    armedAt[key] = os.clock()
    toast(msg .. " — press again within 6 s to confirm", "warn")
    return false
end

local Actions = {}
local Refresh = {}

function Actions.setLayout(layout, source)
    State.layout = layout
    State.layoutName = layout.name or "(unnamed)"
    State.dashPlan = nil
    State.validationDirty = true
    local value, blocked = Layout.value(layout)
    okl("%s '%s' — %d pieces, $%s%s", source or "loaded", State.layoutName, #layout.items, commas(value),
        blocked > 0 and (" · " .. blocked .. " not buyable") or "")
    if source == "cloned" and CONFIG.saveClones and hasFS then
        Actions.download(true)
    end
    task.spawn(function() pcall(Refresh.contents) end)
end

function Actions.download(quiet)
    local l = State.layout
    if not l then return toast("Clone or load a house first", "bad") end
    local json = Store.encode(l)
    if hasFS then
        local file = Store.freeName(l.name)
        local ok, e = Store.save(file, l)
        if not ok then return toast("Couldn't write the file: " .. tostring(e), "bad") end
        State.currentSave = file
        okl("saved %s.json (%s KB)", file, commas(#json / 1024))
        task.spawn(function() pcall(Refresh.saved) end)
        if not quiet then setclip(json) end
        toast(("Saved as JSON: workspace/%s/%s.json%s"):format(CONFIG.housesFolder, file,
            quiet and "" or " — also copied to your clipboard"), "good")
    else
        setclip(json)
        toast("No file API here — the JSON is on your clipboard instead", "warn")
    end
end

local lastLoaded
function Actions.loadText(text, thenPaste)
    text = tostring(text or "")
    if text:gsub("%s", "") == "" then return false end
    if text == lastLoaded and not thenPaste then return true end
    local l, e = Store.fromPastebin(text)
    if not l then
        errl("load: %s", tostring(e))
        toast("Couldn't read that: " .. tostring(e), "bad")
        return false, e
    end
    lastLoaded = text
    Actions.setLayout(l, "loaded")
    toast(("Loaded %s · %d pieces"):format(l.name, #l.items), "good")
    if thenPaste then Actions.paste(nil, "instant") end
    return true
end

function Actions.clone(owner, houseId, kind)
    local home = Game.homeOwner()
    local items, e = Game.read(houseId, owner)
    local hi = Game.interior()
    local sameHouse = hi and hi.player == owner and hi.house_id == houseId
    local tex = sameHouse and hi.textures or nil
    kind = kind or (sameHouse and hi.building_type) or nil
    if owner ~= home then Game.subscribe(home) end
    if not items then return nil, e end
    local name
    if owner == LP then
        local h = Game.house(houseId)
        name = (h and h.name and not tostring(h.name):find("^#+$")) and tostring(h.name)
            or ("My %s #%s"):format(Game.houseName(kind), tostring(houseId))
    else
        name = ("%s's %s"):format(owner.Name, Game.houseName(kind))
    end
    return Layout.fromRead(name, kind, items, tex)
end

function Actions.cloneHere()
    job("clone", function()
        local loc = Game.location()
        local hi = Game.interior()
        if not (loc and loc.destination_id == "housing" and hi and hi.player and hi.house_id) then
            return toast("Walk into a house first", "bad")
        end
        local l, e = Actions.clone(hi.player, hi.house_id, hi.building_type)
        if not l then
            errl("clone: %s", tostring(e))
            return toast("Clone failed: " .. tostring(e), "bad")
        end
        Actions.setLayout(l, "cloned")
        toast(("Cloned %s · %d pieces"):format(l.name, #l.items), "good")
    end)
end

function Actions.paste(houseId, mode)
    if not State.layout then return toast("Load or clone a layout first", "bad") end
    mode = PASTE_MODES[mode] and mode or nil
    job(mode == "fix" and "fix" or (mode == "small" and "small paste" or "paste"), function()
        local ok, msg, _, _, status = Paste.run(State.layout, houseId, mode, function(landed)
            toast("⚡ " .. landed, "good")
        end)
        if ok then okl("paste: %s", msg) else errl("paste: %s", tostring(msg)) end
        local waiting = status == "unverified" or status == "inflight"
        toast(tostring(msg), ok and "good" or (waiting and "warn" or "bad"))
        State.houseStats = nil
    end)
end

function Actions.previewToggle()
    if Preview.model or Preview.building then
        Preview.clear()
        return toast("Preview removed", "good")
    end
    if not State.layout then return toast("Load or clone a layout first", "bad") end
    local ok, msg = Preview.build(State.layout)
    toast(ok and ("Ghost preview: " .. msg) or tostring(msg), ok and "good" or "bad")
end

function Actions.undo(hard)
    job(hard and "hard undo" or "undo", function()
        local ok, msg = Txn.revert(hard)
        if ok then okl("undo: %s", msg) else errl("undo: %s", tostring(msg)) end
        toast(tostring(msg), ok and "good" or "bad")
        State.houseStats = nil
    end)
end

function Actions.sellAll(houseId)
    job("sell", function()
        State.progress = { done = 0, total = 0, phase = "finding the house" }
        local okG, whyG = Game.buyGate()
        if not okG then return toast("Can't sell yet: " .. tostring(whyG), "bad") end
        local id
        if houseId then
            local ok, e = Game.enterOwnHouse(houseId)
            if not ok then return toast("Couldn't get into house #" .. tostring(houseId) .. ": " .. tostring(e), "bad") end
            id = houseId
        else
            if not Game.location() then
                return toast("Can't tell which house you're standing in — pick it in \"Your house\" and use the other sell button", "bad")
            end
            local who = Game.physicalOwner()
            if who and who ~= LP then
                return toast("You're in " .. who.Name .. "'s house — this only sells YOUR furniture", "bad")
            end
            if not Game.insideHouseOf(LP) then
                return toast("Walk into one of YOUR houses first — this only sells your own furniture", "bad")
            end
            local hi = Game.interior()
            id = hi and hi.house_id
        end
        if not id then return toast("No house loaded", "bad") end

        State.progress.phase = "reading the house"
        local items, e = Game.read(id, LP)
        if not items then return toast("Couldn't read the house: " .. tostring(e), "bad") end
        local pieces, sell, keep, paid, defaults = {}, {}, {}, 0, 0
        for _, it in ipairs(items) do
            if it.unique and not pieces[it.unique] then
                pieces[it.unique] = it
                if it.wasDefault then
                    defaults = defaults + 1
                    sell[#sell + 1] = it.unique
                else
                    local class, cost = Rules.classify(it.id)
                    if class == "buy" then
                        sell[#sell + 1] = it.unique
                        if not it.wasFree then paid = paid + (cost or 0) end
                    else
                        keep[#keep + 1] = it.unique
                    end
                end
            end
        end
        local n = #sell + #keep
        if n == 0 then
            State.sellArm = nil
            return toast("House #" .. tostring(id) .. " is already empty", "good")
        end

        local arm, now = State.sellArm, os.clock()
        local confirmed = arm and arm.houseId == id and arm.n == n and now - arm.at >= 1 and now - arm.at < 15
        if confirmed then
            for u in pairs(pieces) do
                if not arm.set[u] then confirmed = false break end
            end
        end
        if not confirmed then
            local set = {}
            for u in pairs(pieces) do set[u] = true end
            State.sellArm = { houseId = id, n = n, set = set, at = now }
            local h = Game.house(id)
            local what = h and ("\"%s\" (%s, #%s)"):format(tostring(h.name), Game.houseName(h.building_type), tostring(id))
                or ("house #" .. tostring(id))
            local parts = { ("%d sold for Bucks (you paid about $%s)"):format(#sell - defaults, commas(paid)) }
            if #keep > 0 then parts[#parts + 1] = ("%d rare one(s) go to your storage instead"):format(#keep) end
            if defaults > 0 then parts[#parts + 1] = ("%d came with the house and are just removed"):format(defaults) end
            return toast(("Sell everything in %s? %d piece(s): %s. Press the sell button again (wait 1 s, within 15 s) to do it. This can't be undone.")
                :format(what, n, table.concat(parts, ", ")), "warn")
        end
        State.sellArm = nil
        local okB, whyB = State.beforeChange(id, items, Game.interior(), "sell")
        if not okB then return toast(whyB,"bad") end

        local money0 = Game.money()
        State.progress = { done = 0, total = n, phase = "selling furniture" }
        local sent = Game.remove(sell, "sell") + Game.remove(keep, "store")
        State.progress.phase = "checking what sold"
        local left, last, stableSince, t0 = nil, -1, os.clock(), os.clock()
        while os.clock() - t0 < 10 do
            task.wait(0.75)
            local r = Game.read(id, LP)
            if r then
                left = r
                if #r ~= last then last, stableSince = #r, os.clock() end
                if #r == 0 or os.clock() - stableSince >= 1 then break end
            end
        end
        local money1 = Game.money()
        local bucks = ""
        if money1 > money0 then
            bucks = (" · +$%s Bucks"):format(commas(money1 - money0))
        elseif money1 < money0 and money1 > 0 then
            bucks = (" · Bucks went DOWN by $%s meanwhile (something else was spending)"):format(commas(money0 - money1))
        end
        State.houseStats = nil
        if not left then
            local msg = ("Sent %d piece(s) from house #%s but couldn't re-read the house to check%s"):format(sent, tostring(id), bucks)
            errl("%s", msg)
            return toast(msg, "warn")
        end

        local still, kept = {}, {}
        for _, it in ipairs(left) do if it.unique then still[it.unique] = true end end
        for _, u in ipairs(keep) do kept[u] = true end
        local sold, stored, removed = 0, 0, 0
        for u, it in pairs(pieces) do
            if not still[u] then
                if it.wasDefault then removed = removed + 1
                elseif kept[u] then stored = stored + 1
                else sold = sold + 1 end
            end
        end
        if Txn.houseId == id and sold + stored + removed > 0 then Txn.snapshot, Txn.state = nil, "IDLE" end
        local parts = { ("Sold %d piece(s)"):format(sold) }
        if stored > 0 then parts[#parts + 1] = ("%d rare one(s) put in storage"):format(stored) end
        if removed > 0 then parts[#parts + 1] = ("%d default piece(s) removed"):format(removed) end
        local msg = ("%s from house #%s%s"):format(table.concat(parts, ", "), tostring(id), bucks)
        if #left > 0 then msg = msg .. (" · %d still there (press sell again to retry)"):format(#left) end
        okl("%s", msg)
        toast(msg, #left > 0 and "warn" or "good")
    end)
end

function Actions.stop()
    if not State.running then return toast("Nothing is running", "good") end
    State.stopFlag = true
    info("stop requested")
    toast("Stopping after the current step…", "warn")
end

local PasteBox = {}
do
    local palette = pawifyTheme(CONFIG.accent)
    local styles = {}
    local function new(class, props, parent)
        local o = Instance.new(class)
        for k, v in pairs(props) do
            if type(v) == "string" and palette[v] and (k == "Color" or k:sub(-6) == "Color3") then
                styles[#styles + 1] = { o, k, v }
                o[k] = palette[v]
            else
                o[k] = v
            end
        end
        o.Parent = parent
        return o
    end
    local function round(o, r) new("UICorner", { CornerRadius = UDim.new(0, r) }, o) end

    local gui = new("ScreenGui", {
        Name = "PawifyPasteBox", ResetOnSpawn = false, Enabled = false, DisplayOrder = 100000,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    }, nil)
    if gethuiFn then gui.Parent = gethuiFn()
    elseif syn and syn.protect_gui then syn.protect_gui(gui) ; gui.Parent = game:GetService("CoreGui")
    else gui.Parent = game:GetService("CoreGui") end

    local frame = new("Frame", {
        Size = UDim2.new(0, 560, 0, 400), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        BackgroundColor3 = "Background", BorderSizePixel = 0, Active = true, Draggable = true,
    }, gui)
    local boxScale = new("UIScale", {}, frame)
    local function fitBox()
        local a = gui.AbsoluteSize
        if a.X > 0 then boxScale.Scale = math.clamp(math.min((a.Y - 16) / 400, (a.X - 16) / 560), 0.5, 1) end
    end
    round(frame, 12)
    local stroke = new("UIStroke", { Color = "Accent", Thickness = 1.5, Transparency = 0.2 }, frame)

    new("TextLabel", {
        Size = UDim2.new(1, -40, 0, 26), Position = UDim2.new(0, 18, 0, 12), BackgroundTransparency = 1,
        Text = "Paste a house", TextColor3 = "Text", Font = Enum.Font.FredokaOne,
        TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left,
    }, frame)
    new("TextLabel", {
        Size = UDim2.new(1, -40, 0, 18), Position = UDim2.new(0, 18, 0, 36), BackgroundTransparency = 1,
        Text = "JSON · Lua table · pastebin link or code · raw GitHub link — any cloner's format",
        TextColor3 = "Muted", Font = Enum.Font.BuilderSansMedium, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, frame)

    local holder = new("ScrollingFrame", {
        Size = UDim2.new(1, -36, 1, -140), Position = UDim2.new(0, 18, 0, 64),
        BackgroundColor3 = "Surface", BorderSizePixel = 0,
        ScrollBarThickness = 5, ScrollBarImageColor3 = "Accent",
        CanvasSize = UDim2.new(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, frame)
    round(holder, 8)
    new("UIStroke", { Color = "Stroke", Thickness = 1 }, holder)
    local box = new("TextBox", {
        Size = UDim2.new(1, -16, 0, 0), Position = UDim2.new(0, 8, 0, 6), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1, Text = "", PlaceholderText = "Click here and paste (Ctrl+V)…",
        TextColor3 = "Text", PlaceholderColor3 = "Muted",
        Font = Enum.Font.Code, TextSize = 12, MultiLine = true, ClearTextOnFocus = false, TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    }, holder)

    local status = new("TextLabel", {
        Size = UDim2.new(1, -36, 0, 18), Position = UDim2.new(0, 18, 1, -70), BackgroundTransparency = 1,
        Text = "", TextColor3 = "Muted", Font = Enum.Font.BuilderSansMedium, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
    }, frame)

    local buttons = {}
    local function button(x, w, text, primary, cb)
        local b = new("TextButton", {
            Size = UDim2.new(0, w, 0, 34), Position = UDim2.new(0, x, 1, -46),
            BackgroundColor3 = primary and "Accent" or "Button", BorderSizePixel = 0,
            Text = text, TextColor3 = primary and "White" or "Text",
            Font = Enum.Font.BuilderSansMedium, TextSize = 13, AutoButtonColor = true,
        }, frame)
        round(b, 8)
        b.MouseButton1Click:Connect(cb)
        if primary then buttons[#buttons + 1] = b end
        return b
    end

    local function load(thenPaste)
        local text = box.Text
        if text:gsub("%s", "") == "" then
            status.Text = "Nothing pasted yet."
            return
        end
        status.Text = "Reading " .. commas(#text) .. " characters…"
        task.spawn(function()
            local ok, e = Actions.loadText(text, thenPaste)
            ui(function()
                status.Text = ok and ("Loaded: " .. tostring(State.layoutName) .. " · " ..
                    #State.layout.items .. " pieces" .. (thenPaste and " — pasting…" or ""))
                    or ("Couldn't read it: " .. tostring(e))
                if ok then gui.Enabled = false end
            end)
        end)
    end

    button(18, 110, "Load", true, function() load(false) end)
    button(136, 170, "⚡ Load + PASTE", true, function() load(true) end)
    button(314, 90, "Clear", false, function() box.Text = "" ; status.Text = "" end)
    button(560 - 18 - 90, 90, "Close", false, function() gui.Enabled = false end)

    function PasteBox.open()
        ui(function()
            Window:SetVisible(true)
            fitBox()
            gui.Enabled = true
            pcall(function() box:CaptureFocus() end)
        end)
    end
    function PasteBox.recolor(theme)
        ui(function()
            for role, color in pairs(theme) do palette[role] = color end
            for _, entry in ipairs(styles) do
                if entry[1].Parent then entry[1][entry[2]] = palette[entry[3]] end
            end
        end)
    end
    UI.box = gui
end

local HowTo = {}
do
    local KNOWN = { volt = "%LOCALAPPDATA%\\Volt\\workspace\\" }
    local exe = ""
    pcall(function() exe = tostring((identifyexecutor and identifyexecutor()) or ""):lower() end)
    local rel = (CONFIG.housesFolder:gsub("/", "\\"))
    local root
    for key, path in pairs(KNOWN) do if exe:find(key, 1, true) then root = path end end
    local phone = UIS.TouchEnabled and not UIS.KeyboardEnabled
    HowTo.exact = root ~= nil
    HowTo.path = root and (root .. rel) or ("workspace\\" .. rel)
    HowTo.canCopy = (setclipboard or (syn and syn.write_clipboard)) ~= nil
    HowTo.where = HowTo.exact and "paste the path in the Windows Explorer address bar to open it"
        or (phone and "open your file manager → your executor's folder → workspace → HouseCloner → houses"
            or "open your executor's own folder (where its .exe is) → workspace → HouseCloner → houses")
    function HowTo.copied()
        if not HowTo.canCopy then return "This executor can't copy — type the path shown instead." end
        return HowTo.exact and "Path copied — paste it in the Windows Explorer address bar."
            or "Copied workspace\\HouseCloner\\houses — it's inside your executor's folder."
    end

    local palette = pawifyTheme(CONFIG.accent)
    local styles = {}
    local function new(class, props, parent)
        local o = Instance.new(class)
        for k, v in pairs(props) do
            if type(v) == "string" and palette[v] and (k == "Color" or k:sub(-6) == "Color3") then
                styles[#styles + 1] = { o, k, v }
                o[k] = palette[v]
            else
                o[k] = v
            end
        end
        o.Parent = parent
        return o
    end
    local function round(o, r) new("UICorner", { CornerRadius = UDim.new(0, r) }, o) end

    local gui = new("ScreenGui", {
        Name = "PawifyHowTo", ResetOnSpawn = false, Enabled = false, DisplayOrder = 100001,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    }, nil)
    if gethuiFn then gui.Parent = gethuiFn()
    elseif syn and syn.protect_gui then syn.protect_gui(gui) ; gui.Parent = game:GetService("CoreGui")
    else gui.Parent = game:GetService("CoreGui") end

    local frame = new("Frame", {
        Size = UDim2.new(0, 540, 0, 430), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        BackgroundColor3 = "Background", BorderSizePixel = 0, Active = true, Draggable = true,
    }, gui)
    local scale = new("UIScale", {}, frame)
    local function fit()
        local a = gui.AbsoluteSize
        if a.X > 0 then scale.Scale = math.clamp(math.min((a.Y - 16) / 430, (a.X - 16) / 540), 0.5, 1) end
    end
    round(frame, 12)
    local stroke = new("UIStroke", { Color = "Accent", Thickness = 1.5, Transparency = 0.2 }, frame)

    new("TextLabel", {
        Size = UDim2.new(1, -36, 0, 26), Position = UDim2.new(0, 18, 0, 12), BackgroundTransparency = 1,
        Text = "Add a house file", TextColor3 = "Text", Font = Enum.Font.FredokaOne,
        TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left,
    }, frame)
    new("TextLabel", {
        Size = UDim2.new(1, -36, 0, 18), Position = UDim2.new(0, 18, 0, 38), BackgroundTransparency = 1,
        Text = "Compatible older saves already show up — no copying needed.",
        TextColor3 = "Muted", Font = Enum.Font.BuilderSansMedium, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, frame)

    local function step(n, y, text)
        local dot = new("TextLabel", {
            Size = UDim2.new(0, 26, 0, 26), Position = UDim2.new(0, 18, 0, y), BackgroundColor3 = "Accent",
            Text = tostring(n), TextColor3 = "White", Font = Enum.Font.BuilderSansMedium, TextSize = 14,
        }, frame)
        round(dot, 13)
        new("TextLabel", {
            Size = UDim2.new(1, -72, 0, 40), Position = UDim2.new(0, 54, 0, y - 2), BackgroundTransparency = 1,
            Text = text, TextColor3 = "Text", Font = Enum.Font.BuilderSansMedium, TextSize = 14, TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
        }, frame)
        return dot
    end
    local dots = {
        step(1, 72, "Get a house file: a .json from a friend, a Discord server or another cloner."),
        step(2, 122, "Put it in this folder (" .. HowTo.where .. "):"),
    }
    local pathBox = new("TextBox", {
        Size = UDim2.new(1, -72, 0, 32), Position = UDim2.new(0, 54, 0, 166), BackgroundColor3 = "Surface",
        Text = HowTo.path, TextColor3 = "Text", Font = Enum.Font.Code, TextSize = 13, ClearTextOnFocus = false,
        TextEditable = false, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
    }, frame)
    round(pathBox, 6)
    new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, pathBox)
    dots[#dots + 1] = step(3, 216, "Press \"I added it — refresh\" below (the list also refreshes by itself every few seconds).")
    dots[#dots + 1] = step(4, 266, "On the Saved tab, tick the house in \"Saved houses\" and press \"Load the ticked file(s)\". Then paste it from the Paste tab.")
    new("TextLabel", {
        Size = UDim2.new(1, -36, 0, 34), Position = UDim2.new(0, 18, 0, 318), BackgroundTransparency = 1,
        Text = "Got a pastebin link instead? Paste tab → put the link in \"…or put a pastebin link or code here\".",
        TextColor3 = "Muted", Font = Enum.Font.BuilderSansMedium, TextSize = 12, TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    }, frame)

    local status = new("TextLabel", {
        Size = UDim2.new(1, -36, 0, 16), Position = UDim2.new(0, 18, 1, -66), BackgroundTransparency = 1,
        Text = "", TextColor3 = "Muted", Font = Enum.Font.BuilderSansMedium, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
    }, frame)

    local primary = {}
    local function button(x, w, text, isPrimary, cb)
        local b = new("TextButton", {
            Size = UDim2.new(0, w, 0, 34), Position = UDim2.new(0, x, 1, -46),
            BackgroundColor3 = isPrimary and "Accent" or "Button", BorderSizePixel = 0,
            Text = text, TextColor3 = isPrimary and "White" or "Text",
            Font = Enum.Font.BuilderSansMedium, TextSize = 13, AutoButtonColor = true,
        }, frame)
        round(b, 8)
        b.MouseButton1Click:Connect(cb)
        if isPrimary then primary[#primary + 1] = b end
        return b
    end
    button(18, 150, "Copy folder path", true, function()
        setclip(HowTo.path)
        status.Text = HowTo.copied()
    end)
    button(176, 200, "I added it — refresh", true, function()
        status.Text = "Looking for house files…"
        task.spawn(function()
            local ok, n = pcall(Refresh.saved)
            ui(function()
                status.Text = ok and ("Found " .. tostring(n) .. " house file(s). Pick yours on the Saved tab.")
                    or "Couldn't read the folder."
            end)
        end)
    end)
    button(540 - 18 - 90, 90, "Close", false, function() gui.Enabled = false end)

    function HowTo.open()
        if not fs.canList then
            return toast("This executor can't read house files — use a pastebin link on the Paste tab", "bad")
        end
        ui(function() Window:SetVisible(true) ; fit() ; gui.Enabled = true end)
    end
    function HowTo.recolor(theme)
        ui(function()
            for role, color in pairs(theme) do palette[role] = color end
            for _, entry in ipairs(styles) do
                if entry[1].Parent then entry[1][entry[2]] = palette[entry[3]] end
            end
        end)
    end
    UI.howto = gui
end

_G.HCV3.stage = "tabs"
local Set = {}

do
    local T = newTab("Dashboard", "house")
    Set.dashboard = para(T:CreateParagraph({Title="Overview",Content="Loading…"}),"Overview")
    Set.dashboardTask = para(T:CreateParagraph({Title="Current task",Content="Idle"}),"Current task")
    T:CreateSection("House protection")
    Set.backup = para(T:CreateParagraph({Title="Automatic backup",Content="No backup yet"}),"Automatic backup")
    T:CreateToggle({Name="Back up before paste or sell",CurrentValue=CONFIG.autoBackup,Callback=function(v) setCfg("autoBackup",v) end})
    T:CreateButton({Name="Load latest backup for review",Icon="rbxassetid://10747365484",Callback=go(function()
        if State.running then return toast("Stop the current task first","warn") end
        if CONFIG.lastBackup=="" then return toast("No backup saved yet","warn") end
        local l,e=Store.load(CONFIG.lastBackup)
        if not l then return toast("Backup could not be loaded: "..tostring(e),"bad") end
        Actions.setLayout(l,"backup loaded")
        toast("Backup loaded. Review it before restoring.","good")
    end)})
    T:CreateButton({Name="Restore latest backup to original house",Icon="rbxassetid://10747365484",Callback=go(function()
        if State.running then return toast("Stop the current task first","warn") end
        local id=tonumber(CONFIG.lastBackupHouse)
        if not id or not Game.house(id) then return toast("Original owned house not found","bad") end
        if not confirm("restore:"..CONFIG.lastBackup,"Restore backup to house #"..id.." (may cost Bucks)") then return end
        local l,e=Store.load(CONFIG.lastBackup)
        if not l then return toast("Backup could not be loaded: "..tostring(e),"bad") end
        Actions.setLayout(l,"backup loaded")
        Actions.paste(id,"small")
    end)})
    T:CreateSection("Layout validator")
    Set.validation=para(T:CreateParagraph({Title="Validation",Content="Load a layout first"}),"Validation")
    T:CreateButton({Name="Validate loaded layout",Icon="rbxassetid://10747383470",Callback=go(function()
        if not State.layout then return toast("Load a layout first","warn") end
        local v=State.validateLayout(State.layout)
        local line=("%d pieces · %d malformed · %d not buyable for Bucks · %d skipped during import"):format(v.count,v.invalid,v.unavailable,v.skipped)
        local h=Game.activeHouse()
        if h then line=line.."\nActive house capacity: "..tostring(Game.houseCap(h.house_id)) end
        if #v.details>0 then line=line.."\n"..table.concat(v.details,"\n") end
        Set.validation(line)
        toast(v.invalid==0 and "Validation complete" or "Invalid layout — review details",v.invalid==0 and "good" or "bad")
    end)})
    T:CreateSection("Paste summary")
    Set.summary=para(T:CreateParagraph({Title="Last paste",Content="No paste recorded yet"}),"Last paste")
end

do
    local T = newTab("Paste", "clipboard-paste")
    Set.now = para(T:CreateParagraph({ Title = "Now", Content = "Loading…" }), "Now")
    Set.layout = para(T:CreateParagraph({ Title = "Layout", Content = "None — paste one below or clone a house" }), "Layout")
    Set.plan = para(T:CreateParagraph({ Title = "What a paste will do", Content = "—" }), "What a paste will do")

    T:CreateSection("Step 1 · Load a house")
    T:CreateButton({ Name = "Open the paste box  (JSON · Lua · pastebin)", Icon = "rbxassetid://10709799288", Callback = function() PasteBox.open() end })
    T:CreateInput({
        Name = "…or put a pastebin link or code here", CurrentValue = "",
        PlaceholderText = "pastebin.com/… or 4KF2Q9Z1", RemoveTextAfterFocusLost = false,
        Callback = go(function(t) Actions.loadText(t) end),
    })

    T:CreateSection("Step 2 · Paste it into the house you're in")
    T:CreateButton({ Name = "INSTANT PASTE  (everything at once)", Icon = "rbxassetid://10723354521", Callback = go(function() Actions.paste(nil, "instant") end) })
    T:CreateButton({ Name = "SMALL PASTE  (small batches — use it if instant fails or lags)", Icon = "rbxassetid://10709805144",
        Callback = go(function() Actions.paste(nil, "small") end) })
    T:CreateButton({ Name = "Fix — place only what's missing", Icon = "rbxassetid://10747383470", Callback = go(function() Actions.paste(nil, "fix") end) })
    T:CreateButton({ Name = "Ghost preview on / off", Icon = "rbxassetid://10723346959", Callback = go(Actions.previewToggle) })
    T:CreateButton({ Name = "Undo the last paste", Icon = "rbxassetid://10747365484", Callback = go(function() Actions.undo(false) end) })
    T:CreateButton({ Name = "Hard undo (also store what the paste added)", Icon = "rbxassetid://10723407335", Callback = go(function()
        if confirm("hardundo", "Hard undo stores every piece the paste added") then Actions.undo(true) end
    end) })
    T:CreateButton({ Name = "Stop", Icon = "rbxassetid://10734972621", Callback = go(Actions.stop) })

    T:CreateSection("Paste into another of your houses")
    UI.dTarget = T:CreateDropdown({
        Name = "Your house", Options = { "(loading…)" }, CurrentOption = {}, MultipleOptions = false,
        Callback = function(o) UI.sel.target = UI.maps.target and UI.maps.target[firstOpt(o) or ""] end,
    })
    T:CreateButton({ Name = "Switch to it, walk in, INSTANT paste", Icon = "rbxassetid://10723354521", Callback = go(function()
        if not UI.sel.target then return toast("Pick a house first", "bad") end
        Actions.paste(UI.sel.target, "instant")
    end) })
    T:CreateButton({ Name = "Switch to it, walk in, SMALL paste", Icon = "rbxassetid://10709805144", Callback = go(function()
        if not UI.sel.target then return toast("Pick a house first", "bad") end
        Actions.paste(UI.sel.target, "small")
    end) })

    T:CreateSection("Extra · edit the loaded layout")
    T:CreateInput({
        Name = "Layout name", CurrentValue = "", PlaceholderText = "used for saves and {layout} in names",
        RemoveTextAfterFocusLost = false,
        Callback = function(t)
            t = tostring(t):gsub("^%s+", ""):gsub("%s+$", "")
            if State.layout and t ~= "" then State.layout.name, State.layoutName = t, t end
        end,
    })
    Set.contents = para(T:CreateParagraph({ Title = "Pieces", Content = "—" }), "Pieces")
    UI.dContents = T:CreateDropdown({
        Name = "Pieces in the layout (priciest first)", Options = { "(no layout)" }, CurrentOption = {},
        MultipleOptions = true, Callback = function(o) UI.sel.contents = allOpts(o) end,
    })
    T:CreateButton({ Name = "Remove the ticked pieces", Icon = "rbxassetid://10747362241", Callback = go(function()
        if not State.layout then return toast("No layout loaded", "bad") end
        local drop, n = {}, 0
        for _, label in ipairs(UI.sel.contents or {}) do
            local id = UI.maps.contents and UI.maps.contents[label]
            if id then drop[id] = true ; n = n + 1 end
        end
        if n == 0 then return toast("Tick some pieces first", "bad") end
        local l, removed = Layout.without(State.layout, drop)
        UI.sel.contents = {}
        Actions.setLayout(l, "edited")
        toast(("Removed %d piece(s) — save it in Saved to keep the edit"):format(removed), "good")
    end) })
    T:CreateButton({ Name = "Remove everything I can't get", Icon = "rbxassetid://10747362241", Callback = go(function()
        if not State.layout then return toast("No layout loaded", "bad") end
        local l, removed = Layout.obtainable(State.layout, Game.storage())
        Actions.setLayout(l, "edited")
        toast(removed > 0 and ("Removed " .. removed .. " unobtainable piece(s)") or "Everything in it can be had", "good")
    end) })
end

do
    local T = newTab("Clone", "copy")
    Set.where = para(T:CreateParagraph({ Title = "Where you are", Content = "—" }), "Where you are")
    T:CreateButton({ Name = "Clone the house I'm standing in", Icon = "rbxassetid://10709812159", Callback = go(Actions.cloneHere) })

    T:CreateSection("Visit accessible houses or import shared layouts")
    UI.dPlayer = T:CreateDropdown({
        Name = "Player", Options = { "(loading…)" }, CurrentOption = {}, MultipleOptions = false,
        Callback = function(o) UI.sel.player = UI.maps.player and UI.maps.player[firstOpt(o) or ""] end,
    })
    T:CreateButton({ Name = "Refresh players", Icon = "rbxassetid://10734933222", Callback = go(function()
        toast(Refresh.players() .. " house(s) in this server", "good")
    end) })
    T:CreateButton({ Name = "Clone their house", Icon = "rbxassetid://10709812159", Callback = go(function()
        local e = UI.sel.player
        if not e then return toast("Pick a player first", "bad") end
        job("clone", function()
            local l, err = Actions.clone(e.player, e.house_id, e.building_type)
            if not l then errl("clone: %s", tostring(err)) return toast("Clone failed: " .. tostring(err), "bad") end
            Actions.setLayout(l, "cloned")
            toast(("Cloned %s · %d pieces"):format(l.name, #l.items), "good")
        end)
    end) })
    T:CreateButton({ Name = "Visit their house  (unlocked doors, or friends)", Icon = "rbxassetid://10723407389", Callback = go(function()
        local e = UI.sel.player
        if not e then return toast("Pick a player first", "bad") end
        job("visit", function()
            local ok, err = Game.enterHouse(e.player)
            toast(ok and ("You're in " .. tostring(e.player_name) .. "'s house")
                or ("Couldn't get in (door locked?): " .. tostring(err)), ok and "good" or "bad")
        end)
    end) })

    T:CreateSection("Your houses")
    UI.dMine = T:CreateDropdown({
        Name = "Your house", Options = { "(loading…)" }, CurrentOption = {}, MultipleOptions = false,
        Callback = function(o) UI.sel.mine = UI.maps.mine and UI.maps.mine[firstOpt(o) or ""] end,
    })
    T:CreateButton({ Name = "Refresh my houses", Icon = "rbxassetid://10734933222", Callback = go(function()
        local n = Refresh.mine()
        toast(n .. " house(s)", "good")
    end) })
    T:CreateButton({ Name = "Clone it", Icon = "rbxassetid://10709812159", Callback = go(function()
        local id = UI.sel.mine
        if not id then return toast("Pick one of your houses first", "bad") end
        job("clone", function()
            local h = Game.house(id)
            local l, err = Actions.clone(LP, id, h and h.building_type)
            if not l then errl("clone: %s", tostring(err)) return toast("Clone failed: " .. tostring(err), "bad") end
            Actions.setLayout(l, "cloned")
            toast(("Cloned %s · %d pieces"):format(l.name, #l.items), "good")
        end)
    end) })
    T:CreateButton({ Name = "Make it active and walk in", Icon = "rbxassetid://10723407389", Callback = go(function()
        local id = UI.sel.mine
        if not id then return toast("Pick one of your houses first", "bad") end
        job("enter", function()
            local ok, err = Game.enterOwnHouse(id)
            toast(ok and ("In house #" .. tostring(id)) or ("Couldn't: " .. tostring(err)), ok and "good" or "bad")
        end)
    end) })

    T:CreateSection("Sell furniture for Bucks (a house you don't want)")
    T:CreateButton({ Name = "Sell ALL furniture in the house I'm in", Icon = "rbxassetid://10709770178", Callback = go(function()
        Actions.sellAll(nil)
    end) })
    T:CreateButton({ Name = "Sell ALL furniture in the picked house above", Icon = "rbxassetid://10709770178", Callback = go(function()
        if not UI.sel.mine then return toast("Pick one of your houses in \"Your house\" first", "bad") end
        Actions.sellAll(UI.sel.mine)
    end) })

    T:CreateSection("Download as JSON")
    T:CreateButton({ Name = "Download the loaded house as JSON", Icon = "rbxassetid://10723344270", Callback = go(function() Actions.download(false) end) })
    T:CreateToggle({ Name = "Save every clone as a JSON file automatically", CurrentValue = CONFIG.saveClones,
        Callback = function(v) setCfg("saveClones", v) end })
end

do
    local T = newTab("Auto", "repeat")
    Set.estimate = para(T:CreateParagraph({ Title = "Estimate", Content = "Load a layout first" }), "Estimate")
    Set.board = para(T:CreateParagraph({ Title = "Houses", Content = "Press Check or Start to fill this in" }), "Houses")
    Set.batch = para(T:CreateParagraph({ Title = "Progress", Content = "Nothing yet" }), "Progress")

    T:CreateSection("Batch — buy → check → walk in → paste → paint → rename, house after house")
    UI.dKind = T:CreateDropdown({
        Name = "House type", Options = { "(loading…)" }, CurrentOption = {}, MultipleOptions = false,
        Callback = function(o)
            local kind = UI.maps.kind and UI.maps.kind[firstOpt(o) or ""]
            if kind then setCfg("batchKind", kind) end
        end,
    })
    T:CreateSlider({ Name = "How many houses", Range = { 1, 50 }, Increment = 1, Suffix = "",
        CurrentValue = CONFIG.batchCount, Callback = function(v) setCfg("batchCount", math.floor(v)) end })
    T:CreateToggle({ Name = "Also fill houses I already own of this type", CurrentValue = CONFIG.batchUseOwned,
        Callback = function(v) setCfg("batchUseOwned", v) end })
    T:CreateToggle({ Name = "Check each house first — skip it if the layout is already there", CurrentValue = CONFIG.batchSkipDone,
        Callback = function(v) setCfg("batchSkipDone", v) end })
    T:CreateToggle({ Name = "Paste each house INSTANTLY (off = small batches, for laggy servers)", CurrentValue = CONFIG.instant ~= false,
        Callback = function(v) setCfg("instant", v) end })
    T:CreateToggle({ Name = "List the last house for trade when done", CurrentValue = CONFIG.listLastHouse,
        Callback = function(v) setCfg("listLastHouse", v) end })

    T:CreateSection("House colour")
    T:CreateDropdown({
        Name = "Paint the houses", Options = HOUSE_COLOR_ORDER,
        CurrentOption = { HOUSE_COLORS[CONFIG.houseColor] and CONFIG.houseColor or "Default" }, MultipleOptions = false,
        Callback = function(o)
            local c = firstOpt(o)
            if c and (c == "Default" or HOUSE_COLORS[c]) then setCfg("houseColor", c) end
        end,
    })
    T:CreateButton({ Name = "Paint all my houses of this type now", Icon = "rbxassetid://10709782758", Callback = go(function()
        if not HOUSE_COLORS[CONFIG.houseColor] then return toast("Pick a colour first (not Default)", "bad") end
        if not confirm("paintall", ("Repaint every %s %s"):format(Game.houseName(CONFIG.batchKind), CONFIG.houseColor)) then
            return
        end
        job("paint", function()
            local ok, m = Batch.paintAll()
            toast(m, ok and "good" or "bad")
        end)
    end) })

    T:CreateSection("Names")
    T:CreateToggle({ Name = "Rename each house", CurrentValue = CONFIG.renameOn,
        Callback = function(v) setCfg("renameOn", v) end })
    T:CreateInput({ Name = "Name template  ({layout} {n} {type})", CurrentValue = CONFIG.renameTemplate,
        PlaceholderText = "{layout} #{n}", RemoveTextAfterFocusLost = false,
        Callback = function(t) setCfg("renameTemplate", tostring(t)) end })
    T:CreateSlider({ Name = "Seconds between renames", Range = { 12, 40 }, Increment = 1, Suffix = " s",
        CurrentValue = CONFIG.renameGap, Callback = function(v) setCfg("renameGap", v) end })
    T:CreateButton({ Name = "Re-check names now", Icon = "rbxassetid://10709790387", Callback = go(function()
        local bad = Renamer.wrong()
        if #bad == 0 then return toast("Every renamed house reads correctly", "good") end
        for _, id in ipairs(bad) do table.insert(Renamer.queue, id) end
        Renamer.kick()
        toast(#bad .. " masked name(s) queued again", "warn")
    end) })

    T:CreateSection("Run")
    T:CreateButton({ Name = "Check my houses (reads them, pastes nothing)", Icon = "rbxassetid://10734943674", Callback = go(function()
        if not State.layout then return toast("Load or clone a layout first", "bad") end
        job("check", function()
            local ok, m = Batch.check()
            toast(m, ok and "good" or "bad")
        end)
    end) })
    T:CreateButton({ Name = "START / RESUME batch", Icon = "rbxassetid://10734923549", Callback = go(function()
        if not State.layout then return toast("Load or clone a layout first", "bad") end
        local est = State.dashEstimate
        if not confirm("batch", est and ("The batch may spend up to $%s"):format(commas(est.total)) or "Start the batch") then
            return
        end
        job("batch", function()
            local ok, m = Batch.run()
            toast("Batch: " .. tostring(m), ok and "good" or "bad")
        end)
    end) })
    T:CreateButton({ Name = "Stop after the current step", Icon = "rbxassetid://10734972621", Callback = go(Actions.stop) })
    T:CreateButton({ Name = "Buy the houses only (no paste)", Icon = "rbxassetid://10734924532", Callback = go(function()
        local price = (type(HouseDB[CONFIG.batchKind]) == "table" and HouseDB[CONFIG.batchKind].cost) or 0
        if not confirm("buyhouses", ("Buy %d %s for $%s"):format(CONFIG.batchCount, Game.houseName(CONFIG.batchKind),
            commas(price * CONFIG.batchCount))) then return end
        job("buy houses", function()
            local ok, m = Batch.buyOnly()
            toast(m, ok and "good" or "bad")
        end)
    end) })
    T:CreateButton({ Name = "Forget batch progress", Icon = "rbxassetid://10747362241", Callback = go(function()
        if not confirm("resetbatch", "The next Start will treat every house as new") then return end
        Batch.reset()
        bline("progress cleared")
        toast("Batch progress cleared", "good")
    end) })
end

do
    local T = newTab("Scanner", "search")
    Set.scan = para(T:CreateParagraph({ Title = "Scanner", Content = "Not scanned yet" }), "Scanner")
    T:CreateSection("Discover houses in this server")
    UI.dScanTypes = T:CreateDropdown({
        Name = "House types", Options = { "All" }, CurrentOption = {}, MultipleOptions = true,
        Callback = function(o)
            Scanner.types = {}
            for _, v in ipairs(allOpts(o)) do Scanner.types[v] = true end
        end,
    })
    T:CreateInput({ Name = "Only houses worth at least ($)", CurrentValue = CONFIG.scanMinValue > 0 and tostring(CONFIG.scanMinValue) or "",
        PlaceholderText = "0", RemoveTextAfterFocusLost = false,
        Callback = function(t)
            local n = tonumber((tostring(t):gsub("[,%s%$]", "")))
            if n then setCfg("scanMinValue", math.max(0, math.floor(n))) end
        end })
    T:CreateToggle({ Name = "Save my scanned house layout automatically", CurrentValue = CONFIG.scanAutoSave,
        Callback = function(v) setCfg("scanAutoSave", v) end })
    T:CreateSlider({ Name = "Pause between houses", Range = { 0, 2 }, Increment = 0.1, Suffix = " s",
        CurrentValue = CONFIG.scanDelay, Callback = function(v) setCfg("scanDelay", v) end })
    local function scan(all)
        job("scan", function()
            Refresh.scanTypes()
            local n = Scanner.run(all)
            UI.maps.scan = {}
            local labels = {}
            for _, s in ipairs(State.scanned) do
                labels[#labels + 1] = s.label
                UI.maps.scan[s.label] = s
            end
            setOptions(UI.dScan, labels, "(nothing matched)")
            okl("scan: %d house(s)", n)
            toast(("Scan done · %d house(s)"):format(n), "good")
        end)
    end
    T:CreateButton({Name="Scan All Houses",Icon="rbxassetid://10734942565",Callback=go(function() scan(true) end)})
    T:CreateButton({Name="Scan with Filters",Icon="rbxassetid://10734942565",Callback=go(function() scan(false) end)})
    T:CreateButton({ Name = "Stop", Icon = "rbxassetid://10734972621", Callback = go(Actions.stop) })

    T:CreateSection("Found")
    UI.dScan = T:CreateDropdown({
        Name = "Found houses (known value first)", Options = { "(scan first)" }, CurrentOption = {}, MultipleOptions = false,
        Callback = function(o) State.pickedScan = UI.maps.scan and UI.maps.scan[firstOpt(o) or ""] end,
    })
    T:CreateButton({ Name = "Load the picked house", Icon = "rbxassetid://10723357933", Callback = go(function()
        local s = State.pickedScan
        if not s then return toast("Pick a found house first", "bad") end
        if not s.layout then return toast("Private layout not available. Import a layout shared by the owner.","warn") end
        Actions.setLayout(s.layout, "cloned")
        toast(("Loaded %s · %d pieces"):format(s.layout.name, #s.layout.items), "good")
    end) })
    T:CreateButton({ Name = "Save the picked house to a file", Icon = "rbxassetid://10734941499", Callback = go(function()
        local s = State.pickedScan
        if not s then return toast("Pick a found house first", "bad") end
        if not s.layout then return toast("Only your own scanned layouts can be saved here.","warn") end
        local ok, e = Store.save(Store.freeName(s.layout.name), s.layout)
        toast(ok and ("Saved " .. s.layout.name) or ("Save failed: " .. tostring(e)), ok and "good" or "bad")
    end) })
    T:CreateButton({ Name = "Visit the picked house  (unlocked doors, or friends)", Icon = "rbxassetid://10723407389", Callback = go(function()
        local s = State.pickedScan
        if not s then return toast("Pick a found house first", "bad") end
        job("visit", function()
            local ok, e = Game.enterHouse(s.owner)
            toast(ok and "You're in" or ("Couldn't get in: " .. tostring(e)), ok and "good" or "bad")
        end)
    end) })
    T:CreateButton({ Name = "Hop to another server", Icon = "rbxassetid://10734949856", Callback = go(function()
        if not confirm("hop", "Leave this server") then return end
        local ok, msg = Game.hop()
        toast(msg, ok and "good" or "bad")
    end) })
end

do
    local T = newTab("Saved", "folder")
    T:CreateSection("How do I add a house file?")
    Set.saved = para(T:CreateParagraph({ Title = "3 steps", Content = fs.canList and
        ("1. Put the .json file in:\n" .. HowTo.path .. "\n   (" .. HowTo.where .. ")" ..
         "\n2. Press \"Refresh my list\" (it also refreshes by itself)." ..
         "\n3. Tick it in \"Saved houses\" below and press \"Load the ticked file(s)\"." ..
         "\nCompatible older saves show up on their own.")
        or (hasFS and "This executor can save houses but can't list files, so saved files won't show here. Use a pastebin link on the Paste tab to load one."
            or "This executor has no file API, so it can't read house files. Use a pastebin link on the Paste tab instead.") }), "3 steps")
    if fs.canList then
        T:CreateButton({ Name = "Show me how (step by step)", Icon = "rbxassetid://10709781717", Callback = function() HowTo.open() end })
        T:CreateButton({ Name = "Copy the folder path", Icon = "rbxassetid://10709798574", Callback = function()
            setclip(HowTo.path)
            toast(HowTo.copied(), HowTo.canCopy and "good" or "warn")
        end })
    end

    T:CreateSection("Save")
    UI.saveName = ""
    T:CreateInput({ Name = "File name", CurrentValue = "", PlaceholderText = "empty = the layout's name",
        RemoveTextAfterFocusLost = false, Callback = function(t) UI.saveName = tostring(t) end })
    T:CreateButton({ Name = "Save the loaded layout", Icon = "rbxassetid://10734941499", Callback = go(function()
        if not State.layout then return toast("Nothing loaded to save", "bad") end
        local name = (UI.saveName or "") ~= "" and UI.saveName or State.layoutName
        local ok, e = Store.save(name, State.layout)
        if not ok then return toast("Save failed: " .. tostring(e), "bad") end
        State.currentSave = name
        okl("saved '%s'", name)
        toast("Saved " .. name .. ".json", "good")
        Refresh.saved()
    end) })

    T:CreateSection("Find saved layouts")
    T:CreateInput({Name="Search saved houses",CurrentValue="",PlaceholderText="Name",RemoveTextAfterFocusLost=false,Callback=go(function(v)
        UI.savedSearch=tostring(v):lower(); Refresh.saved()
    end)})
    T:CreateDropdown({Name="Saved house filter",Options={"All Houses","Favorites","Recently Used"},CurrentOption={"All Houses"},MultipleOptions=false,Callback=go(function(o)
        UI.savedFilter=firstOpt(o) or "All Houses"; Refresh.saved()
    end)})
    T:CreateSection("Load")
    UI.dSaved = T:CreateDropdown({
        Name = "Saved houses (tick several to merge)", Options = { "(loading…)" }, CurrentOption = {},
        MultipleOptions = true, Callback = function(o) UI.sel.saved = allOpts(o) end,
    })
    T:CreateButton({Name="Toggle favorite for selected houses",Icon="rbxassetid://10723346959",Callback=go(function()
        local count=0
        for _,label in ipairs(UI.sel.saved or {}) do
            local e=UI.maps.saved and UI.maps.saved[label]
            if e then CONFIG.savedFavorites[e.path]=not CONFIG.savedFavorites[e.path] or nil; count=count+1 end
        end
        if count==0 then return toast("Select at least one saved house","warn") end
        saveSettings(); Refresh.saved(); toast("Favorites updated","good")
    end)})
    T:CreateButton({ Name = "Refresh my list", Icon = "rbxassetid://10734933222", Callback = go(function() toast(Refresh.saved() .. " house file(s) found", "good") end) })
    T:CreateButton({ Name = "Load the ticked file(s)", Icon = "rbxassetid://10723386277", Callback = go(function()
        local labels = UI.sel.saved or {}
        if #labels == 0 then return toast("Tick at least one", "bad") end
        local merged, kind, tex, loaded, names, lastErr = {}, nil, nil, 0, {}, nil
        for _, label in ipairs(labels) do
            local entry = UI.maps.saved and UI.maps.saved[label]
            local l, e = Store.load(entry or label)
            if l then
                loaded = loaded + 1
                if entry and entry.path then
                    for i=#CONFIG.savedRecent,1,-1 do if CONFIG.savedRecent[i]==entry.path then table.remove(CONFIG.savedRecent,i) end end
                    table.insert(CONFIG.savedRecent,1,entry.path)
                    while #CONFIG.savedRecent>30 do table.remove(CONFIG.savedRecent) end
                    saveSettings()
                end
                names[#names + 1] = l.name
                kind = kind or l.buildingType
                tex = tex or l.textures
                for _, it in ipairs(l.items) do merged[#merged + 1] = it end
            else
                lastErr = e
                errl("load %s: %s", label, tostring(e))
            end
        end
        if loaded == 0 then return toast("Couldn't load it: " .. tostring(lastErr), "bad") end
        Actions.setLayout(Layout.new(table.concat(names, " + "), kind, merged, tex), "loaded")
        State.currentSave = State.layoutName
        toast(("Loaded %s · %d pieces"):format(State.layoutName, #merged), "good")
    end) })
    T:CreateButton({ Name = "Delete the ticked file(s)  (House Cloner saves only)", Icon = "rbxassetid://10747362241", Callback = go(function()
        local labels = UI.sel.saved or {}
        local own = {}
        for _, label in ipairs(labels) do
            local entry = UI.maps.saved and UI.maps.saved[label]
            if entry and entry.own then own[#own + 1] = entry end
        end
        if #own == 0 then return toast("Tick one of House Cloner's own saves (other cloners' files are read-only)", "bad") end
        if not confirm("delsaves", ("Delete %d file(s)"):format(#own)) then return end
        for _, entry in ipairs(own) do Store.delete(entry) end
        Refresh.saved()
        toast("Deleted " .. #own .. " file(s)", "good")
    end) })
    T:CreateButton({ Name = "Copy the loaded layout as JSON", Icon = "rbxassetid://10709812159", Callback = function()
        if not State.layout then return toast("Nothing loaded", "bad") end
        setclip(Store.encode(State.layout))
        toast("JSON copied", "good")
    end })

    T:CreateSection("Pastebin")
    UI.pbKey, UI.pbTitle = "", ""
    T:CreateInput({ Name = "Your pastebin API dev key", CurrentValue = "", PlaceholderText = "api_dev_key",
        RemoveTextAfterFocusLost = false, Callback = function(t) UI.pbKey = tostring(t) end })
    T:CreateInput({ Name = "Paste title", CurrentValue = "", PlaceholderText = "My house",
        RemoveTextAfterFocusLost = false, Callback = function(t) UI.pbTitle = tostring(t) end })
    T:CreateButton({ Name = "Upload the loaded layout", Icon = "rbxassetid://10747366434", Callback = go(function()
        if not State.layout then return toast("Nothing loaded", "bad") end
        local url, e = Store.toPastebin(UI.pbKey, UI.pbTitle, State.layout)
        if not url then errl("upload: %s", tostring(e)) return toast("Upload failed: " .. tostring(e), "bad") end
        setclip(url)
        okl("uploaded: %s", url)
        toast("Uploaded — link copied", "good")
    end) })

    T:CreateSection("Code library")
    UI.codeText, UI.codeName = "", ""
    T:CreateInput({ Name = "Pastebin code or link", CurrentValue = "", PlaceholderText = "4KF2Q9Z1",
        RemoveTextAfterFocusLost = false, Callback = function(t) UI.codeText = tostring(t) end })
    T:CreateInput({ Name = "Save it as", CurrentValue = "", PlaceholderText = "my favourite build",
        RemoveTextAfterFocusLost = false, Callback = function(t) UI.codeName = tostring(t) end })
    T:CreateButton({ Name = "Save code to library", Icon = "rbxassetid://10734924532", Callback = go(function()
        if UI.codeName == "" or UI.codeText == "" then return toast("Need a name and a code", "bad") end
        local ok, code = Store.saveCode(UI.codeName, UI.codeText)
        if not ok then return toast("Save failed: " .. tostring(code), "bad") end
        Refresh.codes()
        toast("Saved code '" .. UI.codeName .. "'", "good")
    end) })
    UI.dCodes = T:CreateDropdown({
        Name = "Saved codes", Options = { "(none saved)" }, CurrentOption = {}, MultipleOptions = false,
        Callback = function(o) UI.sel.code = firstOpt(o) end,
    })
    T:CreateButton({ Name = "Load the picked code", Icon = "rbxassetid://10709810463", Callback = go(function()
        local c = UI.sel.code and UI.sel.code:match("·%s*([%w]+)%s*$")
        if not c then return toast("Pick a saved code first", "bad") end
        Actions.loadText(c)
    end) })
    T:CreateButton({ Name = "Delete the picked code", Icon = "rbxassetid://10747362241", Callback = go(function()
        local n = UI.sel.code and UI.sel.code:match("^(.-)%s+·")
        if not n then return toast("Pick a saved code first", "bad") end
        Store.deleteCode(n)
        UI.sel.code = nil
        Refresh.codes()
        toast("Deleted '" .. n .. "'", "good")
    end) })
end

do
    local T = newTab("Settings", "settings-2")

    T:CreateSection("Look")
    local themes = { "Pink", "Lavender", "Cloud", "Midnight", "Graphite", "Blue", "Green", "Red", "DarkGreen", "DarkRed", "Cyan", "Gold", "Custom" }
    UI.dTheme = T:CreateDropdown({
        Name = "UI colour theme", Options = themes, CurrentOption = { CONFIG.accent }, MultipleOptions = false,
        Callback = function(o)
            local a = firstOpt(o)
            if not table.find(themes, a) or a == CONFIG.accent then return end
            setCfg("accent", a)
            ui(function()
                local theme = pawifyTheme(CONFIG.accent)
                Window.ModifyTheme(theme)
                PasteBox.recolor(theme)
                HowTo.recolor(theme)
            end)
        end,
    })

    T:CreateSection("Custom theme editor")
    do
        local roles={"Background","Surface","Button","Accent","Text","Muted","Stroke"}
        local draft={}
        for i,role in ipairs(roles) do
            local ix=i
            draft[ix]=tostring(CONFIG.customTheme[ix] or "")
            T:CreateInput({Name=role.." hex",CurrentValue=draft[ix],PlaceholderText="RRGGBB",RemoveTextAfterFocusLost=false,Callback=function(v)
                draft[ix]=tostring(v):gsub("^#",""):upper()
            end})
        end
        T:CreateButton({Name="Apply and save custom theme",Icon="rbxassetid://10709782758",Callback=function()
            for i,role in ipairs(roles) do
                if not draft[i]:match("^%x%x%x%x%x%x$") then return toast(role..": enter six hex digits","bad") end
            end
            CONFIG.customTheme=table.clone(draft)
            setCfg("accent","Custom")
            ui(function()
                local theme=pawifyTheme("Custom")
                Window.ModifyTheme(theme); PasteBox.recolor(theme); HowTo.recolor(theme)
                if UI.dTheme then UI.dTheme:Set({"Custom"}) end
            end)
            toast("Custom theme saved","good")
        end})
    end
    T:CreateSection("Performance and size")
    T:CreateToggle({Name="Performance mode",CurrentValue=CONFIG.performanceMode,Callback=function(v)
        setCfg("performanceMode",v); ui(function() Window.ModifyTheme(pawifyTheme(CONFIG.accent)) end)
    end})
    T:CreateToggle({Name="Animated background",CurrentValue=CONFIG.animateBackground,Callback=function(v)
        setCfg("animateBackground",v); ui(function() Window.ModifyTheme(pawifyTheme(CONFIG.accent)) end)
    end})
    T:CreateToggle({Name="Compact window",CurrentValue=CONFIG.compactMode,Callback=function(v)
        setCfg("compactMode",v); ui(function() Window.SetCompact(v) end)
    end})
    T:CreateSection("Paste options")
    T:CreateToggle({ Name = "Store furniture the layout doesn't use", CurrentValue = CONFIG.clearLeftovers,
        Callback = function(v) setCfg("clearLeftovers", v) end })
    T:CreateToggle({ Name = "Reuse pieces already in the house (free)", CurrentValue = CONFIG.reuseExisting,
        Callback = function(v) setCfg("reuseExisting", v) end })
    T:CreateToggle({ Name = "Copy wall and floor textures", CurrentValue = CONFIG.applyTextures,
        Callback = function(v) setCfg("applyTextures", v) end })
    T:CreateToggle({ Name = "Spend event currency (candy, gingerbread, skulls)", CurrentValue = CONFIG.spendEventCurrency,
        Callback = function(v) setCfg("spendEventCurrency", v) end })
    T:CreateToggle({ Name = "Over budget: buy what fits instead of refusing", CurrentValue = CONFIG.trimToBudget,
        Callback = function(v) setCfg("trimToBudget", v) end })
    T:CreateToggle({ Name = "Check every piece after pasting (and fix)", CurrentValue = CONFIG.verifyAfterPaste,
        Callback = function(v) setCfg("verifyAfterPaste", v) end })
    T:CreateInput({
        Name = "Always keep at least ($)", CurrentValue = CONFIG.keepBucks > 0 and tostring(CONFIG.keepBucks) or "",
        PlaceholderText = "0", RemoveTextAfterFocusLost = false,
        Callback = function(t)
            local n = tonumber((tostring(t):gsub("[,%s%$]", "")))
            if n and n >= 0 then setCfg("keepBucks", math.floor(n)) end
        end,
    })

    T:CreateSection("Waits")
    T:CreateSlider({ Name = "Wait for a house subscription", Range = { 1, 8 }, Increment = 0.5, Suffix = " s",
        CurrentValue = CONFIG.subscribeWait, Callback = function(v) setCfg("subscribeWait", v) end })
    T:CreateSlider({ Name = "Give up walking into a house after", Range = { 10, 60 }, Increment = 1, Suffix = " s",
        CurrentValue = CONFIG.enterWait, Callback = function(v) setCfg("enterWait", v) end })
    T:CreateSlider({ Name = "Most pieces in a ghost preview", Range = { 50, 1500 }, Increment = 50, Suffix = "",
        CurrentValue = CONFIG.previewCap, Callback = function(v) setCfg("previewCap", math.floor(v)) end })

    T:CreateSection("Session")
    T:CreateToggle({ Name = "Anti-AFK (needs getconnections)", CurrentValue = CONFIG.antiAfk,
        Callback = function(v) setCfg("antiAfk", v) ; setAntiAfk(v) end })

    T:CreateSection("Discord webhook")
    T:CreateToggle({ Name = "Post batch progress", CurrentValue = CONFIG.webhookOn,
        Callback = function(v) setCfg("webhookOn", v) end })
    T:CreateInput({ Name = "Webhook URL", CurrentValue = CONFIG.webhookUrl,
        PlaceholderText = "https://discord.com/api/webhooks/…", RemoveTextAfterFocusLost = false,
        Callback = function(t) setCfg("webhookUrl", (tostring(t):gsub("%s+", ""))) end })
    T:CreateButton({ Name = "Send a test message", Icon = "rbxassetid://10734943902", Callback = go(function()
        if not httpRequest then return toast("This executor has no http request function", "bad") end
        if not tostring(CONFIG.webhookUrl):match("^https://") then return toast("Set a webhook URL first", "bad") end
        local was = CONFIG.webhookOn
        CONFIG.webhookOn = true
        webhook("Pawify house cloner — test message")
        CONFIG.webhookOn = was
        toast("Sent", "good")
    end) })

    T:CreateSection("Diagnostics")
    Set.caps = para(T:CreateParagraph({ Title = "Executor", Content = "checking…" }), "Executor")
    T:CreateButton({ Name = "Check the Adopt Me remotes", Icon = "rbxassetid://10709752035", Callback = go(function()
        local missing, total = {}, 0
        for key, name in pairs(REMOTES) do
            total = total + 1
            if not R[key] then missing[#missing + 1] = name end
        end
        if #missing == 0 then
            okl("all %d housing remotes present", total)
            toast("All " .. total .. " housing remotes found", "good")
        else
            errl("missing remotes: %s", table.concat(missing, ", "))
            toast("Missing: " .. table.concat(missing, ", "), "bad")
        end
    end) })
    T:CreateButton({ Name = "Dump the last BuyFurnitures reply to the log", Icon = "rbxassetid://10723367380", Callback = go(function()
        if State.lastBuy == nil then return toast("Nothing bought yet this session", "bad") end
        local ok, s = pcall(function() return HttpService:JSONEncode(State.lastBuy) end)
        info("last buy reply: %s", ok and s:sub(1, 900) or typeof(State.lastBuy))
        toast("Written to the log below", "good")
    end) })
    Set.log = para(T:CreateParagraph({ Title = "Log", Content = "—" }), "Log")
    T:CreateButton({ Name = "Copy the whole log", Icon = "rbxassetid://10709812159", Callback = function()
        setclip(table.concat(Log, "\n"))
        toast("Log copied", "good")
    end })
    T:CreateButton({ Name = "Copy the last fetched paste (for broken imports)", Icon = "rbxassetid://10709812159", Callback = function()
        if not State.lastFetch then return toast("Nothing fetched yet", "bad") end
        setclip(State.lastFetch)
        toast(("Copied %s characters"):format(commas(#State.lastFetch)), "good")
    end })
end

function Refresh.players()
    local labels, map = {}, {}
    for _, e in ipairs(Game.exteriors()) do
        if e.player ~= LP then
            local okL, locked = pcall(ClientData.get_server, e.player, "door_locked")
            local label = ("%s · %s%s"):format(tostring(e.player_name), Game.houseName(e.building_type),
                (okL and locked == true) and "  🔒" or "")
            labels[#labels + 1] = label
            map[label] = e
        end
    end
    UI.maps.player, UI.sel.player = map, nil
    setOptions(UI.dPlayer, labels, "(nobody else has a house out)")
    return #labels
end

function Refresh.mine()
    local labels, map, tLabels, tMap = {}, {}, {}, {}
    for _, h in ipairs(Game.houses()) do
        local base = ("#%s · %s · %s"):format(tostring(h.house_id), tostring(h.name), Game.houseName(h.building_type))
        local label = base .. (h.active and "  (active)" or "")
        labels[#labels + 1] = label
        map[label] = h.house_id
        tLabels[#tLabels + 1] = base
        tMap[base] = h.house_id
    end
    UI.maps.mine, UI.sel.mine = map, nil
    UI.maps.target, UI.sel.target = tMap, nil
    setOptions(UI.dMine, labels, "(you don't own a house)")
    setOptions(UI.dTarget, tLabels, "(you don't own a house)")
    return #labels
end

function Refresh.kinds()
    local labels, map, pick = {}, {}, nil
    for _, t in ipairs(Game.houseTypes()) do
        local label = ("%s — $%s"):format(t.name, commas(t.cost))
        labels[#labels + 1] = label
        map[label] = t.kind
        if t.kind == CONFIG.batchKind then pick = label end
    end
    UI.maps.kind = map
    setOptions(UI.dKind, labels, "(no houses for sale)")
    if pick then ui(function() pcall(function() UI.dKind:Set({ pick }) end) end) end
    return #labels
end

function Refresh.scanTypes()
    local seen, list = {}, { "All" }
    for _, e in ipairs(Game.exteriors()) do
        if e.building_type and not seen[e.building_type] then
            seen[e.building_type] = true
            list[#list + 1] = e.building_type
        end
    end
    setOptions(UI.dScanTypes, list)
end

function Refresh.saved()
    local labels, map, allLabels = {}, {}, {}
    local entries=Store.list()
    State.savedCount=fs.canList and #entries or nil
    local recent={}
    for i,path in ipairs(CONFIG.savedRecent) do recent[path]=i end
    for _,entry in ipairs(entries) do allLabels[#allLabels+1]=entry.label end
    if UI.savedFilter=="Recently Used" then table.sort(entries,function(a,b) return (recent[a.path] or math.huge)<(recent[b.path] or math.huge) end) end
    for _,entry in ipairs(entries) do
        local included=(UI.savedFilter~="Favorites" or CONFIG.savedFavorites[entry.path]) and (UI.savedFilter~="Recently Used" or recent[entry.path])
        if included and entry.label:lower():find(UI.savedSearch or "",1,true) then
            labels[#labels+1]=entry.label
            map[entry.label]=entry
        end
    end
    local old, keep = UI.sel.saved or {}, {}
    for _, l in ipairs(old) do if map[l] then keep[#keep + 1] = l end end
    UI.maps.saved, UI.sel.saved = map, keep
    UI.savedSig = table.concat(allLabels, "\n")
    if not UI.dSaved then return #labels end
    setOptions(UI.dSaved, labels, fs.canList and "(no matching saves)" or "(can't list files)")
    if #keep ~= #old then ui(function() pcall(function() UI.dSaved:Set(keep) end) end) end
    return #labels
end

function Refresh.codes()
    local labels = Store.codeLabels()
    setOptions(UI.dCodes, labels, "(none saved)")
    return #labels
end

function Refresh.contents()
    local l = State.layout
    UI.maps.contents, UI.sel.contents = {}, {}
    if not l then
        setOptions(UI.dContents, {}, "(no layout)")
        Set.contents("—")
        return
    end
    local labels = {}
    local rows = Layout.contents(l)
    for _, e in ipairs(rows) do
        local tag = (e.class ~= "buy") and ("  [" .. e.class .. "]") or ""
        local label = ("%s ×%d · $%s%s"):format(e.name, e.count, commas(e.total), tag)
        labels[#labels + 1] = label
        UI.maps.contents[label] = e.id
    end
    setOptions(UI.dContents, labels, "(empty layout)")
    local value, blocked = Layout.value(l)
    Set.contents(("%d pieces in %d kinds · $%s to buy everything%s"):format(#l.items, #rows, commas(value),
        blocked > 0 and (" · " .. blocked .. " not buyable") or ""))
end

_G.HCV3.stage = "collector"

local dash = {}
local collecting, lastCollectErr = false, nil

local function refreshHouseStats()
    local hi = Game.interior()
    if not (hi and hi.house_id and Game.insideHouseOf(LP, hi.house_id)) then
        State.houseStats = nil
        return
    end
    local items = Game.read(hi.house_id, LP)
    if not items then return end
    local defaults, value = 0, 0
    for _, it in ipairs(items) do
        if it.wasDefault then defaults = defaults + 1 end
        local class, cost = Rules.classify(it.id)
        if class == "buy" then value = value + (cost or 0) end
    end
    State.houseStats = { houseId = hi.house_id, items = items, count = #items, defaults = defaults, value = value }
end

local function collect()
    local d = {}
    local money = Game.money()
    local keep = tonumber(CONFIG.keepBucks) or 0
    local storage = Game.storage()
    local stored = 0
    for _, n in pairs(storage) do stored = stored + n end
    local houses = Game.houses()
    d.acct = ("%s · $%s · %d house(s) · %d piece(s) in storage"):format(LP.Name, commas(money), #houses, stored)
    d.dashboard=("Bucks: $%s · Owned houses: %d\nSaved layouts: %s · In storage: %d"):format(commas(money),#houses,State.savedCount and tostring(State.savedCount) or "unknown",stored)

    local hi = Game.interior()
    local loc = Game.location()
    local inHouse = loc and loc.destination_id == "housing" and hi and hi.player and hi.house_id
    if inHouse and hi.player ~= LP then lastSubscribed = hi.player end
    local mine = inHouse and hi.player == LP
    local st = State.houseStats
    local fresh = mine and st and st.houseId == hi.house_id

    local where, pieces
    if inHouse then
        local h = mine and Game.house(hi.house_id)
        where = ("In %s · %s%s · #%s"):format(
            mine and "your house" or (tostring(hi.player.Name) .. "'s house"),
            Game.houseName(hi.building_type),
            (h and h.name) and ("  \"" .. tostring(h.name) .. "\"") or "",
            tostring(hi.house_id))
        if fresh then
            pieces = ("%d pieces (%d came with the house) · worth $%s · limit %s"):format(
                st.count, st.defaults, commas(st.value), tostring(hi.max_furniture or "?"))
        elseif mine then
            pieces = "Counting the pieces…"
        else
            pieces = "Clone this house to copy it"
        end
    else
        local a = Game.activeHouse()
        where = a and ("Outside · active house #%s  \"%s\" · %s"):format(
            tostring(a.house_id), tostring(a.name), Game.houseName(a.building_type)) or "You don't own a house yet"
        pieces = "Walk into your house to paste"
    end
    d.where = d.acct .. "\n" .. where .. "\n" .. pieces

    local L = State.layout
    if L then
        local value, blocked = Layout.value(L)
        d.dashboard=d.dashboard..("\nLoaded: %s · %d pieces · catalogue value $%s"):format(State.layoutName,#L.items,commas(value))
        d.layout = ("%s\n%d pieces · $%s to buy it all%s%s"):format(State.layoutName, #L.items, commas(value),
            blocked > 0 and (" · " .. blocked .. " not buyable") or "",
            L.buildingType and (" · from a " .. Game.houseName(L.buildingType)) or "")
        local p = Plan.build(L, fresh and st.items or nil, storage, money, fresh and hi.textures or nil)
        if fresh then Plan.fit(p, hi.max_furniture) end
        State.dashPlan = p
        d.dashboard=d.dashboard.."\nEstimated paste cost: $"..commas(p.spend)
        d.plan = (fresh and "In this house: " or "Into an empty house: ") .. Plan.describe(p) .. "\n" ..
            (p.affordable and ("You'll have $" .. commas(p.after) .. " left")
                or ("SHORT by $" .. commas(keep - p.after))) ..
            (#p.skipped > 0 and ("\nSkipped: " .. Plan.skipReasons(p)) or "")
        local count = math.floor(CONFIG.batchCount)
        local est = Batch.estimate(L, CONFIG.batchKind, count)
        State.dashEstimate = est
        d.estimate = ("%d × %s — %d to buy at $%s each\nup to $%s of furniture per house\nup to $%s in total · you have $%s"):format(
            count, Game.houseName(CONFIG.batchKind), est.toBuy, commas(est.price), commas(est.per),
            commas(est.total), commas(money))
    else
        d.layout = "None — open the paste box, clone a house, or load a save"
        d.plan = "—"
        d.estimate = "Load a layout first"
        State.dashPlan, State.dashEstimate = nil, nil
    end
    return d
end

local function bar(frac)
    local n = math.clamp(math.floor(frac * 12 + 0.5), 0, 12)
    return string.rep("▰", n) .. string.rep("▱", 12 - n)
end

local accum, ticks = 0, 0
track(RunService.Heartbeat:Connect(function(dt)
    if #uiQueue > 0 then
        local q = uiQueue
        uiQueue = {}
        for _, fn in ipairs(q) do pcall(fn) end
    end
    for _ = 1, math.min(#uiSlow, 20) do
        pcall(table.remove(uiSlow, 1))
    end

    accum = accum + dt
    if accum < 0.5 then return end
    accum = 0
    ticks = ticks + 1

    local pr = State.progress
    if State.running then
        local line = tostring(State.busy) .. " · " .. tostring(pr.phase)
        if (pr.total or 0) > 0 then
            local done = math.min(pr.done, pr.total)
            line = line .. "\n" .. bar(done / pr.total) .. ("  %d / %d"):format(done, pr.total)
        end
        Set.now(line)
    else
        Set.now("Idle — " .. tostring(dash.acct or LP.Name))
    end
    if dash.dashboard then Set.dashboard(dash.dashboard) end
    Set.dashboardTask(State.running and (tostring(State.busy).." · "..tostring(pr.phase).." · "..tostring(pr.done or 0).." / "..tostring(pr.total or 0)) or "Idle")
    Set.backup((CONFIG.autoBackup and "Enabled" or "Disabled").."\n"..(State.backupStatus or (CONFIG.lastBackup~="" and CONFIG.lastBackup or "No backup yet")))
    Set.summary(State.lastPasteReport or "No paste recorded yet")
    if State.validationDirty then State.validationDirty=false; Set.validation("Layout changed — press Validate loaded layout.") end
    if dash.layout then Set.layout(dash.layout) end
    if dash.plan then Set.plan(dash.plan) end
    if dash.where then Set.where(dash.where) end
    if dash.estimate then Set.estimate(dash.estimate) end
    Set.scan(tostring(State.scanStatus))

    if State.batchDirty then
        State.batchDirty = false
        Set.batch(#State.batchLines > 0 and table.concat(State.batchLines, "\n") or "Nothing yet")
    end
    if State.boardDirty then
        State.boardDirty = false
        Set.board(Batch.boardText())
    end
    if logDirty then
        logDirty = false
        local slice = {}
        for i = math.max(1, #Log - 14), #Log do slice[#slice + 1] = Log[i] end
        Set.log(#slice > 0 and table.concat(slice, "\n") or "—")
    end

    if ticks % (CONFIG.performanceMode and 12 or 4) == 0 and not collecting then
        collecting = true
        task.spawn(function()
            local ok, res = pcall(collect)
            if ok and type(res) == "table" then
                dash = res
            elseif not ok and tostring(res) ~= lastCollectErr then
                lastCollectErr = tostring(res)
                errl("dashboard: %s", lastCollectErr)
            end
            collecting = false
        end)
    end
    if ticks % (CONFIG.performanceMode and 60 or 30) == 0 and not State.running then
        task.spawn(function() pcall(refreshHouseStats) end)
    end
    if ticks % (CONFIG.performanceMode and 30 or 10) == 5 and fs.canList and not UI.savedChecking then
        UI.savedChecking = true
        task.spawn(function()
            local ok, list = pcall(Store.list)
            if ok then
                local t = {}
                for _, e in ipairs(list) do t[#t + 1] = e.label end
                if table.concat(t, "\n") ~= UI.savedSig then pcall(Refresh.saved) end
            end
            UI.savedChecking = false
        end)
    end
end))

track(UIS.InputBegan:Connect(function(i, gpe)
    if gpe then return end
    if not (UIS:IsKeyDown(Enum.KeyCode.LeftControl) and
            (UIS:IsKeyDown(Enum.KeyCode.LeftShift) or UIS:IsKeyDown(Enum.KeyCode.RightShift))) then
        return
    end
    local k, act = i.KeyCode, nil
    if k == Enum.KeyCode.P then act = function() Actions.paste(nil, "instant") end
    elseif k == Enum.KeyCode.F then act = function() Actions.paste(nil, "fix") end
    elseif k == Enum.KeyCode.C then act = Actions.cloneHere
    elseif k == Enum.KeyCode.V then act = Actions.previewToggle
    elseif k == Enum.KeyCode.B then act = PasteBox.open
    elseif k == Enum.KeyCode.Z then act = function() Actions.undo(false) end
    elseif k == Enum.KeyCode.S then act = Actions.stop end
    if act then
        task.spawn(function()
            local ok, e = pcall(act)
            if not ok then errl("hotkey: %s", tostring(e)) end
        end)
    end
end))

_G.HCV3.stage = "init"

_G.HouseClonerKill = function()
    State.stopFlag = true
    for _, c in ipairs(UI.conns) do pcall(function() c:Disconnect() end) end
    pcall(function() Window:Destroy() end)
    pcall(function() UI.box:Destroy() end)
    pcall(function() UI.howto:Destroy() end)
    local stray = workspace:FindFirstChild("HouseClonerPreview")
    if stray then pcall(function() stray:Destroy() end) end
end

_G.HCV3.api = {
    Game = Game, Rules = Rules, Plan = Plan, Paste = Paste, Txn = Txn, Store = Store, Layout = Layout,
    Preview = Preview, Renamer = Renamer, Batch = Batch, Scanner = Scanner, Actions = Actions,
    State = State, CONFIG = CONFIG, Log = Log, UI = UI, PasteBox = PasteBox,
}

Store.ensure()

task.spawn(function()
    Set.caps(("file API %s · http %s · getconnections %s · loadstring %s"):format(
        hasFS and "yes" or "NO", httpRequest and "yes" or "NO",
        typeof(getconns) == "function" and "yes" or "NO", loadstring and "yes" or "NO"))
    for _, name in ipairs({ "kinds", "players", "mine", "scanTypes", "saved", "codes", "contents" }) do
        local ok, e = pcall(Refresh[name])
        if not ok then errl("init %s: %s", name, tostring(e)) end
    end
    if CONFIG.antiAfk then setAntiAfk(true) end
    pcall(refreshHouseStats)
    local ok, res = pcall(collect)
    if ok then dash = res end
    local n = 0
    for _ in pairs(FurnitureDB) do n = n + 1 end
    okl("Pawify house cloner ready — %d house(s), %d furniture kinds", #Game.houses(), n)
    info("Hide UI / Open UI or K · LeftCtrl+Shift: P paste, F fix, C clone, V preview, B paste box, Z undo, S stop")
    toast("House cloner ready — Hide UI / Open UI or K", "good")
end)

_G.HCV3.stage = "ready"
