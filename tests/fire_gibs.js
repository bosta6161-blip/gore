const fs=require('fs'),path=require('path');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require(process.env.BUILDMOD_TEST_RUNTIME);
const read=name=>fs.readFileSync(path.resolve(__dirname,'../lua',name),'utf8');
const entity=read('entities/gore_mod_gib_chunk/init.lua');
const collide=entity.slice(entity.indexOf('function ENT:PhysicsCollide'),entity.indexOf('function ENT:OnTakeDamage'));
const takeDamage=entity.slice(entity.indexOf('function ENT:OnTakeDamage'));
const wall=read('gore_mod/gib_wall_slide.lua');
const wallStart=wall.slice(wall.indexOf('local function StopTrail('),wall.indexOf('local function Enabled('));
const wallQueue=wall.slice(wall.indexOf('local function Trail('),wall.indexOf('local function SendTrail('));
const source=`
${fs.readFileSync(path.join(__dirname,'fixtures/skeleton_policy.lua'),'utf8')}
function IsValid(v) return type(v)=="table" and v.valid~=false end
local vec={} vec.__index=vec
function Vector(x,y,z) return setmetatable({x=x or 0,y=y or 0,z=z or 0},vec) end
function vec.__add(a,b) return Vector(a.x+b.x,a.y+b.y,a.z+b.z) end
function vec.__sub(a,b) return Vector(a.x-b.x,a.y-b.y,a.z-b.z) end
function vec.__div(a,b) return Vector(a.x/b,a.y/b,a.z/b) end
function vec.__mul(a,b) return Vector(a.x*b,a.y*b,a.z*b) end
function Angle() return {} end
vector_origin=Vector() DONT_BLEED=-1
function CurTime() return 100 end
function math.Rand(a,b) return (a+b)/2 end
math.random=function() return 1 end
function GetConVar(name) return {GetBool=function() return name~="goremod_gib_blood_impulse" end,GetInt=function() return 100 end,GetFloat=function() return 30 end} end
local pendingCallbacks,messages,receivers={},{},{}
timer={Simple=function(_,fn) pendingCallbacks[#pendingCallbacks+1]=fn end,Create=function() end}
hook={Add=function() end}
game={SinglePlayer=function() return true end}
local current,reading,cursor
net={Start=function(name) current={name=name,values={}} end,
 Broadcast=function() messages[#messages+1]=current end,
 Receive=function(name,callback) receivers[name]=callback end}
for _,kind in ipairs({"String","Vector","Angle","UInt","Float","Bool"}) do
 local tag=kind
 net["Write"..tag]=function(value,bits) current.values[#current.values+1]={tag=tag,value=value,bits=bits} end
 net["Read"..tag]=function(bits)
  local item=reading.values[cursor] cursor=cursor+1
  assert(item and item.tag==tag and item.bits==bits,"Client/server gib packets must keep field order and widths")
  return item.value
 end
end
local particles,decals,sticks=0,0,0
util={AddNetworkString=function() end,PrecacheModel=function() end,Decal=function() decals=decals+1 end,Effect=function() error("Unexpected blood effect") end}
function ParticleEffect() particles=particles+1 end
sound={Play=function() end}
local spawned={}
local function newGib(model)
 local gib={model=model,position=vector_origin,physics={}}
 for _,method in ipairs({"SetAngles","SetCollisionGroup","SetModelScale","Spawn","SetSkin"}) do gib[method]=function() end end
 function gib:SetPos(value) self.position=value end
 function gib:GetPos() return self.position end
 function gib:GetModel() return self.model end
 function gib:GetAngles() return {} end
 function gib:SetMaterial(value) self.material=value end
 function gib:SetBloodColor(value) self.bloodColor=value end
 function gib:GetPhysicsObject() return self.physics end
 function gib:AddCallback(_,callback) self.collide=callback end
 function gib:Remove() self.valid=false end
 for _,method in ipairs({"AddVelocity","AddAngleVelocity","Wake"}) do gib.physics[method]=function() end end
 spawned[#spawned+1]=gib return gib
end
ents={FindByClass=function() return {} end,CreateClientProp=newGib}
goremod_gib_count={}
${read('gore_mod/client_gibs_server.lua')}
assert(goremod_GibHasNoBlood({dmg_type=DMG_BURN}) and goremod_GibHasNoBlood({dmg_type=DMG_SLOWBURN+2}))
assert(not goremod_GibHasNoBlood({dmg_type=2}))
goremod_QueueClientGib("fire.mdl",vector_origin,{dmg_type=DMG_BURN},false)
goremod_QueueClientGib("ordinary.mdl",vector_origin,{dmg_type=2},false)
while #pendingCallbacks>0 do table.remove(pendingCallbacks,1)() end
assert(messages[#messages].name=="LambdaGore_ClientGibsV4","Bloodless gibs require their own compatible packet version")
file={Exists=function() return true end}
COLLISION_GROUP_DEBRIS=1
function goremod_TryStickSmallGib() sticks=sticks+1 end
${read('autorun/client/gore_mod_client_gibs.lua')}
for _,message in ipairs(messages) do
 reading=message cursor=1
 assert(receivers[message.name],"Every server packet must have a client receiver")
 receivers[message.name]()
 assert(cursor==#message.values+1,"The client must consume every field in a mixed gib batch")
end
assert(#spawned==2 and spawned[1].goremod_no_blood and not spawned[2].goremod_no_blood)
assert(spawned[1].bloodColor==DONT_BLEED)
local collision={Speed=100,DeltaTime=0.3,HitPos=vector_origin,HitNormal=Vector(0,0,1)}
spawned[1]:collide(collision)
assert(particles==0 and decals==0 and sticks==1,"Fire gibs must retain collision behavior without blood")
spawned[2]:collide(collision)
assert(particles==1 and decals==1,"Ordinary client gibs must retain blood particles and decals")
ENT={}
${collide}
${takeDamage}
ENT.PhysicsCollide(spawned[1],collision)
assert(particles==1 and decals==1,"Server fire gibs must not bleed on collision")
local damaged=newGib("fresh.mdl")
damaged.damage_Start_delay=0 damaged.gib_Health=40 damaged.fucked=false
local childData
function gore_mod_make_gibs(_,_,data) childData=data end
ENT.OnTakeDamage(damaged,{GetDamageType=function() return DMG_BURN end,GetDamagePosition=function() return vector_origin end,
 GetDamage=function() return 50 end,GetDamageForce=function() return vector_origin end})
assert(damaged.goremod_no_blood and not IsValid(damaged) and childData.no_blood,
 "A gib burned after spawning must become bloodless and pass the state to child gibs")
assert(particles==1 and decals==1)
SERVER=true
${wallStart}
local trail={Remove=function(self) self.valid=false end}
local state={trail=trail}
StartTrail(spawned[1],state)
assert(not IsValid(trail) and not state.trail,"Bloodless gibs must stop native wall blood trails")
local visualQueue={} local MAX_ACTIVE=32
${wallQueue}
Trail(spawned[1],{})
assert(#visualQueue==0,"Bloodless wall slides must not queue blood decals")
print("OK: fire blood suppression, mixed client packet round-trip, ordinary blood, server collisions, burning existing gibs, child propagation and wall trails")
`;
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
if(lauxlib.luaL_dostring(L,to_luastring(source))!==lua.LUA_OK) throw new Error(to_jsstring(lua.lua_tostring(L,-1)));
