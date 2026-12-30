LambdaGoreLists = LambdaGoreLists or {}
local L = LambdaGoreLists
L.DamageKinds = {"any", "bullet", "slash", "blast", "crush", "burn", "acid", "shock"}
L.MaxRows, L.MaxBytes, L.MaxPacked = 512, 262144, 48000
L.Bones = {
    "ValveBiped.Bip01_Head1", "ValveBiped.Bip01_Spine2", "ValveBiped.Bip01_Pelvis",
    "ValveBiped.Bip01_L_UpperArm", "ValveBiped.Bip01_L_Forearm", "ValveBiped.Bip01_L_Hand",
    "ValveBiped.Bip01_R_UpperArm", "ValveBiped.Bip01_R_Forearm", "ValveBiped.Bip01_R_Hand",
    "ValveBiped.Bip01_L_Thigh", "ValveBiped.Bip01_L_Calf", "ValveBiped.Bip01_L_Foot",
    "ValveBiped.Bip01_R_Thigh", "ValveBiped.Bip01_R_Calf", "ValveBiped.Bip01_R_Foot"
}

function L.ModelPath(value, optional)
    if optional and (value == nil or value == "") then return "" end
    if not isstring(value) then return end
    value = string.lower(string.Trim(value)):gsub("\\", "/")
    -- Older editor presets bundled the same models below this namespace.
    -- Recover saved rows when only the original model paths are installed.
    local prefix = "models/lambda_gore/custom_lists/zippy/"
    if value:sub(1, #prefix) == prefix and not file.Exists(value, "GAME") then
        local original = "models/" .. value:sub(#prefix + 1)
        if file.Exists(original, "GAME") then value = original end
    end
    if #value > 220 or not value:match("^models/[%w_ /%.%-]+%.mdl$")
        or value:find("..", 1, true) or value:find("//", 1, true) then return end
    return value
end

function L.MaterialPath(value)
    if value == nil or value == "" then return "" end
    if not isstring(value) then return end
    value = string.lower(string.Trim(value)):gsub("\\", "/"):gsub("^materials/", ""):gsub("%.vmt$", "")
    if value == "" then return "" end
    if #value > 220 or not value:match("^[%w_ /%.%-]+$") or value:find("..", 1, true) or value:find("//", 1, true) then return end
    return value
end

function L.ResolveAppearance(row, yellow)
    local material, skin = row.material or "", row.skin or 0
    if material == "" and row.kind == "gib" and row.flesh then material = "models/flesh" end
    local override = yellow and row.yellowOverride == true
    if override then material, skin = row.yellowMaterial or "", row.yellowSkin or skin end
    return material, skin, override == true
end

local function Number(value, default, low, high, integer)
    if value == nil then return default end
    if not isnumber(value) or value ~= value or value < low or value > high then return end
    if integer and value ~= math.floor(value) then return end
    return value
end

local function Triple(value, default, low, high)
    if value == nil then return {default, default, default} end
    if not istable(value) then return end
    local result = {}
    for i = 1, 3 do
        result[i] = Number(value[i], nil, low, high)
        if not result[i] then return end
    end
    return result
end

-- Only JSON data is accepted: no functions, expressions or client-supplied Lua.
function L.Validate(definition)
    if not istable(definition) or not isstring(definition.name) or not istable(definition.rows) then
        return nil, "A name and rows are required."
    end
    local name = string.Trim(definition.name)
    if #name < 1 or #name > 64 or name:find("[%c]") then return nil, "Name must contain 1-64 printable characters." end
    local result, count, totals = {name = name, rows = {}}, 0, {}
    for key in pairs(definition.rows) do
        if not isnumber(key) or key < 1 or key ~= math.floor(key) then return nil, "Rows must be an array." end
        count = count + 1
    end
    if count > L.MaxRows or count ~= #definition.rows then return nil, "Use at most 512 consecutive rows." end
    for index, source in ipairs(definition.rows) do
        local problem = "Invalid row " .. index .. "."
        if not istable(source) or (source.kind ~= "gib" and source.kind ~= "gap" and source.kind ~= "limb") then return nil, problem end
        if not isstring(source.bone) or #source.bone < 1 or #source.bone > 100 or source.bone:find("[%c]") then return nil, problem .. " Check the bone name." end
        local row = {kind = source.kind, bone = source.bone,
            model = L.ModelPath(source.model), npc = L.ModelPath(source.npc, true)}
        if not row.model or not row.npc then return nil, problem .. " Use a models/...mdl path." end
        row.material, row.yellowMaterial = L.MaterialPath(source.material), L.MaterialPath(source.yellowMaterial)
        row.skin = Number(source.skin, 0, 0, 255, true)
        row.yellowSkin = Number(source.yellowSkin, row.skin, 0, 255, true)
        row.yellowOverride = source.yellowOverride == true
        if not row.material or not row.yellowMaterial or not row.skin or not row.yellowSkin then
            return nil, problem .. " Check material paths and integer skin IDs (0-255)."
        end
        if row.kind == "gib" then
            row.countMin = Number(source.countMin, 1, 1, 8, true)
            row.countMax = Number(source.countMax, row.countMin, 1, 8, true)
            row.scaleMin = Number(source.scaleMin, 1, 0.1, 3)
            row.scaleMax = Number(source.scaleMax, row.scaleMin, 0.1, 3)
            if not row.countMin or not row.countMax or not row.scaleMin or not row.scaleMax
                or row.countMin > row.countMax or row.scaleMin > row.scaleMax then return nil, problem .. " Check count/scale ranges." end
            row.randomAngle, row.randomPos = source.randomAngle ~= false, source.randomPos == true
            row.flesh, row.ragdoll = source.flesh == true, source.ragdoll == true
            local group = row.npc .. "|" .. row.bone
            totals[group] = (totals[group] or 0) + row.countMax
            if totals[group] > 32 then return nil, problem .. " Maximum 32 gibs per bone and NPC scope." end
        else
            row.damageMin = Number(source.damageMin, 0, 0, 100000)
            row.damageMax = Number(source.damageMax, 100000, 0, 100000)
            row.damageKind = source.damageKind or "any"
            local validKind = false
            for _, kind in ipairs(L.DamageKinds) do if kind == row.damageKind then validKind = true end end
            if not row.damageMin or not row.damageMax or row.damageMin > row.damageMax or not validKind then
                return nil, problem .. " Check damage range/type."
            end
            row.offset = Triple(source.offset, 0, -100, 100)
            row.angles = Triple(source.angles, 0, -360, 360)
            row.size = Triple(source.size, 1, 0.1, 5)
            if not row.offset or not row.angles or not row.size then return nil, problem .. " Check offset, angles and size." end
            row.bonemerge, row.atCut = source.bonemerge == true, source.atCut == true
            if source.femaleOffset then
                row.femaleOffset = Triple(source.femaleOffset, 0, -100, 100)
                if not row.femaleOffset then return nil, problem end
            end
        end
        result.rows[index] = row
    end
    local json = util.TableToJSON(result)
    local packed = json and util.Compress(json)
    -- Leave room for the response catalog and status around a full definition.
    if not packed or #json > L.MaxBytes - 16384 or #packed > L.MaxPacked - 4096 then return nil, "List is too large to save." end
    return result
end

function L.Pack(data)
    local json = util.TableToJSON(data)
    if not json or #json > L.MaxBytes then return end
    local packed = util.Compress(json)
    if not packed or #packed > L.MaxPacked then return end
    return packed
end

function L.ReadPacket()
    local length = net.ReadUInt(16)
    if length < 1 or length > L.MaxPacked then return end
    local packed = net.ReadData(length)
    if not packed or #packed ~= length then return end
    local ok, json = pcall(util.Decompress, packed, L.MaxBytes)
    if not ok or not isstring(json) or #json > L.MaxBytes then return end
    local decodedOK, data = pcall(util.JSONToTable, json)
    if decodedOK and istable(data) then return data end
end
