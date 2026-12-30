const fs=require('fs'),path=require('path');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require(process.env.BUILDMOD_TEST_RUNTIME);
const code=fs.readFileSync(path.resolve(__dirname,'../lua/gore_mod/function.lua'),'utf8');
const registries=code.split('\n').filter(line=>/^(gib_PhysBone_RAGDOLLS|limb_ragdoll_count|goremod_gib_count) =/.test(line)).join('\n');
const restore=code.slice(code.indexOf('function goremod_RestoreTrackedRagdolls('),code.indexOf('-- Recover slices already'));
const source=`
function IsValid(v) return type(v)=="table" and v.valid~=false end
function isnumber(v) return type(v)=="number" end
local known={slice_gib={[10]=10},main_bone_sigma=10}
local newLimb={slice_gib={[20]=20},main_bone_sigma=20}
function known:DrawShadow(enabled) assert(enabled==false) self.shadow=false end
function newLimb:DrawShadow(enabled) assert(enabled==false) self.shadow=false end
local corpse={gib_bone={[1]=1}}
local ignored={slice_gib={[10]=10},main_bone_sigma=10,goremod_ignore_dismemberment=true}
local ordinary={}
local tracked,limbs,gibs={known},{known},{{}}
gib_PhysBone_RAGDOLLS=tracked limb_ragdoll_count=limbs goremod_gib_count=gibs
${registries}
assert(gib_PhysBone_RAGDOLLS==tracked and limb_ragdoll_count==limbs and goremod_gib_count==gibs,"Lua refresh must retain existing registry identities")
ents={FindByClass=function(class) assert(class=="prop_ragdoll") return {known,newLimb,corpse,ignored,ordinary} end}
local updates,disabled,roots=0,0,0
function goremod_GetSlicePhysBone(_,bone) return bone/10 end
function goremod_DetachLimbRoot(owner,index) assert((owner==known and index==1) or (owner==newLimb and index==2)) roots=roots+1 end
function gore_mod_ForcePhysBonePos2(owner) assert(owner==known or owner==newLimb) updates=updates+1 end
function goremod_DisableHiddenPhysics(owner) assert(owner==corpse) disabled=disabled+1 end
${restore}
goremod_RestoreTrackedRagdolls()
assert(#gib_PhysBone_RAGDOLLS==3 and #limb_ragdoll_count==2 and updates==2 and disabled==1)
goremod_RestoreTrackedRagdolls()
assert(#gib_PhysBone_RAGDOLLS==3 and #limb_ragdoll_count==2,"Repeated recovery must never register duplicate limbs")
-- Recover the exact failure mode of the older code clearing its globals.
gib_PhysBone_RAGDOLLS={} limb_ragdoll_count={}
goremod_RestoreTrackedRagdolls()
assert(#gib_PhysBone_RAGDOLLS==3 and #limb_ragdoll_count==2 and updates==6)
print("OK: registry preservation, existing-slice recovery, exact main-joint selection, deduplication, ordinary/skeleton exclusions and immediate position updates")
`;
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
if(lauxlib.luaL_dostring(L,to_luastring(source))!==lua.LUA_OK) throw new Error(to_jsstring(lua.lua_tostring(L,-1)));
