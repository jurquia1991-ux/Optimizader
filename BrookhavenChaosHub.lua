-- BROOKHAVEN PRIME KAL-EL v8.9.6
-- Vehicle systems use physical forces and require local network ownership
-- for movement to replicate to other players. Server authority can still reject it.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local PathfindingService = game:GetService("PathfindingService")
local UIS = game:GetService("UserInputService")
-- Espera a que Roblox termine de cargar el cliente antes de crear la interfaz.
if not game:IsLoaded() then
    game.Loaded:Wait()
end
local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    task.wait(0.1)
    LocalPlayer = Players.LocalPlayer
end
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui", 15)
if not PlayerGui then
    warn("[BROOKHAVEN PRIME KAL-EL] No se encontró PlayerGui; ejecuta el script dentro de una partida.")
    return
end

-- Evita duplicados al volver a ejecutar el loader.
for _, guiName in ipairs({"BrookhavenChaosHub", "BrookhavenPrimeKalEl"}) do
    local old = PlayerGui:FindFirstChild(guiName)
    if old then old:Destroy() end
end

local State = { alive = true, minimized = false, lastDrivenVehicle = nil }
local notify
local stopDriving
local selected, highlight = nil, nil
State.following = false
State.orbitAngle = 0
State.followButton = nil
State.drivingMode = nil -- "goto" or "escort"
local vehicleFlight, stopVehicleFlight -- forward declarations used by the autopilot
State.spinningVehicle = nil
State.spinRemaining = 0
State.spinButton = nil
State.spectating = false
State.savedCameraSubject = nil
State.freeCamera = false
State.freeCameraPosition, State.freeCameraYaw, State.freeCameraPitch = nil, nil, nil
State.freeCameraButtons = {}
State.freeCameraTouch, State.freeCameraLastTouch = nil, nil
State.savedCameraType, State.savedCameraFov = nil, nil
State.savedQualityLevel = nil
State.optimizerRestorers = {}
local FOLLOW_OFFSET = CFrame.new(0, 0, 4)
local saved = setmetatable({}, {__mode = "k"})
State.effectsOn, State.cullOn = false, false
local connections = {}
local playerButtonConnections = {}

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

local title = label("BROOKHAVEN PRIME KAL-EL  •  v8.9.6", 7, 28, 16)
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
content.CanvasSize = UDim2.fromOffset(0, 1740)
content.Active = true
content.Parent = main

local fps = label("FPS: --  |  Frame: -- ms", 40, 22, 12)
fps.TextColor3 = Color3.fromRGB(120, 255, 170)
local networkStatus = label("PING: -- ms  |  PERSONAJE: --", 62, 22, 11)
networkStatus.TextColor3 = Color3.fromRGB(150, 210, 255)
local section = label("JUGADORES / JUGADOR", 84, 18, 12)
section.TextColor3 = Color3.fromRGB(105, 210, 255)

local selectedText = label("Objetivo: ninguno", 103, 15, 12)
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
    State.following = false
    if message then selectedText.Text = message end
end

local function selectPlayer(p)
    if p == LocalPlayer then return end
    if State.following then
        stopFollowing("Seguimiento detenido: cambiaste de objetivo")
        if State.followButton then
            State.followButton.Text = "ÓRBITA LOCA: OFF"
            State.followButton.BackgroundColor3 = Color3.fromRGB(115, 70, 155)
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
    for _, c in ipairs(playerButtonConnections) do pcall(function() c:Disconnect() end) end
    table.clear(playerButtonConnections)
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
            table.insert(playerButtonConnections, b.Activated:Connect(function() selectPlayer(p) end))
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
        if State.followButton then State.followButton.Text = "PEGARME AL JUGADOR: OFF"; State.followButton.BackgroundColor3 = Color3.fromRGB(115, 70, 155) end
        if State.drivingMode then stopDriving("Piloto automático cancelado: el objetivo salió del servidor") end
        if State.spectating then
            local cam = Workspace.CurrentCamera
            local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
            if cam and hum then cam.CameraSubject = hum end
            State.spectating = false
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

notify = function(text)
    if selectedText and selectedText.Parent then selectedText.Text = tostring(text) end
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

State.followButton = button("ÓRBITA LOCA: OFF", 286, Color3.fromRGB(115, 70, 155), function()
    if State.following then
        stopFollowing("Seguimiento desactivado")
        State.followButton.Text = "PEGARME AL JUGADOR: OFF"
        State.followButton.BackgroundColor3 = Color3.fromRGB(115, 70, 155)
        return
    end
    if not selected or not selected.Parent then notify("Selecciona primero un jugador"); return end
    if not selected.Character or not selected.Character:FindFirstChild("HumanoidRootPart") then
        notify("El objetivo no tiene personaje disponible"); return
    end
    if State.drivingMode then stopDriving("Modo de conducción detenido para iniciar órbita") end
    State.following = true
    State.orbitAngle = 0
    State.followButton.Text = "DETENER ÓRBITA"
    State.followButton.BackgroundColor3 = Color3.fromRGB(175, 65, 75)
    notify("Siguiendo a " .. selected.DisplayName)
end)

State.jumpBoostEnabled = false
State.jumpBoostHumanoid, State.jumpBoostOriginal = nil, nil
State.jumpBoostButton = nil
local function restoreJumpBoost()
    if State.jumpBoostHumanoid and State.jumpBoostHumanoid.Parent and State.jumpBoostOriginal then
        pcall(function()
            State.jumpBoostHumanoid.JumpPower = State.jumpBoostOriginal.JumpPower
            State.jumpBoostHumanoid.JumpHeight = State.jumpBoostOriginal.JumpHeight
        end)
    end
    State.jumpBoostHumanoid, State.jumpBoostOriginal = nil, nil
end
local function applyJumpBoostTo(hum)
    if not hum then return false end
    if State.jumpBoostHumanoid ~= hum then
        restoreJumpBoost()
        State.jumpBoostHumanoid = hum
        State.jumpBoostOriginal = {JumpPower = hum.JumpPower, JumpHeight = hum.JumpHeight}
    end
    local ok = pcall(function()
        if hum.UseJumpPower then hum.JumpPower = 75 else hum.JumpHeight = 12 end
        hum.Jump = true
    end)
    return ok
end
local function setJumpBoostEnabled(enabled)
    if enabled then
        local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if not hum then notify("Personaje no disponible"); return false end
        State.jumpBoostEnabled = true
        applyJumpBoostTo(hum)
    else
        State.jumpBoostEnabled = false
        restoreJumpBoost()
    end
    if State.jumpBoostButton then
        State.jumpBoostButton.Text = "SALTO POTENCIADO: " .. (State.jumpBoostEnabled and "ON" or "OFF")
        State.jumpBoostButton.BackgroundColor3 = State.jumpBoostEnabled and Color3.fromRGB(45, 145, 105) or Color3.fromRGB(35, 125, 95)
    end
    notify(State.jumpBoostEnabled and "Salto potenciado activado" or "Salto original restaurado")
    return true
end
State.jumpBoostButton = button("SALTO POTENCIADO: OFF", 356, Color3.fromRGB(35, 125, 95), function()
    setJumpBoostEnabled(not State.jumpBoostEnabled)
end)

State.cameraButton, State.freeCameraButton, State.autoDriveButton, State.escortButton = nil, nil, nil, nil
State.cameraButton = button("CÁMARA ESPÍA: OFF", 391, Color3.fromRGB(85, 75, 135), function()
    if State.spectating then
        local cam = Workspace.CurrentCamera
        local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if cam and hum then cam.CameraSubject = hum end
        State.spectating = false
        State.cameraButton.Text = "CÁMARA ESPÍA: OFF"
        notify("Cámara devuelta a tu personaje")
        return
    end
    if not selected then notify("Selecciona primero un jugador"); return end
    local targetHum = selected.Character and selected.Character:FindFirstChildOfClass("Humanoid")
    local cam = Workspace.CurrentCamera
    if not cam or not targetHum then notify("El objetivo no tiene cámara disponible"); return end
    State.savedCameraSubject = cam.CameraSubject
    cam.CameraSubject = targetHum
    State.spectating = true
    State.cameraButton.Text = "VOLVER A MI CÁMARA"
    notify("Observando a " .. selected.DisplayName .. " (solo local)")
end)


local function stopFreeCamera()
    if not State.freeCamera then return end
    State.freeCamera = false
    local cam = Workspace.CurrentCamera
    if cam then
        cam.CameraType = State.savedCameraType or Enum.CameraType.Custom
        local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        cam.CameraSubject = hum or State.savedCameraSubject
        if State.savedCameraFov then cam.FieldOfView = State.savedCameraFov end
    end
    for key in pairs(State.freeCameraButtons) do State.freeCameraButtons[key] = false end
    if State.freeCameraButton then
        State.freeCameraButton.Text = "CÁMARA LIBRE: OFF"
        State.freeCameraButton.BackgroundColor3 = Color3.fromRGB(85, 75, 135)
    end
    notify("Cámara devuelta a tu personaje")
end

State.freeCameraButton = button("CÁMARA LIBRE: OFF", 560, Color3.fromRGB(85, 75, 135), function()
    if State.freeCamera then stopFreeCamera(); return end
    local cam = Workspace.CurrentCamera
    if not cam then notify("Cámara no disponible"); return end
    State.savedCameraType = cam.CameraType
    State.savedCameraSubject = cam.CameraSubject
    State.savedCameraFov = cam.FieldOfView
    local look = cam.CFrame.LookVector
    State.freeCameraYaw = math.atan2(-look.X, -look.Z)
    State.freeCameraPitch = math.asin(math.clamp(look.Y, -0.98, 0.98))
    State.freeCameraPosition = cam.CFrame.Position
    State.freeCamera = true
    cam.CameraType = Enum.CameraType.Scriptable
    State.freeCameraButton.Text = "CÁMARA LIBRE: ON"
    State.freeCameraButton.BackgroundColor3 = Color3.fromRGB(45, 135, 100)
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
    State.freeCameraButtons[key] = false
    conn(b.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
            State.freeCameraButtons[key] = true
        end
    end)
    conn(b.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
            State.freeCameraButtons[key] = false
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
    if key then State.freeCameraButtons[key] = true end
end)
conn(UIS.InputEnded, function(input)
    local map = { [Enum.KeyCode.W] = "Forward", [Enum.KeyCode.S] = "Back",
        [Enum.KeyCode.A] = "Left", [Enum.KeyCode.D] = "Right",
        [Enum.KeyCode.E] = "Up", [Enum.KeyCode.Q] = "Down" }
    local key = map[input.KeyCode]
    if key then State.freeCameraButtons[key] = false end
    if input == State.freeCameraTouch then State.freeCameraTouch, State.freeCameraLastTouch = nil, nil end
end)
conn(UIS.InputBegan, function(input)
    if not State.freeCamera or input.UserInputType ~= Enum.UserInputType.Touch then return end
    local p = input.Position
    local topLeft, size = main.AbsolutePosition, main.AbsoluteSize
    local inside = p.X >= topLeft.X and p.X <= topLeft.X + size.X and p.Y >= topLeft.Y and p.Y <= topLeft.Y + size.Y
    if not inside then State.freeCameraTouch, State.freeCameraLastTouch = input, p end
end)
conn(UIS.InputChanged, function(input)
    if not State.freeCamera then return end
    if input.UserInputType == Enum.UserInputType.Touch and input == State.freeCameraTouch then
        local p = input.Position
        if State.freeCameraLastTouch then
            local d = p - State.freeCameraLastTouch
            State.freeCameraYaw -= d.X * 0.004
            State.freeCameraPitch = math.clamp(State.freeCameraPitch - d.Y * 0.004, -1.45, 1.45)
        end
        State.freeCameraLastTouch = p
    elseif input.UserInputType == Enum.UserInputType.MouseMovement and UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
        local d = UIS:GetMouseDelta()
        State.freeCameraYaw -= d.X * 0.003
        State.freeCameraPitch = math.clamp(State.freeCameraPitch - d.Y * 0.003, -1.45, 1.45)
    end
end)

local function findMyVehicleSeat()
    local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    if not hum then return nil end
    local seat = hum.SeatPart
    if seat and seat:IsA("VehicleSeat") and seat.Occupant == hum then
        local vehicle = seat:FindFirstAncestorOfClass("Model")
        if vehicle then State.lastDrivenVehicle = vehicle end
        return seat
    end
    return nil
end

local function hasLocalNetworkOwnership(root, allowDriverFallback, allowReceiveAgeFallback)
    if not root or not root.Parent then
        return false, "No se encontró el conjunto físico del vehículo"
    end
    local ok, owner = pcall(function()
        return root:GetNetworkOwner()
    end)
    if not ok then
        if allowDriverFallback then
            local localSeat = findMyVehicleSeat()
            if localSeat and (localSeat.AssemblyRootPart or localSeat) == root then
                return true
            end
        end
        if allowReceiveAgeFallback and not root.Anchored then
            local ageOk, age = pcall(function() return root.ReceiveAge end)
            -- ReceiveAge is only a heuristic on the client, not proof of ownership.
            if ageOk and type(age) == "number" and age <= 0.08 then
                return true
            end
        end
        return false, "No se pudo confirmar la simulación local del vehículo"
    end
    if owner ~= LocalPlayer then
        return false, "Tu cliente no tiene la propiedad de red; el servidor controla este vehículo"
    end
    return true
end

State.escapeCooldown = 0
State.escapeButton = nil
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

State.escapeButton = button("ESCAPE ALEATORIO: IR A ZONA SEGURA", 321, Color3.fromRGB(105, 82, 38), function()
    if os.clock() - State.escapeCooldown < 2.5 then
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
    State.escapeCooldown = os.clock()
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

local autoDriveVelocity, autoDriveGyro, autoDriveRoot, autoDriveModel
local drivingPath, drivingWaypointIndex = nil, 1
local drivingPathBusy, drivingRequestToken = false, 0
local drivingLastGoal, drivingNextRepath = nil, 0

local function resetDrivingButtons()
    if State.autoDriveButton then
        State.autoDriveButton.Text = "CONDUCCIÓN AUTÓNOMA CON RUTA"
        State.autoDriveButton.BackgroundColor3 = Color3.fromRGB(45, 105, 150)
    end
    if State.escortButton then
        State.escortButton.Text = "MODO ESCOLTA EN VEHÍCULO: OFF"
        State.escortButton.BackgroundColor3 = Color3.fromRGB(45, 105, 150)
    end
end

stopDriving = function(message)
    State.drivingMode = nil
    drivingRequestToken += 1
    drivingPathBusy = false
    drivingPath, drivingWaypointIndex, drivingLastGoal = nil, 1, nil
    if autoDriveVelocity then pcall(function() autoDriveVelocity:Destroy() end) end
    if autoDriveGyro then pcall(function() autoDriveGyro:Destroy() end) end
    autoDriveVelocity, autoDriveGyro, autoDriveRoot, autoDriveModel = nil, nil, nil, nil
    local seat = findMyVehicleSeat()
    if seat then pcall(function() seat.ThrottleFloat = 0; seat.SteerFloat = 0 end) end
    resetDrivingButtons()
    if message then notify(message) end
end

local function getDrivingGoal()
    local targetRoot = selected and selected.Character and selected.Character:FindFirstChild("HumanoidRootPart")
    if not targetRoot then return nil end
    if State.drivingMode == "escort" then
        return (targetRoot.CFrame * CFrame.new(0, 0, 20)).Position
    end
    return targetRoot.Position
end

local function requestDrivingPath()
    if not State.drivingMode or drivingPathBusy then return end
    local seat = findMyVehicleSeat()
    local vehicle = seat and seat:FindFirstAncestorOfClass("Model")
    local root = seat and (seat.AssemblyRootPart or seat)
    local goal = getDrivingGoal()
    if not seat or not vehicle or not root or not goal then
        stopDriving("Ruta cancelada: vehículo u objetivo no disponible")
        return
    end
    local extents = Vector3.new(8, 5, 12)
    pcall(function() extents = vehicle:GetExtentsSize() end)
    local radius = math.clamp(math.max(extents.X, extents.Z) * 0.42, 3, 7)
    local params = {
        AgentRadius = radius,
        AgentHeight = math.clamp(extents.Y, 4, 9),
        AgentCanJump = false,
        AgentCanClimb = true,
        WaypointSpacing = 10
    }
    drivingPathBusy = true
    drivingRequestToken += 1
    local token = drivingRequestToken
    drivingLastGoal = goal
    drivingNextRepath = os.clock() + 3.5
    task.spawn(function()
        local path
        local ok = pcall(function()
            path = PathfindingService:CreatePath(params)
            path:ComputeAsync(root.Position, goal)
        end)
        if token ~= drivingRequestToken or not State.drivingMode then return end
        drivingPathBusy = false
        if ok and path and path.Status == Enum.PathStatus.Success then
            drivingPath = path:GetWaypoints()
            drivingWaypointIndex = math.min(2, #drivingPath)
            notify("Ruta física calculada; el coche seguirá los puntos transitables")
        else
            stopDriving("No se encontró una ruta transitable para este vehículo")
        end
    end)
end

local function startDriving(mode)
    if not selected or not selected.Character or not selected.Character:FindFirstChild("HumanoidRootPart") then
        notify("Selecciona primero un jugador con personaje")
        return
    end
    local seat = findMyVehicleSeat()
    local vehicle = seat and seat:FindFirstAncestorOfClass("Model")
    local root = seat and (seat.AssemblyRootPart or seat)
    if not seat or not vehicle or not root then
        notify("Debes estar sentado en el asiento del conductor")
        return
    end
    if root.Anchored then
        notify("El conjunto del coche está anclado")
        return
    end
    local owns, reason = hasLocalNetworkOwnership(root, true)
    if not owns then notify(reason); return end
    if State.drivingMode then stopDriving() end
    if vehicleFlight then stopVehicleFlight("Vuelo detenido para iniciar piloto automático") end
    local ok, err = pcall(function()
        autoDriveVelocity = Instance.new("BodyVelocity")
        autoDriveVelocity.Name = "BrookhavenPrimeAutoDriveVelocity"
        autoDriveVelocity.MaxForce = Vector3.new(1e8, 0, 1e8)
        autoDriveVelocity.P = 26000
        autoDriveVelocity.Velocity = Vector3.zero
        autoDriveVelocity.Parent = root

        autoDriveGyro = Instance.new("BodyGyro")
        autoDriveGyro.Name = "BrookhavenPrimeAutoDriveGyro"
        autoDriveGyro.MaxTorque = Vector3.new(0, 1e8, 0)
        autoDriveGyro.P = 24000
        autoDriveGyro.D = 1800
        autoDriveGyro.CFrame = root.CFrame
        autoDriveGyro.Parent = root
    end)
    if not ok then
        if autoDriveVelocity then pcall(function() autoDriveVelocity:Destroy() end) end
        if autoDriveGyro then pcall(function() autoDriveGyro:Destroy() end) end
        autoDriveVelocity, autoDriveGyro = nil, nil
        notify("No se pudo iniciar el control físico: " .. tostring(err))
        return
    end
    autoDriveRoot, autoDriveModel = root, vehicle
    State.drivingMode = mode
    drivingPath, drivingWaypointIndex = nil, 1
    if mode == "goto" then
        State.autoDriveButton.Text = "DETENER PILOTO AUTOMÁTICO"
        State.autoDriveButton.BackgroundColor3 = Color3.fromRGB(175, 65, 75)
        notify("Calculando ruta hasta " .. selected.DisplayName)
    else
        State.escortButton.Text = "DETENER MODO ESCOLTA"
        State.escortButton.BackgroundColor3 = Color3.fromRGB(175, 65, 75)
        notify("Calculando ruta de escolta detrás de " .. selected.DisplayName)
    end
    requestDrivingPath()
end

State.autoDriveButton = button("CONDUCCIÓN AUTÓNOMA CON RUTA", 426, Color3.fromRGB(45, 105, 150), function()
    if State.drivingMode == "goto" then
        stopDriving("Piloto automático detenido")
    else
        startDriving("goto")
    end
end)

State.escortButton = button("MODO ESCOLTA EN VEHÍCULO: OFF", 461, Color3.fromRGB(45, 105, 150), function()
    if State.drivingMode == "escort" then
        stopDriving("Modo escolta desactivado")
    else
        startDriving("escort")
    end
end)


State.spinButton = button("GIRO 360°: OFF", 496, Color3.fromRGB(150, 85, 45), function()
    if State.spinningVehicle then
        State.spinningVehicle = nil
        State.spinRemaining = 0
        State.spinButton.Text = "GIRO 360°: OFF"
        State.spinButton.BackgroundColor3 = Color3.fromRGB(150, 85, 45)
        notify("Giro cancelado")
        return
    end
    local seat = findMyVehicleSeat()
    local vehicle = seat and seat:FindFirstAncestorOfClass("Model")
    if not vehicle then
        notify("Siéntate primero en tu propio vehículo")
        return
    end
    if State.drivingMode then stopDriving("Conducción detenida para hacer el giro") end
    State.following = false
    if State.followButton then
        State.followButton.Text = "ÓRBITA LOCA: OFF"
        State.followButton.BackgroundColor3 = Color3.fromRGB(115, 70, 155)
    end
    State.spinningVehicle = vehicle
    State.spinRemaining = math.pi * 2
    State.spinButton.Text = "CANCELAR GIRO 360°"
    State.spinButton.BackgroundColor3 = Color3.fromRGB(175, 65, 75)
    notify("¡Giro 360° en curso!")
end)

local effectsButton = button("OPTIMIZADOR: OFF", 530, Color3.fromRGB(45, 105, 80), function()
    State.effectsOn = not State.effectsOn
    for _, obj in ipairs(game:GetDescendants()) do
        if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam")
            or obj:IsA("Fire") or obj:IsA("Smoke") or obj:IsA("Sparkles")
            or obj:IsA("PostEffect") or obj:IsA("Highlight") then
            set(obj, "Enabled", not State.effectsOn)
        elseif obj:IsA("PointLight") or obj:IsA("SpotLight") or obj:IsA("SurfaceLight") then
            set(obj, "Enabled", not State.effectsOn)
            set(obj, "Shadows", false)
        end
    end
    if State.effectsOn then
        set(Lighting, "GlobalShadows", false)
        set(Lighting, "EnvironmentDiffuseScale", 0)
        set(Lighting, "EnvironmentSpecularScale", 0)
        pcall(function()
            if State.savedQualityLevel == nil then State.savedQualityLevel = settings().Rendering.QualityLevel end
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
        if State.savedQualityLevel ~= nil then pcall(function() settings().Rendering.QualityLevel = State.savedQualityLevel end) end
    end
    effectsButton.Text = "OPTIMIZADOR: " .. (State.effectsOn and "ON" or "OFF")
    notify(State.effectsOn and "Optimización local activada" or "Efectos restaurados; calidad manual puede variar")
end)


-- OPTIMIZADOR AVANZADO: toggles locales y reversibles.
local function makePropertyToggle(text, y, color, getObjects, property, enabledValue, disabledValue)
    local active = false
    local originals = setmetatable({}, {__mode = "k"})
    table.insert(State.optimizerRestorers, function()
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
                local targetValue
                if active then
                    targetValue = enabledValue
                else
                    targetValue = originals[obj]
                end
                pcall(function()
                    obj[property] = targetValue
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

State.terrain = Workspace:FindFirstChildOfClass("Terrain")
State.terrainDecorationOriginal = nil
State.terrainDecorationOn = false
table.insert(State.optimizerRestorers, function()
    if State.terrain and State.terrainDecorationOriginal ~= nil then pcall(function() State.terrain.Decoration = State.terrainDecorationOriginal end) end
end)
State.terrainButton = button("DECORACIÓN DEL TERRENO: OFF", 913, Color3.fromRGB(45, 105, 80), function()
    if not State.terrain then notify("Terreno no disponible"); return end
    State.terrainDecorationOn = not State.terrainDecorationOn
    pcall(function()
        if State.terrainDecorationOriginal == nil then State.terrainDecorationOriginal = State.terrain.Decoration end
        if State.terrainDecorationOn then
            State.terrain.Decoration = false
        else
            State.terrain.Decoration = State.terrainDecorationOriginal
        end
    end)
    State.terrainButton.Text = "DECORACIÓN DEL TERRENO: " .. (State.terrainDecorationOn and "ON" or "OFF")
    State.terrainButton.BackgroundColor3 = State.terrainDecorationOn and Color3.fromRGB(155, 65, 75) or Color3.fromRGB(45, 105, 80)
    notify(State.terrainDecorationOn and "Decoración del terreno reducida" or "Decoración del terreno restaurada")
end)

State.waterOriginal = {}
State.waterReduced = false
table.insert(State.optimizerRestorers, function()
    if State.terrain then
        for prop, value in pairs(State.waterOriginal) do pcall(function() State.terrain[prop] = value end) end
    end
end)
State.waterButton = button("AGUA SIMPLE: OFF", 948, Color3.fromRGB(45, 105, 80), function()
    if not State.terrain then notify("Terreno no disponible"); return end
    State.waterReduced = not State.waterReduced
    for _, prop in ipairs({"WaterWaveSize", "WaterWaveSpeed", "WaterReflectance"}) do
        pcall(function()
            if State.waterOriginal[prop] == nil then State.waterOriginal[prop] = State.terrain[prop] end
            State.terrain[prop] = State.waterReduced and 0 or State.waterOriginal[prop]
        end)
    end
    State.waterButton.Text = "AGUA SIMPLE: " .. (State.waterReduced and "ON" or "OFF")
    State.waterButton.BackgroundColor3 = State.waterReduced and Color3.fromRGB(155, 65, 75) or Color3.fromRGB(45, 105, 80)
    notify(State.waterReduced and "Efectos del agua reducidos" or "Agua restaurada")
end)

State.qualityOriginal = nil
State.meshDetailOriginal = nil
State.lowQualityOn = false
table.insert(State.optimizerRestorers, function()
    if State.qualityOriginal ~= nil then pcall(function() settings().Rendering.QualityLevel = State.qualityOriginal end) end
    if State.meshDetailOriginal ~= nil then pcall(function() settings().Rendering.MeshPartDetailLevel = State.meshDetailOriginal end) end
end)
State.renderPreset = 0
State.renderLevels = {
    {quality = Enum.QualityLevel.Level01, label = "BAJA"},
    {quality = Enum.QualityLevel.Level05, label = "MEDIA"},
    {quality = Enum.QualityLevel.Level10, label = "ALTA"}
}
State.qualityButton = button("RENDER / CALIDAD: ACTUAL", 983, Color3.fromRGB(95, 78, 42), function()
    if State.qualityOriginal == nil then
        pcall(function()
            State.qualityOriginal = settings().Rendering.QualityLevel
            State.meshDetailOriginal = settings().Rendering.MeshPartDetailLevel
        end)
    end
    State.renderPreset = (State.renderPreset % #State.renderLevels) + 1
    local preset = State.renderLevels[State.renderPreset]
    local ok = pcall(function()
        settings().Rendering.QualityLevel = preset.quality
        if State.renderPreset == 1 then
            settings().Rendering.MeshPartDetailLevel = Enum.MeshPartDetailLevel.Level01
        elseif State.meshDetailOriginal ~= nil then
            settings().Rendering.MeshPartDetailLevel = State.meshDetailOriginal
        end
    end)
    State.qualityButton.Text = "RENDER / CALIDAD: " .. preset.label
    State.qualityButton.BackgroundColor3 = State.renderPreset == 1 and Color3.fromRGB(55, 105, 75) or Color3.fromRGB(95, 78, 42)
    notify(ok and ("Perfil gráfico " .. preset.label .. " solicitado; no cambia la resolución real") or "Roblox no permitió modificar el nivel gráfico")
end)

-- TURBO EXTREMO: modifica las propiedades del VehicleSeat local mientras conduces.
State.turboEnabled = false
State.turboSeat = nil
State.turboOriginals = setmetatable({}, {__mode = "k"})
State.turboButton = nil
local function restoreTurboSeat(seat)
    local values = seat and State.turboOriginals[seat]
    if values then
        for property, value in pairs(values) do
            pcall(function() seat[property] = value end)
        end
        State.turboOriginals[seat] = nil
    end
end
local function applyTurbo(seat)
    if not seat or not seat.Parent then return false end
    if not State.turboOriginals[seat] then
        local values = {}
        for _, property in ipairs({"MaxSpeed", "Torque", "TurnSpeed"}) do
            local ok, value = pcall(function() return seat[property] end)
            if ok then values[property] = value end
        end
        State.turboOriginals[seat] = values
    end
    local ok = pcall(function()
        seat.MaxSpeed = 300
        seat.Torque = 100000
        seat.TurnSpeed = 10
    end)
    return ok
end
State.turboButton = button("SUPER VELOCIDAD: OFF", 1018, Color3.fromRGB(155, 95, 35), function()
    State.turboEnabled = not State.turboEnabled
    if State.turboEnabled then
        local seat = findMyVehicleSeat()
        if not seat then
            State.turboEnabled = false
            notify("Siéntate primero en tu propio vehículo")
            return
        end
        State.turboSeat = seat
        if applyTurbo(seat) then
            State.turboButton.Text = "SUPER VELOCIDAD: ON"
            State.turboButton.BackgroundColor3 = Color3.fromRGB(190, 65, 45)
            notify("Turbo aplicado al VehicleSeat; el servidor puede limitarlo")
        else
            State.turboEnabled = false
            State.turboSeat = nil
            notify("Este vehículo no permite modificar esas propiedades")
        end
    else
        restoreTurboSeat(State.turboSeat)
        State.turboSeat = nil
        State.turboButton.Text = "SUPER VELOCIDAD: OFF"
        State.turboButton.BackgroundColor3 = Color3.fromRGB(155, 95, 35)
        notify("Valores originales del vehículo restaurados")
    end
end)


-- VUELO SUPERMAN: movimiento local del personaje con controles táctiles/teclado.
State.flightEnabled = false
State.flightRoot, State.flightHumanoid, State.flightVelocity, State.flightGyro = nil, nil, nil, nil
State.flightSavedAutoRotate = nil
State.flightControls = {Forward=false, Back=false, Left=false, Right=false, Up=false, Down=false}
State.flightButton = nil
local function stopFlight(message)
    State.flightEnabled = false
    if State.flightVelocity then State.flightVelocity:Destroy(); State.flightVelocity = nil end
    if State.flightGyro then State.flightGyro:Destroy(); State.flightGyro = nil end
    if State.flightHumanoid and State.flightHumanoid.Parent and State.flightSavedAutoRotate ~= nil then
        State.flightHumanoid.AutoRotate = State.flightSavedAutoRotate
        pcall(function() State.flightHumanoid:ChangeState(Enum.HumanoidStateType.GettingUp) end)
    end
    State.flightRoot, State.flightHumanoid = nil, nil
    for key in pairs(State.flightControls) do State.flightControls[key] = false end
    if State.flightButton then
        State.flightButton.Text = "VUELO SUPERMAN: OFF"
        State.flightButton.BackgroundColor3 = Color3.fromRGB(35, 105, 155)
    end
    if message then notify(message) end
end

State.flightButton = button("VUELO SUPERMAN: OFF", 1053, Color3.fromRGB(35, 105, 155), function()
    if State.flightEnabled then stopFlight("Vuelo desactivado"); return end
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not hum or not root or hum.Health <= 0 then notify("Tu personaje no está disponible"); return end
    State.flightEnabled = true
    State.flightRoot, State.flightHumanoid = root, hum
    State.flightSavedAutoRotate = hum.AutoRotate
    hum.AutoRotate = false
    hum:ChangeState(Enum.HumanoidStateType.Physics)
    State.flightVelocity = Instance.new("BodyVelocity")
    State.flightVelocity.Name = "ChaosSupermanVelocity"
    State.flightVelocity.MaxForce = Vector3.new(1e9, 1e9, 1e9)
    State.flightVelocity.P = 35000
    State.flightVelocity.Velocity = Vector3.zero
    State.flightVelocity.Parent = root
    State.flightGyro = Instance.new("BodyGyro")
    State.flightGyro.Name = "ChaosSupermanGyro"
    State.flightGyro.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
    State.flightGyro.P = 25000
    State.flightGyro.D = 900
    State.flightGyro.CFrame = root.CFrame
    State.flightGyro.Parent = root
    State.flightButton.Text = "VUELO SUPERMAN: ON"
    State.flightButton.BackgroundColor3 = Color3.fromRGB(35, 155, 115)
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
    State.flightControls[key] = false
    conn(b.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
            State.flightControls[key] = true
        end
    end)
    conn(b.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
            State.flightControls[key] = false
        end
    end)
end
flightMoveButton("↑ IMPULSO", 10, 1090, "Forward")
flightMoveButton("↓ FRENAR", 10 + (main.AbsoluteSize.X / 2) - 15, 1090, "Back")
flightMoveButton("← IZQUIERDA", 10, 1124, "Left")
flightMoveButton("DERECHA →", 10 + (main.AbsoluteSize.X / 2) - 15, 1124, "Right")
flightMoveButton("SUBIR", 10, 1158, "Up")
flightMoveButton("BAJAR", 10 + (main.AbsoluteSize.X / 2) - 15, 1158, "Down")

State.flightKeyMap = {
    [Enum.KeyCode.W]="Forward", [Enum.KeyCode.S]="Back",
    [Enum.KeyCode.A]="Left", [Enum.KeyCode.D]="Right",
    [Enum.KeyCode.Space]="Up", [Enum.KeyCode.LeftControl]="Down"
}
conn(UIS.InputBegan, function(input, processed)
    if processed then return end
    local key = State.flightKeyMap[input.KeyCode]
    if key then State.flightControls[key] = true end
end)
conn(UIS.InputEnded, function(input)
    local key = State.flightKeyMap[input.KeyCode]
    if key then State.flightControls[key] = false end
end)


-- VUELO VEHICULAR FÍSICO: aplica fuerzas al conjunto del vehículo, no lo teletransporta.
vehicleFlight = false
State.vehicleFlightSpeed = 90
State.vehicleFlightMinSpeed, State.vehicleFlightMaxSpeed, State.vehicleFlightStep = 20, 300, 10
State.vehicleFlightControls = {Forward=false, Back=false, Left=false, Right=false, Up=false, Down=false}
State.vehicleFlightRoot, State.vehicleFlightVelocity, State.vehicleFlightGyro, State.vehicleFlightModel = nil, nil, nil, nil
State.vehicleFlightYaw = 0
State.vehicleFlightButton, State.vehicleSpeedLabel = nil, nil
stopVehicleFlight = function(message)
    vehicleFlight = false
    if State.vehicleFlightVelocity then pcall(function() State.vehicleFlightVelocity:Destroy() end) end
    if State.vehicleFlightGyro then pcall(function() State.vehicleFlightGyro:Destroy() end) end
    State.vehicleFlightVelocity, State.vehicleFlightGyro = nil, nil
    State.vehicleFlightRoot, State.vehicleFlightModel = nil, nil
    for key in pairs(State.vehicleFlightControls) do State.vehicleFlightControls[key] = false end
    if State.vehicleFlightButton then
        State.vehicleFlightButton.Text = "VUELO VEHICULAR FÍSICO: OFF"
        State.vehicleFlightButton.BackgroundColor3 = Color3.fromRGB(35, 105, 155)
    end
    if message then notify(message) end
end

local function startVehicleFlight()
    if vehicleFlight then return true end
    local seat = findMyVehicleSeat()
    local vehicle = seat and seat:FindFirstAncestorOfClass("Model")
    local root = seat and (seat.AssemblyRootPart or seat)
    if not seat or not vehicle or not root then
        notify("Súbete al asiento del conductor primero")
        return false
    end
    if root.Anchored then
        notify("Este vehículo está anclado y no puede recibir fuerzas de vuelo")
        return false
    end
    local owns, reason = hasLocalNetworkOwnership(root, true)
    if not owns then notify(reason); return false end
    local ok, err = pcall(function()
        State.vehicleFlightVelocity = Instance.new("BodyVelocity")
        State.vehicleFlightVelocity.Name = "BrookhavenPrimeVehicleFlightVelocity"
        State.vehicleFlightVelocity.MaxForce = Vector3.new(1e9, 1e9, 1e9)
        State.vehicleFlightVelocity.P = 50000
        State.vehicleFlightVelocity.Velocity = Vector3.zero
        State.vehicleFlightVelocity.Parent = root

        State.vehicleFlightGyro = Instance.new("BodyGyro")
        State.vehicleFlightGyro.Name = "BrookhavenPrimeVehicleFlightGyro"
        State.vehicleFlightGyro.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
        State.vehicleFlightGyro.P = 50000
        State.vehicleFlightGyro.D = 1800
        State.vehicleFlightGyro.CFrame = root.CFrame
        State.vehicleFlightGyro.Parent = root
    end)
    if not ok then
        if State.vehicleFlightVelocity then pcall(function() State.vehicleFlightVelocity:Destroy() end) end
        if State.vehicleFlightGyro then pcall(function() State.vehicleFlightGyro:Destroy() end) end
        State.vehicleFlightVelocity, State.vehicleFlightGyro = nil, nil
        notify("No se pudieron aplicar las fuerzas al vehículo: " .. tostring(err))
        return false
    end
    local look = root.CFrame.LookVector
    State.vehicleFlightYaw = math.atan2(-look.X, -look.Z)
    State.vehicleFlightRoot, State.vehicleFlightModel = root, vehicle
    vehicleFlight = true
    State.vehicleFlightButton.Text = "VUELO VEHICULAR FÍSICO: ON"
    State.vehicleFlightButton.BackgroundColor3 = Color3.fromRGB(35, 155, 115)
    notify("Vuelo físico activado; los demás lo verán si la propiedad de red se mantiene")
    return true
end

State.vehicleFlightButton = button("VUELO VEHICULAR FÍSICO: OFF", 1195, Color3.fromRGB(35, 105, 155), function()
    if vehicleFlight then
        stopVehicleFlight("Vuelo vehicular detenido; fuerzas retiradas")
    else
        startVehicleFlight()
    end
end)

State.vehicleSpeedLabel = label("VELOCIDAD DE VUELO: " .. State.vehicleFlightSpeed, 1230, 22, 12)
State.vehicleSpeedLabel.TextColor3 = Color3.fromRGB(255, 220, 130)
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
        State.vehicleFlightSpeed = math.clamp(State.vehicleFlightSpeed + change, State.vehicleFlightMinSpeed, State.vehicleFlightMaxSpeed)
        State.vehicleSpeedLabel.Text = "VELOCIDAD DE VUELO: " .. State.vehicleFlightSpeed
        notify("Velocidad aérea ajustada a " .. State.vehicleFlightSpeed)
    end)
end
vehicleSpeedButton("− MÁS LENTO", 10, -State.vehicleFlightStep)
vehicleSpeedButton("+ MÁS RÁPIDO", 10 + (main.AbsoluteSize.X / 2) - 15, State.vehicleFlightStep)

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
    State.vehicleFlightControls[key] = false
    conn(b.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
            State.vehicleFlightControls[key] = true
        end
    end)
    conn(b.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
            State.vehicleFlightControls[key] = false
        end
    end)
end
vehicleFlightMoveButton("↑ ACELERAR / AVANZAR", 10, 1290, "Forward")
vehicleFlightMoveButton("↓ RETROCEDER", 10 + (main.AbsoluteSize.X / 2) - 15, 1290, "Back")
vehicleFlightMoveButton("↶ GIRAR IZQUIERDA", 10, 1324, "Left")
vehicleFlightMoveButton("GIRAR DERECHA ↷", 10 + (main.AbsoluteSize.X / 2) - 15, 1324, "Right")
vehicleFlightMoveButton("SUBIR", 10, 1358, "Up")
vehicleFlightMoveButton("BAJAR", 10 + (main.AbsoluteSize.X / 2) - 15, 1358, "Down")

-- REMOTE VEHICLE: only runs when this client actually owns the vehicle's network physics.
State.remoteDrive = false
State.remoteModel, State.remoteRoot, State.remoteVelocity, State.remoteGyro = nil, nil, nil, nil
State.remoteYaw, State.remoteSpeed = 0, 52
State.remoteControls = {Forward=false, Back=false, Left=false, Right=false}
State.remoteCameraSubject = nil
State.remoteOwnershipValid = false
State.remoteOwnershipNextCheck = 0
State.remoteButton = nil

local function stopRemoteDrive(message)
    State.remoteDrive = false
    if State.remoteVelocity then pcall(function() State.remoteVelocity:Destroy() end) end
    if State.remoteGyro then pcall(function() State.remoteGyro:Destroy() end) end
    State.remoteVelocity, State.remoteGyro, State.remoteRoot, State.remoteModel = nil, nil, nil, nil
    for key in pairs(State.remoteControls) do State.remoteControls[key] = false end
    local cam = Workspace.CurrentCamera
    if cam and State.remoteCameraSubject then pcall(function() cam.CameraSubject = State.remoteCameraSubject end) end
    State.remoteCameraSubject = nil
    State.remoteOwnershipValid = false
    State.remoteOwnershipNextCheck = 0
    if State.remoteButton then
        State.remoteButton.Text = "CONTROL REMOTO DEL VEHÍCULO: OFF"
        State.remoteButton.BackgroundColor3 = Color3.fromRGB(55, 95, 145)
    end
    if message then notify(message) end
end

local function startRemoteDrive()
    if State.remoteDrive then
        stopRemoteDrive("Control remoto desactivado")
        return
    end
    local occupiedSeat = findMyVehicleSeat()
    if occupiedSeat then
        State.lastDrivenVehicle = occupiedSeat:FindFirstAncestorOfClass("Model")
        notify("Bájate del coche; quédate cerca y vuelve a tocar CONTROL REMOTO")
        return
    end
    local vehicle = State.lastDrivenVehicle
    if not vehicle or not vehicle.Parent then
        notify("Primero conduce un vehículo y bájate cerca de él")
        return
    end
    local seat = vehicle:FindFirstChildWhichIsA("VehicleSeat", true)
    if not seat then
        notify("No se encontró el asiento de conductor de ese vehículo")
        return
    end
    if seat.Occupant then
        notify("El vehículo está ocupado; no se tomará el control")
        return
    end
    local root = seat.AssemblyRootPart or seat
    local charRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    if not charRoot or (charRoot.Position - root.Position).Magnitude > 65 then
        notify("Acércate a menos de 65 studs del vehículo")
        return
    end
    if root.Anchored then
        notify("El vehículo está anclado")
        return
    end
    local owns, reason = hasLocalNetworkOwnership(root, false, true)
    if not owns then
        notify(reason .. "; el servidor puede impedir el control remoto")
        return
    end
    local ok, err = pcall(function()
        State.remoteVelocity = Instance.new("BodyVelocity")
        State.remoteVelocity.Name = "BrookhavenPrimeRemoteVelocity"
        State.remoteVelocity.MaxForce = Vector3.new(1e8, 0, 1e8)
        State.remoteVelocity.P = 32000
        State.remoteVelocity.Velocity = Vector3.zero
        State.remoteVelocity.Parent = root

        State.remoteGyro = Instance.new("BodyGyro")
        State.remoteGyro.Name = "BrookhavenPrimeRemoteGyro"
        State.remoteGyro.MaxTorque = Vector3.new(0, 1e8, 0)
        State.remoteGyro.P = 22000
        State.remoteGyro.D = 1600
        State.remoteGyro.CFrame = root.CFrame
        State.remoteGyro.Parent = root
    end)
    if not ok then
        if State.remoteVelocity then pcall(function() State.remoteVelocity:Destroy() end) end
        if State.remoteGyro then pcall(function() State.remoteGyro:Destroy() end) end
        State.remoteVelocity, State.remoteGyro = nil, nil
        notify("No se pudo iniciar el control remoto: " .. tostring(err))
        return
    end
    State.remoteModel, State.remoteRoot = vehicle, root
    State.remoteOwnershipValid = true
    State.remoteOwnershipNextCheck = os.clock() + 0.35
    State.remoteYaw = math.atan2(-root.CFrame.LookVector.X, -root.CFrame.LookVector.Z)
    local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    local cam = Workspace.CurrentCamera
    State.remoteCameraSubject = cam and cam.CameraSubject or hum
    if cam then cam.CameraSubject = root end
    State.remoteDrive = true
    State.remoteButton.Text = "DETENER CONTROL REMOTO"
    State.remoteButton.BackgroundColor3 = Color3.fromRGB(175, 65, 75)
    notify("Control remoto activo; depende de que Roblox mantenga la simulación física en tu cliente")
end

State.remoteButton = button("CONTROL REMOTO DEL VEHÍCULO: OFF", 565, Color3.fromRGB(55, 95, 145), startRemoteDrive)

-- TRANSFORMER: handling profiles, not cosmetic model swaps.
State.vehicleModeIndex = 0
State.vehicleModeNames = {"NORMAL", "SPORT", "TODOTERRENO", "AÉREO"}
State.vehicleModeSeat, State.vehicleModeRoot, State.vehicleModeGyro = nil, nil, nil
State.vehicleModeOriginals = {}
State.vehicleModeButton = nil

local function restoreVehicleMode()
    if State.vehicleModeSeat and State.vehicleModeOriginals[State.vehicleModeSeat] then
        for property, value in pairs(State.vehicleModeOriginals[State.vehicleModeSeat]) do
            pcall(function() State.vehicleModeSeat[property] = value end)
        end
        State.vehicleModeOriginals[State.vehicleModeSeat] = nil
    end
    if State.vehicleModeGyro then pcall(function() State.vehicleModeGyro:Destroy() end) end
    State.vehicleModeGyro, State.vehicleModeSeat, State.vehicleModeRoot = nil, nil, nil
end

local function setVehicleMode(modeIndex)
    local seat = findMyVehicleSeat()
    local vehicle = seat and seat:FindFirstAncestorOfClass("Model")
    local root = seat and (seat.AssemblyRootPart or seat)
    if modeIndex == 0 then
        if vehicleFlight then stopVehicleFlight("Modo normal: vuelo vehicular detenido") end
        restoreVehicleMode()
        State.vehicleModeIndex = 0
        if State.vehicleModeButton then
            State.vehicleModeButton.Text = "MODO TRANSFORMER: NORMAL"
            State.vehicleModeButton.BackgroundColor3 = Color3.fromRGB(90, 90, 100)
        end
        notify("Configuración original del vehículo restaurada")
        return true
    end
    if not seat or not vehicle or not root then
        notify("Siéntate en el asiento del conductor para cambiar de modo")
        return false
    end
    local owns, reason = hasLocalNetworkOwnership(root, true)
    if not owns then notify(reason); return false end
    if State.vehicleModeSeat ~= seat then
        restoreVehicleMode()
        local originals = {}
        for _, property in ipairs({"MaxSpeed", "Torque", "TurnSpeed"}) do
            local ok, value = pcall(function() return seat[property] end)
            if ok then originals[property] = value end
        end
        State.vehicleModeOriginals[seat] = originals
        State.vehicleModeSeat, State.vehicleModeRoot = seat, root
    end
    if vehicleFlight then stopVehicleFlight("Cambiando perfil del vehículo") end
    if State.vehicleModeGyro then pcall(function() State.vehicleModeGyro:Destroy() end); State.vehicleModeGyro = nil end

    local profiles = {
        [1] = {MaxSpeed=220, Torque=95000, TurnSpeed=12, label="SPORT"},
        [2] = {MaxSpeed=95, Torque=135000, TurnSpeed=8, label="TODOTERRENO"},
        [3] = {MaxSpeed=160, Torque=110000, TurnSpeed=9, label="AÉREO"}
    }
    local profile = profiles[modeIndex]
    local applied = false
    for property, value in pairs(profile) do
        if property ~= "label" then
            local ok = pcall(function() seat[property] = value end)
            if ok then applied = true end
        end
    end
    if not applied then
        notify("Este vehículo no acepta perfiles de manejo")
        return false
    end
    State.vehicleModeIndex = modeIndex
    if modeIndex == 2 then
        State.vehicleModeGyro = Instance.new("BodyGyro")
        State.vehicleModeGyro.Name = "BrookhavenPrimeOffroadStability"
        State.vehicleModeGyro.MaxTorque = Vector3.new(8e7, 0, 8e7)
        State.vehicleModeGyro.P = 18000
        State.vehicleModeGyro.D = 2200
        State.vehicleModeGyro.CFrame = root.CFrame
        State.vehicleModeGyro.Parent = root
    elseif modeIndex == 3 then
        State.vehicleFlightSpeed = 160
        if State.vehicleSpeedLabel then State.vehicleSpeedLabel.Text = "VELOCIDAD DE VUELO: " .. State.vehicleFlightSpeed end
        if not startVehicleFlight() then
            State.vehicleModeIndex = 0
            restoreVehicleMode()
            return false
        end
    end
    State.vehicleModeButton.Text = "MODO TRANSFORMER: " .. profile.label
    State.vehicleModeButton.BackgroundColor3 = Color3.fromRGB(40, 135, 105)
    notify("Perfil " .. profile.label .. " aplicado al vehículo")
    return true
end

State.vehicleModeButton = button("MODO TRANSFORMER: NORMAL", 600, Color3.fromRGB(90, 90, 100), function()
    local nextMode = (State.vehicleModeIndex + 1) % 4
    setVehicleMode(nextMode)
end)

-- PHYSICAL RECOVERY: upright correction without PivotTo or teleporting.
State.rescueActive, State.rescueRemaining = false, 0
State.rescueRoot, State.rescueGyro = nil, nil
State.rescueButton = nil

local function stopVehicleRescue(message)
    State.rescueActive = false
    State.rescueRemaining = 0
    if State.rescueGyro then pcall(function() State.rescueGyro:Destroy() end) end
    State.rescueGyro, State.rescueRoot = nil, nil
    if State.rescueButton then
        State.rescueButton.Text = "RESCATE FÍSICO DEL VEHÍCULO"
        State.rescueButton.BackgroundColor3 = Color3.fromRGB(120, 85, 45)
    end
    if message then notify(message) end
end

local function startVehicleRescue()
    if State.rescueActive then stopVehicleRescue("Rescate cancelado"); return end
    local seat = findMyVehicleSeat()
    local vehicle = seat and seat:FindFirstAncestorOfClass("Model") or State.lastDrivenVehicle
    if seat and vehicle then State.lastDrivenVehicle = vehicle end
    if not vehicle or not vehicle.Parent then
        notify("Conduce el vehículo primero; el rescate conserva el último coche utilizado")
        return
    end
    local vehicleSeat = vehicle:FindFirstChildWhichIsA("VehicleSeat", true)
    if not vehicleSeat then notify("No se encontró el asiento del vehículo"); return end
    if vehicleSeat.Occupant and (not seat or vehicleSeat.Occupant ~= (LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid"))) then
        notify("Otro jugador está ocupando el vehículo")
        return
    end
    local root = vehicleSeat.AssemblyRootPart or vehicleSeat
    if root.Anchored then notify("El vehículo está anclado"); return end
    local owns, reason = hasLocalNetworkOwnership(root, true)
    if not owns then notify(reason); return end
    local look = root.CFrame.LookVector
    local flatLook = Vector3.new(look.X, 0, look.Z)
    if flatLook.Magnitude < 0.15 then
        local right = root.CFrame.RightVector
        flatLook = Vector3.new(right.X, 0, right.Z)
    end
    if flatLook.Magnitude < 0.15 then flatLook = Vector3.new(0, 0, -1) end
    local ok, err = pcall(function()
        State.rescueGyro = Instance.new("BodyGyro")
        State.rescueGyro.Name = "BrookhavenPrimePhysicalRecovery"
        State.rescueGyro.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
        State.rescueGyro.P = 70000
        State.rescueGyro.D = 4800
        State.rescueGyro.CFrame = CFrame.lookAt(root.Position, root.Position + flatLook.Unit)
        State.rescueGyro.Parent = root
    end)
    if not ok then
        if State.rescueGyro then pcall(function() State.rescueGyro:Destroy() end) end
        State.rescueGyro = nil
        notify("No se pudo iniciar el rescate: " .. tostring(err))
        return
    end
    State.rescueRoot = root
    State.rescueActive, State.rescueRemaining = true, 2.8
    State.rescueButton.Text = "CANCELAR RESCATE"
    State.rescueButton.BackgroundColor3 = Color3.fromRGB(175, 65, 75)
    notify("Rescate físico activo: intentando enderezar el coche")
end

State.rescueButton = button("RESCATE FÍSICO DEL VEHÍCULO", 635, Color3.fromRGB(120, 85, 45), startVehicleRescue)
label("FÍSICA COMPARTIDA: requiere propiedad de red del vehículo", 670, 24, 10).TextColor3 = Color3.fromRGB(255, 210, 125)

local function remoteMoveButton(text, x, y, key)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0.5, -15, 0, 29)
    b.Position = UDim2.fromOffset(x, y)
    b.BackgroundColor3 = Color3.fromRGB(35, 65, 95)
    b.TextColor3 = Color3.fromRGB(240, 248, 255)
    b.Text = text
    b.Font = Enum.Font.GothamBold
    b.TextSize = 11
    b.Parent = content
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
    State.remoteControls[key] = false
    conn(b.InputBegan, function(input)
        if State.remoteDrive and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
            State.remoteControls[key] = true
        end
    end)
    conn(b.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
            State.remoteControls[key] = false
        end
    end)
end

remoteMoveButton("↑ AVANZAR", 10, 1426, "Forward")
remoteMoveButton("↓ RETROCEDER", 10 + (main.AbsoluteSize.X / 2) - 15, 1426, "Back")
remoteMoveButton("← GIRAR", 10, 1460, "Left")
remoteMoveButton("GIRAR →", 10 + (main.AbsoluteSize.X / 2) - 15, 1460, "Right")

-- UTILIDADES DEL PERSONAJE: checkpoint, recuperación de caídas y sprint.
label("UTILIDADES DEL PERSONAJE", 1500, 22, 13).TextColor3 = Color3.fromRGB(120, 255, 170)
State.checkpointStatus = label("PUNTO PERSONAL: SIN GUARDAR", 1523, 19, 10)
State.checkpointStatus.TextColor3 = Color3.fromRGB(255, 220, 130)
State.savedCheckpointCFrame = nil
State.lastSafeCFrame = nil
State.autoRecoveryEnabled = false
State.lastSafeCapture = 0
State.recoveryCooldown = 0
State.autoRecoveryButton = nil
State.sprintEnabled = false
State.sprintHumanoid, State.sprintOriginalWalkSpeed = nil, nil
State.sprintButton = nil

local function restoreSprint()
    if State.sprintHumanoid and State.sprintHumanoid.Parent and State.sprintOriginalWalkSpeed ~= nil then
        pcall(function() State.sprintHumanoid.WalkSpeed = State.sprintOriginalWalkSpeed end)
    end
    State.sprintHumanoid, State.sprintOriginalWalkSpeed = nil, nil
end

local function applySprintTo(hum)
    if not hum then return false end
    if State.sprintHumanoid ~= hum then
        restoreSprint()
        State.sprintHumanoid = hum
        State.sprintOriginalWalkSpeed = hum.WalkSpeed
    end
    return pcall(function() hum.WalkSpeed = 26 end)
end

local function setSprintEnabled(enabled)
    if enabled then
        local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if not hum then notify("Personaje no disponible"); return false end
        State.sprintEnabled = true
        applySprintTo(hum)
    else
        State.sprintEnabled = false
        restoreSprint()
    end
    if State.sprintButton then
        State.sprintButton.Text = "SPRINT TÁCTICO: " .. (State.sprintEnabled and "ON" or "OFF")
        State.sprintButton.BackgroundColor3 = State.sprintEnabled and Color3.fromRGB(45, 145, 105) or Color3.fromRGB(65, 90, 115)
    end
    notify(State.sprintEnabled and "Sprint local activado; el servidor puede limitar la velocidad" or "Velocidad original restaurada")
    return true
end

local function updateAutoRecovery()
    local character = LocalPlayer.Character
    local hum = character and character:FindFirstChildOfClass("Humanoid")
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if not character or not hum or not root or hum.Health <= 0 or hum.SeatPart then return end
    local now = os.clock()
    if hum.FloorMaterial ~= Enum.Material.Air and now - State.lastSafeCapture >= 0.35 then
        State.lastSafeCFrame = character:GetPivot()
        State.lastSafeCapture = now
        return
    end
    if not State.lastSafeCFrame or now < State.recoveryCooldown then return end
    local destroyHeight = -500
    pcall(function() destroyHeight = Workspace.FallenPartsDestroyHeight end)
    local threshold = math.max(State.lastSafeCFrame.Position.Y - 90, destroyHeight + 35)
    if root.Position.Y < threshold then
        State.recoveryCooldown = now + 2
        local restoreCFrame = State.lastSafeCFrame + Vector3.new(0, 2.5, 0)
        local ok = pcall(function()
            character:PivotTo(restoreCFrame)
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
            hum:ChangeState(Enum.HumanoidStateType.GettingUp)
        end)
        if ok then notify("Anti-caída: regresaste a tu última superficie segura") end
    end
end

local savePointButton = button("GUARDAR MI POSICIÓN", 1545, Color3.fromRGB(75, 95, 135), function()
    local character = LocalPlayer.Character
    local hum = character and character:FindFirstChildOfClass("Humanoid")
    if not character or not hum or hum.Health <= 0 then notify("Personaje no disponible"); return end
    if hum.SeatPart then notify("Bájate del asiento antes de guardar tu punto"); return end
    State.savedCheckpointCFrame = character:GetPivot()
    State.lastSafeCFrame = State.savedCheckpointCFrame
    State.checkpointStatus.Text = "PUNTO PERSONAL: GUARDADO"
    notify("Posición guardada. Puedes volver aquí cuando quieras")
end)

local returnPointButton = button("VOLVER A MI POSICIÓN", 1580, Color3.fromRGB(65, 105, 145), function()
    local character = LocalPlayer.Character
    local hum = character and character:FindFirstChildOfClass("Humanoid")
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if not State.savedCheckpointCFrame then notify("Primero guarda una posición"); return end
    if not character or not hum or not root or hum.Health <= 0 then notify("Personaje no disponible"); return end
    if hum.SeatPart then notify("Bájate del asiento antes de volver a tu punto"); return end
    local ok = pcall(function()
        character:PivotTo(State.savedCheckpointCFrame)
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
        hum:ChangeState(Enum.HumanoidStateType.GettingUp)
    end)
    if ok then
        State.lastSafeCFrame = State.savedCheckpointCFrame
        notify("Regresaste a tu posición guardada; la replicación depende del servidor")
    else
        notify("No se pudo recuperar esa posición")
    end
end)

State.autoRecoveryButton = button("ANTI-CAÍDA AUTOMÁTICA: OFF", 1615, Color3.fromRGB(65, 105, 85), function()
    State.autoRecoveryEnabled = not State.autoRecoveryEnabled
    if State.autoRecoveryEnabled then
        local character = LocalPlayer.Character
        local hum = character and character:FindFirstChildOfClass("Humanoid")
        if not character or not hum or hum.Health <= 0 then
            State.autoRecoveryEnabled = false
            notify("Personaje no disponible")
            return
        end
        if not State.lastSafeCFrame and hum.FloorMaterial ~= Enum.Material.Air then
            State.lastSafeCFrame = character:GetPivot()
        end
    end
    State.autoRecoveryButton.Text = "ANTI-CAÍDA AUTOMÁTICA: " .. (State.autoRecoveryEnabled and "ON" or "OFF")
    State.autoRecoveryButton.BackgroundColor3 = State.autoRecoveryEnabled and Color3.fromRGB(45, 145, 105) or Color3.fromRGB(65, 105, 85)
    notify(State.autoRecoveryEnabled and "Anti-caída activa; guardará superficies seguras" or "Anti-caída desactivada")
end)

State.sprintButton = button("SPRINT TÁCTICO: OFF", 1650, Color3.fromRGB(65, 90, 115), function()
    setSprintEnabled(not State.sprintEnabled)
end)

-- CANOA CELESTIAL: mueve únicamente el vehículo ocupado por el jugador local.
local canoeSequence = {active = false, token = 0, button = nil}

canoeSequence.getCanoeNamePriority = function(name)
    local lower = string.lower(name)
    if string.find(lower, "canoe", 1, true) or string.find(lower, "canoa", 1, true) then
        return 1
    elseif string.find(lower, "rowboat", 1, true) or string.find(lower, "kayak", 1, true)
        or string.find(lower, "raft", 1, true) then
        return 2
    elseif string.find(lower, "boat", 1, true) then
        return 3
    end
    return nil
end

canoeSequence.findAvailableCanoe = function(myHumanoid)
    local candidates = {}
    local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("Model") then
            local priority = canoeSequence.getCanoeNamePriority(obj.Name)
            if priority then
                local seat = obj:FindFirstChildWhichIsA("VehicleSeat", true)
                    or obj:FindFirstChildWhichIsA("Seat", true)
                local rootPart = obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart", true)
                if seat and rootPart and (not seat.Occupant or seat.Occupant == myHumanoid) then
                    local distance = myRoot and (rootPart.Position - myRoot.Position).Magnitude or math.huge
                    table.insert(candidates, {
                        model = obj,
                        seat = seat,
                        priority = priority,
                        distance = distance
                    })
                end
            end
        end
    end
    table.sort(candidates, function(a, b)
        if a.priority == b.priority then return a.distance < b.distance end
        return a.priority < b.priority
    end)
    return candidates[1]
end

canoeSequence.findHighestMapSurface = function(excludedModel)
    local bestPart, bestTop = nil, -math.huge
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("BasePart") and obj.Anchored and obj.CanCollide
            and obj.Size.X >= 10 and obj.Size.Z >= 10
            and obj.Size.X <= 800 and obj.Size.Z <= 800 and obj.Size.Y <= 45
            and obj.Position.Y < 2500
            and not (excludedModel and obj:IsDescendantOf(excludedModel)) then
            local belongsToCharacter = false
            local ancestor = obj.Parent
            while ancestor and ancestor ~= Workspace do
                if ancestor:IsA("Model") and ancestor:FindFirstChildOfClass("Humanoid") then
                    belongsToCharacter = true
                    break
                end
                ancestor = ancestor.Parent
            end
            if not belongsToCharacter then
                local topY = obj.Position.Y + obj.Size.Y * 0.5
                if topY > bestTop then
                    bestPart, bestTop = obj, topY
                end
            end
        end
    end
    if not bestPart then return nil end
    local point = bestPart.CFrame:PointToWorldSpace(Vector3.new(0, bestPart.Size.Y * 0.5 + 12, 0))
    return point
end

canoeSequence.stop = function(message)
    canoeSequence.active = false
    canoeSequence.token += 1
    if canoeSequence.button then
        canoeSequence.button.Text = "CANOA CELESTIAL: INICIAR"
        canoeSequence.button.BackgroundColor3 = Color3.fromRGB(55, 105, 145)
    end
    if message then notify(message) end
end

canoeSequence.button = button("CANOA CELESTIAL: INICIAR", 1685, Color3.fromRGB(55, 105, 145), function()
    if canoeSequence.active then
        canoeSequence.stop("Secuencia detenida")
        return
    end
    if not selected or not selected.Parent then
        notify("Selecciona primero un jugador")
        return
    end

    local targetPlayer = selected
    local myCharacter = LocalPlayer.Character
    local myHumanoid = myCharacter and myCharacter:FindFirstChildOfClass("Humanoid")
    local myRoot = myCharacter and myCharacter:FindFirstChild("HumanoidRootPart")
    if not myCharacter or not myHumanoid or not myRoot or myHumanoid.Health <= 0 then
        notify("Tu personaje no está disponible")
        return
    end

    local candidate = canoeSequence.findAvailableCanoe(myHumanoid)
    if not candidate then
        notify("No encontré una canoa libre en el mapa; primero debe estar disponible")
        return
    end

    canoeSequence.active = true
    canoeSequence.token += 1
    local token = canoeSequence.token
    canoeSequence.button.Text = "DETENER CANOA CELESTIAL"
    canoeSequence.button.BackgroundColor3 = Color3.fromRGB(165, 75, 65)

    task.spawn(function()
        local function stillRunning()
            return State.alive and canoeSequence.active and token == canoeSequence.token
        end
        local function finish(message)
            if token == canoeSequence.token then
                canoeSequence.active = false
                canoeSequence.button.Text = "CANOA CELESTIAL: INICIAR"
                canoeSequence.button.BackgroundColor3 = Color3.fromRGB(55, 105, 145)
                if message then notify(message) end
            end
        end

        local canoe = candidate.model
        local seat = candidate.seat
        if not canoe.Parent or not seat.Parent then
            finish("La canoa ya no está disponible")
            return
        end

        notify("Paso 1/4: acercándote a la canoa...")
        local seatedOk = pcall(function()
            myCharacter:PivotTo(seat.CFrame * CFrame.new(0, 3.5, 0))
            myHumanoid.Sit = false
            task.wait(0.15)
            seat:Sit(myHumanoid)
        end)
        if not seatedOk then
            finish("No se pudo subir a esa canoa")
            return
        end

        local seatDeadline = os.clock() + 4
        while stillRunning() and os.clock() < seatDeadline and myHumanoid.SeatPart ~= seat do
            task.wait(0.1)
        end
        if not stillRunning() then return end
        if myHumanoid.SeatPart ~= seat then
            finish("Llegaste a la canoa, pero no se pudo confirmar que subiste")
            return
        end

        local vehicle = seat:FindFirstAncestorOfClass("Model")
        local vehicleRoot = seat.AssemblyRootPart or seat
        if not vehicle or not vehicleRoot or vehicleRoot.Anchored then
            finish("La canoa no tiene una estructura física que se pueda mover")
            return
        end

        local ownsVehicle, ownershipReason = hasLocalNetworkOwnership(vehicleRoot, true, true)
        if not ownsVehicle then
            finish(ownershipReason or "El servidor controla esta canoa; no se movió")
            return
        end

        local targetRoot = targetPlayer.Character and targetPlayer.Character:FindFirstChild("HumanoidRootPart")
        if not targetPlayer.Parent or not targetRoot then
            finish("El jugador seleccionado ya no está disponible")
            return
        end

        local highestPoint = canoeSequence.findHighestMapSurface(vehicle)
        if not highestPoint then
            finish("No encontré una superficie elevada y segura en el mapa")
            return
        end

        local function moveVehicleTo(destination)
            if not stillRunning() or not vehicle.Parent then return false end
            local pivot = vehicle:GetPivot()
            local destinationCFrame = CFrame.new(destination) * pivot.Rotation
            local ok = pcall(function()
                vehicle:PivotTo(destinationCFrame)
                for _, item in ipairs(vehicle:GetDescendants()) do
                    if item:IsA("BasePart") then
                        item.AssemblyLinearVelocity = Vector3.zero
                        item.AssemblyAngularVelocity = Vector3.zero
                    end
                end
            end)
            return ok
        end

        notify("Paso 2/4: canoa ocupada. Acercándote al jugador seleccionado...")
        targetRoot = targetPlayer.Character and targetPlayer.Character:FindFirstChild("HumanoidRootPart")
        if not targetRoot then
            finish("El jugador seleccionado ya no tiene personaje")
            return
        end
        local nearTarget = (targetRoot.CFrame * CFrame.new(0, 6, 14)).Position
        if not moveVehicleTo(nearTarget) then
            finish("No se pudo mover la canoa hasta el punto de encuentro")
            return
        end
        task.wait(0.35)
        if not stillRunning() then return end

        notify("Paso 3/4: subiendo a la zona más alta del mapa...")
        if not moveVehicleTo(highestPoint) then
            finish("No se pudo completar el ascenso")
            return
        end
        task.wait(0.35)
        if not stillRunning() then return end

        finish("Paso 4/4: secuencia completada. Solo se movió tu canoa/personaje; el servidor puede rechazar cambios locales.")
    end)
end)

-- Compact panel with a native touch-scroll area for all controls.

-- Se eliminó el botón gráfico duplicado que se superponía con los controles de cámara.

-- Compact panel with a native touch-scroll area for all controls.
main.Size = UDim2.new(0.72, 0, 0.84, 0)
main.Position = UDim2.new(0.14, 0, 0.08, 0)

-- Drag by the title bar; touch supported.
State.dragging, State.dragInput, State.dragStart, State.startPos = nil, nil, nil, nil
conn(title.InputBegan, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        State.dragging, State.dragStart, State.startPos = true, input.Position, main.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then State.dragging = false end
        end)
    end
end)
conn(UIS.InputChanged, function(input)
    if State.dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local d = input.Position - State.dragStart
        main.Position = UDim2.new(State.startPos.X.Scale, State.startPos.X.Offset + d.X, State.startPos.Y.Scale, State.startPos.Y.Offset + d.Y)
    end
end)

conn(minimize.Activated, function()
    State.minimized = not State.minimized
    for _, child in ipairs(main:GetChildren()) do
        if child ~= title and child ~= minimize and child:IsA("GuiObject") then child.Visible = not State.minimized end
    end
    main.Size = State.minimized and UDim2.new(0.72, 0, 0, 42) or UDim2.new(0.72, 0, 0.84, 0)
    minimize.Text = State.minimized and "▢" or "—"
end)

State.smooth, State.elapsed = 1/60, 0
conn(RunService.RenderStepped, function(dt)
    if not State.alive or dt <= 0 then return end
    local rememberedSeat = findMyVehicleSeat()
    if rememberedSeat then
        local rememberedModel = rememberedSeat:FindFirstAncestorOfClass("Model")
        if rememberedModel then State.lastDrivenVehicle = rememberedModel end
    end
    if State.jumpBoostEnabled then
        local currentHum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if currentHum and currentHum ~= State.jumpBoostHumanoid then applyJumpBoostTo(currentHum) end
    end
    if State.sprintEnabled then
        local currentHum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if currentHum and currentHum ~= State.sprintHumanoid then applySprintTo(currentHum) end
    end
    if State.autoRecoveryEnabled then updateAutoRecovery() end
    if State.turboEnabled then
        local currentSeat = findMyVehicleSeat()
        if currentSeat ~= State.turboSeat then
            restoreTurboSeat(State.turboSeat)
            State.turboSeat = currentSeat
            if State.turboSeat then
                applyTurbo(State.turboSeat)
                notify("Turbo aplicado al nuevo vehículo")
            else
                State.turboEnabled = false
                State.turboButton.Text = "SUPER VELOCIDAD: OFF"
                State.turboButton.BackgroundColor3 = Color3.fromRGB(155, 95, 35)
                notify("Turbo detenido: ya no estás conduciendo")
            end
        else
            applyTurbo(State.turboSeat)
        end
    end
    if vehicleFlight then
        local seat = findMyVehicleSeat()
        local currentRoot = seat and (seat.AssemblyRootPart or seat)
        if not seat or not currentRoot or currentRoot ~= State.vehicleFlightRoot
            or not State.vehicleFlightModel or not State.vehicleFlightModel.Parent
            or not State.vehicleFlightVelocity or not State.vehicleFlightGyro then
            stopVehicleFlight("Vuelo detenido: el asiento o el conjunto del coche cambió")
        else
            -- La fuerza mantiene el coche suspendido incluso sin pulsar controles.
            local turnRate = math.rad(105) * math.min(dt, 0.05)
            if State.vehicleFlightControls.Left then State.vehicleFlightYaw += turnRate end
            if State.vehicleFlightControls.Right then State.vehicleFlightYaw -= turnRate end

            local forward = Vector3.new(-math.sin(State.vehicleFlightYaw), 0, -math.cos(State.vehicleFlightYaw))
            local move = Vector3.zero
            if State.vehicleFlightControls.Forward then move += forward end
            if State.vehicleFlightControls.Back then move -= forward end
            if State.vehicleFlightControls.Up then move += Vector3.new(0, 1, 0) end
            if State.vehicleFlightControls.Down then move -= Vector3.new(0, 1, 0) end

            local targetVelocity = move.Magnitude > 0 and move.Unit * State.vehicleFlightSpeed or Vector3.zero
            State.vehicleFlightVelocity.Velocity = targetVelocity
            State.vehicleFlightGyro.CFrame = CFrame.new(State.vehicleFlightRoot.Position) * CFrame.Angles(0, State.vehicleFlightYaw, 0)
        end
    end
    if State.flightEnabled then
        if not State.flightRoot or not State.flightRoot.Parent or not State.flightHumanoid or State.flightHumanoid.Health <= 0
            or LocalPlayer.Character ~= State.flightRoot.Parent then
            stopFlight("Vuelo detenido: personaje no disponible")
        else
            local cam = Workspace.CurrentCamera
            local basis = cam and cam.CFrame or State.flightRoot.CFrame
            local move = Vector3.zero
            if State.flightControls.Forward then move += basis.LookVector end
            if State.flightControls.Back then move -= basis.LookVector end
            if State.flightControls.Right then move += basis.RightVector end
            if State.flightControls.Left then move -= basis.RightVector end
            if State.flightControls.Up then move += Vector3.new(0, 1, 0) end
            if State.flightControls.Down then move -= Vector3.new(0, 1, 0) end
            local speed = 78
            State.flightVelocity.Velocity = move.Magnitude > 0 and move.Unit * speed or Vector3.zero
            if cam then
                local look = basis.LookVector
                State.flightGyro.CFrame = CFrame.lookAt(State.flightRoot.Position, State.flightRoot.Position + look)
            end
        end
    end
    if State.freeCamera then
        local cam = Workspace.CurrentCamera
        if cam then
            local rotation = CFrame.fromOrientation(State.freeCameraPitch, State.freeCameraYaw, 0)
            local move = Vector3.zero
            if State.freeCameraButtons.Forward then move += Vector3.new(0, 0, -1) end
            if State.freeCameraButtons.Back then move += Vector3.new(0, 0, 1) end
            if State.freeCameraButtons.Left then move += Vector3.new(-1, 0, 0) end
            if State.freeCameraButtons.Right then move += Vector3.new(1, 0, 0) end
            if State.freeCameraButtons.Up then move += Vector3.new(0, 1, 0) end
            if State.freeCameraButtons.Down then move += Vector3.new(0, -1, 0) end
            if move.Magnitude > 0 then
                State.freeCameraPosition += rotation:VectorToWorldSpace(move.Unit) * (42 * math.min(dt, 0.05))
            end
            cam.CFrame = CFrame.new(State.freeCameraPosition) * rotation
        end
    end
    if State.drivingMode then
        local seat = findMyVehicleSeat()
        local root = seat and (seat.AssemblyRootPart or seat)
        local targetRoot = selected and selected.Character and selected.Character:FindFirstChild("HumanoidRootPart")
        if not seat or not root or root ~= autoDriveRoot or not autoDriveModel or not autoDriveModel.Parent or not targetRoot then
            stopDriving("Piloto automático detenido: vehículo u objetivo no disponible")
        else
            local owns = hasLocalNetworkOwnership(root, true)
            if not owns then
                stopDriving("Se perdió la propiedad de red; piloto automático detenido")
            else
                local goal = getDrivingGoal()
                if goal and drivingLastGoal and (goal - drivingLastGoal).Magnitude > 18
                    and os.clock() >= drivingNextRepath and not drivingPathBusy then
                    requestDrivingPath()
                end
                if not drivingPath and not drivingPathBusy then
                    requestDrivingPath()
                elseif drivingPath and #drivingPath > 0 then
                    local waypoint = drivingPath[drivingWaypointIndex]
                    if waypoint then
                        local delta = waypoint.Position - root.Position
                        local flat = Vector3.new(delta.X, 0, delta.Z)
                        if flat.Magnitude < 8 and drivingWaypointIndex < #drivingPath then
                            drivingWaypointIndex += 1
                            waypoint = drivingPath[drivingWaypointIndex]
                            delta = waypoint.Position - root.Position
                            flat = Vector3.new(delta.X, 0, delta.Z)
                        end
                        local finalDistance = goal and (Vector3.new(goal.X, 0, goal.Z) - Vector3.new(root.Position.X, 0, root.Position.Z)).Magnitude or math.huge
                        if State.drivingMode == "goto" and finalDistance < 11 then
                            stopDriving("Piloto automático llegó cerca del destino")
                        elseif flat.Magnitude > 0.7 then
                            local direction = flat.Unit
                            local rayParams = RaycastParams.new()
                            rayParams.FilterType = Enum.RaycastFilterType.Exclude
                            rayParams.FilterDescendantsInstances = {autoDriveModel, LocalPlayer.Character}
                            rayParams.IgnoreWater = true
                            local obstacle = Workspace:Raycast(root.Position + Vector3.new(0, 2, 0), direction * math.min(11, flat.Magnitude), rayParams)
                            local speed = State.drivingMode == "escort" and 27 or 38
                            if finalDistance < 22 then speed *= math.clamp(finalDistance / 22, 0.18, 1) end
                            if obstacle and obstacle.Instance and obstacle.Instance.CanCollide then
                                speed = 0
                                if os.clock() >= drivingNextRepath and not drivingPathBusy then
                                    drivingPath = nil
                                    requestDrivingPath()
                                end
                            end
                            if autoDriveVelocity then
                                autoDriveVelocity.Velocity = Vector3.new(direction.X * speed, 0, direction.Z * speed)
                            end
                            if autoDriveGyro then
                                autoDriveGyro.CFrame = CFrame.lookAt(root.Position, root.Position + direction)
                            end
                        elseif autoDriveVelocity then
                            autoDriveVelocity.Velocity = Vector3.zero
                        end
                    elseif State.drivingMode == "goto" then
                        stopDriving("Ruta completada")
                    else
                        drivingPath = nil
                        drivingNextRepath = 0
                    end
                end
            end
        end
    end

    if State.remoteDrive then
        local charRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
        if os.clock() >= State.remoteOwnershipNextCheck then
            State.remoteOwnershipValid = State.remoteRoot and hasLocalNetworkOwnership(State.remoteRoot, false, true) or false
            State.remoteOwnershipNextCheck = os.clock() + 0.35
        end
        local currentOwnerOk = State.remoteOwnershipValid
        if not State.remoteRoot or not State.remoteRoot.Parent or not State.remoteModel or not State.remoteModel.Parent then
            stopRemoteDrive("Control remoto detenido: vehículo perdido")
        elseif not charRoot or (charRoot.Position - State.remoteRoot.Position).Magnitude > 75 then
            stopRemoteDrive("Control remoto detenido: te alejaste demasiado del vehículo")
        elseif not currentOwnerOk then
            stopRemoteDrive("Propiedad de red perdida; se retiraron las fuerzas remotas")
        else
            local turnRate = math.rad(105) * math.min(dt, 0.05)
            if State.remoteControls.Left then State.remoteYaw += turnRate end
            if State.remoteControls.Right then State.remoteYaw -= turnRate end
            local forward = Vector3.new(-math.sin(State.remoteYaw), 0, -math.cos(State.remoteYaw))
            local move = Vector3.zero
            if State.remoteControls.Forward then move += forward end
            if State.remoteControls.Back then move -= forward end
            local horizontal = move.Magnitude > 0 and move.Unit * State.remoteSpeed or Vector3.zero
            if State.remoteVelocity then State.remoteVelocity.Velocity = Vector3.new(horizontal.X, 0, horizontal.Z) end
            if State.remoteGyro then State.remoteGyro.CFrame = CFrame.new(State.remoteRoot.Position) * CFrame.Angles(0, State.remoteYaw, 0) end
        end
    end

    if State.vehicleModeIndex > 0 then
        local modeSeat = findMyVehicleSeat()
        if not modeSeat or modeSeat ~= State.vehicleModeSeat then
            if vehicleFlight then stopVehicleFlight("Perfil detenido: cambiaste de vehículo") end
            restoreVehicleMode()
            State.vehicleModeIndex = 0
            if State.vehicleModeButton then
                State.vehicleModeButton.Text = "MODO TRANSFORMER: NORMAL"
                State.vehicleModeButton.BackgroundColor3 = Color3.fromRGB(90, 90, 100)
            end
        elseif State.vehicleModeIndex == 2 and State.vehicleModeGyro and State.vehicleModeRoot and State.vehicleModeRoot.Parent then
            local look = State.vehicleModeRoot.CFrame.LookVector
            local flat = Vector3.new(look.X, 0, look.Z)
            if flat.Magnitude > 0.15 then
                State.vehicleModeGyro.CFrame = CFrame.lookAt(State.vehicleModeRoot.Position, State.vehicleModeRoot.Position + flat.Unit)
            end
        end
    end

    if State.rescueActive then
        if not State.rescueRoot or not State.rescueRoot.Parent or not State.rescueGyro then
            stopVehicleRescue("Rescate detenido: vehículo no disponible")
        else
            local look = State.rescueRoot.CFrame.LookVector
            local flat = Vector3.new(look.X, 0, look.Z)
            if flat.Magnitude < 0.15 then
                local right = State.rescueRoot.CFrame.RightVector
                flat = Vector3.new(right.X, 0, right.Z)
            end
            if flat.Magnitude < 0.15 then flat = Vector3.new(0, 0, -1) end
            State.rescueGyro.CFrame = CFrame.lookAt(State.rescueRoot.Position, State.rescueRoot.Position + flat.Unit)
            pcall(function() State.rescueRoot.AssemblyAngularVelocity = State.rescueRoot.AssemblyAngularVelocity * 0.88 end)
            State.rescueRemaining -= math.min(dt, 0.05)
            if State.rescueRemaining <= 0 then
                stopVehicleRescue("Rescate físico completado; revisa si el coche quedó estable")
            end
        end
    end

    if State.spinningVehicle then
        if not State.spinningVehicle.Parent or not findMyVehicleSeat() then
            State.spinningVehicle = nil
            State.spinRemaining = 0
            State.spinButton.Text = "GIRO 360°: OFF"
            State.spinButton.BackgroundColor3 = Color3.fromRGB(150, 85, 45)
            notify("Giro detenido: vehículo no disponible")
        else
            local stepAngle = math.min(State.spinRemaining, math.rad(540) * math.min(dt, 0.05))
            local pivot = State.spinningVehicle:GetPivot()
            local position = pivot.Position
            local rotationOnly = pivot - position
            local worldYaw = CFrame.new(position) * CFrame.Angles(0, stepAngle, 0) * rotationOnly
            pcall(function()
                State.spinningVehicle:PivotTo(worldYaw)
            end)
            State.spinRemaining -= stepAngle
            if State.spinRemaining <= 0 then
                State.spinningVehicle = nil
                State.spinButton.Text = "GIRO 360°: OFF"
                State.spinButton.BackgroundColor3 = Color3.fromRGB(150, 85, 45)
                notify("Giro 360° completado")
            end
        end
    end
    if State.following then
        local targetChar = selected and selected.Character
        local targetRoot = targetChar and targetChar:FindFirstChild("HumanoidRootPart")
        local myChar = LocalPlayer.Character
        local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
        if targetRoot and myRoot then
            State.orbitAngle = (State.orbitAngle + dt * 7.5) % (math.pi * 2)
            local seat = findMyVehicleSeat()
            local vehicle = seat and seat:FindFirstAncestorOfClass("Model")
            local center = targetRoot.Position
            local radius = vehicle and 11 or 7
            local height = vehicle and 2.5 or 1.5
            local orbitPos = center + Vector3.new(math.cos(State.orbitAngle) * radius, height, math.sin(State.orbitAngle) * radius)
            local mover = vehicle or myChar
            local face = CFrame.lookAt(orbitPos, center)
            pcall(function() mover:PivotTo(face) end)
        else
            stopFollowing("Órbita pausada: personaje no disponible")
            if State.followButton then
                State.followButton.Text = "ÓRBITA LOCA: OFF"
                State.followButton.BackgroundColor3 = Color3.fromRGB(115, 70, 155)
            end
        end
    end

    State.smooth += (dt - State.smooth) * 0.15
    State.elapsed += dt
    if State.elapsed >= 0.3 then
        fps.Text = "FPS: " .. math.floor(1 / State.smooth + 0.5) .. "  |  Frame: " .. math.floor(State.smooth * 1000 + 0.5) .. " ms"
        local pingText = "--"
        pcall(function()
            local item = game:GetService("Stats").Network.ServerStatsItem["Data Ping"]
            pingText = tostring(math.floor(item:GetValue() + 0.5))
        end)
        local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        local stateText = hum and (math.floor(hum.Health) .. " HP / " .. hum:GetState().Name) or "Sin personaje"
        networkStatus.Text = "PING: " .. pingText .. " ms  |  " .. stateText
        State.elapsed = 0
    end
end)

local function cleanup()
    if not State.alive then return end
    State.alive = false
    canoeSequence.active = false
    canoeSequence.token += 1
    State.following = false
    if State.freeCamera then stopFreeCamera() end
    if State.jumpBoostEnabled then setJumpBoostEnabled(false) end
    if State.sprintEnabled then setSprintEnabled(false) end
    State.autoRecoveryEnabled = false
    if State.flightEnabled then stopFlight() end
    if vehicleFlight then stopVehicleFlight() end
    if State.remoteDrive then stopRemoteDrive() end
    if State.rescueActive then stopVehicleRescue() end
    if State.vehicleModeIndex > 0 then
        if vehicleFlight then stopVehicleFlight() end
        restoreVehicleMode()
        State.vehicleModeIndex = 0
    end
    State.spinningVehicle = nil
    State.spinRemaining = 0
    State.turboEnabled = false
    restoreTurboSeat(State.turboSeat)
    State.turboSeat = nil
    stopDriving()
    local cam = Workspace.CurrentCamera
    local myHum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    if cam and myHum then cam.CameraSubject = myHum end
    for _, c in ipairs(connections) do pcall(function() c:Disconnect() end) end
    for _, c in ipairs(playerButtonConnections) do pcall(function() c:Disconnect() end) end
    table.clear(playerButtonConnections)
    clearHighlight()
    for _, restore in ipairs(State.optimizerRestorers) do pcall(restore) end
    for obj, props in pairs(saved) do
        if obj and obj.Parent then
            for prop, value in pairs(props) do pcall(function() obj[prop] = value end) end
        end
    end
    if gui then gui:Destroy() end
end
button("CERRAR / RESTAURAR", 0, Color3.fromRGB(130, 45, 55), cleanup).Visible = false
_G.BROOKHAVEN_HUB_STOP = cleanup
print("[BROOKHAVEN PRIME KAL-EL] v8.9.5 cargado. STOP: _G.BROOKHAVEN_HUB_STOP()")
