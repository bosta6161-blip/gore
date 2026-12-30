-- Snapshot render-bone offsets relative to a surviving physics body once per
-- cut. Rendering must never unscale the flesh to recover an exposed skeleton.
local function WorldPose(owner, pose)
    local physics = owner:GetPhysicsObjectNum(pose.physics)
    if not IsValid(physics) then return end
    return LocalToWorld(pose.offset, pose.angles, physics:GetPos(), physics:GetAngles())
end

local function NativeBonePose(owner, bone)
    local matrix = owner.GetBoneMatrix and owner:GetBoneMatrix(bone)
    local position, angles
    if matrix and matrix:GetScale():LengthSqr() > 0.000001 then
        position, angles = matrix:GetTranslation(), matrix:GetAngles()
    end
    if not position then position, angles = owner:GetBonePosition(bone) end
    local index = goremod_GetSlicePhysBone(owner, bone)
    local physics = index ~= nil and owner:GetPhysicsObjectNum(index)
    -- Server bone caches can return the entity origin (or a collapsed wound)
    -- for a head that is physically somewhere else. Do not save that error as
    -- a permanent offset below the torso. Native physics still knows the joint.
    if IsValid(physics) and (not position or position:DistToSqr(physics:GetPos()) > 16 * 16) then
        position, angles = physics:GetPos(), physics:GetAngles()
    end
    return position, angles
end

function goremod_CaptureSkeletonPose(owner, root)
    if not IsValid(owner) or not owner:IsRagdoll() then return false end
    local count = math.min(owner:GetBoneCount(), 1024)
    local anchor, index = owner:GetBoneParent(root), nil
    for _ = 1, count do
        if anchor == nil or anchor < 0 then break end
        local scale = owner:GetManipulateBoneScale(anchor)
        if scale and scale:LengthSqr() > 0.000001 and (not owner.slice_gib or owner.slice_gib[anchor] == anchor) then
            index = goremod_GetSlicePhysBone(owner, anchor)
            if index ~= nil then break end
        end
        anchor = owner:GetBoneParent(anchor)
    end
    -- Shock retains the head's native joint. Follow that body rather than a
    -- frozen neck-to-torso offset while the corpse is convulsing.
    local shockHead = owner.goremod_shock_death and owner:GetBoneName(root) == "ValveBiped.Bip01_Head1"
    if shockHead then
        local headIndex = goremod_GetSlicePhysBone(owner, root)
        if headIndex ~= nil then anchor, index = root, headIndex end
    end
    local physics = index ~= nil and owner:GetPhysicsObjectNum(index)
    if not IsValid(physics) then return false end
    local saved = {}
    local poses = owner.goremod_skeleton_pose_format == 2 and owner.goremod_skeleton_poses or {}
    local ok, message = pcall(function()
        -- Only the server's one-time capture uses temporary scales. The final
        -- values are restored before networking; clients never touch the flesh.
        for bone = 0, count - 1 do
            local scale = owner:GetManipulateBoneScale(bone)
            if scale and scale:LengthSqr() < 0.000001 then
                saved[bone] = Vector(scale.x, scale.y, scale.z)
                owner:ManipulateBoneScale(bone, Vector(1, 1, 1))
            end
        end
        local function CaptureBone(bone)
            local position, angles
            if shockHead and bone == root then
                -- A stale render matrix may be only a few units below the
                -- physical skull, passing the general cache-distance check.
                -- The retained head body is authoritative, even on re-capture.
                position, angles = physics:GetPos(), physics:GetAngles()
            else
                if poses[bone] then position, angles = WorldPose(owner, poses[bone]) end
                if not position then position, angles = NativeBonePose(owner, bone) end
            end
            if position and angles then
                local offset, rotation = WorldToLocal(position, angles, physics:GetPos(), physics:GetAngles())
                poses[bone] = {physics = index, offset = offset, angles = rotation}
            end
        end
        local parent = owner:GetBoneParent(root)
        for _ = 1, count do
            if parent == nil or parent < 0 then break end
            CaptureBone(parent)
            if parent == anchor then break end
            parent = owner:GetBoneParent(parent)
        end
        local queue, visited = {root}, {}
        for _, bone in ipairs(queue) do
            if not visited[bone] then
                visited[bone] = true
                CaptureBone(bone)
                for _, child in ipairs(owner:GetChildBones(bone) or {}) do queue[#queue + 1] = child end
            end
        end
    end)
    for bone, scale in pairs(saved) do owner:ManipulateBoneScale(bone, scale) end
    if not ok then ErrorNoHalt("[Lambda Gore] Skeleton pose capture: " .. tostring(message) .. "\n") return false end
    owner.goremod_skeleton_poses = poses
    owner.goremod_skeleton_pose_format = 2
    return true
end

function goremod_TransferSkeletonPose(source, target, root)
    if source.goremod_skeleton_pose_format ~= 2 then goremod_CaptureSkeletonPose(source, root) end
    local sourceIndex = goremod_GetSlicePhysBone(source, root)
    local targetRoot = target:LookupBone(source:GetBoneName(root))
    local targetIndex = targetRoot ~= nil and goremod_GetSlicePhysBone(target, targetRoot)
    local anchor = sourceIndex ~= nil and source:GetPhysicsObjectNum(sourceIndex)
    if not IsValid(anchor) or targetIndex == nil then return false end
    target.goremod_skeleton_poses = target.goremod_skeleton_poses or {}
    target.goremod_skeleton_pose_format = 2
    local queue, visited = {root}, {}
    for _, bone in ipairs(queue) do
        if not visited[bone] then
            visited[bone] = true
            local pose = source.goremod_skeleton_poses and source.goremod_skeleton_poses[bone]
            local destination = target:LookupBone(source:GetBoneName(bone))
            if pose and destination ~= nil then
                local position, angles = WorldPose(source, pose)
                if position and angles then
                    local offset, rotation = WorldToLocal(position, angles, anchor:GetPos(), anchor:GetAngles())
                    target.goremod_skeleton_poses[destination] = {physics = targetIndex, offset = offset, angles = rotation}
                end
            end
            for _, child in ipairs(source:GetChildBones(bone) or {}) do queue[#queue + 1] = child end
        end
    end
    return true
end

function goremod_NetworkSkeletonPose(owner)
    for bone in pairs(owner.goremod_skeleton_bones or {}) do
        if owner.goremod_skeleton_pose_format ~= 2 or not (owner.goremod_skeleton_poses and owner.goremod_skeleton_poses[bone]) then
            goremod_CaptureSkeletonPose(owner, bone)
        end
    end
    if not owner.goremod_skeleton_poses then return false end
    local count, rows, needed = math.min(owner:GetBoneCount(), 1024), {}, {}
    for bone in pairs(owner.goremod_skeleton_bones or {}) do
        needed[bone] = true
        local parent = owner:GetBoneParent(bone)
        if parent ~= nil and parent >= 0 then needed[parent] = true end
    end
    for bone = 0, count - 1 do
        local pose = owner.goremod_skeleton_poses[bone]
        if pose and needed[bone] then
            local p, a = pose.offset, pose.angles
            rows[#rows + 1] = {bone, pose.physics, p.x, p.y, p.z, a.p, a.y, a.r}
        end
    end
    local payload = util.TableToJSON({version = owner.goremod_skeleton_pose_format or 1, model = owner:GetModel(), count = count, poses = rows})
    if not payload or #payload > 180 * 512 then return false end
    if payload == owner.goremod_skeleton_pose_payload then return true end
    local chunks = math.ceil(#payload / 180)
    for index = 1, chunks do owner:SetNWString("LambdaGore_SkeletonPose" .. index, payload:sub((index - 1) * 180 + 1, index * 180)) end
    local revision = (owner.goremod_skeleton_pose_revision or 0) + 1
    owner:SetNWString("LambdaGore_SkeletonPoseHeader", revision .. "/" .. chunks .. "/" .. util.CRC(payload))
    owner.goremod_skeleton_pose_payload, owner.goremod_skeleton_pose_revision = payload, revision
    return true
end
