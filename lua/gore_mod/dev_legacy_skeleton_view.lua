local center,origin
hook.Add("CalcView","GoreLegacySkeletonTest",function()
    if not center then
        local total,count=Vector(),0
        for _,entity in ipairs(ents.FindByClass("prop_ragdoll")) do
            if entity:GetNWBool("GoreLegacySkeletonTest") then total=total+entity:GetPos() count=count+1 end
        end
        if count<2 then return end
        center=total/count+Vector(0,0,10) origin=center+Vector(-210,120,200)
    end
    return {origin=origin,angles=(center-origin):Angle(),fov=85,drawviewer=false,drawviewmodel=false}
end)
hook.Add("PrePlayerDraw","GoreLegacySkeletonTest",function(ply) if ply==LocalPlayer() then return true end end)
hook.Add("PreDrawViewModel","GoreLegacySkeletonTest",function() return true end)
timer.Simple(21,function()
    hook.Remove("CalcView","GoreLegacySkeletonTest") hook.Remove("PrePlayerDraw","GoreLegacySkeletonTest") hook.Remove("PreDrawViewModel","GoreLegacySkeletonTest")
end)
