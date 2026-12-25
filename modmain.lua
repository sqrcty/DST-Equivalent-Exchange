local G = GLOBAL
PrefabFiles = {"ee_table","ee_stone"}
local ns = "dst_survival_exchange_v50"
local key = GetModConfigData("key") or "KEY_F6"
local strings = G.STRINGS
strings.NAMES.EE_TABLE = "等价转换台"
strings.RECIPE_DESC.EE_TABLE = "靠近按 "..key:sub(5).."，按设定比例回收物品。"
strings.CHARACTERS.GENERIC.DESCRIBE.EE_TABLE = "靠近按 "..key:sub(5).." 打开转换台。"
AddRecipe2("ee_table", {
    G.Ingredient("boards", 4), G.Ingredient("cutstone", 4),
    G.Ingredient("goldnugget", 6), G.Ingredient("purplegem", 1)
}, G.TECH.SCIENCE_TWO, {placer="ee_table_placer",image="researchlab.tex"}, {"PROTOTYPERS","MAGIC"})

strings.NAMES.EE_STONE = "贤者之石"
strings.RECIPE_DESC.EE_STONE = "手持按 "..key:sub(5).."，转换或分解附近掉落物。"
strings.CHARACTERS.GENERIC.DESCRIBE.EE_STONE = "手持按 "..key:sub(5).."，先预览再确认。"
AddRecipe2("ee_stone", {
    G.Ingredient("redgem",1), G.Ingredient("bluegem",1), G.Ingredient("nightmarefuel",6),
    G.Ingredient("goldnugget",10), G.Ingredient("livinglog",2)
}, G.TECH.MAGIC_TWO, {image="redgem.tex"}, {"MAGIC","TOOLS"})

local stone=G.require("ee_stone_rules")
local catalog = G.require("ee_catalog")
local pricedWorld
local function ensurePrices()
    -- First use is after recipe registration and other mods' init hooks.
    if pricedWorld==G.TheWorld and catalog.priceChunks then return end
    local report=catalog.rebuild(G.AllRecipes,G.IsSpecialEventActive)
    pricedWorld=G.TheWorld
    G.print("[EMC] default recipes",report.calculated,"cycles",#report.cycles,"unresolved",#report.unresolved)
    for id,extra in G.pairs(report.surplus) do
        G.print("[EMC] minimum price surplus at 100% per batch",id,extra)
    end
    for _,group in G.ipairs(report.cycles) do G.print("[EMC] cycle",group) end
    for _,id in G.ipairs(report.unresolved) do G.print("[EMC] missing cost or ingredient",id) end
end

local money = G.require("ee_money")
local sellPercent = money.rate(GetModConfigData("sell_percent"))
local equipment = GetModConfigData("equipment") == true
local boss = GetModConfigData("boss") == true
AddPlayerPostInit(function(player)
    if G.TheWorld.ismastersim then
        player:AddComponent("ee_account")
        local account = player.components.ee_account
        account.sellPercent = sellPercent
        account.equipment, account.boss = equipment, boss
    end
end)

local function nearby(player)
    if not player or not player:IsValid() or player:HasTag("playerghost")
        or player:HasTag("INLIMBO") then return false end
    local x,y,z = player.Transform:GetWorldPosition()
    return #G.TheSim:FindEntities(x,y,z,4,{"ee_station"},{"INLIMBO"}) > 0
end

local function holding(inv)
    local item=inv and inv:GetEquippedItem(G.EQUIPSLOTS.HANDS)
    return item and item.prefab=="ee_stone"
end

AddModRPCHandler(ns,"request",function(player,op,id,n)
    if not player or not player.userid or not player:IsValid() or player:HasTag("playerghost")
        or player:HasTag("INLIMBO") then return end
    if op=="stone" then
        if not holding(player.components.inventory) or G.type(id)~="number" or G.type(n)~="number" then return end
    elseif not nearby(player) then return end
    local account = player.components.ee_account
    if not account or not player.components.inventory or player.components.health:IsDead() then return end
    local now = G.GetTime()
    if account.nexttime and now < account.nexttime then
        if op=="stone" then
            SendModRPCToClient(GetClientModRPC(ns,"stone"),player.userid,id,"操作太快，请刷新",0,"",money.display(account.units))
        end
        return
    end
    account.nexttime = now + .12
    ensurePrices()
    if op=="stone" then
        local msg,token,list="请等动作结束后再试"
        if not player.sg or not player.sg:HasStateTag("busy") then
            msg,token,list=stone.request(account,id,n,now)
        end
        SendModRPCToClient(GetClientModRPC(ns,"stone"),player.userid,id,msg,token or 0,list or "",money.display(account.units))
        return
    end
    local message = "只读取主物品栏，学习消耗 1 件"
    if op == "open" then
        for i,chunk in G.ipairs(catalog.priceChunks) do
            SendModRPCToClient(GetClientModRPC(ns,"prices"),player.userid,i,#catalog.priceChunks,chunk)
        end
    else
        if player.sg and player.sg:HasStateTag("busy") then
            message = "请等动作结束后再试"
        else
            message = account:Trade(op,id,n)
        end
    end
    local units, state = account:Snapshot()
    SendModRPCToClient(GetClientModRPC(ns,"state"), player.userid, money.encode(units),state,message,account.sellPercent)
end)

AddClientModRPCHandler(ns,"stone",function(mode,message,token,list,balance)
    local screen=G.TheFrontEnd:GetActiveScreen()
    if screen and screen.name=="EEStoneScreen" then screen:Result(mode,message,token,list,balance) end
end)

AddClientModRPCHandler(ns,"prices",function(i,count,chunk)
    local screen=G.TheFrontEnd:GetActiveScreen()
    if screen and screen.name=="EEExchangeScreen" then screen:ReceivePrices(i,count,chunk) end
end)

AddClientModRPCHandler(ns,"state",function(units,state,message,percent)
    local screen = G.TheFrontEnd:GetActiveScreen()
    if screen and screen.name == "EEExchangeScreen" then
        screen:ApplyState(G.tonumber(units),state,message,percent)
    end
end)

if not G.TheNet:IsDedicated() then
    local Panel = G.require("screens/ee_exchange")
    local StonePanel=G.require("screens/ee_stone")
    local function equipped(player)
        return player and player:IsValid() and not player:HasTag("playerghost")
            and player.replica and holding(player.replica.inventory)
    end
    G.TheInput:AddKeyDownHandler(G[key],function()
        local player = G.ThePlayer
        if not player or not player.HUD or G.TheFrontEnd:GetActiveScreen() ~= player.HUD then return end
        local function request(op,id,n)
            SendModRPCToServer(GetModRPC(ns,"request"),op,id or "",n or 1)
        end
        if equipped(player) then
            local panel=StonePanel(request,equipped)
            G.TheFrontEnd:PushScreen(panel)
            panel:Preview()
            return
        end
        if not nearby(player) then return end
        G.TheFrontEnd:PushScreen(Panel(request,nearby))
        request("open")
    end)
end
