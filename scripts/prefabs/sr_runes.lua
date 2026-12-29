-- Optional balanced elemental charms for Shattered Realms: Campfire Astrolabe.
-- Reuses vanilla DST amulet assets so no custom .anim/.scml bundles are required.

local function make_charm(prefab_name, opts)
    local assets = {
        Asset("ANIM", "anim/" .. opts.anim_file .. ".zip"),
        Asset("ANIM", "anim/torso_amulets.zip"),
    }

    local function on_equip(inst, owner)
        if owner ~= nil and owner.AnimState ~= nil then
            owner.AnimState:OverrideSymbol("swap_body", opts.swap_build, opts.swap_symbol)
        end
        if inst.components.fueled ~= nil and inst.components.fueled.StartConsuming ~= nil then
            inst.components.fueled:StartConsuming()
        end
    end

    local function on_unequip(inst, owner)
        if owner ~= nil and owner.AnimState ~= nil then
            owner.AnimState:ClearOverrideSymbol("swap_body")
        end
        if inst.components.fueled ~= nil and inst.components.fueled.StopConsuming ~= nil then
            inst.components.fueled:StopConsuming()
        end
    end

    local function on_depleted(inst)
        inst:Remove()
    end

    local function fn()
        local inst = CreateEntity()

        inst.entity:AddTransform()
        inst.entity:AddAnimState()
        inst.entity:AddNetwork()

        if MakeInventoryPhysics ~= nil then
            MakeInventoryPhysics(inst)
        end

        if MakeInventoryFloatable ~= nil then
            MakeInventoryFloatable(inst, "med", 0.05, 0.75)
        end

        inst.AnimState:SetBank(opts.bank)
        inst.AnimState:SetBuild(opts.build)
        inst.AnimState:PlayAnimation(opts.anim)
        if opts.tint ~= nil then
            inst.AnimState:SetMultColour(opts.tint[1], opts.tint[2], opts.tint[3], 1)
        end

        inst:AddTag("sr_dst_charm")
        inst:AddTag(prefab_name)

        if inst.entity.SetPristine ~= nil then
            inst.entity:SetPristine()
        end

        if not TheWorld.ismastersim then
            return inst
        end

        inst:AddComponent("inspectable")

        inst:AddComponent("inventoryitem")
        if opts.imagename ~= nil and inst.components.inventoryitem.ChangeImageName ~= nil then
            inst.components.inventoryitem:ChangeImageName(opts.imagename)
        end

        inst:AddComponent("equippable")
        inst.components.equippable.equipslot = EQUIPSLOTS.BODY
        inst.components.equippable:SetOnEquip(on_equip)
        inst.components.equippable:SetOnUnequip(on_unequip)
        if opts.dapperness ~= nil then
            inst.components.equippable.dapperness = opts.dapperness
        end

        if opts.heat ~= nil then
            inst:AddComponent("heater")
            inst.components.heater.equippedheat = opts.heat
            if opts.cooling and inst.components.heater.SetThermics ~= nil then
                inst.components.heater:SetThermics(false, true)
            elseif inst.components.heater.SetThermics ~= nil then
                inst.components.heater:SetThermics(true, false)
            end
        end

        if opts.armor_hp ~= nil and opts.armor_abs ~= nil then
            inst:AddComponent("armor")
            if inst.components.armor.InitCondition ~= nil then
                inst.components.armor:InitCondition(opts.armor_hp, opts.armor_abs)
            end
        end

        if opts.fuel_time ~= nil then
            inst:AddComponent("fueled")
            inst.components.fueled.fueltype = (FUELTYPE and FUELTYPE.USAGE) or "USAGE"
            if inst.components.fueled.InitializeFuelLevel ~= nil then
                inst.components.fueled:InitializeFuelLevel(opts.fuel_time)
            end
            if inst.components.fueled.SetDepletedFn ~= nil then
                inst.components.fueled:SetDepletedFn(on_depleted)
            end
        end

        if MakeHauntableLaunch ~= nil then
            MakeHauntableLaunch(inst)
        end

        return inst
    end

    return Prefab(prefab_name, fn, assets)
end

local dapper_tiny = (TUNING and TUNING.DAPPERNESS_TINY) or (1 / 60)
local dapper_small = (TUNING and TUNING.DAPPERNESS_SMALL) or (1 / 30)
local total_day = (TUNING and TUNING.TOTAL_DAY_TIME) or 480

return make_charm("sr_flame_charm", {
    anim_file = "amulets",
    bank = "amulet",
    build = "amulets",
    anim = "redamulet",
    swap_build = "torso_amulets",
    swap_symbol = "redamulet",
    imagename = "amulet",
    tint = { 1.0, 0.72, 0.45 },
    heat = 18,
    cooling = false,
    dapperness = dapper_tiny * 0.5,
    fuel_time = total_day * 1.5,
}),
make_charm("sr_frost_charm", {
    anim_file = "amulets",
    bank = "amulet",
    build = "amulets",
    anim = "blueamulet",
    swap_build = "torso_amulets",
    swap_symbol = "blueamulet",
    imagename = "blueamulet",
    tint = { 0.55, 0.88, 1.0 },
    heat = -18,
    cooling = true,
    dapperness = dapper_tiny * 0.5,
    fuel_time = total_day * 1.5,
}),
make_charm("sr_wall_charm", {
    anim_file = "amulets",
    bank = "amulet",
    build = "amulets",
    anim = "purpleamulet",
    swap_build = "torso_amulets",
    swap_symbol = "purpleamulet",
    imagename = "purpleamulet",
    tint = { 0.88, 0.82, 0.65 },
    armor_hp = 200,
    armor_abs = 0.25,
    dapperness = dapper_tiny,
}),
make_charm("sr_vine_charm", {
    anim_file = "amulets",
    bank = "amulet",
    build = "amulets",
    anim = "greenamulet",
    swap_build = "torso_amulets",
    swap_symbol = "greenamulet",
    imagename = "greenamulet",
    tint = { 0.58, 0.92, 0.58 },
    dapperness = dapper_small,
    fuel_time = total_day * 2,
})
