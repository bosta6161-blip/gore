local skeletonSettings = {enabled = true, chance = 100, bulletChance = 100, explosionChance = 100, roll = 49, rolls = 0}
DMG_SLASH, DMG_BURN, DMG_SLOWBURN, DMG_BLAST, DMG_SHOCK = 4, 8, 2097152, 64, 256
DMG_CLUB = 128
DMG_ACID = 1048576
DMG_BULLET, DMG_BUCKSHOT = 2, 536870912
bit = bit or {}
bit.band = bit.band or function(a, b)
    local result, place = 0, 1
    for _ = 1, 32 do
        if a % 2 >= 1 and b % 2 >= 1 then result = result + place end
        a, b, place = math.floor(a / 2), math.floor(b / 2), place * 2
    end
    return result
end
bit.bor = bit.bor or function(a, b) return a + b - bit.band(a, b) end
math.Clamp = function(value, low, high) return math.max(low, math.min(high, value)) end
math.Rand = function()
    skeletonSettings.rolls = skeletonSettings.rolls + 1
    return skeletonSettings.roll
end
function GetConVar(name)
    if name == "goremod_skeleton_EXPEREMENTAL" then
        return {GetBool = function() return skeletonSettings.enabled end}
    end
    if name == "goremod_skeleton_bullet_chance" then return {GetFloat=function() return skeletonSettings.bulletChance end} end
    if name == "goremod_skeleton_explosion_chance" then return {GetFloat=function() return skeletonSettings.explosionChance end} end
    return {GetFloat = function() return name == "goremod_skeleton_chance" and skeletonSettings.chance or 30 end}
end
