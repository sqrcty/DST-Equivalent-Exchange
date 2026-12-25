local catalog = require("ee_catalog")
local Account = Class(function(self, inst)
    self.inst = inst
    self.units = 0
    self.known = {}
end)

function Account:OnSave()
    return {units=self.units, known=self.known}
end

function Account:OnLoad(data)
    if data then
        self.units = math.max(0, math.floor(data.units or 0))
        self.known = data.known or {}
    end
end

local function eligible(item)
    local c = item.components
    return catalog.prices[item.prefab] and c.stackable and c.inventoryitem
        and not (c.inventoryitem.islockedinslot or c.perishable or c.finiteuses
            or c.container or c.equippable or item.skinname or item:HasTag("burning"))
end

-- Read only main inventory slots. Never consume from a chest or another player.
local function scan(inv, name)
    local counts, items = {}, {}
    for i=1,inv:GetNumSlots() do
        local item = inv:GetItemInSlot(i)
        if item and eligible(item) then
            local id = item.prefab
            counts[id] = (counts[id] or 0) + item.components.stackable:StackSize()
            if name == id then items[#items+1] = item end
        end
    end
    return counts, items
end

function Account:Snapshot()
    local counts = scan(self.inst.components.inventory)
    local out = {}
    for i,row in ipairs(catalog.rows) do
        local name = row[1]
        out[i] = (self.known[name] and "+" or "-")..(counts[name] or 0)
    end
    return self.units, table.concat(out,",")
end

function Account:Trade(op, name, n)
    local price = catalog.prices[name]
    if not price or (n ~= 1 and n ~= 10) then return "请求无效" end
    local inv = self.inst.components.inventory
    if op == "learn" then
        if n ~= 1 or self.known[name] then return "无法重复学习" end
    elseif op ~= "buy" and op ~= "sell" then
        return "请求无效"
    elseif not self.known[name] then
        return "请先消耗一件实物学习"
    end

    if op == "buy" then
        local cost = price * 5 * n
        if self.units < cost then return "能量不足" end
        local item = SpawnPrefab(name)
        if not item then return "物品不可用" end
        if not eligible(item) or item.components.stackable.maxsize < n
            or inv:CanAcceptCount(item,n) < n then
            item:Remove()
            return "空间不足或该物品不可兑换"
        end
        item.components.stackable:SetStackSize(n)
        self.units = self.units - cost
        -- GiveItem may drop leftovers. Never refund items that left our control.
        if not inv:GiveItem(item) then return "请检查背包和脚下物品" end
        return "已兑换 × "..n
    end

    local counts, items = scan(inv, name)
    if (counts[name] or 0) < n then return "主物品栏中数量不足" end
    local removed = 0
    for _, item in ipairs(items) do
        if removed == n then break end
        if item:IsValid() and inv:GetItemSlot(item) and eligible(item) then
            local stack = item.components.stackable
            local size = stack:StackSize()
            local take = math.min(size, n - removed)
            local part
            if take == size then part = inv:RemoveItem(item, true)
            else part = stack:Get(take) end
            if part then
                removed = removed + part.components.stackable:StackSize()
                part:Remove()
            end
        end
    end
    if removed == 0 then return "物品栏已变化" end
    if op == "learn" then
        self.known[name] = true
        return "已学习，消耗 1 件"
    end
    self.units = self.units + price * 4 * removed
    return "已分解 × "..removed
end

return Account
