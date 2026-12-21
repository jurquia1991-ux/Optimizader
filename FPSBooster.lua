-- OPTIMIZADER v11 | COLOR TURBO + CONTROL PANEL
-- Client-side visual optimization. Roblox does not expose a supported render-scale setter.
if _G.OPTIMIZADER_STOP then pcall(_G.OPTIMIZADER_STOP) end

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local alive = true
local connections = {}
local saved = setmetatable({}, {__mode = "k"})
local processed = setmetatable({}, {__mode = "k"})
local queued = setmetatable({}, {__mode = "k"})
local queue, head, tail = {}, 1, 0
local tracked, trackedSet = {}, setmetatable({}, {__mode = "k"})
local hiddenOriginal = setmetatable({}, {__mode = "k"})
local screenGui, fpsLabel, panel, statusLabel
local cullingEnabled = true
local effectsDisabled = true
local minimized = false
local DISTANCE = 175
local BATCH_SIZE = 180
local CULL_INTERVAL = 2.5

local function connect(signal, fn)
    local c = signal:Connect(fn)
    connections[#connections + 1] = c
    return c
end

local function save(obj, prop)
    if not saved[obj] then saved[obj] = {} end
    if saved[obj][prop] == nil then
        local ok, value = pcall(function() return obj[prop] end)
        if ok then saved[obj][prop] = value end
    end
end

local function setProp(obj, prop, value)
    save(obj, prop)
    pcall(function() obj[prop] = value end)
end

local function isProtected(obj)
    local node = obj
    while node and node ~= Workspace do
        if node:IsA("Model") and (node:FindFirstChildOfClass("Humanoid")
            or node:FindFirstChildOfClass("VehicleSeat")
            or node:FindFirstChildOfClass("Seat")) then return true end
        if node:IsA("Tool") then return true end
        node = node.Parent
    end
    return false
end

local function track(part)
    if part.Anchored and not part.CanCollide and not isProtected(part) and not trackedSet[part] then
        trackedSet[part] = true
        tracked[#tracked + 1] = part
    end
end

local function optimize(obj)
    if not alive or not obj or processed[obj] then return end
    processed[obj] = true
    if isProtected(obj) then return end

    if obj:IsA("BasePart") then
        track(obj)
        setProp(obj, "CastShadow", false)
        setProp(obj, "Reflectance", 0)
        if obj:IsA("MeshPart") then
            setProp(obj, "RenderFidelity", Enum.RenderFidelity.Performance)
        end
    elseif effectsDisabled then
        if obj:IsA("PostEffect") or obj:IsA("ParticleEmitter") or obj:IsA("Trail")
            or obj:IsA("Beam") or obj:IsA("Fire") or obj:IsA("Smoke")
            or obj:IsA("Sparkles") or obj:IsA("Highlight") then
            setProp(obj, "Enabled", false)
        elseif obj:IsA("PointLight") or obj:IsA("SpotLight") or obj:IsA("SurfaceLight") then
            setProp(obj, "Enabled", false)
            setProp(obj, "Shadows", false)
        elseif obj:IsA("Clouds") then
            setProp(obj, "Enabled", false)
        end
    end
end

local function enqueue(obj)
    if alive and obj and not processed[obj] and not queued[obj] then
        queued[obj] = true
        tail += 1
        queue[tail] = obj
    end
end

local function restoreHidden(part)
    local old = hiddenOriginal[part]
    if old ~= nil then
        pcall(function() part.LocalTransparencyModifier = old end)
        hiddenOriginal[part] = nil
    end
end

local function setCulling(on)
    cullingEnabled = on
    if not on then
        for part in pairs(hiddenOriginal) do restoreHidden(part) end
    end
    if statusLabel then statusLabel.Text = "Ocultación lejana: " .. (on and "ON" or "OFF") end
end

local function setEffects(on)
    effectsDisabled = on
    if on then
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if obj:IsA("PostEffect") or obj:IsA("ParticleEmitter") or obj:IsA("Trail")
                or obj:IsA("Beam") or obj:IsA("Fire") or obj:IsA("Smoke")
                or obj:IsA("Sparkles") or obj:IsA("Highlight")
                or obj:IsA("PointLight") or obj:IsA("SpotLight") or obj:IsA("SurfaceLight")
                or obj:IsA("Clouds") then
                processed[obj] = nil
                optimize(obj)
            end
        end
        for _, obj in ipairs(Lighting:GetDescendants()) do
            processed[obj] = nil
            optimize(obj)
        end
    else
        for obj, props in pairs(saved) do
            if obj and obj.Parent then
                for prop, value in pairs(props) do
                    if prop == "Enabled" or prop == "Shadows" then
                        pcall(function() obj[prop] = value end)
                    end
                end
            end
        end
    end
end

pcall(function()
    local rendering = settings().Rendering
    rendering.QualityLevel = Enum.QualityLevel.Level01
    rendering.MeshPartDetailLevel = Enum.MeshPartDetailLevel.Level01
end)

pcall(function()
    setProp(Lighting, "GlobalShadows", false)
    setProp(Lighting, "EnvironmentDiffuseScale", 0)
    setProp(Lighting, "EnvironmentSpecularScale", 0)
    setProp(Lighting, "ShadowSoftness", 0)
end)

local terrain = Workspace:FindFirstChildOfClass("Terrain")
if terrain then
    setProp(terrain, "Decoration", false)
    setProp(terrain, "WaterWaveSize", 0)
    setProp(terrain, "WaterWaveSpeed", 0)
    setProp(terrain, "WaterReflectance", 0)
end

for _, obj in ipairs(Workspace:GetDescendants()) do enqueue(obj) end
for _, obj in ipairs(Lighting:GetDescendants()) do enqueue(obj) end
connect(Workspace.DescendantAdded, enqueue)
connect(Lighting.DescendantAdded, enqueue)

task.spawn(function()
    while alive do
        local count = 0
        while head <= tail and count < BATCH_SIZE do
            local obj = queue[head]
            queue[head] = nil
            head += 1
            if obj then queued[obj] = nil; optimize(obj) end
            count += 1
        end
        if head > tail then
            queue = {}
            head, tail = 1, 0
            task.wait(0.25)
        else
            task.wait()
        end
    end
end)

task.spawn(function()
    while alive do
        task.wait(CULL_INTERVAL)
        if cullingEnabled then
            local camera = Workspace.CurrentCamera
            if camera then
                local pos = camera.CFrame.Position
                local keep = {}
                for i = 1, #tracked do
                    local part = tracked[i]
                    if part and part.Parent then
                        if isProtected(part) or part.CanCollide or not part.Anchored then
                            restoreHidden(part)
                            trackedSet[part] = nil
                        else
                            local limit = DISTANCE + part.Size.Magnitude * 0.5
                            local offset = part.Position - pos
                            if offset:Dot(offset) > limit * limit then
                                if hiddenOriginal[part] == nil then
                                    hiddenOriginal[part] = part.LocalTransparencyModifier
                                end
                                pcall(function() part.LocalTransparencyModifier = 1 end)
                            else
                                restoreHidden(part)
                            end
                            keep[#keep + 1] = part
                        end
                    else
                        trackedSet[part] = nil
                        hiddenOriginal[part] = nil
                    end
                    if i % BATCH_SIZE == 0 then task.wait() end
                end
                tracked = keep
            end
        end
    end
end)

-- Colorful control panel.
pcall(function()
    screenGui = Instance.new("ScreenGui")
    screenGui.Name = "OptimizaderControlPanel"
    screenGui.ResetOnSpawn = false
    screenGui.IgnoreGuiInset = true
    screenGui.DisplayOrder = 10000
    screenGui.Parent = player:WaitForChild("PlayerGui")

    panel = Instance.new("Frame")
    panel.Name = "Main"
    panel.Size = UDim2.fromOffset(236, 218)
    panel.Position = UDim2.new(0, 18, 0.5, -109)
    panel.BackgroundColor3 = Color3.fromRGB(20, 23, 34)
    panel.BorderSizePixel = 0
    panel.Parent = screenGui
    Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 12)
    local outline = Instance.new("UIStroke", panel)
    outline.Color = Color3.fromRGB(0, 190, 255)
    outline.Thickness = 1.5

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -48, 0, 34)
    title.Position = UDim2.fromOffset(12, 5)
    title.BackgroundTransparency = 1
    title.Text = "⚡ OPTIMIZADER v11"
    title.TextColor3 = Color3.fromRGB(80, 210, 255)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 16
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = panel

    local minimize = Instance.new("TextButton")
    minimize.Size = UDim2.fromOffset(30, 28)
    minimize.Position = UDim2.new(1, -39, 0, 7)
    minimize.Text = "—"
    minimize.TextSize = 18
    minimize.Font = Enum.Font.GothamBold
    minimize.TextColor3 = Color3.new(1,1,1)
    minimize.BackgroundColor3 = Color3.fromRGB(55, 65, 85)
    minimize.Parent = panel
    Instance.new("UICorner", minimize).CornerRadius = UDim.new(0, 7)

    fpsLabel = Instance.new("TextLabel")
    fpsLabel.Size = UDim2.new(1, -24, 0, 32)
    fpsLabel.Position = UDim2.fromOffset(12, 42)
    fpsLabel.BackgroundColor3 = Color3.fromRGB(31, 38, 53)
    fpsLabel.Text = "FPS: --  |  -- ms"
    fpsLabel.TextColor3 = Color3.fromRGB(100, 255, 160)
    fpsLabel.Font = Enum.Font.GothamBold
    fpsLabel.TextSize = 16
    fpsLabel.Parent = panel
    Instance.new("UICorner", fpsLabel).CornerRadius = UDim.new(0, 7)

    local function makeButton(text, y, color, callback)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(1, -24, 0, 31)
        b.Position = UDim2.fromOffset(12, y)
        b.BackgroundColor3 = color
        b.TextColor3 = Color3.new(1,1,1)
        b.Text = text
        b.Font = Enum.Font.GothamBold
        b.TextSize = 13
        b.AutoButtonColor = true
        b.Parent = panel
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)
        connect(b.Activated, callback)
        return b
    end

    local cullButton, effectButton
    cullButton = makeButton("Ocultación lejana: ON", 82, Color3.fromRGB(38, 110, 180), function()
        setCulling(not cullingEnabled)
        cullButton.Text = "Ocultación lejana: " .. (cullingEnabled and "ON" or "OFF")
        cullButton.BackgroundColor3 = cullingEnabled and Color3.fromRGB(38,110,180) or Color3.fromRGB(70,75,90)
    end)
    effectButton = makeButton("Efectos reducidos: ON", 119, Color3.fromRGB(105, 65, 175), function()
        setEffects(not effectsDisabled)
        effectButton.Text = "Efectos reducidos: " .. (effectsDisabled and "ON" or "OFF")
        effectButton.BackgroundColor3 = effectsDisabled and Color3.fromRGB(105,65,175) or Color3.fromRGB(70,75,90)
    end)

    statusLabel = Instance.new("TextLabel")
    statusLabel.Size = UDim2.new(1, -24, 0, 22)
    statusLabel.Position = UDim2.fromOffset(12, 156)
    statusLabel.BackgroundTransparency = 1
    statusLabel.Text = "Modo color: ACTIVADO"
    statusLabel.TextColor3 = Color3.fromRGB(255, 205, 95)
    statusLabel.Font = Enum.Font.Gotham
    statusLabel.TextSize = 11
    statusLabel.Parent = panel

    local stopButton = makeButton("DETENER OPTIMIZADER", 181, Color3.fromRGB(190, 55, 65), function()
        if _G.OPTIMIZADER_STOP then _G.OPTIMIZADER_STOP() end
    end)

    connect(minimize.Activated, function()
        minimized = not minimized
        for _, child in ipairs(panel:GetChildren()) do
            if child ~= minimize and child ~= title and child:IsA("GuiObject") then
                child.Visible = not minimized
            end
        end
        panel.Size = minimized and UDim2.fromOffset(236, 42) or UDim2.fromOffset(236, 218)
        minimize.Text = minimized and "+" or "—"
    end)

    -- Drag panel with touch or mouse.
    local dragging, dragStart, startPos
    connect(panel.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = panel.Position
        end
    end)
    connect(UserInputService.InputChanged, function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
    connect(UserInputService.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then dragging = false end
    end)
end)

local smoothDt = 1 / 60
local elapsed = 0
connect(RunService.RenderStepped, function(dt)
    if not alive or dt <= 0 then return end
    smoothDt += (dt - smoothDt) * 0.17
    elapsed += dt
    if elapsed >= 0.25 and fpsLabel then
        fpsLabel.Text = "FPS: " .. math.floor(1 / smoothDt + 0.5)
            .. "  |  " .. math.floor(smoothDt * 1000 + 0.5) .. " ms"
        elapsed = 0
    end
end)

_G.OPTIMIZADER_STOP = function()
    if not alive then return end
    alive = false
    for _, c in ipairs(connections) do pcall(function() c:Disconnect() end) end
    for part in pairs(hiddenOriginal) do restoreHidden(part) end
    for obj, props in pairs(saved) do
        if obj and obj.Parent then
            for prop, value in pairs(props) do
                pcall(function() obj[prop] = value end)
            end
        end
    end
    if screenGui then pcall(function() screenGui:Destroy() end) end
    tracked, queue = {}, {}
    print("[OPTIMIZADER] Detenido; propiedades restauradas cuando fue posible.")
end

print("[OPTIMIZADER] v11 COLOR TURBO + PANEL activado")
print("[OPTIMIZADER] STOP: _G.OPTIMIZADER_STOP()")
