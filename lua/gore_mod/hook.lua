include("gore_mod/zippy_gaps.lua")
include("gore_mod/custom_list_caps.lua")

function goremod_CaptureBoneBlood(ragdoll, boneName)
    if not IsValid(ragdoll) or not isstring(boneName) then return end
    local bone = ragdoll:LookupBone(boneName)
    if not bone or bone < 0 or bone > 1023 then return end
    local anchor = ragdoll:GetBoneParent(bone)
    -- Bone zero is a valid stump parent. Never fall back to the removed bone.
    for _ = 1, ragdoll:GetBoneCount() do
        if not anchor or anchor < 0 then return end
        local scale = ragdoll:GetManipulateBoneScale(anchor)
        if scale:LengthSqr() > 0 then break end
        anchor = ragdoll:GetBoneParent(anchor)
    end
    if not anchor or anchor < 0 or anchor > 1023 or ragdoll:GetManipulateBoneScale(anchor):LengthSqr() == 0 then return end
    local position = ragdoll:GetBonePosition(bone)
    local parentPosition, parentAngles = ragdoll:GetBonePosition(anchor)
    if not position or not parentPosition or not parentAngles then return end
    local direction = position - parentPosition
    if direction:LengthSqr() < 0.01 then direction = parentAngles:Forward() end
    direction:Normalize()
    local offset, angles = WorldToLocal(position, direction:Angle(), parentPosition, parentAngles)
    return {bone = bone, anchor = anchor, position = Vector(position.x, position.y, position.z),
        offset = offset, direction = angles:Forward()}
end

local function gore_mod_sigma_children_gib(ragdoll,bone_name)
    local bone = ragdoll:LookupBone(bone_name)
    if not bone then return end
    local sigma = ragdoll:GetChildBones(bone)
    for k, v in pairs(sigma) do --no more shit code
        for _,child in ipairs( ragdoll:GetChildren() ) do
            if child.bonename_parent == ragdoll:GetBoneName(v) then
                child:Remove()
            end
        end
        gore_mod_sigma_children_gib(ragdoll,ragdoll:GetBoneName(v))
    end
end
hook.Add( "noob_gore_gap", "do gib gap", function(ragdoll,model,bone_name)
    if GetConVar("goremod_ragdoll_has_gap_models"):GetBool() then
        if not goremod_model_gap_blacklist[model] and not ragdoll.nogap
            and GetConVar("goremod_gap_variation"):GetInt() == 2
            and goremod_CreateCustomListCap(ragdoll, bone_name, false) then
            gore_mod_sigma_children_gib(ragdoll, bone_name)
            return
        end
        if not goremod_model_gap_blacklist[model] and not ragdoll.nogap
            and goremod_CreateZippyGap(ragdoll, bone_name, false) then
            gore_mod_sigma_children_gib(ragdoll, bone_name)
            return
        end
        if !ragdoll.aids then ragdoll.aids = {} end

        local model = ragdoll:GetModel()
        local capScale = Vector(1, 1, 1)
        local localAng = Angle(0, 0, 0)
        local offset = Vector(0,0,0)

        if bone_name_togap[bone_name] and not goremod_model_gap_blacklist[model] and not ragdoll.nogap then

            local bone_id = ragdoll:LookupBone(bone_name) --get bone id from bone name
            if not bone_id then return end
            local bone_parent = ragdoll:GetBoneParent(bone_id)
            if bone_parent < 0 then return end
            local bonepos,bone_rotation = ragdoll:GetBonePosition(bone_parent)

            local gib_data = bone_name_togap[bone_name]
            if gib_data.bonemerge == true then 
                gore_mod_bonemerge_prop(ragdoll,gib_data.model,bone_name)
                gore_mod_sigma_children_gib(ragdoll,bone_name)
            else
                offset = gib_data.offset
                local gap = ents.Create("prop_dynamic")
                local lpos, lang = WorldToLocal(bonepos,bone_rotation, ragdoll:GetBonePosition(bone_parent))

                if gib_data.fem_offset then
                    local lower = string.lower(model)
                    if string.find(string.lower(model), "female") then
                        offset = gib_data.fem_offset
                    end
                end

 
                if not IsValid(gap) then return end
                gap:SetModel(gib_data.model)               
                gap:Spawn()
                gap:SetNotSolid(true)
                gap:DrawShadow(false)

                gap:ManipulateBoneScale(0, gib_data.capScale) --gap scale
                gap:FollowBone(ragdoll, bone_parent)

                gap:SetLocalAngles(gib_data.localAng)
                gap:SetLocalPos(lpos + offset)
                gap.bonename_parent = bone_name
                ragdoll:DeleteOnRemove(gap)
                gap.is_gap = true 
                goremod_ApplyGapBloodMaterial(gap, ragdoll)
                gore_mod_sigma_children_gib(ragdoll,bone_name)
            end
        end
    end
end )
hook.Add( "noob_gore_gap_limb", "do gib gap limb", function(ragdoll,model,bone_name)
    if GetConVar("goremod_ragdoll_has_gap_models"):GetBool() then
        if not goremod_model_gap_blacklist[model] and not ragdoll.nogap
            and GetConVar("goremod_gap_variation"):GetInt() == 2
            and goremod_CreateCustomListCap(ragdoll, bone_name, true) then return end
        if not goremod_model_gap_blacklist[model] and not ragdoll.nogap
            and goremod_CreateZippyGap(ragdoll, bone_name, true) then return end
        if not goremod_model_gap_blacklist[model] and not ragdoll.nogap and bone_name_togaplimb[bone_name] then
            gore_mod_bonemerge_prop(ragdoll,bone_name_togaplimb[bone_name],bone_name)
        end
    end
end )
hook.Add( "noob_gore_make_limb_blood", "do limb_blood", function(ragdoll,bone_name,attachment,damage)
    if not GetConVar("goremod_blood"):GetBool() or not IsValid(ragdoll) then return end
    if goremod_ShouldSuppressBlood(ragdoll, damage) then return end
    attachment = attachment or goremod_CaptureBoneBlood(ragdoll, bone_name)
    if not attachment then return end
    local yellow = ragdoll.goremod_bloodColor_is_YELLOW == true
        or (ragdoll.GetBloodColor and ragdoll:GetBloodColor() == BLOOD_COLOR_YELLOW)
    -- Track an existing entity/bone, rather than networking a hidden prop for
    -- each wound. The client transforms the saved offset every emission.
    local effectdata = EffectData()
    effectdata:SetEntity(ragdoll)
    effectdata:SetFlags(yellow and 129 or 128)
    effectdata:SetDamageType(ragdoll:EntIndex()) -- Explicit source ID for delayed client entity arrival.
    effectdata:SetMagnitude(attachment.anchor)
    effectdata:SetRadius(attachment.bone)
    effectdata:SetOrigin(attachment.position)
    effectdata:SetStart(attachment.offset)
    effectdata:SetNormal(attachment.direction)
    util.Effect("goremod_blood_spray", effectdata, true, true)
end )
hook.Add( "noob_gore_make_gore_sound", "do gib gap limb", function(ragdoll,bone_name)
    ragdoll:EmitSound("goremod_gib_sound")
end )
local gibPacks = {
    [1] = include("gore_mod/fallout_gibs.lua"),
    [2] = include("gore_mod/zippy_gibs.lua")
}
local function GibValue(value, default, integer)
    if istable(value) then
        return integer and math.random(value[1], value[2]) or math.Rand(value[1], value[2])
    end
    return value or default
end

-- Return false when the pack has no usable models so the original list can run.
local function SpawnPackGibs(ragdoll, boneName, boneID, damage)
    local cv = GetConVar("goremod_gib_variation")
    local pack = cv and gibPacks[cv:GetInt()]
    -- Explicit built-in variations take priority over an active editor list.
    -- Original mode keeps the custom-list override available.
    local custom
    if not pack then custom = hook.Run("LambdaGore_GetGibDefinition", ragdoll, boneName) end
    if not custom and not pack then return false end
    local definition = custom or pack.bones[boneName]
    local spawned = false
    local position, angles = ragdoll:GetBonePosition(boneID)
    if not position then return false end
    for _, gib in ipairs(definition and definition.gibs or {}) do
        if file.Exists(gib.model, "GAME") then
            for _ = 1, math.Clamp(GibValue(gib.count, 1, true), 0, 32) do
                local offset = gib.random_pos and VectorRand() * math.Rand(0, 3) or vector_origin
                gore_mod_make_gibs(gib.model, position + offset, damage, gib.use_flesh_material == true, {
                    scale = math.Clamp(GibValue(gib.scale, 1), 0.1, 8),
                    angles = not gib.random_angle and angles or nil,
                    material = gib.material, skin = gib.skin, ragdoll = gib.is_ragdoll == true
                })
                spawned = true
            end
        end
    end
    if not custom and not damage.no_tiny_gibs and ragdoll:GetBoneSurfaceProp(0) ~= "metal" then
        local count = math.Clamp(math.Round(math.random(1, 3) * (definition and definition.basic_gib_mult or 1)), 0, 32)
        for _ = 1, count do
            local model = table.Random(pack.models)
            if file.Exists(model, "GAME") then
                gore_mod_make_gibs(model, position, damage, pack.flesh, {scale = GibValue(pack.scale, 1)})
                spawned = true
            end
        end
    end
    -- A zero multiplier intentionally suppresses basic chunks for this bone.
    return spawned or (definition and definition.basic_gib_mult == 0 and not definition.gibs)
end

hook.Add( "noob_gore_on_gib_destroid", "on gib destroid", function(ragdoll,bone_name,dmg_data)
    if ragdoll.goremod_ignore_dismemberment or ragdoll.no_gibs then return end
    local bone_id = ragdoll:LookupBone(bone_name) --get bone id from bone name
    if not bone_id then return end
    if bone_name == "ValveBiped.Bip01_Head1" and bit.band(dmg_data.dmg_type or 0, DMG_SHOCK) ~= 0 then
        -- Keep the head's material/launch override out of other body parts
        -- that may reuse the caller's damage record in the same explosion.
        dmg_data = table.Copy(dmg_data)
        dmg_data.goremod_shock_head_gibs = true
    end
    -- One fragmentation event per source bone. Mark before spawning, so nested
    -- callbacks cannot generate the same chunks again.
    ragdoll.goremod_spawned_gib_bones = ragdoll.goremod_spawned_gib_bones or {}
    if ragdoll.goremod_spawned_gib_bones[bone_id] then return end
    ragdoll.goremod_spawned_gib_bones[bone_id] = true
    local function get_custom_gibs( bone_name )
        if !goremod_CustomGibs[bone_name] then return nil end
        return goremod_CustomGibs[bone_name].gibs
    end
    if ragdoll.goremod_bloodColor_is_YELLOW then
        dmg_data.bloodColor_is_YELLOW = true
    end

    if SpawnPackGibs(ragdoll, bone_name, bone_id, dmg_data) then return end
    local custom_gibs = get_custom_gibs(bone_name)
    if custom_gibs ~= nil then
        for _,v in ipairs(custom_gibs) do
            for i = 1, ( v.count && ( istable(v.count) && math.random(v.count[1], v.count[2]) ) or v.count ) or 1 do
                gore_mod_make_gibs(v.model,ragdoll:GetBonePosition(bone_id),dmg_data)  
            end
        end
    elseif not dmg_data.no_tiny_gibs then
        local surfaceProp = ragdoll:GetBoneSurfaceProp(0)
        if surfaceProp ~= "metal" then
            if dmg_data.bloodColor_is_YELLOW then
                gore_mod_make_gibs(table.Random(BasicGib_Models),ragdoll:GetBonePosition(bone_id),dmg_data) 
            else
                for i = 1,math.random(1,3) do
                    gore_mod_make_gibs("models/props_junk/watermelon01_chunk02a.mdl",ragdoll:GetBonePosition(bone_id),dmg_data,true) 
                end
            end
        end
    end 
end )
