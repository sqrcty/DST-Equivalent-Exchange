local Screen=require("widgets/screen")
local Text=require("widgets/text")
local T=require("widgets/redux/templates")
local stone=require("ee_stone_rules")
local gold,cream,jade=UICOLOURS.GOLD_SELECTED,{1,.94,.80,1},{.53,.94,.79,1}
local function title(id) return STRINGS.NAMES[id:upper()] or id end
local function at(root,child,x,y)
    root:AddChild(child)
    child:SetPosition(x,y)
    return child
end
local function label(root,x,y,size,s,colour)
    local t=at(root,Text(CHATFONT,size,s,colour or gold),x,y)
    t:SetClickable(false)
    return t
end
local function button(root,x,y,w,s,fn)
    return at(root,T.StandardButton(fn,s,{w,46}),x,y)
end

local Panel=Class(Screen,function(self,request,equipped)
    Screen._ctor(self,"EEStoneScreen")
    self.request,self.equipped=request,equipped
    self.mode,self.pair=1,1
    local root=self:AddChild(T.ScreenRoot())
    root:AddChild(T.RectangleWindow(810,564))
    label(root,-253,228,36,"贤者之石")
    self.balance=label(root,30,228,29,"EMC ...",jade)
    button(root,301,228,105,"关闭",function() TheFrontEnd:PopScreen(self) end)
    self.convert=button(root,-112,170,208,"固定配对",function() self:Select(self.pair) end)
    self.recycle=button(root,112,170,208,"范围分解",function() self:Select(0) end)
    self.nextPair=button(root,-264,112,152,"切换配对",function()
        self:Select((math.ceil(self.pair/2)%#stone.pairs)*2+1)
    end)
    self.reverse=button(root,264,112,152,"反向",function()
        self:Select(self.pair%2==1 and self.pair+1 or self.pair-1)
    end)
    self.direction=label(root,0,112,27,"",cream)
    label(root,0,61,21,"半径 "..stone.radius.." 内已学习的地面物品 · 包括其他玩家丢下的物品")
    self.rows={}
    for i=1,8 do
        self.rows[i]=label(root,i%2==1 and -170 or 170,21-31*math.floor((i-1)/2),23,"",cream)
    end
    self.prev=button(root,-167,-118,125,"上一页",function() self:Page(-1) end)
    self.next=button(root,167,-118,125,"下一页",function() self:Page(1) end)
    self.pages=label(root,0,-118,22,"")
    self.note=label(root,0,-166,25,"",jade)
    self.refresh=button(root,-112,-222,184,"刷新预览",function() self:Preview() end)
    self.confirm=button(root,112,-222,184,"确认执行",function()
        if self.token then
            local token=self.token
            self:Clear()
            self.request("stone",self.mode,token)
        end
    end)
end)

function Panel:Page(delta)
    local pages=math.max(1,math.ceil(#self.items/8))
    self.page=(self.page-1+delta)%pages+1
    for i,row in ipairs(self.rows) do
        row:SetString(self.items[(self.page-1)*8+i] or "")
    end
    self.pages:SetString(pages>1 and self.page.." / "..pages or "")
    if pages>1 then self.prev:Show() self.next:Show() else self.prev:Hide() self.next:Hide() end
end

function Panel:Clear()
    self.token,self.items,self.page=nil,{},1
    self.confirm:Disable()
    self.note:SetString("等待服务器…")
    self:Page(0)
end

function Panel:Select(mode)
    self.mode=mode
    if mode~=0 then self.pair=mode end
    self:Preview()
end

function Panel:Preview()
    self:Clear()
    if self.mode==0 then
        self.convert:Enable()
        self.recycle:Disable()
        self.nextPair:Hide()
        self.reverse:Hide()
        self.direction:SetString("按转换台卖出比例存入个人 EMC 账户")
    else
        self.convert:Disable()
        self.recycle:Enable()
        self.nextPair:Show()
        self.reverse:Show()
        local from,to=stone.direction(self.mode)
        self.direction:SetString(title(from).."  →  "..title(to).."  (1:1)")
    end
    self.request("stone",self.mode,0)
end

function Panel:Result(mode,message,token,list,balance)
    if balance then self.balance:SetString(balance) end
    if mode~=self.mode then return end
    self:Clear()
    self.note:SetString(message)
    if token==0 then return end
    for id,n in list:gmatch("(%w[%w_]*),(%d+);") do
        self.items[#self.items+1]=title(id).." × "..n
    end
    self:Page(0)
    self.token=token
    self.confirm:Enable()
end

function Panel:OnUpdate(dt)
    if TheFrontEnd:GetActiveScreen()==self and not self.equipped(ThePlayer) then TheFrontEnd:PopScreen(self) end
    return true
end

function Panel:OnControl(control,down)
    if Screen.OnControl(self,control,down) then return true end
    if not down and control==CONTROL_CANCEL then TheFrontEnd:PopScreen(self) return true end
end
return Panel