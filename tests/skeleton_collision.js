const fs=require('fs'),path=require('path');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require(process.env.BUILDMOD_TEST_RUNTIME);
const root=path.resolve(__dirname,'../lua/gore_mod');
const follow=fs.readFileSync(path.join(root,'hidden_limb_physics.lua'),'utf8');
const skeleton=fs.readFileSync(path.join(root,'skeleton.lua'),'utf8');
const functions=fs.readFileSync(path.join(root,'function.lua'),'utf8');
const collide=functions.slice(functions.indexOf('function gore_mod_colideBone('),functions.indexOf('hook.Add("PhysgunPickup"'));
const split=functions.slice(functions.indexOf('function goremod_gib_corpse_and_limbs('),functions.indexOf('function gore_mod_slice_gib('));
const nearest=functions.slice(functions.indexOf('function gore_mod_GetClosestPhysBone_on_ragdoll('),functions.indexOf('function gore_mod_colideBone(')).replace(/!(?!=)/g,'not ');
const source=`
function IsValid(v) return type(v)=="table" and v.valid~=false end
function isnumber(v) return type(v)=="number" end
function isstring(v) return type(v)=="string" end
${fs.readFileSync(path.join(__dirname,'fixtures/skeleton_policy.lua'),'utf8')}
local vec={} vec.__index=vec
function Vector(x,y,z) return setmetatable({x=x or 0,y=y or 0,z=z or 0},vec) end
function vec:LengthSqr() return self.x^2+self.y^2+self.z^2 end
function vec:DistToSqr(v) return (self.x-v.x)^2+(self.y-v.y)^2+(self.z-v.z)^2 end
local angle={p=0,y=0,r=0}
function WorldToLocal(pos,ang,origin) return Vector(pos.x-origin.x,0,0),ang end
function LocalToWorld(pos,ang,origin) return Vector(pos.x+origin.x,0,0),ang end
function ErrorNoHalt(message) error(message) end
CONTENTS_SOLID,CONTENTS_EMPTY,FVPHYSICS_PLAYER_HELD,COLLISION_GROUP_DEBRIS=1,0,4,1
local function physics(x)
 local p={position=Vector(x,0,0),mass=10,motion=true,collisions=true,gravity=true}
 function p:HasGameFlag() return false end
 function p:SetContents(v) self.contents=v end
 function p:EnableCollisions(v) self.collisions=v end
 function p:EnableMotion(v) self.motion=v end
 function p:GetMass() return self.mass end
 function p:SetMass(v) self.mass=v end
 function p:IsMotionEnabled() return self.motion end
 function p:GetContents() return self.contents or 1 end
 function p:IsCollisionEnabled() return self.collisions end
 function p:Sleep() self.sleeping=true end
 function p:IsGravityEnabled() return self.gravity end
 function p:EnableGravity(v) self.gravity=v end
 function p:GetPos() return self.position end
 function p:GetAngles() return angle end
 function p:SetPos(v) self.position=v end
 function p:SetAngles() end
 function p:GetVelocity() return Vector(2,0,0) end
 function p:SetVelocity(v) self.velocity=v end
 function p:Wake() self.awake=true end
 return p
end
local original={[0]=physics(0),[1]=physics(10)}
local body={model="source.mdl",count=3,gib_bone={[1]=1},network={},scales={[0]=Vector(1,1,1),[1]=Vector(),[2]=Vector()}}
function body:GetModel() return self.model end
function body:GetBoneCount() return self.count end
function body:GetBoneName(bone) return ({[0]='ValveBiped.Bip01_Pelvis',[1]='ValveBiped.Bip01_Head1',[2]='head_child',[3]='arm'})[bone] or ('bone'..bone) end
function body:GetChildBones(bone) return bone==1 and {2} or {} end
function body:GetBoneParent(bone) return ({[0]=-1,[1]=0,[2]=1,[3]=0})[bone] end
function body:TranslatePhysBoneToBone(index) return index end
function body:GetPhysicsObjectCount() return 2 end
function body:GetPhysicsObjectNum(index) return original[index] end
function body:SetNWString(name,value) self.network[name]=value end
function body:SetNWBool(name,value) self.network[name]=value end
function body:IsRagdoll() return true end
function body:LookupBone(name) return ({['ValveBiped.Bip01_Pelvis']=0,['ValveBiped.Bip01_Head1']=1})[name] end
function body:RemoveInternalConstraint(index) self.removed=self.removed or {} self.removed[index]=true end
function body:GetPos() return Vector() end
function body:GetAngles() return angle end
function body:GetManipulateBoneScale(bone) return self.scales[bone] end
function body:ManipulateBoneScale(bone,value) self.scales[bone]=value end
function body:GetBonePosition(bone)
 assert(self.scales[bone]:LengthSqr()>0,"Source pose must be read with zero scales temporarily restored")
 return Vector(bone*10,0,0),angle
end
gib_PhysBone_RAGDOLLS={} limb_ragdoll_count={}
${skeleton}
timer={Remove=function() end}
${follow}
${collide}
${nearest}
gore_mod_colideBone(body,1)
assert(original[1].collisions==false and original[1].contents==0 and original[1].gravity==false)
goremod_ExposeSkeletonSubtree(body,1)
assert(body.network.LambdaGore_SkeletonMask=="6" and body.network.LambdaGore_SkeletonModel=="source.mdl")
gore_mod_colideBone(body,1)
assert(original[1].collisions==true and original[1].contents==1 and original[1].motion and original[1].mass==10 and original[1].gravity==true)
-- Restore the original gravity setting, including custom rigs that began
-- with gravity disabled, rather than enabling it unconditionally.
local savedExposure=goremod_IsExposedSkeletonPhysics
local exposed=false
goremod_IsExposedSkeletonPhysics=function() return exposed end
local special=physics(20) special.gravity=false
local specialOwner={gib_bone={[0]=0},GetPhysicsObjectNum=function() return special end,GetPhysicsObjectCount=function() return 1 end,TranslatePhysBoneToBone=function() return 0 end,RemoveInternalConstraint=function() end}
gore_mod_colideBone(specialOwner,0)
exposed=true gore_mod_colideBone(specialOwner,0)
assert(special.gravity==false,"Revealing a skeleton must preserve an originally gravity-free physical body")
goremod_IsExposedSkeletonPhysics=savedExposure
assert(IsRemovedPhysBone(body,1)==false,"Exposed skeleton collision must remain grabbable")
assert(gore_mod_GetClosestPhysBone_on_ragdoll(body,Vector(10,0,0))==nil,
 "A skeleton hit must not redirect gore damage into intact neighbouring flesh")
assert(gore_mod_GetClosestPhysBone_on_ragdoll(body,Vector())==0)
body.count=800 goremod_MarkSkeletonBone(body,799) goremod_NetworkSkeletonBones(body)
assert(#body.network.LambdaGore_SkeletonMask==180 and #body.network.LambdaGore_SkeletonMask2==20)
body.count=3
body.count=4
assert(not goremod_MarkSkeletonBone(body,3,{dmg_type=DMG_SHOCK}) and not goremod_MarkSkeletonBone(body,0,{dmg_type=DMG_SHOCK}),
 "Shock must not reveal arm/leg or torso skeleton bones")
assert(goremod_MarkSkeletonBone(body,1,{dmg_type=DMG_SHOCK}) and goremod_MarkSkeletonBone(body,2,{dmg_type=DMG_SHOCK}),
 "Shock must allow the skull and head descendants")
assert(goremod_MarkSkeletonBone(body,3,{dmg_type=DMG_ACID}),"Acid must allow skeletons outside the head")
body.goremod_skeleton_bones[3]=nil body.count=3
goremod_SetSkeletonAppearance(body,{dmg_type=DMG_SHOCK})
assert(body.network.LambdaGore_SkeletonHeadOnly and body.network.LambdaGore_SkeletonMaterial=="models/charple/charple1_sheet")
goremod_SetSkeletonAppearance(body,{dmg_type=DMG_ACID})
assert(not body.network.LambdaGore_SkeletonHeadOnly and body.network.LambdaGore_SkeletonMaterial=="__native")
goremod_SetSkeletonAppearance(body,{dmg_type=2})
local remnant,created
ents={Create=function(class)
 assert(class=="prop_ragdoll") created=(created or 0)+1
 local entity={physics={[0]=physics(0),[1]=physics(10)}}
 function entity:SetModel(v) self.model=v end
 function entity:SetSkin(v) self.skin=v end
 function entity:SetMaterial(v) self.material=v end
 function entity:SetPos() end function entity:SetAngles() end function entity:Spawn() end
 function entity:SetCollisionGroup() end
 function entity:GetPhysicsObjectCount() return 2 end
 function entity:TranslatePhysBoneToBone(i) return i end
 function entity:GetPhysicsObjectNum(i) return self.physics[i] end
 function entity:GetBoneName(i) return i==0 and 'ValveBiped.Bip01_Pelvis' or 'ValveBiped.Bip01_Head1' end
 function entity:LookupBone(name)
  if name=='ValveBiped.Bip01_Head1' then return 1 end
  if name=='ValveBiped.Bip01_Pelvis' then return 0 end
 end
 function entity:GetBoneCount() return 2 end
 function entity:GetBoneParent(bone) return bone==1 and 0 or -1 end
 function entity:ManipulateBoneScale(bone,scale) self.hidden=self.hidden or {} self.hidden[bone]=scale end
 function entity:GetBonePosition(i) return Vector(i*8,0,0),angle end
 function entity:Remove() self.valid=false end
 remnant=entity return entity
end}
function goremod_GetSlicePhysBone(_,bone) return bone<2 and bone or nil end
function SafeRemoveEntityDelayed(entity,time) entity.lifetime=time end
assert(goremod_CreateSkeletonRemnant(body,{dmg_type=DMG_SHOCK})==nil and not created,
 "Shock must never leave a full-body skeleton remnant")
assert(goremod_CreateSkeletonRemnant(body)==remnant)
assert(remnant.model=='models/player/skeleton.mdl' and remnant.skin==2 and remnant.goremod_ignore_dismemberment)
assert(remnant.material=="models/flesh","Ordinary full-body skeleton remnants must use flesh texture")
assert(remnant.physics[1].position.x==12,"Target physics frame offset must be preserved instead of copying raw source frames")
assert(remnant.physics[1].collisions and remnant.physics[1].motion and remnant.physics[1].awake and remnant.physics[1].velocity.x==2)
assert(body.scales[1]:LengthSqr()==0 and body.scales[2]:LengthSqr()==0)
assert(#limb_ragdoll_count==1 and remnant.lifetime==30)
goremod_CreateSkeletonRemnant(body)
assert(created==1,"Repeated destruction must not spawn duplicate skeleton ragdolls")
local acidBody={} for key,value in pairs(body) do acidBody[key]=value end
acidBody.goremod_skeleton_remnant_created=nil skeletonSettings.chance=0
local acidRemnant=goremod_CreateSkeletonRemnant(acidBody,{dmg_type=DMG_ACID})
assert(acidRemnant and acidRemnant.material=="" and created==2,
 "Acid must create a native-material remnant even when random chance is zero")
local bulletBody={} for key,value in pairs(body) do bulletBody[key]=value end
bulletBody.goremod_skeleton_remnant_created=nil skeletonSettings.bulletChance=100
local bulletRemnant=goremod_CreateSkeletonRemnant(bulletBody,{dmg_type=DMG_BULLET})
assert(bulletRemnant and bulletRemnant.hidden[1]==vector_origin and not bulletRemnant.hidden[0],
 "Even full destruction by gunfire must hide only the skull in the skeleton remnant")
assert(not bulletRemnant.physics[1].collisions and bulletRemnant.physics[0].collisions)
${split}
local splitBody={} for key,value in pairs(body) do splitBody[key]=value end
splitBody.goremod_skeleton_remnant_created=nil splitBody.goremod_split_limb_roots=nil
function splitBody:GetChildBones(bone) return bone==0 and {1} or {} end
function goremod_IsPhysBone(_,bone) return bone==1 end
function gore_mod_decap_ragdoll() return {} end
local beforeSplit=created
assert(goremod_gib_corpse_and_limbs(splitBody,0,{dmg_type=DMG_ACID})==1)
assert(splitBody.goremod_skeleton_no_full_remnant)
assert(goremod_CreateSkeletonRemnant(splitBody,{dmg_type=DMG_ACID})==nil and created==beforeSplit,
 "Terminal pelvis/limb fragmentation followed by Remove must not leave a duplicate full-body skeleton")
print("OK: exposed-bone mask, original collision reuse, physics-gun access, skeleton hit immunity, mask chunks and physical skeleton remnants")
`;
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
if(lauxlib.luaL_dostring(L,to_luastring(source))!==lua.LUA_OK) throw new Error(to_jsstring(lua.lua_tostring(L,-1)));
