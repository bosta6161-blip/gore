-- Shared order keeps the persistent network mask identical on both realms.
LambdaGoreLiveLimbs = {
    {id = "RightArm", hitgroup = HITGROUP_RIGHTARM, bones = {"R_UpperArm", "R_Forearm", "R_Hand"}},
    {id = "LeftArm", hitgroup = HITGROUP_LEFTARM, bones = {"L_UpperArm", "L_Forearm", "L_Hand"}},
    {id = "RightLeg", hitgroup = HITGROUP_RIGHTLEG, bones = {"R_Thigh", "R_Calf", "R_Foot"}},
    {id = "LeftLeg", hitgroup = HITGROUP_LEFTLEG, bones = {"L_Thigh", "L_Calf", "L_Foot"}}
}
for groupIndex, group in ipairs(LambdaGoreLiveLimbs) do
    group.flags, group.mask = {}, 0
    for joint, suffix in ipairs(group.bones) do
        group.bones[joint] = "ValveBiped.Bip01_" .. suffix
        group.flags[joint] = 2 ^ ((groupIndex - 1) * 3 + joint - 1)
        group.mask = group.mask + group.flags[joint]
    end
end
