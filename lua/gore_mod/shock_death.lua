-- Reuse the death pipeline's final damage record; an earlier nonlethal shock
-- must not turn a later bullet death into a shock death.
local function Enabled()
    local option = GetConVar("goremod_shock_death_EXPEREMENTAL")
    local gore = GetConVar("goremod_enable")
    return option and option:GetBool() and gore and gore:GetBool()
end

function goremod_IsStunstickDamage(damage)
    -- The stock stunstick is electrical visually, but its hit uses DMG_CLUB.
    -- Restrict this exception to that weapon rather than all melee damage.
    if bit.band(damage:GetDamageType(), DMG_CLUB) == 0 then return false end
    local inflictor = damage:GetInflictor()
    if IsValid(inflictor) and inflictor:GetClass() == "weapon_stunstick" then return true end
    local attacker = damage:GetAttacker()
    -- A separate projectile/prop is not a stunstick hit just because the
    -- attacker happens to be holding one when its damage is processed.
    if IsValid(inflictor) and inflictor ~= attacker then return false end
    if not IsValid(attacker) or not attacker.GetActiveWeapon then return false end
    local weapon = attacker:GetActiveWeapon()
    return IsValid(weapon) and weapon:GetClass() == "weapon_stunstick"
end

local function ExplodeHead(ragdoll, headDamage)
    local headName = "ValveBiped.Bip01_Head1"
    local head = ragdoll:LookupBone(headName)
    if head ~= nil and head >= 0 then
        -- The corpse may have moved during the convulsions.
        headDamage.dmg_pos = ragdoll:GetBonePosition(head) or ragdoll:GetPos()
        -- The vector's magnitude controls launch distance. The gib factory
        -- chooses an independent upward direction for each fragment.
        headDamage.dmg_force = Vector(math.random(-100, 100), math.random(-100, 100), math.random(200, 400))
        headDamage.dmg_dir = headDamage.dmg_force:Angle()
        -- Use the normal fragment-once guard, wound caps and skeleton mask.
        if gore_mod_dismember_limb(ragdoll, headName, headDamage) ~= true then
            -- A head already missing from an earlier cut still gets its skull.
            if goremod_ExposeSkeletonSubtree(ragdoll, head, headDamage) then
                goremod_NotifyCharpleCut(ragdoll, headDamage)
            end
        end
    end
end

function goremod_TryShockDeathEffect(ragdoll, owner, damage)
    if not Enabled() or not IsValid(ragdoll) or not IsValid(owner) or not owner:IsNPC() then return false end
    local kind = tonumber(damage and damage.dmg_type) or 0
    if (bit.band(kind, DMG_SHOCK) == 0 and not (damage and damage.stunstick == true)) or bit.band(kind, DMG_DISSOLVE) ~= 0
        or bit.band(kind, DMG_SLASH) ~= 0 then return false end
    if ragdoll.goremod_shock_death then return true end

    ragdoll.goremod_shock_death = true
    -- Capture intact bone offsets before the timer moves the physical head;
    -- server render matrices can lag behind the convulsing physics bodies.
    local head = ragdoll:LookupBone("ValveBiped.Bip01_Head1")
    if head ~= nil and goremod_CaptureSkeletonPose then goremod_CaptureSkeletonPose(ragdoll, head) end
    ragdoll:SetNWBool("LambdaGore_ShockDeath", true)
    ragdoll:SetMaterial("models/charple/charple1_sheet")
    if ragdoll.SetBloodColor then ragdoll:SetBloodColor(DONT_BLEED) end

    local headDamage = {
        -- Snapshot our effect data; the delayed explosion must not reuse a
        -- caller's damage table that another death effect may have changed.
        dmg_type = bit.bor(kind, DMG_SHOCK),
        dmg_force = damage.dmg_force or vector_origin, dmg_dir = damage.dmg_dir or angle_zero,
        dmg_total_damege = damage.dmg_total_damege or 0, slice = false,
        goremod_skeleton_allowed = true, goremod_shock_head_gibs = true, no_blood = true
    }

    local timerName = "LambdaGore_ShockDeath_" .. ragdoll:EntIndex()
    local pulses = 0
    ragdoll:CallOnRemove("LambdaGore_StopShockDeath", function() timer.Remove(timerName) end)
    timer.Create(timerName, 0.3, 10, function()
        if not IsValid(ragdoll) or not Enabled() then timer.Remove(timerName) return end
        pulses = pulses + 1
        -- Five 0.3-second pulses: explode once after 1.5 seconds, using the
        -- existing timer so removal or disabling the option also cancels it.
        if pulses == 5 then
            ExplodeHead(ragdoll, headDamage)
        end
        for index = 1, ragdoll:GetPhysicsObjectCount() - 1 do
            local physics = ragdoll:GetPhysicsObjectNum(index)
            if IsValid(physics) and physics:IsMotionEnabled() then
                physics:Wake()
                physics:AddVelocity(VectorRand() * 320)
            end
        end
        ragdoll:EmitSound("DoSpark")
        local effect = EffectData()
        effect:SetOrigin(ragdoll:GetPos())
        effect:SetEntity(ragdoll)
        effect:SetScale(50)
        effect:SetMagnitude(10)
        effect:SetRadius(10)
        util.Effect("TeslaHitBoxes", effect, true, true)
    end)
    return true
end
