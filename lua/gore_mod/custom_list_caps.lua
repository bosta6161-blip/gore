-- Adapter shared by the restored list editor and its generated Lua configs.
function goremod_CreateCustomListCap(entity, boneName, detached)
    -- Saved editor caps must not override an explicitly selected built-in pack.
    local variation = GetConVar("goremod_gap_variation")
    if not variation or variation:GetInt() ~= 2 then return false end
    local bone = entity:LookupBone(boneName)
    if not bone or bone <= 0 then return false end
    local pose = entity.goremod_gap_poses and entity.goremod_gap_poses[boneName]
    local existing = not detached and goremod_GetNPCSpecificGapModel
        and goremod_GetNPCSpecificGapModel(entity:GetModel(), boneName)
    local data = hook.Run("LambdaGore_GetGapDefinition", entity, boneName, detached and "limb" or "gap", existing, pose and pose.damageData)
    if not data and existing then data = {model = existing, bonemerge = true} end
    if not istable(data) or not isstring(data.model) or not file.Exists(data.model, "GAME") then return false end
    local anchor = detached and bone or (pose and pose.parent or entity:GetBoneParent(bone))
    if not anchor or anchor < 0 then return false end
    if entity:GetManipulateBoneScale(anchor):LengthSqr() == 0 then return true end
    if entity.slice_gib and entity.slice_gib[anchor] ~= anchor then return true end
    local cap = ents.Create("prop_dynamic")
    if not IsValid(cap) then return false end
    cap:SetModel(data.model)
    cap:Spawn()
    cap:SetNotSolid(true)
    cap:DrawShadow(false)
    if data.bonemerge then
        cap:SetParent(entity)
        cap:SetLocalPos(vector_origin)
        cap:SetLocalAngles(angle_zero)
        cap:AddEffects(EF_BONEMERGE)
    else
        local offset = data.offset or vector_origin
        if data.fem_offset and string.find(string.lower(entity:GetModel()), "female", 1, true) then offset = data.fem_offset end
        if not detached and data.atCut and pose then offset = pose.offset + offset end
        cap:ManipulateBoneScale(0, data.capScale or Vector(1,1,1))
        cap:FollowBone(entity, anchor)
        cap:SetLocalPos(offset)
        cap:SetLocalAngles(data.localAng or angle_zero)
    end
    if not data.noYellowTint then goremod_ApplyGapBloodMaterial(cap, entity) end
    if data.material ~= nil then cap:SetMaterial(data.material) end
    if data.skin then cap:SetSkin(data.skin) end
    cap.bonename_parent, cap.is_gap = boneName, true
    entity:DeleteOnRemove(cap)
    return true
end
