local L = LambdaGoreLists
local titles = {gib = "Gib", gap = "Body gap", limb = "Detached limb cap"}

-- Preview entities belong to DModelPanel and are removed with the panel.
-- Only Apply to draft writes back through the menu's validated callback.
function L.OpenPreview(sourceRows, selected, options)
    options = options or {}
    if not istable(sourceRows) or #sourceRows == 0 then
        notification.AddLegacy("This list has no models to preview.", NOTIFY_GENERIC, 4)
        return
    end
    if IsValid(L.PreviewWindow) then L.PreviewWindow:Remove() end
    local rows = table.Copy(sourceRows)
    local index = math.Clamp(selected or 1, 1, #rows)
    local window = vgui.Create("DFrame")
    L.PreviewWindow = window
    window:SetSize(math.min(1180, ScrW() - 32), math.min(820, ScrH() - 32))
    window:SetTitle("Lambda Gore - Model preview") window:Center() window:MakePopup()
    window:SetSizable(true) window:SetMinWidth(math.min(620, ScrW() - 32))
    window:SetMinHeight(math.min(460, ScrH() - 32)) window:SetScreenLock(true)

    local toolbar = window:Add("DPanel") toolbar:Dock(TOP) toolbar:SetTall(34)
    toolbar:DockMargin(4, 0, 4, 6)
    local previous = toolbar:Add("DButton") previous:Dock(LEFT) previous:SetWide(76) previous:SetText("Previous")
    local nextModel = toolbar:Add("DButton") nextModel:Dock(RIGHT) nextModel:SetWide(76) nextModel:SetText("Next")
    local chooser = toolbar:Add("DComboBox") chooser:Dock(FILL) chooser:DockMargin(6, 0, 6, 0) chooser:SetSortItems(false)
    for i, row in ipairs(rows) do
        chooser:AddChoice(i .. ". " .. (titles[row.kind] or "Model") .. " | " .. row.bone .. " | " .. string.GetFileFromFilename(row.model), i)
    end

    local hint = window:Add("DLabel") hint:Dock(BOTTOM) hint:SetTall(38) hint:SetWrap(true)
    hint:DockMargin(8, 4, 8, 4)
    hint:SetText("Drag to orbit; scroll to zoom. Preview on Breen or another NPC. Apply placement to your draft, then Save in the list menu. Detached caps use a full NPC for context.")
    local sidebar = window:Add("DScrollPanel") sidebar:Dock(RIGHT) sidebar:SetWide(340) sidebar:DockMargin(8, 0, 4, 0)
    local function Label(height)
        local label = sidebar:Add("DLabel") label:Dock(TOP) label:SetTall(height) label:SetWrap(true)
        label:DockMargin(4, 0, 6, 8)
        return label
    end
    local heading, pathLabel = Label(32), Label(70)
    local bodyView = sidebar:Add("DCheckBoxLabel") bodyView:Dock(TOP) bodyView:SetTall(26)
    bodyView:SetText("Preview on NPC body") bodyView:SetValue(1)
    Label(20):SetText("NPC model (Breen by default)")
    local npcModel = sidebar:Add("DTextEntry") npcModel:Dock(TOP) npcModel:SetTall(26)
    npcModel:SetText(rows[index].npc ~= "" and rows[index].npc or "models/breen.mdl")
    local npcPresets = sidebar:Add("DComboBox") npcPresets:Dock(TOP) npcPresets:SetTall(26) npcPresets:SetValue("Choose NPC...")
    npcPresets:AddChoice("Breen", "models/breen.mdl")
    npcPresets:AddChoice("Male Citizen", "models/humans/group01/male_07.mdl")
    npcPresets:AddChoice("Female Citizen", "models/humans/group01/female_01.mdl")
    local loadNPC = sidebar:Add("DButton") loadNPC:Dock(TOP) loadNPC:SetTall(26) loadNPC:SetText("Load NPC model")
    local showCut = sidebar:Add("DCheckBoxLabel") showCut:Dock(TOP) showCut:SetTall(26)
    showCut:SetText("Hide severed part (body gaps)") showCut:SetValue(1)
    local previewYellow = sidebar:Add("DCheckBoxLabel") previewYellow:Dock(TOP) previewYellow:SetTall(26)
    previewYellow:SetText("Preview yellow blood") previewYellow:SetValue(0)
    local availability = Label(48)
    local offsetInfo = Label(34)
    local transformControls = {}
    for _, group in ipairs({{"offset", "Offset", -100, 100, 0}, {"angles", "Angle", -360, 360, 0}, {"size", "Size", 0.1, 5, 1}}) do
        transformControls[group[1]] = {}
        for axis, label in ipairs({"X", "Y", "Z"}) do
            local slider = sidebar:Add("DNumSlider") slider:Dock(TOP) slider:SetTall(32)
            slider:SetText(group[2] .. " " .. label) slider:SetMinMax(group[3], group[4]) slider:SetDecimals(2)
            slider:SetValue(group[5]) transformControls[group[1]][axis] = slider
        end
    end
    local atCut = sidebar:Add("DCheckBoxLabel") atCut:Dock(TOP) atCut:SetTall(26) atCut:SetText("Offset relative to cut bone")
    local merge = sidebar:Add("DCheckBoxLabel") merge:Dock(TOP) merge:SetTall(26) merge:SetText("Bone merge (ignores manual placement)")
    local apply = sidebar:Add("DButton") apply:Dock(TOP) apply:SetTall(32) apply:SetText("Apply placement to draft")
    apply:SetTooltip("Clone a preset to edit it. Save the main list after applying placement.")
    local details = Label(210)
    local scale = sidebar:Add("DNumSlider") scale:Dock(TOP) scale:SetTall(48)
    scale:SetText("Preview scale") scale:SetMinMax(0.1, 3) scale:SetDecimals(2)
    local autoRotate = sidebar:Add("DCheckBoxLabel") autoRotate:Dock(TOP) autoRotate:SetTall(30)
    autoRotate:SetText("Auto rotate") autoRotate:SetValue(0)
    local reset = sidebar:Add("DButton") reset:Dock(TOP) reset:SetTall(30) reset:SetText("Reset camera") reset:DockMargin(4, 4, 6, 8)
    local focus = sidebar:Add("DButton") focus:Dock(TOP) focus:SetTall(30) focus:SetText("Focus cut bone") focus:DockMargin(4, 0, 6, 8)
    local copy = sidebar:Add("DButton") copy:Dock(TOP) copy:SetTall(30) copy:SetText("Copy model path") copy:DockMargin(4, 0, 6, 8)

    local model = window:Add("DModelPanel") model:Dock(FILL) model:SetFOV(45)
    model:SetAmbientLight(Color(135, 135, 135))
    model.LayoutEntity = function() end
    local oldRemove = window.OnRemove
    window.OnRemove = function(self)
        if IsValid(model) then L.ClearBodyPreview(model) end
        if oldRemove then oldRemove(self) end
    end
    local isBodyView, femaleOffset = false, false
    local center, distance, baseDistance = Vector(), 50, 50
    local yaw, pitch, loading = 35, 15, false
    local lastX, lastY
    local function Camera()
        local direction = Angle(pitch, yaw, 0):Forward()
        model:SetLookAt(center) model:SetCamPos(center + direction * distance)
    end
    local function Fit(resetView)
        if not IsValid(model.Entity) then return end
        local low, high = model.Entity:GetModelBounds()
        if rows[index].kind == "gib" and not isBodyView then
            local uniformScale = model.Entity:GetModelScale()
            low, high = low * uniformScale, high * uniformScale
        end
        center = (low + high) * 0.5
        local capSize = not isBodyView and rows[index].kind ~= "gib" and rows[index].size or {1, 1, 1}
        local largest = math.max(capSize[1], capSize[2], capSize[3], 1)
        -- A bounding sphere also fits narrow panels and long, thin gib models.
        local radius = math.max((high - low):Length() * 0.5 * largest, 2)
        local aspect = math.max(model:GetWide(), 1) / math.max(model:GetTall(), 1)
        local halfFOV = math.atan(math.tan(math.rad(45 / 2)) * math.min(aspect, 1))
        baseDistance = radius / math.sin(halfFOV) * 1.15
        model.FarZ = math.max(4096, baseDistance * 8)
        if resetView then yaw, pitch, distance = 35, 15, baseDistance end
        Camera()
    end
    model.OnMousePressed = function(self, key)
        if key ~= MOUSE_LEFT then return end
        lastX, lastY = self:CursorPos()
        autoRotate:SetValue(0) self:MouseCapture(true)
    end
    model.OnCursorMoved = function(self, x, y)
        if not lastX then return end
        yaw = yaw - (x - lastX) * 0.5
        pitch = math.Clamp(pitch + (y - lastY) * 0.5, -85, 85)
        lastX, lastY = x, y Camera()
    end
    model.OnMouseReleased = function(self, key)
        if key == MOUSE_LEFT then lastX, lastY = nil, nil self:MouseCapture(false) end
    end
    model.OnMouseWheeled = function(_, delta)
        distance = math.Clamp(distance * 0.85 ^ delta, math.max(6, baseDistance * 0.15), baseDistance * 6)
        Camera() return true
    end
    local baseLayout = model.PerformLayout
    model.PerformLayout = function(self, w, h)
        if baseLayout then baseLayout(self, w, h) end
        if IsValid(self.Entity) then Fit(true) end
    end
    model.Think = function()
        if autoRotate:GetChecked() and IsValid(model.Entity) and not lastX then
            yaw = (yaw + RealFrameTime() * 25) % 360 Camera()
        end
    end
    reset.DoClick = function() Fit(true) end
    focus.DoClick = function()
        local scene = model.LambdaGapScene
        if not scene or not IsValid(scene.body) then return end
        scene.body:SetupBones()
        local matrix = scene.body:GetBoneMatrix(scene.bone)
        if not matrix then return end
        center, distance, baseDistance = matrix:GetTranslation(), 40, 40
        Camera()
    end
    copy.DoClick = function() SetClipboardText(rows[index].model) end
    scale.OnValueChanged = function(_, value)
        if loading or not IsValid(model.Entity) or rows[index].kind ~= "gib" then return end
        model.Entity:SetModelScale(value, 0) Fit(false)
    end

    local function Triple(value, default)
        value = value or {default, default, default}
        return string.format("%.2f, %.2f, %.2f", value[1], value[2], value[3])
    end
    local Show
    local function PlacementChanged()
        if loading or rows[index].kind == "gib" then return end
        local row = rows[index]
        for key, controls in pairs(transformControls) do
            local values = {controls[1]:GetValue(), controls[2]:GetValue(), controls[3]:GetValue()}
            row[key == "offset" and femaleOffset and "femaleOffset" or key] = values
        end
        row.atCut = atCut:GetChecked()
        row.bonemerge = merge:GetChecked()
        if model.LambdaGapScene then model.LambdaGapScene:Update(row)
        elseif IsValid(model.Entity) and not row.bonemerge then model.Entity:ManipulateBoneScale(0, Vector(unpack(row.size))) end
        offsetInfo:SetText((femaleOffset and "Editing female offset. " or "Editing base offset. ") .. "Changes are temporary until applied to the draft.")
    end
    for _, controls in pairs(transformControls) do
        for _, control in ipairs(controls) do control.OnValueChanged = PlacementChanged end
    end
    atCut.OnChange = PlacementChanged
    merge.OnChange = function()
        if loading then return end
        PlacementChanged() Show(index)
    end
    apply.DoClick = function()
        if not options.onApply or not options.canApply or not options.canApply() or rows[index].kind == "gib" then return end
        local ok, reason = options.onApply(table.Copy(rows[index]), index)
        availability:SetText(ok and "Placement applied to draft. Save the list to persist it." or (reason or "Could not apply placement."))
    end
    local oldThink = window.Think
    window.Think = function(self)
        if oldThink then oldThink(self) end
        apply:SetEnabled(rows[index].kind ~= "gib" and options.canApply ~= nil and options.canApply() == true)
    end
    Show = function(newIndex)
        index = (newIndex - 1) % #rows + 1
        lastX, lastY = nil, nil model:MouseCapture(false)
        local row = rows[index]
        isBodyView = row.kind ~= "gib" and bodyView:GetChecked()
        focus:SetEnabled(isBodyView)
        local npcPath = L.ModelPath(npcModel:GetValue() or "")
        femaleOffset = isBodyView and npcPath and string.find(npcPath, "female", 1, true) ~= nil and row.femaleOffset ~= nil
        bodyView:SetEnabled(row.kind ~= "gib") showCut:SetEnabled(isBodyView and row.kind == "gap")
        chooser:SetValue(index .. " / " .. #rows .. " | " .. string.GetFileFromFilename(row.model))
        heading:SetText((titles[row.kind] or "Model") .. " - " .. index .. " / " .. #rows)
        pathLabel:SetText(row.model)
        local info = "NPC: " .. ((row.npc and row.npc ~= "") and row.npc or "All NPC models") .. "\nBone: " .. row.bone
        if row.kind == "gib" then
            info = info .. "\nCount: " .. (row.countMin or 1) .. " - " .. (row.countMax or 1)
                .. "\nScale: " .. (row.scaleMin or 1) .. " - " .. (row.scaleMax or 1)
                .. "\nPhysics: " .. (row.ragdoll and "Ragdoll" or "Chunk")
                .. "\nMaterial: " .. (row.flesh and "Flesh" or "Model default")
        else
            info = info .. "\nAttachment: " .. (row.bonemerge and "Bone merge" or (row.kind == "limb" and "Severed bone" or (row.atCut and "Cut bone in parent frame" or "Parent bone")))
                .. "\nOffset: " .. Triple(row.offset, 0) .. "\nAngles: " .. Triple(row.angles, 0) .. "\nSize: " .. Triple(row.size, 1)
                .. "\nHit damage: " .. (row.damageMin or 0) .. " - " .. (row.damageMax or 100000) .. " (" .. (row.damageKind or "any") .. ")"
        end
        details:SetText(info)
        loading = true
        merge:SetValue(row.bonemerge and 1 or 0) merge:SetEnabled(row.kind ~= "gib")
        atCut:SetValue(row.atCut and 1 or 0) atCut:SetEnabled(row.kind == "gap" and not row.bonemerge)
        for key, controls in pairs(transformControls) do
            local values = row[key == "offset" and femaleOffset and "femaleOffset" or key]
            for axis, control in ipairs(controls) do
                control:SetValue(values and values[axis] or (key == "size" and 1 or 0))
                control:SetEnabled(row.kind ~= "gib" and not row.bonemerge)
            end
        end
        offsetInfo:SetText(row.bonemerge and "Bone merge follows the shared skeleton. Disable it to adjust placement."
            or (femaleOffset and "Editing the female-specific offset." or "Offsets use the parent/cut bone frame."))
        local minimum, maximum = row.scaleMin or 1, row.scaleMax or row.scaleMin or 1
        scale:SetEnabled(row.kind == "gib" and maximum > minimum)
        scale:SetMinMax(minimum, math.max(maximum, minimum + 0.01))
        scale:SetValue(minimum)
        loading = false
        L.ClearBodyPreview(model)
        if IsValid(model.Entity) then model.Entity:Remove() model.Entity = nil end
        if not L.ModelPath(row.model) or not file.Exists(row.model, "GAME") then
            availability:SetText("Model missing locally. Install its content to preview it.") return
        end
        if isBodyView then
            if not npcPath or not file.Exists(npcPath, "GAME") then availability:SetText("NPC model missing locally. Enter a valid models/...mdl path.") return end
            local ok, reason = L.SetupBodyPreview(model, row, npcPath, showCut:GetChecked(), previewYellow:GetChecked())
            if not ok then availability:SetText(reason) Fit(true) return end
            availability:SetText("Attached to " .. string.GetFileFromFilename(npcPath) .. ". Adjust offset, angle and size below.")
            Fit(true) return
        end
        model:SetModel(row.model)
        if not IsValid(model.Entity) then availability:SetText("The model could not be loaded.") return end
        model.Entity:SetAngles(angle_zero)
        if row.kind == "gib" then
            model.Entity:SetModelScale(row.scaleMin or 1, 0)
            if row.flesh then model.Entity:SetMaterial("models/flesh") end
        elseif not row.bonemerge then
            model.Entity:ManipulateBoneScale(0, Vector(unpack(row.size or {1, 1, 1})))
        end
        L.ApplyPreviewAppearance(model.Entity, row, previewYellow:GetChecked())
        availability:SetText("Model available. Showing one model without physics.")
        Fit(true)
    end
    bodyView.OnChange = function() if not loading then Show(index) end end
    showCut.OnChange = function() if not loading then Show(index) end end
    previewYellow.OnChange = function() if not loading then Show(index) end end
    loadNPC.DoClick = function() Show(index) end
    npcModel.OnEnter = loadNPC.DoClick
    npcPresets.OnSelect = function(_, _, _, path) npcModel:SetText(path) Show(index) end
    chooser.OnSelect = function(_, _, _, newIndex) Show(newIndex) end
    previous.DoClick = function() Show(index - 1) end
    nextModel.DoClick = function() Show(index + 1) end
    previous:SetEnabled(#rows > 1) nextModel:SetEnabled(#rows > 1)
    Show(index)
end
