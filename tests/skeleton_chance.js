const fs=require('fs'),path=require('path');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require(process.env.BUILDMOD_TEST_RUNTIME);
const skeleton=fs.readFileSync(path.resolve(__dirname,'../lua/gore_mod/skeleton.lua'),'utf8');
const policy=skeleton.slice(0,skeleton.indexOf('function goremod_SpawnBonemergeSkeleton('));
const source=`
${fs.readFileSync(path.join(__dirname,'fixtures/skeleton_policy.lua'),'utf8')}
${policy}
local function allows(kind, slice) return goremod_ShouldExposeSkeleton({dmg_type=kind,slice=slice}) end
skeletonSettings.enabled=false
for _,kind in ipairs({0,DMG_BURN,DMG_SLOWBURN,DMG_BLAST,DMG_SHOCK,DMG_ACID}) do
 assert(not allows(kind), "Disabled experimental setting must block every damage type")
end
skeletonSettings.enabled=true skeletonSettings.chance=0 skeletonSettings.bulletChance=0 skeletonSettings.explosionChance=0
assert(not allows(0) and not allows(2), "Zero chance must exclude ordinary damage")
assert(not allows(DMG_BLAST) and not allows(DMG_BUCKSHOT),"The explosion and shotgun sliders must both support zero chance")
for _,kind in ipairs({DMG_BURN,DMG_SLOWBURN,DMG_SHOCK,DMG_BLAST+DMG_SHOCK,DMG_ACID,DMG_ACID+2}) do
 assert(allows(kind), "Fire, shock and acid must ignore the random chance")
 assert(allows(kind,true), "An internal slice flag must not block forced damage types")
end
skeletonSettings.bulletChance=100 skeletonSettings.explosionChance=100
assert(allows(DMG_BULLET) and allows(DMG_BUCKSHOT) and allows(DMG_BLAST),"Both damage sliders must support guaranteed skeletons")
assert(skeletonSettings.rolls==0, "Forced and impossible cases must not roll random numbers")
assert(goremod_GetSkeletonMaterial({dmg_type=2})=="models/flesh")
assert(goremod_GetSkeletonMaterial({dmg_type=DMG_SHOCK})=="models/charple/charple1_sheet")
assert(goremod_GetSkeletonMaterial({dmg_type=DMG_ACID})=="" and goremod_GetSkeletonMaterial({dmg_type=DMG_ACID+DMG_SHOCK})=="",
 "Acid must use native skeleton materials, including combined damage flags")
skeletonSettings.chance=100
assert(allows(0) and not allows(DMG_SLASH) and not allows(DMG_SLASH+DMG_SHOCK))
assert(not allows(0,true), "Cutting without a damage mask must also exclude skeletons")
skeletonSettings.chance=0 skeletonSettings.bulletChance=50 skeletonSettings.roll=49
local damage={dmg_type=2}
damage.goremod_skeleton_allowed=goremod_ShouldExposeSkeleton(damage)
assert(damage.goremod_skeleton_allowed)
local rolls=skeletonSettings.rolls
damage.slice=true
assert(goremod_ShouldExposeSkeleton(damage) and skeletonSettings.rolls==rolls,
 "One successful cut must reuse its roll even if the limb routine later changes slice")
skeletonSettings.roll=50
assert(not allows(2), "A roll at the chance boundary must fail")
damage={dmg_type=2,goremod_skeleton_allowed=false}
rolls=skeletonSettings.rolls
assert(not goremod_ShouldExposeSkeleton(damage) and skeletonSettings.rolls==rolls,
 "A failed roll must not reroll in the spawn notification")
skeletonSettings.explosionChance=20 skeletonSettings.roll=19
assert(allows(DMG_BLAST) and allows(DMG_BULLET),"Each damage slider must use its own threshold")
skeletonSettings.roll=20
assert(not allows(DMG_BLAST) and allows(DMG_BULLET),"Explosion chance must be independent of bullet chance")
assert(not allows(DMG_BLAST+DMG_BULLET),"Combined blast/bullet damage must use the explosion slider")
skeletonSettings.explosionChance=75 skeletonSettings.roll=74
assert(allows(DMG_BLAST))
skeletonSettings.roll=75
assert(not allows(DMG_BLAST),"Explosion skeleton chance must use the requested 75 percent boundary")
print("OK: experimental gate, chance boundaries, slash exclusion, forced fire/blast/shock, and one roll per cut")
`;
const L=lauxlib.luaL_newstate();lualib.luaL_openlibs(L);
if(lauxlib.luaL_dostring(L,to_luastring(source))!==lua.LUA_OK) throw new Error(to_jsstring(lua.lua_tostring(L,-1)));
