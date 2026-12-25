local catalog=require("ee_catalog")
local money=require("ee_money")
local Stone={
    pairs={{"log","rocks"},{"rocks","flint"},{"pinecone","acorn"},{"nitre","saltrock"}},
    radius=8,
}

-- Zero denotes recycling. Odd/even numbers select opposite directions.
function Stone.direction(mode)
    if type(mode)~="number" or mode%1~=0 or mode<1 or mode>2*#Stone.pairs then return end
    local pair=Stone.pairs[math.ceil(mode/2)]
    if mode%2==1 then return pair[1],pair[2] end
    return pair[2],pair[1]
end

local exclude={"INLIMBO","NOCLICK","FX","player","playerghost","structure","burning","irreplaceable"}
local function scan(account,mode)
    local from,to=Stone.direction(mode)
    if mode~=0 then
        if not from then return nil,"无效配对" end
        if not account.known[from] or not account.known[to] then return nil,"请先在转换台学习配对双方" end
        if catalog.prices[from]~=catalog.prices[to] then return nil,"当前价格不同，已停用这组配对" end
    end
    local player=account.inst
    local x,y,z=player.Transform:GetWorldPosition()
    local platform=player:GetCurrentPlatform()
    local plan={mode=mode,to=to,items={},count=0,credit=0}
    local counts,ids={},{}
    for _,item in ipairs(TheSim:FindEntities(x,y,z,Stone.radius,{"_inventoryitem"},exclude)) do
        if item:IsValid() and (not from or item.prefab==from) and item:GetCurrentPlatform()==platform then
            local n,value=account:GroundQuote(item)
            if n and n>0 then
                if #plan.items>=32 or n>1000 then return nil,"物品过多，请分批摆放（最多 32 堆）" end
                local id=item.prefab
                if not counts[id] then ids[#ids+1]=id end
                counts[id]=(counts[id] or 0)+n
                plan.items[#plan.items+1]={item=item,n=n,value=value}
                plan.count=plan.count+n
                if not to then plan.credit=plan.credit+value*n end
            end
        end
    end
    if plan.count==0 then return nil,"附近没有符合条件的掉落物" end
    if account.units>money.max-plan.credit then return nil,"余额将超出上限" end
    table.sort(plan.items,function(a,b) return a.item.GUID<b.item.GUID end)
    local list={}
    for _,id in ipairs(ids) do list[#list+1]=id..","..counts[id]..";" end
    plan.list=table.concat(list)
    return plan
end

local function matches(old,plan)
    if #old.items~=#plan.items then return false end
    for i,row in ipairs(plan.items) do
        local prev=old.items[i]
        if prev.guid~=row.item.GUID or prev.n~=row.n or prev.value~=row.value then return false end
    end
    return true
end

local function prepare(plan)
    local outputs={}
    if not plan.to then return outputs end
    for _,row in ipairs(plan.items) do
        local left=row.n
        while left>0 do
            local item=#outputs<64 and SpawnPrefab(plan.to)
            local stack=item and item.components.stackable
            if not stack or stack.maxsize<1 then
                if item then item:Remove() end
                for _,out in ipairs(outputs) do out.item:Remove() end
                return
            end
            local n=math.min(left,stack.maxsize)
            stack:SetStackSize(n)
            outputs[#outputs+1]={item=item,pos={row.item.Transform:GetWorldPosition()}}
            left=left-n
        end
    end
    return outputs
end

function Stone.request(account,mode,token,now)
    local old=account.stonePreview
    account.stonePreview=nil
    if token~=0 and (not old or old.token~=token or old.mode~=mode or now>old.expires) then
        return "预览已失效，请刷新"
    end
    local plan,err=scan(account,mode)
    if not plan then return err end
    if token==0 then
        account.stoneSerial=(account.stoneSerial or 0)+1
        plan.token,plan.expires=account.stoneSerial,now+15
        -- A closed screen need not retain references to world entities.
        for _,row in ipairs(plan.items) do row.guid,row.item=row.item.GUID,nil end
        account.stonePreview=plan
        return plan.to and ("等价互换 × "..plan.count) or ("预计存入 "..money.display(plan.credit)),
            plan.token,plan.list
    end
    if not matches(old,plan) then return "物品或价格有变化，请重新预览" end
    local outputs=prepare(plan)
    if not outputs then return "无法生成目标物品，原物品已保留" end
    for _,row in ipairs(plan.items) do row.item:Remove() end
    for _,out in ipairs(outputs) do out.item.Transform:SetPosition(unpack(out.pos)) end
    account.units=account.units+plan.credit
    return plan.to and ("已转换 × "..plan.count) or ("已存入 "..money.display(plan.credit))
end

return Stone