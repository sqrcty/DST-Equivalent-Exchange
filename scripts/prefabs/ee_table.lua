require "prefabutil"
local function create()
    local inst = CreateEntity()
    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddNetwork()
    MakeObstaclePhysics(inst, .4)
    inst.AnimState:SetBank("researchlab")
    inst.AnimState:SetBuild("researchlab")
    inst.AnimState:PlayAnimation("idle", true)
    inst.AnimState:SetMultColour(.55, .95, 1, 1)
    inst:AddTag("structure")
    inst:AddTag("ee_station")
    inst.entity:SetPristine()
    if not TheWorld.ismastersim then return inst end
    inst:AddComponent("inspectable")
    inst:AddComponent("lootdropper")
    inst:AddComponent("workable")
    inst.components.workable:SetWorkAction(ACTIONS.HAMMER)
    inst.components.workable:SetWorkLeft(4)
    inst.components.workable:SetOnFinishCallback(function(obj)
        obj.components.lootdropper:DropLoot()
        obj:Remove()
    end)
    MakeHauntableWork(inst)
    return inst
end
return Prefab("ee_table", create, {Asset("ANIM","anim/researchlab.zip")}),
    MakePlacer("ee_table_placer", "researchlab", "researchlab", "idle")
