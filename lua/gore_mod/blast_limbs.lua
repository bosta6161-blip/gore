-- Preserve the torso: destroying a pelvis/spine recursively erases most of
-- the body. Only independent head, arm and leg branches may be blasted off.
local blastBones = {['ValveBiped.Bip01_Head1'] = true}
for _, side in ipairs({'R_', 'L_'}) do
    for _, part in ipairs({'UpperArm', 'Forearm', 'Hand', 'Thigh', 'Calf', 'Foot'}) do
        blastBones['ValveBiped.Bip01_' .. side .. part] = true
    end
end
local distanceBand = 24

function goremod_TryLocalizedExplosion(ragdoll, damage, onDeath)
    local option = GetConVar("goremod_npc_explode_type")
    local kind = tonumber(damage and damage.dmg_type) or 0
    if not option or option:GetInt() ~= 2 or bit.band(kind, DMG_BLAST) == 0
        or bit.band(kind, DMG_DISSOLVE) ~= 0 then return false end
    if not IsValid(ragdoll) or ragdoll.goremod_ignore_dismemberment or ragdoll.goremod_is_gibbed then return true end
    local origin = damage.dmg_pos
    local amount = tonumber(damage.dmg_total_damege) or 0
    if not origin or amount <= 0 or not ragdoll.gore_mod_boneHealth then return true end

    local candidates, nearest, seen = {}, math.huge, {}
    for index = 0, ragdoll:GetPhysicsObjectCount() - 1 do
        local bone = ragdoll:TranslatePhysBoneToBone(index)
        local physics = ragdoll:GetPhysicsObjectNum(index)
        if bone ~= nil and bone > 0 and bone ~= ragdoll.main_bone_sigma and not seen[bone]
            and blastBones[ragdoll:GetBoneName(bone)] and IsValid(physics)
            and ragdoll.gore_mod_boneHealth[index] ~= nil
            and not (ragdoll.gib_bone and ragdoll.gib_bone[index] == index)
            and not (ragdoll.goremod_bone_to_ignore and ragdoll.goremod_bone_to_ignore[bone] == bone)
            and not (ragdoll.slice_gib and ragdoll.slice_gib[bone] ~= bone) then
            local distance = physics:GetPos():Distance(origin)
            nearest = math.min(nearest, distance)
            candidates[#candidates + 1] = {bone = bone, index = index, distance = distance}
            seen[bone] = true
        end
    end

    local ratioOption = GetConVar("goremod_killshot_dismember_ratio")
    local ratio = ratioOption and ratioOption:GetFloat() or 0.5
    local destroyed = {}
    for _, candidate in ipairs(candidates) do
        local health = ragdoll.gore_mod_boneHealth[candidate.index]
        local falloff = math.Clamp(1 - (candidate.distance - nearest) / distanceBand, 0, 1)
        local localDamage = amount * falloff
        if health ~= nil and localDamage > 0 then
            ragdoll.gore_mod_boneHealth[candidate.index] = health - localDamage
            if (onDeath and ratio > 0 and localDamage >= health * ratio)
                or (not onDeath and health - localDamage <= 0) then
                candidate.damage = localDamage
                destroyed[candidate.bone] = candidate
            end
        end
    end

    -- Plan all cuts before editing the body. If an upper arm is destroyed,
    -- its forearm/hand are already part of that cut, not extra split ragdolls.
    for _, candidate in ipairs(candidates) do
        if destroyed[candidate.bone] then
            local parent, covered = candidate.bone, false
            for _ = 1, math.min(ragdoll:GetBoneCount(), 1024) do
                parent = ragdoll:GetBoneParent(parent)
                if parent == nil or parent < 0 then break end
                if destroyed[parent] then covered = true break end
            end
            if not covered and IsValid(ragdoll) then
                local localDamage = table.Copy(damage)
                localDamage.dmg_total_damege = candidate.damage
                localDamage.slice, localDamage.no_limb_falloff = false, true
                gore_mod_dismember_limb(ragdoll, ragdoll:GetBoneName(candidate.bone), localDamage)
            end
        end
    end
    return true
end
