local assets = {
    Asset("ANIM","anim/gems.zip"),
    Asset("ANIM","anim/swap_staffs.zip"),
}

local function equip(inst,owner)
    owner.AnimState:OverrideSymbol("swap_object","swap_staffs","swap_redstaff")
    owner.AnimState:Show("ARM_carry")
    owner.AnimState:Hide("ARM_normal")
end

local function unequip(inst,owner)
    owner.AnimState:Hide("ARM_carry")
    owner.AnimState:Show("ARM_normal")
end

local function make()
    local inst=CreateEntity()
    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddNetwork()
    MakeInventoryPhysics(inst)
    inst.AnimState:SetBank("gems")
    inst.AnimState:SetBuild("gems")
    inst.AnimState:PlayAnimation("redgem_idle",true)
    inst.AnimState:SetScale(1.4,1.4,1.4)
    MakeInventoryFloatable(inst,"small",.1,.8)
    inst.entity:SetPristine()
    if not TheWorld.ismastersim then return inst end
    inst:AddComponent("inspectable")
    inst:AddComponent("inventoryitem")
    inst.components.inventoryitem:ChangeImageName("redgem")
    inst:AddComponent("equippable")
    inst.components.equippable.equipslot=EQUIPSLOTS.HANDS
    inst.components.equippable:SetOnEquip(equip)
    inst.components.equippable:SetOnUnequip(unequip)
    return inst
end

return Prefab("ee_stone",make,assets)