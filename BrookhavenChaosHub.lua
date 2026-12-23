-- BROOKHAVEN PRIME KAL-EL v8.7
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
gui.Name = "BrookhavenPrimeKalEl"
gui.ResetOnSpawn = false
gui.DisplayOrder = 10000
gui.Parent = PlayerGui

local main = Instance.new("Frame")
main.Size = UDim2.new(0.72, 0, 0.84, 0)
main.Position = UDim2.new(0.14, 0, 0.08, 0)
main.BackgroundColor3 = Color3.fromRGB(13, 15, 22)
main.BorderSizePixel = 0
main.Active = true
main.Parent = gui
Instance.new("UICorner", main).CornerRadius = UDim.new(0, 12)
local border = Instance.new("UIStroke", main)
border.Color = Color3.fromRGB(205, 174, 105)
border.Thickness = 2
local mainGradient = Instance.new("UIGradient", main)
mainGradient.Color = ColorSequence.new({ColorSequenceKeypoint.new(0, Color3.fromRGB(27, 27, 29)), ColorSequenceKeypoint.new(1, Color3.fromRGB(5, 5, 6))})
mainGradient.Rotation = 35

-- Transparencia ajustable del fondo; los textos y botones conservan su opacidad.
local panelTransparencyLevels = {0.18, 0.28, 0.40}
local panelTransparencyIndex = 2
main.BackgroundTransparency = panelTransparencyLevels[panelTransparencyIndex]

local transparencyButton = Instance.new("TextButton")
transparencyButton.Size = UDim2.fromOffset(30, 26)
transparencyButton.Position = UDim2.new(1, -76, 0, 7)
transparencyButton.Text = "◐"
transparencyButton.TextColor3 = Color3.new(1, 1, 1)
transparencyButton.BackgroundColor3 = Color3.fromRGB(55, 56, 68)
transparencyButton.Font = Enum.Font.GothamBold
transparencyButton.TextSize = 16
transparencyButton.Parent = main
Instance.new("UICorner", transparencyButton).CornerRadius = UDim.new(0, 6)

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

local title = label("BROOKHAVEN PRIME KAL-EL  •  v8.7", 7, 28, 16)
title.Size = UDim2.new(1, -112, 0, 28)
title.Active = true
title.TextColor3 = Color3.fromRGB(230, 204, 145)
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
conn(transparencyButton.Activated, function()
    panelTransparencyIndex = panelTransparencyIndex % #panelTransparencyLevels + 1
    main.BackgroundTransparency = panelTransparencyLevels[panelTransparencyIndex]
    local percent = math.floor((1 - panelTransparencyLevels[panelTransparencyIndex]) * 100 + 0.5)
    notify("Fondo del panel: " .. percent .. "% opaco")
end)

content = Instance.new("ScrollingFrame")
content.Name = "HubContent"
content.Position = UDim2.fromOffset(0, 40)
content.Size = UDim2.new(1, 0, 1, -40)
content.BackgroundTransparency = 1
content.BorderSizePixel = 0
content.ScrollBarThickness = 5
content.ScrollBarImageColor3 = Color3.fromRGB(165, 105, 235)
content.ScrollingDirection = Enum.ScrollingDirection.Y
content.CanvasSize = UDim2.fromOffset(0, 1445)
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
    outline.Color = Color3.fromRGB(190, 165, 110)
    outline.Transparency = 0.62
    outline.Thickness = 1
    local gradient = Instance.new("UIGradient", b)
    gradient.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, color:Lerp(Color3.fromRGB(255,255,255), 0.06)),
        ColorSequenceKeypoint.new(1, color:Lerp(Color3.fromRGB(0,0,0), 0.32))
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

local escapeCooldown = 0
local escapeButton
local function chooseRandomSafeSpot()
    local candidates = {}
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("BasePart") and obj.Anchored and obj.CanCollide
            and obj.Size.X >= 14 and obj.Size.Z >= 14 and obj.Size.Y <= 8 then
            local model = obj:FindFirstAncestorOfClass("Model")
            if not (model and model:FindFirstChildOfClass("Humanoid")) then
                table.insert(candidates, obj)
            end
        end
    end
    if #candidates == 0 then return nil end
    for attempt = 1, math.min(90, #candidates * 2) do
        local part = candidates[math.random(1, #candidates)]
        if part and part.Parent then
            local localX = (math.random() - 0.5) * part.Size.X * 0.62
            local localZ = (math.random() - 0.5) * part.Size.Z * 0.62
            local point = part.CFrame:PointToWorldSpace(Vector3.new(localX, part.Size.Y / 2 + 4, localZ))
            local clear = true
            for _, player in ipairs(Players:GetPlayers()) do
                if player ~= LocalPlayer then
                    local otherRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
                    if otherRoot and (otherRoot.Position - point).Magnitude < 24 then
                        clear = false
                        break
                    end
                end
            end
            if clear then return point end
        end
    end
    return nil
end

escapeButton = button("ESCAPE ALEATORIO: IR A ZONA SEGURA", 321, Color3.fromRGB(105, 82, 38), function()
    if os.clock() - escapeCooldown < 2.5 then
        notify("Espera un momento antes de volver a escapar")
        return
    end
    local character = LocalPlayer.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if not character or not humanoid or not root or humanoid.Health <= 0 then
        notify("Tu personaje no está disponible")
        return
    end
    escapeCooldown = os.clock()
    local destination = chooseRandomSafeSpot()
    if not destination then
        notify("No encontré una superficie amplia y segura en esta zona")
        return
    end
    local seat = findMyVehicleSeat()
    local vehicle = seat and seat:FindFirstAncestorOfClass("Model")
    if vehicle then
        local pivot = vehicle:GetPivot()
        pcall(function()
            vehicle:PivotTo(CFrame.new(destination + Vector3.new(0, 3, 0)) * pivot.Rotation)
            for _, item in ipairs(vehicle:GetDescendants()) do
                if item:IsA("BasePart") then
                    item.AssemblyLinearVelocity = Vector3.zero
                    item.AssemblyAngularVelocity = Vector3.zero
                end
            end
        end)
        notify("Escape ejecutado con tu vehículo; la replicación depende del servidor")
    else
        local pivot = character:GetPivot()
        character:PivotTo(CFrame.new(destination) * pivot.Rotation)
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
        notify("Te moviste a una zona aleatoria del mapa")
    end
end)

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
local renderPreset = 0
local renderLevels = {
    {quality = Enum.QualityLevel.Level01, label = "BAJA"},
    {quality = Enum.QualityLevel.Level05, label = "MEDIA"},
    {quality = Enum.QualityLevel.Level10, label = "ALTA"}
}
local qualityButton = button("RENDER / CALIDAD: ACTUAL", 983, Color3.fromRGB(95, 78, 42), function()
    if qualityOriginal == nil then
        pcall(function()
            qualityOriginal = settings().Rendering.QualityLevel
            meshDetailOriginal = settings().Rendering.MeshPartDetailLevel
        end)
    end
    renderPreset = (renderPreset % #renderLevels) + 1
    local preset = renderLevels[renderPreset]
    local ok = pcall(function()
        settings().Rendering.QualityLevel = preset.quality
        if renderPreset == 1 then
            settings().Rendering.MeshPartDetailLevel = Enum.MeshPartDetailLevel.Level01
        elseif meshDetailOriginal ~= nil then
            settings().Rendering.MeshPartDetailLevel = meshDetailOriginal
        end
    end)
    qualityButton.Text = "RENDER / CALIDAD: " .. preset.label
    qualityButton.BackgroundColor3 = renderPreset == 1 and Color3.fromRGB(55, 105, 75) or Color3.fromRGB(95, 78, 42)
    notify(ok and ("Perfil gráfico " .. preset.label .. " solicitado; no cambia la resolución real") or "Roblox no permitió modificar el nivel gráfico")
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


-- VUELO VEHICULAR FÍSICO: aplica fuerzas al conjunto del vehículo, no lo teletransporta.
local vehicleFlight = false
local vehicleFlightSpeed = 90
local vehicleFlightMinSpeed, vehicleFlightMaxSpeed, vehicleFlightStep = 20, 300, 10
local vehicleFlightControls = {Forward=false, Back=false, Left=false, Right=false, Up=false, Down=false}
local vehicleFlightRoot, vehicleFlightVelocity, vehicleFlightGyro, vehicleFlightModel
local vehicleFlightYaw = 0
local vehicleFlightButton, vehicleSpeedLabel
local function stopVehicleFlight(message)
    vehicleFlight = false
    if vehicleFlightVelocity then pcall(function() vehicleFlightVelocity:Destroy() end) end
    if vehicleFlightGyro then pcall(function() vehicleFlightGyro:Destroy() end) end
    vehicleFlightVelocity, vehicleFlightGyro = nil, nil
    vehicleFlightRoot, vehicleFlightModel = nil, nil
    for key in pairs(vehicleFlightControls) do vehicleFlightControls[key] = false end
    if vehicleFlightButton then
        vehicleFlightButton.Text = "VUELO VEHICULAR FÍSICO: OFF"
        vehicleFlightButton.BackgroundColor3 = Color3.fromRGB(35, 105, 155)
    end
    if message then notify(message) end
end

vehicleFlightButton = button("VUELO VEHICULAR FÍSICO: OFF", 1195, Color3.fromRGB(35, 105, 155), function()
    if vehicleFlight then
        stopVehicleFlight("Vuelo vehicular detenido; fuerzas retiradas")
        return
    end
    local seat = findMyVehicleSeat()
    local vehicle = seat and seat:FindFirstAncestorOfClass("Model")
    local root = seat and (seat.AssemblyRootPart or seat)
    if not seat or not vehicle or not root then
        notify("Súbete al asiento del conductor primero")
        return
    end
    if root.Anchored then
        notify("Este vehículo está anclado y no puede recibir fuerzas de vuelo")
        return
    end
    local ok, err = pcall(function()
        vehicleFlightVelocity = Instance.new("BodyVelocity")
        vehicleFlightVelocity.Name = "BrookhavenPrimeVehicleFlightVelocity"
        vehicleFlightVelocity.MaxForce = Vector3.new(1e9, 1e9, 1e9)
        vehicleFlightVelocity.P = 50000
        vehicleFlightVelocity.Velocity = Vector3.zero
        vehicleFlightVelocity.Parent = root

        vehicleFlightGyro = Instance.new("BodyGyro")
        vehicleFlightGyro.Name = "BrookhavenPrimeVehicleFlightGyro"
        vehicleFlightGyro.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
        vehicleFlightGyro.P = 50000
        vehicleFlightGyro.D = 1800
        vehicleFlightGyro.CFrame = root.CFrame
        vehicleFlightGyro.Parent = root
    end)
    if not ok then
        if vehicleFlightVelocity then pcall(function() vehicleFlightVelocity:Destroy() end) end
        if vehicleFlightGyro then pcall(function() vehicleFlightGyro:Destroy() end) end
        vehicleFlightVelocity, vehicleFlightGyro = nil, nil
        notify("No se pudieron aplicar las fuerzas al vehículo: " .. tostring(err))
        return
    end
    local look = root.CFrame.LookVector
    vehicleFlightYaw = math.atan2(-look.X, -look.Z)
    vehicleFlightRoot, vehicleFlightModel = root, vehicle
    vehicleFlight = true
    vehicleFlightButton.Text = "VUELO VEHICULAR FÍSICO: ON"
    vehicleFlightButton.BackgroundColor3 = Color3.fromRGB(35, 155, 115)
    notify("Fuerzas de vuelo activadas en el coche. Usa los controles de abajo.")
end)

vehicleSpeedLabel = label("VELOCIDAD DE VUELO: " .. vehicleFlightSpeed, 1230, 22, 12)
vehicleSpeedLabel.TextColor3 = Color3.fromRGB(255, 220, 130)
local function vehicleSpeedButton(text, x, change)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0.5, -15, 0, 27)
    b.Position = UDim2.fromOffset(x, 1255)
    b.BackgroundColor3 = Color3.fromRGB(105, 78, 38)
    b.TextColor3 = Color3.new(1, 1, 1)
    b.Text = text
    b.Font = Enum.Font.GothamBold
    b.TextSize = 12
    b.Parent = content
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)
    conn(b.Activated, function()
        vehicleFlightSpeed = math.clamp(vehicleFlightSpeed + change, vehicleFlightMinSpeed, vehicleFlightMaxSpeed)
        vehicleSpeedLabel.Text = "VELOCIDAD DE VUELO: " .. vehicleFlightSpeed
        notify("Velocidad aérea ajustada a " .. vehicleFlightSpeed)
    end)
end
vehicleSpeedButton("− MÁS LENTO", 10, -vehicleFlightStep)
vehicleSpeedButton("+ MÁS RÁPIDO", 10 + (main.AbsoluteSize.X / 2) - 15, vehicleFlightStep)

local function vehicleFlightMoveButton(text, x, y, key)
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
    vehicleFlightControls[key] = false
    conn(b.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
            vehicleFlightControls[key] = true
        end
    end)
    conn(b.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
            vehicleFlightControls[key] = false
        end
    end)
end
vehicleFlightMoveButton("↑ ACELERAR / AVANZAR", 10, 1290, "Forward")
vehicleFlightMoveButton("↓ RETROCEDER", 10 + (main.AbsoluteSize.X / 2) - 15, 1290, "Back")
vehicleFlightMoveButton("↶ GIRAR IZQUIERDA", 10, 1324, "Left")
vehicleFlightMoveButton("GIRAR DERECHA ↷", 10 + (main.AbsoluteSize.X / 2) - 15, 1324, "Right")
vehicleFlightMoveButton("SUBIR", 10, 1358, "Up")
vehicleFlightMoveButton("BAJAR", 10 + (main.AbsoluteSize.X / 2) - 15, 1358, "Down")

-- Se eliminó el botón gráfico duplicado que se superponía con los controles de cámara.

-- Compact panel with a native touch-scroll area for all controls.
main.Size = UDim2.new(0.72, 0, 0.84, 0)
main.Position = UDim2.new(0.14, 0, 0.08, 0)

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
    main.Size = minimized and UDim2.new(0.72, 0, 0, 42) or UDim2.new(0.72, 0, 0.84, 0)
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
    if vehicleFlight then
        local seat = findMyVehicleSeat()
        local currentRoot = seat and (seat.AssemblyRootPart or seat)
        if not seat or not currentRoot or currentRoot ~= vehicleFlightRoot
            or not vehicleFlightModel or not vehicleFlightModel.Parent
            or not vehicleFlightVelocity or not vehicleFlightGyro then
            stopVehicleFlight("Vuelo detenido: el asiento o el conjunto del coche cambió")
        else
            -- La fuerza mantiene el coche suspendido incluso sin pulsar controles.
            local turnRate = math.rad(105) * math.min(dt, 0.05)
            if vehicleFlightControls.Left then vehicleFlightYaw += turnRate end
            if vehicleFlightControls.Right then vehicleFlightYaw -= turnRate end

            local forward = Vector3.new(-math.sin(vehicleFlightYaw), 0, -math.cos(vehicleFlightYaw))
            local move = Vector3.zero
            if vehicleFlightControls.Forward then move += forward end
            if vehicleFlightControls.Back then move -= forward end
            if vehicleFlightControls.Up then move += Vector3.new(0, 1, 0) end
            if vehicleFlightControls.Down then move -= Vector3.new(0, 1, 0) end

            local targetVelocity = move.Magnitude > 0 and move.Unit * vehicleFlightSpeed or Vector3.zero
            vehicleFlightVelocity.Velocity = targetVelocity
            vehicleFlightGyro.CFrame = CFrame.new(vehicleFlightRoot.Position) * CFrame.Angles(0, vehicleFlightYaw, 0)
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
    if vehicleFlight then stopVehicleFlight() end
    spinningVehicle = nil
    spinRemaining = 0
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
print("[BROOKHAVEN PRIME KAL-EL] v8.7 cargado. STOP: _G.BROOKHAVEN_HUB_STOP()")
