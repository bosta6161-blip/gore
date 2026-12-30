const fs=require('fs'),path=require('path');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require(process.env.BUILDMOD_TEST_RUNTIME);
const functions=fs.readFileSync(path.resolve(__dirname,'../lua/gore_mod/function.lua'),'utf8');
const materials=functions.slice(functions.indexOf('local woundMaterial ='),functions.indexOf('function goremod_AttachGapBonemerge('));
const custom=fs.readFileSync(path.resolve(__dirname,'../lua/gore_mod/custom_list_caps.lua'),'utf8');
const source=`
${fs.readFileSync(path.join(__dirname,'fixtures/skeleton_policy.lua'),'utf8')}
function IsValid(v) return type(v)=="table" and v.valid~=false end
function istable(v) return type(v)=="table" end
function isstring(v) return type(v)=="string" end
function Color(r,g,b,a) return {r=r,g=g,b=b,a=a} end
BLOOD_COLOR_YELLOW=1
${materials}
local function cap()
 local entity={material="custom/base",bonename_parent="head",sub={}}
 function entity:GetMaterial() return self.material end
 function entity:SetMaterial(value) self.material=value end
 function entity:SetColor(value) self.color=value end
 function entity:GetMaterials() return {"models/noob_dev2323/gibs/l4d/master_wound_cmapmaterial","models/clothing"} end
 function entity:GetSubMaterial(index) return self.sub[index] end
 function entity:SetSubMaterial(index,value) self.sub[index]=value end
 return entity
end
local body={goremod_gap_poses={head={parent=5,damageData={dmg_type=0}},arm={parent=2,damageData={dmg_type=2}}}}
function body:GetMaterial() return self.material or "" end
function body:LookupBone() return 6 end
function body:GetModel() return "compatible.mdl" end
function body:GetBoneParent() return 5 end
function body:GetManipulateBoneScale() return {LengthSqr=function() return 3 end} end
function body:DeleteOnRemove() end
for _,kind in ipairs({DMG_SHOCK,DMG_BURN,DMG_SLOWBURN,DMG_BURN+2}) do
 body.goremod_gap_poses.head.damageData={dmg_type=kind}
 local gap=cap()
 assert(goremod_ApplyGapBloodMaterial(gap,body) and gap.material=="models/charple/charple1_sheet")
 assert(gap.color.r==255 and gap.color.g==255 and gap.color.b==255)
end
local ordinary=cap()
assert(not goremod_ApplyGapBloodMaterial(ordinary,body,"arm") and ordinary.material=="custom/base",
 "A burned head wound must not change an unrelated bullet wound")
body.goremod_gap_poses.head.damageData={dmg_type=128,stunstick=true}
assert(goremod_ApplyGapDamageMaterial(cap(),body,"head"))
body.goremod_bloodColor_is_YELLOW=true
local yellow=cap()
assert(goremod_ApplyGapBloodMaterial(yellow,body,"arm") and yellow.sub[0]=="models/noob_dev2323/gibs/l4d/master_wound_cmapmaterial_yellow",
 "Ordinary yellow-blood wounds must retain their existing material")
local shocked=cap()
assert(goremod_ApplyGapBloodMaterial(shocked,body,"head") and shocked.material=="models/charple/charple1_sheet" and not shocked.sub[0],
 "Charple appearance must take priority over yellow blood")
body.goremod_bloodColor_is_YELLOW=false
local latest
ents={Create=function()
 latest=cap()
 for _,method in ipairs({"SetModel","Spawn","SetNotSolid","DrawShadow","SetSkin"}) do latest[method]=function() end end
 return latest
end}
file={Exists=function() return true end}
hook={Run=function() return {model="gap.mdl",bonemerge=true,noYellowTint=true,material="custom/override"} end}
function goremod_AttachGapBonemerge() end
${custom}
assert(goremod_CreateCustomListCap(body,"head",false) and latest.material=="models/charple/charple1_sheet",
 "Custom materials and noYellowTint must not suppress shock/fire appearance")
assert(goremod_CreateCustomListCap(body,"head",true) and latest.material=="models/charple/charple1_sheet",
 "Detached limb caps must follow the same wound damage")
body.goremod_gap_poses.head.damageData={dmg_type=2}
assert(goremod_CreateCustomListCap(body,"head",false) and latest.material=="custom/override")
body.material="models/charple/charple1_sheet"
assert(goremod_ApplyGapDamageMaterial(cap(),body,"arm"),"Existing charred corpses must also get charred caps")
print("OK: shock/fire/stunstick gap materials, per-wound isolation, yellow blood, custom overrides and detached caps")
`;
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
if(lauxlib.luaL_dostring(L,to_luastring(source))!==lua.LUA_OK) throw new Error(to_jsstring(lua.lua_tostring(L,-1)));
