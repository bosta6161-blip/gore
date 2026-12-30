const fs=require('fs'),path=require('path');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require(process.env.BUILDMOD_TEST_RUNTIME);
const policy=fs.readFileSync(path.resolve(__dirname,'../lua/gore_mod/hidden_limb_physics.lua'),'utf8');
const source=`
function IsValid(v) return type(v)=="table" and v.valid~=false end
function isnumber(v) return type(v)=="number" end
CONTENTS_SOLID,CONTENTS_EMPTY,FVPHYSICS_PLAYER_HELD=1,0,4
local removedTimer=false
timer={Remove=function(name) assert(name=="LambdaGore_HiddenLimbFollow") removedTimer=true end,
 Create=function() error("Hidden bodies must not need a physics-position timer") end}
local exposed={}
function goremod_IsExposedSkeletonPhysics(_,index) return exposed[index] or false end
local function physics()
 local obj={mass=12,motion=true,gravity=true,contents=1,collision=true,writes=0}
 function obj:GetMass() return self.mass end
 function obj:SetMass(v) self.mass=v self.writes=self.writes+1 end
 function obj:IsMotionEnabled() return self.motion end
 function obj:EnableMotion(v) if not v then assert(self.disconnected,"Disconnect before freezing") end self.motion=v end
 function obj:IsGravityEnabled() return self.gravity end
 function obj:EnableGravity(v) self.gravity=v end
 function obj:GetContents() return self.contents end
 function obj:SetContents(v) self.contents=v end
 function obj:IsCollisionEnabled() return self.collision end
 function obj:EnableCollisions(v) self.collision=v end
 function obj:HasGameFlag() return false end
 function obj:Sleep() self.sleeping=true end
 function obj:SetPos() error("Hidden bodies must never be teleported") end
 return obj
end
local objects={[0]=physics(),[1]=physics(),[2]=physics(),[3]=physics()}
local body={main_bone_sigma=10,slice_gib={[10]=10,[20]=20},removed={}}
function body:GetPhysicsObjectCount() return 4 end
function body:TranslatePhysBoneToBone(index) return index*10 end
function body:GetPhysicsObjectNum(index) return objects[index] end
function body:RemoveInternalConstraint(index) self.removed[index]=(self.removed[index] or 0)+1 objects[index].disconnected=true end
${policy}
assert(removedTimer)
for index=0,3 do goremod_ApplyRagdollBonePhysics(body,index) end
assert(objects[0].mass==0.1 and not objects[0].motion and not objects[0].gravity and not objects[0].collision)
assert(objects[3].mass==0.1 and objects[3].sleeping)
assert(objects[1].mass==12 and objects[1].motion and objects[1].gravity and objects[1].collision and not body.removed[1])
assert(objects[2].mass==12 and not body.removed[2],"Visible flesh and visible child joints must stay native")
for _=1,10 do goremod_ApplyRagdollBonePhysics(body,0) end
assert(body.removed[0]==1 and objects[0].writes==1,"Repeated processing must not repeat joint cuts or hidden-state writes")
goremod_DetachLimbRoot(body,1) goremod_DetachLimbRoot(body,1)
assert(body.removed[1]==1 and not body.removed[2],"Only the root joint at the cut must detach, once")
exposed[3]=true
goremod_ApplyRagdollBonePhysics(body,3)
assert(objects[3].mass==12 and objects[3].motion and objects[3].gravity and objects[3].collision,"Revealing skeletal physics must restore the saved physical settings")
objects[0]=physics() exposed[0]=true
local before=body.removed[0]
goremod_ApplyRagdollBonePhysics(body,0)
assert(body.removed[0]==before and objects[0].mass==12 and objects[0].motion,"An already exposed skeleton must never enter the hidden-body policy")
exposed[3]=false
goremod_ApplyRagdollBonePhysics(body,3)
local removedBeforeRepair=body.removed[3]
body.goremod_hidden_constraint_cuts[3]=nil
goremod_ApplyRagdollBonePhysics(body,3)
assert(body.removed[3]==removedBeforeRepair+1 and objects[3].mass==0.1,
 "Cached hidden bodies from older versions must still receive an exact constraint cut before repositioning")
assert(not goremod_DetachHiddenPhysBone(body,-1),"An invalid index must never remove every internal constraint")
local bad={slice_gib={},GetPhysicsObjectCount=body.GetPhysicsObjectCount,TranslatePhysBoneToBone=body.TranslatePhysBoneToBone}
assert(not goremod_IsHiddenPhysBone(bad,0),"Empty masks must not hide the entire ragdoll")
assert(not goremod_IsHiddenPhysBone(body,-1) and not goremod_IsHiddenPhysBone(body,4))
print("OK: pre-skeleton hidden-body physics, unchanged visible flesh/skeleton, exact root cut, original-state restoration, empty-mask guards and no position timer")
`;
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
if(lauxlib.luaL_dostring(L,to_luastring(source))!==lua.LUA_OK) throw new Error(to_jsstring(lua.lua_tostring(L,-1)));
