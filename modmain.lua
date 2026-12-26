local G = GLOBAL
PrefabFiles = {"ee_table","ee_stone","ee_condenser"}
local ns = "dst_survival_exchange_v60"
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

strings.NAMES.EE_CONDENSER="物质凝聚箱"
strings.RECIPE_DESC.EE_CONDENSER="定时回收原料，凝聚已学习的物品。"
strings.CHARACTERS.GENERIC.DESCRIBE.EE_CONDENSER="靠近按 "..key:sub(5).." 设置目标和投入原料。"
AddRecipe2("ee_condenser",{
    G.Ingredient("boards",4),G.Ingredient("cutstone",4),
    G.Ingredient("goldnugget",8),G.Ingredient("purplegem",2)
},G.TECH.MAGIC_TWO,{placer="ee_condenser_placer",image="treasurechest.tex",no_deconstruction=true},{"MAGIC","CONTAINERS"})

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

local Box=G.require("ee_condenser_rules")
Box.ensurePrices=ensurePrices
local money = G.require("ee_money")
local sellPercent = money.rate(GetModConfigData("sell_percent"))
local condenserPercent = money.rate(GetModConfigData("condenser_percent"),90)
local equipment = GetModConfigData("equipment") == true
local boss = GetModConfigData("boss") == true
AddPlayerPostInit(function(player)
    if G.TheWorld.ismastersim then
        player:AddComponent("ee_account")
        local account = player.components.ee_account
        account.sellPercent = sellPercent
        account.condenserPercent = condenserPercent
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

local function closestBox(player)
    local x,y,z=player.Transform:GetWorldPosition()
    local best,dist=nil,17
    for _,obj in G.ipairs(G.TheSim:FindEntities(x,y,z,4,{"ee_condenser"},{"INLIMBO"})) do
        local d=player:GetDistanceSqToInst(obj)
        if d<dist then best,dist=obj,d end
    end
    if best then
        for _,obj in G.ipairs(G.TheSim:FindEntities(x,y,z,4,{"ee_station"},{"INLIMBO"})) do
            if player:GetDistanceSqToInst(obj)<dist then return end
        end
    end
    return best
end

AddModRPCHandler(ns,"request",function(player,op,id,n,action,x,z)
    if not player or not player.userid or not player:IsValid() or player:HasTag("playerghost")
        or player:HasTag("INLIMBO") then return end
    local box
    if op=="box" then
        if G.type(x)~="number" or G.type(z)~="number" or G.type(id)~="string" or G.type(n)~="number" then return end
        box=closestBox(player)
        if not box or not box.ee_box then return end
        local bx,_,bz=box.Transform:GetWorldPosition()
        if not ((x-bx)^2+(z-bz)^2<.01) then return end
    elseif op=="stone" then
        if not holding(player.components.inventory) or G.type(id)~="number" or G.type(n)~="number" then return end
    elseif not nearby(player) then return end
    local account = player.components.ee_account
    if not account or not player.components.inventory or player.components.health:IsDead() then return end
    local now = G.GetTime()
    if box then
        local poll=action=="view"
        local timer=poll and "nextBoxView" or "nexttime"
        if account[timer] and now<account[timer] then return end
        account[timer]=now+(poll and .5 or .12)
        ensurePrices()
        local msg=""
        if not poll then
            if player.sg and player.sg:HasStateTag("busy") then msg="请等动作结束后再试"
            else msg=Box.act(box.ee_box,player,action,id,n) end
        end
        SendModRPCToClient(GetClientModRPC(ns,"box"),player.userid,x,z,msg,
            Box.snapshot(box.ee_box,player,box:OwnerAccount()))
        return
    end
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

AddClientModRPCHandler(ns,"box",function(x,z,...)
    local screen=G.TheFrontEnd:GetActiveScreen()
    if screen and screen.name=="EEBoxScreen" and (screen.x-x)^2+(screen.z-z)^2<.01 then
        screen:Result(...)
    end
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
    local BoxPanel=G.require("screens/ee_condenser")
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
        local box=closestBox(player)
        if box then
            local x,_,z=box.Transform:GetWorldPosition()
            local function send(action,id,n)
                SendModRPCToServer(GetModRPC(ns,"request"),"box",id or "",n or 1,action,x,z)
            end
            local function valid()
                return player:IsValid() and not player:HasTag("playerghost") and box:IsValid()
                    and closestBox(player)==box
            end
            G.TheFrontEnd:PushScreen(BoxPanel(send,valid,x,z))
            send("view")
            return
        end
        if not nearby(player) then return end
        G.TheFrontEnd:PushScreen(Panel(request,nearby))
        request("open")
    end)
end
