-- Menu settings belong to the server. Save only validated Lambda Gore CVars;
-- never write the player's entire config.cfg or execute supplied commands.
local config = LambdaGoreConfig
local path = "lambda_gore/settings.json"
local saved
local function SavedValues()
    if saved then return saved end
    saved = {}
    local raw = file.Read(path, "DATA")
    local data = raw and #raw <= 65536 and util.JSONToTable(raw)
    if istable(data) then
        for name, value in pairs(data) do
            local normalized = config.Normalize(name, value)
            if normalized ~= nil then saved[name] = normalized end
        end
    end
    return saved
end

function config.SaveValues(values)
    local merged = table.Copy(SavedValues())
    for name, value in pairs(values) do
        local normalized = config.Normalize(name, value)
        if normalized == nil then return false end
        merged[name] = normalized
    end
    local json = util.TableToJSON(merged, true)
    if not json then return false end
    local ok = pcall(function()
        file.CreateDir("lambda_gore")
        file.Write(path, json)
    end)
    if not ok or file.Read(path, "DATA") ~= json then return false end
    saved = merged
    return true
end

local function Restore()
    for name, value in pairs(SavedValues()) do
        local cv = GetConVar(name)
        if cv then cv:SetFloat(value) end
    end
end
-- Deferred restoration also works if another addon sets defaults in Initialize.
hook.Add("Initialize", "LambdaGore_RestoreSettings", function() timer.Simple(0, Restore) end)
timer.Simple(0, Restore)
