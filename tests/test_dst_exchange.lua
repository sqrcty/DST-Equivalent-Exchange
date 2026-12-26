package.path = "scripts/?.lua;"..package.path
function Class(init)
    local c = {}
    c.__index = c
    return setmetatable(c,{__call=function(_, ...)
        local obj = setmetatable({},c)
        init(obj,...)
        return obj
    end})
end
local Account = require("components/ee_account")
local catalog = require("ee_catalog")
function SpawnPrefab(id,n)
    local stack = {n=n or 1,maxsize=40}
    function stack:StackSize() return self.n end
    function stack:SetStackSize(x) self.n=x end
    function stack:Get(x)
        assert(x>0 and x<self.n)
        self.n=self.n-x
        return SpawnPrefab(id,x)
    end
    return {prefab=id,components={inventoryitem={IsWet=function(c) return c.wet end},stackable=stack},
        HasTag=function() return false end, IsValid=function(self) return not self.dead end,
        Remove=function(self) assert(not self.dead) self.dead=true end}
end
local function player()
    local inv={}
    function inv:GetNumSlots() return 15 end
    function inv:GetItemInSlot(i) return self[i] end
    function inv:GetItemSlot(v) for i=1,15 do if self[i]==v then return i end end end
    function inv:RemoveItem(v) self[self:GetItemSlot(v)]=nil return v end
    function inv:CanAcceptCount(v,n) return self.full and 0 or n end
    function inv:GiveItem(v)
        for i=1,15 do if not self[i] then self[i]=v return true end end
    end
    local p={components={inventory=inv}}
    return Account(p),inv
end
local a,inv=player()
inv[1]=SpawnPrefab("log",4)
inv[2]=SpawnPrefab("log",8)
a:Trade("sell","log",1)
assert(a.units==0 and inv[1].components.stackable.n==4)
a:Trade("learn","log",1)
a:Trade("learn","log",1)
assert(a.known.log and a.units==0 and inv[1].components.stackable.n==3)
a:Trade("sell","log",10)
assert(a.units==3200 and not inv[1] and inv[2].components.stackable.n==1)
inv.full=true
a:Trade("buy","log",1)
inv.full=false
a:Trade("buy","log",10)
a:Trade("buy","goldnugget",1)
a:Trade("buy","log",-1)
a:Trade("buy","purplegem",1)
a:Trade("sell","log",10)
assert(a.units==3200 and not inv[1])
a:Trade("buy","log",1)
assert(a.units==2800 and inv[1].prefab=="log")
local b=player()
assert(b.units==0 and not b.known.log)
b:OnLoad(a:OnSave())
assert(b.units==2800 and b.known.log)
local _,state=a:Snapshot()
local info=catalog.unpackState(state)
assert(info[catalog.index.log].count==2 and info[catalog.index.log].known)
for _,eq in ipairs({false,true}) do
    for _,boss in ipairs({false,true}) do
        local acc,bag=player()
        acc.equipment,acc.boss=eq,boss
        local _,packed=acc:Snapshot()
        local data,_,total=catalog.unpackState(packed)
        for id,ok in pairs({axe=eq,deerclops_eyeball=boss,hivehat=eq and boss,log=true}) do
            assert((data[catalog.index[id]]~=nil)==ok)
            bag[1]=SpawnPrefab(id,2)
            acc:Trade("learn",id,1)
            assert((acc.known[id]==true)==ok)
            acc.known[id]=true
            acc.units=100000
            acc:Trade("sell",id,1)
            if not ok then assert(acc.units==100000) end
            acc:Trade("buy",id,1)
            if not ok then assert(acc.units==100000) end
        end
        print("Equipment/Boss",eq,boss,total)
    end
end
local food,slots=player()
food.known.meat=true
for i=1,2 do
    slots[i]=SpawnPrefab("meat",5)
    local quality=i*.25
    slots[i].components.perishable={GetPercent=function() return quality end}
end
local _,packed=food:Snapshot()
assert(catalog.unpackState(packed)[catalog.index.meat].quote==320)
food:Trade("sell","meat",10)
assert(food.units==4800)
food.equipment=true
food.known.axe=true
slots[1]=SpawnPrefab("axe")
slots[1].components.stackable=nil
slots[1].components.finiteuses={GetPercent=function() return .5 end}
food:Trade("sell","axe",1)
assert(food.units==4800+catalog.prices.axe*40 and not slots[1])
slots[1]=SpawnPrefab("axe")
slots[1].components.container={}
food:Trade("sell","axe",1)
assert(slots[1])

for _,row in ipairs(catalog.rows) do
    local id,cost=unpack(row)
    local acc,bag=player()
    acc.equipment,acc.boss=true,true
    acc.known[id]=true
    local n=row[4]>=10 and 10 or 1
    acc.units=cost*100*n
    acc:Trade("buy",id,n)
    assert(acc.units==0 and bag[1].components.stackable.n==n,id)
    acc:Trade("sell",id,n)
    assert(acc.units==cost*80*n and not bag[1],id)
end
local socket,slots2=player()
socket.boss=true
slots2[1]=SpawnPrefab("alterguardianhatshard")
slots2[1].components.container={IsEmpty=function() return false end,IsOpen=function() return false end}
socket:Trade("learn","alterguardianhatshard",1)
assert(not socket.known.alterguardianhatshard and slots2[1])
slots2[1].components.container.IsEmpty=function() return true end
socket:Trade("learn","alterguardianhatshard",1)
assert(socket.known.alterguardianhatshard and not slots2[1])
local money=require("ee_money")
local legacy=player()
legacy:OnLoad({units=73,known={log=true}})
assert(legacy.units==1460 and legacy.known.log)
legacy:OnLoad(legacy:OnSave())
assert(legacy.units==1460 and money.display(legacy.units)=="14.6 EMC")
assert(money.display(5)=="0.05 EMC" and money.display(150)=="1.5 EMC")
assert(money.rate(nil)==80 and money.rate(101)==80)
assert(money.sell(1,50,.5)==25 and money.sell(1,50,.333)==16)
dofile("modinfo.lua")
assert(configuration_options[1].default==80 and #configuration_options[1].options==20)
for _,option in ipairs(configuration_options[1].options) do
    local pct=option.data
    local acc,bag=player()
    acc.sellPercent=pct
    acc.known.cutgrass=true
    bag[1]=SpawnPrefab("cutgrass",10)
    for i=1,10 do acc:Trade("sell","cutgrass",1) end
    assert(acc.units==pct*10)
    bag[1]=SpawnPrefab("cutgrass",10)
    acc:Trade("sell","cutgrass",10)
    assert(acc.units==pct*20)
    acc:Trade("buy","cutgrass",1)
    assert(acc.units==pct*20-100)
end
local loop,bag=player()
loop.sellPercent=100
loop.known.cutgrass=true
loop.units=17000001
for i=1,10000 do
    loop:Trade("buy","cutgrass",1)
    loop:Trade("sell","cutgrass",1)
end
assert(loop.units==17000001 and not bag[1])
loop.sellPercent=50
loop:Trade("buy","cutgrass",1)
loop:Trade("sell","cutgrass",1)
loop:OnLoad(loop:OnSave())
assert(loop.units==16999951)
print("PASS: 20 rates, legacy migration, 10000 round trips and fractional EMC")
local v=catalog.prices
local function recipe(inputs,n,product)
    local list={}
    for id,amount in pairs(inputs) do list[#list+1]={type=id,amount=amount} end
    return {ingredients=list,numtogive=n or 1,product=product}
end
local solve=require("ee_pricing").solve
local recipes={
    a=recipe({b=1,c=1}), b=recipe({a=1}), c=recipe({b=1}),
    self=recipe({self=1}), dependent=recipe({a=2,b=1}),
    unknown=recipe({missing=1}), intermediate=recipe({x=3}),
    final=recipe({intermediate=1,free_tool=0},2),
    invalid=recipe({x=2},0), manual=recipe({x=100}),
    decon={is_deconstruction_recipe=true,ingredients={{type="x",amount=1}}},
    shop={limitedamount=true,ingredients={{type="x",amount=1}}},
    health={character_ingredients={{type="hp",amount=5}}},
}
local base={a=1,b=2,c=3,self=7,dependent=50,unknown=10,x=3,final=30,
    invalid=42,manual=18,shop=9,decon=8,hp=5,health=10}
local result,report=solve(recipes,base,{manual=15})
assert(#report.cycles==2 and result.a==1 and result.b==2 and result.c==3)
assert(result.self==7 and result.dependent==4 and result.unknown==10)
assert(result.final==4 and result.manual==15 and result.invalid==42)
assert(result.shop==9 and result.decon==8 and result.health==25)
assert(not report.surplus.final and report.source.unknown=="fallback")
-- If a mod adds a sub-unit recipe, preserve the minimum and report the excess.
local tiny,audit=solve({bundle=recipe({x=1},4)},{x=3,bundle=9})
assert(tiny.bundle==1 and audit.surplus.bundle==1)
local deep={}
for i=1,3000 do deep["item"..i]=recipe({["item"..(i-1)]=1}) end
assert(solve(deep,{item0=12,item3000=2}).item3000==12)
print("PASS: cycles, deep chain, missing inputs, overrides, exclusions and rounding")

AllRecipes={
    boards=recipe({log=4}), woodie_boards=recipe({log=3},1,"boards"),
    boards_bunch=recipe({log=5},5,"boards"),
    rope=recipe({cutgrass=3}), walter_rope=recipe({cutgrass=2},1,"rope"),
    transmute_twigs=recipe({log=1},2,"twigs"),
    cutstone=recipe({rocks=3}), gunpowder=recipe({rottenegg=1,charcoal=1,nitre=1}),
    cannonball_rock_item=recipe({cutstone=2,gunpowder=1},4),
    trident=recipe({gnarwail_horn=3,kelp=4,twigs=2}),
    turf_marsh=recipe({cutreeds=1,spoiled_food=2},4),
    turf_beard_rug=recipe({beardhair=2,cutgrass=2},4),
    fence_item=recipe({twigs=3,rope=1},6),
    turf_forest=recipe({twigs=1,pinecone=1},4),
    turf_grass=recipe({cutgrass=1,petals=1},4),
    turf_deciduous=recipe({twigs=1,acorn=1},4),
}
local report=catalog.rebuild(AllRecipes)
assert(report.calculated==12 and next(report.surplus)==nil)
assert(v.boards==16 and v.rope==3 and v.cutstone==12 and v.gunpowder==20)
AllRecipes.cutstone.ingredients[1].amount=4
catalog.rebuild(AllRecipes)
assert(v.cutstone==16 and v.cannonball_rock_item==13)
AllRecipes.cutstone.ingredients[1].amount=3
catalog.rebuild(AllRecipes)
assert(catalog.roundUnit(24,4)==6 and catalog.roundUnit(8,6)==1)
assert(catalog.roundUnit(9,6)==1 and catalog.roundUnit(11,6)==1)
for output=1,64 do
    for total=0,512 do
        local value=catalog.roundUnit(total,output)
        assert(value>=1 and value%1==0)
        if total<output then assert(value==1)
        else assert(value*output<=total and (value+1)*output>total) end
    end
end
local function verifyRecipe(id,qty,cost,expected)
    assert(v[id]==expected and catalog.rows[catalog.index[id]][2]==expected,id)
    assert(v[id]==catalog.roundUnit(cost,qty),id)
    assert(money.sell(v[id],100)*qty<=money.buy(cost,1),id)
end
verifyRecipe("cannonball_rock_item",4,2*v.cutstone+v.gunpowder,11)
verifyRecipe("trident",1,3*v.gnarwail_horn+4*v.kelp+2*v.twigs,412)
verifyRecipe("fence_item",6,3*v.twigs+v.rope,1)
verifyRecipe("turf_marsh",4,v.cutreeds+2*v.spoiled_food,2)
verifyRecipe("turf_beard_rug",4,2*v.beardhair+2*v.cutgrass,6)
verifyRecipe("turf_forest",4,v.twigs+v.pinecone,1)
verifyRecipe("turf_grass",4,v.cutgrass+v.petals,1)
verifyRecipe("turf_deciduous",4,v.twigs+v.acorn,1)
assert(v.log>=2*v.twigs and v.log<=3*v.twigs and v.rope==3*v.cutgrass)
print("PASS: integer floor, minimum, 100% recovery, default recipes and automatic repricing")
assert(v.log*4<=3*v.twigs*5 and v.twigs*8<=v.log*5)
assert(v.marble*4<=6*v.rocks*5)
print("PASS: account, inventory, persistence, validation, Wilson, "..#catalog.rows.." round trips")

-- Simulate the host/client boundary without starting a world.
GLOBAL=_G
STRINGS={NAMES={LOG="木头"},CHARACTERS={GENERIC={DESCRIBE={}}},RECIPE_DESC={}}
TECH={SCIENCE_TWO=2,MAGIC_TWO=3}
EQUIPSLOTS={HANDS="hands"}
UICOLOURS={}
KEY_F6=6
function GetModConfigData(k)
    if k=="sell_percent" then return 50 end
    if k=="condenser_percent" then return 75 end
    return "KEY_F6"
end
function Ingredient(id,n) return {id,n} end
function AddRecipe2(id,ingredients,tech) assert((id=="ee_table" and tech==2 and #ingredients==4) or (id=="ee_condenser" and tech==3 and #ingredients==4) or (id=="ee_stone" and tech==3 and #ingredients==5)) end
local hook,key,client,server,active,clock,inrange
function AddPlayerPostInit(fn) hook=fn end
client={}
function AddClientModRPCHandler(ns,id,fn) client[id]=fn end
function AddModRPCHandler(ns,id,fn) server=fn end
function GetModRPC(_,id) return id end
GetClientModRPC=GetModRPC
function GetTime() return clock end
TheNet={IsDedicated=function() return false end}
TheWorld={ismastersim=true}
TheSim={FindEntities=function(_,x,y,z,r,tags) if tags[1]=="ee_condenser" then return {} end return inrange and {1} or {} end}
TheInput={AddKeyDownHandler=function(_,k,fn) assert(k==6) key=fn end}
TheFrontEnd={GetActiveScreen=function() return active end,
    PushScreen=function(_,panel) active=panel end,
    PopScreen=function() active=ThePlayer.HUD end}
local function widget(fn)
    return setmetatable({click=fn,SetOnClick=function(t,f) t.click=f end,SetTexture=function(t,a,s) t.tex=s end,Enable=function(t) t.disabled=false end,Disable=function(t) t.disabled=true end,AddChild=function(_,w) return w end,
        GetString=function(t) return t.s or "" end,SetString=function(t,s) t.s=s end,
        Show=function(t) t.hidden=false end,Hide=function(t) t.hidden=true end},
        {__index=function() return function() end end})
end
package.loaded["widgets/screen"]={_ctor=function(t,name) t.name=name t.AddChild=widget().AddChild end}
for _,id in ipairs({"text","textedit","image","imagebutton","widget"}) do package.loaded["widgets/"..id]=widget end
package.loaded["widgets/redux/templates"]={RectangleWindow=widget,ScreenRoot=widget,StandardButton=widget}
function GetInventoryItemAtlas(tex) return "images/inventoryimages.xml" end
MOUSEBUTTON_LEFT=1
package.loaded['widgets/textedit']=function()
    local w=widget()
    w.editing=false
    function w:SetForceEdit(force) self.force_edit=force end
    function w:SetEditing(value)
        self.editing=value
        if self.force_edit then TheFrontEnd.textProcessorWidget=value and self or nil end
    end
    function w:OnMouseButton(button,down)
        if button==MOUSEBUTTON_LEFT and down then self._clicked_inside=true return true end
    end
    return w
end
local baseclass=Class
Class=function(parent,init) return baseclass(init or parent) end
local function makeplayer(userid)
    local _,inventory=player()
    local p={userid=userid,HUD={},IsValid=function() return true end,HasTag=function() return false end,
        Transform={GetWorldPosition=function() return 0,0,0 end},
        components={inventory=inventory,health={IsDead=function() return false end}},
        AddComponent=function(self,id) self.components[id]=Account(self) end}
    hook(p)
    return p
end
function SendModRPCToServer(_,...) clock=clock+1 server(ThePlayer,...) end
local buffered={}
function SendModRPCToClient(id,userid,...)
    assert(userid==ThePlayer.userid)
    if id=="prices" then buffered[#buffered+1]={...} return end
    client[id](...)
    -- Simulate state arriving before the price chunks, in reverse order.
    for i=#buffered,1,-1 do client.prices(unpack(buffered[i])) end
    buffered={}
end
dofile("modmain.lua")
ThePlayer=makeplayer("host")
active=ThePlayer.HUD
clock=0
ThePlayer.components.inventory[1]=SpawnPrefab("log",11)
key()
assert(active==ThePlayer.HUD)
inrange=true
key()
assert(active.prices[catalog.index.cannonball_rock_item]==11)
assert(active.total>1 and active.selected==3 and active.buy.hidden)
local caret = {ShowEditCursor=function(t,v) t.visible=v end}
active.search.inst={TextWidget=caret}
active.search:SetString("")
active.search.focus=true
assert(not active.search.editing and not TheFrontEnd.textProcessorWidget)
active.search:OnMouseButton(2,true,0,0)
assert(not active.search.editing)
assert(active.search:OnMouseButton(MOUSEBUTTON_LEFT,true,0,0))
active.search.focus=false
assert(active.search.editing and active.search._clicked_inside and TheFrontEnd.textProcessorWidget==active.search)
active:OnUpdate(.01)
assert(caret.visible)
active:OnUpdate(.51)
assert(not caret.visible)
active:OnUpdate(.50)
assert(caret.visible)
active:OnUpdate(.50)
assert(not caret.visible)
active.search:SetString("log")
active:OnUpdate(.01)
assert(caret.visible)
active.search:SetEditing(false)
assert(not TheFrontEnd.textProcessorWidget)
print('PASS: click to edit, retain input on mouse leave, release on blur')
active.search:SetString("")
active:OnUpdate(.01)
assert(not caret.visible)
print("PASS: caret focus, blink, typing and blur")
for i,c in ipairs(active.cells) do
    assert(c.icon.tex==catalog.rows[i][1]..".tex")
    c.button.click()
    assert(active.selected==i and active.preview.tex==c.icon.tex)
    assert(active.learn.disabled==(i~=3))
end
local function search(s)
    active.search:SetString(s)
    active:OnUpdate(.1)
end
search("no result")
assert(active.details.hidden and not active.selected)
search("GOLDNUGGET")
assert(active.cells[1].id=="goldnugget" and active.preview.tex=="goldnugget.tex")
search("木头")
assert(active.cells[1].id=="log" and active.cells[2].button.hidden)
active.learn.click()
assert(not active.buy.hidden and active.buy.disabled and not active.sell10.disabled)
active.sell10.click()
assert(active.sellPercent==50 and active.value.s=="2.0 EMC")
assert(active.balance.s=="20.0 EMC" and active.sell.disabled and active.buy10.disabled)
active.buy.click()
assert(active.balance.s=="16.0 EMC" and not active.sell.disabled)
search("")
assert(active.selected==3 and active.cells[3].count.s=="1" and not active.cells[3].mark.hidden)
assert(active.cells[1].icon.tex=="cutgrass.tex")
active:Turn(-1)
assert(active.page==active.total and active.selected>25)
active:Turn(1)
assert(active.selected==3)
active.groupButton.click()
assert(active.total==1)
active.filterButton.click()
assert(active.cells[1].id=="log" and active.cells[2].button.hidden)
active.filterButton.click()
assert(active.selected~=3)
active.filterButton.click()
assert(active.selected==3)
active.group,active.filter=1,1
search("tomato")
local found=false
for _,cell in ipairs(active.cells) do
    if cell.index and cell.id=="tomato" then
        assert(cell.icon.tex=="quagmire_tomato.tex")
        found=true
    end
end
assert(found)
search("deerclops_eyeball")
assert(active.details.hidden)
print("PASS: pagination, filters, search, hidden boss, icons")
local other=makeplayer("guest")
assert(other.components.ee_account.units==0 and not other.components.ee_account.known.log)
inrange=false
SendModRPCToServer(nil,"buy","log",1)
assert(ThePlayer.components.ee_account.units==1600)
active:OnUpdate(.3)
assert(active==ThePlayer.HUD)
print("PASS: simulated RPC, player isolation, range, pagination, search, learn and sell")


-- Stone UI and server requests, away from any table.
local account=ThePlayer.components.ee_account
assert(account.condenserPercent==75 and account.sellPercent==50)
local inv=ThePlayer.components.inventory
local held={prefab="ee_stone"}
function inv:GetEquippedItem(slot) assert(slot=="hands") return held end
ThePlayer.replica={inventory=inv}
function ThePlayer:GetCurrentPlatform() return nil end
local ground,created={},{}
local spawn=SpawnPrefab
local function drop(id,n)
    local item=spawn(id,n)
    item.GUID=#ground+1
    ground[item.GUID]=item
    item.components.inventoryitem.canbepickedup=true
    item.entity={GetParent=function() end}
    item.Transform=ThePlayer.Transform
    item.GetCurrentPlatform=ThePlayer.GetCurrentPlatform
    return item
end
function TheSim:FindEntities(x,y,z,radius,tags)
    if radius==4 then return {} end
    assert(radius==8 and tags[1]=="_inventoryitem")
    return ground
end
local fail
function SpawnPrefab(id)
    if fail then return end
    local item=spawn(id)
    item.components.stackable.maxsize=id=="log" and 20 or 40
    item.Transform={SetPosition=function(_,x,y,z) assert(x==0 and y==0 and z==0) end}
    created[#created+1]=item
    return item
end
local logs=drop("log",3)
local rocks=drop("rocks",30)
local owned=drop("log",4)
owned.components.inventoryitem.owner=other
local trap=drop("trap",1)
trap.components.trap={}
account.known.trap=true
local bag=drop("log",1)
bag.components.container={}
local unknown=drop("goldnugget",2)
local skin=drop("log",1)
skin.skinname="skin"
local boat=drop("log",1)
function boat:GetCurrentPlatform() return {} end
local disabled=drop("deerclops_eyeball",1)
account.known.deerclops_eyeball=true
key()
assert(active.name=="EEStoneScreen" and active.confirm.disabled)
assert(active.balance.s=="16.0 EMC")
account.known.rocks=true
active.refresh.click()
assert(active.token and active.items[1]=="木头 × 3")
active.nextPair.click()
assert(active.mode==3)
active.nextPair.click()
active.nextPair.click()
active.nextPair.click()
assert(active.mode==1)
active.reverse.click()
assert(active.mode==2 and active.token)
fail=true
active.confirm.click()
assert(not rocks.dead and not active.token)
fail=false
active.refresh.click()
active.confirm.click()
assert(rocks.dead and not logs.dead and account.units==1600)
assert(active.balance.s=="16.0 EMC")
assert(#created==2 and created[1].prefab=="log" and created[1].components.stackable.n==20
    and created[2].components.stackable.n==10)
active.recycle.click()
assert(active.mode==0 and #active.items==1 and active.token)
assert(active.balance.s=="16.0 EMC")
logs.components.stackable.n=2
active.confirm.click()
assert(not logs.dead and account.units==1600)
active.refresh.click()
logs.components.inventoryitem.owner=other
active.confirm.click()
assert(not logs.dead and not active.token)
logs.components.inventoryitem.owner=nil
active.refresh.click()
clock=clock+16
active.confirm.click()
assert(not logs.dead)
account.units=require("ee_money").max
active.refresh.click()
assert(active.balance.s=="90071992547409.91 EMC")
assert(not active.token)
account.units=1600
active.refresh.click()
local token=active.token
active.confirm.click()
assert(logs.dead and account.units==2000 and not active.token)
assert(active.balance.s=="20.0 EMC")
local more=drop("log",1)
SendModRPCToServer(nil,"stone",0,token)
assert(not more.dead and account.units==2000)
for _,item in ipairs({boat,disabled,owned,bag,skin,unknown,trap}) do assert(not item.dead) end
account.sellPercent=100
more.components.finiteuses={GetPercent=function() return .75 end}
active.refresh.click()
active.confirm.click()
assert(more.dead and account.units==2300)
assert(active.balance.s=="23.0 EMC")
more=drop("log",1)
active.convert.click()
assert(active.mode==2)
active.recycle.click()
held=nil
active.confirm.click()
assert(not more.dead and account.units==2300)
active:OnUpdate(.1)
assert(active==ThePlayer.HUD)
print("PASS: stone modes, eligibility, split stacks, failed spawn, changed drops, expiry, overflow, replay and unequip")

-- Exercise the real prefab save hooks and UI/RPC route with a simulated world.
package.loaded.prefabutil={}
function Prefab(id,fn) return fn end
function MakePlacer() end
function Asset() end
function MakeObstaclePhysics() end
ACTIONS={HAMMER=1}
function CreateEntity()
    local inst={entity=widget(),AnimState=widget(),components={},Transform=ThePlayer.Transform}
    function inst:IsValid() return not self.dead end
    function inst:Remove() self.dead=true end
    function inst:IsAsleep() return self.asleep end
    function inst:AddTag() end
    function inst:AddComponent(id)
        self.components[id]=widget()
        self.components[id].SetOnFinishCallback=function(_,fn) self.hit=fn end
    end
    function inst:DoPeriodicTask(interval,fn,delay)
        assert(interval==10 and delay==10)
        self.step=fn
        return widget()
    end
    return inst
end
local createBox=require("prefabs/ee_condenser")
local Box=require("ee_condenser_rules")
local machine=createBox()
local b=machine.ee_box
AllPlayers={ThePlayer}
local nearBox=true
function ThePlayer:GetDistanceSqToInst() return 1 end
function TheSim:FindEntities(x,y,z,r,tags)
    return nearBox and tags[1]=="ee_condenser" and {machine} or {}
end
account.sellPercent=80
account.condenserPercent=money.rate(nil,90)
account.known.twigs=true
inv[1]=spawn("log",10)
key()
assert(active.name=="EEBoxScreen" and active.access=="未认领" and not b.owner)
assert(active.rate.s:find("72%",1,true))
account.sellPercent,account.condenserPercent=85,95
active.send("view")
assert(active.rate.s:find("80.75%",1,true))
account.sellPercent,account.condenserPercent=80,90
active.materials[2].button.click()
active.set.click()
assert(b.target=="twigs" and b.owner==ThePlayer.userid)
for i=1,50 do machine:step() end
assert(Box.empty(b))
active.materials[3].button.click()
inv[1].components.inventoryitem.wet=true
active.ten.click()
assert(not b.slots[1] and inv[1].components.stackable.n==10)
inv[1].components.inventoryitem.wet=false
active.ten.click()
assert(b.slots[1].n==10 and not inv[1])
Box.act(b,other,"take","log",1)
Box.act(b,other,"target","log")
Box.act(b,ThePlayer,"target","log")
Box.act(b,ThePlayer,"put","twigs",1)
assert(b.target=="twigs" and b.slots[1].n==10 and not b.slots[2])
machine:hit(ThePlayer)
assert(not machine.dead)
b.slots[5]={id="twigs",n=40}
b.slots[6]={id="twigs",n=40}
for i=1,3 do machine:step() end
assert(b.slots[1].n==10 and b.units==0)
b.slots[5],b.slots[6]=nil,nil
AllPlayers={}
machine:step()
AllPlayers={ThePlayer}
machine.asleep=true
machine:step()
machine.asleep=false
machine:OnEntitySleep()
assert(not machine.ee_task)
machine:OnEntityWake()
active.pause.click()
machine:step()
assert(b.slots[1].n==10 and b.paused)
active.pause.click()
machine:step()
assert(b.slots[1].n==9 and b.slots[5].n==1 and b.units==88)
local saved={}
machine:OnSave(saved)
machine=createBox()
machine:OnLoad(saved)
b=machine.ee_box
assert(b.slots[1].n==9 and b.slots[5].n==1 and b.units==88 and b.target=="twigs" and b.owner==ThePlayer.userid)
for i=1,13 do machine:step() end
assert(not b.slots[1] and b.slots[5].n==14 and b.units==80)
local before=account.units
Box.act(b,other,"drain")
assert(b.units==80)
active.drain.click()
active.drain.click()
assert(account.units==before+80 and b.units==0)
inv.full=true
active.slots[5].button.click()
assert(b.slots[5].n==14)
inv.full=false
nearBox=false
active.slots[5].button.click()
assert(b.slots[5].n==14)
nearBox=true
active.slots[5].button.click()
assert(inv[1].prefab=="twigs" and inv[1].components.stackable.n==14 and Box.empty(b))
machine:hit(other)
assert(not machine.dead)
machine:hit(ThePlayer)
assert(machine.dead)
nearBox=false
active:OnUpdate(.6)
assert(active==ThePlayer.HUD)
print("PASS: condenser UI, RPC, owner, full output, sleep, pause, save/load, 10 logs -> 14 twigs + 80 cents, transfer and hammer")
local storage=Box.new()
storage.owner,storage.target=ThePlayer.userid,"twigs"
storage.units=Box.cap
storage.slots[1]={id="log",n=2}
Box.tick(storage,account)
assert(storage.units==Box.cap-200 and storage.slots[1].n==2 and storage.slots[5].n==1)
account.units=require("ee_money").max
Box.act(storage,ThePlayer,"drain")
assert(storage.units==Box.cap-200)
account.known.twigs=nil
Box.tick(storage,account)
assert(storage.units==Box.cap-200 and storage.slots[5].n==1)
print("PASS: wet inputs, storage priority, account overflow and disabled target")

local auto=configuration_options[2]
assert(auto.name=="condenser_percent" and auto.default==90 and #auto.options==20)
assert(money.rate(false,90)==90 and money.rate(101,90)==90 and money.rate(nil)==80)
account.known.cutgrass=true
account.known.twigs=true
for _,sell in ipairs(configuration_options[1].options) do
    for _,eff in ipairs(auto.options) do
        account.sellPercent,account.condenserPercent=sell.data,eff.data
        local trial=Box.new()
        trial.target="twigs"
        trial.slots[1]={id="cutgrass",n=1}
        Box.tick(trial,account)
        local expected=math.floor(sell.data*eff.data/100)
        assert(trial.units==expected and (trial.slots[1]==nil)==(expected>0))
    end
end
for _,rate in ipairs({50,90,100}) do
    account.sellPercent,account.condenserPercent=100,rate
    local trial=Box.new()
    trial.target="twigs"
    trial.slots[1]={id="log",n=10}
    for i=1,21 do Box.tick(trial,account) end
    assert(trial.slots[5].n==rate/5 and trial.units==0 and not trial.slots[1])
end
print("PASS: 400 rate combinations, sub-cent protection, panel and 100% sell with 50/90/100% efficiency")