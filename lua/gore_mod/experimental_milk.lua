if SERVER then return end

local SOUND_FILE = "sound/milk/squeakytoy.wav"
local SOUND_GAME = "milk/squeakytoy.wav"

local function PlaySqueak(panel)
    local pitch = math.Rand(0.75, 1.35)
    local function Fallback()
        local player = LocalPlayer()
        if not IsValid(player) then return end
        local path = file.Exists(SOUND_FILE, "GAME") and SOUND_GAME or "buttons/button15.wav"
        player:EmitSound(path, 75, math.Clamp(math.Round(pitch * 100), 45, 150), 1, CHAN_AUTO)
    end
    if not file.Exists(SOUND_FILE, "GAME") then Fallback() return end
    sound.PlayFile(SOUND_FILE, "noplay noblock", function(station)
        if not IsValid(panel) then if IsValid(station) then station:Stop() end return end
        if not IsValid(station) then Fallback() return end
        panel.voices = panel.voices or {}
        if #panel.voices >= 8 then
            local oldest = table.remove(panel.voices, 1)
            if IsValid(oldest) then oldest:Stop() end
        end
        panel.voices[#panel.voices + 1] = station
        station:SetPlaybackRate(pitch)
        station:SetVolume(1)
        station:Play()
    end)
end

local function CreateCreature(parent, imagePath, sizeMultiplier)
    local milk = vgui.Create("DButton", parent)
    milk:SetText("")
    milk:SetSize(360, 340)
    milk:SetDrawBackground(false)
    milk:SetCursor("hand")

    local original = file.Exists("materials/" .. imagePath, "GAME")
    local material = Material(original and imagePath or "icon16/bug.png", "smooth")
    local scaleX, scaleY, velocityX, velocityY, angle, velocityAngle = 1, 1, 0, 0, 0, 0
    milk.OnMousePressed = function(self, button)
        if button ~= MOUSE_LEFT then return end
        velocityX = math.Clamp(velocityX + math.Rand(6.5, 9.5), -20, 20)
        velocityY = math.Clamp(velocityY - math.Rand(9, 13), -24, 24)
        velocityAngle = math.Clamp(velocityAngle + math.Rand(-240, 240), -480, 480)
        scaleX = math.Clamp(scaleX + 0.22, 0.45, 1.75)
        scaleY = math.Clamp(scaleY - 0.30, 0.25, 1.60)
        PlaySqueak(self)
    end
    milk.Think = function()
        local dt = math.min(FrameTime(), 0.05)
        velocityX = velocityX + ((1 - scaleX) * 145 - velocityX * 14.5) * dt
        velocityY = velocityY + ((1 - scaleY) * 145 - velocityY * 14.5) * dt
        velocityAngle = velocityAngle + (-angle * (145 * 0.85) - velocityAngle * (14.5 * 0.95)) * dt
        scaleX = math.Clamp(scaleX + velocityX * dt, 0.45, 1.75)
        scaleY = math.Clamp(scaleY + velocityY * dt, 0.25, 1.60)
        angle = math.Clamp(angle + velocityAngle * dt, -30, 30)
    end
    milk.Paint = function(_, w, h)
        surface.SetMaterial(material)
        surface.SetDrawColor(255, 255, 255, 255)
        local size = original and math.min(280 * (sizeMultiplier or 1), w / 1.08 * (sizeMultiplier or 1), h / 1.15) or 80
        surface.DrawTexturedRectRotated(w / 2, h / 2, size * 0.9 * scaleX, size * 0.9 * scaleY, angle)
    end
    milk.OnRemove = function(self)
        for _, station in ipairs(self.voices or {}) do if IsValid(station) then station:Stop() end end
    end
    return milk
end

function goremod_AddExperimentalMilk(parent)
    local spacer = vgui.Create("DPanel", parent)
    spacer:Dock(TOP)
    spacer:SetTall(math.max(1800, ScrH() * 3))
    spacer.Paint = function() end
    local row = vgui.Create("DPanel", parent)
    row:Dock(TOP)
    row:SetTall(360)
    row.Paint = function() end
    local creatures = {
        CreateCreature(row, "expie/expie_chud.png"),
        CreateCreature(row, "expie/dune.png", 1.12),
        CreateCreature(row, "expie/milky.png")
    }
    row.PerformLayout = function(self, w)
        local width = math.min(285, w / 3)
        local left = (w - width * 3) / 2
        for index, creature in ipairs(creatures) do
            creature:SetSize(width, 340)
            creature:SetPos(left + (index - 1) * width, 10)
        end
    end
    return creatures[1]
end
