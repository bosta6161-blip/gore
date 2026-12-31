-- Lambda Gore: menu cliente com rascunho local e confirmação do servidor.
-- Nenhum slider executa comandos: as alterações só saem ao clicar em Aplicar.
if not LambdaGoreConfig then include("gore_mod/config_schema.lua") end
local config = LambdaGoreConfig
local state = {values = {}, draft = {}, ready = false, canEdit = false, serial = 0}
local lastPage = "general"

-- Decorative client-only buttons, in the requested left-to-right order.
local chuds = {
    {name = "Expie", material = Material("expie/expie_chud.png", "smooth")},
    {name = "Dune", material = Material("expie/dune.png", "smooth"), size = 1.1},
    {name = "Milky", material = Material("expie/milky.png", "smooth")}
}

local function BuildExperimentalChuds(parent)
    local row = vgui.Create("DPanel", parent)
    row:Dock(TOP)
    row:DockMargin(0, 320, 8, 8)
    row:SetTall(245)
    row.Paint = function() end
    local buttons = {}
    for index, definition in ipairs(chuds) do
        local button = vgui.Create("DButton", row)
        buttons[index] = button
        button:SetText("")
        button:SetTooltip(definition.name)
        button:SetDrawBackground(false)
        local scaleX, scaleY, angle = 1, 1, 0
        local velocityX, velocityY, velocityAngle = 0, 0, 0
        local channel
        button.OnMousePressed = function(self, code)
            if code ~= MOUSE_LEFT then return end
            velocityX = math.Clamp(velocityX + math.Rand(6.5, 9.5), -20, 20)
            velocityY = math.Clamp(velocityY - math.Rand(9, 13), -24, 24)
            velocityAngle = math.Clamp(velocityAngle + math.Rand(-240, 240), -480, 480)
            scaleX = math.Clamp(scaleX + 0.22, 0.45, 1.75)
            scaleY = math.Clamp(scaleY - 0.30, 0.25, 1.60)
            local pitch = math.Rand(0.75, 1.35)
            local function Fallback()
                local player = LocalPlayer()
                if IsValid(self) and IsValid(player) then
                    player:EmitSound("milk/squeakytoy.wav", 75, math.Clamp(math.Round(pitch * 100), 45, 150), 1, CHAN_AUTO)
                end
            end
            if file.Exists("sound/milk/squeakytoy.wav", "GAME") then
                self.squeakSerial = (self.squeakSerial or 0) + 1
                local serial = self.squeakSerial
                if IsValid(channel) then channel:Stop() end
                sound.PlayFile("sound/milk/squeakytoy.wav", "noplay noblock", function(station)
                    if not IsValid(self) or self.squeakSerial ~= serial then
                        if IsValid(station) then station:Stop() end
                        return
                    end
                    if IsValid(station) then
                        channel = station
                        station:SetPlaybackRate(pitch)
                        station:SetVolume(1)
                        station:Play()
                    else Fallback() end
                end)
            else Fallback() end
        end
        button.Think = function()
            local dt = math.min(FrameTime(), 0.05)
            velocityX = velocityX + ((1 - scaleX) * 145 - velocityX * 14.5) * dt
            velocityY = velocityY + ((1 - scaleY) * 145 - velocityY * 14.5) * dt
            velocityAngle = velocityAngle + (-angle * 145 * 0.85 - velocityAngle * 14.5 * 0.95) * dt
            scaleX = math.Clamp(scaleX + velocityX * dt, 0.45, 1.75)
            scaleY = math.Clamp(scaleY + velocityY * dt, 0.25, 1.60)
            angle = math.Clamp(angle + velocityAngle * dt, -30, 30)
        end
        button.Paint = function(self, w, h)
            local material = definition.material
            if material:IsError() then return end
            local ratio = material:Width() / math.max(material:Height(), 1)
            local height = math.min(h * 0.9, w * 0.9 / ratio) * (definition.size or 1)
            surface.SetMaterial(material)
            surface.SetDrawColor(255, 255, 255, 255)
            surface.DrawTexturedRectRotated(w / 2, h / 2, height * ratio * scaleX, height * scaleY, angle)
        end
        button.OnRemove = function() if IsValid(channel) then channel:Stop() end end
    end
    row.PerformLayout = function(self, w)
        local width = math.min(225, math.max(1, (w - 16) / 3))
        local left = (w - width * 3 - 16) / 2
        for index, button in ipairs(buttons) do
            button:SetSize(width, 225)
            button:SetPos(left + (index - 1) * (width + 8), 10)
        end
    end
end
goremod_CL_blacklist = goremod_CL_blacklist or {}

local C = {
    background = Color(16, 18, 23), sidebar = Color(22, 25, 31), card = Color(29, 33, 41),
    hover = Color(39, 44, 54), accent = Color(224, 65, 82), soft = Color(60, 31, 41),
    text = Color(238, 240, 245), muted = Color(160, 169, 185), line = Color(46, 52, 63),
    green = Color(120, 210, 166), amber = Color(242, 192, 112)
}
surface.CreateFont("LambdaGore.Title", {font = "Roboto", size = 25, weight = 800})
surface.CreateFont("LambdaGore.Page", {font = "Roboto", size = 22, weight = 700})
surface.CreateFont("LambdaGore.Text", {font = "Roboto", size = 16, weight = 500})
surface.CreateFont("LambdaGore.Small", {font = "Roboto", size = 14, weight = 400})
surface.CreateFont("LambdaGore.Button", {font = "Roboto", size = 15, weight = 700})

local function Same(a, b)
    return a ~= nil and b ~= nil and math.abs(a - b) < 0.0001
end
local function Editable()
    return state.ready and state.canEdit and not state.inFlight
end
local function Value(name)
    if state.draft[name] ~= nil then return state.draft[name] end
    return state.values[name] or config.byName[name].default
end
local function DirtyCount()
    return table.Count(state.draft)
end
local function Notify(message, error)
    notification.AddLegacy(message, error and NOTIFY_ERROR or NOTIFY_GENERIC, 4)
end
local function Refresh(rebuild)
    if not IsValid(LambdaGoreMenu) then return end
    if rebuild then LambdaGoreMenu:BuildPage() else LambdaGoreMenu:RefreshControls() end
end
local function Stage(name, value)
    if not Editable() or state.values[name] == nil then return end
    value = config.Normalize(name, value)
    if value == nil then return end
    state.draft[name] = not Same(value, state.values[name]) and value or nil
end
local function StageValues(values)
    if not Editable() then return end
    for name, value in pairs(values) do Stage(name, value) end
    Refresh(true)
end

local function Send(action, changes)
    if util.NetworkStringToID("LambdaGore_ConfigAction") == 0 then
        state.message = "Restart the map or server to load the updated configuration menu."
        return false
    end
    state.serial = (state.serial + 1) % 65536
    net.Start("LambdaGore_ConfigAction")
        net.WriteString(action)
        net.WriteUInt(state.serial, 16)
        if action == "apply" then net.WriteTable(changes) end
    net.SendToServer()
    state.nextPoll = CurTime() + 4
    if action == "apply" then
        state.inFlight = CurTime()
        state.applyID = state.serial
        state.submitted = table.Copy(changes)
    end
    return true
end

net.Receive("LambdaGore_ConfigSync", function()
    local requestID = net.ReadUInt(16)
    local result = net.ReadString()
    local canEdit = net.ReadBool()
    local values = net.ReadTable()
    if not istable(values) then return end
    if result == "busy" then
        if requestID == state.applyID then
            state.inFlight, state.applyID, state.submitted = nil, nil, nil
            state.message = "Please wait a moment before applying again."
            Refresh()
        end
        return
    end
    local first = not state.ready
    state.ready = true
    state.canEdit = canEdit
    state.values = values
    -- Não apague uma edição nova se uma resposta antiga chegar após um timeout.
    if requestID == state.applyID then
        state.inFlight = nil
        if result == "applied" then
            for name, value in pairs(state.submitted or {}) do
                if Same(state.draft[name], value) then state.draft[name] = nil end
            end
            Notify("Settings applied and saved on the server.")
        end
        state.applyID, state.submitted = nil, nil
    end
    for name, value in pairs(state.draft) do
        if Same(value, values[name]) then state.draft[name] = nil end
    end
    local errors = {denied = "Only administrators can change these settings.",
        save_failed = "Could not save server settings. Changes were not applied. Check the server console.",
        invalid = "The server rejected these changes. Refresh the values and try again.",
        busy = "Please wait a moment before applying again."}
    state.message = errors[result]
    if errors[result] and result ~= "busy" then Notify(errors[result], true) end
    Refresh(first)
end)

net.Receive("LambdaGore_GapBlacklistSync", function()
    local models = net.ReadTable()
    if not istable(models) then return end
    goremod_CL_blacklist = models
    if IsValid(LambdaGoreMenu) and LambdaGoreMenu.RefreshBlacklist then
        LambdaGoreMenu:RefreshBlacklist()
    end
end)

local function Label(parent, text, font, color)
    local label = vgui.Create("DLabel", parent)
    label:SetFont(font or "LambdaGore.Text")
    label:SetTextColor(color or C.text)
    label:SetText(text)
    return label
end
local function Button(parent, text, accent)
    local button = vgui.Create("DButton", parent)
    button:SetText(text)
    button:SetFont("LambdaGore.Button")
    button:SetTextColor(C.text)
    button.Paint = function(self, w, h)
        local enabled = self:IsEnabled()
        draw.RoundedBox(6, 0, 0, w, h, not enabled and C.sidebar or (accent and C.accent or (self:IsHovered() and C.hover or C.card)))
        self:SetTextColor(enabled and C.text or C.muted)
    end
    return button
end
local function Entry(parent, placeholder)
    local entry = vgui.Create("DTextEntry", parent)
    entry:SetFont("LambdaGore.Text")
    entry:SetPlaceholderText(placeholder)
    entry:SetTextColor(C.text)
    entry:SetHighlightColor(C.accent)
    entry:SetCursorColor(C.text)
    entry.Paint = function(self, w, h)
        draw.RoundedBox(6, 0, 0, w, h, C.card)
        if self:GetValue() == "" and not self:HasFocus() then
            draw.SimpleText(placeholder, "LambdaGore.Small", 9, h / 2, C.muted, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
        self:DrawTextEntryText(C.text, C.accent, C.text)
    end
    return entry
end
local function SkinScroll(scroll)
    local bar = scroll:GetVBar()
    bar:SetWide(7)
    bar:SetHideButtons(true)
    bar.Paint = function() end
    bar.btnGrip.Paint = function(_, w, h) draw.RoundedBox(3, 0, 0, w, h, C.line) end
end
local function SearchText(value)
    value = string.lower(value)
    for accented, plain in pairs({["á"]="a", ["à"]="a", ["ã"]="a", ["â"]="a", ["é"]="e", ["ê"]="e", ["í"]="i", ["ó"]="o", ["ô"]="o", ["õ"]="o", ["ú"]="u", ["ç"]="c"}) do
        value = string.Replace(value, accented, plain)
    end
    return string.Trim(value)
end
local function SetEnabled(panel, enabled)
    panel:SetEnabled(enabled)
    panel:SetMouseInputEnabled(enabled)
end

local function SettingCard(parent, option, frame)
    local card = vgui.Create("DPanel", parent)
    card:Dock(TOP)
    card:DockMargin(0, 0, 9, 10)
    card:SetTall(option.kind == "bool" and 120 or 154)
    card:SetTooltip(option.name .. " | Default: " .. option.default)
    card.Paint = function(_, w, h)
        draw.RoundedBox(8, 0, 0, w, h, C.card)
        if state.draft[option.name] ~= nil then draw.RoundedBox(2, 0, 12, 3, h - 24, C.accent) end
    end
    local title = Label(card, option.title, "LambdaGore.Text")
    local description = Label(card, option.description, "LambdaGore.Small", C.muted)
    description:SetWrap(true)
    local reset = Button(card, "↺")
    reset:SetTooltip("Stage the default value for this setting")
    reset.DoClick = function() Stage(option.name, option.default) Refresh() end
    local control
    local valueLabel
    if option.kind == "bool" then
        control = Button(card, "")
        control.Paint = function(self, w, h)
            local on = Value(option.name) ~= 0
            draw.RoundedBox(h / 2, 0, 0, w, h, on and C.accent or C.line)
            draw.RoundedBox(h / 2, on and w - h + 3 or 3, 3, h - 6, h - 6, self:IsEnabled() and C.text or C.muted)
        end
        control.DoClick = function() Stage(option.name, Value(option.name) == 0 and 1 or 0) end
        valueLabel = Label(card, "", "LambdaGore.Small", C.muted)
    elseif option.kind == "choice" then
        control = vgui.Create("DComboBox", card)
        control:SetFont("LambdaGore.Text")
        control:SetSortItems(false)
        for _, choice in ipairs(option.choices) do control:AddChoice(choice[2], choice[1]) end
        control.OnSelect = function(self, _, _, data) if not self.updating then Stage(option.name, data) end end
    else
        control = vgui.Create("DNumSlider", card)
        control:SetMin(option.min)
        control:SetMax(option.max)
        control:SetDecimals(option.decimals)
        control:SetText(option.unit and ("Value (" .. option.unit .. ")") or "Value")
        control:SetDark(false)
        control.Label:SetTextColor(C.muted)
        control.TextArea:SetTextColor(C.text)
        control.TextArea:SetTooltip("Enter a value or drag the slider")
        control.OnValueChanged = function(self, value) if not self.updating then Stage(option.name, value) end end
    end
    function card:Sync()
        local available = state.values[option.name] ~= nil
        SetEnabled(control, Editable() and available)
        SetEnabled(reset, Editable() and available)
        control.updating = true
        if option.kind == "number" then
            control:SetValue(Value(option.name))
        elseif option.kind == "choice" then
            local value = Value(option.name)
            -- O modo legado 2 também preserva o corpo no processamento atual.
            if option.name == "goremod_npc_explode_type" and value == 2 then value = 3 end
            for _, choice in ipairs(option.choices) do
                if choice[1] == value then control:SetValue(choice[2]) end
            end
        end
        control.updating = false
        if valueLabel then valueLabel:SetText(available and (Value(option.name) ~= 0 and "Enabled" or "Disabled") or "Waiting for server") end
    end
    local baseThink = card.Think
    card.Think = function(self)
        if baseThink then baseThink(self) end
        if valueLabel and state.values[option.name] ~= nil then valueLabel:SetText(Value(option.name) ~= 0 and "Enabled" or "Disabled") end
    end
    card.PerformLayout = function(_, w, h)
        title:SetPos(16, 14) title:SetSize(w - 112, 24)
        description:SetPos(16, 48) description:SetSize(w - 32, 55)
        reset:SetPos(w - 44, h - 34) reset:SetSize(28, 24)
        if option.kind == "bool" then
            control:SetPos(w - 78, 14) control:SetSize(60, 28)
            valueLabel:SetPos(16, h - 30) valueLabel:SetSize(w - 80, 24)
        else
            control:SetPos(16, h - 43) control:SetSize(w - 76, 32)
        end
    end
    frame.controls[#frame.controls + 1] = card
    card:Sync()
end

local function BlacklistAction(action, model)
    if action ~= "request" and not Editable() then return end
    net.Start("LambdaGore_GapBlacklistAction")
        net.WriteString(action)
        net.WriteString(model or "")
    net.SendToServer()
end
local function BuildBlacklist(canvas, frame)
    local note = Label(canvas, "This blacklist is saved immediately on the server. It blocks gore without disabling gore.", "LambdaGore.Small", C.amber)
    note:Dock(TOP) note:SetTall(52) note:SetWrap(true) note:DockMargin(0, 0, 12, 8)
    local filter = Entry(canvas, "Filter model paths...")
    filter:Dock(TOP) filter:SetTall(34) filter:DockMargin(0, 0, 12, 10)
    local count = Label(canvas, "", "LambdaGore.Small", C.muted)
    count:Dock(TOP) count:SetTall(24)
    local list = vgui.Create("DListView", canvas)
    list:Dock(TOP) list:SetTall(260) list:DockMargin(0, 0, 12, 12)
    list:SetMultiSelect(false)
    local column = list:AddColumn("Model path")
    column.Header:SetTextColor(C.text)
    column.Header.Paint = function(_, w, h) draw.RoundedBox(0, 0, 0, w, h, C.hover) end
    list.Paint = function(_, w, h) draw.RoundedBox(6, 0, 0, w, h, C.sidebar) end
    local remove = Button(canvas, "Remove selected model")
    remove:Dock(TOP) remove:SetTall(34) remove:DockMargin(0, 0, 12, 14)
    frame.blacklistButtons = {remove}
    function frame:RefreshBlacklist()
        if not IsValid(list) then return end
        list:Clear()
        local models = {}
        for model, enabled in pairs(goremod_CL_blacklist) do
            if enabled and string.find(string.lower(model), string.lower(filter:GetValue()), 1, true) then models[#models + 1] = model end
        end
        table.sort(models)
        count:SetText(#models .. " model(s) in the blacklist")
        for _, model in ipairs(models) do
            local line = list:AddLine(model)
            for _, label in ipairs(line.Columns) do label:SetTextColor(C.text) end
            line.Paint = function(self, w, h) draw.RoundedBox(0, 0, 0, w, h, self:IsSelected() and C.soft or (self:IsHovered() and C.hover or C.card)) end
            line.OnRightClick = function()
                local menu = DermaMenu()
                menu:AddOption("Copy model path", function() SetClipboardText(model) end):SetIcon("icon16/page_copy.png")
                if Editable() then menu:AddOption("Remove from blacklist", function() BlacklistAction("remove", model) end):SetIcon("icon16/delete.png") end
                menu:Open()
            end
        end
    end
    filter.OnValueChange = function() frame:RefreshBlacklist() end
    remove.DoClick = function()
        local selected = list:GetSelectedLine()
        local line = selected and list:GetLine(selected)
        if IsValid(line) then BlacklistAction("remove", line:GetColumnText(1)) else Notify("Select a model from the blacklist.", true) end
    end
    local path = Entry(canvas, "models/folder/model.mdl")
    path:Dock(TOP) path:SetTall(34) path:DockMargin(0, 0, 12, 8)
    local add = Button(canvas, "Add model path to blacklist")
    add:Dock(TOP) add:SetTall(34) add:DockMargin(0, 0, 12, 8)
    local function AddModel(model)
        model = string.Trim(string.lower(model or ""))
        if not string.StartWith(model, "models/") or not string.EndsWith(model, ".mdl") then Notify("Enter a models/... path ending in .mdl.", true) return end
        BlacklistAction("add", model)
    end
    add.DoClick = function() AddModel(path:GetValue()) end
    path.OnEnter = add.DoClick
    local crosshair = Button(canvas, "Blacklist model under crosshair")
    crosshair:Dock(TOP) crosshair:SetTall(34) crosshair:DockMargin(0, 0, 12, 10)
    crosshair.DoClick = function()
        local ply = LocalPlayer()
        local trace = IsValid(ply) and ply:GetEyeTrace()
        if not trace or not IsValid(trace.Entity) then Notify("Aim at an entity with a valid model.", true) return end
        AddModel(trace.Entity:GetModel())
    end
    frame.blacklistButtons = {remove, add, crosshair, path}
    frame:RefreshBlacklist()
    BlacklistAction("request")
end

local function BuildPresets(canvas, frame)
    frame.presetButtons = {}
    for _, preset in ipairs(config.presets) do
        local card = vgui.Create("DPanel", canvas)
        card:Dock(TOP) card:SetTall(146) card:DockMargin(0, 0, 12, 12)
        card.Paint = function(_, w, h) draw.RoundedBox(8, 0, 0, w, h, C.card) end
        local title = Label(card, preset.title, "LambdaGore.Page")
        local description = Label(card, preset.description, "LambdaGore.Small", C.muted)
        description:SetWrap(true)
        local button = Button(card, "Stage preset", true)
        button.DoClick = function() StageValues(preset.values) Notify("Preset staged. Click Apply to save.") end
        frame.presetButtons[#frame.presetButtons + 1] = button
        card.PerformLayout = function(_, w, h)
            title:SetPos(16, 12) title:SetSize(w - 32, 26)
            description:SetPos(16, 44) description:SetSize(w - 32, 44)
            button:SetPos(16, h - 42) button:SetSize(150, 30)
        end
    end
end

function GoremodOpenConfirmMenu(requestedPage)
    local target
    if isstring(requestedPage) then
        for _, page in ipairs(config.pages) do
            if page.id == requestedPage then target = requestedPage break end
        end
    end
    if target then lastPage = target end
    if IsValid(LambdaGoreMenu) then
        if target then LambdaGoreMenu.page = target LambdaGoreMenu:BuildPage() end
        LambdaGoreMenu:MakePopup()
        return
    end
    local frame = vgui.Create("DFrame")
    LambdaGoreMenu = frame
    frame:SetSize(math.min(1080, ScrW() - 24), math.min(780, ScrH() - 24))
    frame:SetMinWidth(math.min(680, ScrW() - 24))
    frame:SetMinHeight(math.min(460, ScrH() - 24))
    frame:SetSizable(true) frame:SetScreenLock(true)
    frame:SetTitle("") frame:ShowCloseButton(false)
    frame:DockPadding(0, 76, 0, 0)
    frame:Center() frame:MakePopup()
    frame.page = lastPage
    frame.controls = {}
    frame.Paint = function(self, w, h)
        Derma_DrawBackgroundBlur(self, self.m_fCreateTime)
        draw.RoundedBox(10, 0, 0, w, h, C.background)
        draw.RoundedBoxEx(10, 0, 0, w, 76, C.sidebar, true, true, false, false)
        draw.RoundedBox(2, 20, 20, 4, 34, C.accent)
        draw.SimpleText("LAMBDA GORE", "LambdaGore.Title", 36, 15, C.text)
        draw.SimpleText("CONFIGURATION", "LambdaGore.Small", 37, 44, C.muted)
    end
    local close = Button(frame, "×")
    close:SetTooltip("Close menu")
    close.DoClick = function() frame:Close() end
    local sync = Button(frame, "Refresh")
    sync:SetTooltip("Refresh server values without discarding pending changes")
    sync.DoClick = function() if not state.inFlight then Send("request") end end

    local footer = vgui.Create("DPanel", frame)
    footer:Dock(BOTTOM) footer:SetTall(76)
    footer.Paint = function(_, w, h) draw.RoundedBoxEx(10, 0, 0, w, h, C.sidebar, false, false, true, true) end
    local status = Label(footer, "", "LambdaGore.Small", C.muted)
    status:SetWrap(true)
    local discard = Button(footer, "Revert")
    discard:SetTooltip("Discard changes that have not been applied")
    discard.DoClick = function() state.draft = {} state.message = nil Refresh(true) end
    local apply = Button(footer, "Apply", true)
    apply.DoClick = function()
        if Editable() and DirtyCount() > 0 then Send("apply", state.draft) frame:RefreshControls() end
    end
    footer.PerformLayout = function(_, w)
        status:SetPos(18, 10) status:SetSize(math.max(100, w - 294), 56)
        discard:SetPos(w - 260, 21) discard:SetSize(100, 34)
        apply:SetPos(w - 150, 21) apply:SetSize(132, 34)
    end
    local side = vgui.Create("DPanel", frame)
    side:Dock(LEFT) side:SetWide(208)
    side.Paint = function(_, w, h) draw.RoundedBox(0, 0, 0, w, h, C.sidebar) end
    local reset = Button(side, "Restore defaults")
    reset:Dock(BOTTOM) reset:SetTall(34) reset:DockMargin(12, 12, 12, 16)
    reset.DoClick = function()
        if not Editable() then return end
        Derma_Query("Stage the default values for all settings? The blacklist will be kept. You will still need to click Apply.",
            "Restore defaults", "Stage defaults", function()
                local defaults = {}
                for _, option in ipairs(config.options) do defaults[option.name] = option.default end
                StageValues(defaults)
            end, "Cancel")
    end
    local navigation = vgui.Create("DScrollPanel", side)
    navigation:Dock(FILL) SkinScroll(navigation)
    local body = vgui.Create("DPanel", frame)
    body:Dock(FILL) body:DockPadding(20, 14, 12, 12) body.Paint = function() end
    local access = Label(body, "Checking server permissions and settings...", "LambdaGore.Small", C.amber)
    access:Dock(TOP) access:SetTall(40) access:SetWrap(true) access:DockMargin(0, 0, 8, 8)
    local search = Entry(body, "Search settings in all categories...")
    search:Dock(TOP) search:SetTall(36) search:DockMargin(0, 0, 8, 14)
    local heading = Label(body, "", "LambdaGore.Page")
    heading:Dock(TOP) heading:SetTall(30)
    local subtitle = Label(body, "", "LambdaGore.Small", C.muted)
    subtitle:Dock(TOP) subtitle:SetTall(46) subtitle:SetWrap(true) subtitle:DockMargin(0, 0, 8, 8)
    local content = vgui.Create("DScrollPanel", body)
    content:Dock(FILL) SkinScroll(content)

    function frame:RefreshControls()
        for _, card in ipairs(self.controls) do if IsValid(card) then card:Sync() end end
        for _, button in ipairs(self.blacklistButtons or {}) do if IsValid(button) then SetEnabled(button, Editable()) end end
        for _, button in ipairs(self.presetButtons or {}) do if IsValid(button) then SetEnabled(button, Editable()) end end
    end
    function frame:BuildPage()
        content:Clear()
        content:GetVBar():SetScroll(0)
        self.controls, self.blacklistButtons, self.presetButtons = {}, {}, {}
        self.RefreshBlacklist = nil
        local canvas = content:GetCanvas()
        local query = SearchText(search:GetValue())
        local page
        for _, candidate in ipairs(config.pages) do if candidate.id == self.page then page = candidate break end end
        if query == "" and self.page == "gib_editor" then
            heading:SetText(page.title) subtitle:SetText(page.description)
            local help = Label(canvas, "Copy or create a list, edit its models, then Save and Use selected. Under Alternative Gibs, choose Gib Editor List in Gib Variation and/or Gap Variation to use the list's gibs or caps.", "LambdaGore.Text", C.muted)
            help:Dock(TOP) help:SetTall(80) help:SetWrap(true)
            local open = Button(canvas, "Open Gib Editor")
            open:Dock(TOP) open:SetTall(42)
            open.DoClick = function()
                if LambdaGoreLists and LambdaGoreLists.OpenMenu then LambdaGoreLists.OpenMenu() end
            end
        elseif query == "" and self.page == "blacklist" then
            heading:SetText("Blacklist") subtitle:SetText(page.description)
            BuildBlacklist(canvas, self)
        elseif query == "" and self.page == "presets" then
            heading:SetText("Configuration Presets") subtitle:SetText(page.description)
            BuildPresets(canvas, self)
        else
            heading:SetText(query ~= "" and "Search Results" or page.title)
            subtitle:SetText(query ~= "" and "Search matches setting titles, descriptions and ConVar names." or page.description)
            local count = 0
            for _, option in ipairs(config.options) do
                local match = query ~= "" and string.find(SearchText(option.title .. " " .. option.description .. " " .. option.name), query, 1, true)
                if match or (query == "" and option.page == self.page) then SettingCard(canvas, option, self) count = count + 1 end
            end
            if query == "" and self.page == "experimental" then BuildExperimentalChuds(canvas) end
            if count == 0 then
                local empty = Label(canvas, "No settings found. Try searching for blood, shadows, gibs or a ConVar name.", "LambdaGore.Text", C.muted)
                empty:Dock(TOP) empty:SetTall(90) empty:SetWrap(true) empty:DockMargin(0, 0, 16, 0)
            end
        end
        self:RefreshControls()
        content:InvalidateLayout(true)
    end
    search.OnValueChange = function()
        -- Evita recriar toda a página a cada tecla durante uma digitação rápida.
        frame.searchAt = CurTime() + 0.15
    end
    for _, page in ipairs(config.pages) do
        local button = Button(navigation, page.title)
        button:Dock(TOP) button:SetTall(42) button:DockMargin(10, 0, 8, 6)
        button:SetContentAlignment(4) button:SetTextInset(38, 0)
        local icon = vgui.Create("DImage", button)
        icon:SetImage(page.icon) icon:SetPos(12, 13) icon:SetSize(16, 16) icon:SetMouseInputEnabled(false)
        button.Paint = function(self, w, h)
            draw.RoundedBox(6, 0, 0, w, h, frame.page == page.id and C.soft or (self:IsHovered() and C.hover or C.sidebar))
            if frame.page == page.id then draw.RoundedBox(2, 0, 9, 3, h - 18, C.accent) end
        end
        button.DoClick = function()
            frame.page, lastPage = page.id, page.id
            search:SetText("") frame.searchAt = nil frame:BuildPage()
        end
    end
    local baseLayout = frame.PerformLayout
    frame.PerformLayout = function(self, w, h)
        if baseLayout then baseLayout(self, w, h) end
        close:SetPos(w - 48, 20) close:SetSize(30, 32)
        sync:SetPos(w - 154, 20) sync:SetSize(96, 32)
        side:SetWide(w < 800 and 180 or 208)
    end
    local baseThink = frame.Think
    frame.Think = function(self)
        -- DFrame.Think também cuida de arrastar e redimensionar a janela.
        if baseThink then baseThink(self) end
        if self.searchAt and CurTime() >= self.searchAt then self.searchAt = nil self:BuildPage() end
        if state.inFlight and CurTime() - state.inFlight > 8 then
            state.inFlight = nil state.message = "No response when applying. Refresh before trying again." self:RefreshControls()
        end
        if not state.inFlight and CurTime() >= (state.nextPoll or 0) then Send("request") state.nextPoll = CurTime() + 4 end
        local count = DirtyCount()
        apply:SetText(count > 0 and ("Apply (" .. count .. ")") or "Apply")
        apply:SetEnabled(Editable() and count > 0)
        discard:SetEnabled(not state.inFlight and count > 0)
        reset:SetEnabled(Editable()) sync:SetEnabled(not state.inFlight)
        local message = state.message or (state.inFlight and "Applying changes on the server...")
            or (not state.ready and "Waiting for the server to respond...")
            or (count > 0 and (count .. " pending change(s). Click Apply to save."))
            or "All settings saved and confirmed by the server."
        status:SetText(message)
        access:SetText(not state.ready and "Checking server permissions and settings..."
            or (state.canEdit and "SERVER • You can edit these settings. Changes affect all players."
            or "READ ONLY • An administrator must change these settings."))
        access:SetTextColor(state.canEdit and C.green or C.amber)
    end
    local baseClose = frame.Close
    frame.Close = function(self)
        if state.inFlight then Notify("Wait for the server response before closing.", true) return end
        if DirtyCount() > 0 then
            Derma_Query("You have changes that have not been applied.", "Close configuration",
                "Discard and close", function() state.draft = {} baseClose(self) end, "Keep editing")
        else baseClose(self) end
    end
    frame:BuildPage()
    Send("request")
end

concommand.Add("goremod_OpenConfirmMenu", GoremodOpenConfirmMenu)
concommand.Add("goremod_menu", GoremodOpenConfirmMenu)
concommand.Add("lambdagore_menu", GoremodOpenConfirmMenu)
concommand.Add("lambdagore", GoremodOpenConfirmMenu)

hook.Add("PopulateMenuBar", "LambdaGore_ConfigShortcuts", function(menuBar)
    local menu = menuBar:AddOrGetMenu("Lambda Gore")
    menu:AddOption("Configuration", function() GoremodOpenConfirmMenu() end):SetIcon("icon16/cog.png")
    menu:AddOption("Alternative Gibs", function() GoremodOpenConfirmMenu("alternative_gibs") end):SetIcon("icon16/package.png")
    menu:AddOption("Gib Editor", function()
        if LambdaGoreLists and LambdaGoreLists.OpenMenu then LambdaGoreLists.OpenMenu() end
    end):SetIcon("icon16/pencil.png")
end)
hook.Add("PopulateToolMenu", "Add_Goremod_Settings", function()
    spawnmenu.AddToolMenuOption("Options", "Gore", "Lambda Gore 2", "Lambda Gore", "", "", function(panel)
        panel:Clear()
        panel:Help("Configure Lambda Gore. In multiplayer, only administrators can apply server settings.")
        local button = Button(panel, "Open Lambda Gore Configuration", true)
        button:Dock(TOP) button:SetTall(38) button.DoClick = GoremodOpenConfirmMenu
    end)
end)
list.Set("DesktopWindows", "lambdagore_config", {
    title = "Lambda Gore", icon = "gui/effects/bloodimpact.png",
    init = function(_, window) if IsValid(window) then window:Remove() end GoremodOpenConfirmMenu() end
})
