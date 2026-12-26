local catalog=require("ee_catalog")
local money=require("ee_money")
local Box={
    ids={"cutgrass","twigs","log","pinecone","acorn","charcoal",
         "rocks","flint","nitre","saltrock","goldnugget","marble"},
    cap=25600,
}
local limits={}
for _,id in ipairs(Box.ids) do limits[id]=catalog.rows[catalog.index[id]][4] end

function Box.new()
    return {slots={},units=0}
end

function Box.empty(b)
    return b.units==0 and next(b.slots)==nil
end

local function learned(account,id)
    return limits[id] and account.known[id]
        and catalog.allowed(catalog.rows[catalog.index[id]],account.equipment,account.boss)
end

local function space(b,id,first,last,n)
    local empty
    for i=first,last do
        local s=b.slots[i]
        if not s then empty=empty or i
        elseif s.id==id and s.n+n<=limits[id] then return i end
    end
    return empty
end

local function put(b,i,id,n)
    local s=b.slots[i] or {id=id,n=0}
    s.n=s.n+n
    b.slots[i]=s
end

-- Plan one cycle without consuming anything. A full output blocks recycling too.
local function plan(b,account)
    if not b.target then return "请先选择凝聚目标" end
    if b.paused then return "已暂停" end
    if not account then return "所有者离线或不在本世界" end
    if not learned(account,b.target) then return "目标不可用" end
    local out=space(b,b.target,5,6,1)
    if not out then return "输出已满" end
    local cost=money.buy(catalog.prices[b.target],1)
    if b.units>=cost then return "准备凝聚",out,cost end
    local tooLow=false
    for i=1,4 do
        local s=b.slots[i]
        if s and s.id~=b.target and learned(account,s.id) then
            local full=money.sell(catalog.prices[s.id],account.sellPercent)
            local scaled=full*account.condenserPercent
            local credit=(scaled-scaled%100)/100
            if credit==0 then tooLow=true end
            if credit>0 and b.units+credit<=Box.cap then
                return "正在回收",out,cost,i,credit
            end
        end
    end
    return tooLow and "单件不足 0.01 EMC" or "等待可用原料"
end

function Box.tick(b,account)
    local _,out,cost,i,credit=plan(b,account)
    if not out then return end
    if i then
        local s=b.slots[i]
        s.n=s.n-1
        if s.n==0 then b.slots[i]=nil end
        b.units=b.units+credit
    end
    if b.units>=cost then
        b.units=b.units-cost
        put(b,out,b.target,1)
    end
end

local function take(b,inv,i,id)
    local s=b.slots[i]
    if not s or s.id~=id then return "库存有变化，请刷新" end
    local item=SpawnPrefab(id)
    if not item then return "物品不可用" end
    local stack=item.components.stackable
    if not stack or stack.maxsize<s.n or inv:CanAcceptCount(item,s.n)<s.n then
        item:Remove()
        return "请留出足够的物品栏空间"
    end
    stack:SetStackSize(s.n)
    b.slots[i]=nil
    if not inv:GiveItem(item) then return "请检查物品栏和脚下" end
    return "已取出 × "..s.n
end

function Box.act(b,player,action,id,n)
    local account=player.components.ee_account
    local inv=player.components.inventory
    if b.owner and b.owner~=player.userid then return "只有所有者可以操作" end
    if action=="target" then
        if not learned(account,id) then return "请先学习目标物品" end
        for i=1,4 do
            if b.slots[i] and b.slots[i].id==id then return "请先取出同名原料" end
        end
        b.owner,b.target=player.userid,id
        return "已设置目标"
    end
    if not b.owner then return "请先设置目标以认领设备" end
    if action=="pause" then
        b.paused=not b.paused
        return b.paused and "已暂停" or "已恢复"
    elseif action=="drain" then
        if account.units>money.max-b.units then return "个人余额将超出上限" end
        local amount=b.units
        account.units,b.units=account.units+amount,0
        return "已转入个人账户 "..money.display(amount)
    elseif action=="take" then
        return take(b,inv,n,id)
    elseif action=="put" and (n==1 or n==10) then
        if not learned(account,id) then return "请先学习原料" end
        if id==b.target then return "原料不能与目标相同" end
        local slot=space(b,id,1,4,n)
        if not slot then return "输入格空间不足" end
        local count=account:DepositMaterial(id,n)
        if count==0 then return "主物品栏中可用数量不足" end
        put(b,slot,id,count)
        return "已投入 × "..count
    end
    return "操作无效"
end

function Box.snapshot(b,player,owner)
    local rows,available={},{}
    for i=1,6 do
        local s=b.slots[i]
        if s then rows[#rows+1]=i..","..s.id..","..s.n..";" end
    end
    local account=player.components.ee_account
    for i,id in ipairs(Box.ids) do
        available[i]=learned(account,id) and "1" or "0"
    end
    local role=not b.owner and "未认领" or b.owner==player.userid and "所有者" or "仅查看"
    local status=plan(b,owner)
    return role,b.target or "",money.display(b.units),money.display(account.units),
        status,table.concat(rows),table.concat(available),b.paused==true,
        account.sellPercent,account.condenserPercent
end

return Box