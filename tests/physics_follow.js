const fs=require('fs'),path=require('path');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require(process.env.BUILDMOD_TEST_RUNTIME);
const file=fs.readFileSync(path.resolve(__dirname,'../lua/gore_mod/function.lua'),'utf8');
const follow=fs.readFileSync(path.resolve(__dirname,'../lua/gore_mod/hidden_limb_physics.lua'),'utf8');
const skeletonCode=fs.readFileSync(path.resolve(__dirname,'../lua/gore_mod/skeleton.lua'),'utf8');
const collide=file.slice(file.indexOf('function gore_mod_colideBone('),file.indexOf('local function IsRemovedPhysBone'));
const helper=file.slice(file.indexOf('function goremod_DisableHiddenPhysics('),file.indexOf('function goremod_make_dust('));
const timerCode=file.slice(file.indexOf('timer.Create( "limb_bone_timer"'),file.indexOf('function goremod_DisableHiddenPhysics('));
const transfer=file.slice(file.indexOf('function noob_gore_TransferBones('),file.indexOf('function gore_mod_make_gibs(')).replace(/!(?!=)/g,'not ');
const slice=file.slice(file.indexOf('function gore_mod_slice_gib('),file.indexOf('function goremod_NetworkLimbBoneMask(')).replace(/!(?!=)/g,'not ');
const source=`
function IsValid(v) return type(v)=="table" and v.valid~=false end
function isnumber(v) return type(v)=="number" end
function isstring(v) return type(v)=="string" end
${skeletonCode}
FVPHYSICS_PLAYER_HELD,CONTENTS_EMPTY,CONTENTS_SOLID=4,0,1
local disabled,dropped,visibleWrites=0,0,0
local initialPose=false
local function physics(hidden)
 local obj={mass=10,motion=true,gravity=true}
 function obj:HasGameFlag() return self.held end
 function obj:SetContents(v) self.contents=v end
 function obj:EnableCollisions(v) assert(v==false) self.collisions=v disabled=disabled+1 end
 function obj:EnableMotion(v) assert(v==false) self.motion=v end
 function obj:GetMass() return self.mass end
 function obj:SetMass(v) self.mass=v end
 function obj:IsMotionEnabled() return self.motion end
 function obj:GetContents() return self.contents or 1 end
 function obj:IsCollisionEnabled() return self.collisions~=false end
 function obj:IsGravityEnabled() return self.gravity end
 function obj:EnableGravity(v) self.gravity=v end
 function obj:Sleep() self.sleeping=true end
 for _,name in ipairs({"EnableDrag","SetMaterial","SetBuoyancyRatio","AddGameFlag"}) do obj[name]=function() end end
 function obj:SetPos() assert(not hidden or initialPose,"Hidden physics must not be repositioned after spawn") visibleWrites=visibleWrites+1 end
 function obj:SetAngles() assert(not hidden or initialPose,"Hidden physics must not be rotated after spawn") visibleWrites=visibleWrites+1 end
 function obj:GetPos() return {} end
 function obj:GetAngles() return {} end
 return obj
end
local objects={[0]=physics(false),[1]=physics(true),[2]=physics(true),[3]=physics(false)}
objects[1].held=true
local body={gib_bone={[1]=1},goremod_bone_to_ignore={[2]=2,[4]=4},slice_gib={[0]=0,[2]=2,[6]=6}}
function body:GetModel() return "source.mdl" end
function body:GetPhysicsObjectCount() return 4 end
function body:TranslatePhysBoneToBone(i) return i*2 end
function body:GetPhysicsObjectNum(i) return objects[i] end
function body:ForcePlayerDrop() dropped=dropped+1 end
function body:RemoveInternalConstraint(index) self.removed=self.removed or {} self.removed[index]=true end
gib_PhysBone_RAGDOLLS={body}
limb_ragdoll_count={} goremod_gib_count={}
ents={FindByClass=function() return {body} end}
local callback,removedHook
hook={Remove=function(event,name) assert(event=="Think" and name=="ForcePhysbonePositions_Think_sigma") removedHook=true end}
timer={Remove=function() end,Simple=function(_,fn) fn() end,Create=function(name,delay,_,fn) assert(delay==1) callback=fn end}
${follow}
${collide}
${helper}
assert(disabled==2 and dropped==1 and visibleWrites==0)
assert(objects[1].contents==0 and objects[1].collisions==false and objects[1].motion==false and objects[1].mass==0.1 and objects[1].sleeping)
assert(objects[1].gravity==false and objects[2].gravity==false,"Hidden bodies without ground collision must not pull visible limbs down with gravity")
assert(objects[0].gravity==true and objects[3].gravity==true and objects[0].collisions==nil and objects[3].collisions==nil,"Uncut physical bodies must retain native gravity and collisions")
for _=1,20 do gore_mod_ForcePhysBonePos(body) gore_mod_ForcePhysBonePos2(body) end
assert(disabled==2 and dropped==1 and visibleWrites==0,"Repeated compatibility calls must only disable each object once")
objects[2]=physics(true)
goremod_DisableHiddenPhysics(body)
assert(disabled==3,"Recreated physics objects must be disabled again")
limb_ragdoll_count={} goremod_gib_count={}
function GetConVar() return {GetInt=function() return 100 end} end
${timerCode}
assert(removedHook)
for _=1,20 do callback() end
assert(disabled==3 and visibleWrites==0,"Cleanup timers must not touch hidden physics")
${transfer}
local source={IsNPC=function() return false end,GetPhysicsObjectNum=function() return physics(false) end}
initialPose=true
noob_gore_TransferBones(source,body)
assert(visibleWrites==8,"Initial pose transfer must align all four connected bodies once")
${slice}
objects={[0]=physics(true),[1]=physics(false),[2]=physics(false),[3]=physics(true)}
local rig={}
function rig:GetModel() return "source.mdl" end
function rig:LookupBone() return 2 end
function rig:GetPhysicsObjectCount() return 4 end
function rig:TranslatePhysBoneToBone(i) return i*2 end
function rig:GetPhysicsObjectNum(i) return objects[i] end
function rig:GetChildBones(bone) return bone<4 and {bone+1} or {} end
function rig:RemoveInternalConstraint(index) self.removed=self.removed or {} self.removed[index]=true end
function rig:ForcePlayerDrop() end
function goremod_GetSlicePhysBone() return 1 end
gore_mod_slice_gib(rig,"arm")
assert(rig.main_bone_sigma==2 and rig.slice_gib[4]==4 and rig.goremod_bone_to_ignore[0]==0)
assert(visibleWrites==8 and objects[1].motion==true and objects[1].mass==10 and objects[2].motion==true)
assert(rig.removed[0] and rig.removed[1] and rig.removed[3] and not rig.removed[2],"Separate the limb root and hidden bodies while preserving its visible child joints")
initialPose=false body.goremod_is_ragdoll_limb=true
function body:RemoveInternalConstraint(index) self.removed[index]=true end
for _=1,10 do goremod_DisableHiddenPhysics(body) end
assert(visibleWrites==8,"Hidden limb physics must not receive any positional offset")
print("OK: pre-skeleton hidden physics is disconnected, light, frozen and collision-free; visible limb bodies retain native physics")
print("OK: visible child joints preserved; no hidden physics position-copy loop")
`;
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
if(lauxlib.luaL_dostring(L,to_luastring(source))!==lua.LUA_OK) throw new Error(to_jsstring(lua.lua_tostring(L,-1)));
