require "prefabutil"
local Box=require("ee_condenser_rules")
local function ownerAccount(inst)
    local userid=inst.ee_box.owner
    if userid then
        for _,p in ipairs(AllPlayers) do
            if p.userid==userid and p:IsValid() and not p:HasTag("INLIMBO") then
                return p.components.ee_account
            end
        end
    end
end

local function work(inst)
    if inst:IsAsleep() then return end
    local account=ownerAccount(inst)
    if account then
        Box.ensurePrices()
        Box.tick(inst.ee_box,account)
    end
end

local function wake(inst)
    if not inst.ee_task then inst.ee_task=inst:DoPeriodicTask(10,work,10) end
end
local function sleep(inst)
    if inst.ee_task then inst.ee_task:Cancel() inst.ee_task=nil end
end
local function finish(inst,worker)
    local b=inst.ee_box
    if not Box.empty(b) or (b.owner and (not worker or worker.userid~=b.owner)) then
        inst.components.workable:SetWorkLeft(4)
        if worker and worker.components.talker then
            worker.components.talker:Say("仅所有者清空库存和储能后可拆除")
        end
        return
    end
    inst.components.lootdropper:DropLoot()
    inst:Remove()
end

local function save(inst,data)
    local b=inst.ee_box
    data.owner,data.target,data.units,data.paused=b.owner,b.target,b.units,b.paused
    for i=1,6 do data["slot"..i]=b.slots[i] end
end
local function load(inst,data)
    if not data then return end
    local b=inst.ee_box
    b.owner,b.target,b.units,b.paused=data.owner,data.target,data.units or 0,data.paused
    for i=1,6 do b.slots[i]=data["slot"..i] end
end

local function create()
    local inst=CreateEntity()
    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddNetwork()
    MakeObstaclePhysics(inst,.4)
    inst.AnimState:SetBank("chest")
    inst.AnimState:SetBuild("treasure_chest")
    inst.AnimState:PlayAnimation("closed")
    inst.AnimState:SetMultColour(.48,1,.88,1)
    inst:AddTag("structure")
    inst:AddTag("ee_condenser")
    inst.entity:SetPristine()
    if not TheWorld.ismastersim then return inst end
    inst.ee_box=Box.new()
    inst.OwnerAccount=ownerAccount
    inst:AddComponent("inspectable")
    inst:AddComponent("lootdropper")
    inst:AddComponent("workable")
    inst.components.workable:SetWorkAction(ACTIONS.HAMMER)
    inst.components.workable:SetWorkLeft(4)
    inst.components.workable:SetOnFinishCallback(finish)
    inst.OnSave,inst.OnLoad=save,load
    inst.OnEntitySleep,inst.OnEntityWake=sleep,wake
    wake(inst)
    return inst
end
return Prefab("ee_condenser",create,{Asset("ANIM","anim/treasure_chest.zip")}),
    MakePlacer("ee_condenser_placer","chest","treasure_chest","closed")