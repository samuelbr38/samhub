do
    local h = _G.__PawifyPetFarm
    if type(h)=="table" and type(h.destroy)=="function" then pcall(h.destroy) end
end
local SESSION = { dead = false, conns = {} }
local function alive() return not SESSION.dead end
local function track(conn) SESSION.conns[#SESSION.conns + 1] = conn return conn end

local Players           = game:GetService("Players")
local RS                = game:GetService("ReplicatedStorage")
local RunService        = game:GetService("RunService")
local Workspace         = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local LP                = Players.LocalPlayer

local C = {
    BabyFarm = false, PetFarm = false, HatchEggs = false, HomeTasks = true, SaveSettings = true,
    FarmKinds = {}, TpPause = true,
    AutoPen = false, PenClaim = true, PenEggs = false, PenPriority = {}, PenExclude = {},
    Potion = false, PotionTypes = { "Age-Up Potion", "Tiny Age Potion" }, PotionOnly = "All pets",
    PotionTarget = "Farm pet", PotionKinds = {},
    Neon = false, Mega = false, NeonKinds = {},
    ReleaseAuto = false, ReleaseBy = "Rarity", ReleaseRarities = {}, ReleaseKinds = {},
    ReleaseVersions = { "Regular" }, ReleaseAges = {}, ReleaseKeep = 0, ReleaseKeepFR = true,
    PayTo = "", PayAmount = 0, PayAuto = false, PayKeep = 0,
    TradeTo = "", TradeKind = nil, TradeVersion = "Any", TradePer = 1, TradeTimes = 1, TradeOff = false,

    NoPopups = true, PrefBuy = false, PrefMax = 250,
    HidePlayers = true,
    ShopCategory = "All", ShopSearch = "", ShopItem = nil, ShopAmount = 1,
    ShopAuto = false, ShopMax = false, KeepBucks = 0,
    ShopSort = "Cheapest first", ShopAffordable = false,
    BuyEgg = nil, AutoBuyEggs = false,
    PetCount = "2 pets", Pet1 = "Auto", Pet2 = "Auto",
    PetOrder = "Youngest first", PetKind = "Any", PetVersion = "Any pet", StickyPet = true,
    WhenGrown = "Keep farming it (bucks)", PriorityTypes = {},
    PetFood = "Food items first", HatchList = {}, HatchCount = 0,
    Delay = 0.25, AutoBuyFood = false, Skip = {}, TaskFloor = true, AntiAFK = true,
    Glide = false, GlideSpeed = 160, AutoRejoin = false, AutoReconnect = false,
    BucksPotion = false, AgingPotion = false,
}

local AGE_NAME = { "Newborn", "Junior", "Pre-Teen", "Teen", "Post-Teen", "Full Grown" }
local RARITY_RANK = { common = 1, uncommon = 2, rare = 3, ultra_rare = 4, legendary = 5 }

local POTIONS = {
    { id = "pet_age_potion",                    label = "Age-Up Potion",        kind = "age" },
    { id = "tiny_pet_age_potion",               label = "Tiny Age Potion",      kind = "age" },
    { id = "super_age_potion",                  label = "Super Age-Up Potion",  kind = "age", rareOnly = true },
    { id = "pet_bonus_bucks_potion",            label = "Bonus Bucks Potion",   kind = "boost", flag = "bucks" },
    { id = "pet_bonus_aging_potion",            label = "Bonus Aging Potion",   kind = "boost", flag = "aging" },
    { id = "pet_instant_hatch_potion",          label = "Instant Hatch Potion", kind = "egg" },
    { id = "pet_flying_potion",                 label = "Fly-A-Pet Potion",     kind = "fly" },
    { id = "pet_riding_potion",                 label = "Ride-A-Pet Potion",    kind = "ride" },
}

local ORDER = {
    "mystery", "hungry", "thirsty", "sick", "sleepy", "dirty", "toilet", "play", "walk", "ride",
    "pet_me", "school", "pizza_party", "salon", "cat_cafe", "beach_party", "bored", "camping",
}
local RANK = {}
for i, k in ipairs(ORDER) do RANK[k] = i end

local UNSUPPORTED = {
    at_work = "a themed-event job, no place to do it",
    party_zone = "admin event only",
}

local AREA = {
    school      = { dest = "School",    room = { sleepy = true, hungry = true, thirsty = true } },
    salon       = { dest = "Salon",     room = { sleepy = true, hungry = true, thirsty = true } },
    pizza_party = { dest = "PizzaShop", room = { hungry = true, thirsty = true } },
    cat_cafe    = { dest = "CatCafe",   room = { sleepy = true, hungry = true, thirsty = true } },
    beach_party = { dest = "MainMap", anchor = "beach" },
    bored       = { dest = "MainMap", anchor = "bored" },
    camping     = { dest = "MainMap", anchor = "camp", room = { sleepy = true } },
}
local ANCHOR_PATH = {
    beach = { "Beach", "BeachPartyAilmentTarget" },
    bored = { "Park", "BoredAilmentTarget" },
    camp  = { "Campsite", "CampsiteOrigin" },
}
local ANCHOR_FALLBACK = {
    beach = Vector3.new(-670.98, 34.04, -1413.08),
    bored = Vector3.new(-401.63, 27.92, -1760.05),
    camp  = Vector3.new(-18.44, 33.79, -1046.01),
}

local PLACES = {
    sleepy  = { "Nursery", "MainMap", "housing" },
    dirty   = { "housing" },
    toilet  = { "MainMap", "Neighborhood", "housing" },
    sick    = { "Hospital" },
    hungry  = { "PetShop", "Nursery", "CatCafe", "PizzaShop" },
    thirsty = { "PetShop", "Nursery", "CatCafe", "PizzaShop" },
}

local HOME_KIND = {
    hungry  = { kind = "ailments_refresh_2024_cheap_food_bowl",  name = "Cheap Food Bowl",  petsOnly = true },
    thirsty = { kind = "ailments_refresh_2024_cheap_water_bowl", name = "Cheap Water Bowl", petsOnly = true },
    sleepy  = { kind = "basiccrib",                             name = "Basic Crib" },
    dirty   = { kind = "cheapbathtub",                          name = "Cheap Bathtub" },
    toilet  = { kind = "ailments_refresh_2024_litter_box",      name = "Litter Box",       petsOnly = true },
}

local FLOOR_GRAY = Color3.fromRGB(118, 120, 126)
local FLOOR_TILE = 2048
local FLOOR_GRID = 5
local FLOOR_TOP  = 90
local MAP_CENTER = Vector3.new(-1260, 0, -1545)

local uiQueue = {}
local function ui(fn) uiQueue[#uiQueue + 1] = fn end
track(RunService.Heartbeat:Connect(function()
    if #uiQueue == 0 then return end
    local batch = uiQueue
    uiQueue = {}
    for _, fn in ipairs(batch) do pcall(fn) end
end))

local S = { status = "Loading…", babyDone = 0, petDone = 0, potions = 0, neons = 0, megas = 0,
            bought = 0, eggsBought = 0, hatched = 0, released = 0, paid = 0, log = {}, ageUps = 0, grown = 0,
            start = os.clock() }
_G.PawifyPetFarmState = S

local function log(msg)
    msg = os.date("%H:%M:%S ") .. tostring(msg)
    table.insert(S.log, 1, msg)
    if #S.log > 120 then table.remove(S.log) end
end
local function setStatus(msg)
    if msg ~= S.status then S.statusAt = os.clock() end
    S.status = msg
end
local function num(text) return math.max(0, math.floor(tonumber(text) or 0)) end

local Lock = { held = false }
function Lock:run(fn)
    while self.held and alive() do task.wait(0.2) end
    if not alive() then return false end
    self.held = true
    self.byWorker = false
    local ok, err = pcall(fn)
    self.held = false
    if not ok then log("error: " .. tostring(err)) end
    return ok
end

local Baby, Farm, Eggs, Potion, Neon, Shop, Floor, Kinds, PetList, Home
local Popups, Pref, Crowd, Saver, Release, License, Pay, Trade
local UI = {flags={}, recent={}, paused=false, profileName="", budget=0, reservedBucks=0, favorites={}, protectedPets={}, petMarksReady=false}
local Booted = {ready=false}
local UIS = game:GetService("UserInputService")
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
    function pawifyTheme(name)
        local colors = presets[name] or presets.Midnight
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
            ToggleKnobOff=c.Muted, DropdownHighlight=c.Button, LiveAnimation=false,
        }
    end
    local palette=pawifyTheme("Midnight")
    local prefs={privacy=false,transparency=0,reduced=false,compact=false,sounds=false,remember=false,last="Dashboard",favorites={},recent={},recentFeatures={},notices={},accent=nil,basePalette=palette,ready=false}
    local rf=loadLocalRayfield():CreateWindow({name="Pawify Pet Farm", subtitle="ItsWhiteSpray on discord",
        profile="@" .. LP.Name,theme=rayTheme(palette),sidebarLayout=true,locale="en",
        showName="Open UI",showIconOnly=true,configuration={autoSave=false,autoLoad=false}})
    rf.settings.welcomeToast=false
    local tabs={}
    local tabOrder={Dashboard=1,Farm=2,Pets=3,Shop=4,Rewards=5,Event=6,Transfer=7,Teleport=8,Discord=9,Tools=10,Configs=11,Settings=12,Support=13,Favorites=14}
    local tabIcons={
        Dashboard="rbxassetid://10723424646",
        Farm="rbxassetid://10723345518",
        Pets="rbxassetid://16898613699",
        Shop="rbxassetid://10734952479",
        Rewards="rbxassetid://10723396402",
        Event="rbxassetid://10709789505",
        Transfer="rbxassetid://10709768019",
        Teleport="rbxassetid://10734886004",
        Discord="rbxassetid://10734888000",
        Tools="rbxassetid://10747383470",
        Configs="rbxassetid://10723387563",
        Settings="rbxassetid://10734950309",
        Support="rbxassetid://10734951367",
        Favorites="rbxassetid://10723396402",
    }
    local host=LP:WaitForChild("PlayerGui")
    local previous=host:FindFirstChild("PawifyRayfieldOverlay")
    if previous then previous:Destroy() end
    local overlay=Instance.new("ScreenGui")
    overlay.Name="PawifyRayfieldOverlay"; overlay.ResetOnSpawn=false; overlay.DisplayOrder=100000; overlay.Parent=host
    local mini=Instance.new("TextLabel")
    mini.Name="MiniDashboard"; mini.Size=UDim2.fromOffset(255,60); mini.Position=UDim2.new(0,8,1,-72)
    mini.BackgroundColor3=palette.Surface; mini.TextColor3=palette.Text; mini.TextWrapped=true
    mini.Font=Enum.Font.BuilderSansMedium; mini.TextSize=12; mini.Visible=false; mini.Parent=overlay
    Instance.new("UICorner",mini).CornerRadius=UDim.new(0,10)
    local perf=Instance.new("Frame")
    perf.Name="Performance"; perf.Size=UDim2.fromScale(1,1); perf.BackgroundColor3=Color3.new(0,0,0); perf.Visible=false; perf.Parent=overlay
    local perfText=Instance.new("TextLabel")
    perfText.BackgroundTransparency=1; perfText.TextColor3=Color3.new(1,1,1); perfText.Text="Pawify Pet Farm"
    perfText.TextWrapped=true; perfText.TextSize=18; perfText.Size=UDim2.fromScale(.8,.4); perfText.Position=UDim2.fromScale(.1,.2); perfText.Parent=perf
    local perfExit=Instance.new("TextButton")
    perfExit.Text="Restore display"; perfExit.Size=UDim2.fromOffset(180,44); perfExit.AnchorPoint=Vector2.new(.5,.5)
    perfExit.Position=UDim2.fromScale(.5,.75); perfExit.BackgroundColor3=palette.Accent; perfExit.TextColor3=palette.White
    perfExit.TextSize=14; perfExit.Parent=perf; Instance.new("UICorner",perfExit).CornerRadius=UDim.new(0,8)
    local renderingChanged=false
    local function invoke(fn,...)
        if not fn or not alive() then return end
        local ok,err=pcall(fn,...)
        if not ok then log("Rayfield UI callback: "..tostring(err)); if not rf.unloaded then Window:Notify({Title="Action unavailable",Content="This control could not finish. See Support > Recent activity log.",Duration=4}) end end
    end
    function Window:Notify(o)
        if rf.unloaded then return end
        local title=tostring(o.Title or "Pawify")
        local content=tostring(o.Content or "")
        if prefs.privacy then title="Pawify notification"; content="Details hidden by Privacy Mode." end
        table.insert(prefs.notices,1,os.date("%H:%M:%S").." · "..title.." — "..content:sub(1,240))
        if #prefs.notices>30 then table.remove(prefs.notices) end
        if prefs.noticeView then prefs.noticeView:Set({Title="Recent notifications",Content=table.concat(prefs.notices,"\n")}) end
        rf:Notify({title=title,content=content,duration=o.Duration or 4})
        if prefs.sounds and prefs.sound then pcall(function() prefs.sound:Stop(); prefs.sound:Play() end) end
    end
    function Window:IsVisible() return not rf.unloaded and not rf.hidden end
    function Window:SetVisible(v) if rf.unloaded then return end; if v then rf:Show() else rf:Hide() end end
    function Window.ModifyTheme(c)
        prefs.basePalette=c
        c=table.clone(c)
        if prefs.accent then c.Accent=prefs.accent; local a=c.Accent; c.White=(.299*a.R+.587*a.G+.114*a.B)>.58 and Color3.new(0,0,0) or Color3.new(1,1,1) end
        palette=c; rf:ChangeTheme(rayTheme(c)); mini.BackgroundColor3=c.Surface; mini.TextColor3=c.Text
        perfExit.BackgroundColor3=c.Accent; perfExit.TextColor3=c.White
    end
    function Window:SetLanguage(v) UI.language=v=="Deutsch" and "Deutsch" or "English"; rf:SetLocale(UI.language=="Deutsch" and "de" or "en") end
    local german={Farm="Farm",Pets="Haustiere",Shop="Shop",Dashboard="Übersicht",Rewards="Belohnungen",Tools="Werkzeuge",Configs="Profile",Settings="Einstellungen",Support="Hilfe",["Hide UI"]="Menü ausblenden",["Auto Farm Baby"]="Baby automatisch pflegen",["Auto Farm Pet"]="Haustier automatisch pflegen",["Hatch Eggs"]="Eier ausbrüten",["Search pets"]="Haustiere suchen",["UI colour"]="Menüfarbe",["Copy Problem Report"]="Fehlerbericht kopieren",["Save named config"]="Profil speichern",["Load named config"]="Profil laden",["Saved configs"]="Gespeicherte Profile"}
    german["Baby Farm"]=german["Auto Farm Baby"]; german["Pet Farm"]=german["Auto Farm Pet"]; german["Color Theme"]=german["UI colour"]
    rf:RegisterTranslations({de=german})
    function Window:MiniStats(value) mini.Text=prefs.privacy and "Pawify · Privacy Mode" or tostring(value or ""); mini.Visible=UI.miniEnabled==true and not self:IsVisible() and not perf.Visible end
    function Window:PerformanceStats(value) if perf.Visible then perfText.Text=prefs.privacy and "Pawify · Privacy Mode" or tostring(value) end end
    function Window:SetPerformance(on)
        if on and not perf.Visible then
            renderingChanged=pcall(function() RunService:Set3dRenderingEnabled(false) end)
            if not renderingChanged then self:Notify({Title="Performance mode",Content="3D rendering control unavailable. Overlay only."}) end
            perf.Visible=true; mini.Visible=false
        elseif not on then
            if renderingChanged then pcall(function() RunService:Set3dRenderingEnabled(true) end) end
            renderingChanged=false; perf.Visible=false; self:MiniStats(mini.Text)
        end
    end
    track(perfExit.Activated:Connect(function() if UI.Performance then UI.Performance:Set(false) else Window:SetPerformance(false) end end))
    function Window:Destroy() self:SetPerformance(false); if UI.restoreRayfieldZoom then UI.restoreRayfieldZoom() end; if not rf.unloaded then rf:Unload() end; overlay:Destroy() end
    function Window:SetCategoryIcons(icons)
        local data=icons.Farm
        if data and type(data.image)=="string" and data.image~="" then
            rf.showIcon=data.image
            if rf.collapsedIcon then rf.collapsedIcon.Image=data.image; rf.collapsedIcon.ImageRectOffset=data.rectOffset or Vector2.zero; rf.collapsedIcon.ImageRectSize=data.rectSize or Vector2.zero; rf.collapsedIcon.ImageColor3=Color3.new(1,1,1) end
        end
    end
    local view={mode="Simple", rows={}, sections={}, defaults={}, search=""}
    local basicFlags={BabyFarm=true,PetFarm=true,HatchEggs=true,PetsOut=true,Pet1=true,Pet2=true,KindSearch=true,Theme=true,UILanguage=true,RayfieldSize=true,RayfieldTaskGoal=true,RayfieldGoalAlerts=true,MiniDashboard=true,SaveSettings=true,ShopSearch=true,ShopItem=true,ShopAmount=true,KeepBucks=true,SessionBudget=true,RayPetRarity=true,RayPetAge=true,RayPetVersion=true}
    local advancedSections={["Auto buy"]=true,["Pet recycling"]=true,["Travel settings"]=true,["Trade requests"]=true,["Live notification options"]=true,Other=true}
    local renamed={ ["Auto Farm Baby"]="Baby Farm",["Auto Farm Pet"]="Pet Farm",["Never do these needs"]="Skip Tasks",["Pause between actions"]="Task Delay",["Pets at once"]="Equipped Pet Slots",["Farm only these kinds (your pets — none = all)"]="Preferred Pet Species",["Pause new automatic farm work"]="Pause Farm",["Would release"]="Recycling Preview",["How many to hatch (0 = no limit)"]="Hatch Limit (0 = unlimited)",["Never spend below ($)"]="Minimum Bucks Balance",["Keep Amount of this item in stock"]="Maintain Item Stock",["Black Screen / Performance Mode"]="Performance Mode",["Live task and reward notifications"]="Live Reward Alerts",["Enable periodic Discord summaries"]="Discord Summaries",["UI colour"]="Color Theme",["Pets at once"]="How many pets to farm",["Pet 1"]="Pet to farm",["Pet 2"]="Second pet (only if 2 at once)",["Search pets"]="Search my pets",["Keep the same pet until it's Full Grown"]="Keep the same pet until Full Grown" }
    local hints={WhenGrown="Para ficar com o mesmo pet mesmo depois de grande, deixe em Keep farming it (bucks). Os outros trocam para outro pet quando ele cresce.",PetsOut="Escolha 1 pet para ele farmar so esse. Com 2, ele usa dois pets ao mesmo tempo.",Pet1="Escolha aqui o pet que ele vai farmar. Auto = ele escolhe sozinho (e fica trocando). Se o pet nao aparecer, toque em Refresh pet + egg lists.",Pet2="So vale se estiver em 2 pets ao mesmo tempo.",KindSearch="Digite parte do nome (ex.: dragon) para achar o pet na lista.",StickyPet="Ligado: continua com o mesmo pet ate ele crescer por completo, sem trocar antes.",PrefBuy="Quando um pet pedir um item que voce nao tem (brinquedo, comida, coleira, carrinho...), compra na loja. So compra o que a loja vende por bucks e que esteja dentro do limite abaixo.",PrefMax="Preco maximo (em bucks) que ele aceita pagar por UM item pedido por um pet. Item mais caro que isso e ignorado.",AutoBuyFood="Quando acabar a comida/bebida (maca, agua, sanduiche...) para o bebe ou para o pet, compra mais da mais barata. Desligado = ele so usa o que voce ja tem.",PetFood="Como o pet mata fome e sede: gastando itens de comida, usando as tigelas gratis da casa, ou so as tigelas.",TaskFloor="Faz as tarefas em um chao especial sobre o mapa, para nao depender de andar pela cidade.",HatchList="Quais ovos ele pode chocar. Vazio = qualquer ovo que voce tiver.",HatchCount="Quantos ovos chocar no total. 0 = sem limite.",HatchEggs="Choca automaticamente os ovos que estiverem disponiveis.",KeepBucks="Saldo de bucks que ele nunca gasta em compras automaticas.",BabyFarm="Care for baby needs.",PetFarm="Care for equipped pet needs.",HatchEggs="Hatch eligible eggs.",PetsOut="Limited to slots supported by the game.",Pet1="Choose a pet or Auto.",Pet2="Requires a supported second pet slot.",Skip="Select needs to leave unfinished.",Delay="Time between worker actions.",SessionBudget="Limit attempted Bucks shop purchases.",Theme="Change the interface colors.",RayfieldSize="Choose a comfortable window size."}
    local function copyValue(v) return type(v)=="table" and table.clone(v) or v end
    local function displayName(n) return renamed[n] or n end
    local function applyView()
        for _,r in ipairs(view.rows) do
            if r.raw.main and r.raw.main.Parent then
                local privateRow=prefs.privacy and (r.tab.name=="Dashboard" or r.tab.name=="Pets" or r.tab.name=="Transfer" or r.tab.name=="Discord" or r.tab.name=="Rewards" or r.tab.name=="Support") and r.raw.__type~="Button" and r.raw.__type~="Toggle" and r.raw.__type~="Slider"
                local visible=not privateRow and not r.unavailable and (view.mode=="Advanced" or not r.advanced) and not (r.section and r.section.closed)
                r.raw.main.Visible=visible
                if r.raw.descriptor and r.raw.descriptor.main then r.raw.descriptor.main.Visible=visible end
            end
        end
        for _,section in ipairs(view.sections) do
            if section.raw.main and section.raw.main.Parent then
                section.raw.main.Visible=view.mode=="Advanced" or not section.advanced
            end
        end
    end
    local function addRow(tab,raw,name,o,h)
        local section=tab.section
        local advanced=(section and section.advanced) or false
        if o and o.Flag and basicFlags[o.Flag] and not (section and section.advanced) then advanced=false end
        if tab.name=="Transfer" and name~="Advanced category" then advanced=true end
        if tab.name=="Transfer" and section then section.advanced=true end
        if tab.name=="Pets" and o and o.Flag and not basicFlags[o.Flag] and section and section.name~="Favorites and protection" then advanced=true end
        if tab.name=="Shop" and (name:find("Buy as many",1,true) or name:find("Buy every",1,true)) then advanced=true end
        local unavailable=o and o.Flag=="FPSCap" and type(setfpscap or (getgenv and getgenv().setfpscap))~="function"
        local r={tab=tab,raw=raw,name=name,section=section,advanced=advanced,unavailable=unavailable}
        table.insert(view.rows,r)
        if o and o.Flag and h then view.defaults[o.Flag]={tab=tab.name,value=copyValue(h:Get()),handle=h} end
        return raw
    end
    local function register(o,h) if o.Flag then UI.flags[o.Flag]=h end; return h end
    local function confirm(title,content,fn)
        rf:Popup({title=title,content=content,options={{text="Cancel"},{text="Confirm",callback=function() invoke(fn) end}}})
    end
    local function asList(v)
        local out={}
        if type(v)=="table" then for _,x in ipairs(v) do if type(x)=="string" and x~="" and not table.find(out,x) then out[#out+1]=x end end
        elseif type(v)=="string" and v~="" then out[1]=v end
        return out
    end
    local function same(a,b) if #a~=#b then return false end; for i,v in ipairs(a) do if v~=b[i] then return false end end; return true end
    local function recordUse(tab,o) if prefs.recordUse then prefs.recordUse(tab.name.." / "..displayName(o.Name)) end end
    local function makeTab(name)
        local tab={name=name,raw=rf:CreateTab({name=name,icon=tabIcons[name] or tabIcons.Dashboard,customOrder=tabOrder[name] or 100,forgetState=true})}
        local img=tab.raw.topbarItemIcon
        if img then
            img.LayoutOrder=0
            img.Size=UDim2.fromOffset(20,20)
            img.ScaleType=Enum.ScaleType.Fit
            if name=="Pets" then
                img.ImageRectOffset=Vector2.new(771,257)
                img.ImageRectSize=Vector2.new(48,48)
            end
        end
        function tab:CreateSection(s)
            local section={name=s,closed=false,advanced=advancedSections[s]==true or self.name=="Transfer"}
            local raw=self.raw:CreateSection({name="▾  "..s})
            section.raw=raw; self.section=section; table.insert(view.sections,section)
            local hit=Instance.new("TextButton"); hit.Name="PawifySectionToggle"; hit.BackgroundTransparency=1; hit.Text=""; hit.Size=UDim2.fromScale(1,1); hit.ZIndex=10; hit.Parent=raw.title
            rf:Connect(hit.Activated,function()
                section.closed=not section.closed
                raw.title.Text=(section.closed and "▸  " or "▾  ")..s
                applyView()
            end)
            return raw
        end
        function tab:CreateButton(o)
            local name=displayName(o.Name)
            local raw=self.raw:CreateButton({name=name,callback=function()
                recordUse(self,o)
                if o.Name=="Buy Amount" or o.Name=="Buy as many as I can afford" then
                    confirm("Confirm purchase","Review the selected item, amount and Bucks balance. Continue?",o.Callback)
                elseif o.Name=="Stop script + close UI" then confirm("Close Pawify?","This stops the script and closes the interface.",o.Callback)
                else invoke(o.Callback) end
            end})
            return addRow(self,raw,name,o)
        end
        function tab:CreateParagraph(o)
            local lastTitle,lastContent=displayName(tostring(o.Title or "")),tostring(o.Content or "")
            local raw=self.raw:CreateText({name=lastTitle,text=lastContent})
            local h={}
            function h:Set(v)
                local title,content=displayName(tostring(v.Title or "")),tostring(v.Content or "")
                if title~=lastTitle then raw:SetTitle(title); lastTitle=title end
                if content~=lastContent then raw:Set(content); lastContent=content end
            end
            addRow(self,raw,lastTitle,o)
            return h
        end
        function tab:CreateToggle(o)
            local raw=self.raw:CreateToggle({name=displayName(o.Name),description=hints[o.Flag],value=o.CurrentValue==true,forgetState=true,callback=function(v) recordUse(self,o); invoke(o.Callback,v==true) end})
            local h={}
            function h:Get() return raw.value==true end
            function h:Set(v) v=v==true; raw:Set(v,true); invoke(o.Callback,v) end
            addRow(self,raw,displayName(o.Name),o,h)
            return register(o,h)
        end
        function tab:CreateInput(o)
            local raw
            raw=self.raw:CreateInput({name=displayName(o.Name),description=hints[o.Flag],placeholder=o.PlaceholderText or "",value=tostring(o.CurrentValue or ""),forgetState=true,callback=function(v)
                recordUse(self,o)
                if o.RemoveTextAfterFocusLost then raw:Set("",true) end
                invoke(o.Callback,tostring(v or ""))
            end})
            local h={}
            function h:Get() return tostring(raw.value or "") end
            function h:Set(v) raw:Set(o.RemoveTextAfterFocusLost and "" or tostring(v or ""),true); invoke(o.Callback,tostring(v or "")) end
            addRow(self,raw,displayName(o.Name),o,h)
            return register(o,h)
        end
        function tab:CreateSlider(o)
            local raw=self.raw:CreateSlider({name=displayName(o.Name),description=hints[o.Flag],range=o.Range,increment=o.Increment or 1,value=o.CurrentValue,suffix=o.Suffix or "",forgetState=true,callback=function(v) recordUse(self,o); invoke(o.Callback,v) end})
            local h={}
            function h:Get() return raw.value end
            function h:Set(v) if tonumber(v) then local old=raw.value; raw:Set(tonumber(v),true); if raw.value~=old then invoke(o.Callback,raw.value) end end end
            addRow(self,raw,displayName(o.Name),o,h)
            return register(o,h)
        end
        function tab:CreateDropdown(o)
            local opts=asList(o.Options); local initial=asList(o.CurrentOption); local pending=nil
            local raw,chosen=nil,{}
            local images={}
            local function thumbnails()
                for _,data in ipairs(raw._optionFrames or {}) do
                    local asset=images[data.name]
                    local img=data.pawifyThumbnail
                    if type(asset)=="string" and asset~="" then
                        if not img then
                            img=Instance.new("ImageLabel"); img.Name="PawifyThumbnail"; img.BackgroundTransparency=1
                            img.Size=UDim2.fromOffset(26,26); img.ScaleType=Enum.ScaleType.Fit; img.LayoutOrder=1; img.ZIndex=5; img.Parent=data.container
                            data.pawifyThumbnail=img; data.title.LayoutOrder=2
                            local conn=rf:ConnectFor(raw,data.title:GetPropertyChangedSignal("TextTransparency"),function() img.ImageTransparency=data.title.TextTransparency end)
                            if data.connections then table.insert(data.connections,conn) end
                        end
                        img.Image=asset; img.ImageTransparency=data.title.TextTransparency; img.Visible=true
                    elseif img then img.Visible=false end
                end
            end
            local function subset(values)
                local out={}
                for _,v in ipairs(asList(values)) do if table.find(opts,v) then out[#out+1]=v; if not o.MultipleOptions then break end end end
                return out
            end
            chosen=subset(initial); if #opts==0 and #initial>0 then pending=initial end
            raw=self.raw:CreateDropdown({name=displayName(o.Name),description=hints[o.Flag],options=opts,value=chosen,multiSelect=o.MultipleOptions==true,forgetState=true,callback=function(v)
                recordUse(self,o); pending=nil; chosen=subset(raw.value); invoke(o.Callback,table.clone(chosen))
            end})
            local h={}
            function h:Get() return table.clone(pending or chosen) end
            function h:Set(v)
                local list=asList(v); pending=nil
                if #opts==0 and #list>0 then pending=list; return end
                chosen=subset(list); raw:Set(chosen,true); invoke(o.Callback,table.clone(chosen))
            end
            function h:Refresh(values,preserve,optionImages)
                local before=table.clone(chosen); local nextOptions=asList(values)
                if optionImages then images=optionImages end
                local optionsChanged=not same(opts,nextOptions); opts=nextOptions
                local cb=raw.callback
                raw.callback=function() end
                if optionsChanged then raw:Refresh(opts) end
                raw.callback=cb
                if pending and #opts>0 then local v=pending; pending=nil; h:Set(v)
                else
                    chosen=preserve==false and {} or subset(chosen)
                    if optionsChanged or not same(before,chosen) then raw:Set(chosen,true) end
                    if not same(before,chosen) then invoke(o.Callback,table.clone(chosen)) end
                end
                if optionImages or optionsChanged then thumbnails() end
            end
            addRow(self,raw,displayName(o.Name),o,h)
            return register(o,h)
        end
        return tab
    end
    function Window:CreateTab(name)
        if not tabs[name] then tabs[name]=makeTab(name) end
        return tabs[name]
    end
    for _,name in ipairs({"Dashboard","Farm","Pets","Shop","Rewards","Event","Transfer","Teleport","Discord","Tools","Configs","Settings","Support","Favorites"}) do Window:CreateTab(name) end
    local settings=Window:CreateTab("Settings")
    settings:CreateSection("Interface preferences")
    view.modeControl=settings:CreateDropdown({Name="Interface mode",Options={"Simple","Advanced"},CurrentOption={"Simple"},Callback=function(v)
        view.mode=v[1]=="Advanced" and "Advanced" or "Simple"; applyView()
        Window:Notify({Title="Interface mode",Content=view.mode=="Simple" and "Advanced controls hidden. Existing settings are unchanged." or "All controls are visible."})
    end})
    settings:CreateParagraph({Title="Simple or Advanced?",Content="Simple hides advanced controls; enabled actions can continue. Check Dashboard for active features. Switch to Advanced to review all settings. Tap a section heading to collapse or expand it."})
    settings:CreateSection("Rayfield appearance")
    settings:CreateDropdown({Name="Window size",Options={"Automatic","Compact","Comfortable"},CurrentOption={"Automatic"},Flag="RayfieldSize",Callback=function(v)
        rf._pawifySizeFactor=({Automatic=1,Compact=.85,Comfortable=.95})[v[1]] or 1; rf:_applyWindowSize()
    end})
    settings:CreateButton({Name="Hide UI",Callback=function() Window:SetVisible(false) end})
    settings:CreateButton({Name="Reset appearance",Callback=function()
        prefs.accent=nil
        if UI.flags.Theme then UI.flags.Theme:Set({"Midnight"}) end
        if UI.flags.RayfieldSize then UI.flags.RayfieldSize:Set({"Automatic"}) end
    end})
    local dashboard=Window:CreateTab("Dashboard")
    dashboard:CreateSection("Live session")
    UI.RayfieldFPS=dashboard.raw:CreateStat({name="FPS",value=0})
    addRow(dashboard,UI.RayfieldFPS,"FPS")
    UI.RayfieldPlayers=dashboard.raw:CreateStat({name="Players in server",value=#Players:GetPlayers()})
    addRow(dashboard,UI.RayfieldPlayers,"Players in server")
    UI.RayfieldTasks=dashboard.raw:CreateStat({name="Tasks completed",value=0})
    addRow(dashboard,UI.RayfieldTasks,"Tasks completed")
    UI.RayfieldBucks=dashboard.raw:CreateStat({name="Bucks earned",value=0,prefix="$"})
    addRow(dashboard,UI.RayfieldBucks,"Bucks earned")
    UI.RayfieldPotions=dashboard.raw:CreateStat({name="Age-Up Potions gained",value=0})
    addRow(dashboard,UI.RayfieldPotions,"Age-Up Potions gained")
    UI.RayfieldPing=dashboard.raw:CreateStat({name="Network ping estimate",value=0,suffix=" ms"})
    addRow(dashboard,UI.RayfieldPing,"Network ping estimate")
    dashboard:CreateSection("Equipped pet progress")
    UI.RayfieldGrowth1=dashboard.raw:CreateProgress({name="Equipped pet 1 · stage progress",range={0,100},value=0})
    addRow(dashboard,UI.RayfieldGrowth1,"Equipped pet 1 · stage progress")
    UI.RayfieldGrowth2=dashboard.raw:CreateProgress({name="Equipped pet 2 · stage progress",range={0,100},value=0})
    addRow(dashboard,UI.RayfieldGrowth2,"Equipped pet 2 · stage progress")
    dashboard:CreateParagraph({Title="Progress bars",Content="Pet bars show age-stage progress, not exact XP. Egg bars show XP progress when available."})
    dashboard:CreateSection("Session goal")
    local target,alerts,reached=100,false,false
    local progress=dashboard.raw:CreateProgress({name="Session task goal",range={0,100},value=0})
    addRow(dashboard,progress,"Session task goal")
    local goalInfo=dashboard:CreateParagraph({Title="Task goal",Content="0 / 100 tasks"})
    local last={}
    local function stat(control,v) if last[control]~=v then control:Set(v); last[control]=v end end
    local function updateGoal(allowNotify)
        local done=S.petDone+S.babyDone
        stat(progress,math.clamp(done/target*100,0,100))
        goalInfo:Set({Title="Task goal",Content=tostring(done).." / "..tostring(target).." tasks"})
        if done>=target then
            if allowNotify and not reached and alerts then Window:Notify({Title="Task goal reached",Content=tostring(done).." tasks completed this session."}) end
            reached=true
        else reached=false end
    end
    dashboard:CreateSlider({Name="Task goal",Range={10,500},Increment=10,CurrentValue=100,Flag="RayfieldTaskGoal",Callback=function(v) target=v; updateGoal(false) end})
    dashboard:CreateToggle({Name="Local goal completion notification",CurrentValue=false,Flag="RayfieldGoalAlerts",Callback=function(v) alerts=v end})
    local tools=Window:CreateTab("Tools")
    tools:CreateSection("Camera controls")
    local originalMin,originalMax=LP.CameraMinZoomDistance,LP.CameraMaxZoomDistance
    local zoomChanged=false
    function UI.restoreRayfieldZoom()
        if not zoomChanged then return end
        LP.CameraMinZoomDistance=math.min(LP.CameraMinZoomDistance,originalMin)
        LP.CameraMaxZoomDistance=math.max(LP.CameraMaxZoomDistance,originalMax)
        LP.CameraMaxZoomDistance=originalMax; LP.CameraMinZoomDistance=originalMin; zoomChanged=false
    end
    tools:CreateSlider({Name="Camera distance",Range={5,25},Increment=1,CurrentValue=12,Suffix=" studs",Callback=function(v)
        zoomChanged=true
        LP.CameraMinZoomDistance=math.min(LP.CameraMinZoomDistance,v)
        LP.CameraMaxZoomDistance=math.max(LP.CameraMaxZoomDistance,v)
        LP.CameraMaxZoomDistance=v; LP.CameraMinZoomDistance=v
    end})
    function Window:FinishV14()
        local support=Window:CreateTab("Support")
        support:CreateSection("Find a feature")
        local resultRows={}
        local pick
        support:CreateInput({Name="Search all features",PlaceholderText="e.g. pet, webhook, budget",Callback=function(v)
            local q=tostring(v or ""):lower():match("^%s*(.-)%s*$") or ""
            local names={}; table.clear(resultRows)
            if q~="" then
                for _,r in ipairs(view.rows) do
                    local label=r.tab.name.." / "..r.name
                    if not r.unavailable and r.tab.name~="Support" and label:lower():find(q,1,true) and not resultRows[label] then
                        resultRows[label]=r; names[#names+1]=label
                    end
                end
            end
            table.sort(names); if pick then pick:Refresh(names,false) end
        end})
        pick=support:CreateDropdown({Name="Search results — choose to open category",Options={},CurrentOption={},Callback=function(v)
            local r=resultRows[v[1]]; if not r then return end
            if r.advanced and view.modeControl then view.modeControl:Set({"Advanced"}) end
            if r.section then r.section.closed=false; r.section.raw.title.Text="▾  "..r.section.name end
            applyView(); r.tab.raw:Select()
            task.defer(function()
                local page=r.tab.raw.tabPage; local main=r.raw.main
                if page and main and main.Parent and page:IsA("ScrollingFrame") then
                    page.CanvasPosition=Vector2.new(0,math.max(0,main.AbsolutePosition.Y-page.AbsolutePosition.Y+page.CanvasPosition.Y-10))
                end
            end)
        end})
        support:CreateParagraph({Title="Search tips",Content="Search by category or feature name. Selecting an advanced result opens Advanced view automatically. Search does not activate a feature."})
        local settings=Window:CreateTab("Settings")
        settings:CreateSection("Reset preferences")
        local chosen="Settings"
        local resetSafe={Theme=true,RayfieldSize=true,UILanguage=true,RayfieldTaskGoal=true,RayfieldGoalAlerts=true,MiniDashboard=true,RayPetRarity=true,RayPetAge=true,RayPetVersion=true}
        settings:CreateDropdown({Name="Category to reset",Options={"Settings","Dashboard","Pets"},CurrentOption={"Settings"},Callback=function(v) chosen=v[1] or "Settings" end})
        settings:CreateButton({Name="Reset category preferences",Callback=function()
            local category=chosen
            confirm("Reset "..category.."?","Restores interface preferences only. Does not reset farm, purchase, transfer or recycling settings.",function()
                for flag,d in pairs(view.defaults) do if d.tab==category and resetSafe[flag] then d.handle:Set(copyValue(d.value)) end end
                Window:Notify({Title="Preferences restored",Content=category.." interface defaults restored."})
            end)
        end})
        support:CreateSection("What's New")
        support:CreateParagraph({Title="V14 · Easier interface",Content="Simple and Advanced views, collapsible headings, feature search, shorter names, preference resets, larger pet thumbnails and webhook connection status."})
        support:CreateParagraph({Title="Unavailable features",Content="Event remains a placeholder. Reward trackers display information only. FPS limit is hidden when unsupported; other unavailable features show an explanation where possible."})
        self:FinishV15()
        applyView(); tabs.Dashboard.raw:Select(true)
    end
    function Window:FinishV15()
        local settings=Window:CreateTab("Settings")
        local favorites=Window:CreateTab("Favorites")
        local support=Window:CreateTab("Support")
        local function jump(r)
            if not r or r.unavailable then return end
            if r.advanced and view.modeControl then view.modeControl:Set({"Advanced"}) end
            if r.section then r.section.closed=false; r.section.raw.title.Text="▾  "..r.section.name end
            applyView(); r.tab.raw:Select()
            task.defer(function()
                local page,main=r.tab.raw.tabPage,r.raw.main
                if page and main and main.Parent and main.Visible then page.CanvasPosition=Vector2.new(0,math.max(0,main.AbsolutePosition.Y-page.AbsolutePosition.Y+page.CanvasPosition.Y-10)) end
            end)
        end
        local byName,choices={},{}
        for _,r in ipairs(view.rows) do
            if not r.unavailable and r.tab.name~="Favorites" and r.raw.__type~="Text" and r.raw.__type~="Stat" and r.raw.__type~="Progress" then
                local key=r.tab.name.." / "..r.name
                if not byName[key] then byName[key]=r; choices[#choices+1]=key end
            end
        end
        table.sort(choices)
        favorites:CreateSection("Pinned features")
        favorites:CreateParagraph({Title="Quick access",Content="Pin a feature, then open its original location. Shortcuts never activate a feature or change its setting."})
        local selection,pinned
        favorites:CreateDropdown({Name="Choose feature to pin",Options=choices,CurrentOption={},Callback=function(v) selection=v[1] end})
        local list=favorites:CreateDropdown({Name="Pinned features",Options={},CurrentOption={},Callback=function(v) pinned=v[1] end})
        local function refreshPins() list:Refresh(prefs.favorites,true) end
        favorites:CreateButton({Name="Pin selected feature",Callback=function()
            if selection and byName[selection] and not table.find(prefs.favorites,selection) then table.insert(prefs.favorites,selection); refreshPins() end
        end})
        favorites:CreateButton({Name="Open pinned feature",Callback=function() jump(byName[pinned]) end})
        favorites:CreateButton({Name="Remove pinned feature",Callback=function()
            local i=table.find(prefs.favorites,pinned); if i then table.remove(prefs.favorites,i); refreshPins() end
        end})
        UI.flags.RayFavoriteFeatures={Get=function() return table.clone(prefs.favorites) end,Set=function(_,v)
            table.clear(prefs.favorites); for _,key in ipairs(v) do if byName[key] and not table.find(prefs.favorites,key) then table.insert(prefs.favorites,key) end end; refreshPins()
        end}
        favorites:CreateSection("Recently used features")
        local usedPick
        local usedList=favorites:CreateDropdown({Name="Recent features",Options={},CurrentOption={},Callback=function(v) usedPick=v[1] end})
        favorites:CreateButton({Name="Open recent feature",Callback=function() jump(byName[usedPick]) end})
        favorites:CreateButton({Name="Clear recent features",Callback=function() table.clear(prefs.recentFeatures); usedList:Refresh({},false) end})
        prefs.recordUse=function(key)
            if not byName[key] or prefs.privacy then return end
            local at=table.find(prefs.recentFeatures,key)
            if at==1 then return end
            if at then table.remove(prefs.recentFeatures,at) end
            table.insert(prefs.recentFeatures,1,key)
            if #prefs.recentFeatures>12 then table.remove(prefs.recentFeatures) end
            usedList:Refresh(prefs.recentFeatures,true)
        end
        favorites:CreateSection("Recently visited")
        local recentPick
        local recentList=favorites:CreateDropdown({Name="Recent categories",Options={},CurrentOption={},Callback=function(v) recentPick=v[1] end})
        favorites:CreateButton({Name="Open recent category",Callback=function() if tabs[recentPick] then tabs[recentPick].raw:Select() end end})
        favorites:CreateButton({Name="Clear recent categories",Callback=function() table.clear(prefs.recent); recentList:Refresh({},false) end})
        settings:CreateSection("Personalize your interface")
        settings:CreateSlider({Name="Window transparency",Range={0,65},Increment=5,CurrentValue=0,Suffix="%",Flag="RayTransparency",Callback=function(v) prefs.transparency=math.clamp(v/100,0,.65) end})
        settings:CreateToggle({Name="Reduce animations",CurrentValue=false,Flag="RayReducedMotion",Callback=function(v) prefs.reduced=v; rf._pawifyReduced=v; rf.elementsLayout.Animated=not v end})
        settings:CreateToggle({Name="Compact sidebar",CurrentValue=false,Flag="RayCompactSidebar",Callback=function(v) prefs.compact=v; rf._pawifyCompact=v; rf:_applyRailWidth() end})
        settings:CreateToggle({Name="Remember last category",CurrentValue=false,Flag="RayRememberCategory",Callback=function(v) prefs.remember=v end})
        UI.flags.RayLastCategory={Get=function() return prefs.last end,Set=function(_,v) if tabs[v] then prefs.last=v; prefs.restoreCategory=v end end}
        settings:CreateInput({Name="Custom accent (HEX)",PlaceholderText="#9E7ED2",Callback=function(v)
            local hex=tostring(v):match("^#?(%x%x%x%x%x%x)$")
            if not hex then Window:Notify({Title="Accent color",Content="Enter six hexadecimal digits, e.g. #9E7ED2."}); return end
            prefs.accent=Color3.fromHex(hex); Window.ModifyTheme(prefs.basePalette)
        end})
        settings:CreateButton({Name="Reset custom accent",Callback=function() prefs.accent=nil; Window.ModifyTheme(prefs.basePalette) end})
        settings:CreateSection("Privacy and notifications")
        prefs.sound=Instance.new("Sound"); prefs.sound.Name="PawifyNotification"; prefs.sound.SoundId="rbxasset://sounds/electronicpingshort.wav"; prefs.sound.Volume=.25; prefs.sound.Parent=overlay
        settings:CreateToggle({Name="Notification sounds",CurrentValue=false,Flag="RayNotificationSound",Callback=function(v) prefs.sounds=v end})
        settings:CreateButton({Name="Test notification",Callback=function() Window:Notify({Title="Pawify",Content="This is a local notification."}) end})
        settings:CreateToggle({Name="Privacy Mode",CurrentValue=false,Callback=function(v)
            prefs.privacy=v
            if v then
                prefs.oldProfile=rf.settings.showProfile; rf.settings.showProfile=false
                if rf.profile then rf.profile.Visible=false end
                table.clear(prefs.notices)
                if prefs.noticeView then prefs.noticeView:Set({Title="Recent notifications",Content="Hidden by Privacy Mode."}) end
                mini.Text="Pawify · Privacy Mode"; if perf.Visible then perfText.Text="Pawify · Privacy Mode" end
            else
                rf.settings.showProfile=prefs.oldProfile~=false
                if rf.profile then rf.profile.Visible=rf.settings.showProfile end
            end
            if rf.tabList then rf.tabList.Size=UDim2.new(1,0,1,rf.settings.showProfile and -rf.layout.footerHeight or 0) end
            applyView()
        end})
        settings:CreateParagraph({Title="Privacy Mode",Content="Hides the profile, selected information panels and notification details in Pawify. It does not hide Roblox itself or change webhook delivery."})
        support:CreateSection("Notification center")
        prefs.noticeView=support:CreateParagraph({Title="Recent notifications",Content="No notifications in this session."})
        support:CreateButton({Name="Clear notifications",Callback=function() table.clear(prefs.notices); prefs.noticeView:Set({Title="Recent notifications",Content="No notifications in this session."}) end})
        support:CreateParagraph({Title="V15 · Personalization",Content="Pinned features, recent categories, interface transparency, reduced motion, compact sidebar, custom accent, privacy and notification history."})
        if rf.profile then
            local hit=Instance.new("TextButton"); hit.Name="PawifyProfileDetails"; hit.Size=UDim2.fromScale(1,1); hit.BackgroundTransparency=1; hit.Text=""; hit.ZIndex=20; hit.Parent=rf.profile
            rf:Connect(hit.Activated,function()
                if prefs.privacy then return end
                rf:Popup({title="Pawify profile",content=LP.DisplayName.." (@"..LP.Name..")\nAccount age: "..tostring(LP.AccountAge).." days\nPawify Rayfield V15",options={{text="Close"}}})
            end)
        end
        local lastTab=nil
        track(RunService.Heartbeat:Connect(function()
            if rf.unloaded then return end
            if not rf.animating and not rf.hidden and rf.main.BackgroundTransparency~=prefs.transparency then rf.main.BackgroundTransparency=prefs.transparency end
            if prefs.privacy and rf.profile and rf.profile.Visible then rf.profile.Visible=false end
            local current=rf.selectedTab
            if current~=lastTab then
                lastTab=current
                for name,t in pairs(tabs) do
                    if t.raw==current and name~="Favorites" then
                        prefs.last=name
                        local at=table.find(prefs.recent,name); if at then table.remove(prefs.recent,at) end
                        table.insert(prefs.recent,1,name); if #prefs.recent>8 then table.remove(prefs.recent) end
                        recentList:Refresh(prefs.recent,true); break
                    end
                end
            end
        end))
        UI.restoreV15Category=function()
            if prefs.remember and tabs[prefs.restoreCategory] then tabs[prefs.restoreCategory].raw:Select() end
        end
    end
    local frames,elapsed=0,0
    track(RunService.RenderStepped:Connect(function(dt)
        frames+=1; elapsed+=dt
        if elapsed>=1 then
            local fps=math.floor(frames/elapsed+.5); frames,elapsed=0,0
            ui(function()
                if not rf.unloaded then
                    stat(UI.RayfieldFPS,fps); stat(UI.RayfieldPlayers,#Players:GetPlayers()); stat(UI.RayfieldTasks,S.petDone+S.babyDone)
                    stat(UI.RayfieldBucks,UI.Webhook and UI.Webhook.snapshot and UI.Webhook.snapshot.gain or 0)
                    stat(UI.RayfieldPotions,UI.Webhook and UI.Webhook.snapshot and UI.Webhook.snapshot.potGain or 0)
                    local ok,ping=pcall(function() return LP:GetNetworkPing() end)
                    if ok and type(ping)=="number" then stat(UI.RayfieldPing,math.floor(ping*1000+.5)) end
                    updateGoal(true)
                end
            end)
        end
    end))
end
local function notify(title, text)
    ui(function() Window:Notify({Title=title, Content=tostring(text), Duration=4}) end)
end
local function newTab(name) return Window:CreateTab(name) end
local function refreshLists(filter)
    task.spawn(function()
        if Kinds and Kinds.ready then Kinds:build() Kinds:refresh(filter or "") end
        if PetList and PetList.ready then PetList:refresh(filter or "") end
        if Eggs and Eggs.ready then Eggs:build() end
    end)
end

local TFarm = newTab("Farm", "flower-2")
UI.PNow   = TFarm:CreateParagraph({ Title = "Status", Content = "Loading…" })
UI.PNeeds = TFarm:CreateParagraph({ Title = "Needs", Content = "—" })

TFarm:CreateSection("Farm controls")
TFarm:CreateParagraph({Title="Getting started",Content="Choose your pet in Pets first, then enable Pet Farm or Baby Farm as needed. Status and Needs above show what the farm is doing. Pause stops new farm-worker actions; actions already running may finish."})
    UI.Pause = TFarm:CreateToggle({Name="Pause new automatic farm work",CurrentValue=false,Callback=function(v)
        UI.paused=v
        if v then notify("Paused", "The current action can finish. No new worker action will start until resumed.") end
    end})

TFarm:CreateToggle({ Name = "Auto Farm Baby", CurrentValue = false, Flag = "BabyFarm",
    Callback = function(v) C.BabyFarm = v end })
TFarm:CreateToggle({ Name = "Auto Farm Pet", CurrentValue = false, Flag = "PetFarm",
    Callback = function(v) C.PetFarm = v end })
TFarm:CreateDropdown({ Name = "Pets at once", Options = { "As many as the game allows", "1 pet only" },
    CurrentOption = { "As many as the game allows" }, MultipleOptions = false, Flag = "PetsOut",
    Callback = function(o) C.PetCount = (o[1] == "1 pet only") and "1 pet" or "2 pets" end })
UI.DPet1 = TFarm:CreateDropdown({ Name = "Pet 1", Options = { "Auto" }, CurrentOption = { "Auto" },
    MultipleOptions = false, Flag = "Pet1", Callback = function(o) C.Pet1 = o[1] or "Auto" end })
UI.DPet2 = TFarm:CreateDropdown({ Name = "Pet 2", Options = { "Auto" }, CurrentOption = { "Auto" },
    MultipleOptions = false, Flag = "Pet2", Callback = function(o) C.Pet2 = o[1] or "Auto" end })
TFarm:CreateInput({ Name = "Search pets", CurrentValue = "", PlaceholderText = "e.g. dragon",
    RemoveTextAfterFocusLost = false, Flag = "KindSearch", Callback = function(t) UI.rayPetSearch=t; refreshLists(t) end })
TFarm:CreateButton({ Name = "Refresh pet + egg lists", Callback = function() refreshLists("") end })
TFarm:CreateToggle({ Name = "Keep the same pet until it's Full Grown", CurrentValue = true, Flag = "StickyPet",
    Callback = function(v) C.StickyPet = v end })
TFarm:CreateDropdown({ Name = "When the pet is Full Grown",
    Options = { "Switch to the next pet", "Switch, same kind first", "Switch, prioritized kinds first",
                "Keep farming it (bucks)" },
    CurrentOption = { "Keep farming it (bucks)" }, MultipleOptions = false, Flag = "WhenGrown",
    Callback = function(o) C.WhenGrown = o[1] or "Keep farming it (bucks)" end })
UI.THatch = TFarm:CreateToggle({ Name = "Hatch Eggs", CurrentValue = false,
    Flag = "HatchEggs", Callback = function(v) C.HatchEggs = v end })
TFarm:CreateToggle({ Name = "Task floor over the map (tasks done on it)", CurrentValue = true, Flag = "TaskFloor",
    Callback = function(v)
        C.TaskFloor = v
        if Floor and Booted.ready then task.spawn(function() Floor:apply() end) end
    end })
TFarm:CreateSection("Auto buy: food and items")
TFarm:CreateParagraph({Title="Food and task preferences",Content="Free bowls can help avoid spending Bucks on food. Choose which needs to skip. Review the purchase switches and price limit before enabling them."})
TFarm:CreateDropdown({ Name = "Pet hunger / thirst", Options = { "Food items first", "Free bowls first", "Free bowls only" },
    CurrentOption = { "Food items first" }, MultipleOptions = false, Flag = "PetFood",
    Callback = function(o) C.PetFood = o[1] or "Food items first" end })
TFarm:CreateToggle({ Name = "Buy the item a pet asks for (toy, food, leash, stroller…)", CurrentValue = false,
    Flag = "PrefBuy", Callback = function(v) C.PrefBuy = v end })
TFarm:CreateInput({ Name = "…but only up to ($)", CurrentValue = "250", PlaceholderText = "250",
    RemoveTextAfterFocusLost = false, Flag = "PrefMax", Callback = function(t) C.PrefMax = num(t) end })
TFarm:CreateToggle({ Name = "Auto buy food when out (cheapest)", CurrentValue = false, Flag = "AutoBuyFood",
    Callback = function(v) C.AutoBuyFood = v end })
TFarm:CreateDropdown({ Name = "Never do these needs", Options = ORDER, CurrentOption = {}, MultipleOptions = true,
    Flag = "Skip", Callback = function(o) C.Skip = o end })
TFarm:CreateSlider({ Name = "Pause between actions", Range = { 0.1, 2 }, Increment = 0.05, Suffix = "s",
    CurrentValue = 0.25, Flag = "Delay", Callback = function(v) C.Delay = v end })
TFarm:CreateSection("Eggs")
TFarm:CreateParagraph({Title="Egg settings",Content="Choose which eggs are eligible and how many to hatch. Leaving the selection empty means any eligible egg; 0 means no hatch limit. Buying eggs is controlled separately in Shop."})
UI.DHatchList = TFarm:CreateDropdown({ Name = "Hatch these eggs (none = any)", Options = {}, CurrentOption = {},
    MultipleOptions = true, Flag = "HatchList", Callback = function(o) C.HatchList = o end })
TFarm:CreateInput({ Name = "How many to hatch (0 = no limit)", CurrentValue = "0", PlaceholderText = "0",
    RemoveTextAfterFocusLost = false, Flag = "HatchCount", Callback = function(t) C.HatchCount = num(t) end })

TFarm:CreateSection("Quick actions")
TFarm:CreateButton({ Name = "Go to the task floor", Callback = function()
    task.spawn(function() if Floor then Floor:goManual() end end)
end })
TFarm:CreateButton({ Name = "Become a Baby", Callback = function()
    task.spawn(function() if Baby then Baby:become(true) end end)
end })
TFarm:CreateButton({ Name = "Become a Parent", Callback = function()
    task.spawn(function() if Baby then Baby:become(false) end end)
end })

local TPets = newTab("Pets", "paw-print")

TPets:CreateSection("Farm pet selection")
TPets:CreateParagraph({Title="Choosing your pets",Content="Pet 1 and Pet 2 select individual pets. Auto uses the preferences below. Two pets require the game's supported second-pet slot. The search and filters narrow the displayed choices."})
UI.PetPickerStatus=TPets:CreateParagraph({Title="Pet list",Content="Loading pet choices…"})
UI.DFarmKinds = TPets:CreateDropdown({ Name = "Farm only these kinds (your pets — none = all)", Options = {},
    CurrentOption = {}, MultipleOptions = true, Flag = "FarmKinds",
    Callback = function(o) C.FarmKinds = type(o) == "table" and o or { o } end })
TPets:CreateDropdown({Name="Pet selector rarity",Options={"All","Common","Uncommon","Rare","Ultra-Rare","Legendary"},CurrentOption={"All"},Flag="RayPetRarity",Callback=function(v) UI.rayPetRarity=v[1] or "All"; refreshLists(UI.rayPetSearch or "") end})
TPets:CreateDropdown({Name="Pet selector age",Options={"All","Growing","Full Grown"},CurrentOption={"All"},Flag="RayPetAge",Callback=function(v) UI.rayPetAge=v[1] or "All"; refreshLists(UI.rayPetSearch or "") end})
TPets:CreateDropdown({Name="Pet selector version",Options={"All","Regular","Neon","Mega","Favorites","Protected"},CurrentOption={"All"},Flag="RayPetVersion",Callback=function(v) UI.rayPetVersion=v[1] or "All"; refreshLists(UI.rayPetSearch or "") end})

TPets:CreateSection("\"Auto\" pet picks")
TPets:CreateParagraph({Title="Automatic selection preferences",Content="These settings apply when the pet slot is set to Auto. Use the order, species and version filters to describe which pets you prefer."})
TPets:CreateDropdown({ Name = "Order", Options = { "Youngest first", "Oldest first", "Rarest first" },
    CurrentOption = { "Youngest first" }, MultipleOptions = false, Flag = "PetOrder",
    Callback = function(o) C.PetOrder = o[1] or "Youngest first" end })
UI.DPetKind = TPets:CreateDropdown({ Name = "Only this kind", Options = { "Any" }, CurrentOption = { "Any" },
    MultipleOptions = false, Flag = "PetKind", Callback = function(o) C.PetKind = o[1] or "Any" end })
TPets:CreateDropdown({ Name = "Version", Options = { "Any pet", "Regular only", "Neon only" },
    CurrentOption = { "Any pet" }, MultipleOptions = false, Flag = "PetVersion",
    Callback = function(o) C.PetVersion = o[1] or "Any pet" end })
UI.DPriority = TPets:CreateDropdown({ Name = "Prioritized kinds", Options = {},
    CurrentOption = {}, MultipleOptions = true, Flag = "PriorityTypes", Callback = function(o) C.PriorityTypes = o end })

TPets:CreateSection("Potions")
TPets:CreateParagraph({Title="Before using potions",Content="Potion use changes your real inventory. Review the allowed potion types and target pets before enabling any potion switch. Bonus potions and Age-Up Potions have different purposes."})
TPets:CreateToggle({ Name = "Auto Bonus Bucks potion on the farm pet (x1.2 bucks, kept running)", CurrentValue = false,
    Flag = "BucksPotion", Callback = function(v) C.BucksPotion = v end })
TPets:CreateToggle({ Name = "Auto Bonus Aging potion on the farm pet (grows faster, kept running)", CurrentValue = false,
    Flag = "AgingPotion", Callback = function(v) C.AgingPotion = v end })

TPets:CreateToggle({ Name = "Auto use potions", CurrentValue = false, Flag = "Potion",
    Callback = function(v) C.Potion = v end })
local potionLabels = {}
for _, p in ipairs(POTIONS) do potionLabels[#potionLabels + 1] = p.label end
TPets:CreateDropdown({ Name = "Potions it may use", Options = potionLabels,
    CurrentOption = { "Age-Up Potion", "Tiny Age Potion" }, MultipleOptions = true, Flag = "PotionTypes",
    Callback = function(o) C.PotionTypes = o end })
TPets:CreateDropdown({ Name = "Use potions on",
    Options = { "Farm pet", "Chosen kinds (below)", "Smart (finish neon sets, then farm pet)" },
    CurrentOption = { "Farm pet" }, MultipleOptions = false, Flag = "PotionTarget",
    Callback = function(o) C.PotionTarget = o[1] or "Farm pet" end })
UI.DPotionKinds = TPets:CreateDropdown({ Name = "Chosen kinds (none = any kind; filter with Pets › Search pets)",
    Options = {}, CurrentOption = {}, MultipleOptions = true, Flag = "PotionKinds",
    Callback = function(o) C.PotionKinds = o end })
TPets:CreateDropdown({ Name = "Only on", Options = { "All pets", "Regular pets only", "Neon pets only" },
    CurrentOption = { "All pets" }, MultipleOptions = false, Flag = "PotionOnly",
    Callback = function(o) C.PotionOnly = o[1] or "All pets" end })
UI.PPotions = TPets:CreateParagraph({ Title = "Potions", Content = "—" })

TPets:CreateSection("Pet pen")
TPets:CreateParagraph({Title="Pet Pen guide",Content="The pen controls manage the game's Pet Pen. Claiming age-ups and filling free spaces are separate options. Review your priority and exclusion lists."})
TPets:CreateToggle({ Name = "Claim pet pen age-ups (as soon as one is ready)", CurrentValue = true,
    Flag = "PenClaim", Callback = function(v) C.PenClaim = v end })
TPets:CreateToggle({ Name = "Auto pet pen (Full Grown out, free places filled)", CurrentValue = false,
    Flag = "AutoPen", Callback = function(v) C.AutoPen = v end })
UI.DPenPriority = TPets:CreateDropdown({ Name = "Pen: put these kinds first", Options = {}, CurrentOption = {},
    MultipleOptions = true, Flag = "PenPriority", Callback = function(o) C.PenPriority = type(o) == "table" and o or { o } end })
UI.DPenExclude = TPets:CreateDropdown({ Name = "Pen: never put these kinds", Options = {}, CurrentOption = {},
    MultipleOptions = true, Flag = "PenExclude", Callback = function(o) C.PenExclude = type(o) == "table" and o or { o } end })
TPets:CreateToggle({ Name = "Pen: eggs too (they hatch in there)", CurrentValue = false,
    Flag = "PenEggs", Callback = function(v) C.PenEggs = v end })

TPets:CreateSection("Auto Neon / Mega")
TPets:CreateParagraph({Title="Fusion warning",Content="A Neon uses four eligible Full Grown regular pets; a Mega uses four eligible Full Grown Neons. Fusion consumes those pets. Review your chosen species. Pawify's protected marks are not a fusion lock."})
TPets:CreateToggle({ Name = "Auto Neon (4 Full Grown)", CurrentValue = false, Flag = "Neon",
    Callback = function(v) C.Neon = v end })
TPets:CreateToggle({ Name = "Auto Mega (4 Full Grown Neon)", CurrentValue = false, Flag = "Mega",
    Callback = function(v) C.Mega = v end })
UI.DNeonKinds = TPets:CreateDropdown({ Name = "Only these kinds (none = all)", Options = {},
    CurrentOption = {}, MultipleOptions = true, Flag = "NeonKinds", Callback = function(o) C.NeonKinds = o end })
UI.PNeon = TPets:CreateParagraph({ Title = "Ready to fuse", Content = "—" })
TPets:CreateSection("Pet goals")
UI.GoalSpecies = TPets:CreateDropdown({Name="Mega Neon goal species",Options={},CurrentOption={},Flag="GoalSpecies",Callback=function(v) UI.goalSpecies=v[1] end})
UI.GoalMega = TPets:CreateParagraph({Title="Mega Neon progress",Content="Choose a pet species."})
UI.GoalFriend = TPets:CreateParagraph({Title="Friendship candidates",Content="Waiting for inventory…"})
TPets:CreateParagraph({Title="Pet goals",Content="Planning only. Does not equip, fuse, buy or consume pets or potions. Inventory progress includes locked and pen pets; those may not be available for fusion."})

TPets:CreateSection("Favorites and protection")
TPets:CreateParagraph({Title="How to mark a pet",Content="Search and select an individual pet, then press Toggle favorite or Toggle protected pet. Press the same button again to remove that mark. Favorites help with sorting; protection is a separate setting."})
UI.MarkPick=TPets:CreateDropdown({Name="Choose individual pet",Options={},CurrentOption={},Callback=function(v) UI.markChoice=v[1] end})
TPets:CreateInput({Name="Search individual pets",CurrentValue="",Callback=function(v) UI.markSearch=v; UI.markSignature=nil end})
TPets:CreateButton({Name="Toggle favorite",Callback=function() if UI.markPet then UI.markPet("favorites") end end})
TPets:CreateButton({Name="Toggle protected pet",Callback=function() if UI.markPet then UI.markPet("protectedPets") end end})
UI.MarkInfo=TPets:CreateParagraph({Title="Pet marks",Content="Loading…"})
TPets:CreateParagraph({Title="Protection scope",Content="Pawify excludes marked pets from its recycling and pet transfer tools. This is not a Roblox inventory lock and does not prevent manual trades, fusion or actions already submitted. Marks are saved locally when file access is available."})
TPets:CreateSection("Pet recycling")
TPets:CreateParagraph({Title="Important: real inventory changes",Content="Recycling removes pets. Review the Would release preview, rarity, age, version and keep-count settings. Do not enable automatic recycling unless you intend to release the selected pets."})
TPets:CreateToggle({ Name = "Auto release pets", CurrentValue = false, Flag = "ReleaseAuto",
    Callback = function(v) C.ReleaseAuto = v end })
TPets:CreateDropdown({ Name = "Release by", Options = { "Rarity", "Kind" }, CurrentOption = { "Rarity" },
    MultipleOptions = false, Flag = "ReleaseBy", Callback = function(o) C.ReleaseBy = o[1] or "Rarity" end })
TPets:CreateDropdown({ Name = "Rarities",
    Options = { "Common", "Uncommon", "Rare", "Ultra-Rare", "Legendary" }, CurrentOption = {},
    MultipleOptions = true, Flag = "ReleaseRarities", Callback = function(o) C.ReleaseRarities = o end })
UI.DReleaseKinds = TPets:CreateDropdown({ Name = "Kinds", Options = {},
    CurrentOption = {}, MultipleOptions = true, Flag = "ReleaseKinds", Callback = function(o) C.ReleaseKinds = o end })
TPets:CreateDropdown({ Name = "Versions", Options = { "Regular", "Neon", "Mega" }, CurrentOption = { "Regular" },
    MultipleOptions = true, Flag = "ReleaseVersions", Callback = function(o) C.ReleaseVersions = o end })
TPets:CreateDropdown({ Name = "Ages (none = any)", Options = AGE_NAME, CurrentOption = {},
    MultipleOptions = true, Flag = "ReleaseAges", Callback = function(o) C.ReleaseAges = o end })
TPets:CreateInput({ Name = "Keep at least N of each kind", CurrentValue = "0", PlaceholderText = "0",
    RemoveTextAfterFocusLost = false, Flag = "ReleaseKeep", Callback = function(t) C.ReleaseKeep = num(t) end })
TPets:CreateToggle({ Name = "Never release fly / ride pets", CurrentValue = true, Flag = "ReleaseKeepFR",
    Callback = function(v) C.ReleaseKeepFR = v end })
TPets:CreateButton({ Name = "Release now (press twice)", Callback = function()
    task.spawn(function() if Release then Release:manual() end end)
end })
UI.PRelease = TPets:CreateParagraph({ Title = "Would release", Content = "—" })

local TShop = newTab("Shop", "shopping-cart")
local function shopRefresh() if Shop then task.spawn(function() Shop:refresh() end) end end
UI.PWallet = TShop:CreateParagraph({ Title = "Wallet", Content = "—" })

TShop:CreateSection("Buy")
TShop:CreateParagraph({Title="Shop guide",Content="Select a category, search for an item and review its price before buying. Bulk purchases can spend many Bucks. The wallet and purchase budget are shown in this tab."})
UI.DShopCat = TShop:CreateDropdown({ Name = "Category", Options = { "All" }, CurrentOption = { "All" },
    MultipleOptions = false, Flag = "ShopCategory",
    Callback = function(o) C.ShopCategory = o[1] or "All" shopRefresh() end })
TShop:CreateInput({ Name = "Search", CurrentValue = "", PlaceholderText = "e.g. egg, bottle",
    RemoveTextAfterFocusLost = false, Flag = "ShopSearch", Callback = function(t) C.ShopSearch = t shopRefresh() end })
UI.DShopItem = TShop:CreateDropdown({ Name = "Item (cheapest first)", Options = {}, CurrentOption = {},
    MultipleOptions = false, Flag = "ShopItem", Callback = function(o)
        C.ShopItem = o[1]
        if Shop then task.spawn(function() Shop:details() end) end
    end })
UI.PItem = TShop:CreateParagraph({ Title = "Item", Content = "Pick an item" })
TShop:CreateSlider({ Name = "Amount", Range = { 1, 99 }, Increment = 1,
    Suffix = "x", CurrentValue = 1, Flag = "ShopAmount", Callback = function(v) C.ShopAmount = v end })
TShop:CreateButton({ Name = "Buy Amount", Callback = function()
    task.spawn(function() if Shop then Shop:buySelected() end end)
end })
TShop:CreateButton({ Name = "Buy as many as I can afford", Callback = function()
    task.spawn(function() if Shop then Shop:buySelected("max") end end)
end })
TShop:CreateButton({ Name = "Buy every item in the list (press twice)", Callback = function()
    task.spawn(function() if Shop then Shop:buyAll() end end)
end })

TShop:CreateSection("Auto buy")
TShop:CreateToggle({ Name = "Keep Amount of this item in stock", CurrentValue = false, Flag = "ShopAuto",
    Callback = function(v) C.ShopAuto = v end })
UI.DBuyEgg = TShop:CreateDropdown({ Name = "Egg to auto buy", Options = {}, CurrentOption = {},
    MultipleOptions = false, Flag = "BuyEgg", Callback = function(o) C.BuyEgg = o[1] end })
TShop:CreateToggle({ Name = "Auto buy + hatch eggs (cheapest egg if none picked above)", CurrentValue = false, Flag = "AutoBuyEggs",
    Callback = function(v) C.AutoBuyEggs = v end })
TShop:CreateInput({ Name = "Never spend below ($)", CurrentValue = "0", PlaceholderText = "0",
    RemoveTextAfterFocusLost = false, Flag = "KeepBucks", Callback = function(t) C.KeepBucks = num(t) end })

    TShop:CreateSection("Purchase protection")
    TShop:CreateInput({Name="Bucks purchase budget per session (0 = unlimited)",CurrentValue="0",Flag="SessionBudget",Callback=function(v) UI.budget=num(v) end})
    UI.Budget=TShop:CreateParagraph({Title="Purchase budget",Content="Counts attempted Bucks shop purchases. Does not cover transfers, manual game purchases or non-Bucks currencies."})

do
local TTransfer = newTab("Transfer", "arrow-left-right")

TTransfer:CreateParagraph({Title="Advanced category",Content="Transfer controls are available in Settings > Interface mode > Advanced. Review recipients and amounts carefully."})
TTransfer:CreateSection("Trading license")
TTransfer:CreateButton({ Name = "Get trading license", Callback = function()
    task.spawn(function() if License then License:get() end end)
end })
UI.PLicense = TTransfer:CreateParagraph({ Title = "License", Content = "—" })

TTransfer:CreateSection("Send bucks (mannequin)")
TTransfer:CreateParagraph({Title="Transfer safety",Content="Transfers move real Bucks. Verify the exact Roblox username and amount. Keep is the balance you want left in your account. Leave automatic sending off unless you explicitly intend to use it."})
TTransfer:CreateInput({ Name = "Player", CurrentValue = "", PlaceholderText = "exact Roblox username",
    RemoveTextAfterFocusLost = false, Flag = "PayTo", Callback = function(t) C.PayTo = t end })
TTransfer:CreateInput({ Name = "Amount ($)", CurrentValue = "0", PlaceholderText = "e.g. 500",
    RemoveTextAfterFocusLost = false, Flag = "PayAmount", Callback = function(t) C.PayAmount = num(t) end })
TTransfer:CreateButton({ Name = "Send now (press twice)", Callback = function()
    task.spawn(function() if Pay then Pay:manual() end end)
end })
TTransfer:CreateToggle({ Name = "Auto send everything above Keep", CurrentValue = false,
    Flag = "PayAuto", Callback = function(v) C.PayAuto = v end })
TTransfer:CreateInput({ Name = "Keep ($)", CurrentValue = "0", PlaceholderText = "0",
    RemoveTextAfterFocusLost = false, Flag = "PayKeep", Callback = function(t) C.PayKeep = num(t) end })
UI.PPay = TTransfer:CreateParagraph({ Title = "Transfer", Content = "—" })

TTransfer:CreateSection("Receive bucks")
TTransfer:CreateButton({ Name = "Put MY mannequin on sale at $100", Callback = function()
    task.spawn(function() if Pay then Pay:sellMine() end end)
end })
TTransfer:CreateParagraph({ Title = "How", Content =
    "The sender buys the outfit on the receiver's mannequin. The game caps it at $100, so $500 = 5 buys. "
    .. "Receiver: own a Mannequin, press the button above. Both in the same server." })

TTransfer:CreateSection("Trade pets to a player")
TTransfer:CreateParagraph({Title="Review before trading",Content="Check the recipient, selected species, version and quantity. Trades can remove pets from your inventory. Protected marks apply only to Pawify's supported transfer and recycling checks, not manual trades."})
TTransfer:CreateInput({ Name = "Player", CurrentValue = "", PlaceholderText = "exact Roblox username",
    RemoveTextAfterFocusLost = false, Flag = "TradeTo", Callback = function(t) C.TradeTo = t end })
UI.DTradeKind = TTransfer:CreateDropdown({ Name = "Pet", Options = {}, CurrentOption = {},
    MultipleOptions = false, Flag = "TradeKind", Callback = function(o) C.TradeKind = o[1] end })
TTransfer:CreateDropdown({ Name = "Version", Options = { "Any", "Regular", "Neon", "Mega" },
    CurrentOption = { "Any" }, MultipleOptions = false, Flag = "TradeVersion",
    Callback = function(o) C.TradeVersion = o[1] or "Any" end })
TTransfer:CreateSlider({ Name = "Pets per trade", Range = { 1, 18 }, Increment = 1, Suffix = " pets",
    CurrentValue = 1, Flag = "TradePer", Callback = function(v) C.TradePer = v end })
TTransfer:CreateInput({ Name = "How many trades", CurrentValue = "1", PlaceholderText = "1",
    RemoveTextAfterFocusLost = false, Flag = "TradeTimes", Callback = function(t) C.TradeTimes = math.max(1, num(t)) end })
TTransfer:CreateButton({ Name = "Start trading (press twice)", Callback = function()
    task.spawn(function() if Trade then Trade:manual() end end)
end })
TTransfer:CreateButton({ Name = "Stop trading", Callback = function()
    if Trade then Trade.stop = true end
end })
UI.PTrade = TTransfer:CreateParagraph({ Title = "Trades", Content = "—" })

TTransfer:CreateSection("Trade requests")
TTransfer:CreateToggle({ Name = "Trade off (nobody can send me trade requests)", CurrentValue = false,
    Flag = "TradeOff", Callback = function(v)
        C.TradeOff = v
        if Trade and Booted.ready then task.spawn(function() Trade:applyOff() end) end
    end })
end

do
    local tab = newTab("Event")
    tab:CreateSection("Event information")
    tab:CreateParagraph({Title="Coming in a future event", Content="This category may be worked on when a new event is released. No event features are active right now."})
end

do
    local TTp = newTab("Teleport", "map-pin")
    local function place(tab, label, dest, spot)
        tab:CreateButton({ Name = label, Callback = function()
            task.spawn(function() if Floor and Floor.teleport then Floor.teleport(dest, spot, label) end end)
        end })
    end
    TTp:CreateToggle({ Name = "Pause the farm 3 min after a teleport (so it doesn't walk you away)",
        CurrentValue = true, Flag = "TpPause", Callback = function(v) C.TpPause = v end })
    TTp:CreateSection("Travel settings")
TTp:CreateToggle({ Name = "Glide instead of teleporting (off = instant TP)", CurrentValue = false,
    Flag = "Glide", Callback = function(v) C.Glide = v end })
TTp:CreateSlider({ Name = "Glide speed", Range = { 60, 400 }, Increment = 10, Suffix = " studs/s",
    CurrentValue = 160, Flag = "GlideSpeed", Callback = function(v) C.GlideSpeed = v end })

    TTp:CreateSection("Places")
    for _, p in ipairs({
        { "🏠  My house", "housing" }, { "🌳  Main map", "MainMap" }, { "🏫  School", "School" },
        { "🏥  Hospital", "Hospital" }, { "💇  Salon", "Salon" }, { "🍕  Pizza Shop", "PizzaShop" },
        { "🐱  Cat Café", "CatCafe" }, { "🍼  Nursery", "Nursery" }, { "🐾  Pet Shop", "PetShop" },
    }) do place(TTp, p[1], p[2], nil) end

end

local TSet = newTab("Settings", "settings-2")

TSet:CreateSection("Appearance")
TSet:CreateDropdown({Name="UI colour", Options={"Pink","Lavender","Cloud","Midnight","Graphite","Blue","Green","Red","DarkGreen","DarkRed","Cyan","Gold"}, CurrentOption={"Midnight"}, MultipleOptions=false, Flag="Theme", Callback=function(o) Window.ModifyTheme(pawifyTheme(o[1] or "Midnight")) end})

TSet:CreateSection("Other")
TSet:CreateToggle({ Name = "Hide popups ($10 cheques, promos, age-up banner, party invites)", CurrentValue = true,
    Flag = "NoPopups", Callback = function(v)
        C.NoPopups = v
        if Popups and Booted.ready then task.spawn(function() Popups:apply() end) end
    end })
TSet:CreateToggle({ Name = "Auto rejoin a new server when stuck (restart farm manually)",
    CurrentValue = false, Flag = "AutoRejoin", Callback = function(v) C.AutoRejoin = v end })
TSet:CreateToggle({ Name = "Auto reconnect after disconnect (restart farm manually)", CurrentValue = false,
    Flag = "AutoReconnect", Callback = function(v) C.AutoReconnect = v end })
TSet:CreateToggle({ Name = "Anti-AFK", CurrentValue = true, Flag = "AntiAFK",
    Callback = function(v) C.AntiAFK = v if Floor then Floor:antiAfk(v) end end })
TSet:CreateButton({ Name = "Rejoin this server", Callback = function()
    if Crowd and not Crowd:public() then
        notify("Rejoin", "Private servers can't be rejoined by script — use your server link.")
        return
    end

    pcall(function()
        game:GetService("TeleportService"):TeleportToPlaceInstance(game.PlaceId, game.JobId, LP)
    end)
end })
TSet:CreateButton({ Name = "Stop script + close UI", Callback = function()
    if _G.__PawifyPetFarm then _G.__PawifyPetFarm.destroy() end
end })

do
    TSet:CreateDropdown({Name="Language",Options={"English","Deutsch"},CurrentOption={"English"},Flag="UILanguage",Callback=function(v) Window:SetLanguage(v[1]) end})
    TSet:CreateParagraph({Title="Language",Content="English / Deutsch — category names and selected controls only. Game data and detailed settings remain in English."})
    local tab = newTab("Dashboard")
    tab:CreateSection("Getting started")
    tab:CreateParagraph({Title="Welcome to Pawify",Content="1. Open Pets to view your pet choices. 2. Open Farm to review controls. 3. Check Dashboard for session status. Use Settings for Advanced mode and Support to find features."})
    tab:CreateSection("Session overview")
    UI.DOverview = tab:CreateParagraph({Title="Session overview",Content="Waiting for game data…"})
    UI.DPets = tab:CreateParagraph({Title="Pets and needs",Content="Loading…"})
    UI.DActual = tab:CreateParagraph({Title="Actual equipped pets",Content="Waiting for game data…"})
    UI.DMoney = tab:CreateParagraph({Title="Bucks and potions",Content="Loading…"})
    UI.DSafety = tab:CreateParagraph({Title="Active features",Content="Loading…"})
    UI.InventoryOverview=tab:CreateParagraph({Title="Inventory overview",Content="Loading…"})
    tab:CreateSection("Session history")
    UI.HistoryOverview=tab:CreateParagraph({Title="Local session history",Content="Loading…"})
    tab:CreateToggle({Name="Mini dashboard when hidden",CurrentValue=false,Flag="MiniDashboard",Callback=function(v) UI.miniEnabled=v; Window:MiniStats("") end})
    tab:CreateButton({Name="Save current session snapshot",Callback=function() if UI.saveHistory then UI.saveHistory(true) end end})
    local tools = newTab("Tools")
    tools:CreateSection("Display and performance")
    tools:CreateParagraph({Title="Display tools",Content="Performance mode can hide the game display to reduce rendering work. Use Restore display to exit. FPS caps depend on available device support. Camera reset restores ordinary camera settings."})
tools:CreateToggle({ Name = "Remove other players in public servers (less lag, only on your screen)",
    CurrentValue = true, Flag = "HidePlayers", Callback = function(v)
        C.HidePlayers = v
        if Crowd and Booted.ready then task.spawn(function() Crowd:tick() end) end
    end })
tools:CreateDropdown({ Name = "FPS cap (needs setfpscap)", Options = { "Off", "3", "5", "10", "15", "30", "60" },
    CurrentOption = { "Off" }, MultipleOptions = false, Flag = "FPSCap", Callback = function(o)
        local v = tonumber(o[1])
        if not v then return end
        local cap = setfpscap or (getgenv and getgenv().setfpscap)
        if cap then pcall(cap, v) else notify("FPS cap", "This executor has no setfpscap.") end
    end })

    if type(setfpscap or (getgenv and getgenv().setfpscap))~="function" then tools:CreateParagraph({Title="FPS limit unavailable",Content="This device does not expose an FPS limit control."}) end
    UI.Performance = tools:CreateToggle({Name="Black Screen / Performance Mode",CurrentValue=false,Callback=function(v)
        Window:SetPerformance(v)
    end})
    tools:CreateButton({Name="Restore normal camera",Callback=function()
        if UI.restoreRayfieldZoom then UI.restoreRayfieldZoom() end
        local camera=Workspace.CurrentCamera
        local humanoid=LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
        if camera and humanoid then camera.CameraType=Enum.CameraType.Custom; camera.CameraSubject=humanoid end
    end})
    local configs=newTab("Configs")
    configs:CreateSection("Settings storage")
    configs:CreateParagraph({Title="How to use configurations",Content="Choose a name and Save named config to store your settings locally. Select a saved profile to load or delete it. Review settings after loading; webhook URLs are never stored in profiles."})
configs:CreateToggle({ Name = "Save my settings for this account (restored at every start)", CurrentValue = true,
    Flag = "SaveSettings", Callback = function(v) C.SaveSettings = v end })

    configs:CreateSection("Safe local presets")
    configs:CreateButton({Name="Everything off",Callback=function()
        UI.paused=true
        for _,k in ipairs({"BabyFarm","PetFarm","HatchEggs","AutoBuyEggs","ShopAuto","AutoBuyFood","PrefBuy","AutoPen","PenClaim","PenEggs","Potion","BucksPotion","AgingPotion","Neon","Mega","ReleaseAuto","PayAuto","AutoRejoin","AutoReconnect"}) do
            if UI.flags[k] then UI.flags[k]:Set(false) end
        end
        if UI.Pause then UI.Pause:Set(true) end
        notify("Preset","Automatic farm switches turned off. Review settings before resuming.")
    end})
    UI.ProfileInput=configs:CreateInput({Name="Config name",CurrentValue="",PlaceholderText="My settings",Callback=function(v) UI.profileName=v end})
    UI.ProfileList=configs:CreateDropdown({Name="Saved configs",Options={},CurrentOption={},Callback=function(v) if v[1] then UI.ProfileInput:Set(v[1]) end end})
    configs:CreateButton({Name="Refresh saved configs",Callback=function() UI.refreshProfiles(true) end})
    configs:CreateButton({Name="Save named config",Callback=function() UI.profile("save") end})
    configs:CreateButton({Name="Load named config",Callback=function() UI.profile("load") end})
    configs:CreateButton({Name="Delete named config (press twice)",Callback=function() UI.profile("delete") end})
    configs:CreateParagraph({Title="Local configs",Content="Saved only on this device. Automatic transfers and recycling are never activated by loading a config."})
    local support=newTab("Support")
    support:CreateSection("Getting help")
    support:CreateParagraph({Title="Pawify support",Content="For a UI problem, note the category, control, expected behavior and what actually happened. Include your device type and a screenshot if useful. For community information, see Discord."})
    support:CreateParagraph({Title="Before sharing a report",Content="Review copied reports for private information before sending them. Never share a Discord webhook URL, account password or authentication token."})
    support:CreateSection("Local diagnostics")
    UI.PLog=support:CreateParagraph({Title="Recent activity log",Content="—"})
    support:CreateButton({Name="Copy Problem Report",Callback=function()
        local result={"Pawify Pet Farm — local report", "Status: "..tostring(S.status), "Pet tasks: "..tostring(S.petDone), "Baby tasks: "..tostring(S.babyDone)}
        for i=math.min(120,#S.log),1,-1 do result[#result+1]=S.log[i] end
        for _,v in ipairs(UI.recent) do result[#result+1]=v end
        local report=table.concat(result,"\n")
        local copy=setclipboard or toclipboard
        if type(copy)=="function" and pcall(copy,report) then notify("Problem report","Copied locally. Review before sharing.")
        else UI.Report:Set({Title="Problem report",Content=report}) end
    end})
    UI.Report=support:CreateParagraph({Title="Problem report",Content="Copy or view recent local errors here."})
    support:CreateParagraph({Title="Privacy and safety",Content="No developer telemetry, remote settings, or external UI loader. Optional Discord notifications go only to the webhook you enter. Settings are saved locally. Transfers, recycling, purchases and potion use can change real inventory; review before enabling."})
    do
        local discord=newTab("Discord")
        local W={url="",enabled=false,live=false,liveEpoch=0,liveBase=nil,interval=30,includeName=false,alerts=false,busy=false,lastSend=-math.huge,errorCount=0,reportedErrors=0,nextSummary=math.huge,nextAlert=0}
        UI.Webhook=W
        discord:CreateSection("Pawify community")
        discord:CreateParagraph({Title="Official Discord contact",Content="ItsWhiteSpray on discord"})
        discord:CreateParagraph({Title="Official Pawify Discord server",Content="Join the community for support, announcements and updates.\nhttps://discord.gg/CCYMxjxBXt"})
        discord:CreateButton({Name="Join Discord - Copy Invite",Callback=function()
            local invite="https://discord.gg/CCYMxjxBXt"
            local copy=setclipboard or toclipboard
            if type(copy)=="function" and pcall(copy,invite) then
                notify("Discord","Invite copied. Paste it into Safari or your browser to join.")
            else notify("Discord","Open this invite in your browser: "..invite) end
        end})
        discord:CreateSection("Your Discord notifications")
        discord:CreateParagraph({Title="How to set up a webhook",Content="1. In Discord, open a server and channel you manage.\n2. Open channel settings > Integrations > Webhooks (you may need Manage Webhooks permission).\n3. Create a webhook and copy its URL.\n4. Paste it below, press Send test message, then enable your preferred notifications.\nA server invite is not a webhook URL."})
        discord:CreateParagraph({Title="Privacy",Content="Optional. Sends session totals and opt-in live reward/activity updates only to your own Discord webhook. Your URL is kept in memory for this run, not saved in settings or configs. Keep the URL private. No developer destination, raw logs, inventory lists or account IDs are sent."})
        W.status=discord:CreateParagraph({Title="Webhook status",Content="Off — enter your own webhook URL."})
        W.connection=discord:CreateParagraph({Title="Connection",Content="Not tested — enter your webhook and send a test."})
        function W:show(message)
            ui(function() if alive() then
                self.status:Set({Title="Webhook status",Content=message})
                local state
                if message:find("Delivered",1,true)==1 then state="Connected — last delivery confirmed."
                elseif message:find("Sending",1,true)==1 then state="Sending — waiting for Discord."
                elseif message:find("URL accepted",1,true)==1 then state="Not tested — send a test message."
                elseif message:find("cleared",1,true) or message:find("No valid URL",1,true) then state="Not connected."
                elseif message:find("Delivery failed",1,true) or message:find("Discord returned",1,true) or message:find("rate limited",1,true) or message:find("unavailable",1,true) then state="Delivery problem — see status below." end
                if state then self.connection:Set({Title="Connection",Content=state}) end
            end end)
        end
        function W:valid(url)
            if type(url)~="string" or #url>300 then return false end
            local id,token=url:match("^https://discord%.com/api/webhooks/(%d+)/([%w_%-]+)$")
            return id~=nil and #id>=15 and #id<=22 and #token>=20
        end
        W.input=discord:CreateInput({Name="Discord webhook URL (not saved)",CurrentValue="",PlaceholderText="https://discord.com/api/webhooks/...",RemoveTextAfterFocusLost=true,Callback=function(v)
            v=tostring(v or ""):match("^%s*(.-)%s*$") or ""
            W.url=""
            if W.toggle then W.toggle:Set(false) end
            if W.liveToggle then W.liveToggle:Set(false) end
            if W.alertToggle then W.alertToggle:Set(false) end
            if W:valid(v) then
                W.url=v
                W:show("URL accepted for this session. Send a test, then enable notifications.")
            else W:show("No valid URL set. Enter your own https://discord.com/api/webhooks/... URL.") end
        end})
        W.toggle=discord:CreateToggle({Name="Enable periodic Discord summaries",CurrentValue=false,Callback=function(v)
            W.enabled=v and W:valid(W.url)
            if v and not W.enabled then
                W.toggle:Set(false)
                W:show("Enter a valid Discord webhook URL first.")
                return
            end
            W.nextSummary=W.enabled and (os.clock()+W.interval*60) or math.huge
            W:show(W.enabled and ("Enabled — every "..W.interval.." minutes.") or "Automatic notifications off.")
        end})
        discord:CreateDropdown({Name="Summary interval",Options={"15 minutes","30 minutes","60 minutes"},CurrentOption={"30 minutes"},Callback=function(v)
            W.interval=tonumber(tostring(v[1] or "30"):match("%d+")) or 30
            if W.enabled then W.nextSummary=os.clock()+W.interval*60 end
        end})
        discord:CreateToggle({Name="Include Roblox username (optional)",CurrentValue=false,Callback=function(v) W.includeName=v end})
        W.alertToggle=discord:CreateToggle({Name="Independent error alerts (count only, at most every 5 min)",CurrentValue=false,Callback=function(v)
            W.alerts=v and W:valid(W.url); W.reportedErrors=W.errorCount; W.nextAlert=os.clock()+300
            if v and not W.alerts then W.alertToggle:Set(false); W:show("Enter a valid Discord webhook URL first.") end
        end})
        W.filters={tasks=true,bucks=true,potions=true,growth=true}
        discord:CreateSection("Live notification options")
        discord:CreateParagraph({Title="Choose what to receive",Content="Live notifications report newly observed activity. Category switches control which live changes are included. Periodic summaries and independent error alerts are separate. Messages can be batched to avoid spam."})
        W.delivery={}
        W.deliveryInfo=discord:CreateParagraph({Title="Delivery history",Content="No deliveries yet."})
        function W:recordDelivery(kind,result)
            table.insert(self.delivery,1,os.date("%H:%M:%S").." · "..kind.." · "..result)
            if #self.delivery>8 then table.remove(self.delivery) end
            ui(function() self.deliveryInfo:Set({Title="Delivery history",Content=table.concat(self.delivery,"\n")}) end)
        end
        for _,entry in ipairs({{"tasks","Task completions"},{"bucks","Bucks changes"},{"potions","Potion changes"},{"growth","Pet growth, hatches and fusions"}}) do
            local key,label=entry[1],entry[2]
            discord:CreateToggle({Name="Live: "..label,CurrentValue=true,Callback=function(v) W.filters[key]=v; W.liveEpoch+=1; W.liveBase=W:activitySnapshot() end})
        end
        discord:CreateToggle({Name="Include equipped pet names (optional)",CurrentValue=false,Callback=function(v) W.includePets=v end})
        local function number(v) return tostring(math.max(0,math.floor(tonumber(v) or 0))) end
        local activityFields={
            {"petDone","Pet tasks completed"}, {"babyDone","Baby tasks completed"},
            {"gain","Bucks gained"}, {"spent","Bucks spent"}, {"potGain","Age-Up Potions gained"},
            {"potions","Potions used"}, {"ageUps","Age-ups"}, {"grown","Pets reached Full Grown"},
            {"hatched","Eggs hatched"}, {"neons","Neons made"}, {"megas","Megas made"}
        }
        function W:activitySnapshot()
            local snap=self.snapshot
            if not snap then return nil end
            return {petDone=S.petDone,babyDone=S.babyDone,gain=snap.gain,spent=snap.spent,
                potGain=snap.potGain,potions=S.potions,ageUps=S.ageUps,grown=S.grown,
                hatched=S.hatched,neons=S.neons,megas=S.megas,bucks=snap.bucks,pots=snap.pots}
        end
        function W:activityDelta(sample)
            if not self.liveBase or not sample then return nil end
            local delta={}
            for _,entry in ipairs(activityFields) do
                local k=entry[1]
                local n=math.floor((tonumber(sample[k]) or 0)-(tonumber(self.liveBase[k]) or 0))
                local group=(k=="petDone" or k=="babyDone") and "tasks" or (k=="gain" or k=="spent") and "bucks" or (k=="potGain" or k=="potions") and "potions" or "growth"
                if n>0 and self.filters[group] then delta[k]=n end
            end
            return next(delta) and delta or nil
        end
        discord:CreateSection("Send notifications")
        W.liveToggle=discord:CreateToggle({Name="Live task and reward notifications",CurrentValue=false,Callback=function(v)
            W.liveEpoch+=1
            W.live=v and W:valid(W.url)
            W.liveBase=W.live and W:activitySnapshot() or nil
            if v and not W.live then
                W.liveToggle:Set(false)
                W:show("Enter a valid Discord webhook URL first.")
                return
            end
            W:show(W.live and "Live activity enabled (batched, at least 10 seconds between sends)." or "Live activity off.")
        end})
        discord:CreateParagraph({Title="Live activity",Content="Sends new task completions, Bucks gained/spent, potions gained/used, age-ups, Full Grown pets, hatches and Neon/Mega creation. Changes within the send interval are combined. Balance changes are observed totals, not attributed to a specific task. No historical activity is sent when enabled."})
        function W:canAuto(kind)
            if kind=="activity" then return self.live end
            if kind=="alert" then return self.alerts end
            return self.enabled
        end
        function W:send(kind,automatic,sample,delta)
            if not alive() then return false end
            if automatic and not self:canAuto(kind) then return false end
            if not self:valid(self.url) then self:show("Enter a valid webhook URL first."); return false end
            if self.busy or os.clock()-self.lastSend<10 then
                if not automatic then self:show("Please allow 10 seconds between sends (or wait for the pending request).") end
                return false
            end
            local req=(type(request)=="function" and request) or (type(http_request)=="function" and http_request)
                or (type(syn)=="table" and syn.request) or (type(http)=="table" and http.request)
            if type(req)~="function" then self:show("HTTP requests are unavailable on this executor."); return false end
            local title,fields="Pawify Pet Farm",{}
            local function field(name,value) fields[#fields+1]={name=name,value=tostring(value),inline=true} end
            if kind=="test" then
                title="Pawify Pet Farm — test notification"
                field("Connection","Your webhook received this test.")
            elseif kind=="alert" then
                title="Pawify Pet Farm — error alert"
                field("New client errors",number(self.errorCount-self.reportedErrors))
                field("Details","Open Support > Copy Problem Report locally for details.")
            elseif kind=="activity" then
                if not sample or not delta then return false end
                title="Pawify Pet Farm — live activity"
                for _,entry in ipairs(activityFields) do
                    local k,label=entry[1],entry[2]
                    if delta[k] then
                        local prefix=(k=="gain" or k=="spent") and "$" or ""
                        field(label,(k=="spent" and "-" or "+")..prefix..number(delta[k]))
                    end
                end
                if self.filters.bucks then field("Current Bucks balance","$"..number(sample.bucks)) end
                if self.filters.potions then field("Age-Up Potions owned",number(sample.pots)) end
            else
                title="Pawify Pet Farm — session summary"
                local up=math.max(0,math.floor(os.clock()-S.start))
                field("Runtime",string.format("%dh %02dm %02ds",math.floor(up/3600),math.floor(up/60)%60,up%60))
                field("Farm",UI.paused and "Paused" or ((C.PetFarm or C.BabyFarm) and "Enabled" or "Off"))
                field("Pet tasks",number(S.petDone)); field("Baby tasks",number(S.babyDone))
                if self.snapshot then
                    field("Bucks balance",number(self.snapshot.bucks)); field("Bucks gained",number(self.snapshot.gain))
                    field("Age-Up Potions",number(self.snapshot.pots)); field("Potions gained",number(self.snapshot.potGain))
                end
                field("Age-ups",number(S.ageUps)); field("Full Grown",number(S.grown))
                field("Eggs hatched",number(S.hatched)); field("Neons / Megas",number(S.neons).." / "..number(S.megas))
                field("Client errors this session",number(self.errorCount))
            end
            if self.includeName and kind~="test" then field("Roblox username",LP.Name) end
            if self.includePets and (kind=="summary" or kind=="activity") and self.petNames then field("Equipped pets",self.petNames:sub(1,900)) end
            local hs=game:GetService("HttpService")
            local ok,body=pcall(hs.JSONEncode,hs,{username="Pawify Pet Farm",allowed_mentions={parse={}},embeds={{title=title,color=10840794,fields=fields}}})
            if not ok then self:show("Could not encode notification."); return false end
            local destination=self.url
            local errorSample=self.errorCount
            local liveEpoch=self.liveEpoch
            self.busy=true; self.lastSend=os.clock()
            self:show("Sending "..kind.."…")
            task.spawn(function()
                if not alive() or self.url~=destination or (automatic and not self:canAuto(kind)) or (kind=="activity" and self.liveEpoch~=liveEpoch) then self.busy=false; return end
                local success,response=pcall(req,{Url=destination,Method="POST",Headers={["Content-Type"]="application/json"},Body=body})
                self.busy=false
                if not alive() or self.url~=destination then return end
                local code=success and type(response)=="table" and tonumber(response.StatusCode or response.Status) or nil
                self:recordDelivery(kind,code and ("HTTP "..code) or "Failed")
                if code and code>=200 and code<300 then
                    if kind=="alert" then self.reportedErrors=math.max(self.reportedErrors,errorSample) end
                    if kind=="activity" and self.live and self.liveEpoch==liveEpoch then self.liveBase=sample end
                    self:show("Delivered "..kind.." at "..os.date("%H:%M:%S"))
                elseif code==429 then
                    self.lastSend=os.clock()+60
                    self:show("Discord rate limited the request. Wait at least a minute.")
                else self:show(code and ("Discord returned HTTP "..tostring(code)..". Check your webhook.") or "Delivery failed. Check executor HTTP support and your connection.") end
            end)
            return true
        end
        discord:CreateButton({Name="Send test message",Callback=function() W:send("test",false) end})
        discord:CreateButton({Name="Send summary now",Callback=function() W:send("summary",false) end})
        discord:CreateButton({Name="Clear webhook and disable notifications",Callback=function()
            W.url=""; W.toggle:Set(false); W.liveToggle:Set(false); W.alertToggle:Set(false); W:show("Webhook cleared. Automatic notifications off.")
        end})
        discord:CreateParagraph({Title="Included in summaries",Content="Runtime, farm enabled/paused status, completed pet and baby tasks, Bucks balance and gains, Age-Up Potion totals and gains, age-ups, grown pets, hatched eggs, Neon/Mega counts and client error count. Username only if enabled. No automatic messages until you enable them."})
        function W:tick()
            if not (self.enabled or self.live or self.alerts) or self.busy then return end
            local now=os.clock()
            local sample=self.live and self:activitySnapshot() or nil
            if self.live and not self.liveBase and sample then self.liveBase=sample end
            if now-self.lastSend<10 then return end
            if self.enabled and now>=self.nextSummary then
                if self:send("summary",true) then self.nextSummary=now+self.interval*60 end
            elseif self.alerts and now>=self.nextAlert and self.errorCount>self.reportedErrors then
                if self:send("alert",true) then self.nextAlert=now+300 end
            elseif self.live then
                local delta=self:activityDelta(sample)
                if delta then self:send("activity",true,sample,delta) end
            end
        end
    end
    local rewards=newTab("Rewards")
    rewards:CreateSection("Reward trackers")
    rewards:CreateParagraph({Title="How this page works",Content="This page shows quests, gifts, bait and lure information when game data is available. These are status displays, not automatic claim buttons."})
    UI.RewardQuests=rewards:CreateParagraph({Title="Daily quest progress",Content="Waiting for game data…"})
    UI.RewardLure=rewards:CreateParagraph({Title="Box Lure status",Content="Waiting for game data…"})
    UI.RewardGifts=rewards:CreateParagraph({Title="Gift inventory",Content="Waiting for game data…"})
    UI.RewardBaits=rewards:CreateParagraph({Title="Bait inventory",Content="Waiting for game data…"})
    UI.RewardSummary=rewards:CreateParagraph({Title="Reward overview",Content="Waiting for game data…"})
    rewards:CreateParagraph({Title="Reward information",Content="View available rewards here. Claim rewards in Adopt Me; these trackers do not claim or consume items."})
    Window:FinishV14()
end

local G = { ready = false }

function G.asGame(fn, ...)
    local args = table.pack(...)
    local res
    task.spawn(function()
        pcall(function() (setthreadidentity or set_thread_identity or setidentity)(2) end)
        res = table.pack(pcall(fn, table.unpack(args, 1, args.n)))
    end)
    local t0 = os.clock()
    while not res and os.clock() - t0 < 10 do task.wait() end
    if not res then return false, "timeout" end
    return table.unpack(res, 1, res.n)
end

local function loadGame()
    local load = require(RS:WaitForChild("Fsys")).load
    G.load = load
    G.CD     = load("ClientData")
    G.IM     = load("InteriorsM")
    G.FMT    = load("FurnitureModelTracker")
    G.EP     = load("EquippedPets")
    G.IDB    = load("InventoryDB")
    G.FDB    = load("FurnitureDB")
    G.Pots   = load("PetPotionEffectsDB")
    G.Lock   = load("BackpackLockTracker")
    G.UIM    = load("UIManager")
    local okW, CWC = pcall(load, "CharWrapperClient")
    G.CWC = okW and CWC or nil
    local okE, E = pcall(load, "AdoptMeEnums/PetEntities/PetObjectCreatorType")
    G.FOOD = (okE and E and E.PetFood) or "__Enum_PetObjectCreatorType_2"
    G.TOY  = (okE and E and E.DroppableToy) or "__Enum_PetObjectCreatorType_1"
    G.AFH  = require(RS.new.modules.Ailments.Helpers.AilmentsFurnitureHelper)
    G.ADB  = require(RS.new.modules.Ailments.AilmentsDB)
    G.AC   = require(RS.new.modules.Ailments.AilmentsClient)
    local okR, prc = pcall(function() return require(RS.new.modules.PetRecycler.PetRecyclerCalculator) end)
    G.PRC = okR and prc or nil
    local okL, tlh = pcall(load, "TradeLicenseHelper")
    G.TLH = okL and tlh or nil

    G.HouseClient = load("HouseClient")
    G.TS = game:GetService("TweenService")
    G.PFS = game:GetService("PathfindingService")
    G.FP   = load("FurniturePlacer")
    G.DL   = load("DownloadClient")

    local okP, PIH = pcall(require, RS.new.modules.Ailments.Helpers.PreferenceItemHelper)
    G.PIH  = okP and PIH or nil
    local okM, RMH = pcall(load, "ResourceMultiplierHelper")
    G.RMH  = okM and RMH or nil
    local okH, hot = require(RS.new.modules.HotspotsByInterior).get_client():await()
    G.Hot = (okH and type(hot) == "table") and hot or { ailments = {}, items = {} }
    G.API = RS:WaitForChild("API")
    G.ready = true
end

local function remote(name)
    local r = G.API and G.API:FindFirstChild(name)
    if not r then log("missing remote " .. name) end
    return r
end
local function fire(name, ...)
    local r = remote(name)
    if not r then return false end
    return pcall(r.FireServer, r, ...)
end
local function invoke(name, ...)
    local r = remote(name)
    if not r then return false end
    if name == "ShopAPI/BuyItem" then
        local category, kind, opts = ...
        local item = G.IDB and G.IDB[category] and G.IDB[category][kind]
        local cost = item and tonumber(item.cost)
        local count = type(opts)=="table" and tonumber(opts.buy_count) or 1
        if UI.budget > 0 and (not item or not cost or cost < 0 or not count or count < 1) then
            log("Purchase budget: unknown price — blocked")
            return false,"unknown price"
        end
        if item and cost and cost >= 0 and not item.currency_id and count and count >= 1 then
            local amount = cost * count
            if UI.budget > 0 and UI.reservedBucks + amount > UI.budget then
                log("Purchase budget reached — blocked "..tostring(kind))
                return false,"budget reached"
            end
            UI.reservedBucks += amount
        end
    end
    return pcall(r.InvokeServer, r, ...)
end

local function me()
    if not G.CD then return nil end
    local ok, all = pcall(G.CD.get_data)
    return ok and type(all) == "table" and all[LP.Name] or nil
end
local function team()
    if not G.CD then return "?" end
    local ok, t = pcall(G.CD.get, "team")
    return ok and tostring(t) or "?"
end
local function location()
    if not G.IM then return "?" end
    local ok, l = pcall(G.IM.get_current_location)
    return ok and type(l) == "table" and l.destination_id or "?"
end
local function houseOwner()
    if not G.HouseClient then return nil end
    local ok, o = pcall(G.HouseClient.get_current_house_owner)
    return ok and o or nil
end
local function balance(currency)
    local d = me()
    return d and tonumber(d[currency or "money"]) or 0
end
local function bucks() return balance(nil) end
local function char()
    local c = LP.Character
    return c, c and c:FindFirstChild("HumanoidRootPart"), c and c:FindFirstChildOfClass("Humanoid")
end
local function unseat()
    local _, _, hum = char()
    if hum and hum.Sit then hum.Sit = false hum.Jump = true end
end
local function isLocked(item)
    local ok, r = pcall(G.Lock.is_locked, item)
    return ok and r == true
end

local function petInfo(e)
    local pr = e.properties or {}
    local db = G.IDB.pets[e.id]
    return {
        unique = e.unique, id = e.id, item = e,
        name = (db and db.name) or e.id,
        age = tonumber(pr.age) or 1,
        xp = tonumber(pr.xp) or 0,
        neon = pr.neon == true, mega = pr.mega_neon == true,
        fly = pr.flyable == true, ride = pr.rideable == true,
        rarity = RARITY_RANK[db and db.rarity or ""] or 0,
        egg = (db and db.is_egg) == true,
        hatchAt = db and tonumber(db.xp_to_hatch) or nil,
        temp = (db and db.temporary) == true,
        noPotion = (db and db.cannot_feed_potions) == true,
    }
end

local function allPets()
    local d, out = me(), {}
    if not d then return out end
    for _, e in pairs(d.inventory.pets or {}) do out[#out + 1] = petInfo(e) end
    return out
end

local function petByUnique(u)
    if not u then return nil end
    local d = me()
    local e = d and d.inventory.pets and d.inventory.pets[u]
    if e then return petInfo(e) end
    for _, x in pairs(d and d.inventory.pets or {}) do
        if x.unique == u then return petInfo(x) end
    end
    return nil
end

function UI.markPath() return "PawifyPetFarm/petmarks_"..tostring(LP.UserId)..".json" end
function UI.loadMarks()
    if type(isfile)~="function" or type(readfile)~="function" then UI.markStorage="Memory only"; UI.petMarksReady=true; return end
    local ok=pcall(function()
        if isfile(UI.markPath()) then
            local data=game:GetService("HttpService"):JSONDecode(readfile(UI.markPath()))
            assert(type(data)=="table" and type(data.favorites)=="table" and type(data.protectedPets)=="table")
            for _,key in ipairs({"favorites","protectedPets"}) do
                for id,v in pairs(data[key]) do if type(id)=="string" and v==true then UI[key][id]=true end end
            end
        end
    end)
    UI.petMarksReady=ok
    UI.markStorage=ok and "Local storage" or "Could not read protection file; recycling and pet transfer blocked"
end
function UI.saveMarks()
    local ok=pcall(function()
        assert(type(writefile)=="function" and type(isfolder)=="function" and type(makefolder)=="function")
        if not isfolder("PawifyPetFarm") then makefolder("PawifyPetFarm") end
        writefile(UI.markPath(),game:GetService("HttpService"):JSONEncode({favorites=UI.favorites,protectedPets=UI.protectedPets}))
    end)
    UI.markStorage=ok and "Saved locally" or "Memory only — changes may not survive restart"
end
function UI.markPet(key)
    if not UI.petMarksReady then notify("Pet marks","Protection file unavailable; no changes made."); return end
    local id=UI.markMap and UI.markMap[UI.markChoice]
    local p=id and petByUnique(id)
    if not p then notify("Pet marks","Select an owned pet first."); return end
    UI[key][id]=not UI[key][id] or nil
    UI.saveMarks(); UI.markSignature=nil
    notify("Pet marks",p.name..(UI[key][id] and " marked" or " unmarked"))
    refreshLists("")
end
function UI.renderMarks()
    local labels,map,rarities={}, {}, {}
    local total,regular,neon,mega,eggs,full,fav,protected=0,0,0,0,0,0,0,0
    local search=tostring(UI.markSearch or ""):lower()
    for _,p in ipairs(allPets()) do
        total+=1; if p.egg then eggs+=1 elseif p.mega then mega+=1 elseif p.neon then neon+=1 else regular+=1 end
        if not p.egg and p.age>=6 then full+=1 end
        local db=G.IDB.pets[p.id]; local rarity=tostring(db and db.rarity or "unknown")
        rarities[rarity]=(rarities[rarity] or 0)+1
        if UI.favorites[p.unique] then fav+=1 end
        if UI.protectedPets[p.unique] then protected+=1 end
        if not p.egg and (search=="" or p.name:lower():find(search,1,true)) then
            local label=p.name.." · "..(p.mega and "Mega" or p.neon and "Neon" or "Regular").." ["..tostring(p.unique).."]"
            labels[#labels+1]=label; map[label]=p.unique
        end
    end
    table.sort(labels,function(a,b) local af,bf=UI.favorites[map[a]]==true,UI.favorites[map[b]]==true; if af~=bf then return af end; return a<b end)
    local signature=table.concat(labels,"\0"); local selected=UI.markChoice and map[UI.markChoice]
    local info=string.format("Favorites: %d | Protected: %d\n%s",fav,protected,UI.markStorage or "Loading")
    if selected then info..="\nSelected: "..(UI.favorites[selected] and "Favorite" or "Not favorite").." / "..(UI.protectedPets[selected] and "Protected" or "Not protected") end
    local rarityLines={}; for k,n in pairs(rarities) do rarityLines[#rarityLines+1]=k..": "..n end; table.sort(rarityLines)
    ui(function()
        UI.markMap=map
        if UI.markSignature~=signature then UI.markSignature=signature; UI.MarkPick:Refresh(labels,true) end
        UI.MarkInfo:Set({Title="Pet marks",Content=info})
        UI.InventoryOverview:Set({Title="Inventory overview",Content=string.format("Total: %d | Eggs: %d\nRegular: %d | Neon: %d | Mega: %d\nFull Grown: %d\n%s",total,eggs,regular,neon,mega,full,table.concat(rarityLines," · "))})
    end)
end
local function equippedPets()
    local d, out = me(), {}
    for _, v in pairs(d and d.equip_manager and d.equip_manager.pets or {}) do
        out[#out + 1] = type(v) == "table" and v.unique or v
    end
    return out
end

local function wrapperOf(u)
    local ok, w = pcall(G.EP.get_wrapper_from_unique, u)
    return ok and w and w.char and w or nil
end

local function maxPets()
    local ok, n = pcall(G.EP.get_max_equip_count)
    return ok and tonumber(n) or 1
end

local function setEquipped(list)
    local want = {}
    for _, u in ipairs(list) do want[u] = true end
    local eq = equippedPets()
    local same = #eq == #list
    for _, u in ipairs(eq) do if not want[u] then same = false end end
    if same then
        local out = true
        for _, u in ipairs(list) do if not wrapperOf(u) then out = false end end
        if out then return true end
    end
    for _, u in ipairs(eq) do
        if not want[u] then invoke("ToolAPI/Unequip", u) task.wait(0.3) end
    end
    local _, hrp = char()
    for i, u in ipairs(list) do
        if not table.find(equippedPets(), u) then
            invoke("ToolAPI/Equip", u, {
                spawn_cframe = hrp and hrp.CFrame * CFrame.new(i * 3 - 4.5, 0, -4) or nil,
                equip_as_last = i > 1,
            })
            task.wait(0.4)
        end
    end
    for _ = 1, 15 do
        local out = true
        for _, u in ipairs(list) do if not wrapperOf(u) then out = false end end
        if out then return true end
        task.wait(0.2)
    end
    return wrapperOf(list[1]) ~= nil
end

Kinds = { labelToId = {}, all = {}, ready = false }

function Kinds:build()
    local agg = {}
    for _, p in ipairs(allPets()) do
        if not p.egg then
            local a = agg[p.id]
            if not a then
                a = { id = p.id, name = p.name, n = 0 }
                agg[p.id] = a
            end
            a.n += 1
        end
    end
    local rows, seen = {}, {}
    for _, a in pairs(agg) do rows[#rows + 1] = a end
    table.sort(rows, function(x, y) if x.n ~= y.n then return x.n > y.n end return x.name < y.name end)
    local map = {}
    for _, a in ipairs(rows) do
        local label = a.name
        if seen[label] then label = a.name .. " (" .. a.id .. ")" end
        seen[label] = true
        a.label = label
        map[label] = a.id
    end
    self.all, self.labelToId, self.ready = rows, map, true
end

function Kinds:idOf(label)
    if not label or label == "Any" then return nil end
    return self.labelToId[label]
end

function Kinds:refresh(filter)
    local f = tostring(filter or ""):lower()
    local opts = {}
    for _, a in ipairs(self.all) do
        if f == "" or a.label:lower():find(f, 1, true) or a.id:lower():find(f, 1, true) then
            opts[#opts + 1] = a.label
            if #opts >= 150 then break end
        end
    end
    local withAny = { "Any" }
    for _, o in ipairs(opts) do withAny[#withAny + 1] = o end
    ui(function()
        UI.DPetKind:Refresh(withAny)
        UI.DNeonKinds:Refresh(opts)
        if UI.DPotionKinds then UI.DPotionKinds:Refresh(opts) end
        if UI.DFarmKinds then UI.DFarmKinds:Refresh(opts) end
        if UI.DPenPriority then UI.DPenPriority:Refresh(opts) end
        if UI.DPenExclude then UI.DPenExclude:Refresh(opts) end
        UI.DPriority:Refresh(opts)
        UI.DReleaseKinds:Refresh(opts)
        UI.DTradeKind:Refresh(opts)

    end)
end

PetList = { labelToUnique = {}, ready = false }

local function versionPrefix(p) return p.mega and "Mega " or (p.neon and "Neon " or "") end

function PetList:refresh(filter)
    local f = tostring(filter or ""):lower()
    local rows = {}
    local rarity=UI.rayPetRarity or "All"; local age=UI.rayPetAge or "All"; local version=UI.rayPetVersion or "All"
    local rarityNames={Common=1,Uncommon=2,Rare=3,["Ultra-Rare"]=4,Legendary=5}
    for _, p in ipairs(allPets()) do
        local rarityOK=rarity=="All" or p.rarity==rarityNames[rarity]
        local ageOK=age=="All" or (age=="Growing" and p.age<6) or (age=="Full Grown" and p.age>=6)
        local versionOK=version=="All" or (version=="Regular" and not p.neon and not p.mega) or (version=="Neon" and p.neon and not p.mega) or (version=="Mega" and p.mega) or (version=="Favorites" and UI.favorites[p.unique]) or (version=="Protected" and UI.protectedPets[p.unique])
        if not p.egg and rarityOK and ageOK and versionOK and (f == "" or p.name:lower():find(f, 1, true) or p.id:lower():find(f, 1, true)) then
            rows[#rows + 1] = p
        end
    end
    table.sort(rows, function(a, b)
        local af,bf=UI.favorites[a.unique]==true,UI.favorites[b.unique]==true
        if af~=bf then return af end
        local ga, gb = a.age >= 6, b.age >= 6
        if ga ~= gb then return gb end
        if a.rarity ~= b.rarity then return a.rarity > b.rarity end
        if a.name ~= b.name then return a.name < b.name end
        if a.age ~= b.age then return a.age > b.age end
        return a.unique < b.unique
    end)
    local opts, map, images = { "Auto" }, {}, {}
    for _, p in ipairs(rows) do
        local label = ("%s%s · %s [%s]"):format(versionPrefix(p), p.name,
            AGE_NAME[p.age] or tostring(p.age), p.unique:sub(-5))
        map[label] = p.unique
        local db=G.IDB.pets[p.id]
        if db then
            local asset=db.image
            if type(asset)=="string" and (asset:match("^rbxassetid://%d+$") or asset:match("^rbxasset://")) then images[label]=asset end
        end
        opts[#opts + 1] = label
        if #opts > 150 then break end
    end
    for _, key in ipairs({ "Pet1", "Pet2" }) do
        local cur = C[key]
        if cur ~= "Auto" and not map[cur] then
            local unique = self:uniqueOf(cur)
            local pet = unique and petByUnique(unique)
            if pet then
                map[cur] = unique
                opts[#opts + 1] = cur
                local db = G.IDB.pets[pet.id]
                if db and type(db.image)=="string" then images[cur]=db.image end
            end
        end
    end
    self.labelToUnique, self.ready = map, true
    ui(function()
        UI.DPet1:Refresh(opts,nil,images)
        UI.DPet2:Refresh(opts,nil,images)
        if UI.PetPickerStatus then UI.PetPickerStatus:Set({Title="Pet list",Content=#opts>1 and (tostring(#opts-1).." matching pets") or "No matching pets. Clear filters or check inventory."}) end
    end)
end

function PetList:uniqueOf(label)
    if not label or label == "Auto" then return nil end
    local u = self.labelToUnique[label]
    if u then return u end
    local tag = tostring(label):match("%[(%w+)%]$")
    if not tag then return nil end
    self.missing = self.missing or {}
    if os.clock() - (self.missing[label] or -1e9) < 30 then return nil end
    for _, p in ipairs(allPets()) do
        if p.unique:sub(-#tag) == tag then
            self.labelToUnique[label] = p.unique
            return p.unique
        end
    end
    self.missing[label] = os.clock()
    return nil
end

local goFloor

Floor = { model = nil, tiles = {}, inner = nil, innerTop = nil, lastGood = nil, caught = 0,
          conn = nil, tick = 0, travelling = false }

local function grayTile(name, parent)
    local p = Instance.new("Part")
    p.Name = name
    p.Anchored, p.CanCollide, p.CanTouch, p.CastShadow = true, true, false, false
    p.Size = Vector3.new(FLOOR_TILE, 2, FLOOR_TILE)
    p.Material = Enum.Material.SmoothPlastic
    p.Color = FLOOR_GRAY
    p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
    p.Parent = parent
    return p
end

function Floor:feetY()
    local _, hrp, hum = char()
    if not (hrp and hum) then return nil end
    return hrp.Position.Y - hum.HipHeight - hrp.Size.Y / 2
end

function Floor:build()
    if self.model and self.model.Parent then return end
    local m = Instance.new("Model")
    m.Name = "PawifyFarmFloor"
    self.tiles = {}
    local half = (FLOOR_GRID - 1) / 2
    for i = 0, FLOOR_GRID - 1 do
        for j = 0, FLOOR_GRID - 1 do
            local t = grayTile("Map", m)
            t.CFrame = CFrame.new(MAP_CENTER.X + (i - half) * FLOOR_TILE, FLOOR_TOP - 1,
                MAP_CENTER.Z + (j - half) * FLOOR_TILE)
            self.tiles[#self.tiles + 1] = t
        end
    end
    self.inner = grayTile("Interior", m)
    self.inner.CFrame = CFrame.new(0, -4000, 0)
    m.Parent = Workspace
    self.model = m
end

function Floor:onFloor()
    local _, hrp = char()
    if not (self.model and hrp) or location() ~= "MainMap" then return false end
    local y = hrp.Position.Y
    return y > FLOOR_TOP and y < FLOOR_TOP + 15
end

function Floor:underInterior()
    if not self.inner then return end
    if location() == "MainMap" then
        self.inner.CFrame = CFrame.new(0, -4000, 0)
        self.innerTop = nil
        return
    end
    local _, hrp = char()
    if not hrp then return end
    local p = hrp.Position
    local best, bestD
    for _, root in ipairs({ Workspace:FindFirstChild("Interiors"), Workspace:FindFirstChild("HouseInteriors") }) do
        for _, m in ipairs(root and root:GetChildren() or {}) do
            if m:IsA("Model") then
                local ok, cf, size = pcall(m.GetBoundingBox, m)
                if ok and size.Magnitude > 1 then
                    local d = Vector3.new(cf.X - p.X, 0, cf.Z - p.Z).Magnitude
                    if not bestD or d < bestD then best, bestD = { cf = cf, size = size }, d end
                end
            end
        end
    end
    local feet = self:feetY() or p.Y
    local top, cx, cz
    if best and bestD < 1500 then
        top = math.min(best.cf.Y - best.size.Y / 2, feet) - 2
        cx, cz = best.cf.X, best.cf.Z
    else
        top, cx, cz = feet - 6, p.X, p.Z
    end
    self.inner.CFrame = CFrame.new(cx, top - 1, cz)
    self.innerTop = top
end

function Floor:arrived()
    self.lastGood = nil
    if self.model then self:underInterior() end
end

function Floor:step()
    if self.travelling or (G.IM and G.IM.entering) then return end
    local _, hrp, hum = char()
    if not (hrp and hum) or hum.Health <= 0 then return end
    if hum.FloorMaterial ~= Enum.Material.Air and not hrp.Anchored and not hum.Sit then
        self.lastGood = hrp.CFrame
    end
    local y = hrp.Position.Y
    if y < -40 or y < Workspace.FallenPartsDestroyHeight + 50 then
        hrp.AssemblyLinearVelocity = Vector3.zero
        hrp.CFrame = self.lastGood or CFrame.new(hrp.Position.X, FLOOR_TOP + 4, hrp.Position.Z)
        self.caught += 1
        log("fell into the void — put back")
    end
end

function Floor:apply()
    if C.TaskFloor then
        self:build()
        self:arrived()
        if not self.conn then
            self.conn = RunService.Heartbeat:Connect(function(dt)
                self.tick += dt
                if self.tick < 0.25 then return end
                self.tick = 0
                pcall(function() self:step() end)
            end)
        end
    else
        if self.conn then self.conn:Disconnect() self.conn = nil end
        if self.model then self.model:Destroy() self.model, self.inner, self.tiles = nil, nil, {} end
    end
end

function Floor:goManual()
    if not G.ready then notify("Task floor", "Still loading.") return end
    if not C.TaskFloor then notify("Task floor", "Turn \"Task floor over the map\" on first.") return end
    if Lock.held then notify("Task floor", "Waiting for the farm to finish its current step…") end
    Lock:run(function()
        notify("Task floor", goFloor() and "You're on the task floor." or "Couldn't get there — check the log.")
    end)
end

function Floor:antiAfk(on)
    self.afkOn = on
    local okV, VU = pcall(game.GetService, game, "VirtualUser")
    local function nudge()
        self.afkAt = os.clock()
        if okV and VU then pcall(function() VU:CaptureController() VU:ClickButton2(Vector2.new()) end) end
    end
    local function sweep()
        if typeof(getconnections) ~= "function" then return end
        for _, c in ipairs(getconnections(LP.Idled)) do
            local mine = false
            pcall(function() mine = self.idledFn ~= nil and c.Function == self.idledFn end)
            if not mine then pcall(function() if self.afkOn then c:Disable() else c:Enable() end end) end
        end
    end
    if not self.idledFn then
        self.idledFn = function() if self.afkOn and C.AntiAFK then nudge() end end
        track(LP.Idled:Connect(self.idledFn))
    end
    sweep()
    if on and not self.afkLoop then
        self.afkLoop, self.afkAt = true, os.clock()
        task.spawn(function()
            while alive() and self.afkOn do
                task.wait(30)
                if self.afkOn and C.AntiAFK then
                    sweep()
                    if os.clock() - (self.afkAt or 0) > 480 then nudge() end
                end
            end
            self.afkLoop = false
        end)
    end
end

local travelFails, lastTrip = 0, 0

local function settle(timeout)
    local t0 = os.clock()
    while os.clock() - t0 < (timeout or 4) do
        local _, hrp, hum = char()
        if hrp and hum and not hrp.Anchored and hum.FloorMaterial ~= Enum.Material.Air then return true end
        task.wait(0.2)
    end
    return false
end

local function atDest(dest, owner)
    if location() ~= dest then return false end
    if dest ~= "housing" then return true end
    local o = houseOwner()
    return o == (owner or LP) or (o == nil and (owner or LP) == LP)
end

local enteringSince = nil
local function unstickTravel()
    local getups = (debug and debug.getupvalues) or getupvalues
    if not getups then return false end
    local okU, ups = pcall(getups, G.IM.enter)
    if not okU or type(ups) ~= "table" then return false end
    for _, v in pairs(ups) do
        if type(v) == "table" and type(rawget(v, "queue")) == "table" and rawget(v, "running") ~= nil then
            pcall(function() v:signal() end)
        elseif type(v) == "table" and type(rawget(v, "disable_table")) == "table" then
            pcall(function() v:enable("entering_interior") end)
        end
    end
    G.IM.entering = false
    log("travel was stuck — released the game's trip lock")
    local now = os.clock()
    S.unsticks = S.unsticks or {}
    table.insert(S.unsticks, now)
    while S.unsticks[1] and now - S.unsticks[1] > 300 do table.remove(S.unsticks, 1) end
    if #S.unsticks >= 3 and Crowd and Crowd.rejoin then Crowd:rejoin("the game's trip lock jammed 3 times") end
    return true
end

local function travelIdle(maxWait)
    local t = 0
    while G.IM.entering and t < maxWait do
        if os.clock() - (Floor.enterSeen or 0) > 1 then enteringSince = os.clock() end
        Floor.enterSeen = os.clock()
        enteringSince = enteringSince or os.clock()
        if os.clock() - enteringSince > 40 then unstickTravel() enteringSince = nil break end
        t += task.wait(0.2)
    end
    if not G.IM.entering then enteringSince = nil end
end

function Floor.jamWatch()
    if G.IM and G.IM.entering then
        Floor.jamSince = Floor.jamSince or os.clock()
        if os.clock() - Floor.jamSince > 45 then
            Floor.jamSince = nil
            unstickTravel()
        end
    else
        Floor.jamSince = nil
    end
end

local function goTo(dest, owner, extra)

    if atDest(dest, owner) then return true end
    travelIdle(20)
    if atDest(dest, owner) then return true end
    local gap = 0.6 - (os.clock() - lastTrip)
    if gap > 0 then task.wait(gap) end
    local door, opts = "MainDoor", extra or {}
    if dest == "MainMap" then door = "Neighborhood!MainDoor"
    elseif dest == "housing" then opts.house_owner = owner or LP end
    unseat()
    setStatus("Travelling to " .. (owner and owner ~= LP and (owner.Name .. "'s house") or dest))
    Floor.travelling = true
    local ok = false
    for attempt = 1, 2 do
        lastTrip = os.clock()
        local done = false
        task.spawn(function()
            pcall(function() (setthreadidentity or set_thread_identity or setidentity)(2) end)
            pcall(G.IM.enter, dest, door, opts)
            done = true
        end)
        local t = 0
        while not done and t < 35 do t += task.wait(0.2) end
        travelIdle(10)
        local w = 0
        while not atDest(dest, owner) and w < 4 do w += task.wait(0.25) end
        ok = atDest(dest, owner)
        if ok or attempt == 2 then break end
        task.wait(1.5)
    end
    if ok then settle(4) end
    Floor.travelling = false
    if ok then
        Floor:arrived()
        travelFails = 0
    else
        log("could not enter " .. (owner and owner ~= LP and (owner.Name .. "'s house") or dest))
        if not (owner and owner ~= LP) then
            travelFails += 1
            if travelFails % 3 == 0 then
                notify("Travel is stuck", "Trips keep failing — rejoin the game if it doesn't recover.")
                if Crowd and Crowd.rejoin then
                    Crowd:rejoin(travelFails .. " trips in a row failed", function() return travelFails >= 3 end)
                end
            end
        end
    end
    return ok
end

local function tpTo(pos)

    unseat()
    local _, hrp = char()
    if not hrp then return end
    local goal = pos + Vector3.new(0, 3, 0)
    local dist = (hrp.Position - goal).Magnitude
    if dist > 150 then
        if S.streamBusy then
            S.streamMiss = (S.streamMiss or 0) + 1
            if S.streamMiss % 6 == 0 and Crowd and Crowd.rejoin then
                Crowd:rejoin("map streaming stopped answering", function() return S.streamBusy == true end)
            end
        else
            S.streamBusy = true
            task.spawn(function()
                pcall(function() LP:RequestStreamAroundAsync(pos, 3) end)
                S.streamBusy, S.streamMiss = false, 0
            end)
            local w = 0
            while S.streamBusy and w < 1.5 do w += task.wait(0.1) end
        end
    end
    hrp.AssemblyLinearVelocity = Vector3.zero
    if not (C.Glide and G.TS and dist > 6) then
        hrp.CFrame = CFrame.new(goal)
        return
    end
    local flat = Vector3.new(goal.X - hrp.Position.X, 0, goal.Z - hrp.Position.Z)
    local cf = flat.Magnitude > 1 and CFrame.lookAt(goal, goal + flat) or CFrame.new(goal)
    local dur = math.clamp(dist / math.max(20, tonumber(C.GlideSpeed) or 160), 0.2, 2)
    local okT, tw = pcall(function()
        return G.TS:Create(hrp, TweenInfo.new(dur, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = cf })
    end)
    if not okT then hrp.CFrame = CFrame.new(goal) return end
    hrp.Anchored = true
    task.delay(dur + 1, function() if hrp.Parent and hrp.Anchored then hrp.Anchored = false end end)
    tw:Play()
    local t = 0
    while t < dur + 0.3 and tw.PlaybackState == Enum.PlaybackState.Playing do t += task.wait() end
    pcall(function() tw:Cancel() end)
    hrp.CFrame = cf
    hrp.Anchored = false
    hrp.AssemblyLinearVelocity = Vector3.zero
end

local anchorCache = {}
local function anchorPos(key)
    local node = Workspace:FindFirstChild("StaticMap")
    for _, seg in ipairs(ANCHOR_PATH[key]) do node = node and node:FindFirstChild(seg) end
    if node and node:IsA("BasePart") then anchorCache[key] = node.Position end
    return anchorCache[key] or ANCHOR_FALLBACK[key]
end

local function floorSpot(key)
    local a = anchorPos(key or "bored")
    return Vector3.new(a.X, FLOOR_TOP, a.Z)
end

goFloor = function(key)

    if not (C.TaskFloor and Floor.model) then return false end
    if location() ~= "MainMap" and not goTo("MainMap") then return false end
    local target = floorSpot(key)
    local _, hrp = char()
    if not hrp then return false end
    local p = hrp.Position
    if Floor:onFloor() and Vector3.new(p.X - target.X, 0, p.Z - target.Z).Magnitude < 30 then return true end
    unseat()
    setStatus("Going up to the task floor")
    tpTo(target)
    settle(2)
    task.wait(0.8)
    local list = Farm and Farm:uniques() or {}
    local _, me2 = char()
    local moved = false
    for _, u in ipairs(list) do
        local w = wrapperOf(u)
        local root = w and (w.char.PrimaryPart or w.char:FindFirstChild("HumanoidRootPart"))
        if me2 and (not root or (root.Position - me2.Position).Magnitude > 30) then
            invoke("ToolAPI/Unequip", u)
            moved = true
            task.wait(0.3)
        end
    end
    if moved then setEquipped(list) end
    return Floor:onFloor()
end

local function goBase()
    if C.TaskFloor and Floor.model then return goFloor() end
    return goTo(C.HomeTasks and "housing" or "Neighborhood")
end

local function guarded(label, limit, fn, ...)
    local args = table.pack(...)
    local done, ok, res = false, false, nil
    local th = task.spawn(function()
        ok, res = pcall(fn, table.unpack(args, 1, args.n))
        done = true
    end)
    local t0 = os.clock()
    while not done and alive() and os.clock() - t0 < limit do task.wait(0.25) end
    if not done and not alive() then return false, "stopped" end
    if not done then
        pcall(task.cancel, th)
        Floor.travelling = false
        unseat()
        if S.held then pcall(invoke, "ToolAPI/Unequip", S.held, {}) S.held = nil end
        log(label .. " took too long — skipped")
        return false, "timeout"
    end
    if not ok then log(label .. " error: " .. tostring(res)) end
    return ok, res
end

local BABY = { kind = "baby", key = "baby" }
local function petSubject(u) return { kind = "pet", key = u, unique = u } end
local function teamOf(s) return s.kind == "baby" and "Babies" or "Pets" end

local function needTable(subject)
    local d = me()
    local am = d and d.ailments_manager
    if not am then return nil end
    return subject.kind == "baby" and am.baby_ailments or (am.ailments or {})[subject.unique]
end

local function needsOf(subject)
    local out = {}
    for k in pairs(needTable(subject) or {}) do out[#out + 1] = k end
    return out
end

local function hasNeed(subject, need)
    local t = needTable(subject)
    return t ~= nil and t[need] ~= nil
end

local function subjectChar(subject)
    if subject.kind == "baby" then return LP.Character end
    local w = wrapperOf(subject.unique)
    return w and w.char
end

local function waitCleared(subjects, need, timeout)
    local t0 = os.clock()
    while alive() and os.clock() - t0 < timeout do
        local left = false
        for _, s in ipairs(subjects) do
            if hasNeed(s, need) then left = true break end
        end
        if not left then return true end
        task.wait(0.5)
    end
    return false
end

local backoff, streak = {}, {}
local function blocked(subject, need)
    local u = backoff[subject.key .. "|" .. need]
    if u and os.clock() < u then return true end
    return Pref ~= nil and Pref.parked ~= nil and Pref:parked(subject, need)
end
local function fail(subject, need, why)
    local k = subject.key .. "|" .. need
    streak[k] = (streak[k] or 0) + 1
    local wait = ({ 15, 30, 60 })[math.min(streak[k], 3)]
    backoff[k] = os.clock() + wait
    log(("%s %s: %s (retry in %ds)"):format(subject.kind or "?", need, why or "failed", wait))
end
local function succeed(subject, need)
    local k = subject.key .. "|" .. need
    streak[k], backoff[k] = nil, nil
end

local function behaviorsFor(model)
    local kind = model:GetAttribute("furniture_kind")
    if not kind then return {} end
    local ok, list = pcall(G.AFH.get_behaviors_from_kind, kind, model)
    return ok and type(list) == "table" and list or {}
end

local function usableBy(model, need, teamName)
    local fdb = G.FDB[model:GetAttribute("furniture_kind")]
    if fdb and fdb.team_whitelist and not table.find(fdb.team_whitelist, teamName) then return false end
    for _, b in ipairs(behaviorsFor(model)) do
        if type(b) == "table" and type(b.ailment_to_boost) == "table"
           and b.ailment_to_boost[1] == need and not b.interaction_locking then
            if not b.team_whitelist or table.find(b.team_whitelist, teamName) then return true end
        end
    end
    return false
end

local function findFurniture(need, teamName, skip, from)
    local ok, list = pcall(G.FMT.get_furniture_models_list)
    if not ok or type(list) ~= "table" then return nil end
    local _, hrp = char()
    local o = from or (hrp and hrp.Position)
    local best, bestBlock, bestD
    for _, m in ipairs(list) do
        if m.Parent and m:GetAttribute("furniture_unique") and usableBy(m, need, teamName) then
            local ub = m:FindFirstChild("UseBlocks")
            for _, b in ipairs(ub and ub:GetChildren() or {}) do
                if b:IsA("BasePart") and not (skip and skip[b]) then
                    local d = o and (b.Position - o).Magnitude or 0
                    if not bestD or d < bestD then best, bestBlock, bestD = m, b, d end
                end
            end
        end
    end
    return best, bestBlock
end

local function needEntry(subject, need)
    local t = needTable(subject)
    return t and t[need]
end

local function started(subject, need)
    local e = needEntry(subject, need)
    return e == nil or (tonumber(e.rate) or 0) > 0
end

local function useGroup(assign, need, anchor, during)
    table.sort(assign, function(a, b) return a.subject.kind == "pet" and b.subject.kind ~= "pet" end)
    local owner = location() == "housing" and (houseOwner() or LP) or nil
    tpTo((anchor or assign[1].block.Position) + Vector3.new(3, -2, 3))
    task.wait(0.4)
    for _, a in ipairs(assign) do
        local model = subjectChar(a.subject)
        if model then
            local unique, block = a.model:GetAttribute("furniture_unique"), a.block
            task.spawn(function()
                if owner then
                    invoke("HousingAPI/ActivateFurniture", owner, unique, block.Name, { cframe = block.CFrame }, model)
                else
                    invoke("HousingAPI/ActivateInteriorFurniture", unique, block.Name, { cframe = block.CFrame }, model)
                end
            end)
            task.wait(0.35)
        end
    end
    local t0 = os.clock()
    local going = {}
    while os.clock() - t0 < 8 do
        going = {}
        for _, a in ipairs(assign) do
            if started(a.subject, a.need or need) then going[#going + 1] = a end
        end
        if #going == #assign then break end
        task.wait(0.5)
    end
    local t1, seated, quickAt = os.clock(), {}, 0
    for _, a in ipairs(assign) do seated[a.subject.key] = true end
    while alive() and os.clock() - t1 < 40 do
        local left = false
        for _, a in ipairs(going) do if hasNeed(a.subject, a.need or need) then left = true break end end
        if not left then break end
        if during and os.clock() - quickAt > 2 then quickAt = os.clock() pcall(during, seated) end
        task.wait(0.5)
    end
    local set = {}
    for _, a in ipairs(going) do set[a.subject] = true end
    for _, a in ipairs(assign) do
        if a.subject.kind == "baby" then
            local _, _, hum = char()
            if hum then hum.Sit = false hum.Jump = true end
        end
    end
    return set
end

Home = { placed = 0, perNeed = {} }
local HOME_CAP = 3

local function inOwnHouse()
    if location() ~= "housing" then return false end
    local o = houseOwner()
    return o == nil or o == LP
end

function Home:placement(kind, index)
    local entry = G.FDB[kind]
    if not entry then return nil end
    local okM, model = pcall(function() return G.DL.download("Furniture", entry.model_name):Clone() end)
    if not okM or not model then return nil end
    local _, hrp = char()
    local base = hrp and hrp.Position or Vector3.zero
    local spread = Vector3.new(((index or 0) % 5) * 5, 0, math.floor((index or 0) / 5) * 5)
    local cf
    for _, off in ipairs({ Vector3.zero, Vector3.new(6, 0, 0), Vector3.new(-6, 0, 0),
                           Vector3.new(0, 0, 6), Vector3.new(0, 0, -6), Vector3.new(10, 0, 10) }) do
        local okP, res = pcall(G.FP.calculate_placement_on_floor, {
            is_first_placement = true, interval = 0.1, house = G.FP.get_house(), furniture = model,
            rotation = CFrame.new(), ray_position = base + spread + off,
        })
        if okP and res then cf = res break end
    end
    pcall(function() model:Destroy() end)
    pcall(G.DL.release, "Furniture", entry.model_name)
    return cf
end

function Home:place(need)
    local spec = HOME_KIND[need]
    if not spec or (self.perNeed[need] or 0) >= HOME_CAP then return false end
    local cf = self:placement(spec.kind, self.placed)
    if not cf then
        log("no floor space found for a " .. spec.name)
        return false
    end
    local ok, res = invoke("HousingAPI/BuyFurnitures", { { kind = spec.kind, properties = { cframe = cf } } })
    local good = ok and type(res) == "table" and res.success == true
    if good then
        self.placed += 1
        self.perNeed[need] = (self.perNeed[need] or 0) + 1
        log("placed a " .. spec.name .. " in your house")
        notify("House", "Placed a " .. spec.name .. " (free)")
        task.wait(1.5)
    else
        log("could not place a " .. spec.name)
        self.perNeed[need] = HOME_CAP
    end
    return good
end

function Home:ensure(need, list)
    local spec = HOME_KIND[need]
    if not (C.HomeTasks and spec) or not inOwnHouse() then return end
    local used = {}
    for _, s in ipairs(list) do
        if not (spec.petsOnly and s.kind == "baby") then
            local _, b = findFurniture(need, teamOf(s), used)
            if not b and self:place(need) then
                _, b = findFurniture(need, teamOf(s), used)
            end
            if b then used[b] = true end
        end
    end
end

local function seatsWanted(need)
    local pets = (Farm and Farm:count()) or 1
    return HOME_KIND[need].petsOnly and pets or pets + 1
end

function Home:setupAll()
    if not G.ready then notify("House", "Still loading.") return end
    if Lock.held then notify("House", "Waiting for the farm to finish its current step…") end
    Lock:run(function()
        if not goTo("housing") then notify("House", "Couldn't get home.") return end
        task.wait(2)
        local added = {}
        for _, need in ipairs({ "hungry", "thirsty", "sleepy", "dirty", "toilet" }) do
            local have, used = 0, {}
            for _ = 1, 4 do
                local _, b = findFurniture(need, "Pets", used)
                if not b then break end
                used[b] = true
                have += 1
            end
            for _ = have + 1, seatsWanted(need) do
                if self:place(need) then added[#added + 1] = HOME_KIND[need].name else break end
            end
        end
        notify("House", #added > 0 and ("Placed: " .. table.concat(added, ", "))
            or "Your house already has everything the farm needs.")
    end)
end

local function placesFor(need)
    local out = {}
    local function add(p) if not table.find(out, p) then out[#out + 1] = p end end
    if C.HomeTasks and HOME_KIND[need] then add("housing") end
    add(location())
    for _, p in ipairs(PLACES[need] or {}) do add(p) end
    return out
end

local function doFurniture(list, need, onlyPlaces, babyBusy, during)
    local function left()
        local out = {}
        for _, s in ipairs(list) do if hasNeed(s, need) then out[#out + 1] = s end end
        return out
    end
    for _, place in ipairs(onlyPlaces or placesFor(need)) do
        if not alive() or #left() == 0 then return true end
        if place ~= location() and os.clock() + 25 > (S.jobEnd or math.huge) then break end
        if goTo(place) then
            if place == "housing" then
                task.wait(1.5)
                Home:ensure(need, left())
            end
            local bad = {}
            for _ = 1, 3 do
                local rest = left()
                if #rest == 0 then return true end
                local assign, taken = {}, setmetatable({}, { __index = bad })
                for _, s in ipairs(rest) do
                    local model, block = findFurniture(need, teamOf(s), taken)
                    if model then
                        assign[#assign + 1] = { subject = s, model = model, block = block }
                        taken[block] = true
                    end
                end
                if #assign == 0 then break end
                local busy, extra = {}, 0
                for _, a in ipairs(assign) do busy[a.subject.key] = true end
                local anchor
                for _, a in ipairs(assign) do if a.subject.kind == "pet" then anchor = a.block.Position break end end
                anchor = anchor or assign[1].block.Position
                local others = {}
                if C.BabyFarm and team() == "Babies" and not babyBusy then others[#others + 1] = BABY end
                for _, u in ipairs(Farm and Farm:uniques() or {}) do others[#others + 1] = petSubject(u) end
                for _, s in ipairs(others) do
                    for _, n2 in ipairs({ "sleepy", "dirty", "toilet", "hungry", "thirsty" }) do
                        local bowlOk = (n2 ~= "hungry" and n2 ~= "thirsty")
                            or (s.kind == "pet" and C.PetFood ~= "Food items first")
                        if bowlOk and not busy[s.key] and n2 ~= need and hasNeed(s, n2) and not table.find(C.Skip, n2)
                           and not blocked(s, n2) then
                            local model, block = findFurniture(n2, teamOf(s), taken, anchor)
                            if model and (block.Position - anchor).Magnitude <= 20 then
                                assign[#assign + 1] = { subject = s, model = model, block = block, need = n2 }
                                taken[block], busy[s.key], extra = true, true, extra + 1
                            end
                        end
                    end
                end
                setStatus(("%s -> %s in %s (%d at once%s)"):format(need,
                    tostring(assign[1].model:GetAttribute("furniture_kind")), place, #assign,
                    extra > 0 and (", +" .. extra .. " other need") or ""))
                local going = useGroup(assign, need, anchor, during)
                for _, a in ipairs(assign) do
                    if not going[a.subject] then bad[a.block] = true end
                    if a.need and a.need ~= need then
                        if hasNeed(a.subject, a.need) then
                            fail(a.subject, a.need, "couldn't clear it (with " .. need .. ")")
                        else
                            succeed(a.subject, a.need)
                            log(("%s %s done (with %s)"):format(a.subject.kind, a.need, need))
                        end
                    end
                end
            end
        end
    end
    return #left() == 0
end

local function foodOK(e, who)
    if who == "egg" then return not e.cannot_feed_to_egg end
    if who == "pet" then return not e.cannot_feed_to_pet and not e.can_only_feed_to_egg end
    return not e.cannot_feed_to_self and not e.can_only_feed_to_egg
end

local foodTaken = {}

Pref = {}

function Pref:of(subject, need)
    local e = needEntry(subject, need)
    local p = e and type(e.components) == "table" and e.components.preference
    if type(p) == "table" and p.item_kind then return p.item_category, p.item_kind end
    return nil
end

function Pref:matches(want, have)
    if G.PIH then
        local ok, r = pcall(G.PIH.is_correct_item, want, have)
        if ok and r ~= nil then return r == true end
    end
    return want == have
end

function Pref:owned(cat, kind)
    local d = me()
    for _, it in pairs(d and d.inventory[cat] or {}) do
        if self:matches(kind, it.kind or it.id) and not isLocked(it)
           and os.clock() - (foodTaken[it.unique] or -1e9) > 20 then
            return it
        end
    end
    return nil
end

function Pref:get(cat, kind)
    local it = self:owned(cat, kind)
    if it or not C.PrefBuy or cat == "pets" then return it end
    local e = G.IDB[cat] and G.IDB[cat][kind]
    local cost = e and tonumber(e.cost)
    if not (cost and cost >= 0 and not e.currency_id and G.Hot.items and G.Hot.items[kind]) then
        log(("a pet wants %s — not sold for bucks"):format(tostring(e and e.name or kind)))
        return nil
    end
    if cost > C.PrefMax or bucks() - cost < C.KeepBucks then
        log(("a pet wants %s ($%d) — over your limit"):format(tostring(e.name or kind), cost))
        return nil
    end
    local ok, res = invoke("ShopAPI/BuyItem", cat, kind, { buy_count = 1 })
    log(("bought %s ($%d) — a pet asked for it: %s"):format(tostring(e.name or kind), cost, tostring(ok and res)))
    task.wait(1)
    return self:owned(cat, kind)
end

Pref.parkedNeeds = {}
function Pref.parkKey(subject, need)
    local e = needEntry(subject, need)
    return e and e.created_timestamp and (subject.key .. "|" .. need .. "|" .. tostring(e.created_timestamp)) or nil
end
function Pref:park(subject, need, why, secs)
    local k = Pref.parkKey(subject, need)
    if k and not self:parked(subject, need) then
        secs = secs or 600
        self.parkedNeeds[k] = os.clock() + secs
        log(("%s %s: %s — set aside %s"):format(subject.kind or "pet", need, why,
            secs == math.huge and "until it changes" or ("for " .. math.floor(secs / 60) .. " min")))
    end
end
function Pref:parked(subject, need)
    local k = Pref.parkKey(subject, need)
    return k ~= nil and (self.parkedNeeds[k] or 0) > os.clock()
end

local function foodFor(need, who)
    local d = me()
    if not d then return nil end
    local best, bestCost
    for _, it in pairs(d.inventory.food or {}) do
        local e = G.IDB.food[it.id]
        if e and e.ailment_to_boost == need and foodOK(e, who) and not G.Pots[it.id] and not isLocked(it)
           and os.clock() - (foodTaken[it.unique] or -1e9) > 20 then
            local c = tonumber(e.cost) or 999
            if not best or c < bestCost then best, bestCost = it, c end
        end
    end
    return best
end

local refusedFood = {}

local function cheapestShopFood(need, who)
    local best, bestCost
    local minCost = need == "sick" and 0 or 1
    for id in pairs(G.Hot.items or {}) do
        local e = G.IDB.food[id]
        if e and not refusedFood[id] and e.ailment_to_boost == need and foodOK(e, who)
           and type(e.cost) == "number" and e.cost >= minCost and not e.currency_id and not G.Pots[id] then
            if not best or e.cost < bestCost then best, bestCost = id, e.cost end
        end
    end
    return best
end

local buyingFood = false

local function getFood(need, who, subject)
    local function take(it)
        if it then foodTaken[it.unique] = os.clock() end
        return it
    end
    local pcat, pkind = nil, nil
    if subject then pcat, pkind = Pref:of(subject, need) end
    if pkind then
        local it = Pref:get(pcat, pkind)
        if it then return take(it) end
        local key = subject and Pref.parkKey(subject, need)
        Pref.triedGeneric = Pref.triedGeneric or {}
        if not key or Pref.triedGeneric[key] then return nil end
        Pref.triedGeneric[key] = true
        log(("%s wants %s — trying ordinary %s instead"):format(subject.kind or "pet", tostring(pkind), need == "thirsty" and "drink" or "food"))
    end
    local item = foodFor(need, who)
    if item or not C.AutoBuyFood then return take(item) end
    local t = 0
    while buyingFood and t < 10 do t += task.wait(0.2) end
    item = foodFor(need, who)
    if item then return take(item) end
    buyingFood = true
    for _ = 1, 3 do
        local id = cheapestShopFood(need, who)
        if not id then break end
        local ok, res = invoke("ShopAPI/BuyItem", "food", id, { buy_count = 3 })
        log(("bought 3x %s for %s: %s"):format(id, need, tostring(ok and res)))
        if ok and (res == "success" or res == true) then break end
        refusedFood[id] = true
    end
    task.wait(1)
    buyingFood = false
    return take(foodFor(need, who))
end

local function inInventory(cat, unique)
    local d = me()
    return d and d.inventory[cat] and d.inventory[cat][unique] ~= nil
end

local function babyEat(need)
    for _ = 1, 4 do
        if not hasNeed(BABY, need) then return true end
        local item = getFood(need, "baby", BABY)
        if not item then
            if not C.AutoBuyFood and not S.toldNoFood then
                S.toldNoFood = true
                log(("baby %s: nothing to give and \"Auto buy food when out\" is off (Settings) — turn it on"):format(need))
                notify("Out of food", "The baby needs food / drink and \"Auto buy food when out\" is off (Settings).")
            end
            return false
        end
        setStatus("Baby " .. need .. ": " .. item.id)
        invoke("ToolAPI/Equip", item.unique, {})
        task.wait(0.6)
        for _ = 1, 10 do
            invoke("ToolAPI/ServerUseTool", item.unique, "START")
            task.wait(1.2)
            invoke("ToolAPI/ServerUseTool", item.unique, "END")
            task.wait(0.5)
            if not hasNeed(BABY, need) then
                if inInventory("food", item.unique) then invoke("ToolAPI/Unequip", item.unique) end
                return true
            end
            if not inInventory("food", item.unique) then break end
        end
    end
    return not hasNeed(BABY, need)
end

local function petRoot(u)
    local w = wrapperOf(u)
    return w and (w.char.PrimaryPart or w.char:FindFirstChild("HumanoidRootPart"))
end

local function feedPet(u, item)
    local root = petRoot(u)
    local ok, obj = invoke("PetObjectAPI/CreatePetObject", G.FOOD, {
        unique_id = item.unique,
        pet_unique = u,
        spawn_cframe = root and root.CFrame * CFrame.new(0, 0, -2) or nil,
        additional_consume_uniques = {},
    })
    if not (ok and obj ~= nil) then return false end
    if type(obj) == "string" then
        for _ = 1, 10 do
            for _, m in ipairs(Workspace:GetDescendants()) do
                if m:IsA("Model") and m:GetAttribute("StreamingId") == obj then
                    fire("PetAPI/ConsumeFoodObject", m, u)
                    return true
                end
            end
            task.wait(0.1)
        end
    end
    return true
end

local function consumed(item, secs)
    local t0 = os.clock()
    while os.clock() - t0 < (secs or 8) do
        local d = me()
        local still = false
        for _, it in pairs(d and d.inventory.food or {}) do
            if it.unique == item.unique then still = true break end
        end
        if not still then return true end
        task.wait(0.2)
    end
    return false
end

local function ensureOut(u)
    if wrapperOf(u) and table.find(equippedPets(), u) then return true end
    if Farm and Farm:has(u) then return setEquipped(Farm:uniques()) end
    return setEquipped({ u })
end

local function feedWithItem(s, need)
    local p = petByUnique(s.unique)
    local item = getFood(need, (p and p.egg) and "egg" or "pet", s)
    if not item or not ensureOut(s.unique) then return false end
    setStatus("Pet " .. need .. ": " .. item.id)
    return feedPet(s.unique, item) and waitCleared({ s }, need, 15)
end

local function petsEat(pets, need, babyBusy)
    if need ~= "sick" and C.HomeTasks and C.PetFood ~= "Food items first" then
        doFurniture(pets, need, { "housing" }, babyBusy)
    end
    if need == "sick" or C.PetFood ~= "Free bowls only" then
        for _, s in ipairs(pets) do
            if hasNeed(s, need) then feedWithItem(s, need) end
        end
    end
end

local function together(a, b)
    local done = a == nil
    local parent = coroutine.running()
    local th = a and task.spawn(function() pcall(a) done = true end)
    if th and not done then
        task.spawn(function()
            while not done and coroutine.status(parent) ~= "dead" do task.wait(0.5) end
            if not done then pcall(task.cancel, th) end
        end)
    end
    if b then pcall(b) end
    local t0 = os.clock()
    while not done and os.clock() - t0 < 40 do task.wait(0.2) end
    if not done and th then pcall(task.cancel, th) done = true end
end

local function doMystery(subject, prefer)
    if not ensureOut(subject.unique) then return false end
    local w = wrapperOf(subject.unique)
    local okL, list = G.asGame(G.AC.get_ailments_for_pet, w)
    local m = okL and type(list) == "table" and list.mystery
    if not m then return not hasNeed(subject, "mystery") end
    local action = m.action
    if not action then
        local okA, a = G.asGame(G.ADB.mystery.create_action, m)
        action = okA and a or nil
    end
    if not action then return false end
    local okS, slots = G.asGame(function() return action:_get_ailment_slots(w) end)
    if not okS or type(slots) ~= "table" then return false end
    local bestI, bestR
    for i, kind in pairs(slots) do
        if not UNSUPPORTED[kind] and not table.find(C.Skip, kind) then
            local r = (RANK[kind] or 500) - ((prefer and prefer[kind]) and 1000 or 0)
            if not bestR or r < bestR then bestI, bestR = i, r end
        end
    end
    bestI = bestI or next(slots)
    if not bestI then return false end
    local key = (action.options and action.options.ailment_key) or m.ailment_key or "mystery"
    fire("AilmentsAPI/ChooseMysteryAilment", subject.unique, key, bestI, slots[bestI])
    log("mystery -> " .. tostring(slots[bestI]))
    task.wait(1.2)
    return not hasNeed(subject, "mystery")
end

local function toyForPlay()
    local d = me()
    local entry = G.ADB.play
    local fc = entry and entry.filter_callback
    for _, it in pairs(d and d.inventory.toys or {}) do
        local e = G.IDB.toys[it.id]
        if e and not isLocked(it) then
            local okF, pass = true, true
            if fc then okF, pass = pcall(fc, e) end
            if okF and pass then return it end
        end
    end
    return nil
end

local function petPlay(subject, stay)
    local pcat, pkind = Pref:of(subject, "play")
    local toy = (pkind and Pref:get(pcat or "toys", pkind)) or toyForPlay()
    if not toy then return false end
    if not stay then
        if C.TaskFloor and Floor.model then goFloor() elseif C.HomeTasks then goTo("housing") end
    end
    if not ensureOut(subject.unique) then return false end
    for _ = 1, 6 do
        if not hasNeed(subject, "play") then break end
        local _, hrp = char()
        invoke("ToolAPI/Equip", toy.unique, {})
        task.wait(0.4)
        invoke("PetObjectAPI/CreatePetObject", G.TOY, {
            unique_id = toy.unique,
            pet_unique = subject.unique,
            spawn_cframe = hrp and hrp.CFrame * CFrame.new(0, 1, -6) or nil,
        })
        waitCleared({ subject }, "play", 7)
        local w = wrapperOf(subject.unique)
        if w and w.char then fire("PetObjectAPI/DropPetObject", w.char) end
        task.wait(0.4)
    end
    invoke("ToolAPI/Unequip", toy.unique)
    return not hasNeed(subject, "play")
end

local function anyNeed(list, need)
    for _, s in ipairs(list) do if hasNeed(s, need) then return true end end
    return false
end

local function moveUntil(stillNeeded, seconds, radius, progressOf, during)
    local _, hrp, hum = char()
    if not (hrp and hum) then return false end
    local origin, t0, i = hrp.Position, os.clock(), 0
    local lastP, movedAt = progressOf and progressOf() or 0, os.clock()
    radius = radius or 16
    while alive() and os.clock() - t0 < seconds do
        if not stillNeeded() then return true end
        if progressOf then
            local p = progressOf()
            if p > lastP + 0.001 then lastP, movedAt = p, os.clock()
            elseif os.clock() - movedAt > 15 then break end
        end
        i += 1
        hum:MoveTo(origin + Vector3.new((i % 2 == 0) and radius or -radius, 0, (i % 4 < 2) and radius / 2 or -radius / 2))
        if during then pcall(during) end
        task.wait(2)
    end
    return not stillNeeded()
end

function Pref.progress(subject, need)
    local e = needEntry(subject, need)
    if not e then return 1 end
    local p, rate, ts = tonumber(e.progress) or 0, tonumber(e.rate) or 0, tonumber(e.rate_timestamp) or -1
    if rate > 0 and ts > 0 then p += rate * math.max(0, Workspace:GetServerTimeNow() - ts) end
    return p
end

local function petWalk(pets, during)
    if C.TaskFloor and Floor.model then goFloor() elseif C.HomeTasks then goTo("housing") end
    ensureOut(pets[1].unique)
    local leash
    for _, s in ipairs(pets) do
        local pcat, pkind = Pref:of(s, "walk")
        leash = leash or (pkind and Pref:get(pcat or "toys", pkind))
    end
    if leash then invoke("ToolAPI/Equip", leash.unique, {}) S.held = leash.unique task.wait(0.5) end
    setStatus("Walking " .. #pets .. " pet(s)" .. (leash and (" on " .. tostring(leash.id)) or ""))
    local ok = moveUntil(function() return anyNeed(pets, "walk") end, 90, nil, function()
        local sum = 0
        for _, p in ipairs(pets) do sum += math.min(1, Pref.progress(p, "walk")) end
        return sum
    end, during and function() during(leash and { [BABY.key] = true } or {}) end)
    if leash then invoke("ToolAPI/Unequip", leash.unique, {}) S.held = nil end
    return ok
end

local function firstItem(cat, prefer)
    local d, pick = me(), nil
    for _, it in pairs(d and d.inventory[cat] or {}) do
        if not isLocked(it) then
            pick = pick or it
            if it.id == prefer then return it end
        end
    end
    return pick
end

local function strollerSeats()
    local out = {}
    for _, s in ipairs(CollectionService:GetTagged("StrollerSeat")) do
        if LP.Character and s:IsDescendantOf(LP.Character) then out[#out + 1] = s end
    end
    return out
end

local function strollerRide(s, st, walkers, during)
    local w = wrapperOf(s.unique)
    local root = w and (w.char.PrimaryPart or w.char:FindFirstChild("HumanoidRootPart"))
    local _, hrp0 = char()
    if hrp0 and (not root or (root.Position - hrp0.Position).Magnitude > 25) then
        invoke("ToolAPI/Unequip", s.unique)
        task.wait(0.3)
        ensureOut(s.unique)
        task.wait(0.8)
        w = wrapperOf(s.unique)
    end
    invoke("ToolAPI/Equip", st.unique, {})
    S.held = st.unique
    local seats, t = {}, 0
    while #seats == 0 and t < 4 do
        seats = strollerSeats()
        if #seats == 0 then t += task.wait(0.3) end
    end
    local ran = false
    if #seats > 0 and w then
        local ok, res = invoke("AdoptAPI/UseStroller", LP, w.char, seats[1])
        ran = ok and res ~= false
        setStatus("Stroller ride (" .. tostring(st.id) .. ")")
        walkers = walkers or {}
        moveUntil(function() return hasNeed(s, "ride") or anyNeed(walkers, "walk") end, 90, nil, function()
            local sum = math.min(1, Pref.progress(s, "ride"))
            for _, p in ipairs(walkers) do sum += math.min(1, Pref.progress(p, "walk")) end
            return sum
        end, during and function() during({ [BABY.key] = true, [s.key] = true }) end)
    else
        log(("ride: %s"):format(#seats == 0 and "the stroller's seat never showed up" or "the pet isn't out"))
    end
    invoke("ToolAPI/Unequip", st.unique, {})
    S.held = nil
    return ran
end

local function vehicleRide(s, item, during)
    invoke("ToolAPI/Equip", item.unique, {})
    S.held = item.unique
    local v, t = nil, 0
    while t < 4 do
        v = G.CD.get("vehicle")
        if typeof(v) == "Instance" and v.Parent then break end
        v = nil
        t += task.wait(0.3)
    end
    local w = wrapperOf(s.unique)
    local driver = v and v:FindFirstChildWhichIsA("VehicleSeat", true)
    local seat
    for _, d in ipairs(v and v:GetDescendants() or {}) do
        if d:IsA("Seat") then seat = d break end
    end
    if driver and w then
        invoke("VehicleAPI/SitInVehicle", LP.Character, driver)
        if seat then invoke("VehicleAPI/SitInVehicle", w.char, seat) end
        setStatus("Vehicle ride (" .. tostring(item.id) .. ")")
        local cf0, a, t0 = v:GetPivot(), 0, os.clock()
        local lastP, movedAt, quickAt = Pref.progress(s, "ride"), os.clock(), os.clock()
        while alive() and hasNeed(s, "ride") and os.clock() - t0 < 90 and v.Parent do
            if during and os.clock() - quickAt > 2 then quickAt = os.clock() pcall(during, { [BABY.key] = true, [s.key] = true }) end
            a += 0.25
            v:PivotTo(cf0 * CFrame.new(math.sin(a) * 12, 0, math.cos(a) * 12 - 12))
            local p = Pref.progress(s, "ride")
            if p > lastP + 0.001 then lastP, movedAt = p, os.clock()
            elseif os.clock() - movedAt > 15 then break end
            task.wait(0.25)
        end
    end
    unseat()
    task.wait(0.3)
    invoke("ToolAPI/Unequip", item.unique, {})
    S.held = nil
    return driver ~= nil and w ~= nil
end

local function petRide(pets, walkers, during)
    if C.TaskFloor and Floor.model then goFloor() elseif C.HomeTasks then goTo("housing") end
    ensureOut(pets[1].unique)
    for _, s in ipairs(pets) do
        if alive() and hasNeed(s, "ride") then
            local cat, kind = Pref:of(s, "ride")
            local item
            local bypass = false
            if kind then
                local e = G.IDB[cat] and G.IDB[cat][kind]
                local label = tostring(e and e.name or kind)
                if not (cat == "transport" and e and e.is_roller_skates) then item = Pref:get(cat, kind) end
                if not item then
                    cat, item = "strollers", firstItem("strollers", "stroller-default")
                    bypass = item ~= nil
                    if bypass then log(("ride: the pet wants %s — trying %s instead"):format(label, tostring(item.id))) end
                    if not item then Pref:park(s, "ride", "wants " .. label .. " (no stroller to try instead)", 300) end
                end
            else
                cat, item = "strollers", firstItem("strollers", "stroller-default")
                if not item then
                    for _, it in pairs(me() and me().inventory.transport or {}) do
                        local e = G.IDB.transport[it.id]
                        if e and not e.is_roller_skates and not isLocked(it) then cat, item = "transport", it break end
                    end
                end
                if not item then log("ride: no stroller or vehicle in your backpack") break end
            end
            if item then
                local before = tonumber((needEntry(s, "ride") or {}).progress)
                local ran
                if cat == "transport" then ran = vehicleRide(s, item, during) else ran = strollerRide(s, item, walkers, during) end
                local after = needEntry(s, "ride")
                if after and ran and (kind or cat == "transport") and tonumber(after.progress) == before then
                    Pref:park(s, "ride", "riding " .. tostring(item.id) .. " didn't count", bypass and 600 or 1200)
                elseif bypass and ran then
                    log("ride: the stroller counted even though the pet wished for something else")
                end
            end
        end
    end
    return not anyNeed(pets, "ride")
end

local function petMe(subject)
    if not ensureOut(subject.unique) then return false end
    local w = wrapperOf(subject.unique)
    local FPA = G.UIM and G.UIM.apps.FocusPetApp
    local ph = FPA and FPA.petting_handler
    if not (w and ph) then return false end
    setStatus("Petting the pet")
    if Popups and Popups.clearBlockers then pcall(function() Popups:clearBlockers() end) task.wait(0.4) end
    if not G.asGame(function() FPA:capture_focus(w) end) then return false end
    task.wait(0.8)
    local restored = false
    local function restore()
        if restored then return end
        restored = true
        ph.is_holding_pet_button = false
        rawset(ph, "get_position", nil)
        G.asGame(function() FPA:release_focus() end)
        G.asGame(G.UIM.set_app_visibility, "FocusPetApp", false)
    end
    task.delay(20, restore)
    local centre, i = Workspace.CurrentCamera.ViewportSize * 0.5, 0
    rawset(ph, "get_position", function()
        i += 1
        return centre + Vector2.new(math.sin(i) * 12, math.cos(i) * 12)
    end)
    ph.is_holding_pet_button = true
    task.spawn(function() G.asGame(function() ph:start_petting("pet_me") end) end)
    waitCleared({ subject }, "pet_me", 10)
    task.wait(0.3)
    restore()
    return not hasNeed(subject, "pet_me")
end

local function farmPets()
    local out = {}
    if C.PetFarm or Eggs:hatching() then
        for _, u in ipairs(Farm:uniques()) do out[#out + 1] = petSubject(u) end
    end
    return out
end

local function sideJobs(except, tried, away, busy, quick)
    tried = tried or {}
    local function want(s, n)
        return n ~= except and not (busy and busy[s.key]) and hasNeed(s, n) and not table.find(C.Skip, n)
            and not blocked(s, n) and not tried[s.key .. "|" .. n] and not (away and away())
    end
    local function did(s, n)
        if not hasNeed(s, n) then
            succeed(s, n)
            log(("%s %s done (while waiting)"):format(s.kind, n))
        else
            tried[s.key .. "|" .. n] = true
        end
    end
    if C.BabyFarm and team() == "Babies" then
        for _, n in ipairs({ "hungry", "thirsty", "sick" }) do
            if want(BABY, n) then babyEat(n) did(BABY, n) end
        end
    end
    for _, s in ipairs(farmPets()) do
        if want(s, "mystery") then
            local a, prefer = AREA[except], nil
            if a then
                prefer = { [except] = true }
                for n in pairs(a.room or {}) do prefer[n] = true end
            end
            doMystery(s, prefer)
            did(s, "mystery")
        end
        for _, n in ipairs({ "hungry", "thirsty", "sick" }) do
            if want(s, n) and (n == "sick" or C.PetFood ~= "Free bowls only") then
                feedWithItem(s, n)
                did(s, n)
            end
        end
        if not quick then
            if want(s, "play") then petPlay(s, true) did(s, "play") end
            if want(s, "pet_me") then petMe(s) did(s, "pet_me") end
        end
    end
    if quick then return end
    local a = AREA[except]
    if a and a.anchor then
        local walkers = {}
        for _, s in ipairs(farmPets()) do
            local _, wish = Pref:of(s, "walk")
            if want(s, "walk") and not wish and wrapperOf(s.unique) then walkers[#walkers + 1] = s end
        end
        if #walkers > 0 then
            local _, hrp = char()
            local origin = hrp and hrp.Position
            moveUntil(function() return anyNeed(walkers, "walk") end, 45, 10, function()
                local sum = 0
                for _, p in ipairs(walkers) do sum += math.min(1, Pref.progress(p, "walk")) end
                return sum
            end)
            for _, s in ipairs(walkers) do did(s, "walk") end
            local _, hrp2, hum = char()
            if origin and hum then hum:MoveTo(origin) end
        end
    end
end

local function doArea(need, subjects)
    local a = AREA[need]
    if a.anchor and C.TaskFloor and Floor.model then
        if not goFloor(a.anchor) then return false end
    else
        if not goTo(a.dest) then return false end
        if a.anchor then tpTo(anchorPos(a.anchor)) end
    end
    setStatus(("%s at %s (≈50 s, %d at once) + small tasks meanwhile"):format(need, a.anchor or a.dest, #subjects))
    local function progress()
        local best, now = 0, Workspace:GetServerTimeNow()
        for _, s in ipairs(subjects) do
            local e = needEntry(s, need)
            if e then
                local p = tonumber(e.progress) or 0
                local rate, ts = tonumber(e.rate) or 0, tonumber(e.rate_timestamp) or -1
                if rate > 0 and ts > 0 then p += rate * math.max(0, now - ts) end
                best = math.max(best, p)
            end
        end
        return best
    end
    local t0, lastP, movedAt, restarts = os.clock(), -1, os.clock(), 0
    local tried = {}
    local function away() return not a.anchor and location() ~= a.dest and not G.IM.entering end
    local origin = a.anchor == "camp" and anchorPos("camp") or nil
    local function roomJobs()
        if not a.room or (a.anchor and not origin) or away() then return end
        if os.clock() + 45 > (S.jobEnd or math.huge) then return end
        local _, hrp = char()
        if not hrp then return end
        local subs = {}
        if C.BabyFarm and team() == "Babies" then subs[#subs + 1] = BABY end
        for _, s in ipairs(farmPets()) do subs[#subs + 1] = s end
        local assign, taken = {}, {}
        for _, s in ipairs(subs) do
            for _, n in ipairs({ "sleepy", "hungry", "thirsty" }) do
                local key = "room|" .. s.key .. "|" .. n
                local food = n == "hungry" or n == "thirsty"
                local foodOk = not food or tried[s.key .. "|" .. n]
                    or (s.kind == "pet" and C.PetFood == "Free bowls only")
                if a.room[n] and n ~= need and foodOk and not tried[key] and hasNeed(s, n)
                   and not table.find(C.Skip, n) and not blocked(s, n) then
                    local model, block = findFurniture(n, teamOf(s), taken, origin or hrp.Position)
                    local inside = block and (origin and (block.Position - origin).Magnitude < 100
                        or (not origin and location() == a.dest and (block.Position - hrp.Position).Magnitude < 400))
                    if model and inside then
                        assign[#assign + 1] = { subject = s, model = model, block = block, need = n, key = key }
                        taken[block] = true
                        break
                    end
                end
            end
        end
        if #assign == 0 then return end
        local anchor
        for _, x in ipairs(assign) do if x.subject.kind == "pet" then anchor = x.block.Position break end end
        anchor = anchor or assign[1].block.Position
        local near, names = {}, {}
        for _, x in ipairs(assign) do
            if (x.block.Position - anchor).Magnitude <= 20 then
                near[#near + 1] = x
                names[#names + 1] = x.subject.kind .. " " .. x.need
            end
        end
        setStatus(("%s + %s at once (%s)"):format(need, table.concat(names, ", "), a.anchor or a.dest))
        if origin then
            tpTo(anchor + Vector3.new(3, -2, 3))
            settle(1.5)
            local _, me2 = char()
            for _, x in ipairs(near) do
                local w = x.subject.kind ~= "baby" and wrapperOf(x.subject.unique)
                local root = w and (w.char.PrimaryPart or w.char:FindFirstChild("HumanoidRootPart"))
                if x.subject.kind ~= "baby" and me2 and (not root or (root.Position - me2.Position).Magnitude > 30) then
                    invoke("ToolAPI/Unequip", x.subject.unique)
                    task.wait(0.3)
                    ensureOut(x.subject.unique)
                end
            end
        end
        useGroup(near, nil, anchor, function(busy) sideJobs(need, tried, away, busy, true) end)
        for _, x in ipairs(near) do
            tried[x.key] = true
            if not hasNeed(x.subject, x.need) then
                succeed(x.subject, x.need)
                log(("%s %s done (during %s)"):format(x.subject.kind, x.need, need))
            end
        end
    end
    while alive() and os.clock() - t0 < 150 do
        if not anyNeed(subjects, need) then break end
        sideJobs(need, tried, away)
        roomJobs()
        if away() then
            log(("left the %s by accident — going back in"):format(a.dest))
            goTo(a.dest)
            movedAt = os.clock()
        end
        local p = progress()
        if p > lastP + 0.002 then lastP, movedAt = p, os.clock() end
        if os.clock() - movedAt > 15 and restarts < 3 then
            restarts += 1
            log(("%s stalled at %d%% — stepping out and back in"):format(need, math.floor(p * 100)))
            if a.anchor and C.TaskFloor and Floor.model and restarts == 1 then
                tpTo(anchorPos(a.anchor))
                settle(2)
                local _, me2 = char()
                for _, s in ipairs(subjects) do
                    local w = s.kind ~= "baby" and wrapperOf(s.unique)
                    local root = w and (w.char.PrimaryPart or w.char:FindFirstChild("HumanoidRootPart"))
                    if s.kind ~= "baby" and me2 and (not root or (root.Position - me2.Position).Magnitude > 30) then
                        invoke("ToolAPI/Unequip", s.unique)
                        task.wait(0.3)
                        ensureOut(s.unique)
                    end
                end
            elseif a.anchor and C.TaskFloor and Floor.model then
                goTo("Neighborhood")
                goTo("MainMap")
                tpTo(anchorPos(a.anchor))
            else
                goTo(a.dest == "MainMap" and "Neighborhood" or "MainMap")
                goTo(a.dest)
                if a.anchor then tpTo(anchorPos(a.anchor)) end
            end
            movedAt = os.clock()
        end
        task.wait(1)
    end
    if anyNeed(subjects, need) then
        log(("%s didn't finish at %s (%d%% after %ds, %d restart(s))"):format(need, a.anchor or a.dest,
            math.floor(progress() * 100), math.floor(os.clock() - t0), restarts))
    end
    return not anyNeed(subjects, need)
end

Baby = {}

function Baby:become(wantBaby)
    if not G.ready then notify("Loading", "Game data isn't ready yet.") return false end
    local target = wantBaby and "Babies" or "Parents"
    if team() == target then notify("Form", "Already " .. target) return true end
    local ok, res = invoke("TeamAPI/ChooseTeam", target, { dont_respawn = true, source_for_logging = "avatar_editor" })
    task.wait(1.5)
    local now = team()
    log(("team -> %s (%s)"):format(now, tostring(ok and res)))
    notify("Form", now == target and ("You are now " .. target) or ("Refused: " .. tostring(res)))
    return now == target
end

Shop = { rows = {}, byId = {}, shown = {}, byLabel = {}, confirmAt = 0, autoAt = 0 }

local function currencyName(cur)
    if not cur then return "$" end
    if tostring(cur):find("ticket") then return "tickets" end
    return tostring(cur)
end

local function priceText(r)
    if (tonumber(r.cost) or 0) == 0 then return "free" end
    if not r.currency then return "$" .. tostring(r.cost) end
    return tostring(r.cost) .. " " .. currencyName(r.currency)
end

local CAT_LABEL = { food = "Food", toys = "Toys", pets = "Eggs", gifts = "Gifts", strollers = "Strollers",
                    transport = "Vehicles", pet_accessories = "Pet wear", roleplay = "Roleplay",
                    stickers = "Stickers" }
local function catLabel(cat) return CAT_LABEL[cat] or cat end

local function sellable(cat, e)
    if type(e.cost) ~= "number" or e.cost < 0 then return false end
    if cat == "pets" and not e.is_egg then return false end
    return true
end

function Shop:build()
    local rows, cats, byId = {}, {}, {}
    for id, shops in pairs(G.Hot.items or {}) do
        for cat, t in pairs(G.IDB) do
            local e = type(t) == "table" and t[id]
            if type(e) == "table" then
                if sellable(cat, e) then
                    local r = { id = id, cat = cat, name = e.name or id, cost = e.cost,
                                currency = e.currency_id, shop = next(shops) or "?",
                                egg = cat == "pets" and e.is_egg == true }
                    rows[#rows + 1] = r
                    byId[id] = r
                    cats[cat] = true
                end
                break
            end
        end
    end
    local catList = { "All" }
    for c in pairs(cats) do catList[#catList + 1] = catLabel(c) end
    table.sort(catList)
    self.rows, self.byId = rows, byId
    ui(function() UI.DShopCat:Refresh(catList) end)
    self:refresh()
end

function Shop:refresh()
    if not G.ready then return end
    local f = tostring(C.ShopSearch or ""):lower()
    local list = {}
    for _, r in ipairs(self.rows) do
        if (C.ShopCategory == "All" or catLabel(r.cat) == C.ShopCategory or r.cat == C.ShopCategory)
           and (f == "" or r.name:lower():find(f, 1, true) or r.id:lower():find(f, 1, true))
           and (not C.ShopAffordable or self:affordable(r, 0) > 0) then
            list[#list + 1] = r
        end
    end
    table.sort(list, function(a, b)
        if C.ShopSort == "Name A-Z" then return a.name < b.name end
        local ca, cb = tonumber(a.cost) or 0, tonumber(b.cost) or 0
        if ca ~= cb then
            if C.ShopSort == "Most expensive first" then return ca > cb end
            return ca < cb
        end
        return a.name < b.name
    end)
    local labels, map = {}, {}
    for _, r in ipairs(list) do
        local label = ("%s — %s"):format(r.name, priceText(r))
        if map[label] then label = label .. " (" .. r.id .. ")" end
        labels[#labels + 1] = label
        map[label] = r
    end
    self.shown, self.byLabel = list, map
    ui(function() UI.DShopItem:Refresh(labels) end)
    self:details()
end

function Shop:details()
    if not G.ready then return end
    local r = C.ShopItem and self.byLabel[C.ShopItem]
    local text
    if not r then
        text = "Pick an item"
    else
        local e = G.IDB[r.cat] and G.IDB[r.cat][r.id]
        local extra = ""
        if e and e.ailment_to_boost then extra = " · clears " .. tostring(e.ailment_to_boost) end
        if r.egg and e then extra = (" · hatches after %s xp"):format(tostring(e.xp_to_hatch)) end
        text = ("%s — %s\n%s · sold at %s · you own %d · you can buy %d now%s"):format(
            r.name, priceText(r), catLabel(r.cat), tostring(r.shop), self:owned(r), self:affordable(r, 0), extra)
    end
    ui(function() UI.PItem:Set({ Title = "Selected item", Content = text }) end)
end

function Shop:owned(r)
    local d, n = me(), 0
    for _, it in pairs(d and d.inventory[r.cat] or {}) do
        if it.id == r.id then n += 1 end
    end
    return n
end

function Shop:affordable(r, reserve)
    local cap = 99
    local okL, plm = pcall(G.CD.get, "purchase_limit_manager")
    local lim = okL and plm and plm.purchase_limits and plm.purchase_limits[r.id]
    if lim then cap = math.min(cap, (tonumber(lim.max_purchases) or 0) - (tonumber(lim.purchases) or 0)) end
    local cost = tonumber(r.cost)
    if not cost or cost <= 0 then return math.max(0, cap) end
    local spendable = balance(r.currency) - (r.currency and 0 or (reserve or 0))
    return math.clamp(math.floor(spendable / cost), 0, math.max(0, cap))
end

function Shop:buy(r, n)
    local e = G.IDB[r.cat] and G.IDB[r.cat][r.id]
    if not (e and sellable(r.cat, e)) then
        log("refused to buy " .. tostring(r.id) .. " — not sold for bucks")
        return false, "not for sale"
    end
    n = math.clamp(math.floor(tonumber(n) or 1), 1, 99)
    local before = balance(r.currency)
    local ok, res = invoke("ShopAPI/BuyItem", r.cat, r.id, { buy_count = n })
    task.wait(0.4)
    local spent = before - balance(r.currency)
    local good = ok and (res == "success" or res == true)
    if good then S.bought += n end
    log(("buy %dx %s: %s (-%d %s)"):format(n, r.id, tostring(ok and res or "error"), spent, currencyName(r.currency)))
    return good, res
end

function Shop:buySelected(n)
    if not G.ready then notify("Shop", "Still loading.") return end
    local r = C.ShopItem and self.byLabel[C.ShopItem]
    if not r then notify("Shop", "Pick an item first.") return end
    local count = n == "max" and self:affordable(r, C.KeepBucks) or (tonumber(n) or C.ShopAmount)
    if count < 1 then notify("Shop", "You can't afford " .. r.name .. " right now.") return end
    local good, res = self:buy(r, count)
    notify("Shop", good and ("Bought %dx %s"):format(count, r.name) or ("Refused: " .. tostring(res)))
    self:details()
end

function Shop:buyAll()
    if not G.ready then notify("Shop", "Still loading.") return end
    if os.clock() - self.confirmAt > 6 then
        self.confirmAt = os.clock()
        notify("Confirm", ("Press again within 6 s to buy %dx of all %d listed items.")
            :format(C.ShopAmount, #self.shown))
        return
    end
    self.confirmAt = 0
    local okN, badN = 0, 0
    for _, r in ipairs(self.shown) do
        if not alive() then break end
        if self:buy(r, C.ShopAmount) then okN += 1 else badN += 1 end
        task.wait(0.25)
    end
    notify("Shop", ("Done: %d bought, %d refused."):format(okN, badN))
    self:refresh()
end

Eggs = { hatchLabelToId = {}, buyLabelToId = {}, ready = false, warned = false }

function Eggs:build()
    local ids, owned = {}, {}
    for _, p in ipairs(allPets()) do
        if p.egg then
            ids[p.id] = true
            owned[p.id] = (owned[p.id] or 0) + 1
        end
    end
    for id, r in pairs(Shop.byId) do
        if r.egg then ids[id] = true end
    end
    local hatchLabels, hatchMap, seen, sorted = {}, {}, {}, {}
    for id in pairs(ids) do sorted[#sorted + 1] = id end
    table.sort(sorted, function(a, b) return (owned[a] or 0) > (owned[b] or 0) end)
    for _, id in ipairs(sorted) do
        local db = G.IDB.pets[id]
        local label = (db and db.name) or id
        if seen[label] then label = label .. " (" .. id .. ")" end
        seen[label] = true
        hatchLabels[#hatchLabels + 1] = label
        hatchMap[label] = id
    end
    local buyLabels, buyMap, sold = {}, {}, {}
    for _, r in pairs(Shop.byId) do if r.egg then sold[#sold + 1] = r end end
    table.sort(sold, function(a, b) return (tonumber(a.cost) or 0) < (tonumber(b.cost) or 0) end)
    for _, r in ipairs(sold) do
        local label = ("%s — %s"):format(r.name, priceText(r))
        buyLabels[#buyLabels + 1] = label
        buyMap[label] = r.id
    end
    self.hatchLabelToId, self.buyLabelToId, self.ready = hatchMap, buyMap, true
    ui(function()
        UI.DHatchList:Refresh(hatchLabels)
        UI.DBuyEgg:Refresh(buyLabels)
    end)
end

function Eggs:buyId()
    local id = self.buyLabelToId[C.BuyEgg or ""]
    if id then return id end
    local best, bestCost
    for bid, r in pairs(Shop.byId or {}) do
        local c = tonumber(r.cost)
        if r.egg and not r.currency and c and (not bestCost or c < bestCost) then best, bestCost = bid, c end
    end
    return best
end

function Eggs:allowed()
    if #C.HatchList == 0 then return nil end
    local set = {}
    for _, label in ipairs(C.HatchList) do
        local id = self.hatchLabelToId[label]
        if id then set[id] = true end
    end
    local b = C.AutoBuyEggs and self:buyId()
    if b then set[b] = true end
    return set
end

function Eggs:done()
    return C.HatchCount > 0 and S.hatched >= C.HatchCount
end

function Eggs:hatching() return (C.HatchEggs or C.AutoBuyEggs) and not self:done() end

function Eggs:ok(p)
    if not (p and p.egg) then return false end
    local allow = self:allowed()
    return allow == nil or allow[p.id] == true
end

function Eggs:tick()
    if not C.AutoBuyEggs or self:done() then return end
    local id = self:buyId()
    local r = id and Shop.byId[id]
    if not r then return end
    for _, p in ipairs(allPets()) do
        if self:ok(p) then return end
    end
    local n = Shop:affordable(r, C.KeepBucks)
    if n < 1 then
        if not self.warned then
            log("can't afford " .. r.name)
            notify("Eggs", "Not enough to buy " .. r.name)
            self.warned = true
        end
        return
    end
    self.warned = false
    local want = C.HatchCount > 0 and (C.HatchCount - S.hatched) or 3
    n = math.min(n, math.max(1, want), 99)
    setStatus(("Buying %dx %s"):format(n, r.name))
    if Shop:buy(r, n) then
        S.eggsBought += n
        notify("Egg bought", ("%dx %s"):format(n, r.name))
    end
end

function Shop:autoTick()
    if not C.ShopAuto or os.clock() - self.autoAt < 6 then return end
    self.autoAt = os.clock()
    local r = C.ShopItem and self.byLabel[C.ShopItem]
    if not r then return end
    local reserve = C.KeepBucks
    if C.AutoBuyEggs and not Eggs:done() then
        local e = Eggs:buyId() and self.byId[Eggs:buyId()]
        if e and not e.currency then reserve += tonumber(e.cost) or 0 end
    end
    local n = self:affordable(r, reserve)
    if not C.ShopMax then n = math.min(n, C.ShopAmount - self:owned(r)) end
    if n < 1 then return end
    if self:buy(r, n) then notify("Auto buy", ("%dx %s"):format(n, r.name)) end
end

Farm = { slots = {}, wasEgg = {}, readySince = {}, lastKind = {}, lastMark = 0, known = nil, warned = {} }

local function keepGrown() return C.WhenGrown == "Keep farming it (bucks)" end

function Farm:count()
    if C.PetCount ~= "2 pets" then return 1 end
    return math.clamp(maxPets(), 1, 2)
end

function Farm:uniques()
    local out = {}
    for i = 1, 2 do if self.slots[i] then out[#out + 1] = self.slots[i] end end
    return out
end

function Farm:twoPetsHint()
    if self.hinted then return end
    local want = C.PetCount == "2 pets"
    local can = maxPets() >= 2
    local cert = false
    for _, it in pairs(me() and me().inventory.gifts or {}) do
        if tostring(it.id):find("2x_pet_certificate", 1, true) then cert = true end
    end
    local msg
    if want and not can and cert then
        msg = "A Pet Handler Pro Certificate is in your backpack but not used: use it in the game (Backpack › Gifts) to unlock 2 pets."
    elseif can and not want then
        msg = "This account can have 2 pets out: set \"Pets at once\" to \"As many as the game allows\" (Farm tab)."
    end
    if msg then self.hinted = true log(msg) notify("2 pets", msg) end
end

function Farm:has(u)
    return u ~= nil and (self.slots[1] == u or self.slots[2] == u)
end

function Farm:seeAge(u)
    S.ageSeen = S.ageSeen or {}
    local p = petByUnique(u)
    if not p or p.egg then return end
    local was = S.ageSeen[u]
    if was and p.age > was then
        S.ageUps += p.age - was
        if p.age >= 6 then S.grown += 1 end
        if Farm.Pen and Farm.Pen.note then Farm.Pen.note(p.name, was, p.age, "farm") end
    end
    S.ageSeen[u] = p.age
end

function Farm:valid(p, petRules)
    if not p then return false end
    if Eggs:hatching() and not petRules then return Eggs:ok(p) end
    if not C.PetFarm or p.egg or p.temp then return false end
    if p.age >= 6 and not keepGrown() then return false end
    local kid = Kinds:idOf(C.PetKind)
    if kid and p.id ~= kid then return false end
    if type(C.FarmKinds) == "table" and #C.FarmKinds > 0 then
        local okKind = false
        for _, label in ipairs(C.FarmKinds) do
            if Kinds:idOf(label) == p.id or label == p.id then okKind = true break end
        end
        if not okKind then return false end
    end
    if C.PetVersion == "Regular only" and (p.neon or p.mega) then return false end
    if C.PetVersion == "Neon only" and not p.neon then return false end
    return true
end

function Farm:rank(p, i)
    if C.WhenGrown == "Switch, prioritized kinds first" and #C.PriorityTypes > 0 then
        for n, label in ipairs(C.PriorityTypes) do
            if Kinds:idOf(label) == p.id then return n end
        end
        return 1000
    end
    if C.WhenGrown == "Switch, same kind first" and self.lastKind[i] and p.id == self.lastKind[i] then return 0 end
    return 1
end

function Farm:memFile() return "PawifyPetFarm/AdoptMe_farm_" .. LP.Name .. ".json" end

function Farm:memory()
    if self.mem then return self.mem end
    local mem
    pcall(function() mem = getgenv().__PawifyFarmPets and getgenv().__PawifyFarmPets[LP.Name] end)
    if type(mem) ~= "table" then
        pcall(function()
            if isfile and readfile and isfile(self:memFile()) then
                mem = game:GetService("HttpService"):JSONDecode(readfile(self:memFile()))
            end
        end)
    end
    self.mem = type(mem) == "table" and mem or {}
    return self.mem
end

function Farm:remember(i, u)
    local mem = self:memory()
    if mem[tostring(i)] == u then return end
    mem[tostring(i)] = u
    pcall(function()
        local g = getgenv()
        g.__PawifyFarmPets = g.__PawifyFarmPets or {}
        g.__PawifyFarmPets[LP.Name] = mem
    end)
    pcall(function()
        if not writefile then return end
        if makefolder and isfolder and not isfolder("PawifyPetFarm") then makefolder("PawifyPetFarm") end
        writefile(self:memFile(), game:GetService("HttpService"):JSONEncode(mem))
    end)
end

function Farm:pickFor(i, blockedSet)
    local u = PetList:uniqueOf(C["Pet" .. i])
    if u and C.PetFarm then
        local p = petByUnique(u)
        if p and not blockedSet[u] and not p.egg and (p.age < 6 or keepGrown()) then return p end
        if p and not self.warned[u] then
            self.warned[u] = true
            notify("Pet " .. i, p.name .. (blockedSet[u] and " is in the pet pen or used by the other slot"
                or " is Full Grown") .. " — the slot goes back to Auto")
        end
    end
    local cur = self.slots[i] and petByUnique(self.slots[i])
    if not cur and C.StickyPet then
        local mu = self:memory()[tostring(i)]
        local mp = mu and petByUnique(mu)
        if mp and not blockedSet[mu] and self:valid(mp) then cur = mp end
        if not cur then
            for _, eu in ipairs(equippedPets()) do
                local ep = petByUnique(eu)
                if ep and not blockedSet[eu] and self:valid(ep) then cur = ep break end
            end
        end
    end
    if cur and not blockedSet[cur.unique] and PetList:uniqueOf(C["Pet" .. i]) ~= cur.unique and self:valid(cur) then
        return cur
    end
    if cur and not cur.egg then self.lastKind[i] = cur.id end
    local pool = {}
    for _, p in ipairs(allPets()) do
        if not blockedSet[p.unique] and self:valid(p) then pool[#pool + 1] = p end
    end
    if not pool[1] and Eggs:hatching() and C.PetFarm then
        if cur and not cur.egg and not blockedSet[cur.unique] and self:valid(cur, true) then return cur end
        for _, p in ipairs(allPets()) do
            if not blockedSet[p.unique] and self:valid(p, true) then pool[#pool + 1] = p end
        end
    end
    local order = C.PetOrder
    table.sort(pool, function(a, b)
        local ra, rb = self:rank(a, i), self:rank(b, i)
        if ra ~= rb then return ra < rb end
        if a.egg and b.egg and a.xp ~= b.xp then return a.xp > b.xp end
        if order == "Rarest first" and a.rarity ~= b.rarity then return a.rarity > b.rarity end
        if a.age ~= b.age then
            if order == "Oldest first" then return a.age > b.age end
            return a.age < b.age
        end
        return a.unique < b.unique
    end)
    return pool[1]
end

function Farm:checkHatch()
    for i = 1, 2 do
        local u = self.slots[i]
        if u and self.wasEgg[i] then
            local cur = petByUnique(u)
            if cur and cur.egg then
                if cur.hatchAt and cur.xp >= cur.hatchAt then
                    self.readySince[i] = self.readySince[i] or os.clock()
                    if os.clock() - self.readySince[i] > 8 and os.clock() - self.lastMark > 15 then
                        self.lastMark = os.clock()
                        local _, hrp = char()
                        fire("PetAPI/MarkHatched", cur.unique, hrp and hrp.CFrame * CFrame.new(0, 0, -4) or CFrame.new())
                        log("egg ready — confirmed the hatch")
                    end
                end
            else
                self.wasEgg[i], self.readySince[i], self.slots[i] = false, nil, nil
                S.hatched += 1
                local name
                for _, q in ipairs(self.known and allPets() or {}) do
                    if not self.known[q.unique] and not q.egg then name = q.name break end
                end
                name = name or "a pet"
                log("egg hatched: " .. name)
                notify("Egg hatched!", name)
                self.known = nil
                if Eggs:done() then
                    ui(function() UI.THatch:Set(false) end)
                    C.HatchEggs = false
                    notify("Hatching done", ("%d eggs hatched."):format(S.hatched))
                end
            end
        end
    end
end

function Farm:ensure()
    self:checkHatch()
    for _, u in ipairs(self:uniques()) do self:seeAge(u) end
    local n = self:count()
    local reserved = {}
    for i = 1, n do
        local u = PetList:uniqueOf(C["Pet" .. i])
        if u then reserved[u] = i end
    end
    local taken, list, anyEgg = {}, {}, false
    local d = me()
    local pen = d and d.idle_progression_manager and d.idle_progression_manager.active_pets or {}
    for i = 1, n do
        local blockedSet = {}
        for u, j in pairs(reserved) do if j ~= i then blockedSet[u] = true end end
        for u in pairs(taken) do blockedSet[u] = true end
        for u in pairs(pen) do blockedSet[u] = true end
        local p = self:pickFor(i, blockedSet)
        if p then
            if p.unique ~= self.slots[i] then
                self.readySince[i] = nil
                log(("pet %d: %s%s (%s)"):format(i, versionPrefix(p), p.name,
                    p.egg and "egg" or (AGE_NAME[p.age] or p.age)))
            end
            self.slots[i], self.wasEgg[i] = p.unique, p.egg
            self:remember(i, p.unique)
            taken[p.unique] = true
            list[#list + 1] = p.unique
            anyEgg = anyEgg or p.egg
        else
            if self.slots[i] then log(("pet %d: nothing left to farm with these settings"):format(i)) end
            self.slots[i], self.wasEgg[i] = nil, false
        end
    end
    for i = n + 1, 2 do self.slots[i], self.wasEgg[i] = nil, false end
    if anyEgg and not self.known then
        self.known = {}
        for _, q in ipairs(allPets()) do self.known[q.unique] = true end
    elseif not anyEgg then
        self.known = nil
    end
    if #list > 0 then setEquipped(list) end
end

local function farming() return C.PetFarm or Eggs:hatching() end

local function subjects()
    local list = {}
    if C.BabyFarm and team() == "Babies" then list[#list + 1] = BABY end
    if farming() then
        for _, u in ipairs(Farm:uniques()) do list[#list + 1] = petSubject(u) end
    end
    return list
end

local function workable(s, need)
    return RANK[need] and not table.find(C.Skip, need) and not blocked(s, need) and not UNSUPPORTED[need]
end

local function isHere(need, list, loc)
    local onFloor = C.TaskFloor and Floor:onFloor()
    local a = AREA[need]
    if a then
        if a.anchor then return onFloor end
        return loc == a.dest
    end
    if need == "mystery" or need == "pet_me" then return true end
    local allBaby = true
    for _, s in ipairs(list) do if s.kind ~= "baby" then allBaby = false end end
    if (need == "hungry" or need == "thirsty") and (allBaby or C.PetFood == "Food items first") then
        return true
    end
    if need == "sick" then return C.AutoBuyFood end
    if need == "play" or need == "walk" or need == "ride" then
        if C.TaskFloor then return onFloor end
        return not C.HomeTasks or loc == "housing"
    end
    if need == "hungry" or need == "thirsty" then
        return not C.HomeTasks or loc == "housing"
    end
    if C.HomeTasks and HOME_KIND[need] then return loc == "housing" end
    return findFurniture(need, teamOf(list[1])) ~= nil
end

local function collectJobs()
    local byNeed, order = {}, {}
    for _, s in ipairs(subjects()) do
        for _, need in ipairs(needsOf(s)) do
            if workable(s, need) then
                if not byNeed[need] then byNeed[need] = {} order[#order + 1] = need end
                table.insert(byNeed[need], s)
            end
        end
    end
    local loc, jobs = location(), {}
    for _, need in ipairs(order) do
        local list = byNeed[need]
        jobs[#jobs + 1] = { need = need, subjects = list, here = isHere(need, list, loc) and 0 or 1 }
    end
    local cover = {}
    for _, j in ipairs(jobs) do
        local room, n = AREA[j.need] and AREA[j.need].room, 0
        for _, j2 in ipairs(room and jobs or {}) do
            if j2 ~= j and room[j2.need] then n += #j2.subjects end
        end
        cover[j] = n
    end
    local hasWalk = false
    for _, j in ipairs(jobs) do if j.need == "walk" then hasWalk = true end end
    local function rank(j)
        if j.need == "ride" and hasWalk then return math.min(RANK.ride, RANK.walk - 0.5) end
        return RANK[j.need]
    end
    table.sort(jobs, function(x, y)
        local ax, ay = AREA[x.need] and 0 or 1, AREA[y.need] and 0 or 1
        if ax ~= ay then return ax < ay end
        if cover[x] ~= cover[y] then return cover[x] > cover[y] end
        if x.here ~= y.here then return x.here < y.here end
        return rank(x) < rank(y)
    end)
    return jobs
end

local function doJob(job)
    local need, list = job.need, job.subjects
    local babies, pets = {}, {}
    for _, s in ipairs(list) do
        if s.kind == "baby" then babies[#babies + 1] = s else pets[#pets + 1] = s end
    end
    local quickTried = {}
    local function during(busy) sideJobs(need, quickTried, nil, busy, true) end
    if AREA[need] then
        doArea(need, list)
    elseif need == "hungry" or need == "thirsty" or need == "sick" then
        together(babies[1] and function() babyEat(need) end or nil,
                 pets[1] and function() petsEat(pets, need, babies[1] ~= nil) end or nil)
        local rest = {}
        for _, s in ipairs(list) do
            local _, wish = Pref:of(s, need)
            if hasNeed(s, need) and (need == "sick" or (s.kind == "pet" and not wish)) then rest[#rest + 1] = s end
        end
        if #rest > 0 then doFurniture(rest, need, nil, nil, during) end
    elseif need == "mystery" then
        for _, s in ipairs(pets) do doMystery(s) end
    elseif need == "play" then
        for _, s in ipairs(pets) do petPlay(s) end
    elseif need == "walk" then
        if pets[1] then petWalk(pets, during) end
    elseif need == "ride" then
        local walkers = {}
        for _, s in ipairs(farmPets()) do
            local _, wish = Pref:of(s, "walk")
            local riding = false
            for _, p in ipairs(pets) do if p.key == s.key then riding = true end end
            if not riding and not wish and hasNeed(s, "walk") and not blocked(s, "walk")
               and not table.find(C.Skip, "walk") then
                walkers[#walkers + 1] = s
            end
        end
        if pets[1] then petRide(pets, walkers, during) end
        for _, s in ipairs(walkers) do
            if not hasNeed(s, "walk") then succeed(s, "walk") log(("pet walk done (with ride)")) end
        end
    elseif need == "pet_me" then
        for _, s in ipairs(pets) do petMe(s) end
    else
        doFurniture(list, need, nil, nil, during)
    end
end

local function runJob(job, cap)
    local limit = AREA[job.need] and 210 or (job.need == "ride" and 40 + 95 * #job.subjects)
        or (job.need == "walk" and 130) or 100
    if cap and cap < limit then limit = math.max(20, cap) end
    S.jobEnd = os.clock() + limit
    guarded(job.need, limit, doJob, job)
    S.jobEnd = nil
    for _, s in ipairs(job.subjects) do
        if hasNeed(s, job.need) then
            fail(s, job.need, "couldn't clear it")
        else
            succeed(s, job.need)
            log(("%s %s done"):format(s.kind, job.need))
        end
    end
end

Potion = { at = 0, fedAt = {} }

local function potionVersionOK(p)
    if C.PotionOnly == "Regular pets only" then return not p.neon and not p.mega end
    if C.PotionOnly == "Neon pets only" then return p.neon end
    return true
end

function Potion:owned()
    local d, first, n = me(), {}, {}
    for _, it in pairs(d and d.inventory.food or {}) do
        if not isLocked(it) then
            n[it.id] = (n[it.id] or 0) + 1
            first[it.id] = first[it.id] or it
        end
    end
    return first, n
end

function Potion:total()
    local d, n = me(), 0
    for _, it in pairs(d and d.inventory.food or {}) do
        if it.id == "pet_age_potion" then n += 1 end
    end
    return n
end

local function boostRunning(p, flag)
    if not G.RMH then return nil end
    local ok, m = pcall(G.RMH.get_timed_multiplier_for_pet, p.item, flag)
    m = ok and tonumber(m)
    if not m then return nil end
    return m > 1
end

function Potion:unfit(def, p)
    if not p then return "the pet isn't in your inventory any more" end
    if def.kind == "egg" then return (not p.egg) and "it's not an egg" or nil end
    if p.egg then return "it's still an egg" end
    if p.noPotion then return "this pet can't drink potions (" .. tostring(p.name) .. ")" end
    if isLocked(p.item) then return "it's locked in the backpack" end
    if not potionVersionOK(p) then return "\"Only on\" (" .. tostring(C.PotionOnly) .. ") rules it out" end
    if def.kind == "age" then
        if p.age >= 6 then return "it's already Full Grown" end
        if def.rareOnly and p.rarity < 4 then return "the Super potion needs Ultra-Rare or better" end
    elseif def.kind == "boost" then
        if def.flag == "aging" and p.age >= 6 then return "it's already Full Grown" end
    elseif def.kind == "fly" and p.fly then return "it can already fly"
    elseif def.kind == "ride" and p.ride then return "it can already be ridden" end
    return nil
end

function Potion:boostOn(p, def)
    local running = boostRunning(p, def.flag)
    if running == nil then running = os.clock() - (self.fedAt[p.unique .. "|" .. def.flag] or -1e9) < 900 end
    return running
end

function Potion:ageTarget(def)
    local all = allPets()
    local function eligible(p)
        return not p.egg and p.age < 6 and not isLocked(p.item) and potionVersionOK(p)
           and (not def.rareOnly or p.rarity >= 4)
    end
    if C.PotionTarget == "Smart (finish neon sets, then farm pet)" then
        local grown = {}
        for _, p in ipairs(all) do
            if not p.egg and p.age >= 6 and not p.mega then
                local k = p.id .. (p.neon and "|n" or "|r")
                grown[k] = (grown[k] or 0) + 1
            end
        end
        local best
        for _, p in ipairs(all) do
            if eligible(p) and (grown[p.id .. (p.neon and "|n" or "|r")] or 0) >= 3 then
                if not best or p.age > best.age or (p.age == best.age and p.xp > best.xp) then best = p end
            end
        end
        if best then return best, "finishes a neon set" end
    end
    for _, u in ipairs(Farm:uniques()) do
        local p = petByUnique(u)
        if p and eligible(p) then return p, "farm pet" end
    end
    return nil
end

function Potion:targetFor(def)
    if C.PotionTarget == "Chosen kinds (below)" and not (def.kind == "boost" and not C.Potion) then
        local want, named = {}, 0
        for _, label in ipairs(C.PotionKinds) do
            named += 1
            local id = Kinds:idOf(label)
            if id then want[id] = true end
        end
        if named > 0 and next(want) == nil then return nil, nil, "none of the chosen kinds is a pet you own" end
        local best, reasons, seen = nil, {}, 0
        for _, p in ipairs(allPets()) do
            if named == 0 or want[p.id] then
                seen += 1
                local why = self:unfit(def, p)
                    or (def.kind == "boost" and self:boostOn(p, def) and "that boost is still running")
                    or (blocked({ key = p.unique }, "potion:" .. def.id) and "refused a moment ago, retrying later")
                if why then reasons[why] = (reasons[why] or 0) + 1
                elseif not best or p.age > best.age or (p.age == best.age and (p.xp or 0) > (best.xp or 0)) then best = p end
            end
        end
        if best then return best, "chosen kind" end
        if seen == 0 then return nil, nil, "no pet of the chosen kinds in your inventory" end
        local parts = {}
        for why, n in pairs(reasons) do parts[#parts + 1] = n .. " × " .. why end
        table.sort(parts)
        return nil, nil, ("all %d pets of the chosen kinds are done or unfit: %s"):format(seen, table.concat(parts, ", "))
    end
    if def.kind == "age" then
        local p, why = self:ageTarget(def)
        if p then return p, why end
        local fu = Farm:uniques()[1]
        local fp = fu and petByUnique(fu)
        return nil, nil, fp and ("farm pet " .. fp.name .. ": " .. tostring(self:unfit(def, fp)))
            or "no farm pet out (turn on Auto Farm Pet, or pick kinds under \"Use potions on\")"
    end
    if def.kind == "boost" then
        if not farming() then return nil, nil, "no farm running" end
        for _, u in ipairs(Farm:uniques()) do
            local p = petByUnique(u)
            local running = p and boostRunning(p, def.flag)
            if running == nil and p then
                if not self.warned then
                    self.warned = true
                    log("potion: can't read boost timers — feeding on a 900 s timer instead")
                end
                running = os.clock() - (self.fedAt[p.unique .. "|" .. def.flag] or -1e9) < 900
            end
            if p and not p.egg and potionVersionOK(p) and not running
               and (def.flag ~= "aging" or p.age < 6) then
                return p, "farm pet"
            end
        end
        return nil
    end
    if def.kind == "egg" then
        if not Eggs:hatching() then return nil end
        for _, u in ipairs(Farm:uniques()) do
            local p = petByUnique(u)
            if p and p.egg and not (p.hatchAt and p.xp >= p.hatchAt) then return p, "farmed egg" end
        end
        return nil
    end
    local best
    for _, p in ipairs(allPets()) do
        local has = (def.kind == "fly" and p.fly) or (def.kind == "ride" and p.ride)
        if not p.egg and not has and not isLocked(p.item) and potionVersionOK(p) then
            if not best or p.rarity > best.rarity
               or (p.rarity == best.rarity and (p.mega and 2 or p.neon and 1 or 0) > (best.mega and 2 or best.neon and 1 or 0))
               or (p.rarity == best.rarity and p.neon == best.neon and p.mega == best.mega and p.age > best.age) then
                best = p
            end
        end
    end
    return best, "rarest without it"
end

function Potion:give(def, item, pet, why)
    if not ensureOut(pet.unique) then
        fail({ kind = "potion", key = pet.unique }, "potion:" .. def.id,
            pet.name .. " couldn't be equipped (in the pet pen? locked?)")
        return false
    end
    local w = wrapperOf(pet.unique)
    local eff = G.Pots[item.id]
    if eff and type(eff.validate) == "function" then
        local okV, can, msg = pcall(eff.validate, w, pet.item)
        if okV and can == false then
            fail({ kind = "potion", key = pet.unique }, "potion:" .. def.id, tostring(msg))
            return false
        end
    end
    setStatus(("%s -> %s (%s)"):format(def.label, pet.name, why or ""))
    local before = pet.age
    if def.kind == "age" then Farm:seeAge(pet.unique) end
    local t0 = os.clock()
    local fed = feedPet(pet.unique, item)
    if not fed then
        task.wait(1)
        fed = feedPet(pet.unique, item)
    end
    if not fed then
        fail({ kind = "potion", key = pet.unique }, "potion:" .. def.id, "server refused " .. item.id)
        return false
    end
    if not consumed(item, 8) then
        fail({ kind = "potion", key = pet.unique }, "potion:" .. def.id, pet.name .. " didn't drink it (left on the ground)")
        return false
    end
    local after = petByUnique(pet.unique)
    S.potions += 1
    if def.kind == "age" then Farm:seeAge(pet.unique) end
    if def.kind == "boost" then self.fedAt[pet.unique .. "|" .. def.flag] = os.clock() end
    local aged = def.kind == "age" and after and after.age > before
    local msg = ("%s -> %s (%s, %.1f s)"):format(def.label, pet.name,
        aged and ((AGE_NAME[before] or before) .. " -> " .. (AGE_NAME[after.age] or after.age))
            or (after and (AGE_NAME[after.age] or tostring(after.age)) or "?"),
        os.clock() - t0)
    log("potion " .. msg .. " (" .. tostring(why) .. ")")
    if aged then notify("Age up!", pet.name .. " is now " .. (AGE_NAME[after.age] or after.age)) end
    return true
end

function Potion:tick()
    if not (C.Potion or C.BucksPotion or C.AgingPotion) or os.clock() - self.at < 1 then return end
    self.at = os.clock()
    local first = self:owned()
    local given = 0
    for _, def in ipairs(POTIONS) do
        local item = first[def.id]
        local wanted = (C.Potion and table.find(C.PotionTypes, def.label))
            or (C.BucksPotion and def.id == "pet_bonus_bucks_potion")
            or (C.AgingPotion and def.id == "pet_bonus_aging_potion")
        if item and wanted then
            local pet, why, none = self:targetFor(def)
            if pet and not blocked({ key = pet.unique }, "potion:" .. def.id) then
                while pet and given < 5 and self:give(def, item, pet, why) do
                    given += 1
                    task.wait(1)
                    first = self:owned()
                    item = first[def.id]
                    if not item then break end
                    pet, why = self:targetFor(def)
                    if pet and blocked({ key = pet.unique }, "potion:" .. def.id) then pet = nil end
                end
                if given > 0 then return end
            elseif not pet and none then
                self.noneWhy = self.noneWhy or {}
                if self.noneWhy[def.id] ~= none then
                    self.noneWhy[def.id] = none
                    log(("potion %s not used — %s"):format(def.label, none))
                end
            end
        end
    end
end

Neon = {}

function Neon:groups()
    local kinds = {}
    for _, label in ipairs(C.NeonKinds) do
        local id = Kinds:idOf(label)
        if id then kinds[id] = true end
    end
    local anyKind = next(kinds) == nil
    local g = {}
    for _, p in ipairs(allPets()) do
        if not p.egg and p.age >= 6 and not p.mega and not Farm:has(p.unique)
           and not isLocked(p.item) and (anyKind or kinds[p.id]) then
            local ver = p.neon and "neon" or "regular"
            if (ver == "regular" and C.Neon) or (ver == "neon" and C.Mega) then
                local k = p.id .. "|" .. ver
                g[k] = g[k] or {}
                table.insert(g[k], p)
            end
        end
    end
    return g
end

function Neon:ready()
    local out = {}
    for k, list in pairs(self:groups()) do
        if #list >= 4 then out[#out + 1] = ("%s %s x%d"):format(list[1].name, k:match("|(.+)$"), #list) end
    end
    table.sort(out)
    return out
end

function Neon:fuse(list)
    local uniques = { list[1].unique, list[2].unique, list[3].unique, list[4].unique }
    local eq = equippedPets()
    for _, u in ipairs(uniques) do
        if table.find(eq, u) then fire("ToolAPI/UnequipAll") task.wait(0.8) break end
    end
    local ok, newU, kind = invoke("PetAPI/DoNeonFusion", uniques)
    if not (ok and newU) and goTo("Cave") then
        ok, newU, kind = invoke("PetAPI/DoNeonFusion", uniques)
    end
    return ok and newU ~= nil, kind
end

function Neon:tick()
    if not (C.Neon or C.Mega) then return end
    for k, list in pairs(self:groups()) do
        if #list >= 4 and not blocked({ key = k }, "fuse") then
            local mega = list[1].neon
            setStatus(("Fusing 4 %s into %s"):format(list[1].name, mega and "Mega" or "Neon"))
            local ok, kind = self:fuse(list)
            if ok then
                if mega then S.megas += 1 else S.neons += 1 end
                log(("%s made: %s"):format(mega and "MEGA" or "NEON", tostring(kind or list[1].id)))
                notify(mega and "Mega Neon!" or "Neon!", list[1].name)
            else
                fail({ key = k }, "fuse", "fusion refused for " .. list[1].name)
            end
            return
        end
    end
end

do

Release = { confirmAt = 0, lastAt = 0, previewAt = 0, preview = "—" }

local RARITY_LABEL = { common = "Common", uncommon = "Uncommon", rare = "Rare",
                       ultra_rare = "Ultra-Rare", legendary = "Legendary" }
local VRANK = { Regular = 1, Neon = 2, Mega = 3 }
local BATCH = 25

local function versionOf(p) return p.mega and "Mega" or (p.neon and "Neon" or "Regular") end

function Release:protected()
    local d, set = me(), {}
    for id in pairs(UI.protectedPets) do set[id]=true end
    if not UI.petMarksReady then for _,p in ipairs(allPets()) do set[p.unique]=true end end
    for _, u in ipairs(equippedPets()) do set[u] = true end
    for _, u in ipairs(Farm:uniques()) do set[u] = true end
    for _, key in ipairs({ "Pet1", "Pet2" }) do
        local u = PetList:uniqueOf(C[key])
        if u then set[u] = true end
    end
    local pen = d and d.idle_progression_manager and d.idle_progression_manager.active_pets
    for u in pairs(pen or {}) do set[u] = true end
    local prm = d and d.pet_recycler_manager
    for u in pairs(prm and prm.uniques or {}) do set[u] = true end
    return set
end

function Release:matches(p, protected, kinds)
    local db = G.IDB.pets[p.item.kind or p.id]
    if not db or db.is_egg or db.temporary or db.disallow_recycling then return false end
    local pr = p.item.properties or {}
    if pr.temporary or protected[p.unique] or isLocked(p.item) then return false end
    if C.ReleaseKeepFR and (pr.flyable or pr.rideable) then return false end
    if not table.find(C.ReleaseVersions, versionOf(p)) then return false end
    if #C.ReleaseAges > 0 and not table.find(C.ReleaseAges, AGE_NAME[p.age] or "") then return false end
    if C.ReleaseBy == "Kind" then return kinds[p.id] == true end
    return table.find(C.ReleaseRarities, RARITY_LABEL[db.rarity] or tostring(db.rarity)) ~= nil
end

function Release:candidates()
    if C.ReleaseBy == "Kind" and #C.ReleaseKinds == 0 then return {} end
    if C.ReleaseBy ~= "Kind" and #C.ReleaseRarities == 0 then return {} end
    local kinds = {}
    for _, label in ipairs(C.ReleaseKinds) do
        local id = Kinds:idOf(label)
        if id then kinds[id] = true end
    end
    local protected = self:protected()
    local all = allPets()
    local keep = {}
    if C.ReleaseKeep > 0 then
        local byKind = {}
        for _, p in ipairs(all) do
            if not p.egg then
                byKind[p.id] = byKind[p.id] or {}
                table.insert(byKind[p.id], p)
            end
        end
        for _, list in pairs(byKind) do
            table.sort(list, function(a, b)
                local va, vb = VRANK[versionOf(a)], VRANK[versionOf(b)]
                if va ~= vb then return va > vb end
                return a.age > b.age
            end)
            for i = 1, math.min(C.ReleaseKeep, #list) do keep[list[i].unique] = true end
        end
    end
    local out = {}
    for _, p in ipairs(all) do
        if not keep[p.unique] and self:matches(p, protected, kinds) then out[#out + 1] = p end
    end
    return out
end

function Release:value(p)
    if not G.PRC then return 0 end
    local ok, v = pcall(G.PRC.get_pet_value, p.item)
    return ok and tonumber(v) or 0
end

function Release:summary(list)
    local tickets, byName = 0, {}
    for _, p in ipairs(list) do
        tickets += math.floor(self:value(p))
        byName[p.name] = (byName[p.name] or 0) + 1
    end
    local rows = {}
    for name, n in pairs(byName) do rows[#rows + 1] = { name = name, n = n } end
    table.sort(rows, function(a, b) return a.n > b.n end)
    local top = {}
    for i = 1, math.min(5, #rows) do top[i] = ("%s x%d"):format(rows[i].name, rows[i].n) end
    return tickets, top
end

function Release:recycler()
    local ok, list = pcall(G.FMT.get_furniture_models_list)
    for _, m in ipairs(ok and list or {}) do
        if m.Parent and m:GetAttribute("furniture_kind") == "pet_recycler" then
            local ub = m:FindFirstChild("UseBlocks")
            local block = ub and ub:FindFirstChild("UseBlock")
            if block then return m, block end
        end
    end
    return nil
end

function Release:run(list)
    if #list == 0 then return 0 end
    if not goTo("Nursery") then return 0 end
    local model, block = self:recycler()
    if not model then
        task.wait(2)
        model, block = self:recycler()
    end
    if not model then log("pet recycler not found in the Nursery") return 0 end
    local set, batch, allowed = {}, {}, {}
    for _, p in ipairs(self:candidates()) do allowed[p.unique] = true end
    for _, p in ipairs(list) do
        if allowed[p.unique] and #batch < BATCH then
            set[p.unique] = true
            batch[#batch + 1] = p
        end
    end
    if #batch == 0 then return 0 end
    local tickets = self:summary(batch)
    setStatus(("Releasing %d pets (~%d tickets)"):format(#batch, tickets))
    tpTo(block.Position + Vector3.new(3, -2, 3))
    task.wait(0.4)
    task.spawn(function()
        for id in pairs(set) do if not UI.petMarksReady or UI.protectedPets[id] then return end end
        invoke("HousingAPI/ActivateInteriorFurniture", model:GetAttribute("furniture_unique"),
            block.Name, { uniques = set }, LP.Character)
    end)
    local gone, t0 = 0, os.clock()
    while os.clock() - t0 < 15 do
        gone = 0
        for _, p in ipairs(batch) do
            if not petByUnique(p.unique) then gone += 1 end
        end
        if gone == #batch then break end
        task.wait(0.5)
    end
    unseat()
    S.released = (S.released or 0) + gone
    log(("released %d/%d pets (~%d tickets on the way)"):format(gone, #batch, tickets))
    if gone > 0 then
        notify("Pets released", ("%d pets — ~%d tickets arrive in about a minute"):format(gone, tickets))
    else
        fail({ kind = "release", key = "recycler" }, "release", "the recycler took nothing")
    end
    return gone
end

function Release:collect()
    if os.clock() - (self.collectAt or 0) < 10 then return end
    self.collectAt = os.clock()
    local d = me()
    local saved = d and d.pet_recycler_manager and tonumber(d.pet_recycler_manager.saved_tickets) or 0
    if saved <= 0 then return end
    local ok, res = invoke("PetRecyclerAPI/TicketsCollected")
    if ok and res then
        S.tickets = (S.tickets or 0) + saved
        log(("collected %d recycler tickets"):format(saved))
        notify("Tickets collected", ("+%d recycler tickets"):format(saved))
    end
end

function Release:tick()
    if not C.ReleaseAuto or os.clock() - self.lastAt < 20 then return end
    if blocked({ key = "recycler" }, "release") then return end
    self.lastAt = os.clock()
    local list = self:candidates()
    if #list > 0 then self:run(list) end
end

function Release:manual()
    if not G.ready then notify("Release", "Still loading.") return end
    local list = self:candidates()
    if #list == 0 then notify("Release", "Nothing matches your filters.") return end
    local ids = {}
    for _, p in ipairs(list) do ids[#ids + 1] = p.unique end
    table.sort(ids)
    local signature = table.concat(ids, "|")
    if self.confirmAt == 0 or os.clock() - self.confirmAt > 6 or self.signature ~= signature then
        self.confirmAt, self.signature = os.clock(), signature
        local tickets = self:summary(list)
        notify("Confirm release", ("Press again within 6 s to release %d pets (~%d tickets). "
            .. "This cannot be undone."):format(#list, tickets))
        return
    end
    self.confirmAt = 0
    if Lock.held then notify("Release", "Waiting for the farm to finish its current step…") end
    Lock:run(function()
        while alive() and #list > 0 do
            local ok, n = guarded("release", 60, function() return self:run(list) end)
            if not ok or (n or 0) == 0 then break end
            local remaining = {}
            for _, p in ipairs(list) do if petByUnique(p.unique) then remaining[#remaining + 1] = p end end
            list = remaining
        end
    end)
end

function Release:refreshPreview()
    if os.clock() - self.previewAt < 10 then return self.preview end
    self.previewAt = os.clock()
    local list = self:candidates()
    if #list == 0 then
        self.preview = "nothing with these filters"
    else
        local tickets, top = self:summary(list)
        self.preview = ("%d pets -> ~%d tickets\n%s"):format(#list, tickets, table.concat(top, ", "))
    end
    return self.preview
end

License = { running = false }

function License:has()
    if not G.TLH then return false end
    local ok, r = pcall(G.TLH.player_has_trade_license)
    return ok and r == true
end

function License:get()
    if not G.ready then notify("License", "Still loading.") return end
    if self:has() then notify("License", "You already have a trading license.") return end
    if self.running then return end
    self.running = true
    if Lock.held then notify("License", "Waiting for the farm to finish its current step…") end
    Lock:run(function()
        guarded("license", 120, function()
            local rep = G.API:FindFirstChild("TradeAPI/QuizAnswerReported")
            local last
            local conn = rep and rep.OnClientEvent:Connect(function(correct, finished)
                last = { correct = correct, finished = finished }
            end)
            for _ = 1, 3 do
                if self:has() then break end
                if not goTo("TradeLicenseZone") then notify("License", "Couldn't reach the license room.") break end
                task.wait(1.5)
                fire("TradeAPI/BeginQuiz")
                local w = 0
                while not G.CD.get("trade_license_quiz_manager") and w < 8 do w += task.wait(0.25) end
                local done = false
                for _ = 1, 12 do
                    local qm = G.CD.get("trade_license_quiz_manager")
                    local q = qm and qm.quiz and qm.quiz[qm.question_index]
                    if not q then break end
                    setStatus(("License quiz: question %d/%d"):format(qm.question_index, #qm.quiz))
                    last = nil
                    task.wait(1)
                    fire("TradeAPI/AnswerQuizQuestion", q.answer)
                    local t = 0
                    while not last and t < 8 do t += task.wait(0.2) end
                    if not (last and last.correct) then break end
                    if last.finished then done = true break end
                end
                if done then
                    local t = 0
                    while not self:has() and t < 8 do t += task.wait(0.5) end
                    break
                end
            end
            if conn then conn:Disconnect() end
        end)
        if self:has() then
            log("trading license obtained")
            notify("Trading license", "Done — you can trade now.")
        else
            notify("Trading license", "Didn't get it this time — check the log.")
        end
        goBase()
    end)
    self.running = false
end

Pay = { confirmAt = 0, autoAt = 0, last = "—" }
local MANNEQUIN_KIND = "mannequins_2024_mannequin"

local function findPlayer(name)
    name = tostring(name or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then return nil end
    for _, p in ipairs(Players:GetPlayers()) do
        if p.Name:lower() == name then return p end
    end
    return nil
end

function Pay:mannequins(owner)
    local out = {}
    for _, fm in ipairs(CollectionService:GetTagged("FurnitureMannequin")) do
        local m = fm:FindFirstChild("Mannequin")
        local o = m and m:FindFirstChild("Owner")
        if m and o and o.Value == owner then
            out[#out + 1] = {
                id = fm:GetAttribute("furniture_unique"), model = fm,
                version = m:GetAttribute("outfit_version"),
                price = tonumber(m:GetAttribute("price")) or 0,
                forSale = m:GetAttribute("for_sale") == true,
            }
        end
    end
    table.sort(out, function(a, b) return a.price > b.price end)
    return out
end

function Pay:dropCopy(version)
    local ok, list = pcall(G.CD.get, "outfits")
    for _, o in pairs(ok and list or {}) do
        if type(o) == "table" and o.source_outfit_version == version then
            fire("AvatarAPI/DeleteOutfit", "player", o.name, nil)
            task.wait(0.5)
            return true
        end
    end
    return false
end

function Pay:send(owner, amount)
    if owner == LP then return 0, "you can't pay yourself" end
    if not goTo("housing", owner) then return 0, "couldn't enter " .. owner.Name .. "'s house" end
    local m, t = nil, 0
    while t < 10 do
        for _, x in ipairs(self:mannequins(owner)) do
            if x.forSale and x.price > 0 then m = x break end
        end
        if m then break end
        t += task.wait(0.5)
    end
    if not m then return 0, owner.Name .. " has no mannequin on sale" end
    local spent, why = 0, "done"
    while alive() and spent + m.price <= amount do
        if bucks() < m.price then why = "out of bucks" break end
        self:dropCopy(m.version)
        setStatus(("Paying %s: $%d / $%d"):format(owner.Name, spent, amount))
        local before = bucks()
        local ok, res = invoke("AvatarAPI/BuyMannequinOutfit", owner, m.id, m.version, m.price)
        task.wait(0.8)
        local paid = before - bucks()
        if not (ok and res) or paid <= 0 then why = "the buy was refused (" .. tostring(ok and res) .. ")" break end
        spent += paid
        S.paid += paid
        self:dropCopy(m.version)
        local fresh = self:mannequins(owner)
        for _, x in ipairs(fresh) do if x.id == m.id then m = x end end
        if not m.forSale or m.price <= 0 then why = "their mannequin went off sale" break end
        task.wait(0.4)
    end
    if spent + m.price > amount and why == "done" and spent < amount then
        why = ("the rest ($%d) is under one buy ($%d)"):format(amount - spent, m.price)
    end
    return spent, why
end

function Pay:run(amount, selectedOwner)
    local owner = selectedOwner or findPlayer(C.PayTo)
    if not owner then notify("Pay", "\"" .. tostring(C.PayTo) .. "\" isn't in this server.") return end
    local spent, why = 0, "?"
    guarded("pay", 180, function() spent, why = self:send(owner, amount) end)
    self.last = ("Paid %s $%d — %s"):format(owner.Name, spent, why)
    log(self.last)
    notify("Pay", self.last)
end

function Pay:manual()
    if not G.ready then notify("Pay", "Still loading.") return end
    if C.PayAmount <= 0 then notify("Pay", "Set an amount first.") return end
    local owner = findPlayer(C.PayTo)
    if not owner then notify("Pay", "\"" .. tostring(C.PayTo) .. "\" isn't in this server.") return end
    local signature = tostring(owner.UserId) .. ":" .. tostring(C.PayAmount)
    if self.confirmAt == 0 or os.clock() - self.confirmAt > 6 or self.signature ~= signature then
        self.confirmAt, self.signature = os.clock(), signature
        notify("Confirm payment", ("Press again within 6 s to send up to $%d to %s."):format(C.PayAmount, owner.Name))
        return
    end
    self.confirmAt = 0
    if Lock.held then notify("Pay", "Waiting for the farm to finish its current step…") end
    Lock:run(function()
        if self.signature == signature and findPlayer(C.PayTo) == owner and tostring(owner.UserId) .. ":" .. tostring(C.PayAmount) == signature then
            self:run(C.PayAmount, owner)
            goBase()
        end
    end)
end

function Pay:tick()
    if not C.PayAuto or os.clock() - self.autoAt < 60 then return end
    self.autoAt = os.clock()
    local spare = bucks() - C.PayKeep
    if spare < 100 or not findPlayer(C.PayTo) then return end
    self:run(spare)
end

function Pay:sellMine()
    if not G.ready then notify("Pay", "Still loading.") return end
    Lock:run(function()
        if not goTo("housing") then notify("Pay", "Couldn't get home.") return end
        task.wait(2)
        local list = self:mannequins(LP)
        if #list == 0 then
            notify("Pay", "No mannequin in your house. Buy one ($750, furniture \"Mannequin\") and place it.")
            return
        end
        local n = 0
        for _, m in ipairs(list) do
            local ub = m.model:FindFirstChild("UseBlocks")
            local block
            for _, b in ipairs(ub and ub:GetChildren() or {}) do
                if b:IsA("BasePart") then block = b break end
            end
            if block and m.id then
                tpTo(block.Position + Vector3.new(3, -2, 3))
                task.wait(0.4)
                invoke("HousingAPI/ActivateFurniture", LP, m.id, block.Name, { set_price = true, price = 100 }, LP.Character)
                task.wait(1.5)
                local fresh = self:mannequins(LP)
                for _, x in ipairs(fresh) do
                    if x.id == m.id and x.forSale and x.price == 100 then n += 1 end
                end
            end
        end
        notify("Pay", n > 0 and ("%d mannequin(s) on sale at $100 — others can pay you now."):format(n)
            or "The game didn't accept the price (outfits with exclusive items can't be sold).")
    end)
end

Trade = { running = false, stop = false, confirmAt = 0, last = "—", pets = 0, trades = 0 }
local TRADE_SLOTS = 18

function Trade:app() return G.UIM and G.UIM.apps.TradeApp end

function Trade:state()
    local TA = self:app()
    if not TA then return nil end
    local ok, st = pcall(function() return TA:_get_local_trade_state() end)
    return ok and type(st) == "table" and st or nil
end

function Trade:candidates()
    local kid = Kinds:idOf(C.TradeKind)
    if not kid then return {} end
    local protected = Release:protected()
    local out = {}
    for _, p in ipairs(allPets()) do
        if p.id == kid and not p.egg and not protected[p.unique] and not isLocked(p.item)
           and (C.TradeVersion == "Any" or versionOf(p) == C.TradeVersion) then
            out[#out + 1] = p
        end
    end
    table.sort(out, function(a, b)
        if a.age ~= b.age then return a.age < b.age end
        return a.unique < b.unique
    end)
    return out
end

function Trade:matchesPartner(st, partner)
    if not st then return false end
    local function matches(v, player)
        return v == player or v == player.UserId or v == tostring(player.UserId) or v == player.Name
    end
    return (matches(st.sender, LP) and matches(st.recipient, partner)) or (matches(st.recipient, LP) and matches(st.sender, partner))
end

function Trade:once(partner, batch)
    if self:state() then return 0, "finish your open trade first" end
    fire("TradeAPI/SendTradeRequest", partner)
    setStatus(("Trade: waiting for %s to accept"):format(partner.Name))
    local t0 = os.clock()
    while not self:state() and os.clock() - t0 < 30 and not self.stop do task.wait(0.5) end
    if not self:matchesPartner(self:state(), partner) then return 0, "expected trade partner not verified" end
    setStatus(("Trade: adding %d pet(s)"):format(#batch))
    for _, p in ipairs(batch) do
        if self.stop or not alive() or not self:matchesPartner(self:state(), partner) then break end
        if not UI.petMarksReady or UI.protectedPets[p.unique] then fire("TradeAPI/DeclineTrade"); return 0,"protected pet" end
        fire("TradeAPI/AddItemToOffer", p.unique)
        task.wait(0.35)
    end
    task.wait(5.5)
    local t1 = os.clock()
    while alive() and self:state() and not self.stop and os.clock() - t1 < 120 do
        local st = self:state()
        if not self:matchesPartner(st, partner) then return 0, "trade partner changed" end
        for _,p in ipairs(batch) do if not UI.petMarksReady or UI.protectedPets[p.unique] then fire("TradeAPI/DeclineTrade"); return 0,"protected pet" end end
        local TA = self:app()
        G.asGame(function() TA:_refresh_lock_related_ui() end)
        if st.current_stage == "confirmation" then
            setStatus("Trade: confirming")
            fire("TradeAPI/ConfirmTrade")
        else
            setStatus("Trade: accepting (waiting for " .. partner.Name .. ")")
            fire("TradeAPI/AcceptNegotiation")
        end
        task.wait(4)
    end
    if self:matchesPartner(self:state(), partner) then
        fire("TradeAPI/DeclineTrade")
        return 0, self.stop and "stopped" or "the trade didn't finish in 2 min"
    end
    task.wait(1.5)
    local gone = 0
    for _, p in ipairs(batch) do if not petByUnique(p.unique) then gone += 1 end end
    return gone, gone > 0 and "done" or "the trade was cancelled"
end

function Trade:run(selectedPartner)
    local partner = selectedPartner or findPlayer(C.TradeTo)
    if not partner or partner == LP then return "\"" .. tostring(C.TradeTo) .. "\" isn't in this server" end
    if not License:has() then return "you need a trading license first (button above)" end
    local per = math.clamp(math.floor(C.TradePer or 1), 1, TRADE_SLOTS)
    local why = "done"
    for n = 1, math.max(1, C.TradeTimes or 1) do
        if self.stop or not alive() or findPlayer(C.TradeTo) ~= partner or self.signature ~= table.concat({tostring(partner.UserId), tostring(C.TradeKind), C.TradeVersion, tostring(C.TradePer), tostring(C.TradeTimes)}, ":") then why = "stopped" break end
        local list = self:candidates()
        if #list == 0 then why = "no more matching pets" break end
        local batch = {}
        for i = 1, math.min(per, #list) do batch[i] = list[i] end
        local gone, res = self:once(partner, batch)
        self.pets += gone
        if gone > 0 then self.trades += 1 end
        self.last = ("Trade %d/%d with %s: %d pet(s) — %s"):format(n, C.TradeTimes, partner.Name, gone, res)
        log(self.last)
        if gone == 0 then why = res break end
        task.wait(3)
    end
    return why
end

function Trade:manual()
    if not G.ready then notify("Trade", "Still loading.") return end
    if self.running then notify("Trade", "Already trading — press Stop first.") return end
    local partner = findPlayer(C.TradeTo)
    if not partner then notify("Trade", "\"" .. tostring(C.TradeTo) .. "\" isn't in this server.") return end
    local have = #self:candidates()
    if have == 0 then notify("Trade", "No matching pet to give (pick a pet and version).") return end
    local total = math.min(have, (C.TradePer or 1) * (C.TradeTimes or 1))
    local signature = table.concat({tostring(partner.UserId), tostring(C.TradeKind), C.TradeVersion, tostring(C.TradePer), tostring(C.TradeTimes)}, ":")
    if self.confirmAt == 0 or os.clock() - self.confirmAt > 6 or self.signature ~= signature then
        self.confirmAt, self.signature = os.clock(), signature
        notify("Confirm trade", ("Press again within 6 s to give %s up to %d x %s in %d trade(s). This can't be undone.")
            :format(partner.Name, total, tostring(C.TradeKind), C.TradeTimes))
        return
    end
    self.confirmAt, self.running, self.stop = 0, true, false
    if Lock.held then notify("Trade", "Waiting for the farm to finish its current step…") end
    Lock:run(function()
        local why = "?"
        if signature ~= table.concat({tostring(partner.UserId), tostring(C.TradeKind), C.TradeVersion, tostring(C.TradePer), tostring(C.TradeTimes)}, ":") or findPlayer(C.TradeTo) ~= partner then return end
        guarded("trade", 60 + 150 * math.max(1, C.TradeTimes or 1), function() why = self:run(partner) end)
        notify("Trade", ("Gave %d pet(s) in %d trade(s) — %s"):format(self.pets, self.trades, tostring(why)))
    end)
    self.running = false
end

function Trade:applyOff()
    fire("SettingsAPI/SetSetting", "trade_requests", C.TradeOff and 3 or 1)
    log("trade requests: " .. (C.TradeOff and "nobody" or "everyone"))
end

    Pay.findPlayer = findPlayer
end

Popups = { patched = false }
local PROMO_APPS = { "EventPopupApp", "MerchPopUpApp", "NewSpotlightApp", "SubscriptionsPopUpApp",
                     "ExperimentalNewsApp", "PartyInvitationApp" }

local function appOpen(name)
    local ok, closed = pcall(G.UIM.is_closed, { name })
    return ok and closed == false
end

function Popups:patch(on)
    local DA=G.UIM and G.UIM.apps.DialogApp
    if not DA then return end
    if on and not self.patched then
        local orig=DA.dialog
        self.own=rawget(DA,"dialog")
        DA.dialog=function(this,opts,...)
            if alive() and C.NoPopups and type(opts)=="table" then
                local text=tostring(opts.text or ""):lower()
                if text:find("adoption party",1,true) or opts.dialog_type=="FriendAfterTradeDialog" then return opts.left or "No" end
            end
            return orig(this,opts,...)
        end
        self.patched=true
    elseif not on and self.patched then
        rawset(DA,"dialog",self.own)
        self.patched=false
    end
end

function Popups:apply()
    if C.NoPopups then
        fire("PayAPI/Collect")
        fire("PayAPI/DisablePopups")
    end
    self:patch(true)
    self:tick()
end

Popups.BLOCKERS = { "MinigameNewsPaperApp", "JackboxRewardApp" }
function Popups:clearBlockers()
    if not G.UIM then return end
    local RA = G.UIM.apps.MinigameRewardsApp
    if RA and appOpen("MinigameRewardsApp") then
        G.asGame(function() RA:close_display() end)
        task.delay(1.5, function()
            if appOpen("MinigameRewardsApp") then G.asGame(G.UIM.set_app_visibility, "MinigameRewardsApp", false) end
        end)
    end
    for _, name in ipairs(Popups.BLOCKERS) do
        if appOpen(name) then G.asGame(G.UIM.set_app_visibility, name, false) end
    end
end

function Popups:tick()
    if not G.UIM then return end
    if C.NoPopups then self:clearBlockers() end
    if not C.NoPopups then return end
    if appOpen("PlaytimePayoutsApp") then
        G.asGame(G.UIM.set_app_visibility, "PlaytimePayoutsApp", false)
        fire("PayAPI/Collect")
        fire("PayAPI/DisablePopups")
    end
    for _, name in ipairs(PROMO_APPS) do
        if appOpen(name) then G.asGame(G.UIM.set_app_visibility, name, false) end
    end
    local part = LP.PlayerGui:FindFirstChild("Part")
    local sg = part and part:FindFirstChildWhichIsA("SurfaceGui")
    if sg and sg.Enabled and sg:FindFirstChild("AgeBar", true) then sg.Enabled = false end
end

function Floor.teleport(dest, spot, label)

    Lock:run(function()
        setStatus("Teleport: " .. tostring(label))
        S.tpPauseUntil = C.TpPause and (os.clock() + 180) or nil
        local ok = true
        if dest then ok = goTo(dest) end
        if ok and spot then
            if location() ~= "MainMap" then ok = goTo("MainMap") end
            local tl = Workspace:FindFirstChild("StaticMap") and Workspace.StaticMap:FindFirstChild("TeleportLocations")
            local p = tl and tl:FindFirstChild(spot)
            if ok and p then tpTo(p.Position) elseif ok then ok = false end
        end
        log(("teleport to %s: %s"):format((tostring(label):gsub("^%S+%s+", "")), ok and "done" or "failed"))
        if not ok then notify("Teleport", "Couldn't get there — try again in a moment.") end
    end)
end

do
    local Pen = { at = 0, claimAt = 0, feed = {}, cap = 4, claims = 0, refused = {} }
    Farm.Pen = Pen

    function Pen.note(name, from, to, src)
        table.insert(Pen.feed, 1, { t = os.time(), n = tostring(name), a = from, b = to, s = src })
        while #Pen.feed > 25 do table.remove(Pen.feed) end
    end

    function Pen:manager()
        local d = me()
        return d and d.idle_progression_manager
    end

    function Pen:active()
        local ipm = self:manager()
        return ipm and type(ipm.active_pets) == "table" and ipm.active_pets or {}
    end

    function Pen:capacity()
        if os.clock() - (self.capAt or -1e9) < 300 then return self.cap end
        self.capAt = os.clock()
        local ok, n = G.asGame(function()
            local CV = G.load("CloudValues")
            local base = tonumber(CV:getValue("idle_progression", "maxTotalPets")) or 4
            local ids = CV:getValue("idle_progression", "extraSlotGamepassIds")
            local okG, GH = pcall(G.load, "ClientGamepassHelper")
            local extra = 0
            for _, id in ipairs(type(ids) == "table" and ids or {}) do
                if okG and GH.owns_gamepass(id) then extra += 1 end
            end
            return base + extra
        end)
        if ok and tonumber(n) then self.cap = tonumber(n) end
        return self.cap
    end

    local function listed(list, p)
        for i, label in ipairs(type(list) == "table" and list or {}) do
            if Kinds:idOf(label) == p.id or label == p.id or label == p.name then return i end
        end
        return nil
    end

    function Pen:candidates(active)
        local out, busy = {}, {}
        for _, u in ipairs(Farm:uniques()) do busy[u] = true end
        for _, u in ipairs(equippedPets()) do busy[u] = true end
        for _, p in ipairs(allPets()) do
            if not active[p.unique] and not busy[p.unique] and not p.temp and (p.egg or p.age < 6)
               and (not p.egg or C.PenEggs) and not isLocked(p.item) and not listed(C.PenExclude, p)
               and os.clock() - (self.refused[p.unique] or -1e9) > 600 then
                out[#out + 1] = p
            end
        end
        table.sort(out, function(a, b)
            local pa, pb = listed(C.PenPriority, a) or 1000, listed(C.PenPriority, b) or 1000
            if pa ~= pb then return pa < pb end
            if a.egg ~= b.egg then return not a.egg end
            if a.rarity ~= b.rarity then return a.rarity > b.rarity end
            if a.age ~= b.age then return a.age > b.age end
            return tostring(a.unique) < tostring(b.unique)
        end)
        return out
    end

    function Pen:claim()
        local before = {}
        for u in pairs(self:active()) do before[u] = petByUnique(u) end
        fire("IdleProgressionAPI/CommitAllProgression", true)
        self.claimAt, self.claims = os.clock(), self.claims + 1
        task.wait(2)
        local ups = 0
        for u, was in pairs(before) do
            local p = petByUnique(u)
            if p and not p.egg and not was.egg and p.age > was.age then
                ups += 1
                Pen.note(p.name, was.age, p.age, "pen")
                log(("pet pen: %s %s → %s"):format(p.name, AGE_NAME[was.age] or "?", AGE_NAME[p.age] or "?"))
                S.ageUps += p.age - was.age
                if p.age >= 6 then S.grown += 1 end
            elseif was.egg and (not p or not p.egg) then
                ups += 1
                Pen.note(was.name, 0, 1, "pen")
                log("pet pen: " .. was.name .. " hatched")
            end
        end
        return ups
    end

    function Pen:fill()
        local n = 0
        for u in pairs(self:active()) do
            local p = petByUnique(u)
            if p and not p.egg and p.age >= 6 then
                fire("IdleProgressionAPI/RemovePet", u)
                log("pet pen: " .. p.name .. " is Full Grown — taken out")
                task.wait(0.6)
            else
                n += 1
            end
        end
        local cap = self:capacity()
        if n >= cap then return end
        for _, p in ipairs(self:candidates(self:active())) do
            if n >= cap or not alive() then break end
            fire("IdleProgressionAPI/AddPet", p.unique)
            local t = 0
            while not self:active()[p.unique] and t < 3 do t += task.wait(0.25) end
            if self:active()[p.unique] then
                n += 1
                log(("pet pen: %s put in (%s)"):format(p.name, p.egg and "egg" or (AGE_NAME[p.age] or "?")))
            else
                self.refused[p.unique] = os.clock()
            end
        end
    end

    function Pen:tick()
        if not (C.PenClaim or C.AutoPen) or os.clock() - self.at < 30 then return end
        self.at = os.clock()
        local ipm = self:manager()
        if not ipm then return end
        if C.PenClaim and next(self:active()) and (ipm.age_up_pending or os.clock() - self.claimAt > 1200) then
            self:claim()
        end
        if C.AutoPen then self:fill() end
    end

    function Pen:details()
        local ipm = self:manager()
        local active = ipm and type(ipm.active_pets) == "table" and ipm.active_pets or {}
        if not next(active) then return {} end
        if not self.calc then
            local okC, Calc = pcall(require, RS.new.modules.IdleProgression.IdleProgressionCalculator)
            local okD, PDB = pcall(G.load, "PetProgressionDB")
            self.calc = { okC and Calc or nil, okD and PDB or nil }
        end
        local Calc, PDB = self.calc[1], self.calc[2]
        local now, out = Workspace:GetServerTimeNow(), {}
        for u, meta in pairs(active) do
            local p = petByUnique(u)
            if p then
                local row = { n = p.name, id = p.id, a = p.egg and 0 or p.age, x = p.xp }
                if p.neon then row.neon = true end
                if p.mega then row.mega = true end
                if Calc and type(meta) == "table" then
                    local ok, got = G.asGame(Calc.get_xp, now, meta, ipm.online_periods or {}, ipm.last_login or now)
                    if ok and tonumber(got) then row.x = math.floor(p.xp + tonumber(got)) end
                end
                if p.egg then
                    row.need = p.hatchAt
                elseif p.age < 6 and PDB then
                    local ok, per = G.asGame(PDB.get_xp_per_age, G.IDB.pets[p.id])
                    if ok and type(per) == "table" then row.need = tonumber(per[p.age]) end
                end
                out[#out + 1] = row
            end
        end
        table.sort(out, function(x, y) return x.n < y.n end)
        return out
    end
end

Saver = {last=nil}
function Saver:file() return "PawifyPetFarm/rayfield_settings_" .. LP.Name:gsub("[^%w_]", "") .. ".json" end
function Saver:save()
    if not (writefile and makefolder and isfolder) then return end
    local t={SaveSettings=C.SaveSettings}
    if C.SaveSettings then
        for flag,handle in pairs(UI.flags) do
            if handle.Get then t[flag]=handle:Get() end
        end
    end
    local hs=game:GetService("HttpService")
    local ok,body=pcall(hs.JSONEncode,hs,t)
    if not ok or body==self.last then return end
    local wrote=pcall(function()
        if not isfolder("PawifyPetFarm") then makefolder("PawifyPetFarm") end
        writefile(self:file(),body)
    end)
    if wrote then self.last=body end
end
function Saver:load()
    if not (readfile and isfile) then return end
    local ok,body=pcall(function() if isfile(self:file()) then return readfile(self:file()) end end)
    if not ok or type(body)~="string" then return end
    local hs=game:GetService("HttpService")
    local good,t=pcall(hs.JSONDecode,hs,body)
    if not good or type(t)~="table" then return end
    self.last=body
    local done=false
    ui(function()
        for flag,handle in pairs(UI.flags) do
            if t[flag]~=nil and (t.SaveSettings~=false or flag=="SaveSettings") then
                local v=t[flag]
                local current=handle:Get()
                if ({ReleaseAuto=true,PayAuto=true,ShopAuto=true,AutoBuyEggs=true,Neon=true,Mega=true,Potion=true,BucksPotion=true,AgingPotion=true,AutoBuyFood=true,PrefBuy=true,PenEggs=true})[flag] then v = false end
                if flag == "Theme" then v = {"Midnight"} end
                if type(v)==type(current) then pcall(handle.Set,handle,v) end
            end
        end
        if UI.restoreV15Category then UI.restoreV15Category() end
        done=true
    end)
    local untilAt=os.clock()+2
    while alive() and not done and os.clock()<untilAt do task.wait() end
end
function UI.refreshProfiles(show)
    if type(listfiles)~="function" or type(isfolder)~="function" then
        if show then notify("Configs","File listing unavailable. Enter a saved profile name manually.") end
        return
    end
    local ok, files=pcall(function() return isfolder("PawifyPetFarm") and listfiles("PawifyPetFarm") or {} end)
    if not ok or type(files)~="table" then if show then notify("Configs","Could not list profiles.") end; return end
    local names,seen={},{}
    local prefix="profile_"..tostring(LP.UserId).."_"
    for _,path in ipairs(files) do
        local base=tostring(path):gsub("\\","/"):match("([^/]+)$") or ""
        local name=base:sub(1,#prefix)==prefix and base:sub(#prefix+1):match("^([%w_ %-]+)%.json$")
        if name and #name<=48 and not seen[name] then seen[name]=true; names[#names+1]=name end
    end
    table.sort(names)
    UI.ProfileList:Refresh(names,true)
    if show then notify("Configs",tostring(#names).." local profiles found.") end
end
function UI.profile(mode)
    local name=tostring(UI.profileName or ""):match("^%s*(.-)%s*$")
    if name=="" or #name>48 or not name:match("^[%w_ %-]+$") then notify("Configs","Choose a name using letters, numbers, spaces or hyphens."); return end
    local path="PawifyPetFarm/profile_"..tostring(LP.UserId).."_"..name..".json"
    if mode=="delete" then
        if UI.deleteName~=name or os.clock()>(UI.deleteUntil or 0) then
            UI.deleteName=name; UI.deleteUntil=os.clock()+8
            notify("Configs","Press Delete again within 8 seconds to remove "..name.."."); return
        end
        UI.deleteName=nil; UI.deleteUntil=nil
        local ok,err=pcall(function()
            assert(type(delfile)=="function" and type(isfile)=="function","Delete unavailable")
            assert(isfile(path),"Config not found")
            delfile(path)
        end)
        notify("Configs",ok and "Profile deleted." or tostring(err))
        if ok then UI.refreshProfiles(false) end
        return
    end
    local hs=game:GetService("HttpService")
    local unsafe={ReleaseAuto=true,PayAuto=true,TradeTo=true,PayTo=true,ShopAuto=true,AutoBuyEggs=true,Neon=true,Mega=true,Potion=true,BucksPotion=true,AgingPotion=true,AutoBuyFood=true,PrefBuy=true,PenEggs=true}
    local ok,err=pcall(function()
        if mode=="save" then
            assert(writefile and isfolder and makefolder,"File API unavailable")
            if not isfolder("PawifyPetFarm") then makefolder("PawifyPetFarm") end
            local data={}
            for k,h in pairs(UI.flags) do if not unsafe[k] and h.Get then data[k]=h:Get() end end
            writefile(path,hs:JSONEncode(data))
        else
            assert(readfile and isfile and isfile(path),"Config not found")
            local data=hs:JSONDecode(readfile(path)); assert(type(data)=="table","Invalid config")
            for k,h in pairs(UI.flags) do
                local value=data[k]
                if not unsafe[k] and value~=nil and h.Get and type(value)==type(h:Get()) then h:Set(value) end
            end
            for _,k in ipairs({"ReleaseAuto","PayAuto"}) do if UI.flags[k] then UI.flags[k]:Set(false) end end
        end
    end)
    notify("Configs",ok and (mode=="save" and "Saved locally." or "Loaded local config.") or tostring(err))
    if ok and mode=="save" then UI.refreshProfiles(false) end
end
function Saver:start()
    task.spawn(function()
        while alive() do
            task.wait(5)
            if alive() then ui(function() pcall(self.save,self) end) end
        end
    end)
end

Crowd = { hidden = {} }

function Crowd:public()
    if self.isPublic ~= nil then return self.isPublic end
    local ps = game:GetService("ReplicatedStorage"):FindFirstChild("PlaceSubtype")
    local sub = ps and tostring(ps.Value) or ""
    local okV, vip = pcall(function() return G.CD and G.CD.get("is_vip_server") end)
    if sub == "private" or (okV and vip == true) then
        self.isPublic = false
    elseif sub ~= "" then
        self.isPublic = true
    else
        return true
    end
    return self.isPublic
end

function Crowd:rejoin(why, still)
    if self.rejoining or not C.AutoRejoin or not alive() then return end
    if not self:public() then
        if G.IM and G.IM.entering and os.clock() - (self.unstuckAt or 0) > 60 then
            self.unstuckAt = os.clock()
            log("stuck in a private server (" .. why .. ") — freeing the trip lock in place")
            pcall(unstickTravel)
        end
        if not self.warnedPrivate then
            self.warnedPrivate = true
            notify("Stuck", why .. " — repaired in place where it can (a private server can't be rejoined by script)")
        end
        return
    end
    self.rejoining = true
    log("rejoining a new server in 10 s: " .. why)
    notify("Rejoining", why .. " — hopping to a new server in 10 s (turn Auto rejoin off to cancel)")
    task.delay(10, function()
        local okB, broken = true, true
        if still then okB, broken = pcall(still) end
        if not (alive() and C.AutoRejoin) or (okB and not broken) then
            if alive() and okB and not broken then log("rejoin cancelled — it recovered: " .. why) end
            self.rejoining = false
            return
        end
        self:hop(why)
        task.delay(60, function() self.rejoining = false end)
    end)
end

function Crowd:hop(why, same)
    if not self:public() then
        if not self.toldPrivateHop then
            self.toldPrivateHop = true
            log("not leaving the private server (" .. tostring(why) .. ") — rejoin it by hand if the client is stuck")
            notify("Private server", "Not leaving your VIP server (" .. tostring(why) .. "). Rejoin by hand if this account is stuck.")
        end
        return
    end

    log((same and "rejoining this server: " or "hopping to a new server: ") .. tostring(why))
    pcall(function()
        local TS = game:GetService("TeleportService")
        if same then TS:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP) else TS:Teleport(game.PlaceId, LP) end
    end)
end

function Crowd:pressReconnect()
    local okC, CG = pcall(game.GetService, game, "CoreGui")
    local rpg = okC and CG:FindFirstChild("RobloxPromptGui")
    local po = rpg and rpg:FindFirstChild("promptOverlay")
    if not po then return false end
    local RECON = { "reconnect", "reconnex", "reconect", "verbind", "riconnet", "rejoin", "переподключ" }
    local LEAVE = { "leave", "quit", "salir", "sair", "verlass", "esci", "выйти" }
    local btn, others = nil, {}
    for _, d in ipairs(po:GetDescendants()) do
        if d:IsA("GuiButton") and d.Visible then
            local t = d:FindFirstChildWhichIsA("TextLabel", true)
            local label = (d.Name .. " " .. (t and t.Text or "")):lower()
            local isLeave = false
            for _, w in ipairs(LEAVE) do if label:find(w, 1, true) then isLeave = true end end
            for _, w in ipairs(RECON) do if not btn and label:find(w, 1, true) then btn = d end end
            if not isLeave then others[#others + 1] = d end
        end
    end
    if not btn and #others == 1 then btn = others[1] end
    if not btn then return false end
    log("pressing Roblox's Reconnect")
    local inset = Vector2.zero
    if not rpg.IgnoreGuiInset then
        local okI, v = pcall(function() return game:GetService("GuiService"):GetGuiInset() end)
        if okI and typeof(v) == "Vector2" then inset = v end
    end
    local p = btn.AbsolutePosition + btn.AbsoluteSize / 2 + inset
    pcall(function()
        local VIM = game:GetService("VirtualInputManager")
        VIM:SendMouseButtonEvent(p.X, p.Y, 0, true, game, 1)
        task.wait(0.05)
        VIM:SendMouseButtonEvent(p.X, p.Y, 0, false, game, 1)
    end)
    if typeof(getconnections) == "function" then
        for _, sig in ipairs({ btn.Activated, btn.MouseButton1Click }) do
            for _, c in ipairs(getconnections(sig)) do pcall(function() c:Fire() end) end
        end
    end
    return true
end

function Crowd:watchErrors()
    local okG, GS = pcall(game.GetService, game, "GuiService")
    if not okG then return end
    track(GS.ErrorMessageChanged:Connect(function(msg)
        if not (alive() and C.AutoReconnect) or tostring(msg) == "" or self.reconnecting then return end
        local okE, code = pcall(GS.GetErrorCode, GS)
        if okE and typeof(code) == "EnumItem" and code.Value >= 768 and code.Value <= 775 then return end
        if okE and typeof(code) == "EnumItem" and (code.Name:find("Evicted") or code.Name:find("Duplicate")) then
            log("disconnected: " .. tostring(msg) .. " — the account is open somewhere else, not reconnecting")
            return
        end
        self.reconnecting = true
        log("disconnected: " .. tostring(msg) .. " — reconnecting")
        task.spawn(function()
            local told = false
            for i = 1, 30 do
                task.wait(i == 1 and 5 or 20)
                if not (alive() and C.AutoReconnect) then break end
                local okM, m = pcall(GS.GetErrorMessage, GS)
                if okM and m == "" then break end
                local okN, nc = pcall(game.FindFirstChildOfClass, game, "NetworkClient")
                if okN and nc and nc:FindFirstChildOfClass("ClientReplicator") then break end

                if not self:pressReconnect() then
                    if self:public() then
                        self:hop("reconnect, try " .. i, i == 1)
                    elseif not told then
                        told = true
                        log("kicked from a private server: no Reconnect offered — it can't be rejoined by script")
                    end
                end
            end
            self.reconnecting = false
        end)
    end))
end

function Crowd:hide(m, owner, isChar)
    if Crowd.hidden[m] and m.Parent == nil then return end
    local parent = m.Parent
    if parent and pcall(function() m.Parent = nil end) then
        Crowd.hidden[m] = { parent = parent, owner = owner, char = isChar }
    end
end

function Crowd:still(m, h)
    if not h.owner.Parent then return false end
    if h.char then return h.owner.Character == m end
    local ok, w = pcall(G.CWC.get, m)
    return ok and type(w) == "table" and w.player == h.owner
end

function Crowd:restore()
    for m, h in pairs(self.hidden) do
        pcall(function() if Crowd:still(m, h) and h.parent.Parent then m.Parent = h.parent end end)
    end
    self.hidden = {}
end

function Crowd:tick()
    if not (alive() and C.HidePlayers and self:public()) then
        if next(self.hidden) then self:restore() end
        return
    end
    local chars = Workspace:FindFirstChild("PlayerCharacters")
    for _, m in ipairs(chars and chars:GetChildren() or {}) do
        local p = Players:GetPlayerFromCharacter(m)
        if p and p ~= LP then Crowd:hide(m, p, true) end
    end
    local pets = Workspace:FindFirstChild("Pets")
    local CWC = G.CWC
    if pets and CWC then
        for _, m in ipairs(pets:GetChildren()) do
            local ok, w = pcall(CWC.get, m)
            local owner = ok and type(w) == "table" and w.player
            if typeof(owner) == "Instance" and owner:IsA("Player") and owner ~= LP then Crowd:hide(m, owner, false) end
        end
    end
    if os.clock() - (self.pruneAt or 0) > 30 then
        self.pruneAt = os.clock()
        for m, h in pairs(self.hidden) do
            local ok, live = pcall(Crowd.still, Crowd, m, h)
            if not (ok and live) then self.hidden[m] = nil end
        end
    end
end

local NEED_LABEL = {
    hungry = "Hungry", thirsty = "Thirsty", sick = "Sick", sleepy = "Sleepy", dirty = "Dirty",
    toilet = "Toilet", play = "Play", walk = "Walk", ride = "Ride", mystery = "Mystery",
    school = "School", pizza_party = "Pizza party", salon = "Salon", cat_cafe = "Cat café",
    beach_party = "Beach party", bored = "Bored", camping = "Camping", pet_me = "Pet me",
    at_work = "At work", party_zone = "Party zone",
}

local function commas(n)
    local s = tostring(math.floor(tonumber(n) or 0))
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (out:gsub("^,", ""):gsub("^%-,", "-"))
end

local function needPct(subject, k)
    local e = needEntry(subject, k)
    if not e then return nil end
    local p = tonumber(e.progress) or 0
    local rate, ts = tonumber(e.rate) or 0, tonumber(e.rate_timestamp) or -1
    if rate > 0 and ts > 0 then p += rate * math.max(0, Workspace:GetServerTimeNow() - ts) end
    return math.clamp(p, 0, 1)
end

local function listNeeds(subject)
    local t = needsOf(subject)
    table.sort(t, function(a, b) return (RANK[a] or 99) < (RANK[b] or 99) end)
    for i, k in ipairs(t) do
        local label = NEED_LABEL[k] or k
        local pct = needPct(subject, k)
        if UNSUPPORTED[k] then label ..= " (by hand)"
        elseif blocked(subject, k) then label ..= " (parked)"
        elseif pct and pct > 0.005 then label ..= (" %d%%"):format(math.floor(pct * 100)) end
        t[i] = label
    end
    return #t > 0 and table.concat(t, " · ") or "all done ✔"
end

local function petLine(u)
    local p = petByUnique(u)
    if not p then return "—" end
    local stage = p.egg and ("egg %d/%s xp"):format(math.floor(p.xp), tostring(p.hatchAt or "?"))
        or (AGE_NAME[p.age] or tostring(p.age))
    return ("%s%s (%s)\n   %s"):format(versionPrefix(p), p.name, stage, listNeeds(petSubject(u)))
end

function UI.historyPath() return "PawifyPetFarm/history_"..tostring(LP.UserId)..".json" end
function UI.loadHistory()
    UI.history={}; UI.historyId=tostring(os.time())..":"..tostring(math.floor(os.clock()*1000))
    local ok=pcall(function()
        assert(type(isfile)=="function" and type(readfile)=="function")
        if isfile(UI.historyPath()) then
            local data=game:GetService("HttpService"):JSONDecode(readfile(UI.historyPath()))
            assert(type(data)=="table")
            for _,r in ipairs(data) do if type(r)=="table" and type(r.id)=="string" then UI.history[#UI.history+1]=r end; if #UI.history>=12 then break end end
        end
    end)
    UI.historyReady=ok
end
function UI.saveHistory(manual)
    if not UI.historyReady or not S.moneyTally or not S.moneyTally.start then if manual then notify("History","Local history storage or session data unavailable.") end; return end
    local row={id=UI.historyId,date=S.startedAt or "?",seconds=math.floor(os.clock()-S.start),tasks=S.petDone+S.babyDone,bucks=S.moneyTally.gain or 0,pots=S.potTally.gain or 0}
    local rows={row}; for _,r in ipairs(UI.history) do if r.id~=row.id and #rows<12 then rows[#rows+1]=r end end
    local ok=pcall(function()
        assert(type(writefile)=="function" and type(makefolder)=="function" and type(isfolder)=="function")
        if not isfolder("PawifyPetFarm") then makefolder("PawifyPetFarm") end
        writefile(UI.historyPath(),game:GetService("HttpService"):JSONEncode(rows))
    end)
    if ok then UI.history=rows end
    if manual then notify("History",ok and "Session saved locally." or "Could not save history.") end
end
function UI.renderHistory()
    local lines={}
    for _,r in ipairs(UI.history or {}) do lines[#lines+1]=tostring(r.date):sub(1,32).." · "..tostring(math.floor((tonumber(r.seconds) or 0)/60)).." min · "..tostring(r.tasks or 0).." tasks · +$"..tostring(r.bucks or 0).." · +"..tostring(r.pots or 0).." potions" end
    ui(function() UI.HistoryOverview:Set({Title="Local session history",Content=#lines>0 and table.concat(lines,"\n") or "No saved sessions. Checkpoints every minute when local files are supported."}) end)
end
function UI.renderGoals(d)
    local groups, candidates, labels = {}, {}, {}
    local pen = d.idle_progression_manager and d.idle_progression_manager.active_pets or {}
    if type(pen)~="table" then pen={} end
    for _,p in ipairs(allPets()) do
        if not p.egg and not p.temp then
            local label=p.name.." ["..p.id.."]"
            local g=groups[label]
            if not g then
                g={regular=0,grown=0,neon=0,neonGrown=0,mega=0}
                groups[label]=g
                labels[#labels+1]=label
            end
            if p.mega then g.mega+=1
            elseif p.neon then
                g.neon+=1
                if p.age>=6 then g.neonGrown+=1 end
            else
                g.regular+=1
                if p.age>=6 then g.grown+=1 end
            end
            local pr=p.item.properties or {}
            if p.age>=6 and not p.noPotion and not pen[p.unique] and tonumber(pr.friendship_level) then
                candidates[#candidates+1]={name=versionPrefix(p)..p.name,level=tonumber(pr.friendship_level),xp=p.xp}
            end
        end
    end
    table.sort(labels)
    table.sort(candidates,function(a,b)
        if a.level~=b.level then return a.level>b.level end
        if a.xp~=b.xp then return a.xp>b.xp end
        return a.name<b.name
    end)
    local signature=table.concat(labels,"\0")
    local changed=signature~=UI.goalSignature
    UI.goalSignature=signature
    local friends={}
    for i=1,math.min(8,#candidates) do
        local p=candidates[i]
        friends[#friends+1]=string.format("%d. %s · Friendship %d · XP %d",i,p.name,math.floor(p.level),math.floor(p.xp))
    end
    local friendText=#friends>0 and table.concat(friends,"\n") or "No Full Grown pet with readable friendship data outside the Pet Pen."
    ui(function()
        if changed then UI.GoalSpecies:Refresh(labels,true) end
        local g=groups[UI.goalSpecies]
        local goalText="Choose an owned species above."
        if g then
            local remaining=math.max(0,16-g.regular-4*g.neon)
            goalText=string.format("Regular pets: %d (%d Full Grown)\nNeons: %d (%d Full Grown)\nExisting Megas: %d\nRegular-equivalent stock: %d / 16\nAdditional regular-equivalent pets needed for another Mega: %d\nFull Grown Neons toward fusion: %d / 4",g.regular,g.grown,g.neon,g.neonGrown,g.mega,math.min(16,g.regular+4*g.neon),remaining,math.min(4,g.neonGrown))
        end
        UI.GoalMega:Set({Title="Mega Neon progress",Content=goalText})
        UI.GoalFriend:Set({Title="Friendship candidates",Content=friendText})
    end)
end

local function renderStatus()
    local where = location()
    if C.TaskFloor and Floor:onFloor() then where = "on the task floor"
    elseif where == "housing" and inOwnHouse() then where = "at home"
    else where = "at " .. where end
    local since = math.floor(os.clock() - (S.statusAt or os.clock()))
    local status = ("▶ %s%s\n%s · %s · $%s"):format(S.status, since >= 3 and ("  (" .. since .. " s)") or "",
        team() == "Babies" and "Baby" or team(), where, commas(bucks()))

    local lines = {}
    if C.BabyFarm then
        lines[#lines + 1] = "Baby — " .. (team() == "Babies" and listNeeds(BABY) or "switching to baby…")
    end
    for i, u in ipairs(Farm:uniques()) do lines[#lines + 1] = ("Pet %d — %s"):format(i, petLine(u)) end
    if not (C.BabyFarm or farming()) then lines[#lines + 1] = "Turn on Auto Farm Baby or Pet above." end
    if C.PetCount == "2 pets" and maxPets() < 2 then
        lines[#lines + 1] = "(the game lets this account have 1 pet out — farming 1)"
    end
    local needsText = table.concat(lines, "\n")
    local actual={}
    local stageBars={}
    for _,u in ipairs(equippedPets()) do
        local p=petByUnique(u)
        if p then
            local pr=p.item.properties or {}
            local stage=p.egg and ("Egg XP "..tostring(p.xp).." / "..tostring(p.hatchAt or "?")) or (AGE_NAME[p.age] or "Unknown age")
            if not p.egg and p.age>=6 and tonumber(pr.friendship_level) then stage..=" · Friendship "..tostring(pr.friendship_level) end
            actual[#actual+1]=versionPrefix(p)..p.name.." · "..stage
            stageBars[#stageBars+1]=p.egg and (p.hatchAt and p.hatchAt>0 and math.clamp((tonumber(p.xp) or 0)/p.hatchAt*100,0,100) or 0) or math.clamp(((tonumber(p.age) or 1)-1)/5*100,0,100)
        end
    end
    if UI.Webhook then UI.Webhook.petNames=#actual>0 and table.concat(actual,"; ") or "None" end
    local actualText=("Game reports %d equipped / %d allowed\nFarm slots: %d\n%s"):format(#actual,maxPets(),#Farm:uniques(),#actual>0 and table.concat(actual,"\n") or "No equipped pet resolved.")

    local up = math.floor(os.clock() - S.start)
    local hours = math.max(up / 3600, 1 / 60)
    local done = S.babyDone + S.petDone
    local function tally(t, now)
        if not t.start then t.start, t.last, t.gain, t.lost = now, now, 0, 0 return t end
        local d = now - t.last
        if d > 0 then t.gain += d elseif d < 0 then t.lost -= d end
        t.last = now
        return t
    end
    local money = tally(S.moneyTally, bucks())
    local potT = tally(S.potTally, Potion:total())
    if UI.Webhook then UI.Webhook.snapshot={bucks=money.last,gain=money.gain,spent=money.lost,pots=potT.last,potGain=potT.gain} end
    local function line(label, t, prefix)
        local s = ("%s: %s%s + %s%s"):format(label, prefix, commas(t.start), prefix, commas(t.gain))
        if t.lost > 0 then s ..= (" − %s%s"):format(prefix, commas(t.lost)) end
        return s .. (" = %s%s"):format(prefix, commas(t.last))
    end
    local runFor = up >= 3600 and ("%dh %02dm %02ds"):format(up // 3600, (up % 3600) // 60, up % 60)
        or ("%dm %02ds"):format(up // 60, up % 60)
    for _, u in ipairs(Farm:uniques()) do Farm:seeAge(u) end
    local session = ("Executed %s · running %s\nTotal bucks gained: $%s (+$%s/h) · age-ups gained: %d (Full Grown %d)\n%s\n%s   (+%d/h)\nTasks done %d (%d/h) · hatched %d · potions used %d · neon %d · mega %d")
        :format(S.startedAt or "?", runFor, commas(money.gain), commas(money.gain / hours), S.ageUps, S.grown,
            line("Money", money, "$"),
            line("Potions", potT, ""), math.floor(potT.gain / hours),
            done, math.floor(done / hours), S.hatched, S.potions, S.neons, S.megas)
    if Floor.caught > 0 then session ..= (" · falls caught %d"):format(Floor.caught) end

    local _, counts = Potion:owned()
    local pots = {}
    for _, def in ipairs(POTIONS) do
        if (counts[def.id] or 0) > 0 then pots[#pots + 1] = def.label .. ": " .. counts[def.id] end
    end
    if not Neon.readyAt or os.clock() - Neon.readyAt > 5 then
        Neon.readyCache, Neon.readyAt = Neon:ready(), os.clock()
    end
    local ready = Neon.readyCache
    local wallet = ("Bucks: $%s · Recycler tickets: %s"):format(commas(bucks()), commas(balance("pet_recycler_tickets_2026")))
    local releasePreview = Release:refreshPreview()
    local licenseText = License:has() and "You have a trading license" or "No trading license yet."
    local target = Pay.findPlayer(C.PayTo)
    local tradeTarget = Pay.findPlayer(C.TradeTo)
    local tradeText = ("%s\nTo: %s · pets given: %d in %d trades%s"):format(Trade.last, tradeTarget and tradeTarget.Name or "—", Trade.pets, Trade.trades, Trade.running and " · trading now" or "")
    local payText = ("%s\nTo: %s"):format(Pay.last, target and target.Name or "—")
    local logText = #S.log > 0 and table.concat(S.log, "\n", 1, math.min(10,#S.log)) or "—"
    if not UI.rewardAt or os.clock()-UI.rewardAt>=5 then
        UI.rewardAt=os.clock()
        local d=me() or {}
        UI.renderGoals(d)
        UI.renderMarks()
        UI.renderHistory()
        local daily=d.dailies_manager
        local tabs=type(daily)=="table" and daily.serialized_tabs
        local vanilla=type(tabs)=="table" and tabs.vanilla
        local quests={}
        local completed=0
        if type(vanilla)=="table" and type(vanilla.active_dailies)=="table" then
            for kind,item in pairs(vanilla.active_dailies) do
                local st=type(item)=="table" and item.state
                if type(st)=="table" then
                    local done,total=tonumber(st.steps_completed),tonumber(st.steps_to_complete)
                    local label=tostring(kind):gsub("_"," "):gsub("^%l",string.upper)
                    if done and total and done>=total then completed+=1 end
                    quests[#quests+1]=label..": "..tostring(done or "?").." / "..tostring(total or "?")..(done and total and done>=total and " · Completed" or "")
                end
            end
        end
        table.sort(quests)
        local lure=d.lures_2023_lure_manager
        local lures,readyLures={},0
        if type(lure)=="table" and type(lure.lures_map)=="table" then
            for _,entry in pairs(lure.lures_map) do
                if type(entry)=="table" then
                    local bait=tostring(entry.bait_kind or "")
                    local started=tonumber(entry.lure_start_timestamp)
                    local elapsed=started and math.max(0,Workspace:GetServerTimeNow()-started) or nil
                    local detail=entry.finished==true and "Reward ready" or (bait~="" and ("Bait: "..bait) or "No bait")
                    if elapsed and bait~="" then detail..=string.format(" · %dh %02dm elapsed",math.floor(elapsed/3600),math.floor(elapsed/60)%60) end
                    if entry.finished==true then readyLures+=1 end
                    lures[#lures+1]=tostring(entry.lure_kind or "Lure")..": "..detail
                end
            end
        end
        table.sort(lures)
        local baitCounts,baits={},{}
        for category,items in pairs(d.inventory or {}) do
            if category~="pets" and type(items)=="table" then
                for _,item in pairs(items) do
                    local id=type(item)=="table" and tostring(item.id or item.kind or "") or ""
                    if id:lower():find("bait",1,true) then
                        local db=G.IDB[category] and G.IDB[category][id]
                        local name=(db and db.name) or id
                        baitCounts[name]=(baitCounts[name] or 0)+1
                    end
                end
            end
        end
        for name,n in pairs(baitCounts) do baits[#baits+1]=name.." × "..tostring(n) end
        table.sort(baits)
        local count, groups, gifts=0, {}, {}
        for _,item in pairs(d.inventory and d.inventory.gifts or {}) do
            count+=1
            if type(item)=="table" and type(item.id)=="string" then
                local db=G.IDB.gifts and G.IDB.gifts[item.id]
                local name=(db and db.name) or item.id
                groups[name]=(groups[name] or 0)+1
            end
        end
        for name,n in pairs(groups) do gifts[#gifts+1]=name.." × "..tostring(n) end
        table.sort(gifts)
        local giftText=tostring(count).." gift-category items (not all openable)."
        if #gifts>0 then giftText..="\n"..table.concat(gifts,"\n",1,math.min(30,#gifts)) end
        if #gifts>30 then giftText..="\n… more kinds in backpack" end
        ui(function()
            UI.RewardQuests:Set({Title="Daily quest progress",Content=#quests>0 and table.concat(quests,"\n") or "No normal quest data available."})
            UI.RewardLure:Set({Title="Box Lure status",Content=#lures>0 and table.concat(lures,"\n") or "No active lure data available."})
            UI.RewardGifts:Set({Title="Gift inventory",Content=giftText})
            UI.RewardBaits:Set({Title="Bait inventory",Content=#baits>0 and table.concat(baits,"\n",1,math.min(30,#baits)) or "No bait-named items detected (or inventory not available)."})
            UI.RewardSummary:Set({Title="Reward overview",Content=("Completed quest steps: %d of %d listed quests\nLures marked ready: %d\nGift-category items: %d\nBait kinds detected: %d\nCheck the game to claim or use rewards."):format(completed,#quests,readyLures,count,#baits)})
        end)
    end
    local bigBucks = ("+$%s bucks this session"):format(commas(money.gain))
    local bucksText = ("Now $%s · started with $%s · $%s/h%s · running %s"):format(commas(money.last),
        commas(money.start), commas(money.gain / hours), money.lost > 0 and (" · spent $" .. commas(money.lost)) or "", runFor)
    local bigPots = ("+%d Age-Up potions this session"):format(potT.gain)
    local potsText = ("Age-Up owned now %d · potions used %d · age-ups %d (Full Grown %d)"):format(potT.last, S.potions, S.ageUps, S.grown)
    ui(function()
        UI.DOverview:Set({Title="Session overview",Content=status.."\n"..session})
        UI.DPets:Set({Title="Pets and needs",Content=needsText})
        UI.DActual:Set({Title="Actual equipped pets",Content=actualText})
        if UI.RayfieldGrowth1 and UI.lastStage1~=(stageBars[1] or 0) then UI.lastStage1=stageBars[1] or 0; UI.RayfieldGrowth1:Set(UI.lastStage1) end
        if UI.RayfieldGrowth2 and UI.lastStage2~=(stageBars[2] or 0) then UI.lastStage2=stageBars[2] or 0; UI.RayfieldGrowth2:Set(UI.lastStage2) end
        UI.DMoney:Set({Title=bigBucks,Content=bucksText.."\n"..potsText})
        UI.Budget:Set({Title="Purchase budget",Content=("Attempted Bucks shop purchases: $%s / %s\nTransfers, other currencies and direct game purchases are not included."):format(commas(UI.reservedBucks),UI.budget>0 and ("$"..commas(UI.budget)) or "unlimited")})
        UI.DSafety:Set({Title="Active features",Content=("Pet farm: %s | Baby farm: %s | Purchases: %s\nAuto payment: %s | Recycling: %s | Paused: %s"):format(tostring(C.PetFarm),tostring(C.BabyFarm),tostring(C.ShopAuto or C.AutoBuyEggs or C.AutoBuyFood or C.PrefBuy),tostring(C.PayAuto),tostring(C.ReleaseAuto),tostring(UI.paused))})
        Window:MiniStats(runFor.." | "..done.." tasks\n"..bigBucks.." | "..bigPots)
        Window:PerformanceStats("Pawify Pet Farm\n"..status.."\n"..runFor.." | "..done.." tasks\n"..bigBucks.."\n"..bigPots)
        UI.PNow:Set({ Title = "Status", Content = status })
        UI.PNeeds:Set({ Title = "Needs", Content = needsText })
        UI.PLog:Set({ Title = "Log", Content = logText })
        UI.PPotions:Set({ Title = "Potions", Content = #pots > 0 and table.concat(pots, " · ") or "none" })
        UI.PNeon:Set({ Title = "Ready to fuse", Content = #ready > 0 and table.concat(ready, "\n") or "nothing yet" })

        UI.PWallet:Set({ Title = "Wallet", Content = wallet })
        UI.PRelease:Set({ Title = "Would release", Content = releasePreview })
        UI.PLicense:Set({ Title = "License", Content = licenseText })
        UI.PPay:Set({ Title = "Transfer", Content = payText })
        UI.PTrade:Set({ Title = "Trades", Content = tradeText })

    end)
end

_G.__PawifyPetFarm = {
    C=C, S=S, G=G, Farm=Farm, Shop=Shop, Eggs=Eggs, Floor=Floor,
    Home=Home, Potion=Potion, PetList=PetList, Popups=Popups, Crowd=Crowd, Window=Window,
    Release=Release, License=License, Pay=Pay, Trade=Trade,
    destroy = function()
        SESSION.dead = true
        if UI.Webhook then UI.Webhook.enabled=false; UI.Webhook.alerts=false; UI.Webhook.live=false; UI.Webhook.liveEpoch+=1; UI.Webhook.liveBase=nil; UI.Webhook.url="" end
        Trade.stop = true
        C.ReleaseAuto, C.PayAuto = false, false
        for _, c in ipairs(SESSION.conns) do pcall(function() c:Disconnect() end) end
        pcall(function() Window:Destroy() end)

        if Floor.conn then pcall(function() Floor.conn:Disconnect() end) end
        if Floor.model then pcall(function() Floor.model:Destroy() end) end
        pcall(function() Popups:patch(false) end)
        task.spawn(function() pcall(Crowd.restore, Crowd) end)

        if _G.__PawifyPetFarm == SESSION.handle then _G.__PawifyPetFarm = nil end
    end,
}
SESSION.handle = _G.__PawifyPetFarm

task.spawn(function()
    local ok, err = pcall(loadGame)
    if not ok then
        local msg = "Failed to read the game: " .. tostring(err)
            .. "\n(your executor must support require() on game modules)"
        ui(function() UI.PNow:Set({ Title = "Now", Content = msg }) end)
        return
    end

    local news = G.UIM.apps.NewsApp
    if news and news.instance and news.instance.Enabled and news.cont then
        pcall(news.cont.continue)
        log("pressed Play on the join screen")
    end
    local waited = 0
    while not (LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")) and waited < 30 do
        waited += task.wait(0.5)
    end
    for k in pairs(ANCHOR_PATH) do anchorPos(k) end

    task.spawn(function()
        for attempt=1,5 do
            if not alive() then return end
            local icons={}
            local ok, buttons=pcall(function() return G.UIM.apps.BackpackApp.instance.Frame.Body.Categories.Buttons end)
            if ok and buttons then
                for name, category in pairs({Farm="pets",Shop="food",Rewards="gifts",Teleport="transport"}) do
                    local source=buttons:FindFirstChild(category)
                    local icon=source and source:FindFirstChild("Icon",true)
                    if icon and icon:IsA("ImageLabel") and icon.Image~="" then
                        icons[name]={image=icon.Image,rectOffset=icon.ImageRectOffset,rectSize=icon.ImageRectSize}
                    end
                end
            end
            ui(function() Window:SetCategoryIcons(icons) end)
            if icons.Farm and icons.Teleport then break end
            task.wait(2)
        end
    end)
    Booted.ready = true
    task.wait(1)
    if not alive() then return end
    Floor:apply()
    pcall(function() Popups:apply() end)
    pcall(function() Crowd:watchErrors() end)

    local rb = G.API:FindFirstChild("AilmentsAPI/BabyAilmentCompleted")
    local rp = G.API:FindFirstChild("AilmentsAPI/PetAilmentCompleted")
    if rb then track(rb.OnClientEvent:Connect(function() S.babyDone += 1 end)) end
    if rp then track(rp.OnClientEvent:Connect(function() S.petDone += 1 end)) end

    track(game:GetService("LogService").MessageOut:Connect(function(message,kind)
        if kind==Enum.MessageType.MessageError and UI.Webhook then UI.Webhook.errorCount+=1 end
        if kind==Enum.MessageType.MessageError or kind==Enum.MessageType.MessageWarning then
            UI.recent[#UI.recent+1]=tostring(message):sub(1,700)
            if #UI.recent>30 then table.remove(UI.recent,1) end
        end
    end))
    Floor:antiAfk(C.AntiAFK)
    Kinds:build()
    Kinds:refresh("")
    UI.loadMarks()
    UI.loadHistory()
    PetList:refresh("")
    Shop:build()
    Eggs:build()
    S.startBucks = bucks()
    S.startedAt = os.date("%d/%m/%Y %H:%M:%S")
    S.moneyTally, S.potTally = {}, {}
    Saver:load()
    ui(function() UI.refreshProfiles(false) end)

    task.delay(20, function() pcall(function() Farm:twoPetsHint() end) end)
    task.spawn(function()
        while alive() do pcall(Floor.jamWatch) task.wait(1) end
    end)
    Saver:start()
    task.spawn(function() while alive() do task.wait(60); if alive() then pcall(UI.saveHistory,false) end end end)
    task.spawn(function()
        while alive() do
            if UI.Webhook then pcall(function() UI.Webhook:tick() end) end
            task.wait(2)
        end
    end)
    setStatus("Idle")
    log(("ready — %d pets, %d shop items, %d pet slot(s)"):format(#allPets(), #Shop.rows, maxPets()))

    task.spawn(function()
        while alive() do
            pcall(renderStatus)
            pcall(function() Popups:tick() end)
            pcall(function() Crowd:tick() end)
            task.wait(1)
        end
    end)

    while alive() do
        if not UI.paused and not Home.autoDone and (C.BabyFarm or farming()) then
            Home.autoDone = true
            task.spawn(function() pcall(function() Home:setupAll() end) end)
        end
        Lock:run(function()
            Lock.byWorker = true
            if UI.paused then setStatus("Paused — no new farm work"); return end
            if (S.tpPauseUntil or 0) > os.clock() then
                setStatus(("Paused after your teleport (%ds) — Teleport tab"):format(math.ceil(S.tpPauseUntil - os.clock())))
                return
            end
            if C.BabyFarm and team() ~= "Babies" and os.clock() - (S.babyAt or 0) > 15 then
                S.babyAt = os.clock()
                Baby:become(true)
            end
            if farming() then guarded("equip", 20, function() Farm:ensure() end) end

            local jobs = collectJobs()
            local budget = math.huge
            local function fits(secs) return not UI.paused end
            if jobs[1] then
                runJob(jobs[1], budget)
            else
                local working = C.BabyFarm or farming()
                if working and C.TaskFloor and Floor.model then
                    if not Floor:onFloor() and fits(45) then guarded("going to the floor", 45, goFloor) end
                elseif working and C.HomeTasks and not inOwnHouse() and os.clock() - (S.homeAt or 0) > 60 and fits(45) then
                    S.homeAt = os.clock()
                    guarded("going home", 45, goTo, "housing")
                end
                setStatus(working and "Waiting for new needs" or "Idle — turn on a farm")
            end
            if UI.paused then return end
            if fits(20) then guarded("eggs", 20, function() Eggs:tick() end) end
            if fits(20) then guarded("auto buy", 20, function() Shop:autoTick() end) end
            if fits(30) then guarded("potion", 30, function() Potion:tick() end) end
            if fits(60) then guarded("neon", 60, function() Neon:tick() end) end

            if fits(25) then guarded("pet pen", 25, function() Farm.Pen:tick() end) end
            if not UI.paused and C.ReleaseAuto then guarded("release", 60, function() Release:tick() end) end
            if not UI.paused then guarded("tickets", 15, function() Release:collect() end) end
            if not UI.paused and C.PayAuto then guarded("pay", 200, function() Pay:tick() end) end

        end)
        task.wait(C.Delay)
    end
end)
