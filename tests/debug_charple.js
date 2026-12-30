const fs=require('fs'),path=require('path');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require(process.env.BUILDMOD_TEST_RUNTIME);
const file=fs.readFileSync(path.resolve(__dirname,'../lua/autorun/client/gore_mod_debug_charple.lua'),'utf8').replace(/^\uFEFF/,'');
const source=`
function IsValid(v) return type(v)=="table" and v.valid~=false end
function isnumber(v) return type(v)=="number" end
function istable(v) return type(v)=="table" end
local vector={} vector.__index=vector
function Vector(x,y,z) return setmetatable({x=x or 0,y=y or 0,z=z or 0},vector) end
function vector:LengthSqr() return self.x^2+self.y^2+self.z^2 end
function Angle(p,y,r) return {p=p or 0,y=y or 0,r=r or 0} end
vector_origin=Vector() angle_zero=Angle() NULL={valid=false}
local matrix={} matrix.__index=matrix
function Matrix() return setmetatable({},matrix) end
function matrix:Set(other)
 self.position=Vector(other.position.x,other.position.y,other.position.z)
 self.scale=Vector(other.scale.x,other.scale.y,other.scale.z)
end
function matrix:SetScale(value) self.scale=Vector(value.x,value.y,value.z) end
function matrix:GetScale() return self.scale end
function matrix:SetTranslation(value) self.position=Vector(value.x,value.y,value.z) end
function matrix:SetAngles(value) self.angles=value end
function LocalToWorld(pos,ang,origin) return Vector(pos.x+origin.x,pos.y+origin.y,pos.z+origin.z),ang end
util={CRC=function() return "123" end,JSONToTable=function()
 return {version=2,model="source.mdl",count=3,poses={{0,0,0,0,0,0,0,0},{1,0,10,0,0,0,0,0},{2,0,11,0,0,0,0,0}}}
end}
bit={band=function(a,b)
 local value,place=0,1
 for _=1,16 do if a%2>=1 and b%2>=1 then value=value+place end a,b,place=math.floor(a/2),math.floor(b/2),place*2 end
 return value
end}
local debugEnabled=true
function CreateClientConVar() return {GetBool=function() return debugEnabled end,SetBool=function(v) debugEnabled=v end} end
local experimentalEnabled=true
local shockEnabled=false
function GetConVar(name) return {GetBool=function()
 if name=="goremod_shock_death_EXPEREMENTAL" then return shockEnabled end
 return experimentalEnabled
end} end
local callbacks,receive={},nil
hook={Add=function(event,_,fn) callbacks[event]=fn end,Remove=function() end}
local now=1
function CurTime() return now end
timer={Simple=function(_,fn) fn() end}
net={Receive=function(_,fn) receive=fn end}
concommand={Add=function() end}
local errors=0
function ErrorNoHalt() errors=errors+1 end
EF_BONEMERGE=1
local owner={scales={[0]=Vector(1,1,1),[1]=Vector(),[2]=Vector()},bones={}}
function owner:GetModel() return "source.mdl" end
function owner:GetClass() return "prop_ragdoll" end
function owner:IsNPC() return false end
function owner:IsDormant() return false end
function owner:GetNWBool(key)
 if key=="LambdaGore_SkeletonHeadOnly" then return self.headOnly or false end
 if key=="LambdaGore_ShockDeath" then return self.shock or false end
 return key=="LambdaGore_DebugCharple" and self.cut or false
end
function owner:GetNWInt(name) return name=="LambdaGore_ServerLimbCut" and (self.limbCut or 0) or 0 end
function owner:GetNWString(name,fallback)
 if name=="LambdaGore_SkeletonPoseHeader" then return "1/1/123" end
 if name=="LambdaGore_SkeletonPose1" then return "fixture" end
 local value=(self.network or {})[name] if value~=nil then return value end return fallback or ""
end
local boneNames={ [0]="ValveBiped.Bip01_Neck1",[1]="ValveBiped.Bip01_Head1",[2]="ValveBiped.Bip01_R_Thigh" }
function owner:LookupBone(name) for index,value in pairs(boneNames) do if value==name then return index end end end
function owner:GetBoneCount() return 3 end
function owner:GetPos() return Vector(10,0,0) end
function owner:GetAngles() return angle_zero end
function owner:WorldSpaceAABB() return Vector(-32,-32,-32),Vector(32,32,72) end
function owner:GetManipulateBoneScale(bone) return self.scales[bone] end
function owner:ManipulateBoneScale(bone,scale)
 assert(self.serverOnly,"Client physics ragdolls must keep using captured poses")
 self.scales[bone]=scale
end
function owner:InvalidateBoneCache() end
function owner:GetBoneMatrix(bone) return self.bones[bone] end
local parentPhysics={position=Vector(10,0,0),GetPos=function(self) return self.position end,GetAngles=function() return angle_zero end}
function owner:GetPhysicsObjectCount() return self.serverOnly and 0 or 1 end
function owner:GetPhysicsObjectNum(index) if self.serverOnly then return nil end assert(index==0) return parentPhysics end
function owner:SetupBones()
 for bone=0,2 do
  local m=Matrix() m.position=Vector((bone==0 and 10 or 19+bone)+(self.renderShift or 0),0,0) m.scale=self.scales[bone]
  if self.staleHeadScale and bone==1 then m.scale=vector_origin end
  if not self.goremod_uncut_bonemerge and bone>0 then m.position=Vector(10,0,0) m.scale=vector_origin end
  self.bones[bone]=m
 end
end
ents={GetAll=function() return {owner} end}
local models={}
function ClientsideRagdoll() error("The layer must not spawn another physics ragdoll") end
RENDERGROUP_OPAQUE=7
function ClientsideModel(name,group)
 assert(name=="models/player/skeleton.mdl")
 assert(group==RENDERGROUP_OPAQUE,"The layer must enter the automatic opaque render pass")
 local model={bones={}}
 function model:SetSkin(value) self.skin=value end
 function model:SetMaterial(value) self.material=value end
 for _,method in ipairs({"SetLocalPos","SetLocalAngles","SetNoDraw","DrawShadow","SetRenderOrigin","SetRenderBoundsWS","SetPos","SetAngles","InvalidateBoneCache"}) do model[method]=function() end end
 function model:SetNoDraw(value) self.noDraw=value end
 function model:SetParent(parent) self.parent=parent end
 function model:AddEffects(effect) assert(effect==EF_BONEMERGE) self.merged=true end
 function model:RemoveEffects() self.merged=false end
 function model:GetBoneCount() return self.initialized and 3 or 0 end
 function model:GetBoneName(bone) return boneNames[bone] end
 function model:GetBoneParent(bone) if self.parents then return self.parents[bone] end return bone==2 and 0 or bone-1 end
 function model:GetBoneMatrix(bone) return self.bones[bone] end
 function model:SetBoneMatrix(bone,pose) local m=Matrix() m:Set(pose) self.bones[bone]=m end
 function model:SetupBones()
  self.initialized=true
  if IsValid(self.parent) then
   self.parent:SetupBones()
   for bone=0,2 do
    local m=Matrix() m:Set(self.parent.bones[bone])
    -- Native bonemerge can preserve a zero scale despite an intact parent pose.
    if self.inheritZero then m:SetScale(vector_origin) end
    self.bones[bone]=m
   end
  else
   for bone=0,2 do self.bones[bone]={position=Vector(),scale=Vector(1,1,1)} end
  end
  if self.callback then self.callback(self,3) end
 end
 function model:DrawModel(flags)
  assert(flags==nil or flags~=0,"DrawModel(0) suppresses STUDIO_RENDER and makes the skeleton disappear")
  -- A manual draw outside the native entity draw can dispatch RenderOverride.
  -- Re-entering DrawLayer would hit its recursion guard and draw nothing.
  if self.RenderOverride then self:RenderOverride(flags) return end
  if self.fail then error("simulated render failure") end
  self:SetupBones()
  self.actualDraws=(self.actualDraws or 0)+1
 end
 function model:AddCallback(_,fn) self.callback=fn end
 function model:Remove() self.valid=false end
 models[#models+1]=model return model
end
${file}
callbacks.Think()
assert(#models==0)
-- Prepare the skin layer before cuts: intact flesh covers this model naturally.
owner.layer=true owner.cut=true now=2 callbacks.Think()
local charple=models[1]
assert(charple and charple.parent==owner and charple.merged and #models==1)
assert(charple.skin==2,"The underlying skeleton must use skin 2")
assert(charple.material=="models/flesh","Ordinary skeletons must use flesh material")
assert(charple.noDraw,"The layer must use the explicit draw pass")
assert(charple.goremod_ignore_dismemberment and charple.no_gibs and charple.no_limb)
net.ReadEntity=function() return owner end
receive() receive()
assert(#models==1,"Repeated dismemberments must reuse one underlying skeleton")
for _=1,5 do
 owner:SetupBones()
 assert(owner.bones[1].position.x==10,"The flesh mesh must remain collapsed")
 callbacks.PostDrawOpaqueRenderables(false,false)
 assert(charple.actualDraws==_,"Every frame must reach the native model draw, not just the recursion guard")
 assert(charple.bones[1].position.x==20 and charple.bones[2].position.x==21,
  "Head destruction must expose the intact, genuinely bone-merged Charple underneath")
 assert(charple.bones[1].scale:LengthSqr()==3)
 assert(charple.bones[0].scale:LengthSqr()==3,"Diagnostic mode must show intact skeleton bones too")
 assert(owner.scales[1]:LengthSqr()==0 and owner.scales[2]:LengthSqr()==0 and not owner.goremod_uncut_bonemerge,
  "Drawing the skeleton must always restore flesh cuts and the scope flag")
end
local drawsBefore=charple.bones[1]
callbacks.PostDrawOpaqueRenderables(true,false)
callbacks.PostDrawOpaqueRenderables(false,true)
assert(charple.bones[1]==drawsBefore,"Depth and skybox passes must skip the layer")
owner.network={LambdaGore_SkeletonModel="source.mdl",LambdaGore_SkeletonMask="2"}
charple.inheritZero=true
owner.staleHeadScale=true
charple:RenderOverride(0)
assert(charple.bones[0].scale:LengthSqr()==3 and charple.bones[1].scale:LengthSqr()==3 and charple.bones[2].scale:LengthSqr()==0,
 "A head-only cut must reveal the head and its parent, leaving other parts hidden")
for _=1,5 do
 callbacks.PostDrawOpaqueRenderables(false,false)
 assert(charple.bones[1].scale:LengthSqr()==3 and charple.bones[0].scale:LengthSqr()==3,
  "Exposed skeleton and its parent must survive repeated collapsed bonemerge builds")
end
charple.inheritZero=false
owner.staleHeadScale=false
owner.network.LambdaGore_SkeletonMask="6"
charple.fail=true charple:RenderOverride(0)
assert(errors==1 and owner.scales[1]:LengthSqr()==0 and not owner.goremod_uncut_bonemerge,
 "A failed render must not restore flesh or leak the intact-bone scope")
assert(type(charple.RenderOverride)=="function","A failed draw must restore RenderOverride for subsequent frames")
charple.fail=false charple:RenderOverride(0)
assert(charple.bones[1].position.x==20)
parentPhysics.position=Vector(100,0,0)
callbacks.PostDrawOpaqueRenderables(false,false)
assert(charple.bones[1].position.x==110 and charple.bones[2].position.x==111,
 "Exposed bones must follow the surviving half's physics even when flesh bone matrices still point to the old body")
assert(charple.bones[0].position.x==100,"Visible connecting bones must share the same physics anchor")
parentPhysics.position=Vector(10,0,0)
local previousDraws=charple.actualDraws
experimentalEnabled=false
callbacks.PostDrawOpaqueRenderables(false,false)
assert(charple.actualDraws==previousDraws,"The server experimental setting must disable client skeleton rendering")
shockEnabled=true
callbacks.PostDrawOpaqueRenderables(false,false)
assert(charple.actualDraws==previousDraws,"The shock option must not reveal ordinary corpses")
owner.shock=true owner.headOnly=true
callbacks.PostDrawOpaqueRenderables(false,false)
assert(charple.actualDraws==previousDraws+1,"Shock corpses must render their skull even with the general skeleton option disabled")
assert(charple.material=="models/charple/charple1_sheet","The shock skull must use Charple material on the client")
assert(charple.bones[1].scale:LengthSqr()==3 and charple.bones[0].scale:LengthSqr()==0 and charple.bones[2].scale:LengthSqr()==0,
 "Head-only shock mode must hide the neck parent and unrelated limbs")
owner.network.LambdaGore_SkeletonMaterial="__native" owner.headOnly=false
callbacks.PostDrawOpaqueRenderables(false,false)
assert(charple.material=="" and charple.bones[2].scale:LengthSqr()==3,
 "The acid profile must clear a previous Charple material and allow non-head skeleton parts")
shockEnabled=false owner.shock=false
experimentalEnabled=true
local savedNames={[0]=boneNames[0],[1]=boneNames[1],[2]=boneNames[2]}
boneNames[0],boneNames[1],boneNames[2]="ValveBiped.Bip01_R_UpperArm","ValveBiped.Bip01_R_Forearm","ValveBiped.Bip01_R_Hand"
charple.parents={[0]=-1,[1]=0,[2]=1}
owner.network.LambdaGore_SkeletonMask="5" owner.network.LambdaGore_SkeletonMissing="2"
for _=1,5 do
 callbacks.PostDrawOpaqueRenderables(false,false)
 assert(charple.bones[0].scale:LengthSqr()==3 and charple.bones[1].scale:LengthSqr()==0 and charple.bones[2].scale:LengthSqr()==3,
  "A missing middle bone must not reappear through parent expansion or hide the distal hand")
end
owner.network.LambdaGore_SkeletonMask="3" owner.network.LambdaGore_SkeletonMissing="4"
callbacks.PostDrawOpaqueRenderables(false,false)
assert(charple.bones[2].scale:LengthSqr()==0 and charple.bones[2].position.x==charple.bones[1].position.x,
 "A trimmed tip must collapse to the surviving skeleton end, not stretch back to the flesh wound")
for bone,name in pairs(savedNames) do boneNames[bone]=name end
charple.parents=nil owner.network.LambdaGore_SkeletonMissing=""
owner.limbCut=2 owner.network.LambdaGore_ServerLimbMask="5" owner.network.LambdaGore_SkeletonMask="7"
callbacks.PostDrawOpaqueRenderables(false,false)
assert(charple.bones[1].scale:LengthSqr()==3 and charple.bones[0].scale:LengthSqr()==0 and charple.bones[2].scale:LengthSqr()==0,
 "Detached ragdolls must clip skeletons and parent expansion to their own visible subtree")
owner.network.LambdaGore_ServerLimbMask=""
callbacks.PostDrawOpaqueRenderables(false,false)
assert(charple.bones[1].scale:LengthSqr()==0,"A detached body waiting for its mask must not render a floating full skeleton")
owner.limbCut=0
boneNames[2]="ValveBiped.Bip01_R_Foot" owner.network.LambdaGore_SkeletonMask="7"
callbacks.PostDrawOpaqueRenderables(false,false)
assert(charple.bones[2].scale:LengthSqr()==0 and charple.bones[1].scale:LengthSqr()==3,
 "Feet must stay hidden even when a replicated or legacy mask explicitly exposes them")
boneNames[2]="ValveBiped.Bip01_R_Toe0" owner.network.LambdaGore_SkeletonMask="6"
callbacks.PostDrawOpaqueRenderables(false,false)
assert(charple.bones[2].scale:LengthSqr()==0,"Skeleton toes must also stay hidden")
-- Real prop_ragdolls in the engine expose zero client physics objects.
-- Their hidden render bones must be rebuilt and copied within a restored scope.
owner.serverOnly=true owner.shock=true owner.headOnly=true
owner.network.LambdaGore_SkeletonMask="2" owner.staleHeadScale=false
boneNames[2]="ValveBiped.Bip01_R_Thigh"
for frame=1,5 do
 owner.renderShift=frame*10
 callbacks.PostDrawOpaqueRenderables(false,false)
 assert(charple.bones[1].position.x==20+frame*10 and charple.bones[1].scale:LengthSqr()==3,
  "A server ragdoll skull must use the intact native render pose when no client physics exists")
 assert(owner.scales[1]:LengthSqr()==0 and owner.scales[2]:LengthSqr()==0 and not owner.goremod_uncut_bonemerge,
  "Client-only reconstruction must restore all flesh cuts after each frame")
 owner:SetupBones()
 assert(owner.bones[1].scale:LengthSqr()==0,"The flesh head must stay destroyed after rebuilding the skeleton")
end
charple.fail=true
callbacks.PostDrawOpaqueRenderables(false,false)
assert(owner.scales[1]:LengthSqr()==0 and owner.scales[2]:LengthSqr()==0 and not owner.goremod_uncut_bonemerge,
 "A server-ragdoll draw failure must also restore flesh scales and scope")
charple.fail=false
-- Full destruction now leaves a real server skeleton, not a non-colliding snapshot.
owner.valid=false callbacks.EntityRemoved(owner)
assert(not IsValid(charple))
print("OK: direct bonemerge, exposed-bone mask, zero-scaled intact bones, ancestor independence, render restoration and cleanup")
`;
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
if(lauxlib.luaL_dostring(L,to_luastring(source))!==lua.LUA_OK) throw new Error(to_jsstring(lua.lua_tostring(L,-1)));
