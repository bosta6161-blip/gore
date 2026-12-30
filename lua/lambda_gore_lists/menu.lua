local L = LambdaGoreLists
local frame, state, draft, combo, status, nameEntry, sheets
local lists, editButtons = {}, {}
local dirty, busy, requestID = false, false, 0
local titles = {gib = "Gibs", gap = "Body gaps", limb = "Detached limb caps"}

local function Request(action, data)
    if busy then return end
    requestID = requestID + 1
    data = data or {}
    data.requestID = requestID
    data.revision = state and state.revision
    local packed = L.Pack(data)
    if not packed then notification.AddLegacy("List is too large.", NOTIFY_ERROR, 5) return end
    busy = true
    if IsValid(status) then status:SetText("Waiting for server...") end
    net.Start("LambdaGoreLists_Request") net.WriteUInt(action, 3) net.WriteUInt(#packed, 16) net.WriteData(packed, #packed) net.SendToServer()
    local pending = requestID
    timer.Simple(4, function()
        if busy and requestID == pending then
            busy = false
            if IsValid(status) then status:SetText("No response. Click Reload to retry.") end
        end
    end)
end

local function Editable() return state and state.canEdit and not state.readonly and not busy end
local function MarkDirty()
    dirty = true
    if IsValid(status) then status:SetText("Unsaved changes. Click Save, then Use selected to activate this list.") end
end
local function RefreshRows()
    for kind, view in pairs(lists) do
        view:Clear()
        for index, row in ipairs(draft and draft.rows or {}) do
            if row.kind == kind then
                local description = kind == "gib" and ((row.countMin or 1) .. "-" .. (row.countMax or 1) .. " / " .. (row.scaleMin or 1) .. "-" .. (row.scaleMax or 1))
                    or (row.bonemerge and "Bone merge" or (row.atCut and "At cut bone" or "At parent bone"))
                local line = view:AddLine(row.npc ~= "" and row.npc or "All NPC models", row.bone, row.model, description)
                line.RowIndex = index
            end
        end
    end
    for _, control in ipairs(editButtons) do control:SetEnabled(Editable()) end
end

local function PreviewDraft(rows, indices, selected)
    local editingDraft, editingID = draft, state and state.id
    L.OpenPreview(rows, selected, {
        canApply = function() return Editable() and draft == editingDraft and state.id == editingID end,
        onApply = function(row, previewIndex)
            if not Editable() or draft ~= editingDraft or state.id ~= editingID then
                return false, "Clone the preset first, or reopen the preview if the list changed."
            end
            local candidate = table.Copy(draft)
            candidate.rows[indices[previewIndex]] = table.Copy(row)
            local clean, reason = L.Validate(candidate)
            if not clean then return false, reason end
            draft, editingDraft = clean, clean
            MarkDirty() RefreshRows()
            return true
        end
    })
end

local function Text(parent, label, value)
    local caption = parent:Add("DLabel") caption:Dock(TOP) caption:SetTall(20) caption:SetText(label)
    local entry = parent:Add("DTextEntry") entry:Dock(TOP) entry:SetTall(25) entry:SetText(value or "")
    entry:DockMargin(0, 0, 0, 6)
    return entry
end
local function Numeric(parent, label, value, low, high, decimals)
    local slider = parent:Add("DNumSlider") slider:Dock(TOP) slider:SetTall(32)
    slider:SetText(label) slider:SetMinMax(low, high) slider:SetDecimals(decimals or 0) slider:SetValue(value)
    return slider
end
local function Check(parent, label, value)
    local check = parent:Add("DCheckBoxLabel") check:Dock(TOP) check:SetTall(25) check:SetText(label) check:SetValue(value and 1 or 0)
    return check
end
local function TripleEditor(parent, title, value, default, low, high)
    local controls = {}
    for i, axis in ipairs({"X / pitch", "Y / yaw", "Z / roll"}) do
        controls[i] = Numeric(parent, title .. " " .. axis, value and value[i] or default, low, high, 2)
    end
    return function() return {controls[1]:GetValue(), controls[2]:GetValue(), controls[3]:GetValue()} end, controls
end

local function EditRow(kind, index)
    if not Editable() then return end
    local editingID, editingDraft = state.id, draft
    local row = index and table.Copy(draft.rows[index]) or {kind = kind, npc = "", bone = L.Bones[1], model = ""}
    local dialog = vgui.Create("DFrame") dialog:SetSize(math.min(1120, ScrW() - 40), math.min(850, ScrH() - 40)) dialog:Center()
    dialog:SetTitle((index and "Edit " or "Add ") .. titles[kind]) dialog:MakePopup()
    local footer = dialog:Add("DPanel") footer:Dock(BOTTOM) footer:SetTall(34)
    local previewPane = dialog:Add("DPanel") previewPane:Dock(RIGHT) previewPane:SetWide(math.min(460, (ScrW() - 40) * 0.45))
    local bodyView = Check(previewPane, "Preview on NPC body (blank NPC = Breen)", kind ~= "gib")
    bodyView:SetEnabled(kind ~= "gib")
    local showCut = Check(previewPane, "Hide severed part (body gaps)", true) showCut:SetEnabled(kind == "gap")
    local previewYellow = Check(previewPane, "Preview yellow blood", false)
    local previewHelp = previewPane:Add("DLabel") previewHelp:Dock(TOP) previewHelp:SetTall(38) previewHelp:SetWrap(true)
    previewHelp:SetText("Drag to orbit; scroll to zoom. Placement updates live. Apply to draft, then Save the list.")
    local cameraBar = previewPane:Add("DPanel") cameraBar:Dock(BOTTOM) cameraBar:SetTall(30)
    local focus = cameraBar:Add("DButton") focus:Dock(LEFT) focus:SetWide(130) focus:SetText("Focus cut bone")
    local reset = cameraBar:Add("DButton") reset:Dock(RIGHT) reset:SetWide(130) reset:SetText("Reset camera")
    local preview = previewPane:Add("DModelPanel") preview:Dock(FILL) preview:SetFOV(45)
    preview.LayoutEntity = function() end
    local camera = L.ConfigureBodyPreviewCamera(preview)
    focus.DoClick = function() camera:Focus() end reset.DoClick = function() camera:Reset() end
    local oldRemove = dialog.OnRemove
    dialog.OnRemove = function(self)
        if IsValid(preview) then L.ClearBodyPreview(preview) end
        if oldRemove then oldRemove(self) end
    end
    local scroll = dialog:Add("DScrollPanel") scroll:Dock(FILL) scroll:DockMargin(6, 0, 10, 0)
    local model = Text(scroll, "Gib / cap model (models/...mdl)", row.model)
    local modelStatus = scroll:Add("DLabel") modelStatus:Dock(TOP) modelStatus:SetTall(44) modelStatus:SetWrap(true)
    local npc = Text(scroll, "NPC model override (blank = all models; use an exact .mdl path)", row.npc)
    local boneLabel = scroll:Add("DLabel") boneLabel:Dock(TOP) boneLabel:SetTall(22) boneLabel:SetText("Cut bone (editable; custom skeletons supported)")
    local bone = scroll:Add("DTextEntry") bone:Dock(TOP) bone:SetTall(26) bone:SetText(row.bone)
    local bonePresets = scroll:Add("DComboBox") bonePresets:Dock(TOP) bonePresets:SetTall(24) bonePresets:SetValue("Choose a standard bone...")
    for _, value in ipairs(L.Bones) do bonePresets:AddChoice(value) end
    bonePresets.OnSelect = function(_, _, value) bone:SetText(value) end
    local fields, transformControls = {}, {}
    fields.material = Text(scroll, "Material override (blank = model default / flesh setting)", row.material or "")
    local materialPicker = scroll:Add("DComboBox") materialPicker:Dock(TOP) materialPicker:SetTall(26) materialPicker:SetSortItems(false)
    fields.skin = Numeric(scroll, "Skin (0-based)", row.skin or 0, 0, 255)
    fields.yellowOverride = Check(scroll, "Use separate skin and material for yellow blood", row.yellowOverride)
    fields.yellowMaterial = Text(scroll, "Yellow-blood material (blank = model default)", row.yellowMaterial or row.material or "")
    local yellowPicker = scroll:Add("DComboBox") yellowPicker:Dock(TOP) yellowPicker:SetTall(26) yellowPicker:SetSortItems(false)
    fields.yellowSkin = Numeric(scroll, "Yellow-blood skin (0-based)", row.yellowSkin or row.skin or 0, 0, 255)
    local pickerModel
    local function FillMaterialPickers(entity, path)
        if pickerModel == path or not IsValid(entity) then return end
        pickerModel = path
        materialPicker:Clear() yellowPicker:Clear()
        materialPicker:AddChoice("Model default / flesh setting", "") yellowPicker:AddChoice("Model default", "")
        local seen = {}
        for _, material in ipairs({"models/flesh", unpack(entity:GetMaterials() or {})}) do
            if not seen[material] then
                materialPicker:AddChoice(material, material) yellowPicker:AddChoice(material, material) seen[material] = true
            end
        end
        materialPicker:SetValue("Select material...") yellowPicker:SetValue("Select yellow material...")
    end
    if kind == "gib" then
        fields.countMin = Numeric(scroll, "Minimum count", row.countMin or 1, 1, 8)
        fields.countMax = Numeric(scroll, "Maximum count", row.countMax or 1, 1, 8)
        fields.scaleMin = Numeric(scroll, "Minimum scale", row.scaleMin or 1, 0.1, 3, 2)
        fields.scaleMax = Numeric(scroll, "Maximum scale", row.scaleMax or 1, 0.1, 3, 2)
        fields.randomAngle = Check(scroll, "Random angle", row.randomAngle ~= false)
        fields.randomPos = Check(scroll, "Random position near bone", row.randomPos)
        fields.flesh = Check(scroll, "Use flesh material", row.flesh)
        fields.ragdoll = Check(scroll, "Ragdoll gib (requires a ragdoll physics model)", row.ragdoll)
    else
        local damageHelp = scroll:Add("DLabel") damageHelp:Dock(TOP) damageHelp:SetTall(42) damageHelp:SetWrap(true)
        damageHelp:SetText("Damage rules apply when Damage-Based Gap Variants is enabled in the main configuration menu. Matching specific rules override unrestricted rows.")
        fields.damageMin = Numeric(scroll, "Minimum hit damage", row.damageMin or 0, 0, 100000, 1)
        fields.damageMax = Numeric(scroll, "Maximum hit damage", row.damageMax or 100000, 0, 100000, 1)
        local damageKind = scroll:Add("DComboBox") damageKind:Dock(TOP) damageKind:SetTall(26)
        damageKind:SetValue("Damage type: " .. (row.damageKind or "any"))
        local selectedKind = row.damageKind or "any"
        for _, kind in ipairs(L.DamageKinds) do damageKind:AddChoice(kind, kind) end
        damageKind.OnSelect = function(_, _, _, kind) selectedKind = kind end
        fields.damageKind = function() return selectedKind end
        fields.bonemerge = Check(scroll, "Bone merge (model must share the NPC skeleton)", row.bonemerge)
        fields.atCut = Check(scroll, "Position relative to cut bone (body gaps only)", row.atCut)
        fields.offset, transformControls.offset = TripleEditor(scroll, "Offset", row.offset, 0, -100, 100)
        fields.angles, transformControls.angles = TripleEditor(scroll, "Angle", row.angles, 0, -360, 360)
        fields.size, transformControls.size = TripleEditor(scroll, "Scale", row.size, 1, 0.1, 5)
        fields.useFemale = Check(scroll, "Use a separate female-model offset", row.femaleOffset ~= nil)
        fields.femaleOffset, transformControls.femaleOffset = TripleEditor(scroll, "Female offset", row.femaleOffset or row.offset, 0, -100, 100)
    end
    local function ReadRow()
        local current = table.Copy(row)
        current.model, current.npc, current.bone = model:GetValue(), npc:GetValue(), bone:GetValue()
        for key, control in pairs(fields) do
            if isfunction(control) then current[key] = control()
            elseif key ~= "useFemale" then
                if control.GetChecked then current[key] = control:GetChecked() else current[key] = control:GetValue() end
            end
        end
        if kind ~= "gib" and not fields.useFemale:GetChecked() then current.femaleOffset = nil end
        return current
    end
    local previewKey
    local function ClearPreview()
        L.ClearBodyPreview(preview)
        if IsValid(preview.Entity) then preview.Entity:Remove() preview.Entity = nil end
        previewKey = nil
    end
    local function UpdatePreview()
        if not IsValid(dialog) or not IsValid(preview) then return end
        local current = ReadRow()
        fields.yellowSkin:SetEnabled(current.yellowOverride) fields.yellowMaterial:SetEnabled(current.yellowOverride)
        yellowPicker:SetEnabled(current.yellowOverride)
        local material, yellowMaterial = L.MaterialPath(current.material), L.MaterialPath(current.yellowMaterial)
        if not material or not yellowMaterial then modelStatus:SetText("Enter a material path, such as models/flesh, or leave it blank.") return end
        current.material, current.yellowMaterial = material, yellowMaterial
        local path = L.ModelPath(current.model)
        if not path or not file.Exists(path, "GAME") then
            ClearPreview() modelStatus:SetText("Model missing locally. Install its content to preview it.") return
        end
        current.model = path
        local attached = kind ~= "gib" and bodyView:GetChecked()
        focus:SetEnabled(attached)
        local npcPath = L.ModelPath(current.npc ~= "" and current.npc or "models/breen.mdl")
        if attached then
            if not npcPath or not file.Exists(npcPath, "GAME") then
                ClearPreview() modelStatus:SetText("NPC model missing locally. Blank NPC previews Breen.") return
            end
            local key = path .. "|" .. npcPath .. "|" .. current.bone .. "|" .. tostring(current.bonemerge) .. "|" .. tostring(showCut:GetChecked())
            if previewKey ~= key or not preview.LambdaGapScene then
                ClearPreview()
                local ok, reason = L.SetupBodyPreview(preview, current, npcPath, showCut:GetChecked(), previewYellow:GetChecked())
                if not ok then modelStatus:SetText(reason) camera:Reset() return end
                previewKey = key camera:Reset()
            else preview.LambdaGapScene:Update(current, previewYellow:GetChecked()) end
            FillMaterialPickers(preview.LambdaGapScene.cap, path)
            modelStatus:SetText("Attached to " .. string.GetFileFromFilename(npcPath) .. ". Skins: 0-" .. math.max(preview.LambdaGapScene.cap:SkinCount() - 1, 0)
                .. (current.bonemerge and ". Bone merge ignores manual placement." or ". Placement and appearance update live."))
        else
            local key = "isolated|" .. path
            local created = previewKey ~= key or not IsValid(preview.Entity)
            if created then ClearPreview() preview:SetModel(path) previewKey = key end
            if IsValid(preview.Entity) then
                preview.Entity:SetAngles(angle_zero)
                if kind == "gib" then
                    preview.Entity:SetModelScale(current.scaleMin, 0)
                    preview.Entity:SetMaterial(current.flesh and "models/flesh" or "")
                elseif not current.bonemerge then preview.Entity:ManipulateBoneScale(0, Vector(unpack(current.size))) end
                L.ApplyPreviewAppearance(preview.Entity, current, previewYellow:GetChecked())
                FillMaterialPickers(preview.Entity, path)
            end
            if created then camera:Reset() end
            modelStatus:SetText("Isolated model. Skins: 0-" .. (IsValid(preview.Entity) and math.max(preview.Entity:SkinCount() - 1, 0) or 0) .. ". Enable NPC body preview to inspect attachment placement.")
        end
    end
    -- Text changes are debounced; placement controls reuse the existing scene.
    local function SchedulePreview() dialog.previewAt = CurTime() + 0.15 end
    for _, entry in ipairs({model, npc, bone}) do entry.OnChange = SchedulePreview entry.OnEnter = UpdatePreview entry.OnLoseFocus = UpdatePreview end
    for _, entry in ipairs({fields.material, fields.yellowMaterial}) do entry.OnChange = SchedulePreview entry.OnEnter = UpdatePreview entry.OnLoseFocus = UpdatePreview end
    materialPicker.OnSelect = function(_, _, _, material) fields.material:SetText(material) UpdatePreview() end
    yellowPicker.OnSelect = function(_, _, _, material) fields.yellowMaterial:SetText(material) UpdatePreview() end
    fields.skin.OnValueChanged = UpdatePreview fields.yellowSkin.OnValueChanged = UpdatePreview fields.yellowOverride.OnChange = UpdatePreview
    bonePresets.OnSelect = function(_, _, value) bone:SetText(value) UpdatePreview() end
    for _, controls in pairs(transformControls) do for _, control in ipairs(controls) do control.OnValueChanged = UpdatePreview end end
    for _, key in ipairs({"bonemerge", "atCut", "useFemale", "flesh"}) do if fields[key] then fields[key].OnChange = UpdatePreview end end
    if fields.scaleMin then fields.scaleMin.OnValueChanged = UpdatePreview end
    bodyView.OnChange = UpdatePreview showCut.OnChange = UpdatePreview
    previewYellow.OnChange = UpdatePreview
    local oldThink = dialog.Think
    dialog.Think = function(self)
        if oldThink then oldThink(self) end
        if self.previewAt and CurTime() >= self.previewAt then self.previewAt = nil UpdatePreview() end
    end
    UpdatePreview()
    local apply = footer:Add("DButton") apply:Dock(RIGHT) apply:SetWide(140) apply:SetText("Apply to draft")
    apply.DoClick = function()
        if not Editable() or state.id ~= editingID or draft ~= editingDraft then
            Derma_Message("The list changed while this editor was open. Reopen the row editor.", "Reload row", "OK") return
        end
        local current = ReadRow()
        local candidate = table.Copy(draft)
        candidate.rows[index or (#candidate.rows + 1)] = current
        local clean, reason = L.Validate(candidate)
        if not clean then Derma_Message(reason, "Invalid row", "OK") return end
        draft = clean MarkDirty() RefreshRows() dialog:Close()
    end
end

function L.OpenMenu()
    if IsValid(frame) then frame:MakePopup() return end
    state, draft, lists, editButtons, dirty, busy = nil, nil, {}, {}, false, false
    frame = vgui.Create("DFrame") frame:SetSize(math.min(1180, ScrW() - 40), math.min(790, ScrH() - 40)) frame:Center()
    frame:SetTitle("Lambda Gore - Gib and gap lists") frame:MakePopup()
    local oldClose = frame.Close
    frame.Close = function(self)
        if dirty then Derma_Query("Discard unsaved list changes?", "Unsaved changes", "Discard", function() dirty = false oldClose(self) end, "Cancel")
        else oldClose(self) end
    end
    local top = frame:Add("DPanel") top:Dock(TOP) top:SetTall(102)
    local label = top:Add("DLabel") label:SetPos(10, 5) label:SetSize(1000, 20)
    label:SetText("Select a preset, or use Copy list to edit a duplicate. List selection is server-wide. Changes affect future dismemberments.")
    combo = top:Add("DComboBox") combo:SetPos(10, 28) combo:SetSize(350, 28)
    combo.OnSelect = function(_, _, _, id)
        if not state or id == state.id or busy then return end
        local load = function() dirty = false Request(0, {id = id}) end
        if dirty then Derma_Query("Discard unsaved changes and load this list?", "Switch list", "Discard", load, "Cancel", function()
            combo:SetValue(draft.name)
        end) else load() end
    end
    local function Button(text, x, width, callback)
        local button = top:Add("DButton") button:SetPos(x, 28) button:SetSize(width, 28) button:SetText(text) button.DoClick = callback
        return button
    end
    local use = Button("Use selected", 370, 110, function()
        if not state or not state.canEdit then return end
        if dirty then Derma_Message("Save your changes before selecting this list.", "Unsaved changes", "OK") return end
        Request(1, {id = state.id})
    end)
    local function CreateList(copyCurrent)
        if not state or not state.ready or not state.canEdit or busy or not draft then return end
        local definition = copyCurrent and table.Copy(draft) or {rows = {}}
        Derma_StringRequest(copyCurrent and "Copy gib list" or "New gib list",
            copyCurrent and "Name for the copy. All displayed gibs, gaps, damage rules and NPC overrides are included." or "Name for the new empty list.",
            copyCurrent and (draft.name .. " copy") or "New list", function(name)
            definition.name = name
            Request(3, {definition = definition})
        end)
    end
    local clone = Button("Copy list", 486, 110, function() CreateList(true) end)
    clone:SetTooltip("Duplicate the displayed list, including unsaved changes, into a new editable list")
    local newList = Button("New list", 370, 110, function() CreateList(false) end)
    newList:SetPos(370, 65)
    local copyJSON = Button("Copy list JSON", 486, 110, function()
        if not draft or not state or not state.ready then return end
        local json = util.TableToJSON(draft, true)
        if not json then return end
        SetClipboardText(json)
        notification.AddLegacy("Gib list JSON copied to clipboard.", NOTIFY_GENERIC, 4)
    end)
    copyJSON:SetPos(486, 65)
    copyJSON:SetTooltip("Copy the displayed list as JSON to paste into a file or share")
    local generate = Button("Copy Lua script", 602, 154, function()
        if draft and state and state.ready then L.CopyLua(table.Copy(draft)) end
    end)
    generate:SetPos(602, 65)
    generate:SetTooltip("Copy the displayed list as a standalone Lua script to the clipboard")
    local save = Button("Save", 602, 74, function()
        if not Editable() then return end
        local clean, reason = L.Validate(draft)
        if not clean then Derma_Message(reason, "Invalid list", "OK") return end
        Request(2, {id = state.id, definition = clean})
    end)
    local delete = Button("Delete", 682, 74, function()
        if not Editable() then return end
        Derma_Query("Delete this saved list from the server?", "Delete list", "Delete", function() Request(4, {id = state.id}) end, "Cancel")
    end)
    Button("Reload", 762, 74, function()
        local reload = function() dirty = false Request(0, {id = state and state.id}) end
        if dirty then Derma_Query("Discard unsaved changes?", "Reload", "Discard", reload, "Cancel") else reload() end
    end)
    Button("Preview list", 842, 110, function()
        if draft then
            local indices = {} for index in ipairs(draft.rows) do indices[index] = index end
            PreviewDraft(draft.rows, indices, 1)
        end
    end)
    nameEntry = Text(top, "", "") nameEntry:Dock(NODOCK) nameEntry:SetPos(10, 65) nameEntry:SetSize(350, 25)
    nameEntry.OnChange = function(self) if draft and Editable() and self:GetValue() ~= draft.name then draft.name = self:GetValue() MarkDirty() end end
    status = frame:Add("DLabel") status:Dock(BOTTOM) status:SetTall(44) status:SetWrap(true) status:SetText("Loading lists...")
    local help = frame:Add("DLabel") help:Dock(BOTTOM) help:SetTall(34) help:SetWrap(true)
    help:SetText("Exact NPC model rows override general rows for the same bone. Multiple gibs all spawn; multiple caps are random variants. Missing models fall back to the core. Caps require Ragdoll gap models enabled.")
    sheets = frame:Add("DPropertySheet") sheets:Dock(FILL)
    for _, kind in ipairs({"gib", "gap", "limb"}) do
        local panel = vgui.Create("DPanel", sheets)
        local toolbar = panel:Add("DPanel") toolbar:Dock(BOTTOM) toolbar:SetTall(32)
        local view = panel:Add("DListView") view:Dock(FILL) view:SetMultiSelect(false)
        view:AddColumn("NPC model"):SetWidth(245) view:AddColumn("Bone"):SetWidth(230)
        view:AddColumn("Model"):SetWidth(350) view:AddColumn(kind == "gib" and "Count / scale" or "Attachment"):SetWidth(125)
        lists[kind] = view
        local function Selected() local line = view:GetSelectedLine() return line and view:GetLine(line).RowIndex end
        local function PreviewSelected()
            local rows, indices, selected = {}, {}, 1
            for index, row in ipairs(draft and draft.rows or {}) do
                if row.kind == kind then
                    rows[#rows + 1] = row
                    indices[#rows] = index
                    if index == Selected() then selected = #rows end
                end
            end
            PreviewDraft(rows, indices, selected)
        end
        local preview = toolbar:Add("DButton") preview:Dock(RIGHT) preview:SetWide(110) preview:SetText("Preview")
        preview.DoClick = PreviewSelected
        for _, specification in ipairs({
            {"Add", function() EditRow(kind) end},
            {"Edit", function() local index = Selected() if index then EditRow(kind, index) end end},
            {"Remove", function() local index = Selected() if index and Editable() then table.remove(draft.rows, index) MarkDirty() RefreshRows() end end}
        }) do
            local button = toolbar:Add("DButton") button:Dock(LEFT) button:SetWide(100) button:SetText(specification[1]) button.DoClick = specification[2]
            editButtons[#editButtons + 1] = button
        end
        view.DoDoubleClick = PreviewSelected
        sheets:AddSheet(titles[kind], panel)
    end
    frame.Think = function()
        local available = state and state.ready and state.canEdit and not busy
        use:SetEnabled(available == true) clone:SetEnabled(available == true)
        newList:SetEnabled(available == true) copyJSON:SetEnabled(state ~= nil and state.ready == true and draft ~= nil)
        generate:SetEnabled(state ~= nil and state.ready == true and draft ~= nil)
        save:SetEnabled(Editable() == true) delete:SetEnabled(Editable() == true) nameEntry:SetEnabled(Editable() == true)
    end
    RefreshRows() Request(0)
end

net.Receive("LambdaGoreLists_Response", function()
    local data = L.ReadPacket()
    if not data or data.requestID ~= requestID then return end
    busy = false
    if not IsValid(frame) then return end
    if data.success == false and dirty and state then
        data.id, data.readonly = state.id, state.readonly
        state = data -- Keep the local draft when validation or saving fails.
    else
        state, draft, dirty = data, table.Copy(data.definition or {name = "", rows = {}}), false
    end
    combo:Clear()
    for _, list in ipairs(data.catalog or {}) do
        combo:AddChoice(list.name .. (list.id == data.active and " [ACTIVE]" or ""), list.id)
    end
    combo:SetValue(draft.name or "No lists") nameEntry:SetText(draft.name or "")
    local missing = 0
    for _, row in ipairs(draft.rows) do if not file.Exists(row.model, "GAME") then missing = missing + 1 end end
    local permission = data.canEdit and (data.readonly and " Read-only preset; use Copy list to edit." or " Custom list; edit and save.") or " Only admins can modify or select lists."
    status:SetText((data.message or ("Active: " .. (data.active or "default") .. ".")) .. permission .. (missing > 0 and (" Missing model rows locally: " .. missing .. ".") or ""))
    RefreshRows()
end)
concommand.Add("lambdagore_lists", L.OpenMenu)
hook.Add("PopulateToolMenu", "LambdaGoreLists_Menu", function()
    spawnmenu.AddToolMenuOption("Options", "Gore", "LambdaGoreLists", "Gib and gap lists", "", "", function(panel)
        panel:ClearControls()
        panel:Help("Choose gib sets and body/limb caps, including overrides for specific NPC models.")
        local button = panel:Button("Open gib and gap list editor") button.DoClick = L.OpenMenu
    end)
end)
