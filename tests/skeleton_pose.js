const fs=require('fs'),path=require('path');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require(process.env.BUILDMOD_TEST_RUNTIME);
const read=name=>fs.readFileSync(path.resolve(__dirname,'../lua',name),'utf8');
const client=read('autorun/client/gore_mod_debug_charple.lua');
const reader=client.slice(client.indexOf('local function ReadPhysicsPoses('),client.indexOf('local function DrawLayer('));
const source=`
${fs.readFileSync(path.join(__dirname,'fixtures/skeleton_policy.lua'),'utf8')}
function IsValid(v) return type(v)=="table" and v.valid~=false end
function isnumber(v) return type(v)=="number" end
function istable(v) return type(v)=="table" end
function ErrorNoHalt(message) error(message) end
function CurTime() return 100 end
local vec={} vec.__index=vec
function Vector(x,y,z) return setmetatable({x=x or 0,y=y or 0,z=z or 0},vec) end
function vec:LengthSqr() return self.x*self.x+self.y*self.y+self.z*self.z end
function vec:DistToSqr(other) return (self.x-other.x)^2+(self.y-other.y)^2+(self.z-other.z)^2 end
function Angle(p,y,r) return {p=p or 0,y=y or 0,r=r or 0} end
function WorldToLocal(pos,ang,origin,rotation)
 local x,y,z=pos.x-origin.x,pos.y-origin.y,pos.z-origin.z
 local a=math.rad(rotation.y)
 return Vector(x*math.cos(a)+y*math.sin(a),-x*math.sin(a)+y*math.cos(a),z),Angle(ang.p-rotation.p,ang.y-rotation.y,ang.r-rotation.r)
end
function LocalToWorld(pos,ang,origin,rotation)
 local a=math.rad(rotation.y)
 return Vector(origin.x+pos.x*math.cos(a)-pos.y*math.sin(a),origin.y+pos.x*math.sin(a)+pos.y*math.cos(a),origin.z+pos.z),
  Angle(ang.p+rotation.p,ang.y+rotation.y,ang.r+rotation.r)
end
local payloads,payloadCount={},0
util={TableToJSON=function(value) payloadCount=payloadCount+1 local key='payload'..payloadCount payloads[key]=value return key end,
 CRC=function() return '123' end,JSONToTable=function(value) return payloads[value] end}
local names={[0]='pelvis',[1]='upper_torso',[2]='head',[3]='arm'}
local parents={[0]=-1,[1]=0,[2]=1,[3]=1}
local originalPositions={[0]=Vector(),[1]=Vector(0,0,40),[2]=Vector(0,0,70),[3]=Vector(10,0,40)}
local function body(mapping)
 local rag={mapping=mapping or {[0]=0,[1]=1,[2]=2,[3]=3},physics={},scales={},network={}}
 for i=0,3 do
  rag.scales[i]=Vector(1,1,1)
  rag.physics[i]={position=originalPositions[i],rotation=Angle(),GetPos=function(self) return self.position end,GetAngles=function(self) return self.rotation end}
 end
 function rag:IsRagdoll() return true end
 function rag:GetModel() return 'same.mdl' end
 function rag:GetBoneCount() return 4 end
 function rag:GetBoneName(bone) return names[bone] end
 function rag:GetBoneParent(bone) return parents[bone] end
 function rag:GetChildBones(bone) return bone==0 and {1} or (bone==1 and {2,3} or {}) end
 function rag:LookupBone(name) for bone,value in pairs(names) do if value==name then return bone end end end
 function rag:GetPhysicsObjectNum(index) return self.physics[index] end
 function rag:GetPhysicsObjectCount() return 4 end
 function rag:GetManipulateBoneScale(bone) return self.scales[bone] end
 function rag:ManipulateBoneScale(bone,value) self.scales[bone]=value end
 function rag:GetBonePosition(bone)
  if self.badHeadCache and bone==2 then return Vector(),Angle() end
  if self.scales[bone]:LengthSqr()==0 then return Vector(),Angle() end
  return originalPositions[bone],Angle()
 end
 function rag:GetBoneMatrix(bone)
  return {GetScale=function() return Vector(1,1,1) end,
   GetTranslation=function() return (self.matrixHead and bone==2) and self.matrixHead or ((self.badHeadCache and bone==2) and Vector() or originalPositions[bone]) end,
   GetAngles=function() return Angle() end}
 end
 function rag:SetNWString(name,value) self.network[name]=value end
 function rag:SetNWBool(name,value) self.network[name]=value end
 function rag:GetNWString(name,default) return self.network[name] or default end
 return rag
end
function goremod_GetSlicePhysBone(rag,bone) return rag.mapping[bone] end
function gore_mod_colideBone() end
${read('gore_mod/skeleton.lua')}
${read('gore_mod/skeleton_pose.lua')}
function goremod_SpawnBonemergeSkeleton() end
local original=body()
original.badHeadCache=true
original.goremod_skeleton_pose_format=1
original.goremod_skeleton_poses={[2]={physics=1,offset=Vector(0,0,-40),angles=Angle()}}
assert(goremod_CaptureSkeletonPose(original,2) and goremod_CaptureSkeletonPose(original,3))
assert(original.goremod_skeleton_poses[2].physics==1 and original.goremod_skeleton_poses[2].offset.z==30,
 'Exposed heads must anchor to the surviving torso, not the removed head physics or collapsed flesh matrix')
local shock=body()
shock.goremod_shock_death=true
shock.matrixHead=Vector(0,0,58)
shock.goremod_skeleton_pose_format=2
shock.goremod_skeleton_poses={[2]={physics=2,offset=Vector(0,0,-12),angles=Angle()}}
function shock:GetBoneName(bone) return bone==2 and "ValveBiped.Bip01_Head1" or names[bone] end
assert(goremod_CaptureSkeletonPose(shock,2))
assert(shock.goremod_skeleton_poses[2].offset.z==0,"Shock skull must discard even small stale render offsets below the physical head")
assert(shock.goremod_skeleton_poses[2].physics==2,"Shock skull must follow its own retained physical head")
shock.physics[2].position=Vector(20,0,90)
shock.badHeadCache=true
assert(goremod_CaptureSkeletonPose(shock,2))
local skull=shock.goremod_skeleton_poses[2]
local skullPos=LocalToWorld(skull.offset,skull.angles,shock.physics[2]:GetPos(),shock.physics[2]:GetAngles())
assert(skullPos.x==20 and skullPos.z==90,"Delayed shock must retain the intact offset despite stale render cache")
local precise=body() precise.badHeadCache=true precise.matrixHead=Vector(0,0,74)
assert(goremod_CaptureSkeletonPose(precise,2) and precise.goremod_skeleton_poses[2].offset.z==34,
 'A valid render matrix must preserve a model-specific bone offset rather than snapping every skull to the physics center')
original.scales[2]=Vector() original.scales[3]=Vector()
original.physics[1].position=Vector(0,0,60)
original.goremod_skeleton_model='same.mdl' original.goremod_skeleton_bones={[2]=true,[3]=true}
local detached=body({[0]=0,[1]=3,[2]=1,[3]=2})
detached.physics[3].position=Vector(100,0,100) detached.physics[3].rotation=Angle(0,90,0)
assert(goremod_TransferSkeletonBones(original,detached,1))
assert(detached.goremod_skeleton_poses[2].physics==3,
 'Split ragdolls must rebase the pose to their own root physics index')
${reader}
function HasLayer(owner) return owner.layer == true end
function shock:GetNWBool(name) return name=="LambdaGore_ShockDeath" or (self.layer and name=="LambdaGore_SkeletonHeadOnly") end
function shock:LookupBone(name) if name=="ValveBiped.Bip01_Head1" then return 2 end end
function shock:IsNPC() return false end
function shock:IsDormant() return false end
function shock:SetupBones() end
function shock:TranslatePhysBoneToBone(index) return index end
shock.physics[2].position=Vector(20,0,90) shock.physics[2].rotation=Angle(0,90,0)
function shock:GetBoneMatrix(bone)
 return {GetScale=function() return Vector(1,1,1) end,
  GetTranslation=function() return Vector(21,2,94) end,GetAngles=function() return Angle(0,120,0) end}
end
shock.scales[2]=Vector(1,1,1)
local visual=CaptureShockHeadPose(shock)
assert(visual and visual.poses[2].physics==2)
local calibrated=visual.poses[2]
assert(math.abs(calibrated.offset.x-2)<0.001 and math.abs(calibrated.offset.y+1)<0.001 and calibrated.offset.z==4)
assert(calibrated.angles.y==30,"Physical head rotation must retain the intact render bone's relative rotation")
shock.physics[2].position=Vector(100,20,30) shock.physics[2].rotation=Angle(0,180,0)
local aligned,rotation=LocalToWorld(calibrated.offset,calibrated.angles,shock.physics[2]:GetPos(),shock.physics[2]:GetAngles())
assert(math.abs(aligned.x-98)<0.001 and math.abs(aligned.y-21)<0.001 and aligned.z==34 and rotation.y==210,
 "The visual skull must keep its model-specific offset and orientation while the physical head moves")
shock.scales[2]=Vector()
assert(CaptureShockHeadPose(shock)==nil,"A collapsed head must never overwrite the intact visual calibration")
shock.scales[2]=Vector(1,1,1) shock.layer=true
assert(CaptureShockHeadPose(shock)==nil,"An exposed skull must not recapture the flesh matrix before scale replication arrives")
local entry={}
ReadPhysicsPoses(detached,entry)
local head,arm=entry.physicsPoses[2],entry.physicsPoses[3]
local anchor=detached:GetPhysicsObjectNum(head.physics)
local pos=LocalToWorld(head.offset,head.angles,anchor:GetPos(),anchor:GetAngles())
assert(math.abs(pos.x-100)<0.001 and math.abs(pos.z-130)<0.001,
 'The head must follow the moved torso instead of floating at its old position')
pos=LocalToWorld(arm.offset,arm.angles,anchor:GetPos(),anchor:GetAngles())
assert(math.abs(pos.x-100)<0.001 and math.abs(pos.y-10)<0.001 and math.abs(pos.z-100)<0.001,
 'The exposed arm must rotate with the detached torso')
anchor.position=Vector(100,0,150)
pos=LocalToWorld(head.offset,head.angles,anchor:GetPos(),anchor:GetAngles())
assert(math.abs(pos.z-180)<0.001,'Saved offsets must follow live physics without recapturing collapsed bone matrices')
assert(original.scales[2]:LengthSqr()==0 and original.scales[3]:LengthSqr()==0)
print('OK: pre-cut pose capture, surviving physics anchors, rebased split pose, client packet decoding and moving/rotating torso alignment')
`;
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
if(lauxlib.luaL_dostring(L,to_luastring(source))!==lua.LUA_OK) throw new Error(to_jsstring(lua.lua_tostring(L,-1)));
