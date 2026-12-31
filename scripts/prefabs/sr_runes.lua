-- Craftable Elemental Runes & Portable Campfire Astrolabe for sr-dst v1.0.0.
-- Uses bespoke compiled KTEX inventory art (images/inventoryimages/sr_runes.xml/.tex)
-- with vanilla DST ground/body animation bundles for full compatibility.

local RUNE_ATLAS = "images/inventoryimages/sr_runes.xml"
local RUNE_TEX = "images/inventoryimages/sr_runes.tex"

local function bind_custom_inventory_icon(inst, icon_no_ext)
    local inv = inst.components.inventoryitem
    if inv == nil then
        return
    end
    inv.atlasname = RUNE_ATLAS
    -- DST inventoryitem.imagename / ChangeImageName MUST omit ".tex".
    inv.imagename = icon_no_ext
    if type(inv.ChangeImageName) == "function" then
        inv:ChangeImageName(icon_no_ext)
    end
end

local function make_rune_prefab(prefab_name, opts)
    local assets = {
        Asset("ATLAS", RUNE_ATLAS),
        Asset("IMAGE", RUNE_TEX),
        Asset("ANIM", "anim/" .. opts.anim_file .. ".zip"),
        Asset("ANIM", "anim/torso_amulets.zip"),
    }

    local function on_equip(inst, owner)
        if owner ~= nil and owner.AnimState ~= nil then
            owner.AnimState:OverrideSymbol("swap_body", opts.swap_build, opts.swap_symbol)
        end
        if inst.components.fueled ~= nil and type(inst.components.fueled.StartConsuming) == "function" then
            inst.components.fueled:StartConsuming()
        end
    end

    local function on_unequip(inst, owner)
        if owner ~= nil and owner.AnimState ~= nil then
            owner.AnimState:ClearOverrideSymbol("swap_body")
        end
        if inst.components.fueled ~= nil and type(inst.components.fueled.StopConsuming) == "function" then
            inst.components.fueled:StopConsuming()
        end
    end

    local function on_depleted(inst)
        inst:Remove()
    end

    local function on_use_astrolabe(inst, doer)
        if inst.components.useableitem ~= nil and type(inst.components.useableitem.StopUsingItem) == "function" then
            inst.components.useableitem:StopUsingItem()
        end
        local owner = doer
        if owner == nil and inst.components.inventoryitem ~= nil then
            if type(inst.components.inventoryitem.GetGrandOwner) == "function" then
                owner = inst.components.inventoryitem:GetGrandOwner()
            else
                owner = inst.components.inventoryitem.owner
            end
        end
        if owner ~= nil and type(owner.userid) == "string" and #owner.userid > 0
            and type(SendModRPCToClient) == "function" and type(GetClientModRPC) == "function"
        then
            local rpc = GetClientModRPC("sr_dst", "open_board")
            if rpc ~= nil then
                SendModRPCToClient(rpc, owner.userid)
            end
        elseif owner ~= nil and owner == ThePlayer and type(SR_DST_OpenBoard) == "function" then
            SR_DST_OpenBoard()
        end
        return true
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

        inst:AddTag("sr_dst_rune")
        inst:AddTag(prefab_name)
        if opts.is_astrolabe then
            inst:AddTag("sr_dst_astrolabe")
            inst:AddTag("sr_astrolabe_usable")
        end

        if inst.entity.SetPristine ~= nil then
            inst.entity:SetPristine()
        end

        if not TheWorld.ismastersim then
            return inst
        end

        inst:AddComponent("inspectable")

        inst:AddComponent("inventoryitem")
        bind_custom_inventory_icon(inst, opts.icon_name)

        inst:AddComponent("equippable")
        inst.components.equippable.equipslot = EQUIPSLOTS.BODY
        inst.components.equippable:SetOnEquip(on_equip)
        inst.components.equippable:SetOnUnequip(on_unequip)
        if opts.dapperness ~= nil then
            inst.components.equippable.dapperness = opts.dapperness
        end
        if opts.walkspeedmult ~= nil then
            inst.components.equippable.walkspeedmult = opts.walkspeedmult
        end

        if opts.is_astrolabe then
            inst._sr_open_board = on_use_astrolabe
            inst:AddComponent("useableitem")
            if type(inst.components.useableitem.SetOnUseFn) == "function" then
                inst.components.useableitem:SetOnUseFn(function(item_inst)
                    on_use_astrolabe(item_inst, nil)
                    -- Return false so DST UseableItem:StartUsingItem keeps self.inuse = false.
                    return false
                end)
            end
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

return make_rune_prefab("sr_flame_rune", {
    anim_file = "amulets",
    bank = "amulet",
    build = "amulets",
    anim = "redamulet",
    swap_build = "torso_amulets",
    swap_symbol = "redamulet",
    icon_name = "sr_flame_rune",
    tint = { 1.0, 0.72, 0.45 },
    heat = 18,
    cooling = false,
    dapperness = dapper_tiny * 0.5,
    fuel_time = total_day * 1.5,
}),
make_rune_prefab("sr_frost_rune", {
    anim_file = "amulets",
    bank = "amulet",
    build = "amulets",
    anim = "blueamulet",
    swap_build = "torso_amulets",
    swap_symbol = "blueamulet",
    icon_name = "sr_frost_rune",
    tint = { 0.55, 0.88, 1.0 },
    heat = -18,
    cooling = true,
    dapperness = dapper_tiny * 0.5,
    fuel_time = total_day * 1.5,
}),
make_rune_prefab("sr_vine_rune", {
    anim_file = "amulets",
    bank = "amulet",
    build = "amulets",
    anim = "greenamulet",
    swap_build = "torso_amulets",
    swap_symbol = "greenamulet",
    icon_name = "sr_vine_rune",
    tint = { 0.58, 0.92, 0.58 },
    dapperness = dapper_small,
    fuel_time = total_day * 2,
}),
make_rune_prefab("sr_rift_rune", {
    anim_file = "amulets",
    bank = "amulet",
    build = "amulets",
    anim = "purpleamulet",
    swap_build = "torso_amulets",
    swap_symbol = "purpleamulet",
    icon_name = "sr_rift_rune",
    tint = { 0.78, 0.62, 1.0 },
    armor_hp = 220,
    armor_abs = 0.25,
    walkspeedmult = 1.06,
    dapperness = dapper_tiny,
}),
make_rune_prefab("sr_campfire_astrolabe", {
    anim_file = "amulets",
    bank = "amulet",
    build = "amulets",
    anim = "yellowamulet",
    swap_build = "torso_amulets",
    swap_symbol = "yellowamulet",
    icon_name = "sr_campfire_astrolabe",
    tint = { 0.96, 0.84, 0.54 },
    dapperness = dapper_tiny * 0.5,
    is_astrolabe = true,
})
