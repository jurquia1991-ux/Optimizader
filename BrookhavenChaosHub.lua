-- BROOKHAVEN CHAOS HUB v2.4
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
local orbitVehicleClone = nil
local vehicleOrbitAngle = 0
local vehicleOrbitButton
local followButton
local drivingMode = nil -- "goto" or "escort"
local spectating = false
local savedCameraSubject = nil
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
main.Size = UDim2.new(0.5, 0, 1, 0)
main.Position = UDim2.new(0.25, 0, 0, 0)
main.BackgroundColor3 = Color3.fromRGB(18, 19, 24)
main.BorderSizePixel = 0
main.Active = true
main.Parent = gui
Instance.new("UICorner", main).CornerRadius = UDim.new(0, 12)
local border = Instance.new("UIStroke", main)
border.Color = Color3.fromRGB(155, 75, 255)
border.Thickness = 1.5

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
    x.Parent = main
    return x
end

local title = label("BROOKHAVEN HUB  •  v2.3", 7, 28, 16)
title.TextColor3 = Color3.fromRGB(195, 135, 255)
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

local fps = label("FPS: --   |   Ping visual: -- ms", 40, 24, 12)
fps.TextColor3 = Color3.fromRGB(120, 255, 170)
local section = label("JUGADORES / VEHÍCULO", 70, 22, 12)
section.TextColor3 = Color3.fromRGB(195, 135, 255)

local selectedText = label("Objetivo: ninguno", 94, 22, 12)
selectedText.TextColor3 = Color3.fromRGB(255, 220, 130)

local list = Instance.new("ScrollingFrame")
list.Size = UDim2.new(1, -20, 0, 92)
list.Position = UDim2.fromOffset(10, 118)
list.BackgroundColor3 = Color3.fromRGB(29, 30, 39)
list.BorderSizePixel = 0
list.ScrollBarThickness = 4
list.CanvasSize = UDim2.new()
list.Parent = main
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
    b.Parent = main
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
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

button("SALTO DE ESCAPE", 321, Color3.fromRGB(35, 125, 95), function()
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then
        hum.Jump = true
        if hum.UseJumpPower then hum.JumpPower = math.max(hum.JumpPower, 75)
        else hum.JumpHeight = math.max(hum.JumpHeight, 12) end
        notify("Salto activado para tu personaje")
    else notify("Personaje no disponible") end
end)

local cameraButton, autoDriveButton, escortButton
cameraButton = button("CÁMARA ESPÍA: OFF", 356, Color3.fromRGB(85, 75, 135), function()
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

autoDriveButton = button("CONDUCIR HACIA OBJETIVO", 391, Color3.fromRGB(45, 105, 150), function()
    if drivingMode == "goto" then stopDriving("Conducción automática detenida"); autoDriveButton.Text = "CONDUCIR HACIA OBJETIVO"; return end
    if not selected or not selected.Character or not selected.Character:FindFirstChild("HumanoidRootPart") then
        notify("Selecciona un jugador con personaje"); return
    end
    if not findMyVehicleSeat() then notify("Debes estar sentado en tu propio vehículo"); return end
    drivingMode = "goto"
    autoDriveButton.Text = "DETENER CONDUCCIÓN"
    notify("Conduciendo hacia el objetivo; mantén libre el camino")
end)

escortButton = button("MODO ESCOLTA EN VEHÍCULO: OFF", 426, Color3.fromRGB(45, 105, 150), function()
    if drivingMode == "escort" then stopDriving("Modo escolta desactivado"); escortButton.Text = "MODO ESCOLTA EN VEHÍCULO: OFF"; return end
    if not selected or not selected.Character or not selected.Character:FindFirstChild("HumanoidRootPart") then
        notify("Selecciona un jugador con personaje"); return
    end
    if not findMyVehicleSeat() then notify("Debes estar sentado en tu propio vehículo"); return end
    drivingMode = "escort"
    escortButton.Text = "DETENER ESCOLTA"
    notify("Escoltando detrás de " .. selected.DisplayName)
end)

local function clearOrbitVehicle()
    if orbitVehicleClone then
        pcall(function() orbitVehicleClone:Destroy() end)
        orbitVehicleClone = nil
    end
end

vehicleOrbitButton = button("VEHÍCULO ORBITAL: OFF", 461, Color3.fromRGB(145, 85, 45), function()
    if orbitVehicleClone then
        clearOrbitVehicle()
        vehicleOrbitButton.Text = "VEHÍCULO ORBITAL: OFF"
        notify("Vehículo orbital visual detenido")
        return
    end
    if not selected or not selected.Character or not selected.Character:FindFirstChild("HumanoidRootPart") then
        notify("Selecciona primero al jugador objetivo")
        return
    end
    local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    if not myRoot then notify("Tu personaje no está disponible"); return end

    local chosenModel, bestDistance = nil, math.huge
    local checked = {}
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("VehicleSeat") and obj.Occupant == nil then
            local model = obj:FindFirstAncestorOfClass("Model")
            if model and not checked[model] then
                checked[model] = true
                local ok, distance = pcall(function()
                    return (model:GetPivot().Position - myRoot.Position).Magnitude
                end)
                if ok and distance < bestDistance and distance < 180 then
                    chosenModel, bestDistance = model, distance
                end
            end
        end
    end
    if not chosenModel then
        notify("Acércate a un vehículo desocupado y vuelve a intentar")
        return
    end

    local ok, clone = pcall(function() return chosenModel:Clone() end)
    if not ok or not clone then
        notify("No se pudo crear la copia visual del vehículo")
        return
    end
    for _, item in ipairs(clone:GetDescendants()) do
        if item:IsA("Script") or item:IsA("LocalScript") or item:IsA("ModuleScript") then
            item:Destroy()
        elseif item:IsA("BasePart") then
            item.Anchored = true
            item.CanCollide = false
            item.CanTouch = false
            item.CanQuery = false
        end
    end
    clone.Name = "BrookhavenLocalOrbitVehicle"
    clone.Parent = Workspace
    orbitVehicleClone = clone
    vehicleOrbitAngle = 0
    vehicleOrbitButton.Text = "DETENER VEHÍCULO ORBITAL"
    notify("Copia visual orbitando al objetivo; no empuja ni golpea")
end)

local effectsButton = button("REDUCIR EFECTOS: OFF", 495, Color3.fromRGB(45, 105, 80), function()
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
    effectsButton.Text = "REDUCIR EFECTOS: " .. (effectsOn and "ON" or "OFF")
    notify(effectsOn and "Efectos locales reducidos" or "Efectos restaurados")
end)

local restoreButton = button("GRÁFICOS MÍNIMOS", 525, Color3.fromRGB(80, 80, 95), function()
    local ok = pcall(function()
        settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
        settings().Rendering.MeshPartDetailLevel = Enum.MeshPartDetailLevel.Level01
    end)
    set(Lighting, "GlobalShadows", false)
    set(Lighting, "EnvironmentDiffuseScale", 0)
    set(Lighting, "EnvironmentSpecularScale", 0)
    notify(ok and "Calidad mínima solicitada" or "Algunos ajustes gráficos no están disponibles")
end)

-- Panel is slightly taller to fit controls; make it scroll-friendly on small screens.
main.Size = UDim2.new(0.5, 0, 1, 0)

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
    main.Size = minimized and UDim2.new(0.5, 0, 0, 42) or UDim2.new(0.5, 0, 1, 0)
    minimize.Text = minimized and "+" or "—"
end)

local smooth, elapsed = 1/60, 0
conn(RunService.RenderStepped, function(dt)
    if not alive or dt <= 0 then return end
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
    if orbitVehicleClone then
        local targetRoot = selected and selected.Character and selected.Character:FindFirstChild("HumanoidRootPart")
        if targetRoot and orbitVehicleClone.Parent then
            vehicleOrbitAngle = (vehicleOrbitAngle + dt * 2.8) % (math.pi * 2)
            local radius = 13
            local position = targetRoot.Position + Vector3.new(math.cos(vehicleOrbitAngle) * radius, 2, math.sin(vehicleOrbitAngle) * radius)
            local facing = CFrame.lookAt(position, targetRoot.Position)
            pcall(function() orbitVehicleClone:PivotTo(facing) end)
        else
            clearOrbitVehicle()
            if vehicleOrbitButton then vehicleOrbitButton.Text = "VEHÍCULO ORBITAL: OFF" end
            notify("Vehículo orbital detenido: objetivo no disponible")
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
        elapsed = 0
    end
end)

local function cleanup()
    if not alive then return end
    alive = false
    following = false
    clearOrbitVehicle()
    stopDriving()
    local cam = Workspace.CurrentCamera
    local myHum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    if cam and myHum then cam.CameraSubject = myHum end
    for _, c in ipairs(connections) do pcall(function() c:Disconnect() end) end
    clearHighlight()
    for obj, props in pairs(saved) do
        if obj and obj.Parent then
            for prop, value in pairs(props) do pcall(function() obj[prop] = value end) end
        end
    end
    if gui then gui:Destroy() end
end
button("CERRAR / RESTAURAR", 0, Color3.fromRGB(130, 45, 55), cleanup).Visible = false
_G.BROOKHAVEN_HUB_STOP = cleanup
print("[BROOKHAVEN HUB] v2.4 cargado. STOP: _G.BROOKHAVEN_HUB_STOP()")
