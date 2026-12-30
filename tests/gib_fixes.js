// Run with BUILDMOD_TEST_RUNTIME pointing to the installed fengari package.
const fs = require('fs');
const path = require('path');
const { lua, lauxlib, lualib, to_luastring, to_jsstring } = require(process.env.BUILDMOD_TEST_RUNTIME);
const root = path.resolve(__dirname, '..');
const read = name => fs.readFileSync(path.join(root, 'lua', name), 'utf8');
const hookSource = read('gore_mod/hook.lua');
const packCode = hookSource.slice(hookSource.indexOf('local gibPacks ='), hookSource.indexOf('hook.Add( "noob_gore_on_gib_destroid"'));
const entity = read('entities/gore_mod_gib_chunk/init.lua');
const collide = entity.slice(entity.indexOf('function ENT:PhysicsCollide'), entity.indexOf('function ENT:OnTakeDamage'));
const client = read('autorun/client/gore_mod_client_gibs.lua');
const clientCollide = client.slice(client.indexOf('local function OnCollide'), client.indexOf('local function ReceiveGibs'));
const source = `
function istable(v) return type(v)=="table" end
function IsValid(v) return type(v)=="table" end
function math.Clamp(v,a,b) return math.max(a,math.min(b,v)) end
function math.Rand(a,b) return a end
function math.Round(v) return math.floor(v+0.5) end
local originalRandom=math.random
math.random=function(a,b) return b and a or 2 end
function table.Random(t) return t[1] end
local vec={}
vec.__index=vec
function Vector(x,y,z) return setmetatable({x=x,y=y,z=z},vec) end
function vec.__add(a,b) return Vector(a.x+b.x,a.y+b.y,a.z+b.z) end
function vec.__mul(a,b) return Vector(a.x*b,a.y*b,a.z*b) end
vector_origin=Vector(0,0,0)
function VectorRand() return vector_origin end
local variation=1
function GetConVar() return {GetInt=function() return variation end} end
function include(name)
 if name=="gore_mod/fallout_gibs.lua" then return (function() ${read('gore_mod/fallout_gibs.lua')} end)() end
 if name=="gore_mod/zippy_gibs.lua" then return (function() ${read('gore_mod/zippy_gibs.lua')} end)() end
 error(name)
end
local customCalls=0
hook={Run=function() customCalls=customCalls+1 return {gibs={{model="custom.mdl"}}} end}
file={Exists=function() return true end}
local spawned={}
function gore_mod_make_gibs(model) spawned[#spawned+1]=model end
local spawn=(function() ${packCode} return SpawnPackGibs end)()
local body={GetBonePosition=function() return vector_origin,{} end,GetBoneSurfaceProp=function() return "flesh" end}
assert(spawn(body,"ValveBiped.Bip01_Head1",0,{no_tiny_gibs=true}))
assert(spawned[1]:find("mosi/fnv",1,true) and customCalls==0)
variation=2 spawned={}
assert(spawn(body,"ValveBiped.Bip01_Head1",0,{no_tiny_gibs=true}))
assert(spawned[1]:find("models/gore/",1,true) and customCalls==0)
variation=0 spawned={}
assert(spawn(body,"ValveBiped.Bip01_Head1",0,{no_tiny_gibs=true}))
assert(spawned[1]=="custom.mdl" and customCalls==1)
print("OK: Fallout/Zippy variation switches despite active custom list; Original restores custom list")
local sticks=0
math.random=function() return 2 end
function goremod_TryStickSmallGib(gib,data,yellow) sticks=sticks+1 assert(yellow==true) end
function CurTime() return 1 end
function ParticleEffect() end
ENT={}
${collide}
local gib={bloodColor_is_YELLOW=true,goremod_yellow=true,GetPos=function() return vector_origin end,GetAngles=function() return {} end}
local data={Speed=100,DeltaTime=1,HitPos=vector_origin}
ENT.PhysicsCollide(gib,data,{})
assert(sticks==1)
${clientCollide}
OnCollide(gib,data)
OnCollide(gib,data)
assert(sticks==3,"Client visual throttling must not skip wall attachment")
print("OK: server/client collision handlers call wall attachment, including throttled client impacts")
`;
const L = lauxlib.luaL_newstate();
lualib.luaL_openlibs(L);
if (lauxlib.luaL_dostring(L, to_luastring(source)) !== lua.LUA_OK) {
    throw new Error(to_jsstring(lua.lua_tostring(L, -1)));
}
// Ragdoll gibs use a separate callback from the chunk entity.
if (!read('gore_mod/function.lua').includes('goremod_TryStickSmallGib(entity, data, entity.bloodColor_is_YELLOW)')) throw new Error('Missing ragdoll wall callback');
