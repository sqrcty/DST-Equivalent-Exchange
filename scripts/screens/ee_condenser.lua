local Screen=require("widgets/screen")
local Text=require("widgets/text")
local Image=require("widgets/image")
local ImageButton=require("widgets/imagebutton")
local T=require("widgets/redux/templates")
local Box=require("ee_condenser_rules")
local cream,jade={1,.94,.80,1},{.53,.94,.79,1}
local function name(id) return STRINGS.NAMES[id:upper()] or id end
local function at(root,w,x,y)
    root:AddChild(w)
    w:SetPosition(x,y)
    return w
end
local function label(root,x,y,size,s,colour)
    local w=at(root,Text(CHATFONT,size,s,colour or UICOLOURS.GOLD_SELECTED),x,y)
    w:SetClickable(false)
    return w
end
local function button(root,x,y,w,s,fn)
    return at(root,T.StandardButton(fn,s,{w,46}),x,y)
end
local function enable(w,on)
    if on then w:Enable() else w:Disable() end
end
local function cell(root,x,y,fn)
    local b=at(root,ImageButton("images/hud.xml","inv_slot.tex"),x,y)
    b:ForceImageSize(74,74)
    b:SetFocusScale(1.05,1.05,1.05)
    b:SetOnClick(fn)
    local icon=at(b,Image(),0,2)
    icon:SetClickable(false)
    icon:Hide()
    return {button=b,icon=icon}
end
local function icon(c,id)
    if c.id==id then return end
    c.id=id
    if id then
        local tex=id..".tex"
        c.icon:SetTexture(GetInventoryItemAtlas(tex),tex)
        c.icon:ScaleToSize(57,57)
        c.icon:Show()
    else c.icon:Hide() end
end

local Panel=Class(Screen,function(self,send,valid,x,z)
    Screen._ctor(self,"EEBoxScreen")
    self.x,self.z,self.send,self.valid=x,z,send,valid
    self.materials,self.slots,self.selected={},{},1
    local root=self:AddChild(T.ScreenRoot())
    root:AddChild(T.RectangleWindow(1030,610))
    label(root,-355,252,36,"物质凝聚箱")
    self.role=label(root,-120,252,24,"",jade)
    self.wallet=label(root,144,252,24,"",cream)
    button(root,417,252,110,"关闭",function() TheFrontEnd:PopScreen(self) end)
    self.energy=label(root,-258,194,26,"",jade)
    self.target=label(root,98,194,26,"",cream)
    self.status=label(root,332,194,22,"")
    label(root,-214,141,23,"选择材料 · 灰色表示尚未学习")
    label(root,237,141,23,"输入格 · 点击取回整格")
    for i,id in ipairs(Box.ids) do
        local c=cell(root,-422+83*((i-1)%6),79-86*math.floor((i-1)/6),function()
            self.selected=i
            self:Selection()
        end)
        icon(c,id)
        c.button:SetHoverText(name(id))
        c.ring=at(c.button,Image("images/hud.xml","slot_select.tex"),0,0)
        c.ring:ScaleToSize(78,78)
        c.ring:SetClickable(false)
        c.ring:Hide()
        self.materials[i]=c
    end
    for i=1,6 do
        local xx=i<=4 and 87+100*(i-1) or 187+100*(i-5)
        local yy=i<=4 and 79 or -84
        local c=cell(root,xx,yy,function()
            local id=self.slots[i].id
            if id then send("take",id,i) end
        end)
        c.count=label(root,xx,yy-51,20,"",cream)
        self.slots[i]=c
    end
    label(root,237,-17,23,"输出格 · 点击领取整格")
    self.choice=label(root,-214,-81,26,"",jade)
    local function choose(action,n)
        return function() send(action,Box.ids[self.selected],n) end
    end
    self.set=button(root,-385,-139,160,"设为目标",choose("target"))
    self.one=button(root,-214,-139,156,"投入 1",choose("put",1))
    self.ten=button(root,-43,-139,156,"投入 10",choose("put",10))
    self.note=label(root,0,-195,22,"正在读取设备…",cream)
    self.rate=label(root,-220,-250,20,"每 10 秒处理一次")
    self.pause=button(root,125,-250,153,"暂停",function() send("pause") end)
    self.drain=button(root,333,-250,238,"取出全部储能",function() send("drain") end)
end)

function Panel:Selection()
    for i,c in ipairs(self.materials) do
        if i==self.selected then c.ring:Show() else c.ring:Hide() end
    end
    local id=Box.ids[self.selected]
    self.choice:SetString("已选  "..name(id))
    local learned=self.flags and self.flags:sub(self.selected,self.selected)=="1"
    enable(self.set,learned and self.access~="仅查看")
    local canPut=learned and self.access=="所有者" and id~=self.output
    enable(self.one,canPut)
    enable(self.ten,canPut)
end

function Panel:Result(msg,role,target,energy,wallet,status,rows,flags,paused,sell,efficiency)
    if sell and efficiency then
        local bp=sell*efficiency
        local percent=string.format("%d.%02d",(bp-bp%100)/100,bp%100):gsub("0+$",""):gsub("%.$","")
        self.rate:SetString("每 10 秒 · 卖出 "..sell.."% × 效率 "..efficiency.."% = 实际 "..percent.."%")
    end
    self.flags,self.access,self.output=flags,role,target
    self.role:SetString(role)
    self.wallet:SetString("个人  "..wallet)
    self.energy:SetString("储能  "..energy.." / 256 EMC")
    self.target:SetString("目标  "..(target~="" and name(target) or "未设置"))
    self.status:SetString(status)
    if msg~="" or not self.initialized then
        self.note:SetString(msg~="" and msg or (role=="未认领" and "首次设置目标将成为所有者" or "仅使用主动投入的材料"))
    end
    self.initialized=true
    for i,c in ipairs(self.materials) do
        local tint=flags:sub(i,i)=="1" and 1 or .35
        c.icon:SetTint(tint,tint,tint,1)
    end
    self:Selection()
    local stock={}
    for i,id,n in rows:gmatch("(%d),([%w_]+),(%d+);") do stock[tonumber(i)]={id=id,n=n} end
    for i,c in ipairs(self.slots) do
        local s=stock[i]
        icon(c,s and s.id)
        c.count:SetString(s and "× "..s.n or "")
        if c.lastHover~=c.id then
            c.button:SetHoverText(s and name(s.id) or "空")
            c.lastHover=c.id
        end
        enable(c.button,s and role=="所有者")
    end
    self.pause:SetText(paused and "恢复" or "暂停")
    enable(self.pause,role=="所有者")
    enable(self.drain,role=="所有者")
end

function Panel:OnUpdate(dt)
    if TheFrontEnd:GetActiveScreen()~=self then return true end
    self.elapsed=(self.elapsed or 0)+dt
    if self.elapsed>=.5 then
        self.elapsed=0
        if not self.valid() then TheFrontEnd:PopScreen(self) return end
        self.poll=((self.poll or 0)+1)%4
        if self.poll==0 then self.send("view") end
    end
    return true
end
function Panel:OnControl(control,down)
    if Screen.OnControl(self,control,down) then return true end
    if not down and control==CONTROL_CANCEL then TheFrontEnd:PopScreen(self) return true end
end
return Panel