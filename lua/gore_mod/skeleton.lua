-- Server-owned exposed skeleton mask and physical leftovers.
function goremod_SkeletonEnabled(owner)
    local cv = GetConVar("goremod_skeleton_EXPEREMENTAL")
    if cv ~= nil and cv:GetBool() then return true end
    if owner and owner.goremod_shock_death then
        local shock = GetConVar("goremod_shock_death_EXPEREMENTAL")
        return shock ~= nil and shock:GetBool()
    end
    return false
end

function goremod_ShouldExposeSkeleton(damage, owner)
    if not goremod_SkeletonEnabled(owner) then return false end
    damage = damage or {}
    local kind = tonumber(damage.dmg_type) or 0
    if bit.band(kind, DMG_SLASH) ~= 0 then return false end
    if bit.band(kind, DMG_BURN) ~= 0 or bit.band(kind, DMG_SLOWBURN) ~= 0
        or bit.band(kind, DMG_SHOCK) ~= 0
        or bit.band(kind, DMG_ACID) ~= 0 then return true end
    if damage.goremod_skeleton_allowed ~= nil then return damage.goremod_skeleton_allowed end
    local chanceName, default = "goremod_skeleton_chance", 50
    if bit.band(kind, DMG_BLAST) ~= 0 then
        chanceName, default = "goremod_skeleton_explosion_chance", 75
    elseif bit.band(kind, DMG_BULLET) ~= 0 or bit.band(kind, DMG_BUCKSHOT) ~= 0 then
        chanceName = "goremod_skeleton_bullet_chance"
    elseif damage.slice == true then return false end
    local cv = GetConVar(chanceName)
    local chance = math.Clamp(cv and cv:GetFloat() or default, 0, 100)
    if chance <= 0 then return false end
    return chance >= 100 or math.Rand(0, 100) < chance
end

function goremod_GetSkeletonMaterial(damage, owner)
    if damage then
        local kind = tonumber(damage.dmg_type) or 0
        if bit.band(kind, DMG_ACID) ~= 0 then return "" end
        if damage.stunstick or bit.band(kind, DMG_SHOCK) ~= 0 then return "models/charple/charple1_sheet" end
        return "models/flesh"
    end
    if owner and owner.goremod_skeleton_material ~= nil then return owner.goremod_skeleton_material end
    if owner and (owner.goremod_shock_death or owner.goremod_skeleton_charred) then return "models/charple/charple1_sheet" end
    return "models/flesh"
end

function goremod_SetSkeletonAppearance(owner, damage)
    local material = goremod_GetSkeletonMaterial(damage, owner)
    owner.goremod_skeleton_material = material
    owner.goremod_skeleton_charred = material == "models/charple/charple1_sheet"
    -- An explicit sentinel distinguishes native materials from an unset NWString.
    owner:SetNWString("LambdaGore_SkeletonMaterial", material == "" and "__native" or material)
    owner:SetNWBool("LambdaGore_ShockSkeleton", owner.goremod_skeleton_charred)
    owner:SetNWBool("LambdaGore_SkeletonHeadOnly", owner.goremod_skeleton_charred)
    return material
end

function goremod_IsSkeletonFoot(entity, bone)
    local name = entity:GetBoneName(bone) or ""
    return name:match("^ValveBiped%.Bip01_[RL]_Foot") ~= nil
        or name:match("^ValveBiped%.Bip01_[RL]_Toe") ~= nil
end

function goremod_HideSkeletonFeet(skeleton)
    for _, side in ipairs({"R_", "L_"}) do
        for _, part in ipairs({"Foot", "Toe0"}) do
            local bone = skeleton:LookupBone("ValveBiped.Bip01_" .. side .. part)
            if bone ~= nil and bone >= 0 then skeleton:ManipulateBoneScale(bone, vector_origin) end
        end
    end
end

local function EnsureSkeletonBones(owner)
    local model = owner:GetModel()
    if owner.goremod_skeleton_model ~= model then
        owner.goremod_skeleton_model, owner.goremod_skeleton_bones, owner.goremod_skeleton_missing = model, {}, {}
        owner.goremod_skeleton_poses, owner.goremod_skeleton_pose_payload, owner.goremod_skeleton_pose_format = nil, nil, nil
    end
    owner.goremod_skeleton_bones = owner.goremod_skeleton_bones or {}
    owner.goremod_skeleton_missing = owner.goremod_skeleton_missing or {}
end

function goremod_PlanSkeletonExposure(owner, root, damage)
    EnsureSkeletonBones(owner)
    damage.goremod_skeleton_missing = nil
    local name = owner:GetBoneName(root) or ""
    local side, part = name:match("^ValveBiped%.Bip01_([RL]_)(.+)$")
    local endings = part == "UpperArm" and {"UpperArm", "Forearm", "Hand"}
        or (part == "Forearm" and {"Forearm", "Hand"}) or (part == "Thigh" and {"Thigh", "Calf"})
    if not endings then return end
    local choices = {}
    for _, ending in ipairs(endings) do
        local bone = owner:LookupBone("ValveBiped.Bip01_" .. side .. ending)
        if bone ~= nil and bone >= 0 and not owner.goremod_skeleton_missing[bone] then
            choices[#choices + 1] = bone
        end
    end
    if #choices < 2 then return end
    local option = GetConVar("goremod_skeleton_partial_chance")
    local chance = math.Clamp(option and option:GetFloat() or 50, 0, 100)
    if chance <= 0 or (chance < 100 and math.Rand(0, 100) >= chance) then return end
    -- Trim the distal end, never punch a random hole in the middle. Keep the
    -- hand's fingers/helpers hidden with it so nothing floats past the stump.
    local missing = choices[#choices]
    damage.goremod_skeleton_missing = missing
    local queue, visited = {missing}, {}
    for _, bone in ipairs(queue) do
        if not visited[bone] then
            visited[bone] = true
            owner.goremod_skeleton_missing[bone] = true
            owner.goremod_skeleton_bones[bone] = nil
            for _, child in ipairs(owner:GetChildBones(bone) or {}) do queue[#queue + 1] = child end
        end
    end
end

function goremod_SpawnBonemergeSkeleton(owner)
    if not goremod_SkeletonEnabled(owner) then return end
    if not IsValid(owner) or owner.goremod_ignore_dismemberment or owner:GetClass() ~= "prop_ragdoll" then return end
    if IsValid(owner.goremod_bonemerge_skeleton) then
        owner.goremod_bonemerge_skeleton:SetMaterial(goremod_GetSkeletonMaterial(nil, owner))
        return owner.goremod_bonemerge_skeleton
    end
    local skeleton = ents.Create("prop_dynamic_override")
    if not IsValid(skeleton) then
        ErrorNoHalt("[Lambda Gore] Falha ao criar entidade do esqueleto.\n")
        return
    end
    skeleton.goremod_ignore_dismemberment = true
    skeleton.no_gibs, skeleton.no_limb, skeleton.nogap = true, true, true
    skeleton:SetModel("models/player/skeleton.mdl")
    skeleton:SetPos(owner:GetPos())
    skeleton:SetAngles(owner:GetAngles())
    skeleton:Spawn()
    skeleton:SetSkin(2)
    goremod_HideSkeletonFeet(skeleton)
    skeleton:SetMaterial(goremod_GetSkeletonMaterial(nil, owner))
    skeleton:SetSolid(SOLID_NONE)
    skeleton:SetMoveType(MOVETYPE_NONE)
    skeleton:SetParent(owner)
    skeleton:SetLocalPos(vector_origin)
    skeleton:SetLocalAngles(angle_zero)
    skeleton:AddEffects(EF_BONEMERGE)
    owner:DeleteOnRemove(skeleton)
    owner.goremod_bonemerge_skeleton = skeleton
    owner:SetNWEntity("LambdaGore_BonemergeSkeleton", skeleton)
    owner:SetNWBool("LambdaGore_ServerSkeleton", true)
    print("[Lambda Gore] Esqueleto criado: " .. tostring(skeleton) .. ", corpo=" .. tostring(owner) .. ", modelo=" .. tostring(skeleton:GetModel()))
    return skeleton
end

function goremod_IsBulletSkeletonHead(owner, bone, damage)
    local kind = tonumber(damage and damage.dmg_type) or 0
    if bit.band(kind, bit.bor(DMG_BULLET, DMG_BUCKSHOT)) == 0 then return false end
    local head = owner:LookupBone("ValveBiped.Bip01_Head1")
    if head == nil then return false end
    for _ = 1, math.min(owner:GetBoneCount(), 1024) do
        if bone == head then return true end
        bone = owner:GetBoneParent(bone)
        if bone == nil or bone < 0 then break end
    end
    return false
end

function goremod_MarkSkeletonBone(owner, bone, damage)
    if goremod_IsSkeletonFoot(owner, bone) or goremod_IsBulletSkeletonHead(owner, bone, damage) then return false end
    EnsureSkeletonBones(owner)
    if owner.goremod_skeleton_missing[bone] then return false end
    local kind = tonumber(damage and damage.dmg_type) or 0
    if damage and (damage.stunstick or bit.band(kind, DMG_SHOCK) ~= 0) and bit.band(kind, DMG_ACID) == 0 then
        local head = owner:LookupBone("ValveBiped.Bip01_Head1")
        if head == nil then return false end
        local ancestor, insideHead = bone, false
        for _ = 1, math.min(owner:GetBoneCount(), 1024) do
            if ancestor == head then insideHead = true break end
            ancestor = owner:GetBoneParent(ancestor)
            if ancestor == nil or ancestor < 0 then break end
        end
        if not insideHead then return false end
    end
    owner.goremod_skeleton_bones[bone] = true
    return true
end

function goremod_NetworkSkeletonBones(owner)
    local count = math.min(owner:GetBoneCount(), 1024)
    local mask, missing, value, missingValue = {}, {}, 0, 0
    for bone = 0, count - 1 do
        if owner.goremod_skeleton_bones and owner.goremod_skeleton_bones[bone] then value = value + 2 ^ (bone % 4) end
        if owner.goremod_skeleton_missing and owner.goremod_skeleton_missing[bone] then missingValue = missingValue + 2 ^ (bone % 4) end
        if bone % 4 == 3 or bone == count - 1 then
            mask[#mask + 1], missing[#missing + 1] = string.format("%x", value), string.format("%x", missingValue)
            value, missingValue = 0, 0
        end
    end
    mask = table.concat(mask)
    owner:SetNWString("LambdaGore_SkeletonMask", mask:sub(1, 180))
    owner:SetNWString("LambdaGore_SkeletonMask2", mask:sub(181))
    missing = table.concat(missing)
    owner:SetNWString("LambdaGore_SkeletonMissing", missing:sub(1, 180))
    owner:SetNWString("LambdaGore_SkeletonMissing2", missing:sub(181))
    owner:SetNWString("LambdaGore_SkeletonModel", owner:GetModel())
    if goremod_NetworkSkeletonPose then goremod_NetworkSkeletonPose(owner) end
end

function goremod_TransferSkeletonBones(source, target, root)
    if not IsValid(source) or not IsValid(target) or source:GetModel() ~= target:GetModel()
        or (not source.goremod_skeleton_bones and not source.goremod_skeleton_missing) then return false end
    EnsureSkeletonBones(source)
    EnsureSkeletonBones(target)
    if goremod_TransferSkeletonPose then goremod_TransferSkeletonPose(source, target, root) end
    local queue, visited, moved, visible = {root}, {}, {}, false
    for _, bone in ipairs(queue) do
        if not visited[bone] then
            visited[bone] = true
            local targetBone = target:LookupBone(source:GetBoneName(bone))
            if targetBone ~= nil and targetBone >= 0 then
                if source.goremod_skeleton_bones[bone] and not source.goremod_skeleton_missing[bone] then
                    target.goremod_skeleton_bones[targetBone] = true
                    visible = true
                end
                if source.goremod_skeleton_missing[bone] then target.goremod_skeleton_missing[targetBone] = true end
            end
            source.goremod_skeleton_bones[bone] = nil
            -- A detached region must never be restored by parent expansion or
            -- by another hit on the original ragdoll's hidden physics bodies.
            source.goremod_skeleton_missing[bone] = true
            moved[#moved + 1] = bone
            for _, child in ipairs(source:GetChildBones(bone) or {}) do queue[#queue + 1] = child end
        end
    end
    for _, bone in ipairs(moved) do
        local physics = goremod_GetSlicePhysBone(source, bone)
        if isnumber(physics) and physics >= 0 then gore_mod_colideBone(source, physics) end
    end
    goremod_NetworkSkeletonBones(source)
    goremod_NetworkSkeletonBones(target)
    if visible then
        target.goremod_skeleton_material = goremod_GetSkeletonMaterial(nil, source)
        if source.goremod_shock_death then
            target.goremod_shock_death = true
            target:SetNWBool("LambdaGore_ShockDeath", true)
        end
        goremod_SetSkeletonAppearance(target)
        goremod_SpawnBonemergeSkeleton(target)
        target:SetNWBool("LambdaGore_DebugCharple", true)
    end
    return visible
end

function goremod_ExposeSkeletonSubtree(owner, root, damage)
    if not goremod_ShouldExposeSkeleton(damage, owner) then return false end
    damage = damage or {}
    goremod_PlanSkeletonExposure(owner, root, damage)
    if goremod_CaptureSkeletonPose then goremod_CaptureSkeletonPose(owner, root) end
    local visited, queue, exposed = {}, {root}, false
    for _, bone in ipairs(queue) do
        if not visited[bone] then
            visited[bone] = true
            if goremod_MarkSkeletonBone(owner, bone, damage) then exposed = true end
            for _, child in ipairs(owner:GetChildBones(bone) or {}) do queue[#queue + 1] = child end
        end
    end
    if exposed then goremod_NetworkSkeletonBones(owner) end
    return exposed
end

function goremod_IsExposedSkeletonPhysics(owner, index)
    local bone = owner:TranslatePhysBoneToBone(index)
    return owner.goremod_skeleton_model == owner:GetModel()
        and owner.goremod_skeleton_bones and owner.goremod_skeleton_bones[bone] == true
        and not goremod_IsSkeletonFoot(owner, bone)
        and goremod_SkeletonEnabled(owner) or false
end

function goremod_CreateSkeletonRemnant(owner, damage)
    if not IsValid(owner) or owner.goremod_ignore_dismemberment or owner.goremod_skeleton_remnant_created
        or owner.goremod_skeleton_no_full_remnant then return end
    if not goremod_ShouldExposeSkeleton(damage, owner) then return end
    -- Shock exposes only a skull on the surviving body, never a complete
    -- replacement skeleton after full destruction. Acid keeps full remnants.
    local material = goremod_GetSkeletonMaterial(damage, owner)
    if material == "models/charple/charple1_sheet" then return end
    local pelvis = owner:LookupBone("ValveBiped.Bip01_Pelvis")
    if not isnumber(pelvis) or pelvis < 0 then return end
    owner.goremod_skeleton_remnant_created = true
    local skeleton = ents.Create("prop_ragdoll")
    if not IsValid(skeleton) then owner.goremod_skeleton_remnant_created = nil return end
    skeleton.goremod_ignore_dismemberment = true
    skeleton.no_gibs, skeleton.no_limb, skeleton.nogap = true, true, true
    skeleton:SetModel("models/player/skeleton.mdl")
    skeleton:SetSkin(2)
    skeleton:SetMaterial(material)
    skeleton:SetPos(owner:GetPos())
    skeleton:SetAngles(owner:GetAngles())
    skeleton:Spawn()
    if not IsValid(skeleton) then return end
    skeleton:SetCollisionGroup(COLLISION_GROUP_DEBRIS)
    -- Correct each target physics frame against its own render bone; models
    -- can have different VPhysics origins/orientations for matching bone names.
    local scales, targets = {}, {}
    for bone = 0, owner:GetBoneCount() - 1 do
        local scale = owner:GetManipulateBoneScale(bone)
        if scale:LengthSqr() < 0.000001 then scales[bone] = scale owner:ManipulateBoneScale(bone, Vector(1, 1, 1)) end
    end
    local ok, message = pcall(function()
    for index = 0, skeleton:GetPhysicsObjectCount() - 1 do
        local bone = skeleton:TranslatePhysBoneToBone(index)
        local source = owner:LookupBone(skeleton:GetBoneName(bone))
        local physics = skeleton:GetPhysicsObjectNum(index)
        if isnumber(source) and source >= 0 and IsValid(physics) then
            local origin, rotation = skeleton:GetBonePosition(bone)
            local position, angles = owner:GetBonePosition(source)
            if origin and rotation and position and angles then
                local offset, localAngles = WorldToLocal(physics:GetPos(), physics:GetAngles(), origin, rotation)
                position, angles = LocalToWorld(offset, localAngles, position, angles)
                targets[#targets + 1] = {physics = physics, position = position, angles = angles, source = source, bone = bone}
            end
        end
    end
    end)
    for bone, scale in pairs(scales) do owner:ManipulateBoneScale(bone, scale) end
    if not ok or #targets == 0 then
        skeleton:Remove()
        owner.goremod_skeleton_remnant_created = nil
        if not ok then ErrorNoHalt("[Lambda Gore] Skeleton remnant: " .. tostring(message) .. "\n") end
        return
    end
    for _, target in ipairs(targets) do
        local physics = target.physics
        physics:SetPos(target.position, true)
        physics:SetAngles(target.angles)
        physics:EnableCollisions(not goremod_IsSkeletonFoot(skeleton, target.bone) and not goremod_IsBulletSkeletonHead(skeleton, target.bone, damage))
        physics:EnableMotion(true)
        local sourceIndex = goremod_GetSlicePhysBone(owner, target.source)
        local sourcePhysics = sourceIndex ~= nil and owner:GetPhysicsObjectNum(sourceIndex)
        if IsValid(sourcePhysics) then physics:SetVelocity(sourcePhysics:GetVelocity()) end
        physics:Wake()
    end
    -- Resolve native physics frames before applying any render-only zero scale.
    goremod_HideSkeletonFeet(skeleton)
    if bit.band(tonumber(damage and damage.dmg_type) or 0, bit.bor(DMG_BULLET, DMG_BUCKSHOT)) ~= 0 then
        for bone = 0, skeleton:GetBoneCount() - 1 do
            if goremod_IsBulletSkeletonHead(skeleton, bone, damage) then skeleton:ManipulateBoneScale(bone, vector_origin) end
        end
    end
    limb_ragdoll_count[#limb_ragdoll_count + 1] = skeleton
    local cv = GetConVar("goremod_gib_fade_time")
    local fade = cv and cv:GetFloat() or 30
    if fade >= 0 and fade < 998 then SafeRemoveEntityDelayed(skeleton, fade) end
    return skeleton
end
