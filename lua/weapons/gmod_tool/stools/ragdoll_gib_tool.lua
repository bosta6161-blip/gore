TOOL.Name = "Ragdoll gib tool"
TOOL.Category = "Poser"

if CLIENT then
    TOOL.Information = {{name = "left"}, {name = "right"}, {name = "reload"}}
    language.Add("tool.ragdoll_gib_tool.name", "Ragdoll gib tool")
    language.Add("tool.ragdoll_gib_tool.desc", "Destroy or sever ragdoll and living NPC limbs")
    language.Add("tool.ragdoll_gib_tool.left", "Destroy the targeted limb")
    language.Add("tool.ragdoll_gib_tool.right", "Sever the targeted limb")
    language.Add("tool.ragdoll_gib_tool.reload", "Gib the entire ragdoll")
end

local function ValidTarget(trace)
    local ent = trace and trace.Entity
    return IsValid(ent) and ((ent:IsNPC() and ent:Health() > 0)
        or (ent:IsRagdoll() and not ent:IsNPC() and not ent:IsNextBot()))
end

local function UseLivingNPC(tool, ent, trace, mode)
    if mode == "reload" then return false end
    local selected, distance
    for _, group in ipairs(LambdaGoreLiveLimbs) do
        if not trace.HitGroup or trace.HitGroup == 0 or trace.HitGroup == group.hitgroup then
            for _, name in ipairs(group.bones) do
                local bone = ent:LookupBone(name)
                local position = bone and bone >= 0 and ent:GetBonePosition(bone)
                if position then
                    local squared = position:DistToSqr(trace.HitPos)
                    if not distance or squared < distance then selected, distance = name, squared end
                end
            end
        end
    end
    if not selected then return false end
    return goremod_DismemberLivingNPC(ent, selected, {
        dmg_pos = trace.HitPos, dmg_force = mode == "right" and Vector(0, 0, 1800) or vector_origin,
        dmg_dir = angle_zero, dmg_type = mode == "right" and DMG_SLASH or DMG_GENERIC,
        dmg = 100, dmg_total_damege = 100, no_tiny_gibs = true, slice = mode == "right"
    }, tool:GetOwner())
end

local function SelectBone(ent, trace)
    local function Available(physBone)
        if not isnumber(physBone) or physBone < 0 or physBone % 1 ~= 0
            or physBone >= ent:GetPhysicsObjectCount() then return false end
        local bone = ent:TranslatePhysBoneToBone(physBone)
        return isnumber(bone) and bone >= 0 and IsValid(ent:GetPhysicsObjectNum(physBone))
            and (not ent.gib_bone or ent.gib_bone[physBone] ~= physBone)
            and (not ent.goremod_bone_to_ignore or ent.goremod_bone_to_ignore[bone] ~= bone)
    end
    local physBone = trace.PhysicsBone
    if not Available(physBone) then physBone = gore_mod_GetClosestPhysBone_on_ragdoll(ent, trace.HitPos) end
    if not Available(physBone) then return end
    local bone = ent:TranslatePhysBoneToBone(physBone)
    local name = ent:GetBoneName(bone)
    if not isstring(name) or name == "" or name == "__INVALIDBONE__" then return end
    return bone, name
end

local function UseTool(tool, trace, mode)
    if not ValidTarget(trace) then return false end
    if CLIENT then return true end
    local ent = trace.Entity
    if not GetConVar("goremod_enable"):GetBool() or goremod_model_gap_blacklist[ent:GetModel()]
        or ent.goremod_is_gibbed then return false end
    if ent:IsNPC() then return UseLivingNPC(tool, ent, trace, mode) end
    gore_mod_ApplyCorpseEffects(ent)
    if mode == "reload" then
        gore_mod_gib_ragdolll(ent, vector_origin, true)
        return true
    end
    local bone, name = SelectBone(ent, trace)
    if bone == nil then return false end
    local damage = {
        dmg_pos = trace.HitPos, dmg_force = mode == "right" and Vector(0, 0, 1800) or vector_origin,
        dmg_dir = angle_zero, dmg_type = mode == "right" and DMG_SLASH or DMG_GENERIC,
        dmg = 100, dmg_total_damege = 100, slice = mode == "right"
    }
    if bone == 0 then
        -- The root has no surviving parent for a severed limb or wound cap.
        if mode == "right" then return false end

        goremod_gib_corpse_and_limbs(ent,bone,damage)

        hook.Call( "noob_gore_on_gib_destroid", nil,ent,ent:GetBoneName(bone),damage) --call this hook to make gibs based on bone name
        ent:EmitSound( "noob_dev2323/kf2_totalgib.wav", 105, 100, 1, CHAN_AUTO ) -- Same as below
        goremod_CreateSkeletonRemnant(ent, damage)
        ent:Remove()
        return true
    end
    if gore_mod_dismember_limb(ent, name, damage) == false then return false end
    if IsValid(ent) then ent:EmitSound("garrysmod/save_load" .. math.random(1, 3) .. ".wav", 75, 100, 0.4) end
    return true
end

function TOOL:LeftClick(trace) return UseTool(self, trace, "left") end
function TOOL:RightClick(trace) return UseTool(self, trace, "right") end
function TOOL:Reload(trace) return UseTool(self, trace, "reload") end

function TOOL.BuildCPanel(panel)
    panel:AddControl("Header", {
        Text = "Ragdoll gib tool",
        Description = "Left click destroys a limb. Right click severs it. Also works on living NPC arms/legs with Live Dismemberment enabled. Reload gibs a ragdoll; it does not kill living NPCs."
    })
end
