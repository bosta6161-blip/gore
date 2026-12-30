-- O cliente edita um rascunho; apenas este receptor altera as ConVars.
-- Nunca aceite nomes arbitrários nem execute comandos enviados pelo cliente.
util.AddNetworkString("LambdaGore_ConfigAction")
util.AddNetworkString("LambdaGore_ConfigSync")
local config = LambdaGoreConfig
include("gore_mod/config_store.lua")
local nextRequest = setmetatable({}, {__mode = "k"})

local function Reply(ply, requestID, result)
    local values = {}
    if result ~= "busy" then
        for _, option in ipairs(config.options) do
            local cv = GetConVar(option.name)
            if cv then values[option.name] = cv:GetFloat() end
        end
    end
    net.Start("LambdaGore_ConfigSync")
        net.WriteUInt(requestID, 16)
        net.WriteString(result)
        net.WriteBool(game.SinglePlayer() or ply:IsAdmin())
        net.WriteTable(values)
    net.Send(ply)
end

net.Receive("LambdaGore_ConfigAction", function(length, ply)
    if not IsValid(ply) or length > 32768 then return end
    local action = net.ReadString()
    local requestID = net.ReadUInt(16)
    if (nextRequest[ply] or 0) > CurTime() then
        -- Responder evita deixar o botão Aplicar preso após uma atualização.
        Reply(ply, requestID, "busy")
        return
    end
    nextRequest[ply] = CurTime() + 0.25
    if action == "request" then Reply(ply, requestID, "snapshot") return end
    if action ~= "apply" then return end
    if not game.SinglePlayer() and not ply:IsAdmin() then Reply(ply, requestID, "denied") return end

    local changes = net.ReadTable()
    if not istable(changes) then Reply(ply, requestID, "invalid") return end
    local validated = {}
    local count = 0
    -- Valide o lote inteiro antes de alterar qualquer valor.
    for name, value in pairs(changes) do
        local normalized = config.Normalize(name, value)
        if normalized == nil or not GetConVar(name) then Reply(ply, requestID, "invalid") return end
        count = count + 1
        if count > #config.options then Reply(ply, requestID, "invalid") return end
        validated[name] = normalized
    end
    -- A failed disk write must not be reported as a successful save.
    if not config.SaveValues(validated) then
        ErrorNoHalt("[Lambda Gore] Could not save data/lambda_gore/settings.json\n")
        Reply(ply, requestID, "save_failed")
        return
    end
    for name, value in pairs(validated) do GetConVar(name):SetFloat(value) end
    Reply(ply, requestID, "applied")
end)
