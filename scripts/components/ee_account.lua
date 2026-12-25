local money = require("ee_money")
local catalog = require("ee_catalog")
local Account = Class(function(self, inst)
    self.inst = inst
    self.units = 0
    self.sellPercent = money.default
    self.known = {}
end)

function Account:OnSave()
    return {cents=money.encode(self.units), known=self.known}
end

function Account:OnLoad(data)
    if data then
        -- Legacy saves used fifths of an EMC; convert only on first load.
        local cents=tonumber(data.cents) or (tonumber(data.units) or 0)*20
        self.units = math.max(0, math.floor(cents))
        self.known = data.known or {}
    end
end

local function eligible(item)
    local c = item.components
    -- These two celestial items have a socket. Never consume its contents.
    if c.container then
        if item.prefab~="alterguardianhat" and item.prefab~="alterguardianhatshard" then return false end
        if not c.container:IsEmpty() or c.container:IsOpen() then return false end
    end
    return catalog.index[item.prefab] and c.inventoryitem and not
        (c.inventoryitem.islockedinslot or c.bundlemaker or
        item.skinname or item:HasTag("burning") or item:HasTag("irreplaceable"))
end

local function sizeOf(item)
    return item.components.stackable and item.components.stackable:StackSize() or 1
end

local conditionKeys={"perishable","finiteuses","armor","fueled"}
local function quote(item,percent)
    local fraction=1
    for _,key in ipairs(conditionKeys) do
        local component=item.components[key]
        if component and component.GetPercent then
            fraction=math.min(fraction,component:GetPercent() or 0)
        end
    end
    return money.sell(catalog.prices[item.prefab],percent,fraction)
end

function Account:GroundQuote(item)
    local c=item.components
    if c.container or c.trap or c.mine or not eligible(item) or c.inventoryitem.owner or not c.inventoryitem.canbepickedup
        or item.entity:GetParent() or item:HasTag("smolder") or item:HasTag("fire")
        or not self.known[item.prefab] then return end
    local row=catalog.rows[catalog.index[item.prefab]]
    if not catalog.allowed(row,self.equipment,self.boss) then return end
    local value=quote(item,self.sellPercent)
    if value>0 then return sizeOf(item),value end
end

local function scan(inv,name,percent)
    local counts,items,quotes={},{},{}
    for i=1,inv:GetNumSlots() do
        local item=inv:GetItemInSlot(i)
        if item and eligible(item) then
            local id=item.prefab
            counts[id]=(counts[id] or 0)+sizeOf(item)
            quotes[id]=quotes[id] or quote(item,percent)
            if name==id then items[#items+1]=item end
        end
    end
    return counts,items,quotes
end

-- The condenser stores counts only for plain, dry, stackable materials.
function Account:DepositMaterial(id,n)
    local inv=self.inst.components.inventory
    local _,items=scan(inv,id,self.sellPercent)
    local candidates,total={},0
    for _,item in ipairs(items) do
        local c=item.components
        if c.stackable and not c.container and not c.perishable and not c.fueled
            and not c.finiteuses and not c.armor and not c.inventoryitem:IsWet()
            and not item:HasTag("smolder") then
            candidates[#candidates+1]=item
            total=total+sizeOf(item)
        end
    end
    if total<n then return 0 end
    local removed=0
    for _,item in ipairs(candidates) do
        if removed>=n then break end
        if item:IsValid() and inv:GetItemSlot(item) and eligible(item) then
            local need=n-removed
            local part
            if sizeOf(item)<=need then part=inv:RemoveItem(item,true)
            else part=item.components.stackable:Get(need) end
            if part then
                removed=removed+sizeOf(part)
                part:Remove()
            end
        end
    end
    return removed
end

function Account:Snapshot()
    local counts,_,quotes=scan(self.inst.components.inventory,nil,self.sellPercent)
    local flags,stock,bits={},{},0
    for i,row in ipairs(catalog.rows) do
        local id=row[1]
        if self.known[id] then bits=bits+2^((i-1)%4) end
        if i%4==0 or i==#catalog.rows then
            flags[#flags+1]=string.format("%x",bits)
            bits=0
        end
        if counts[id] and catalog.allowed(row,self.equipment,self.boss) then
            stock[#stock+1]=string.format("%d,%d,%d;",i,counts[id],quotes[id])
        end
    end
    return self.units,(self.equipment and "1" or "0")..(self.boss and "1" or "0")
        ..table.concat(flags)..":"..table.concat(stock)
end

function Account:Trade(op, name, n)
    local price = catalog.prices[name]
    if not price or (n ~= 1 and n ~= 10) then return "请求无效" end
    local row=catalog.rows[catalog.index[name]]
    if not catalog.allowed(row,self.equipment,self.boss) then return "该类别已关闭" end
    if n>row[4] then return "请按单件操作" end
    local inv = self.inst.components.inventory
    if op == "learn" then
        if n ~= 1 or self.known[name] then return "无法重复学习" end
    elseif op ~= "buy" and op ~= "sell" then
        return "请求无效"
    elseif not self.known[name] then
        return "请先消耗一件实物学习"
    end

    if op == "buy" then
        local cost = money.buy(price,n)
        if self.units < cost then return "能量不足" end
        local item = SpawnPrefab(name)
        if not item then return "物品不可用" end
        if not eligible(item) or (n>1 and (not item.components.stackable or item.components.stackable.maxsize<n))
            or inv:CanAcceptCount(item,n) < n then
            item:Remove()
            return "空间不足或该物品不可兑换"
        end
        if n>1 then item.components.stackable:SetStackSize(n) end
        self.units = self.units - cost
        -- GiveItem may drop leftovers. Never refund items that left our control.
        if not inv:GiveItem(item) then return "请检查背包和脚下物品" end
        return "已兑换 × "..n
    end

    local percent = self.sellPercent
    local counts, items = scan(inv, name,percent)
    if (counts[name] or 0) < n then return "主物品栏中数量不足" end
    local removed,credit = 0,0
    if op=="sell" then
        local need,expected=n,0
        for _,item in ipairs(items) do
            local value=quote(item,percent)
            if value==0 then return "剩余价值太低，未分解" end
            expected=expected+value*math.min(need,sizeOf(item))
            need=need-sizeOf(item)
            if need<=0 then break end
        end
        if self.units>money.max-expected then return "余额已达上限，未分解" end
    end
    for _, item in ipairs(items) do
        if removed == n then break end
        if item:IsValid() and inv:GetItemSlot(item) and eligible(item) then
            local stack = item.components.stackable
            local size = sizeOf(item)
            local value = quote(item,percent)
            local take = math.min(size, n - removed)
            local part
            if take == size then part = inv:RemoveItem(item, true)
            else part = stack:Get(take) end
            if part then
                removed = removed + sizeOf(part)
                credit = credit + value*sizeOf(part)
                part:Remove()
            end
        end
    end
    if removed == 0 then return "物品栏已变化" end
    if op == "learn" then
        self.known[name] = true
        return "已学习，消耗 1 件"
    end
    self.units = self.units + credit
    return string.format("已分解 × %d，获得 %s",removed,money.display(credit))
end

return Account
