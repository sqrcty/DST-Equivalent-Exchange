local money = require("ee_money")
local Screen = require("widgets/screen")
local Widget = require("widgets/widget")
local Text = require("widgets/text")
local TextEdit = require("widgets/textedit")
local Image = require("widgets/image")
local ImageButton = require("widgets/imagebutton")
local T = require("widgets/redux/templates")
local catalog = require("ee_catalog")
local PAGE = 25
local GOLD, CREAM, JADE = UICOLOURS.GOLD_SELECTED, {1,.94,.80,1}, {.53,.94,.79,1}
local function title(id)
    return STRINGS.NAMES[id:upper()] or id
end

local function at(parent, child, x, y)
    parent:AddChild(child)
    child:SetPosition(x,y)
    return child
end

local function label(parent,x,y,size,s,colour)
    local t = at(parent,Text(CHATFONT,size,s,colour or GOLD),x,y)
    t:SetClickable(false)
    return t
end

local function rect(parent,x,y,w,h,r,g,b,a)
    local bg = at(parent,Image("images/global.xml","square.tex"),x,y)
    bg:SetSize(w,h)
    bg:SetTint(r,g,b,a)
    bg:SetClickable(false)
    return bg
end

local function button(parent,x,y,width,text,fn)
    return at(parent,T.StandardButton(fn,text,{width,48}),x,y)
end

local function visible(w,show)
    if show then w:Show() else w:Hide() end
end

local function enabled(w,ok)
    if ok then w:Enable() else w:Disable() end
end

local function seticon(image,id,size)
    if image.ee_id == id then return end
    local tex = (catalog.rows[catalog.index[id]][5] or id)..".tex"
    image:SetTexture(GetInventoryItemAtlas(tex),tex)
    image:ScaleToSize(size,size)
    image.ee_id = id
end

local Panel = Class(Screen,function(self, request, nearby)
    Screen._ctor(self,"EEExchangeScreen")
    self.nearby, self.page, self.query = nearby, 1, ""
    local root = self:AddChild(T.ScreenRoot())
    root:AddChild(T.RectangleWindow(1030,608)):SetScale(1)
    label(root,-365,251,38,"等价转换台")
    self.progress = label(root,-93,249,23,"",JADE)
    self.balance = label(root,214,251,33,"EMC …",CREAM)
    button(root,426,251,98,"关闭",function() TheFrontEnd:PopScreen(self) end)
    rect(root,0,214,933,2,.78,.62,.36,.6)

    label(root,-433,176,23,"搜索")
    rect(root,-240,176,308,40,.06,.05,.04,.9)
    self.search = at(root,TextEdit(CHATFONT,24,""),-240,176)
    self.search:SetIdleTextColour(1,.92,.7,1)
    self.search:SetEditTextColour(1,1,1,1)
    self.search:SetEditCursorColour(1,1,1,1)
    self.search:SetRegionSize(308,40)
    -- Route typing to the clicked field even when another widget is hovered.
    self.search:SetForceEdit(true)
    local onMouseButton = self.search.OnMouseButton
    self.search.OnMouseButton = function(field,button,down,x,y)
        if button == MOUSEBUTTON_LEFT and down and not field.editing then
            field:SetEditing(true)
        end
        return onMouseButton(field,button,down,x,y)
    end
    self.search:SetTextLengthLimit(32)
    self.search:EnableRegionSizeLimit(true)
    button(root,-32,176,86,"清空",function()
        self.search:SetString("")
        self.query, self.page, self.group, self.filter = "",1,1,1
        self:Refresh()
    end)

    self.cells = {}
    for i=1,PAGE do
        local x,y = -423 + ((i-1)%5)*96, 104 - math.floor((i-1)/5)*74
        local b = at(root,ImageButton("images/hud.xml","inv_slot.tex"),x,y)
        b:ForceImageSize(66,66)
        b:SetFocusScale(1.05,1.05,1.05)
        local cell = {button=b}
        self.cells[i] = cell
        cell.icon = at(b,Image(),0,2)
        cell.icon:SetClickable(false)
        cell.mark = rect(b,-21,21,10,10,.37,.96,.74,1)
        cell.badge = rect(b,14,-19,34,22,.05,.04,.03,.91)
        cell.count = label(b,14,-19,20,"",CREAM)
        cell.ring = at(b,Image("images/hud.xml","slot_select.tex"),0,0)
        cell.ring:ScaleToSize(70,70)
        cell.ring:SetClickable(false)
        b:SetOnClick(function()
            if cell.index then
                self.selected = cell.index
                self:Details()
            end
        end)
    end
    self.empty = label(root,-231,-48,27,"没有匹配的物品",CREAM)
    self.group,self.filter=1,1
    self.groupButton=button(root,-406,-264,126,"全部分类",function()
        self.group=self.group%#self.groups+1
        self.page=1
        self:Refresh()
    end)
    self.filterButton=button(root,-280,-264,116,"全部状态",function()
        self.filter=self.filter%4+1
        self.page=1
        self:Refresh()
    end)
    self.prev = button(root,-177,-264,74,"上页",function() self:Turn(-1) end)
    self.pages = label(root,-100,-264,21,"")
    self.next = button(root,-24,-264,74,"下页",function() self:Turn(1) end)

    for _,btn in ipairs({self.groupButton,self.filterButton,self.prev,self.next}) do
        btn:SetFocusScale(1.03,1.03,1.03)
    end

    rect(root,253,-10,430,411,.08,.06,.04,.55)
    local d = at(root,Widget("exchange_details"),253,0)
    self.details = d
    self.preview = at(d,Image(),-138,124)
    self.nameLabel = label(d,50,150,32,"",CREAM)
    self.stock = label(d,50,104,23,"",JADE)
    rect(d,0,53,364,1,.78,.62,.36,.55)
    self.rateLabel=label(d,-98,24,21,"首件回收")
    label(d,98,24,22,"兑换所需")
    self.value = label(d,-98,-13,27,"",JADE)
    self.price = label(d,98,-13,27,"",CREAM)
    local function trade(op,n)
        return function()
            local row = catalog.rows[self.selected]
            if row then request(op,row[1],n) end
        end
    end
    self.learn = button(d,0,-95,246,"学习此物品",trade("learn",1))
    self.hint = label(d,0,-157,21,"学习消耗 1 件，不返还能量")
    self.sell = button(d,-98,-85,175,"分解 1 件",trade("sell",1))
    self.sell10 = button(d,-98,-152,175,"分解 10 件",trade("sell",10))
    self.buy = button(d,98,-85,175,"兑换 1 件",trade("buy",1))
    self.buy10 = button(d,98,-152,175,"兑换 10 件",trade("buy",10))
    self.note = label(root,253,-256,21,"正在同步…",CREAM)
    self:Refresh()
end)

function Panel:ReceivePrices(i,count,chunk)
    self.priceParts=self.priceParts or {}
    self.priceParts[i]=chunk
    for j=1,count do if not self.priceParts[j] then return end end
    local prices={}
    for part in table.concat(self.priceParts,"",1,count):gmatch("%d+") do
        prices[#prices+1]=tonumber(part)
    end
    if #prices~=#catalog.rows then
        self.note:SetString("价格同步失败，请检查版本并重新打开")
        return
    end
    self.prices=prices
    self.priceParts=nil
    if self.pending then
        local pending=self.pending
        self.pending=nil
        self:ApplyState(unpack(pending))
    end
end

function Panel:ApplyState(units,state,message,percent)
    if not self.prices then
        self.pending={units,state,message,percent}
        return
    end
    self.units = units
    self.sellPercent = money.rate(percent)
    self.rateLabel:SetString("首件回收 · "..self.sellPercent.."%")
    self.balance:SetString(money.display(units))
    self.note:SetString(message)
    local data,learned,total=catalog.unpackState(state)
    if not data then self.note:SetString("请检查客户端和服务器版本") return end
    self.data=data
    self.progress:SetString("已学习  "..learned.." / "..total)
    self:Refresh()
end

function Panel:Details()
    for _,cell in ipairs(self.cells) do
        visible(cell.ring,cell.index and cell.index==self.selected)
    end
    visible(self.details,self.selected)
    if not self.selected then return end
    local id,_,group,limit = unpack(catalog.rows[self.selected])
    local price=self.prices[self.selected]
    local data = self.data[self.selected]
    seticon(self.preview,id,108)
    self.nameLabel:SetTruncatedString(title(id),270,nil,true)
    self.stock:SetString((data.known and "已学习" or "未学习").."    持有 "..data.count)
    self.value:SetString(money.display(data.quote or money.sell(price,self.sellPercent)))
    self.price:SetString(price.." EMC")
    visible(self.learn,not data.known)
    visible(self.hint,not data.known)
    enabled(self.learn,data.count>0)
    for _,b in ipairs({self.sell,self.sell10,self.buy,self.buy10}) do
        visible(b,data.known)
    end
    enabled(self.sell,data.count>=1)
    visible(self.sell10,data.known and limit>=10)
    visible(self.buy10,data.known and limit>=10)
    enabled(self.sell10,data.count>=10)
    enabled(self.buy,self.units>=money.buy(price,1))
    enabled(self.buy10,self.units>=money.buy(price,10))
end

function Panel:Turn(step)
    self.page = (self.page-1+step)%self.total+1
    self:Refresh()
end

function Panel:Refresh()
    local list,available = {},{}
    local group=self.groups and self.groups[self.group] or "全部分类"
    local filters={"全部状态","已学习","未学习","已持有"}
    for i,v in ipairs(catalog.rows) do
        local d=self.data and self.data[i]
        if d then available[v[3]]=true end
        if d and (self.group==1 or v[3]==group)
            and (self.filter==1 or self.filter==2 and d.known or self.filter==3 and not d.known
                 or self.filter==4 and d.count>0)
            and (title(v[1]):lower():find(self.query,1,true)
            or v[1]:find(self.query,1,true)) then list[#list+1] = i end
    end
    self.groups={"全部分类"}
    for _,g in ipairs(catalog.groups) do
        if available[g] then self.groups[#self.groups+1]=g end
    end
    self.groupButton:SetText(group)
    self.filterButton:SetText(filters[self.filter])
    self.total = math.max(1,math.ceil(#list/PAGE))
    self.page = math.min(self.page,self.total)
    visible(self.prev,self.total>1)
    visible(self.next,self.total>1)
    visible(self.empty,self.data and #list==0)
    self.pages:SetString(self.page.." / "..self.total)
    local keep,firstHeld
    for i,cell in ipairs(self.cells) do
        local index = list[(self.page-1)*PAGE+i]
        cell.index = index
        visible(cell.button,index)
        if index then
            local id = catalog.rows[index][1]
            local data = self.data[index]
            if index==self.selected then keep=index end
            if data.count>0 and not firstHeld then firstHeld=index end
            seticon(cell.icon,id,55)
            if cell.id~=id then
                cell.button:SetHoverText(title(id))
                cell.id=id
            end
            visible(cell.mark,data.known)
            visible(cell.badge,data.count>0)
            cell.count:SetString(data.count>0 and (data.count>999 and "999+" or tostring(data.count)) or "")
        end
    end
    self.selected = keep or firstHeld or self.cells[1].index
    self:Details()
end

-- Blink the native caret so cursor position and IME input stay in sync.
function Panel:UpdateCaret(dt,text)
    local editing = self.search.editing
    if not editing and self.caretTime == nil then return end
    if not editing then
        self.caretTime, self.caretText = nil,nil
    elseif self.caretText ~= text then
        self.caretTime, self.caretText = 0,text
    else
        self.caretTime = (self.caretTime + dt) % 1
    end
    local show = self.caretTime ~= nil and self.caretTime < .5
    if show ~= self.caretShown then
        self.search.inst.TextWidget:ShowEditCursor(show)
        self.caretShown = show
    end
end

function Panel:OnUpdate(dt)
    if TheFrontEnd:GetActiveScreen() == self then
        self.elapsed = (self.elapsed or 0)+dt
        if self.elapsed > .25 then
            self.elapsed = 0
            if not self.nearby(ThePlayer) then TheFrontEnd:PopScreen(self) return end
        end
        local text = self.search:GetString()
        self:UpdateCaret(dt,text)
        local query = text:lower()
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
