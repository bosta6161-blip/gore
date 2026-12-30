-- Cap models and offsets adapted from Zippy Gore Mod Enhanced/dismemberment.lua.
-- Keep cut positions in the surviving parent's space before hiding any bones.
local function Enabled()
    local cv = GetConVar("goremod_gap_variation")
    return cv and cv:GetInt() == 1
end

function goremod_CaptureGapPose(entity, boneName, damage)
    if not IsValid(entity) then return end
    local bone = entity:LookupBone(boneName)
    if not bone or bone <= 0 then return end
    entity.goremod_gap_poses = entity.goremod_gap_poses or {}
    if entity.goremod_gap_poses[boneName] then return end
    local parent = entity:GetBoneParent(bone)
    if not parent or parent < 0 then return end
    local position, angles = entity:GetBonePosition(bone)
    local parentPos, parentAngles = entity:GetBonePosition(parent)
    if not position or not angles or not parentPos or not parentAngles then return end
    local offset = WorldToLocal(position, angles, parentPos, parentAngles)
    if offset:LengthSqr() > 1225 then offset = offset:GetNormalized() * 5 end
    entity.goremod_gap_poses[boneName] = {parent = parent, offset = offset,
        sliced = damage and damage.slice == true,
        damage = damage and (damage.dmg_total_damege or damage.dmg or 0) or 0}
    entity.goremod_gap_poses[boneName].damageData = {dmg_type = damage and damage.dmg_type or 0,
        stunstick = damage and damage.stunstick == true,
        dmg_total_damege = damage and (damage.dmg_total_damege or damage.dmg or 0) or 0}
end

local body = {}
local function Add(bone, model, angles, offset, scale)
    body["ValveBiped.Bip01_" .. bone] = {model = model, angles = angles, offset = offset, scale = scale or Vector(1, 1, 1)}
end
Add("R_Thigh", "models/limbspartial/thighright.mdl", Angle(-90,-90,0), Vector(0.5,-7,-2))
Add("L_Thigh", "models/limbspartial/thighleft.mdl", Angle(-90,-90,0), Vector(-0.5,-7,-2))
Add("Spine2", "models/torsopartial/abdomenvar.mdl", Angle(0,90,90), Vector(-7,2,0), Vector(1.1,1.1,1.1))
Add("R_Forearm", "models/limbspartial/elbowright.mdl", Angle(-90,0,0), Vector(0.5,0,0.7))
Add("L_Forearm", "models/limbspartial/elbowleft.mdl", Angle(-90,0,0), Vector(0.5,0,-0.7))
Add("L_Calf", "models/limbspartial/kneeleft.mdl", Angle(90,90,-90), Vector())
Add("R_Calf", "models/limbspartial/kneeright.mdl", Angle(-90,-90,90), Vector())
Add("R_UpperArm", "models/limbspartial/shoulderpartial2.mdl", Angle(90,110,0), Vector(-1,-6.5,-1))
Add("L_UpperArm", "models/limbspartial/shoulderpartial1.mdl", Angle(-90,-75,0), Vector(-1,-7,1))
Add("L_Foot", "models/gore/lleg_legpartfootl002.mdl", Angle(-90,0,0), Vector(-22,2,2), Vector(1.2,1.2,1.2))
Add("R_Foot", "models/gore/rleg_legpartfootr002.mdl", Angle(-90,0,0), Vector(-22,-2,3), Vector(1.2,1.2,1.2))
Add("L_Hand", "models/limbspartial/handl.mdl", Angle(45,90,90), Vector(-5,0,0))
Add("R_Hand", "models/limbspartial/handr.mdl", Angle(-45,90,90), Vector(-5,0,0))

function goremod_CreateZippyGap(entity, boneName, detached)
    if not Enabled() or not IsValid(entity) or entity.nogap then return false end
    local bone = entity:LookupBone(boneName)
    if not bone or bone <= 0 then return false end
    local pose = entity.goremod_gap_poses and entity.goremod_gap_poses[boneName]
    local definition = body[boneName] and table.Copy(body[boneName])
    local anchor, position
    if detached then
        anchor, position = bone, Vector()
        definition = {model = "models/mosi/fnv/props/gore/meatbit03.mdl", angles = Angle(), scale = Vector(3,3,3)}
        if boneName == "ValveBiped.Bip01_Spine2" then
            definition = {model = "models/torsopartial/torsovar.mdl", angles = Angle(0,90,90), scale = Vector(1,1,1)}
        end
    else
        if not pose then return false end
        anchor, position = pose.parent, pose.offset
        local model = string.lower(entity:GetModel() or "")
        local female = string.find(model, "female", 1, true)
        local namedFemale = string.find(model, "alyx", 1, true) or string.find(model, "mossman", 1, true)
        if boneName == "ValveBiped.Bip01_Head1" then
            local complete = pose.sliced or pose.damage >= 300
            definition = {model = "models/headpartial/headpartial" .. (complete and 5 or math.random(1,4)) .. ".mdl",
                angles = Angle(0,-70,-90), scale = Vector(1,1,1), offset = Vector(complete and -1 or -2,-2,0)}
            if female or namedFemale then
                definition.offset = Vector(complete and -2 or (female and -4.5 or -4), namedFemale and 0 or -2, 0)
                if complete then definition.angles = Angle(0,-60,-90) end
            end
        elseif (boneName == "ValveBiped.Bip01_R_Thigh" or boneName == "ValveBiped.Bip01_L_Thigh") and (female or namedFemale) then
            definition.scale = Vector(0.8,0.8,0.8)
            definition.offset = Vector(boneName == "ValveBiped.Bip01_R_Thigh" and 1 or -1,-5,-1)
        end
        if not definition then return false end
        position = position + definition.offset
    end
    if not anchor or anchor < 0 then return false end
    -- A cap must never follow a hidden/destroyed bone or leave its detached subtree.
    if entity:GetManipulateBoneScale(anchor):LengthSqr() == 0 then return true end
    if entity.slice_gib and entity.slice_gib[anchor] ~= anchor then return true end
    if not file.Exists(definition.model, "GAME") then return false end
    local cap = ents.Create("prop_dynamic")
    if not IsValid(cap) then return false end
    cap:SetModel(definition.model)
    cap:Spawn()
    cap:SetNotSolid(true)
    cap:DrawShadow(false)
    if detached then
        -- These cap meshes are not centered on their model origin. Compensate
        -- in bone-local space after scaling and rotating the mesh center, so
        -- every detached joint is sealed at its own cut point.
        local mins, maxs = cap:GetModelBounds()
        if mins and maxs then
            local center = (mins + maxs) * 0.5
            center = Vector(center.x * definition.scale.x, center.y * definition.scale.y, center.z * definition.scale.z)
            center:Rotate(definition.angles)
            position = position - center
        end
    end
    cap:ManipulateBoneScale(0, definition.scale)
    cap:FollowBone(entity, anchor)
    cap:SetLocalAngles(definition.angles)
    cap:SetLocalPos(position)
    cap.bonename_parent, cap.is_gap = boneName, true
    entity:DeleteOnRemove(cap)
    goremod_ApplyGapBloodMaterial(cap, entity)
    return true
end
