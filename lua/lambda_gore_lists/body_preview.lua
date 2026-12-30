local L = LambdaGoreLists
local function EmptyPostDrawModel() end

function L.ApplyPreviewAppearance(entity, row, yellow)
    if not IsValid(entity) then return end
    local material, skin, noYellowTint = L.ResolveAppearance(row, yellow)
    entity:SetMaterial(material)
    entity:SetSkin(math.Clamp(skin, 0, math.max(entity:SkinCount() - 1, 0)))
    entity:SetColor(yellow and row.kind ~= "gib" and not noYellowTint and Color(255, 255, 0) or Color(255, 255, 255))
end

function L.ConfigureBodyPreviewCamera(panel)
    local camera = {center = Vector(), distance = 150, baseDistance = 150, pitch = 15, yaw = 35}
    function camera:Refresh()
        panel:SetLookAt(self.center)
        panel:SetCamPos(self.center + Angle(self.pitch, self.yaw, 0):Forward() * self.distance)
    end
    function camera:Reset()
        if not IsValid(panel.Entity) then return end
        local low, high = panel.Entity:GetModelBounds()
        local scale = panel.Entity:GetModelScale()
        self.center = (low + high) * (0.5 * scale)
        local aspect = math.max(panel:GetWide(), 1) / math.max(panel:GetTall(), 1)
        local halfFOV = math.atan(math.tan(math.rad(22.5)) * math.min(aspect, 1))
        self.baseDistance = math.max((high - low):Length() * scale * 0.5, 2) / math.sin(halfFOV) * 1.15
        self.distance, self.pitch, self.yaw = self.baseDistance, 15, 35
        panel.FarZ = math.max(4096, self.baseDistance * 8)
        self:Refresh()
    end
    function camera:Focus()
        local scene = panel.LambdaGapScene
        if not scene or not IsValid(scene.body) then return end
        scene.body:SetupBones()
        local matrix = scene.body:GetBoneMatrix(scene.bone)
        if not matrix then return end
        self.center, self.distance, self.baseDistance = matrix:GetTranslation(), 40, 40
        self:Refresh()
    end
    panel.OnMousePressed = function(self, key)
        if key ~= MOUSE_LEFT then return end
        camera.x, camera.y = self:CursorPos() self:MouseCapture(true)
    end
    panel.OnCursorMoved = function(_, x, y)
        if not camera.x then return end
        camera.yaw = camera.yaw - (x - camera.x) * 0.5
        camera.pitch = math.Clamp(camera.pitch + (y - camera.y) * 0.5, -85, 85)
        camera.x, camera.y = x, y camera:Refresh()
    end
    panel.OnMouseReleased = function(self, key)
        if key == MOUSE_LEFT then camera.x, camera.y = nil, nil self:MouseCapture(false) end
    end
    panel.OnMouseWheeled = function(_, delta)
        camera.distance = math.Clamp(camera.distance * 0.85 ^ delta, math.max(6, camera.baseDistance * 0.15), camera.baseDistance * 6)
        camera:Refresh() return true
    end
    local baseLayout = panel.PerformLayout
    panel.PerformLayout = function(self, w, h)
        if baseLayout then baseLayout(self, w, h) end
        camera:Reset()
    end
    return camera
end

function L.ClearBodyPreview(panel)
    local scene = panel.LambdaGapScene
    if scene and scene.hideCallback ~= nil and IsValid(scene.body) then
        scene.body:RemoveCallback("BuildBonePositions", scene.hideCallback)
        scene.body:InvalidateBoneCache()
    end
    if scene and IsValid(scene.cap) then scene.cap:Remove() end
    panel.LambdaGapScene = nil
    -- DModelPanel calls this unconditionally inside cam.Start3D/End3D.
    panel.PostDrawModel = EmptyPostDrawModel
end

-- Uses the same bone frames and offsets as the runtime client gap renderer.
function L.SetupBodyPreview(panel, row, npcModel, showCut, yellow)
    L.ClearBodyPreview(panel)
    panel:SetModel(npcModel)
    local body = panel.Entity
    if not IsValid(body) then return false, "NPC model could not be loaded." end
    body:SetAngles(angle_zero)
    for _, name in ipairs({"idle_subtle", "idle_all_01", "idle"}) do
        local sequence = body:LookupSequence(name)
        if sequence >= 0 then body:ResetSequence(sequence) break end
    end
    body:SetCycle(0) body:SetPlaybackRate(0)
    body:SetupBones()
    local bone = body:LookupBone(row.bone)
    if not bone then return false, "The NPC model does not contain this cut bone." end
    local anchor = row.kind == "limb" and bone or body:GetBoneParent(bone)
    if not anchor or anchor < 0 then return false, "The cut bone has no usable parent." end
    local cap = ClientsideModel(row.model, RENDERGROUP_OTHER)
    if not IsValid(cap) then return false, "Gap model could not be loaded." end
    cap:SetNoDraw(true) cap:DrawShadow(false)
    if row.bonemerge then
        cap:SetParent(body) cap:SetLocalPos(vector_origin) cap:SetLocalAngles(angle_zero)
        cap:AddEffects(EF_BONEMERGE)
    end
    local scene = {body = body, cap = cap, row = row, bone = bone, anchor = anchor, yellow = yellow == true}
    panel.LambdaGapScene = scene
    function scene:Update(newRow, yellowBlood)
        self.row = newRow or self.row
        if yellowBlood ~= nil then self.yellow = yellowBlood end
        L.ApplyPreviewAppearance(self.cap, self.row, self.yellow)
        if not self.row.bonemerge then
            self.cap:ManipulateBoneScale(0, Vector(unpack(self.row.size or {1, 1, 1})))
        end
    end
    scene:Update()
    if showCut and row.kind == "gap" then
        local hidden, queue = {[bone] = true}, {bone}
        for index = 1, body:GetBoneCount() do
            local parent = queue[index]
            if parent == nil then break end
            for _, child in ipairs(body:GetChildBones(parent)) do
                if not hidden[child] then
                    hidden[child] = true
                    queue[#queue + 1] = child
                end
            end
        end
        scene.hideCallback = body:AddCallback("BuildBonePositions", function(entity)
            local parentMatrix = entity:GetBoneMatrix(anchor)
            if not parentMatrix then return end
            local origin = parentMatrix:GetTranslation()
            local cut = entity:GetBoneMatrix(bone)
            if cut then
                -- Capture placement before collapsing the cut bone. Otherwise
                -- "at cut" offsets would move back to the parent with it.
                scene.cutLocalOffset = WorldToLocal(cut:GetTranslation(), angle_zero, origin, parentMatrix:GetAngles())
            end
            for _, child in ipairs(queue) do
                local matrix = entity:GetBoneMatrix(child)
                if matrix then
                    matrix:Scale(vector_origin)
                    matrix:SetTranslation(origin)
                    entity:SetBoneMatrix(child, matrix)
                end
            end
        end)
        body:InvalidateBoneCache()
        body:SetupBones()
    end
    panel.PostDrawModel = function(_, entity)
        if not IsValid(cap) or not IsValid(entity) then return end
        entity:SetupBones()
        local current = scene.row
        if not current.bonemerge then
            local matrix = entity:GetBoneMatrix(anchor)
            if not matrix then return end
            local origin, rotation = matrix:GetTranslation(), matrix:GetAngles()
            local offset = current.offset or {0, 0, 0}
            if current.femaleOffset and string.find(string.lower(npcModel), "female", 1, true) then offset = current.femaleOffset end
            offset = Vector(unpack(offset))
            if current.atCut and current.kind == "gap" then
                if scene.cutLocalOffset then
                    offset = scene.cutLocalOffset + offset
                else
                    local cut = entity:GetBoneMatrix(bone)
                    if not cut then return end
                    offset = WorldToLocal(cut:GetTranslation(), angle_zero, origin, rotation) + offset
                end
            end
            local position, angles = LocalToWorld(offset, Angle(unpack(current.angles or {0, 0, 0})), origin, rotation)
            cap:SetPos(position) cap:SetAngles(angles)
        end
        cap:SetupBones() cap:DrawModel()
    end
    return true
end
