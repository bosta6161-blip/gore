if CLIENT then return end

-- Restore the pre-skeleton treatment of hidden ragdoll bodies without
-- applying that treatment to visible flesh or exposed skeletal physics.
timer.Remove("LambdaGore_HiddenLimbFollow")
LambdaGoreHiddenLimbPhysics = nil
goremod_TrackHiddenLimbBone = nil
goremod_UntrackHiddenLimbBone = nil

function goremod_IsHiddenPhysBone(owner, index)
    if not IsValid(owner) or not isnumber(index) or index < 0 or index % 1 ~= 0
        or index >= owner:GetPhysicsObjectCount() then return false end
    local bone = owner:TranslatePhysBoneToBone(index)
    if not isnumber(bone) or bone < 0 or bone % 1 ~= 0 then return false end
    if goremod_IsExposedSkeletonPhysics(owner, index) then return false end
    -- A missing entry in an incomplete/empty mask is not a cut. Only a valid
    -- limb subtree or an explicit removal marker can designate a hidden body.
    local main = owner.main_bone_sigma
    local limbMask = isnumber(main) and owner.slice_gib and owner.slice_gib[main] == main
    return (owner.gib_bone and owner.gib_bone[index] == index)
        or (owner.goremod_bone_to_ignore and owner.goremod_bone_to_ignore[bone] == bone)
        or (limbMask and owner.slice_gib[bone] ~= bone) or false
end

local function OriginalState(owner, index, physics)
    owner.goremod_phys_original_states = owner.goremod_phys_original_states or {}
    local state = owner.goremod_phys_original_states[index]
    if not state or state.object ~= physics then
        local oldGravity = owner.goremod_phys_gravity_states and owner.goremod_phys_gravity_states[index]
        local gravity = physics:IsGravityEnabled()
        if oldGravity and oldGravity.object == physics then gravity = oldGravity.enabled end
        state = {object = physics, mass = physics:GetMass(), motion = physics:IsMotionEnabled(),
            gravity = gravity, contents = physics:GetContents(), collision = physics:IsCollisionEnabled(), hidden = false}
        owner.goremod_phys_original_states[index] = state
    end
    return state
end

function goremod_DetachLimbRoot(owner, index)
    local physics = owner:GetPhysicsObjectNum(index)
    if not IsValid(physics) then return end
    owner.goremod_limb_root_constraints = owner.goremod_limb_root_constraints or {}
    if owner.goremod_limb_root_constraints[index] == physics then return end
    -- Only the joint at the cut: otherwise freezing the hidden parent anchors
    -- the visible limb to that parent. Internal visible-limb joints stay intact.
    owner:RemoveInternalConstraint(index)
    owner.goremod_limb_root_constraints[index] = physics
end

function goremod_DetachHiddenPhysBone(owner, index, physics)
    if not IsValid(owner) or not goremod_IsHiddenPhysBone(owner, index) then return false end
    physics = physics or owner:GetPhysicsObjectNum(index)
    if not IsValid(physics) or owner:GetPhysicsObjectNum(index) ~= physics then return false end
    owner.goremod_hidden_constraint_cuts = owner.goremod_hidden_constraint_cuts or {}
    if owner.goremod_hidden_constraint_cuts[index] ~= physics then
        owner:RemoveInternalConstraint(index)
        owner.goremod_hidden_constraint_cuts[index] = physics
    end
    return true
end

function goremod_ApplyRagdollBonePhysics(owner, index)
    local physics = owner:GetPhysicsObjectNum(index)
    if not IsValid(physics) then return end
    local exposed = goremod_IsExposedSkeletonPhysics(owner, index)
    local hidden = not exposed and goremod_IsHiddenPhysBone(owner, index)
    local states = owner.goremod_phys_original_states
    local previous = states and states[index]
    if not exposed and not hidden and not (previous and previous.object == physics and previous.hidden) then return end
    local state = OriginalState(owner, index, physics)
    if not hidden then
        if state.hidden then
            physics:SetMass(state.mass)
            physics:EnableGravity(state.gravity)
            physics:EnableMotion(state.motion)
            state.hidden = false
        end
        if exposed then
            physics:SetContents(CONTENTS_SOLID)
            physics:EnableCollisions(true)
        else
            physics:SetContents(state.contents)
            physics:EnableCollisions(state.collision)
        end
        return
    end
    -- This separate object cache also repairs bodies processed by an older
    -- Lua version whose hidden-state cache did not remove their constraints.
    if not goremod_DetachHiddenPhysBone(owner, index, physics) then return end
    if state.hidden then return end
    if physics:HasGameFlag(FVPHYSICS_PLAYER_HELD) then owner:ForcePlayerDrop() end
    -- As before skeleton support: remove the hidden body's joint, then make it
    -- non-solid, light and inert. Never freeze a still-connected hidden body.
    physics:SetContents(CONTENTS_EMPTY)
    physics:EnableCollisions(false)
    physics:SetMass(0.1)
    physics:EnableGravity(false)
    physics:EnableMotion(false)
    physics:Sleep()
    state.hidden = true
end
