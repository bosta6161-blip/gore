local ply=Entity(1)
if not IsValid(ply) or not ply:IsPlayer() then return end
local report={started=os.time(),cuts={},samples={}}
local function Save() file.Write("goremod_legacy_skeleton_test.json",util.TableToJSON(report,true)) end
local tool=ply:GetTool("ragdoll_gib_tool")
if not tool then report.error="Missing Ragdoll Gib Tool" Save() return end
local objects,cleanLimbs,skeletonLimbs={},{},{}
local option=GetConVar("goremod_skeleton_EXPEREMENTAL")
local originalOption=option:GetString()
if not option:GetBool() then RunConsoleCommand("goremod_skeleton_EXPEREMENTAL","1") end
local flat=Angle(0,ply:EyeAngles().y,0)
local function Spawn(side,label)
    local point=ply:GetPos()+flat:Forward()*145+flat:Right()*side
    local trace=util.TraceLine({start=point+Vector(0,0,50),endpos=point-Vector(0,0,8192),filter=ply,mask=MASK_SOLID_BRUSHONLY})
    if not trace.Hit then report.error="No ground" return end
    local rag=ents.Create("prop_ragdoll")
    rag:SetModel("models/kleiner.mdl") rag:SetPos(trace.HitPos+Vector(0,0,20)) rag:SetAngles(flat) rag:Spawn()
    rag:SetNWBool("GoreLegacySkeletonTest",true) rag.GoreTestLabel=label
    objects[#objects+1]=rag
    gore_mod_ApplyCorpseEffects(rag)
    return rag,trace.HitPos.z
end
local clean,cleanGround=Spawn(-100,"clean_source")
local skeleton,skeletonGround=Spawn(100,"skeleton_source")
report.cleanGround=cleanGround report.skeletonGround=skeletonGround
local function Cut(target,boneName,bucket)
    local row={bone=boneName,target=IsValid(target) and target:EntIndex() or -1}
    report.cuts[#report.cuts+1]=row
    if not IsValid(target) then row.error="Invalid target" Save() return end
    local bone=target:LookupBone(boneName)
    local index=bone and goremod_GetSlicePhysBone(target,bone)
    local phys=index~=nil and target:GetPhysicsObjectNum(index)
    if not IsValid(phys) then row.error="Invalid bone" Save() return end
    local before={} for _,limb in ipairs(limb_ragdoll_count) do before[limb]=true end
    local ok,result=pcall(tool.RightClick,tool,{Entity=target,PhysicsBone=index,HitPos=phys:GetPos(),Hit=true,HitWorld=false,HitNormal=Vector(0,0,1)})
    row.ok=ok row.result=tostring(result) row.created=0
    if not ok then row.error=tostring(result) end
    for _,limb in ipairs(limb_ragdoll_count) do
        if IsValid(limb) and not before[limb] then
            row.created=row.created+1
            limb:SetNWBool("GoreLegacySkeletonTest",true)
            limb.GoreTestLabel=target.GoreTestLabel.."/"..boneName
            objects[#objects+1]=limb bucket[#bucket+1]=limb
        end
    end
    Save()
end
for index,bone in ipairs({"ValveBiped.Bip01_L_UpperArm","ValveBiped.Bip01_R_UpperArm","ValveBiped.Bip01_L_Thigh","ValveBiped.Bip01_R_Thigh","ValveBiped.Bip01_Spine2"}) do
    timer.Simple(index*0.3,function() Cut(clean,bone,cleanLimbs) end)
end
timer.Simple(1.9,function() Cut(cleanLimbs[1],"ValveBiped.Bip01_L_Forearm",cleanLimbs) end)
timer.Simple(0.2,function()
    if not IsValid(skeleton) then return end
    local head=skeleton:LookupBone("ValveBiped.Bip01_Head1")
    local index=goremod_GetSlicePhysBone(skeleton,head)
    local phys=skeleton:GetPhysicsObjectNum(index)
    report.originalHeadMass=phys:GetMass()
    local ok,result=pcall(gore_mod_dismember_limb,skeleton,"ValveBiped.Bip01_Head1",{dmg_type=DMG_ACID,slice=false,no_limb_falloff=true,no_blood=true,dmg_force=vector_origin,dmg_dir=angle_zero,dmg_pos=phys:GetPos(),dmg_total_damege=100})
    report.exposeOK=ok report.exposeResult=tostring(result)
    report.exposedHead=goremod_IsExposedSkeletonPhysics(skeleton,index)
    Save()
end)
timer.Simple(1,function() Cut(skeleton,"ValveBiped.Bip01_Spine2",skeletonLimbs) end)
timer.Simple(2.2,function() Cut(skeletonLimbs[1],"ValveBiped.Bip01_R_UpperArm",skeletonLimbs) end)
for _,delay in ipairs({4,8,14}) do
    timer.Simple(delay,function()
        local sample={time=delay,bodies={}}
        for _,entity in ipairs(objects) do
            if IsValid(entity) then
                local root=entity.main_bone_sigma or entity:TranslatePhysBoneToBone(0)
                local index=goremod_GetSlicePhysBone(entity,root)
                local phys=index~=nil and entity:GetPhysicsObjectNum(index)
                if IsValid(phys) then
                    local row={entity=entity:EntIndex(),label=entity.GoreTestLabel,z=phys:GetPos().z,speed=phys:GetVelocity():Length(),rootMass=phys:GetMass(),rootMotion=phys:IsMotionEnabled(),hidden=0,hiddenErrors=0,exposed={}}
                    for i=0,entity:GetPhysicsObjectCount()-1 do
                        local body=entity:GetPhysicsObjectNum(i)
                        if goremod_IsExposedSkeletonPhysics(entity,i) then
                            row.exposed[#row.exposed+1]={index=i,mass=body:GetMass(),motion=body:IsMotionEnabled(),gravity=body:IsGravityEnabled(),collision=body:IsCollisionEnabled(),z=body:GetPos().z}
                        elseif goremod_IsHiddenPhysBone(entity,i) then
                            row.hidden=row.hidden+1
                            if body:IsMotionEnabled() or body:IsGravityEnabled() or body:IsCollisionEnabled() or body:GetMass()>0.11 then row.hiddenErrors=row.hiddenErrors+1 end
                        end
                    end
                    local layer=entity.goremod_bonemerge_skeleton
                    if IsValid(layer) then row.bonemergeClass=layer:GetClass() row.bonemergeSolid=layer:GetSolid() row.bonemergePhysics=layer:GetPhysicsObjectCount() end
                    sample.bodies[#sample.bodies+1]=row
                end
            end
        end
        report.samples[#report.samples+1]=sample Save()
    end)
end
timer.Simple(20,function()
    for _,entity in ipairs(objects) do if IsValid(entity) and entity:GetNWBool("GoreLegacySkeletonTest") then entity:Remove() end end
    if GetConVar("goremod_skeleton_EXPEREMENTAL"):GetString()~=originalOption then RunConsoleCommand("goremod_skeleton_EXPEREMENTAL",originalOption) end
    report.cleaned=true Save()
end)
Save() print("GORE_LEGACY_SKELETON_TEST_STARTED")
