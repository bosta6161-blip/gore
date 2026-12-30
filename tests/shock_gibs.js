const fs=require('fs'),path=require('path');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require(process.env.BUILDMOD_TEST_RUNTIME);
const root=path.resolve(__dirname,'../lua/gore_mod');
const read=name=>fs.readFileSync(path.join(root,name),'utf8');
const client=read('client_gibs_server.lua'),functions=read('function.lua'),hooks=read('hook.lua');
const velocity=client.slice(client.indexOf('function goremod_GibHasNoBlood('),client.indexOf('local groups,'));
const queue=client.slice(client.indexOf('function goremod_QueueClientGib('),client.indexOf('-- Verifica a troca'));
const factory=functions.slice(functions.indexOf('function gore_mod_make_gibs('),functions.indexOf('-- A render bone can map'));
const fragmentation=hooks.slice(hooks.indexOf('hook.Add( "noob_gore_on_gib_destroid"'));
const normalize=s=>s.replace(/!=/g,'~=').replace(/!(?!=)/g,'not ').replace(/&&/g,'and').replace(/\|\|/g,'or');
const source=`
${fs.readFileSync(path.join(__dirname,'fixtures/skeleton_policy.lua'),'utf8')}
function IsValid(v) return type(v)=="table" and v.valid~=false end
function table.Copy(value) local copy={} for k,v in pairs(value) do copy[k]=v end return copy end
local vec={} vec.__index=vec
function Vector(x,y,z) return setmetatable({x=x or 0,y=y or 0,z=z or 0},vec) end
function vec.__add(a,b) return Vector(a.x+b.x,a.y+b.y,a.z+b.z) end
function vec.__div(a,b) return Vector(a.x/b,a.y/b,a.z/b) end
function vec:Length() return math.sqrt(self.x*self.x+self.y*self.y+self.z*self.z) end
function Angle() return {} end
vector_origin=Vector()
local direction=0
function math.Rand(low,high)
 if low==0 and high==math.pi*2 then local a=(direction%4)*math.pi/2 direction=direction+1 return a end
 return (low+high)/2
end
local clientMode=false
function GetConVar(name) return {GetBool=function() return name=="goremod_gibs_clientside" and clientMode end,GetFloat=function() return 30 end} end
local groups,pendingCount,precached={},0,{}
local function UpdateMode() return clientMode end
local function Limit() return 100 end
local function Schedule() end
util={PrecacheModel=function() end}
local spawned={}
ents={Create=function()
 local gib={physics={}}
 for _,method in ipairs({"SetPos","SetAngles","Spawn","SetSkin"}) do gib[method]=function() end end
 function gib:SetModel(value) self.model=value end
 function gib:SetMaterial(value) self.material=value end
 function gib:GetPhysicsObject() return self.physics end
 function gib.physics:AddVelocity(value) self.velocity=value end
 function gib.physics:AddAngleVelocity() end
 function gib.physics:Wake() end
 spawned[#spawned+1]=gib return gib
end}
${velocity}
${queue}
${normalize(factory)}
local damage={goremod_shock_head_gibs=true,dmg_force=Vector(0,0,50)}
local options={material="custom/original",skin=1}
for _=1,4 do gore_mod_make_gibs("head.mdl",Vector(1,2,3),damage,true,options) end
assert(spawned[1].physics.velocity.x>0 and spawned[2].physics.velocity.y>0 and spawned[3].physics.velocity.x<0 and spawned[4].physics.velocity.y<0,
 "Individual fragments must spread in all four horizontal directions")
for _,gib in ipairs(spawned) do
 assert(gib.material=="models/charple/charple1_sheet")
 assert(gib.physics.velocity.z>=40 and gib.physics.velocity.z<=60,"Short-range forces must produce short upward launches")
end
assert(options.material=="custom/original","A shock override must not mutate shared custom-gib definitions")
gore_mod_make_gibs("ordinary.mdl",vector_origin,{dmg_force=Vector(0,0,2000)},false,options)
assert(spawned[5].material=="custom/original" and spawned[5].physics.velocity.z==155,
 "Ordinary gib appearance and velocity must remain unchanged")
clientMode=true
for _=1,2 do gore_mod_make_gibs("head.mdl",Vector(1,2,3),damage,true,options) end
local group=groups["1:2:3"]
assert(group and #group.gibs==2 and group.custom and #spawned==5)
for _,gib in ipairs(group.gibs) do assert(gib.material=="models/charple/charple1_sheet" and gib.velocity.z>=40 and gib.velocity.z<=60) end
assert(group.gibs[1].velocity.x~=group.gibs[2].velocity.x,"Client fragments need independent directions too")
direction=0
local weak=goremod_GetGibVelocity({goremod_shock_head_gibs=true,dmg_force=Vector(0,0,50)})
direction=0
local strong=goremod_GetGibVelocity({goremod_shock_head_gibs=true,dmg_force=Vector(0,0,100)})
assert(strong.x==weak.x*2 and strong.z==weak.z*2,"Changing dmg_force must scale the actual fragment launch")
local still=goremod_GetGibVelocity({goremod_shock_head_gibs=true,dmg_force=vector_origin})
assert(still.x==0 and still.y==0 and still.z==0,"Zero force must not retain the old hardcoded launch")
local captured={}
clientMode=false
gore_mod_make_gibs("burned.mdl",vector_origin,{dmg_type=DMG_BURN},false)
assert(spawned[#spawned].goremod_no_blood,"Server fire gibs must carry the bloodless flag")
clientMode=true
gore_mod_make_gibs("burned.mdl",Vector(9,9,9),{dmg_type=DMG_SLOWBURN},false)
assert(groups["9:9:9"].bloodless and groups["9:9:9"].gibs[1].noBlood,
 "Client fire gibs must queue the same bloodless flag")
hook={Add=function(_,_,callback) hook.fragment=callback end}
function SpawnPackGibs(_,_,_,data) captured[#captured+1]=data return true end
${normalize(fragmentation)}
local body={LookupBone=function(_,name) return name=="ValveBiped.Bip01_Head1" and 6 or 2 end}
local sharedDamage={dmg_type=DMG_SHOCK}
hook.fragment(body,"ValveBiped.Bip01_Head1",sharedDamage)
hook.fragment(body,"arm",sharedDamage)
assert(captured[1].goremod_shock_head_gibs and not captured[2].goremod_shock_head_gibs and not sharedDamage.goremod_shock_head_gibs,
 "Direct shock head hits must get the effect without leaking it to other limbs")
print("OK: Charple head gibs, per-fragment upward cone, server/client parity, custom-material isolation and direct shock hits")
`;
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
if(lauxlib.luaL_dostring(L,to_luastring(source))!==lua.LUA_OK) throw new Error(to_jsstring(lua.lua_tostring(L,-1)));
