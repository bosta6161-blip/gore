const fs=require('fs'),path=require('path');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require(process.env.BUILDMOD_TEST_RUNTIME);
const file=fs.readFileSync(path.resolve(__dirname,'../lua/gore_mod/function.lua'),'utf8')
 .replace(/\/\*[\s\S]*?\*\//g,'').replace(/!=/g,'~=').replace(/!(?!=)/g,'not ').replace(/&&/g,'and').replace(/\|\|/g,'or');
const source=`
function IsValid(v) return type(v)=="table" and v.valid~=false end
function FindMetaTable() return {} end
function include() end
util={AddNetworkString=function() end}
hook={Add=function() end,Remove=function() end}
timer={Create=function() end,Simple=function(_,fn) fn() end}
concommand={Add=function() end}
ents={FindByClass=function() return {} end}
${file}
local protected=setmetatable({valid=true,goremod_ignore_dismemberment=true},
 {__index=function(_,field) error("Protected debug skeleton must not access: "..field) end})
assert(gore_mod_gib_PhysBone(protected,"arm",{})==false)
assert(gore_mod_decap_ragdoll(protected,"arm",{})==nil)
assert(goremod_gib_corpse_and_limbs(protected,0,{})==0)
assert(gore_mod_slice_gib(protected,"arm")==nil)
assert(gore_mod_gib_ragdolll(protected)==nil)
assert(gore_mod_dismember_limb(protected,"arm",{})==false)
assert(gore_mod_ApplyCorpseEffects(protected)==nil)
print("OK: Charple/debug exclusion blocks cuts, severing, fragments, whole-body gibs and corpse initialization")
`;
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
if(lauxlib.luaL_dostring(L,to_luastring(source))!==lua.LUA_OK) throw new Error(to_jsstring(lua.lua_tostring(L,-1)));
