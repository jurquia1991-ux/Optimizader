-- BROOKHAVEN CHAOS HUB v7.1
-- Real client-side tools: player picker, local highlight, own-character teleport,
-- emergency jump, FPS monitor and reversible local graphics reductions.
-- It cannot force another player's character or guarantee vehicle replication.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local old = PlayerGui:FindFirstChild("BrookhavenChaosHub")
if old then old:Destroy() end

local alive, minimized = true, false
local selected, highlight = nil, nil
local following = false
local mirrorFollowing = false
local mirrorButton
local orbitAngle = 0
local followButton
local drivingMode = nil -- "goto" or "escort"
local spinningVehicle = nil
local spinRemaining = 0
local spinButton
local spectating = false
local savedCameraSubject = nil
local freeCamera = false
local freeCameraPosition, freeCameraYaw, freeCameraPitch
local freeCameraButtons = {}
local freeCameraTouch, freeCameraLastTouch
local savedCameraType, savedCameraFov
local savedQualityLevel
local optimizerRestorers = {}
local FOLLOW_OFFSET = CFrame.new(0, 0, 4)
local saved = setmetatable({}, {__mode = "k"})
local effectsOn, cullOn = false, false
local connections = {}

local function conn(signal, fn)
    local c = signal:Connect(fn)
    table.insert(connections, c)
    return c
end

local function remember(obj, prop)
    saved[obj] = saved[obj] or {}
    if saved[obj][prop] == nil then
        local ok, value = pcall(function() return obj[prop] end)
        if ok then saved[obj][prop] = value end
    end
end

local function set(obj, prop, value)
    remember(obj, prop)
    pcall(function() obj[prop] = value end)
end

local gui = Instance.new("ScreenGui")
gui.Name = "BrookhavenChaosHub"
gui.ResetOnSpawn = false
gui.DisplayOrder = 10000
gui.Parent = PlayerGui

local main = Instance.new("Frame")
main.Size = UDim2.new(0.56, 0, 0.78, 0)
main.Position = UDim2.new(0.22, 0, 0.11, 0)
main.BackgroundColor3 = Color3.fromRGB(13, 15, 22)
main.BorderSizePixel = 0
main.Active = true
main.Parent = gui
Instance.new("UICorner", main).CornerRadius = UDim.new(0, 12)
local border = Instance.new("UIStroke", main)
border.Color = Color3.fromRGB(70, 190, 255)
border.Thickness = 2
local mainGradient = Instance.new("UIGradient", main)
mainGradient.Color = ColorSequence.new({ColorSequenceKeypoint.new(0, Color3.fromRGB(23, 27, 42)), ColorSequenceKeypoint.new(1, Color3.fromRGB(10, 12, 18))})
mainGradient.Rotation = 35

local content

local function label(text, y, h, size)
    local x = Instance.new("TextLabel")
    x.Size = UDim2.new(1, -20, 0, h)
    x.Position = UDim2.fromOffset(10, y)
    x.BackgroundTransparency = 1
    x.Text = text
    x.TextColor3 = Color3.fromRGB(240, 240, 245)
    x.Font = Enum.Font.GothamBold
    x.TextSize = size or 13
    x.TextXAlignment = Enum.TextXAlignment.Left
    x.Parent = (y <= 30 or not content) and main or content
    return x
end

local title = label("BROOKHAVEN CHAOS  •  v7.1", 7, 28, 16)
title.Active = true
title.TextColor3 = Color3.fromRGB(105, 210, 255)
local minimize = Instance.new("TextButton")
minimize.Size = UDim2.fromOffset(30, 26)
minimize.Position = UDim2.new(1, -40, 0, 7)
minimize.Text = "—"
minimize.TextColor3 = Color3.new(1,1,1)
minimize.BackgroundColor3 = Color3.fromRGB(55, 56, 68)
minimize.Font = Enum.Font.GothamBold
minimize.TextSize = 16
minimize.Parent = main
Instance.new("UICorner", minimize).CornerRadius = UDim.new(0, 6)

content = Instance.new("ScrollingFrame")
content.Name = "HubContent"
content.Position = UDim2.fromOffset(0, 40)
content.Size = UDim2.new(1, 0, 1, -40)
content.BackgroundTransparency = 1
content.BorderSizePixel = 0
content.ScrollBarThickness = 5
content.ScrollBarImageColor3 = Color3.fromRGB(165, 105, 235)
content.ScrollingDirection = Enum.ScrollingDirection.Y
content.CanvasSize = UDim2.fromOffset(0, 1315)
content.Active = true
content.Parent = main

local fps = label("FPS: --  |  Frame: -- ms", 40, 22, 12)
fps.TextColor3 = Color3.fromRGB(120, 255, 170)
local networkStatus = label("PING: -- ms  |  PERSONAJE: --", 62, 22, 11)
networkStatus.TextColor3 = Color3.fromRGB(150, 210, 255)
local section = label("JUGADORES / VEHÍCULO", 70, 22, 12)
section.TextColor3 = Color3.fromRGB(105, 210, 255)

local selectedText = label("Objetivo: ninguno", 94, 22, 12)
selectedText.TextColor3 = Color3.fromRGB(255, 220, 130)

local list = Instance.new("ScrollingFrame")
list.Size = UDim2.new(1, -20, 0, 92)
list.Position = UDim2.fromOffset(10, 118)
list.BackgroundColor3 = Color3.fromRGB(29, 30, 39)
list.BorderSizePixel = 0
list.ScrollBarThickness = 4
list.CanvasSize = UDim2.new()
list.Parent = content
Instance.new("UICorner", list).CornerRadius = UDim.new(0, 7)
local layout = Instance.new("UIListLayout", list)
layout.Padding = UDim.new(0, 3)

local function clearHighlight()
    if highlight then highlight:Destroy(); highlight = nil end
end

local function stopFollowing(message)
    following = false
    if message then selectedText.Text = message end
end

local function selectPlayer(p)
    if p == LocalPlayer then return end
    if following then
        stopFollowing("Seguimiento detenido: cambiaste de objetivo")
        if followButton then
            followButton.Text = "ÓRBITA LOCA: OFF"
            followButton.BackgroundColor3 = Color3.fromRGB(115, 70, 155)
        end
    end
    mirrorFollowing = false
    if mirrorButton then mirrorButton.Text = "PERSECUCIÓN ESPEJO: OFF"; mirrorButton.BackgroundColor3 = Color3.fromRGB(55, 105, 145) end
    selected = p
    selectedText.Text = "Objetivo: " .. p.DisplayName .. " (@" .. p.Name .. ")"
    clearHighlight()
    local ch = p.Character
    if ch then
        highlight = Instance.new("Highlight")
        highlight.Name = "LocalTargetMarker"
        highlight.FillColor = Color3.fromRGB(190, 75, 255)
        highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
        highlight.FillTransparency = 0.55
        highlight.Adornee = ch
        highlight.Parent = gui
    end
end

local function refreshPlayers()
    for _, child in ipairs(list:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer then
            local b = Instance.new("TextButton")
            b.Size = UDim2.new(1, -6, 0, 27)
            b.BackgroundColor3 = Color3.fromRGB(48, 39, 65)
            b.TextColor3 = Color3.new(1,1,1)
            b.Text = p.DisplayName .. "  (@" .. p.Name .. ")"
            b.Font = Enum.Font.Gotham
            b.TextSize = 11
            b.Parent = list
            Instance.new("UICorner", b).CornerRadius = UDim.new(0, 5)
            conn(b.Activated, function() selectPlayer(p) end)
        end
    end
    task.defer(function()
        list.CanvasSize = UDim2.fromOffset(0, layout.AbsoluteContentSize.Y + 5)
    end)
end
refreshPlayers()
conn(Players.PlayerAdded, refreshPlayers)
conn(Players.PlayerRemoving, function(p)
    if selected == p then
        stopFollowing("El objetivo salió del servidor")
        if followButton then followButton.Text = "PEGARME AL JUGADOR: OFF"; followButton.BackgroundColor3 = Color3.fromRGB(115, 70, 155) end
        drivingMode = nil
        if spectating then
            local cam = Workspace.CurrentCamera
            local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
            if cam and hum then cam.CameraSubject = hum end
            spectating = false
        end
        selected = nil; selectedText.Text = "Objetivo: salió del servidor"; clearHighlight()
    end
    refreshPlayers()
end)

local function button(text, y, color, callback)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, -20, 0, 30)
    b.Position = UDim2.fromOffset(10, y)
    b.BackgroundColor3 = color
    b.TextColor3 = Color3.new(1,1,1)
    b.Text = text
    b.Font = Enum.Font.GothamBold
    b.TextSize = 11
    b.Parent = content
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 9)
    local outline = Instance.new("UIStroke", b)
    outline.Color = Color3.fromRGB(105, 135, 175)
    outline.Transparency = 0.62
    outline.Thickness = 1
    local gradient = Instance.new("UIGradient", b)
    gradient.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, color:Lerp(Color3.fromRGB(255,255,255), 0.12)),
        ColorSequenceKeypoint.new(1, color:Lerp(Color3.fromRGB(0,0,0), 0.18))
    })
    gradient.Rotation = 90
    conn(b.Activated, callback)
    return b
end

local function notify(text)
    selectedText.Text = text
end

button("MARCAR / ACTUALIZAR OBJETIVO", 216, Color3.fromRGB(90, 55, 135), function()
    if selected and selected.Character then selectPlayer(selected); notify("Marcado: " .. selected.DisplayName)
    else refreshPlayers(); notify("Elige un jugador de la lista") end
end)

button("IR JUNTO AL OBJETIVO (TU PERSONAJE)", 251, Color3.fromRGB(45, 105, 150), function()
    if not selected then notify("Selecciona primero un jugador"); return end
    local target = selected.Character and selected.Character:FindFirstChild("HumanoidRootPart")
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not target or not root then notify("No se encontró el personaje"); return end
    -- Moves only the local user's character; it does not move the selected player.
    char:PivotTo(target.CFrame * CFrame.new(0, 0, 5))
    notify("Te moviste junto a " .. selected.DisplayName)
end)

followButton = button("ÓRBITA LOCA: OFF", 286, Color3.fromRGB(115, 70, 155), function()
    if following then
        stopFollowing("Seguimiento desactivado")
        followButton.Text = "PEGARME AL JUGADOR: OFF"
        followButton.BackgroundColor3 = Color3.fromRGB(115, 70, 155)
        return
    end
    if not selected or not selected.Parent then notify("Selecciona primero un jugador"); return end
    if not selected.Character or not selected.Character:FindFirstChild("HumanoidRootPart") then
        notify("El objetivo no tiene personaje disponible"); return
    end
    if drivingMode then stopDriving("Modo de conducción detenido para iniciar órbita") end
    following = true
    orbitAngle = 0
    followButton.Text = "DETENER ÓRBITA"
    followButton.BackgroundColor3 = Color3.fromRGB(175, 65, 75)
    notify("Siguiendo a " .. selected.DisplayName)
end)

mirrorButton = button("PERSECUCIÓN ESPEJO: OFF", 321, Color3.fromRGB(55, 105, 145), function()
    if mirrorFollowing then
        mirrorFollowing = false
        mirrorButton.Text = "PERSECUCIÓN ESPEJO: OFF"
        mirrorButton.BackgroundColor3 = Color3.fromRGB(55, 105, 145)
        notify("Persecución espejo desactivada")
        return
    end
    if not selected or not selected.Parent then notify("Selecciona primero un jugador"); return end
    if not selected.Character or not selected.Character:FindFirstChild("HumanoidRootPart") then
        notify("El objetivo no tiene personaje disponible"); return
    end
    if following then stopFollowing("Órbita detenida para iniciar persecución espejo") end
    if drivingMode then stopDriving("Conducción detenida para iniciar persecución espejo") end
    mirrorFollowing = true
    mirrorButton.Text = "DETENER PERSECUCIÓN ESPEJO"
    mirrorButton.BackgroundColor3 = Color3.fromRGB(175, 65, 75)
    notify("Copiando posición y dirección de " .. selected.DisplayName)
end)

button("SALTO DE ESCAPE", 356, Color3.fromRGB(35, 125, 95), function()
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then
        hum.Jump = true
        if hum.UseJumpPower then hum.JumpPower = math.max(hum.JumpPower, 75)
        else hum.JumpHeight = math.max(hum.JumpHeight, 12) end
        notify("Salto activado para tu personaje")
    else notify("Personaje no disponible") end
end)

local cameraButton, freeCameraButton, autoDriveButton, escortButton
cameraButton = button("CÁMARA ESPÍA: OFF", 391, Color3.fromRGB(85, 75, 135), function()
    if spectating then
        local cam = Workspace.CurrentCamera
        local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if cam and hum then cam.CameraSubject = hum end
        spectating = false
        cameraButton.Text = "CÁMARA ESPÍA: OFF"
        notify("Cámara devuelta a tu personaje")
        return
    end
    if not selected then notify("Selecciona primero un jugador"); return end
    local targetHum = selected.Character and selected.Character:FindFirstChildOfClass("Humanoid")
    local cam = Workspace.CurrentCamera
    if not cam or not targetHum then notify("El objetivo no tiene cámara disponible"); return end
    savedCameraSubject = cam.CameraSubject
    cam.CameraSubject = targetHum
    spectating = true
    cameraButton.Text = "VOLVER A MI CÁMARA"
    notify("Observando a " .. selected.DisplayName .. " (solo local)")
end)


local function stopFreeCamera()
    if not freeCamera then return end
    freeCamera = false
    local cam = Workspace.CurrentCamera
    if cam then
        cam.CameraType = savedCameraType or Enum.CameraType.Custom
        local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        cam.CameraSubject = hum or savedCameraSubject
        if savedCameraFov then cam.FieldOfView = savedCameraFov end
    end
    for key in pairs(freeCameraButtons) do freeCameraButtons[key] = false end
    if freeCameraButton then
        freeCameraButton.Text = "CÁMARA LIBRE: OFF"
        freeCameraButton.BackgroundColor3 = Color3.fromRGB(85, 75, 135)
    end
    notify("Cámara devuelta a tu personaje")
end

freeCameraButton = button("CÁMARA LIBRE: OFF", 560, Color3.fromRGB(85, 75, 135), function()
    if freeCamera then stopFreeCamera(); return end
    local cam = Workspace.CurrentCamera
    if not cam then notify("Cámara no disponible"); return end
    savedCameraType = cam.CameraType
    savedCameraSubject = cam.CameraSubject
    savedCameraFov = cam.FieldOfView
    local look = cam.CFrame.LookVector
    freeCameraYaw = math.atan2(-look.X, -look.Z)
    freeCameraPitch = math.asin(math.clamp(look.Y, -0.98, 0.98))
    freeCameraPosition = cam.CFrame.Position
    freeCamera = true
    cam.CameraType = Enum.CameraType.Scriptable
    freeCameraButton.Text = "CÁMARA LIBRE: ON"
    freeCameraButton.BackgroundColor3 = Color3.fromRGB(45, 135, 100)
    notify("Cámara libre: desliza fuera del panel para mirar")
end)

local function cameraMoveButton(text, x, y, key)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0.5, -15, 0, 28)
    b.Position = UDim2.fromOffset(x, y)
    b.BackgroundColor3 = Color3.fromRGB(48, 55, 75)
    b.TextColor3 = Color3.new(1, 1, 1)
    b.Text = text
    b.Font = Enum.Font.GothamBold
    b.TextSize = 11
    b.Parent = content
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
    freeCameraButtons[key] = false
    conn(b.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
            freeCameraButtons[key] = true
        end
    end)
    conn(b.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
            freeCameraButtons[key] = false
        end
    end)
end
cameraMoveButton("↑ AVANZAR", 10, 595, "Forward")
cameraMoveButton("↓ RETROCEDER", 10 + (main.AbsoluteSize.X / 2) - 15, 595, "Back")
cameraMoveButton("← IZQUIERDA", 10, 628, "Left")
cameraMoveButton("DERECHA →", 10 + (main.AbsoluteSize.X / 2) - 15, 628, "Right")
cameraMoveButton("SUBIR +", 10, 661, "Up")
cameraMoveButton("BAJAR −", 10 + (main.AbsoluteSize.X / 2) - 15, 661, "Down")

conn(UIS.InputBegan, function(input, processed)
    if processed then return end
    local map = { [Enum.KeyCode.W] = "Forward", [Enum.KeyCode.S] = "Back",
        [Enum.KeyCode.A] = "Left", [Enum.KeyCode.D] = "Right",
        [Enum.KeyCode.E] = "Up", [Enum.KeyCode.Q] = "Down" }
    local key = map[input.KeyCode]
    if key then freeCameraButtons[key] = true end
end)
conn(UIS.InputEnded, function(input)
    local map = { [Enum.KeyCode.W] = "Forward", [Enum.KeyCode.S] = "Back",
        [Enum.KeyCode.A] = "Left", [Enum.KeyCode.D] = "Right",
        [Enum.KeyCode.E] = "Up", [Enum.KeyCode.Q] = "Down" }
    local key = map[input.KeyCode]
    if key then freeCameraButtons[key] = false end
    if input == freeCameraTouch then freeCameraTouch, freeCameraLastTouch = nil, nil end
end)
conn(UIS.InputBegan, function(input)
    if not freeCamera or input.UserInputType ~= Enum.UserInputType.Touch then return end
    local p = input.Position
    local topLeft, size = main.AbsolutePosition, main.AbsoluteSize
    local inside = p.X >= topLeft.X and p.X <= topLeft.X + size.X and p.Y >= topLeft.Y and p.Y <= topLeft.Y + size.Y
    if not inside then freeCameraTouch, freeCameraLastTouch = input, p end
end)
conn(UIS.InputChanged, function(input)
    if not freeCamera then return end
    if input.UserInputType == Enum.UserInputType.Touch and input == freeCameraTouch then
        local p = input.Position
        if freeCameraLastTouch then
            local d = p - freeCameraLastTouch
            freeCameraYaw -= d.X * 0.004
            freeCameraPitch = math.clamp(freeCameraPitch - d.Y * 0.004, -1.45, 1.45)
        end
        freeCameraLastTouch = p
    elseif input.UserInputType == Enum.UserInputType.MouseMovement and UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
        local d = UIS:GetMouseDelta()
        freeCameraYaw -= d.X * 0.003
        freeCameraPitch = math.clamp(freeCameraPitch - d.Y * 0.003, -1.45, 1.45)
    end
end)

local function findMyVehicleSeat()
    local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    if not hum then return nil end
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("VehicleSeat") and obj.Occupant == hum then return obj end
    end
    return nil
end

local function stopDriving(message)
    drivingMode = nil
    local seat = findMyVehicleSeat()
    if seat then pcall(function() seat.ThrottleFloat = 0; seat.SteerFloat = 0 end) end
    if message then notify(message) end
end

autoDriveButton = button("CONDUCIR HACIA OBJETIVO", 426, Color3.fromRGB(45, 105, 150), function()
    if drivingMode == "goto" then stopDriving("Conducción automática detenida"); autoDriveButton.Text = "CONDUCIR HACIA OBJETIVO"; return end
    if not selected or not selected.Character or not selected.Character:FindFirstChild("HumanoidRootPart") then
        notify("Selecciona un jugador con personaje"); return
    end
    if not findMyVehicleSeat() then notify("Debes estar sentado en tu propio vehículo"); return end
    drivingMode = "goto"
    autoDriveButton.Text = "DETENER CONDUCCIÓN"
    notify("Conduciendo hacia el objetivo; mantén libre el camino")
end)

escortButton = button("MODO ESCOLTA EN VEHÍCULO: OFF", 461, Color3.fromRGB(45, 105, 150), function()
    if drivingMode == "escort" then stopDriving("Modo escolta desactivado"); escortButton.Text = "MODO ESCOLTA EN VEHÍCULO: OFF"; return end
    if not selected or not selected.Character or not selected.Character:FindFirstChild("HumanoidRootPart") then
        notify("Selecciona un jugador con personaje"); return
    end
    if not findMyVehicleSeat() then notify("Debes estar sentado en tu propio vehículo"); return end
    drivingMode = "escort"
    escortButton.Text = "DETENER ESCOLTA"
    notify("Escoltando detrás de " .. selected.DisplayName)
end)



spinButton = button("GIRO 360°: OFF", 496, Color3.fromRGB(150, 85, 45), function()
    if spinningVehicle then
        spinningVehicle = nil
        spinRemaining = 0
        spinButton.Text = "GIRO 360°: OFF"
        spinButton.BackgroundColor3 = Color3.fromRGB(150, 85, 45)
        notify("Giro cancelado")
        return
    end
    local seat = findMyVehicleSeat()
    local vehicle = seat and seat:FindFirstAncestorOfClass("Model")
    if not vehicle then
        notify("Siéntate primero en tu propio vehículo")
        return
    end
    if drivingMode then stopDriving("Conducción detenida para hacer el giro") end
    following = false
    mirrorFollowing = false
    if mirrorButton then mirrorButton.Text = "PERSECUCIÓN ESPEJO: OFF"; mirrorButton.BackgroundColor3 = Color3.fromRGB(55, 105, 145) end
    if followButton then
        followButton.Text = "ÓRBITA LOCA: OFF"
        followButton.BackgroundColor3 = Color3.fromRGB(115, 70, 155)
    end
    spinningVehicle = vehicle
    spinRemaining = math.pi * 2
    spinButton.Text = "CANCELAR GIRO 360°"
    spinButton.BackgroundColor3 = Color3.fromRGB(175, 65, 75)
    notify("¡Giro 360° en curso!")
end)

local effectsButton = button("OPTIMIZADOR: OFF", 530, Color3.fromRGB(45, 105, 80), function()
    effectsOn = not effectsOn
    for _, obj in ipairs(game:GetDescendants()) do
        if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam")
            or obj:IsA("Fire") or obj:IsA("Smoke") or obj:IsA("Sparkles")
            or obj:IsA("PostEffect") or obj:IsA("Highlight") then
            set(obj, "Enabled", not effectsOn)
        elseif obj:IsA("PointLight") or obj:IsA("SpotLight") or obj:IsA("SurfaceLight") then
            set(obj, "Enabled", not effectsOn)
            set(obj, "Shadows", false)
        end
    end
    if effectsOn then
        set(Lighting, "GlobalShadows", false)
        set(Lighting, "EnvironmentDiffuseScale", 0)
        set(Lighting, "EnvironmentSpecularScale", 0)
        pcall(function()
            if savedQualityLevel == nil then savedQualityLevel = settings().Rendering.QualityLevel end
            settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
            settings().Rendering.MeshPartDetailLevel = Enum.MeshPartDetailLevel.Level01
        end)
    else
        -- Restore each property to its original local value, including effects
        -- that were already disabled before optimization was enabled.
        for obj, props in pairs(saved) do
            if obj and obj.Parent then
                for prop, value in pairs(props) do
                    pcall(function() obj[prop] = value end)
                end
            end
        end
        if savedQualityLevel ~= nil then pcall(function() settings().Rendering.QualityLevel = savedQualityLevel end) end
    end
    effectsButton.Text = "OPTIMIZADOR: " .. (effectsOn and "ON" or "OFF")
    notify(effectsOn and "Optimización local activada" or "Efectos restaurados; calidad manual puede variar")
end)


-- OPTIMIZADOR AVANZADO: toggles locales y reversibles.
local function makePropertyToggle(text, y, color, getObjects, property, enabledValue, disabledValue)
    local active = false
    local originals = setmetatable({}, {__mode = "k"})
    table.insert(optimizerRestorers, function()
        for obj, value in pairs(originals) do
            if obj and obj.Parent then pcall(function() obj[property] = value end) end
        end
    end)
    local b
    b = button(text .. ": OFF", y, color, function()
        active = not active
        for _, obj in ipairs(getObjects()) do
            if obj and obj.Parent then
                if originals[obj] == nil then
                    local ok, value = pcall(function() return obj[property] end)
                    if ok then originals[obj] = value end
                end
                pcall(function()
                    obj[property] = active and enabledValue or originals[obj]
                end)
            end
        end
        b.Text = text .. (active and ": ON" or ": OFF")
        b.BackgroundColor3 = active and Color3.fromRGB(155, 65, 75) or color
        notify(text .. (active and " activado" or " restaurado"))
    end)
    return b
end

local function descendantsOf(classNames)
    local found = {}
    for _, obj in ipairs(game:GetDescendants()) do
        for _, className in ipairs(classNames) do
            if obj:IsA(className) then
                table.insert(found, obj)
                break
            end
        end
    end
    return found
end

label("OPTIMIZADOR AVANZADO", 710, 24, 13).TextColor3 = Color3.fromRGB(120, 255, 170)
makePropertyToggle("PARTÍCULAS Y HUMO", 738, Color3.fromRGB(45, 105, 80),
    function() return descendantsOf({"ParticleEmitter", "Trail", "Beam", "Fire", "Smoke", "Sparkles"}) end,
    "Enabled", false)
makePropertyToggle("EFECTOS DE PANTALLA", 773, Color3.fromRGB(45, 105, 80),
    function() return descendantsOf({"BloomEffect", "BlurEffect", "ColorCorrectionEffect", "DepthOfFieldEffect", "SunRaysEffect"}) end,
    "Enabled", false)
makePropertyToggle("LUCES DINÁMICAS", 808, Color3.fromRGB(45, 105, 80),
    function() return descendantsOf({"PointLight", "SpotLight", "SurfaceLight"}) end,
    "Enabled", false)
makePropertyToggle("SOMBRAS GLOBALES", 843, Color3.fromRGB(45, 105, 80),
    function() return {Lighting} end, "GlobalShadows", false)
makePropertyToggle("TEXTURAS Y CALCOMANÍAS", 878, Color3.fromRGB(45, 105, 80),
    function() return descendantsOf({"Decal", "Texture"}) end, "Transparency", 1)

local terrain = Workspace:FindFirstChildOfClass("Terrain")
local terrainDecorationOriginal
local terrainDecorationOn = false
table.insert(optimizerRestorers, function()
    if terrain and terrainDecorationOriginal ~= nil then pcall(function() terrain.Decoration = terrainDecorationOriginal end) end
end)
local terrainButton = button("DECORACIÓN DEL TERRENO: OFF", 913, Color3.fromRGB(45, 105, 80), function()
    if not terrain then notify("Terreno no disponible"); return end
    terrainDecorationOn = not terrainDecorationOn
    pcall(function()
        if terrainDecorationOriginal == nil then terrainDecorationOriginal = terrain.Decoration end
        terrain.Decoration = terrainDecorationOn and false or terrainDecorationOriginal
    end)
    terrainButton.Text = "DECORACIÓN DEL TERRENO: " .. (terrainDecorationOn and "ON" or "OFF")
    terrainButton.BackgroundColor3 = terrainDecorationOn and Color3.fromRGB(155, 65, 75) or Color3.fromRGB(45, 105, 80)
    notify(terrainDecorationOn and "Decoración del terreno reducida" or "Decoración del terreno restaurada")
end)

local waterOriginal = {}
local waterReduced = false
table.insert(optimizerRestorers, function()
    if terrain then
        for prop, value in pairs(waterOriginal) do pcall(function() terrain[prop] = value end) end
    end
end)
local waterButton = button("AGUA SIMPLE: OFF", 948, Color3.fromRGB(45, 105, 80), function()
    if not terrain then notify("Terreno no disponible"); return end
    waterReduced = not waterReduced
    for _, prop in ipairs({"WaterWaveSize", "WaterWaveSpeed", "WaterReflectance"}) do
        pcall(function()
            if waterOriginal[prop] == nil then waterOriginal[prop] = terrain[prop] end
            terrain[prop] = waterReduced and 0 or waterOriginal[prop]
        end)
    end
    waterButton.Text = "AGUA SIMPLE: " .. (waterReduced and "ON" or "OFF")
    waterButton.BackgroundColor3 = waterReduced and Color3.fromRGB(155, 65, 75) or Color3.fromRGB(45, 105, 80)
    notify(waterReduced and "Efectos del agua reducidos" or "Agua restaurada")
end)

local qualityOriginal
local meshDetailOriginal
local lowQualityOn = false
table.insert(optimizerRestorers, function()
    if qualityOriginal ~= nil then pcall(function() settings().Rendering.QualityLevel = qualityOriginal end) end
    if meshDetailOriginal ~= nil then pcall(function() settings().Rendering.MeshPartDetailLevel = meshDetailOriginal end) end
end)
local qualityButton = button("CALIDAD MÍNIMA: OFF", 983, Color3.fromRGB(80, 80, 95), function()
    lowQualityOn = not lowQualityOn
    pcall(function()
        if qualityOriginal == nil then
            qualityOriginal = settings().Rendering.QualityLevel
            meshDetailOriginal = settings().Rendering.MeshPartDetailLevel
        end
        settings().Rendering.QualityLevel = lowQualityOn and Enum.QualityLevel.Level01 or qualityOriginal
        settings().Rendering.MeshPartDetailLevel = lowQualityOn and Enum.MeshPartDetailLevel.Level01 or meshDetailOriginal
    end)
    qualityButton.Text = "CALIDAD MÍNIMA: " .. (lowQualityOn and "ON" or "OFF")
    qualityButton.BackgroundColor3 = lowQualityOn and Color3.fromRGB(155, 65, 75) or Color3.fromRGB(80, 80, 95)
    notify(lowQualityOn and "Calidad mínima solicitada" or "Calidad gráfica restaurada")
end)

-- TURBO EXTREMO: modifica las propiedades del VehicleSeat local mientras conduces.
local turboEnabled = false
local turboSeat = nil
local turboOriginals = setmetatable({}, {__mode = "k"})
local turboButton
local function restoreTurboSeat(seat)
    local values = seat and turboOriginals[seat]
    if values then
        for property, value in pairs(values) do
            pcall(function() seat[property] = value end)
        end
        turboOriginals[seat] = nil
    end
end
local function applyTurbo(seat)
    if not seat or not seat.Parent then return false end
    if not turboOriginals[seat] then
        local values = {}
        for _, property in ipairs({"MaxSpeed", "Torque", "TurnSpeed"}) do
            local ok, value = pcall(function() return seat[property] end)
            if ok then values[property] = value end
        end
        turboOriginals[seat] = values
    end
    local ok = pcall(function()
        seat.MaxSpeed = 300
        seat.Torque = 100000
        seat.TurnSpeed = 10
    end)
    return ok
end
turboButton = button("SUPER VELOCIDAD: OFF", 1018, Color3.fromRGB(155, 95, 35), function()
    turboEnabled = not turboEnabled
    if turboEnabled then
        local seat = findMyVehicleSeat()
        if not seat then
            turboEnabled = false
            notify("Siéntate primero en tu propio vehículo")
            return
        end
        turboSeat = seat
        if applyTurbo(seat) then
            turboButton.Text = "SUPER VELOCIDAD: ON"
            turboButton.BackgroundColor3 = Color3.fromRGB(190, 65, 45)
            notify("Turbo aplicado al VehicleSeat; el servidor puede limitarlo")
        else
            turboEnabled = false
            turboSeat = nil
            notify("Este vehículo no permite modificar esas propiedades")
        end
    else
        restoreTurboSeat(turboSeat)
        turboSeat = nil
        turboButton.Text = "SUPER VELOCIDAD: OFF"
        turboButton.BackgroundColor3 = Color3.fromRGB(155, 95, 35)
        notify("Valores originales del vehículo restaurados")
    end
end)


-- VUELO SUPERMAN: movimiento local del personaje con controles táctiles/teclado.
local flightEnabled = false
local flightRoot, flightHumanoid, flightVelocity, flightGyro
local flightSavedAutoRotate
local flightControls = {Forward=false, Back=false, Left=false, Right=false, Up=false, Down=false}
local flightButton
local function stopFlight(message)
    flightEnabled = false
    if flightVelocity then flightVelocity:Destroy(); flightVelocity = nil end
    if flightGyro then flightGyro:Destroy(); flightGyro = nil end
    if flightHumanoid and flightHumanoid.Parent and flightSavedAutoRotate ~= nil then
        flightHumanoid.AutoRotate = flightSavedAutoRotate
        pcall(function() flightHumanoid:ChangeState(Enum.HumanoidStateType.GettingUp) end)
    end
    flightRoot, flightHumanoid = nil, nil
    for key in pairs(flightControls) do flightControls[key] = false end
    if flightButton then
        flightButton.Text = "VUELO SUPERMAN: OFF"
        flightButton.BackgroundColor3 = Color3.fromRGB(35, 105, 155)
    end
    if message then notify(message) end
end

flightButton = button("VUELO SUPERMAN: OFF", 1053, Color3.fromRGB(35, 105, 155), function()
    if flightEnabled then stopFlight("Vuelo desactivado"); return end
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not hum or not root or hum.Health <= 0 then notify("Tu personaje no está disponible"); return end
    flightEnabled = true
    flightRoot, flightHumanoid = root, hum
    flightSavedAutoRotate = hum.AutoRotate
    hum.AutoRotate = false
    hum:ChangeState(Enum.HumanoidStateType.Physics)
    flightVelocity = Instance.new("BodyVelocity")
    flightVelocity.Name = "ChaosSupermanVelocity"
    flightVelocity.MaxForce = Vector3.new(1e9, 1e9, 1e9)
    flightVelocity.P = 35000
    flightVelocity.Velocity = Vector3.zero
    flightVelocity.Parent = root
    flightGyro = Instance.new("BodyGyro")
    flightGyro.Name = "ChaosSupermanGyro"
    flightGyro.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
    flightGyro.P = 25000
    flightGyro.D = 900
    flightGyro.CFrame = root.CFrame
    flightGyro.Parent = root
    flightButton.Text = "VUELO SUPERMAN: ON"
    flightButton.BackgroundColor3 = Color3.fromRGB(35, 155, 115)
    notify("¡Modo Superman activado! Usa los controles de vuelo")
end)

local function flightMoveButton(text, x, y, key)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0.5, -15, 0, 29)
    b.Position = UDim2.fromOffset(x, y)
    b.BackgroundColor3 = Color3.fromRGB(32, 52, 78)
    b.TextColor3 = Color3.fromRGB(240, 248, 255)
    b.Text = text
    b.Font = Enum.Font.GothamBold
    b.TextSize = 11
    b.Parent = content
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
    local stroke = Instance.new("UIStroke", b)
    stroke.Color = Color3.fromRGB(85, 175, 235)
    stroke.Transparency = 0.55
    flightControls[key] = false
    conn(b.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
            flightControls[key] = true
        end
    end)
    conn(b.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
            flightControls[key] = false
        end
    end)
end
flightMoveButton("↑ IMPULSO", 10, 1090, "Forward")
flightMoveButton("↓ FRENAR", 10 + (main.AbsoluteSize.X / 2) - 15, 1090, "Back")
flightMoveButton("← IZQUIERDA", 10, 1124, "Left")
flightMoveButton("DERECHA →", 10 + (main.AbsoluteSize.X / 2) - 15, 1124, "Right")
flightMoveButton("SUBIR", 10, 1158, "Up")
flightMoveButton("BAJAR", 10 + (main.AbsoluteSize.X / 2) - 15, 1158, "Down")

local flightKeyMap = {
    [Enum.KeyCode.W]="Forward", [Enum.KeyCode.S]="Back",
    [Enum.KeyCode.A]="Left", [Enum.KeyCode.D]="Right",
    [Enum.KeyCode.Space]="Up", [Enum.KeyCode.LeftControl]="Down"
}
conn(UIS.InputBegan, function(input, processed)
    if processed then return end
    local key = flightKeyMap[input.KeyCode]
    if key then flightControls[key] = true end
end)
conn(UIS.InputEnded, function(input)
    local key = flightKeyMap[input.KeyCode]
    if key then flightControls[key] = false end
end)


-- PISTOLA DE PORTALES: dos disparos crean una pareja de portales locales.
-- Solo afecta al cliente que ejecuta el script; el servidor puede corregir el teletransporte.
local portalGun
local portalPair = {}
local portalCooldown = 0
local function clearPortals()
    for _, portal in ipairs(portalPair) do
        if portal.model then portal.model:Destroy() end
    end
    portalPair = {}
end

local function makePortal(position, normal, color)
    local model = Instance.new("Model")
    model.Name = "ChaosPortal"
    model.Parent = Workspace

    local up = Vector3.new(0, 1, 0)
    if math.abs(normal:Dot(up)) > 0.95 then up = Vector3.new(1, 0, 0) end
    local right = up:Cross(normal).Unit
    up = normal:Cross(right).Unit
    local frame = CFrame.fromMatrix(position, normal, right, up)

    local disc = Instance.new("Part")
    disc.Name = "PortalSurface"
    disc.Shape = Enum.PartType.Cylinder
    disc.Size = Vector3.new(0.22, 9.2, 9.2)
    disc.CFrame = frame
    disc.Anchored = true
    disc.CanCollide = false
    disc.CanTouch = false
    disc.Material = Enum.Material.ForceField
    disc.Color = color
    disc.Transparency = 0.3
    disc.Parent = model

    local glow = Instance.new("PointLight")
    glow.Color = color
    glow.Brightness = 2.5
    glow.Range = 18
    glow.Parent = disc

    for i = 1, 32 do
        local angle = (i / 32) * math.pi * 2
        local p = position + right * (math.cos(angle) * 5.05) + up * (math.sin(angle) * 5.05)
        local bead = Instance.new("Part")
        bead.Name = "PortalRing"
        bead.Shape = Enum.PartType.Ball
        bead.Size = Vector3.new(0.85, 0.85, 0.85)
        bead.Position = p
        bead.Anchored = true
        bead.CanCollide = false
        bead.CanTouch = false
        bead.Material = Enum.Material.Neon
        bead.Color = color
        bead.Parent = model
    end

    local inner = Instance.new("Part")
    inner.Name = "PortalInnerRing"
    inner.Shape = Enum.PartType.Cylinder
    inner.Size = Vector3.new(0.12, 8.5, 8.5)
    inner.CFrame = frame
    inner.Anchored = true
    inner.CanCollide = false
    inner.CanTouch = false
    inner.Material = Enum.Material.Neon
    inner.Color = Color3.fromRGB(235, 250, 255)
    inner.Transparency = 0.18
    inner.Parent = model

    return {model = model, position = position, normal = normal, right = right, up = up}
end

local function firePortalGun()
    local camera = Workspace.CurrentCamera
    if not camera then notify("Cámara no disponible"); return end
    local character = LocalPlayer.Character
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {character}
    params.IgnoreWater = true
    local origin = camera.CFrame.Position
    local result = Workspace:Raycast(origin, camera.CFrame.LookVector * 500, params)
    if not result then notify("No alcanzó ninguna superficie"); return end

    if #portalPair == 2 then clearPortals() end
    local color = #portalPair == 0 and Color3.fromRGB(40, 220, 255) or Color3.fromRGB(190, 75, 255)
    local portal = makePortal(result.Position + result.Normal * 0.18, result.Normal, color)
    table.insert(portalPair, portal)
    if #portalPair == 1 then
        notify("Portal azul abierto. Dispara otra vez al lugar de salida.")
    else
        notify("¡Pareja de portales conectada! Cruza cualquiera para salir por el otro.")
    end
end

local function givePortalGun()
    local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
    if not backpack then notify("Mochila no disponible"); return end
    if portalGun and portalGun.Parent then
        notify("La pistola portal ya está en tu inventario")
        return
    end
    local tool = Instance.new("Tool")
    tool.Name = "Pistola Portal"
    tool.ToolTip = "Dispara dos veces: entrada y salida"
    tool.RequiresHandle = true
    tool.CanBeDropped = false

    local handle = Instance.new("Part")
    handle.Name = "Handle"
    handle.Size = Vector3.new(0.45, 0.55, 1.65)
    handle.Material = Enum.Material.Metal
    handle.Color = Color3.fromRGB(30, 34, 48)
    handle.CanCollide = false
    handle.Parent = tool

    local barrel = Instance.new("Part")
    barrel.Name = "Muzzle"
    barrel.Size = Vector3.new(0.58, 0.58, 0.85)
    barrel.Material = Enum.Material.Neon
    barrel.Color = Color3.fromRGB(45, 220, 255)
    barrel.CanCollide = false
    barrel.Massless = true
    barrel.CFrame = handle.CFrame * CFrame.new(0, 0.05, -1.05)
    barrel.Parent = tool
    local weld = Instance.new("WeldConstraint")
    weld.Part0 = handle
    weld.Part1 = barrel
    weld.Parent = handle

    tool.Grip = CFrame.new(0, -0.25, -0.25) * CFrame.Angles(math.rad(-90), 0, 0)
    tool.Parent = backpack
    portalGun = tool
    conn(tool.Activated, firePortalGun)
    notify("Pistola Portal añadida. Equípala y dispara dos veces.")
end

button("OBTENER PISTOLA PORTAL", 1195, Color3.fromRGB(35, 125, 155), givePortalGun)

local restoreButton = button("GRÁFICOS MÍNIMOS", 560, Color3.fromRGB(80, 80, 95), function()
    local ok = pcall(function()
        settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
        settings().Rendering.MeshPartDetailLevel = Enum.MeshPartDetailLevel.Level01
    end)
    set(Lighting, "GlobalShadows", false)
    set(Lighting, "EnvironmentDiffuseScale", 0)
    set(Lighting, "EnvironmentSpecularScale", 0)
    notify(ok and "Calidad mínima solicitada" or "Algunos ajustes gráficos no están disponibles")
end)

-- Compact panel with a native touch-scroll area for all controls.
main.Size = UDim2.new(0.56, 0, 0.78, 0)
main.Position = UDim2.new(0.22, 0, 0.11, 0)

-- Drag by the title bar; touch supported.
local dragging, dragInput, dragStart, startPos
conn(title.InputBegan, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging, dragStart, startPos = true, input.Position, main.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then dragging = false end
        end)
    end
end)
conn(UIS.InputChanged, function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local d = input.Position - dragStart
        main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
    end
end)

conn(minimize.Activated, function()
    minimized = not minimized
    for _, child in ipairs(main:GetChildren()) do
        if child ~= title and child ~= minimize and child:IsA("GuiObject") then child.Visible = not minimized end
    end
    main.Size = minimized and UDim2.new(0.56, 0, 0, 42) or UDim2.new(0.56, 0, 0.78, 0)
    minimize.Text = minimized and "▢" or "—"
end)

local smooth, elapsed = 1/60, 0
conn(RunService.RenderStepped, function(dt)
    if not alive or dt <= 0 then return end
    if turboEnabled then
        local currentSeat = findMyVehicleSeat()
        if currentSeat ~= turboSeat then
            restoreTurboSeat(turboSeat)
            turboSeat = currentSeat
            if turboSeat then
                applyTurbo(turboSeat)
                notify("Turbo aplicado al nuevo vehículo")
            else
                turboEnabled = false
                turboButton.Text = "SUPER VELOCIDAD: OFF"
                turboButton.BackgroundColor3 = Color3.fromRGB(155, 95, 35)
                notify("Turbo detenido: ya no estás conduciendo")
            end
        else
            applyTurbo(turboSeat)
        end
    end
    if flightEnabled then
        if not flightRoot or not flightRoot.Parent or not flightHumanoid or flightHumanoid.Health <= 0
            or LocalPlayer.Character ~= flightRoot.Parent then
            stopFlight("Vuelo detenido: personaje no disponible")
        else
            local cam = Workspace.CurrentCamera
            local basis = cam and cam.CFrame or flightRoot.CFrame
            local move = Vector3.zero
            if flightControls.Forward then move += basis.LookVector end
            if flightControls.Back then move -= basis.LookVector end
            if flightControls.Right then move += basis.RightVector end
            if flightControls.Left then move -= basis.RightVector end
            if flightControls.Up then move += Vector3.new(0, 1, 0) end
            if flightControls.Down then move -= Vector3.new(0, 1, 0) end
            local speed = 78
            flightVelocity.Velocity = move.Magnitude > 0 and move.Unit * speed or Vector3.zero
            if cam then
                local look = basis.LookVector
                flightGyro.CFrame = CFrame.lookAt(flightRoot.Position, flightRoot.Position + look)
            end
        end
    end
    if freeCamera then
        local cam = Workspace.CurrentCamera
        if cam then
            local rotation = CFrame.fromOrientation(freeCameraPitch, freeCameraYaw, 0)
            local move = Vector3.zero
            if freeCameraButtons.Forward then move += Vector3.new(0, 0, -1) end
            if freeCameraButtons.Back then move += Vector3.new(0, 0, 1) end
            if freeCameraButtons.Left then move += Vector3.new(-1, 0, 0) end
            if freeCameraButtons.Right then move += Vector3.new(1, 0, 0) end
            if freeCameraButtons.Up then move += Vector3.new(0, 1, 0) end
            if freeCameraButtons.Down then move += Vector3.new(0, -1, 0) end
            if move.Magnitude > 0 then
                freeCameraPosition += rotation:VectorToWorldSpace(move.Unit) * (42 * math.min(dt, 0.05))
            end
            cam.CFrame = CFrame.new(freeCameraPosition) * rotation
        end
    end
    if drivingMode then
        local seat = findMyVehicleSeat()
        local targetRoot = selected and selected.Character and selected.Character:FindFirstChild("HumanoidRootPart")
        if not seat or not targetRoot then
            stopDriving("Conducción pausada: vehículo u objetivo no disponible")
            autoDriveButton.Text = "CONDUCIR HACIA OBJETIVO"
            escortButton.Text = "MODO ESCOLTA EN VEHÍCULO: OFF"
        else
            local destination
            if drivingMode == "escort" then
                destination = (targetRoot.CFrame * CFrame.new(0, 0, 20)).Position
            else
                destination = targetRoot.Position
            end
            local delta = destination - seat.Position
            local distance = delta.Magnitude
            local vehicle = seat:FindFirstAncestorOfClass("Model")
            if not vehicle then
                stopDriving("No se pudo identificar tu vehículo")
                autoDriveButton.Text = "CONDUCIR HACIA OBJETIVO"
                escortButton.Text = "MODO ESCOLTA EN VEHÍCULO: OFF"
            elseif drivingMode == "goto" and distance < 10 then
                stopDriving("Llegaste cerca del objetivo")
                autoDriveButton.Text = "CONDUCIR HACIA OBJETIVO"
            elseif drivingMode == "escort" and distance < 7 then
                -- Mantiene una distancia de escolta sin seguir avanzando.
            elseif distance > 0.5 then
                -- Mueve solo el vehículo donde está sentado el jugador local.
                -- El servidor puede corregir el movimiento si no hay propiedad de red.
                local speed = drivingMode == "escort" and 34 or 48
                local step = math.min(distance, speed * math.min(dt, 0.05))
                local newPos = vehicle:GetPivot().Position + delta.Unit * step
                local face = Vector3.new(delta.X, 0, delta.Z)
                local nextPivot = face.Magnitude > 0.1 and CFrame.lookAt(newPos, newPos + face) or CFrame.new(newPos)
                pcall(function() vehicle:PivotTo(nextPivot) end)
            end
        end
    end
    if spinningVehicle then
        if not spinningVehicle.Parent or not findMyVehicleSeat() then
            spinningVehicle = nil
            spinRemaining = 0
            spinButton.Text = "GIRO 360°: OFF"
            spinButton.BackgroundColor3 = Color3.fromRGB(150, 85, 45)
            notify("Giro detenido: vehículo no disponible")
        else
            local stepAngle = math.min(spinRemaining, math.rad(540) * math.min(dt, 0.05))
            local pivot = spinningVehicle:GetPivot()
            local position = pivot.Position
            local rotationOnly = pivot - position
            local worldYaw = CFrame.new(position) * CFrame.Angles(0, stepAngle, 0) * rotationOnly
            pcall(function()
                spinningVehicle:PivotTo(worldYaw)
            end)
            spinRemaining -= stepAngle
            if spinRemaining <= 0 then
                spinningVehicle = nil
                spinButton.Text = "GIRO 360°: OFF"
                spinButton.BackgroundColor3 = Color3.fromRGB(150, 85, 45)
                notify("Giro 360° completado")
            end
        end
    end
    if mirrorFollowing then
        local targetChar = selected and selected.Character
        local targetRoot = targetChar and targetChar:FindFirstChild("HumanoidRootPart")
        local myChar = LocalPlayer.Character
        if targetRoot and myChar and myChar:FindFirstChild("HumanoidRootPart") then
            local seat = findMyVehicleSeat()
            local mover = (seat and seat:FindFirstAncestorOfClass("Model")) or myChar
            local offset = mover == myChar and 4 or 9
            pcall(function() mover:PivotTo(targetRoot.CFrame * CFrame.new(0, 0, offset)) end)
        else
            mirrorFollowing = false
            if mirrorButton then mirrorButton.Text = "PERSECUCIÓN ESPEJO: OFF"; mirrorButton.BackgroundColor3 = Color3.fromRGB(55, 105, 145) end
            notify("Persecución espejo pausada: personaje no disponible")
        end
    end
    if following then
        local targetChar = selected and selected.Character
        local targetRoot = targetChar and targetChar:FindFirstChild("HumanoidRootPart")
        local myChar = LocalPlayer.Character
        local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
        if targetRoot and myRoot then
            orbitAngle = (orbitAngle + dt * 7.5) % (math.pi * 2)
            local seat = findMyVehicleSeat()
            local vehicle = seat and seat:FindFirstAncestorOfClass("Model")
            local center = targetRoot.Position
            local radius = vehicle and 11 or 7
            local height = vehicle and 2.5 or 1.5
            local orbitPos = center + Vector3.new(math.cos(orbitAngle) * radius, height, math.sin(orbitAngle) * radius)
            local mover = vehicle or myChar
            local face = CFrame.lookAt(orbitPos, center)
            pcall(function() mover:PivotTo(face) end)
        else
            stopFollowing("Órbita pausada: personaje no disponible")
            if followButton then
                followButton.Text = "ÓRBITA LOCA: OFF"
                followButton.BackgroundColor3 = Color3.fromRGB(115, 70, 155)
            end
        end
    end

    if #portalPair == 2 and os.clock() >= portalCooldown then
        local character = LocalPlayer.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        local root = character and character:FindFirstChild("HumanoidRootPart")
        local seat = humanoid and findMyVehicleSeat()
        local vehicle = seat and seat:FindFirstAncestorOfClass("Model")
        local traveller = vehicle or character
        local boundsCF, boundsSize
        if vehicle then
            local ok, cf, size = pcall(function() return vehicle:GetBoundingBox() end)
            if ok then boundsCF, boundsSize = cf, size end
        elseif root then
            boundsCF, boundsSize = root.CFrame, Vector3.new(2, 5, 2)
        end

        if traveller and boundsCF and boundsSize then
            for i = 1, 2 do
                local entry = portalPair[i]
                local exitPortal = portalPair[i == 1 and 2 or 1]
                local offset = boundsCF.Position - entry.position
                local depth = offset:Dot(entry.normal)
                local planar = offset - entry.normal * depth
                local projectedHalfWidth = 0.5 * (
                    boundsSize.X * math.abs(boundsCF.RightVector:Dot(entry.right)) +
                    boundsSize.Y * math.abs(boundsCF.UpVector:Dot(entry.right)) +
                    boundsSize.Z * math.abs(boundsCF.LookVector:Dot(entry.right))
                )
                local projectedHalfHeight = 0.5 * (
                    boundsSize.X * math.abs(boundsCF.RightVector:Dot(entry.up)) +
                    boundsSize.Y * math.abs(boundsCF.UpVector:Dot(entry.up)) +
                    boundsSize.Z * math.abs(boundsCF.LookVector:Dot(entry.up))
                )
                local projectedHalfDepth = 0.5 * (
                    boundsSize.X * math.abs(boundsCF.RightVector:Dot(entry.normal)) +
                    boundsSize.Y * math.abs(boundsCF.UpVector:Dot(entry.normal)) +
                    boundsSize.Z * math.abs(boundsCF.LookVector:Dot(entry.normal))
                )
                local fitsPortal = planar.Magnitude + math.max(projectedHalfWidth, projectedHalfHeight) < 4.35
                local nearPlane = math.abs(depth) < math.max(1.5, projectedHalfDepth + 0.5)

                if fitsPortal and nearPlane then
                    local entryFrame = CFrame.fromMatrix(entry.position, entry.right, entry.up, entry.normal)
                    local exitFrame = CFrame.fromMatrix(exitPortal.position, exitPortal.right, exitPortal.up, exitPortal.normal)
                    local transfer = CFrame.new(exitPortal.normal * 5) * exitFrame * CFrame.Angles(0, math.pi, 0) * entryFrame:Inverse()
                    local destinationPivot = transfer * traveller:GetPivot()
                    pcall(function() traveller:PivotTo(destinationPivot) end)

                    if vehicle then
                        for _, part in ipairs(vehicle:GetDescendants()) do
                            if part:IsA("BasePart") then
                                pcall(function()
                                    part.AssemblyLinearVelocity = Vector3.zero
                                    part.AssemblyAngularVelocity = Vector3.zero
                                end)
                            end
                        end
                        notify("Vehículo enviado al otro portal; pasajeros pueden viajar con él si el juego replica el asiento.")
                    elseif root then
                        root.AssemblyLinearVelocity = Vector3.zero
                        root.AssemblyAngularVelocity = Vector3.zero
                        notify("Has cruzado al otro portal.")
                    end
                    portalCooldown = os.clock() + 1.4
                    break
                end
            end
        end
    end
    smooth += (dt - smooth) * 0.15
    elapsed += dt
    if elapsed >= 0.3 then
        fps.Text = "FPS: " .. math.floor(1 / smooth + 0.5) .. "  |  Frame: " .. math.floor(smooth * 1000 + 0.5) .. " ms"
        local pingText = "--"
        pcall(function()
            local item = game:GetService("Stats").Network.ServerStatsItem["Data Ping"]
            pingText = tostring(math.floor(item:GetValue() + 0.5))
        end)
        local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        local stateText = hum and (math.floor(hum.Health) .. " HP / " .. hum:GetState().Name) or "Sin personaje"
        networkStatus.Text = "PING: " .. pingText .. " ms  |  " .. stateText
        elapsed = 0
    end
end)

local function cleanup()
    if not alive then return end
    alive = false
    following = false
    if freeCamera then stopFreeCamera() end
    if flightEnabled then stopFlight() end
    spinningVehicle = nil
    spinRemaining = 0
    clearPortals()
    if portalGun then portalGun:Destroy(); portalGun = nil end
    turboEnabled = false
    restoreTurboSeat(turboSeat)
    turboSeat = nil
    stopDriving()
    local cam = Workspace.CurrentCamera
    local myHum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    if cam and myHum then cam.CameraSubject = myHum end
    for _, c in ipairs(connections) do pcall(function() c:Disconnect() end) end
    clearHighlight()
    for _, restore in ipairs(optimizerRestorers) do pcall(restore) end
    for obj, props in pairs(saved) do
        if obj and obj.Parent then
            for prop, value in pairs(props) do pcall(function() obj[prop] = value end) end
        end
    end
    if gui then gui:Destroy() end
end
button("CERRAR / RESTAURAR", 0, Color3.fromRGB(130, 45, 55), cleanup).Visible = false
_G.BROOKHAVEN_HUB_STOP = cleanup
print("[BROOKHAVEN HUB] v7.1 cargado. STOP: _G.BROOKHAVEN_HUB_STOP()")
