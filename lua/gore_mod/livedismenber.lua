AddCSLuaFile("gore_mod/live_limb_defs.lua")
include("gore_mod/live_limb_defs.lua")
gore_mod_npc_live_table = {}

function goremod_DoBleed(ent,bone,attacker)
    local timerName = "LambdaGore_Bleed_" .. ent:EntIndex()
    ent:CallOnRemove("LambdaGore_StopBleed", function() timer.Remove(timerName) end)
    timer.Create(timerName,0.1,200, function()
        if IsValid(ent) and ent:Health() > 0 and GetConVar("goremod_enable"):GetBool() and GetConVar("goremod_live_dismenber_EXPEREMENTAL"):GetBool() then
            local dmg = DamageInfo() -- Create a server-side damage information class
            dmg:SetDamage(ent:Health()/50+0.05)
            dmg:SetAttacker(IsValid(attacker) and attacker or game.GetWorld())

            dmg:SetDamageType(DMG_NEVERGIB)
            ent:TakeDamageInfo( dmg )
        else
            timer.Remove(timerName)
        end
    end)
end

local function ClosestJoint(npc, group, position)
    local closest, distance
    for joint, name in ipairs(group.bones) do
        local bone = npc:LookupBone(name)
        if bone ~= nil and bone >= 0 then
            local pos = npc:GetBonePosition(bone)
            if pos then
                local squared = pos:DistToSqr(position)
                if not distance or squared < distance then closest, distance = joint, squared end
            end
        end
    end
    return closest
end

-- Shared live-cut entry point for weapon damage and the gib tool.
function goremod_DismemberLivingNPC(npc, name, damage, attacker)
    if not IsValid(npc) or not npc:IsNPC() or npc:Health() <= 0 then return false end
    if not GetConVar("goremod_enable"):GetBool() or not GetConVar("goremod_live_dismenber_EXPEREMENTAL"):GetBool() then return false end
    if npc.IsLambdaPlayer or npc.is_madness_combat_npc or goremod_IsNPCBlacklisted(npc)
        or npc:LookupBone("ValveBiped.Bip01_Spine") == nil then return false end
    local group, joint
    for _, candidate in ipairs(LambdaGoreLiveLimbs) do
        for index, boneName in ipairs(candidate.bones) do
            if boneName == name then group, joint = candidate, index break end
        end
        if group then break end
    end
    if not group or npc:LookupBone(name) == nil then return false end
    npc.goremod_live_cuts = npc.goremod_live_cuts or {}
    local previous = npc.goremod_live_cuts[group.id]
    if previous and joint >= previous.joint then return false end
    if not npc.goremod_live_joint_health then
        npc.goremod_live_joint_health = {}
        table.insert(gore_mod_npc_live_table, npc)
    end
    damage = damage or {dmg_type = DMG_GENERIC, dmg_force = vector_origin, no_tiny_gibs = true}
    local bloodAttachment = goremod_CaptureBoneBlood and goremod_CaptureBoneBlood(npc, name)
    if goremod_CaptureGapPose then goremod_CaptureGapPose(npc, name, damage) end
    if destroy_npc_limb(npc, name, damage) == false then return false end
    npc.goremod_live_joint_health[name] = 0
    npc[group.id .. "Health"] = 0
    damage.goremod_skeleton_allowed = goremod_ShouldExposeSkeleton(damage, npc)
    npc.goremod_live_cuts[group.id] = {bone = name, joint = joint, skeleton = damage.goremod_skeleton_allowed}
    npc[group.id .. "Destroid"] = true
    if group.id == "RightLeg" then npc.rightLegDestroid = true end -- Legacy spelling.
    local mask = npc:GetNWInt("LambdaGore_LiveCuts", 0)
    npc:SetNWInt("LambdaGore_LiveCuts", bit.bor(bit.band(mask, bit.bnot(group.mask)), group.flags[joint]))
    if group.id == "RightArm" then
        npc:DropWeapon()
        npc:SetEnemy(NULL)
    elseif group.id == "LeftArm" then
        npc:SetCurrentWeaponProficiency(WEAPON_PROFICIENCY_POOR)
        npc:SetEnemy(NULL)
        npc:SetSchedule(SCHED_RUN_FROM_ENEMY)
    end
    goremod_DoBleed(npc, npc:LookupBone(name), attacker)
    hook.Run("noob_gore_gap", npc, npc:GetModel(), name)
    hook.Run("noob_gore_make_gore_sound", npc, name)
    hook.Run("noob_gore_make_limb_blood", npc, name, bloodAttachment)
    if goremod_ExposeSkeletonSubtree(npc, npc:LookupBone(name), damage) then
        goremod_NotifyCharpleCut(npc, damage)
    end
    return true
end

hook.Add("ScaleNPCDamage", "ArmGib", function(npc, hitgroup, dmginfo)
    if not GetConVar("goremod_enable"):GetBool() or not GetConVar("goremod_live_dismenber_EXPEREMENTAL"):GetBool() then return end
    if not IsValid(npc) or npc:Health() <= 0 or npc.IsLambdaPlayer or npc.is_madness_combat_npc or goremod_IsNPCBlacklisted(npc) then return end
    if npc:LookupBone("ValveBiped.Bip01_Spine") == nil or dmginfo:GetDamage() <= 0 then return end
    local group
    for _, candidate in ipairs(LambdaGoreLiveLimbs) do
        if candidate.hitgroup == hitgroup then group = candidate break end
    end
    if not group then return end
    local joint = ClosestJoint(npc, group, dmginfo:GetDamagePosition())
    if not joint then return end
    npc.goremod_live_cuts = npc.goremod_live_cuts or {}
    local previous = npc.goremod_live_cuts[group.id]
    -- Cuts can progress toward the torso; removed distal joints cannot regrow
    -- or create duplicate limbs when hit again.
    if previous and joint >= previous.joint then return end
    if not npc.goremod_live_joint_health then
        npc.goremod_live_joint_health = {}
        table.insert(gore_mod_npc_live_table, npc)
    end
    local name = group.bones[joint]
    local cv = GetConVar("goremod_limb_health_multiplier")
    local resistance = math.max(1, npc:GetMaxHealth()) / 1.6 * math.max(0.01, cv and cv:GetFloat() or 1)
    local remaining = (npc.goremod_live_joint_health[name] or resistance) - dmginfo:GetDamage()
    npc.goremod_live_joint_health[name] = remaining
    npc[group.id .. "Health"] = remaining
    if remaining > 0 then return end
    goremod_DismemberLivingNPC(npc, name, {
        dmg_type = dmginfo:GetDamageType(), dmg_pos = dmginfo:GetDamagePosition(),
        dmg_force = dmginfo:GetDamageForce(), dmg = dmginfo:GetDamage(), dmg_total_damege = dmginfo:GetDamage(),
        no_tiny_gibs = true, slice = false
    }, dmginfo:GetAttacker())
end)

function goremod_ApplyLiveMissingLimbs(ragdoll, owner)
    if not IsValid(ragdoll) or not IsValid(owner) or not owner.goremod_live_cuts then return end
    ragdoll.goremod_applied_live_cuts = ragdoll.goremod_applied_live_cuts or {}
    for _, group in ipairs(LambdaGoreLiveLimbs) do
        local cut = owner.goremod_live_cuts[group.id]
        local bone = cut and ragdoll:LookupBone(cut.bone)
        if bone ~= nil and bone >= 0 and ragdoll.goremod_applied_live_cuts[group.id] ~= cut.bone then
            -- Hide/disable the already missing subtree without spawning it again.
            gore_mod_gib_PhysBone(ragdoll, cut.bone, {slice = true, nogibs = true, goremod_skeleton_allowed = cut.skeleton == true})
            ragdoll.bonegap_for_limb = ragdoll.bonegap_for_limb or {}
            ragdoll.bonegap_for_limb[bone] = bone
            hook.Run("noob_gore_gap", ragdoll, ragdoll:GetModel(), cut.bone)
            ragdoll.goremod_applied_live_cuts[group.id] = cut.bone
        end
    end
end


local nextCrippleUpdate = 0
hook.Add("Think","ArmCripple_AI",function()
    if CurTime() < nextCrippleUpdate then return end
    nextCrippleUpdate = CurTime() + 0.2
    if GetConVar("goremod_enable"):GetBool() and GetConVar("goremod_live_dismenber_EXPEREMENTAL"):GetBool() then
        for i = #gore_mod_npc_live_table, 1, -1 do
            local npc = gore_mod_npc_live_table[i]
            if not IsValid(npc) then
                table.remove(gore_mod_npc_live_table, i)
            elseif npc.LeftArmDestroid then
                local sched = npc:GetCurrentSchedule()
                local act   = npc:GetActivity()

                if not npc.DroppedWeaponAlready then
                    if sched == SCHED_RELOAD or act == ACT_RELOAD then
                        npc.DroppedWeaponAlready = true

                        npc:DropWeapon()
                        npc:SetEnemy(NULL)
                        npc:SetSchedule(SCHED_RUN_FROM_ENEMY)
                    end
                end
            end
        end
    end

end)

function destroy_npc_limb(npc,bonename,dmg_data)
    local bone = npc:LookupBone(bonename)
    if not bone or bone < 0 then return false end
    if dmg_data.slice == true or table.HasValue( gore_mod_slice_damege,dmg_data.dmg_type) then
        if not IsValid(gore_mod_decap_ragdoll(npc,bonename,dmg_data)) then return false end
    else
        --ParticleEffect("blood_advisor_puncture", npc:GetBonePosition(npc:LookupBone(bonename)), npc:GetAngles(), self)       
        make_npc_gibs(npc,bonename,dmg_data)
    end
    -- Later cuts must not recreate hands/feet that were already destroyed.
    npc.bonegap_for_limb = npc.bonegap_for_limb or {}
    npc.bonegap_for_limb[bone] = bone

    net.Start( "noob_gore_gib_npc_bone" )
		net.WriteEntity(npc) 
		net.WriteUInt(bone, 16) -- Suporta modelos com mais de 127 ossos.
    net.Broadcast()
    return true
end
function make_npc_gibs(npc,bone_name,dmg_data)
    if npc:LookupBone(bone_name) == nil or npc:LookupBone(bone_name) == 0 then return end
    local bone_id = npc:LookupBone(bone_name) --get bone id from bone name
    if npc.bonegap_for_limb and npc.bonegap_for_limb[bone_id] == bone_id then return end
	
		hook.Call( "noob_gore_on_gib_destroid", nil,npc,bone_name,dmg_data) --call this hook to make gibs based on bone name

    local children = npc:GetChildBones(bone_id)
    for k, v in pairs(children) do --no more shit code
		local bone_children_name = npc:GetBoneName( v )
        make_npc_gibs(npc,bone_children_name,dmg_data)
    end
end
