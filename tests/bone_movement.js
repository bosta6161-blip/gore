const fs=require('fs'),path=require('path');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require(process.env.BUILDMOD_TEST_RUNTIME);
const root=path.resolve(__dirname,'../lua');
const read=name=>fs.readFileSync(path.join(root,name),'utf8');
const common=`
function IsValid(v) return type(v)=="table" and v.valid~=false end
function isnumber(v) return type(v)=="number" end
function isstring(v) return type(v)=="string" end
function istable(v) return type(v)=="table" end
local stats={matrices=0,writes=0,reads=0,parents=0}
local vec={} vec.__index=vec
function Vector(x,y,z) return setmetatable({x=x or 0,y=y or 0,z=z or 0},vec) end
vector_origin=Vector() angle_zero={}
local matrix={} matrix.__index=matrix
function Matrix() stats.matrices=stats.matrices+1 return setmetatable({},matrix) end
function matrix:SetScale(v) self.scale=v end
function matrix:SetTranslation(v) self.position=Vector(v.x,v.y,v.z) end
function matrix:GetTranslation() return self.position end
function matrix:GetAngles() return {} end
local function anchor(x) return setmetatable({position=Vector(x,0,0)},matrix) end
local callbacks={}
hook={GetTable=function() return {} end,Remove=function() end,
 Add=function(event,id,fn) callbacks[event]=callbacks[event] or {} callbacks[event][id]=fn end}
local function event(name,...)
 for _,fn in pairs(callbacks[name] or {}) do fn(...) end
end
local now=1
function FrameNumber() return math.floor(now*1000) end
function CurTime() return now end
timer={Simple=function(_,fn) fn() end}
ents={FindByClass=function() return {} end,GetAll=function() return {} end}
function ErrorNoHalt(message) error(message) end
local function band(a,b)
 local value,place=0,1
 for _=1,16 do
  if a%2>=1 and b%2>=1 then value=value+place end
  a,b,place=math.floor(a/2),math.floor(b/2),place*2
 end
 return value
end
bit={band=band}
`;
const ragdoll=`
${common}
local data
util={CRC=function() return "1" end,JSONToTable=function() return data end}
${read('autorun/client/gore_mod_limb_bones.lua')}
local function body()
 local ent={count=256,mask="e"..string.rep("f",63),model="custom.mdl",anchor=anchor(10),written={}}
 function ent:GetClass() return "prop_ragdoll" end
 function ent:IsDormant() return self.dormant end
 function ent:GetNWInt(name)
  if name=="LambdaGore_LimbRenderVersion" then return self.version or 0 end
  if name=="LambdaGore_VisualWarmup" then return self.warmup or 0 end
  return self.body and 0 or 1
 end
 function ent:GetNWString(name,default)
  if name=="LambdaGore_ServerLimbMask" then return self.body and "" or self.mask end
  if name=="LambdaGore_BodyCutsHeader" then return (self.body or self.snapshot) and "1/1/1" or "" end
  if name=="LambdaGore_BodyCuts1" then return "payload" end
  return default
 end
 function ent:GetModel() return self.model end
 function ent:GetBoneCount() return self.count end
 function ent:GetPhysicsObjectCount() return 1 end
 function ent:GetPhysicsObjectNum() return nil end
 function ent:TranslatePhysBoneToBone() return 0 end
 function ent:GetBoneName(bone) if bone==self.invalid then return "__INVALIDBONE__" end return "bone"..bone end
 function ent:GetBoneParent(bone) stats.parents=stats.parents+1 return bone-1 end
 function ent:GetBoneMatrix(bone) stats.reads=stats.reads+1 if bone==0 then return self.anchor end end
 function ent:SetBoneMatrix(bone,mat)
  assert(bone~=0,"Surviving root must never collapse")
  stats.writes=stats.writes+1 self.written[bone]=mat.position.x
 end
 function ent:AddCallback(_,fn) self.callback=fn return 1 end
 function ent:RemoveCallback() self.callback=nil end
 function ent:InvalidateBoneCache() end
 function ent:SetupBones()
  if self.invokeCallback and self.callback then self.callback(self,self.count) end
  if self.lateAnchor then self.anchor=self.lateAnchor self.lateAnchor=nil end
 end
 function ent:DrawModel() self.draws=(self.draws or 0)+1 end
 return ent
end
local ent=body()
event("OnEntityCreated",ent)
ent.invokeCallback=true
ent:RenderOverride()
assert(stats.writes==255,"A callback-driven draw must write each hidden bone only once")
assert(stats.matrices==1)
ent.anchor=anchor(20)
ent:RenderOverride()
assert(stats.writes==510 and ent.written[255]==20 and stats.matrices==1,
 "Moving anchors must update using the cached group matrix")
ent.invokeCallback=false
ent.anchor=anchor(30)
ent:RenderOverride()
assert(stats.writes==765 and ent.written[100]==30,"Native ragdolls without callbacks still need the draw fallback")
ent.anchor=anchor(40)
ent.callback(ent,ent.count)
assert(stats.writes==1020 and ent.written[100]==40,"Another skeleton rebuild must not be blocked by a frame cache")
local before=stats.writes
ent.mask="2"..string.rep("0",63)
ent:RenderOverride()
assert(stats.writes==before+1,"A changed mask must immediately stop moving newly kept bones")
ent.invalid=1
ent:RenderOverride()
assert(stats.writes==before+1,"Invalid LOD bones must remain guarded")
ent.dormant=true
ent:RenderOverride()
assert(stats.writes==before+1)
local chain=body() chain.body=true
local hidden={} for bone=1,255 do hidden[#hidden+1]=bone end
data={model=chain.model,count=chain.count,groups={{0,0,0,0,hidden}}}
stats.parents=0
event("OnEntityCreated",chain)
assert(stats.parents==255,"Long helper chains must resolve each parent once, instead of quadratic traversal")
chain:RenderOverride()
assert(chain.written[255]==10)
chain.anchor=nil chain.lateAnchor=anchor(70) chain.invokeCallback=true
local writes=stats.writes
chain:RenderOverride()
assert(chain.written[255]==70 and stats.writes==writes+255,
 "If a callback ran before anchors became available, drawing must still retry")
chain.goremod_uncut_bonemerge=true
writes=stats.writes chain.callback(chain,chain.count)
assert(stats.writes==writes,"Charple's scoped bonemerge draw must see the intact parent skeleton")
chain.goremod_uncut_bonemerge=nil chain.callback(chain,chain.count)
assert(stats.writes==writes+255,"Ordinary flesh rendering must resume collapsing after the layer draw")
local pending=body() pending.version=1 pending.mask=""
event("OnEntityCreated",pending)
assert(type(pending.RenderOverride)=="function","New limbs must have a render guard before their first Think")
pending:RenderOverride()
assert(not pending.draws,"A new limb with an incomplete outer mask must not draw an intact/stretched rig")
pending.mask="e"..string.rep("f",63)
event("EntityNetworkedVarChanged",pending,"LambdaGore_ServerLimbMask")
pending:RenderOverride()
assert(not pending.draws,"The outer mask alone is insufficient while inherited body-cut data is still missing")
pending.snapshot=true data={model=pending.model,count=pending.count,groups={}}
event("EntityNetworkedVarChanged",pending,"LambdaGore_BodyCutsHeader")
pending:RenderOverride()
assert(not pending.draws and pending.written[255]==10,"The first complete rig must be prepared without exposing the miniature native pose")
pending:RenderOverride()
assert(not pending.draws,"Additional render passes must not expose the preparation frame")
now=now+0.016 pending:RenderOverride()
assert(pending.draws==1 and pending.written[255]==10,"The first visible frame must already contain collapsed hidden bones")
pending.anchor=nil pending.invokeCallback=true
pending:RenderOverride()
assert(pending.draws==1,"An unavailable surviving anchor must suppress the transient malformed draw")
pending.anchor=anchor(80)
pending:RenderOverride()
assert(pending.draws==2 and pending.written[255]==80,"Drawing must resume as soon as the valid anchor returns")
local warm=body() warm.version=1 warm.warmup=1 warm.snapshot=true
data={model=warm.model,count=warm.count,groups={}}
event("OnEntityCreated",warm)
warm:RenderOverride()
assert(not warm.draws and warm.written[255]==10,"New limbs must finish one prepared frame before drawing")
now=now+0.016 warm:RenderOverride()
assert(warm.draws==1,"Prepared limbs must draw on the next frame without a timed delay")
local delayed=body() delayed.version=1 delayed.warmup=1 delayed.snapshot=false
event("OnEntityCreated",delayed)
delayed:RenderOverride()
assert(not delayed.draws,"Missing network masks must still suppress an incomplete rig")
delayed.snapshot=true data={model=delayed.model,count=delayed.count,groups={}}
event("EntityNetworkedVarChanged",delayed,"LambdaGore_BodyCutsHeader")
delayed:RenderOverride()
assert(not delayed.draws,"A completed network snapshot still needs its native preparation frame")
now=now+0.016 delayed:RenderOverride()
assert(delayed.draws==1,"Prepared masks must allow drawing without a visibility timer")
-- Reproduce the gap before the newborn entity receives its limb NW data.
local unclassified=body() unclassified.main=-1 unclassified.mask="" unclassified.version=0
-- body() reads the main index through its NW mock; override only this entity.
local oldNW=unclassified.GetNWInt
function unclassified:GetNWInt(name,default)
 if name=="LambdaGore_ServerLimbCut" then return self.classified and 1 or 0 end
 if name=="LambdaGore_LimbRenderVersion" then return self.classified and 1 or 0 end
 return oldNW(self,name,default)
end
event("OnEntityCreated",unclassified)
assert(type(unclassified.RenderOverride)=="function","A newborn ragdoll needs a guard before receiving any limb identification")
unclassified:RenderOverride()
assert(not unclassified.draws,"The unknown birth frame must never expose the unmasked native model")
unclassified.classified=true unclassified.mask="e"..string.rep("f",63) unclassified.snapshot=true
data={model=unclassified.model,count=unclassified.count,groups={}}
event("EntityNetworkedVarChanged",unclassified,"LambdaGore_ServerLimbCut")
unclassified:RenderOverride()
assert(not unclassified.draws,"Receiving limb fields during the birth frame must retain the guard")
now=now+0.016 unclassified:RenderOverride()
assert(unclassified.draws==1,"The prepared native limb must appear on the next frame")
local protected=body() protected.goremod_ignore_dismemberment=true
event("OnEntityCreated",protected)
assert(protected.RenderOverride==nil and protected.callback==nil,"Protected debug skeletons must not be watched")
chain.goremod_ignore_dismemberment=true
writes=stats.writes chain.callback(chain,chain.count)
assert(stats.writes==writes,"Already watched debug skeletons must also stop bone collapsing")
print("OK: ragdoll draw avoids duplicate 255-bone pass; cached matrices, native fallback, re-cuts, LOD and dormancy")
print("OK: 255-bone helper chain resolves in 255 parent lookups (uncached traversal: 32640)")
`;
const living=`
${common}
HITGROUP_RIGHTARM,HITGROUP_LEFTARM,HITGROUP_RIGHTLEG,HITGROUP_LEFTLEG=4,5,6,7
function include() ${read('gore_mod/live_limb_defs.lua')} end
local receiver
net={Receive=function(_,fn) receiver=fn end}
${read('autorun/client/gore_modlivedismenbercl.lua')}
local ent={anchors={[0]=anchor(10),[100]=anchor(60)},written={}}
function ent:IsNPC() return true end
function ent:IsDormant() return self.dormant end
function ent:GetBoneCount() return 300 end
function ent:GetModel() return self.model or "npc.mdl" end
function ent:GetNWInt() return self.mask or 0 end
function ent:InvalidateBoneCache() end
function ent:LookupBone(name)
 if name=="ValveBiped.Bip01_Spine" then return 0 end
 if name=="right" then return 1 end
 if name=="left" then return 101 end
 if name=="ValveBiped.Bip01_R_UpperArm" then return self.variant and 201 or 1 end
end
function ent:GetBoneName(bone) return bone>=101 and "left" or "right" end
function ent:GetBoneParent(bone) return bone-1 end
function ent:GetChildBones(bone)
 if bone<99 or (bone>=101 and bone<149) or (bone>=201 and bone<249) then return {bone+1} end
 return {}
end
function ent:GetBoneMatrix(bone) stats.reads=stats.reads+1 return self.anchors[bone] end
function ent:SetBoneMatrix(bone,mat) stats.writes=stats.writes+1 self.written[bone]=mat.position.x end
function ent:AddCallback(_,fn) self.callback=fn return 1 end
net.ReadEntity=function() return ent end
local cut=1
net.ReadUInt=function() return cut end
receiver()
cut=101 receiver()
ent.callback(ent,300)
assert(stats.writes==148 and stats.reads==2 and stats.matrices==2,
 "Only hidden bones should move, with one anchor read and cached matrix per cut")
assert(ent.written[99]==10 and ent.written[149]==60 and ent.written[200]==nil)
stats.reads=0 ent.anchors[0]=anchor(20)
ent.callback(ent,300)
assert(stats.reads==2 and stats.matrices==2 and ent.written[99]==20)
ent.dormant=true
local before=stats.writes ent.callback(ent,300)
assert(stats.writes==before)
ent.dormant=false ent.mask=1 now=2
event("Think")
stats.reads=0 before=stats.writes
ent.callback(ent,300)
assert(stats.writes==before+99 and stats.reads==1,"Changed cut masks must rebuild sparse groups")
ent.mask=0 now=3
event("Think")
before=stats.writes ent.callback(ent,300)
assert(stats.writes==before,"Clearing the mask must stop hidden-bone writes")
ent.mask=1 now=4 event("Think")
ent.model="different_npc.mdl" ent.variant=true ent.anchors[200]=anchor(90) now=5
event("Think")
before=stats.writes ent.callback(ent,300)
assert(stats.writes==before+49 and ent.written[249]==90,
 "Changing skeletons with the same mask must invalidate the cached groups")
ent.goremod_uncut_bonemerge=true
before=stats.writes ent.callback(ent,300)
assert(stats.writes==before,"Living NPC cuts must also pause only for the skeleton layer's draw")
ent.goremod_uncut_bonemerge=nil
ent.goremod_ignore_dismemberment=true
before=stats.writes ent.callback(ent,300)
assert(stats.writes==before,"Live debug skeletons must not receive hidden-bone matrices")
print("OK: living NPC moves 148 hidden bones with 2 anchor reads (previous path: 296 matrix reads); matrix reuse and dormancy")
print("OK: live cut changes, mask clearing and model swaps rebuild the cached groups")
`;
for(const source of [ragdoll,living]){
 const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
 if(lauxlib.luaL_dostring(L,to_luastring(source))!==lua.LUA_OK) throw new Error(to_jsstring(lua.lua_tostring(L,-1)));
}
