local Screen = require("widgets/screen")
local Text = require("widgets/text")
local TextEdit = require("widgets/textedit")
local Image = require("widgets/image")
local T = require("widgets/redux/templates")
local catalog = require("ee_catalog")
local function title(id)
    return STRINGS.NAMES[id:upper()] or id
end

local Panel = Class(Screen,function(self, request, nearby)
    Screen._ctor(self,"EEExchangeScreen")
    self.nearby, self.page, self.query = nearby, 1, ""
    local root = self:AddChild(T.ScreenRoot())
    root:AddChild(T.RectangleWindow(990,540)):SetScale(1)
    local function label(x,y,size,s)
        local t = root:AddChild(Text(CHATFONT,size,s,UICOLOURS.GOLD_SELECTED))
        t:SetPosition(x,y)
        return t
    end
    local function button(x,y,width,text,fn)
        local b = root:AddChild(T.StandardButton(fn,text,{width,46}))
        b:SetPosition(x,y)
        return b
    end
    label(-347,208,36,"等价转换台")
    self.balance = label(-55,208,28,"EMC …")
    label(133,208,24,"搜索")
    local box = root:AddChild(Image("images/global.xml","square.tex"))
    box:SetSize(194,40)
    box:SetTint(.06,.05,.04,.9)
    box:SetPosition(272,208)
    self.search = root:AddChild(TextEdit(CHATFONT,24,""))
    self.search:SetIdleTextColour(1,.92,.7,1)
    self.search:SetEditTextColour(1,1,1,1)
    self.search:SetRegionSize(188,40)
    self.search:SetTextLengthLimit(32)
    self.search:SetPosition(272,208)
    button(430,208,80,"关闭",function() TheFrontEnd:PopScreen(self) end)
    label(-342,148,24,"材料 / 持有")
    label(-135,148,24,"回收 / 兑换")
    label(72,148,24,"学习或分解")
    label(331,148,24,"兑换")
    self.lines = {}
    for i=1,5 do
        local y = 100-(i-1)*55
        local row = {name=label(-342,y,23,""),price=label(-135,y,23,"")}
        local function action(op,n)
            return function()
                if row.id then request(op or (row.known and "sell" or "learn"),row.id,n) end
            end
        end
        row.first = button(13,y,114,"学习 1",action(nil,1))
        row.sell = button(135,y,114,"分解 10",action("sell",10))
        row.buy = button(270,y,110,"兑换 1",action("buy",1))
        row.ten = button(392,y,110,"兑换 10",action("buy",10))
        self.lines[i] = row
    end
    button(-180,-174,125,"上一页",function() self:Turn(-1) end)
    self.pages = label(0,-174,23,"")
    button(180,-174,125,"下一页",function() self:Turn(1) end)
    self.note = label(0,-225,23,"正在同步…")
    self:Refresh()
end)

function Panel:ApplyState(units,state,message)
    self.balance:SetString(string.format("%.1f EMC",units/5))
    self.note:SetString(message)
    self.data = {}
    for sign,count in state:gmatch("([+-])(%d+)") do
        self.data[#self.data+1] = {known=sign=="+",count=count}
    end
    self:Refresh()
end

function Panel:Turn(step)
    self.page = (self.page-1+step)%self.total+1
    self:Refresh()
end

function Panel:Refresh()
    local list = {}
    for i,v in ipairs(catalog.rows) do
        if self.data and self.data[i] and (title(v[1]):lower():find(self.query,1,true)
            or v[1]:find(self.query,1,true)) then list[#list+1] = i end
    end
    self.total = math.max(1,math.ceil(#list/5))
    self.pages:SetString(#list==0 and "暂无结果" or self.page.." / "..self.total)
    for i,row in ipairs(self.lines) do
        local index = list[(self.page-1)*5+i]
        local entry = catalog.rows[index]
        row.id = entry and entry[1]
        for _,k in ipairs({"name","price","first","sell","buy","ten"}) do
            if entry then row[k]:Show() else row[k]:Hide() end
        end
        if entry then
            local data = self.data[index]
            row.known = data.known
            row.name:SetString(title(row.id).." × "..data.count)
            row.price:SetString(string.format("%.1f / %d",entry[2]*.8,entry[2]))
            row.first:SetText(row.known and "分解 1" or "学习 1")
            if not row.known then
                row.sell:Hide()
                row.buy:Hide()
                row.ten:Hide()
            end
        end
    end
end

function Panel:OnUpdate(dt)
    if TheFrontEnd:GetActiveScreen() == self then
        self.elapsed = (self.elapsed or 0)+dt
        if self.elapsed > .25 then
            self.elapsed = 0
            if not self.nearby(ThePlayer) then TheFrontEnd:PopScreen(self) return end
        end
        local query = self.search:GetString():lower()
        if query ~= self.query then
            self.query, self.page = query, 1
            self:Refresh()
        end
    end
    return true
end

function Panel:OnControl(control,down)
    if Screen.OnControl(self,control,down) then return true end
    if not down and control == CONTROL_CANCEL then TheFrontEnd:PopScreen(self) return true end
end
return Panel
