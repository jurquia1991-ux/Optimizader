-- OPTIMIZADER | ULTRA POTATO v9 - CARTON MONOCHROME + FPS HUD
-- Client-side visual optimization and local FPS counter.
-- Does not change actual render resolution or server-side performance.

if _G.OPTIMIZADER_STOP then pcall(_G.OPTIMIZADER_STOP) end

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")

local CONFIG = {
    RENDER_DISTANCE = 160,
    CULL_INTERVAL = 3.5,
    BATCH_SIZE = 250,
    HIDE_WATER = true,
    CARTON_COLOR = Color3.fromRGB(145, 145, 145),
    FPS_SMOOTHING = 0.18,
}

local alive = true
local connections = {}
local optimized = setmetatable({}, {__mode = "k"})
local pendingLookup = setmetatable({}, {__mode = "k"})
local trackedLookup = setmetatable({}, {__mode = "k"})
local originalTransparency = setmetatable({}, {__mode = "k"})
local pending, queueHead, queueTail = {}, 1, 0
local trackedParts = {}
local player = Players.LocalPlayer

local function connect(signal, callback)
    local c = signal:Connect(callback)
    connections[#connections + 1] = c
    return c
end

local function protectedPart(part)
    local node = part.Parent
    while node and node ~= Workspace do
        if node:IsA("Model") and (node:FindFirstChildOfClass("Humanoid")
            or node:FindFirstChildOfClass("VehicleSeat")
            or node:FindFirstChildOfClass("Seat")) then
            return true
        end
        if node:IsA("Tool") then return true end
        node = node.Parent
    end
    return false
end

local function track(part)
    if part.Anchored and not part.CanCollide and not trackedLookup[part]
        and not protectedPart(part) then
        trackedLookup[part] = true
        trackedParts[#trackedParts + 1] = part
    end
end

local function optimize(obj)
    if not alive or not obj or optimized[obj] then return end
    optimized[obj] = true

    if obj:IsA("BasePart") then
        track(obj)
        pcall(function()
            obj.CastShadow = false
            obj.Reflectance = 0
            if not protectedPart(obj) then
                obj.Color = CONFIG.CARTON_COLOR
                obj.Material = Enum.Material.Plastic
                obj.MaterialVariant = ""
            end
            if obj:IsA("MeshPart") then
                obj.RenderFidelity = Enum.RenderFidelity.Performance
            end
        end)
    elseif obj:IsA("PostEffect") then
        pcall(function() obj.Enabled = false end)
    elseif obj:IsA("ParticleEmitter") or obj:IsA("Trail")
        or obj:IsA("Beam") or obj:IsA("Fire")
        or obj:IsA("Smoke") or obj:IsA("Sparkles") then
        pcall(function() obj.Enabled = false end)
    elseif obj:IsA("PointLight") or obj:IsA("SpotLight")
        or obj:IsA("SurfaceLight") then
        pcall(function()
            obj.Enabled = false
            obj.Shadows = false
        end)
    elseif obj:IsA("Highlight") then
        pcall(function() obj.Enabled = false end)
    elseif obj:IsA("Decal") or obj:IsA("Texture")
        or obj:IsA("SurfaceAppearance") then
        pcall(function() obj:Destroy() end)
    elseif obj:IsA("Atmosphere") then
        pcall(function()
            obj.Density = 0
            obj.Haze = 0
            obj.Glare = 0
        end)
    elseif obj:IsA("Clouds") then
        pcall(function() obj.Enabled = false end)
    elseif obj:IsA("Sky") then
        pcall(function()
            obj.CelestialBodiesShown = false
            obj.StarCount = 0
        end)
    end
end

local function enqueue(obj)
    if alive and obj and not optimized[obj] and not pendingLookup[obj] then
        pendingLookup[obj] = true
        queueTail += 1
        pending[queueTail] = obj
    end
end

local function restore(part)
    local old = originalTransparency[part]
    if old ~= nil then
        pcall(function() part.LocalTransparencyModifier = old end)
        originalTransparency[part] = nil
    end
end

pcall(function()
    local rendering = settings().Rendering
    rendering.QualityLevel = Enum.QualityLevel.Level01
    rendering.MeshPartDetailLevel = Enum.MeshPartDetailLevel.Level01
end)

pcall(function()
    Lighting.GlobalShadows = false
    Lighting.EnvironmentDiffuseScale = 0
    Lighting.EnvironmentSpecularScale = 0
    Lighting.Brightness = 1
    Lighting.FogEnd = 1000000
    Lighting.ShadowSoftness = 0
    Lighting.Ambient = Color3.fromRGB(130, 130, 130)
    Lighting.OutdoorAmbient = Color3.fromRGB(130, 130, 130)
end)

pcall(function()
    local terrain = Workspace.Terrain
    terrain.Decoration = false
    terrain.WaterWaveSize = 0
    terrain.WaterWaveSpeed = 0
    terrain.WaterReflectance = 0
    if CONFIG.HIDE_WATER then terrain.WaterTransparency = 1 end
end)

for _, obj in ipairs(Lighting:GetDescendants()) do enqueue(obj) end
for _, obj in ipairs(Workspace:GetDescendants()) do enqueue(obj) end
connect(Workspace.DescendantAdded, enqueue)
connect(Lighting.DescendantAdded, enqueue)

task.spawn(function()
    while alive do
        local count = 0
        while queueHead <= queueTail and count < CONFIG.BATCH_SIZE do
            local obj = pending[queueHead]
            pending[queueHead] = nil
            queueHead += 1
            if obj then
                pendingLookup[obj] = nil
                optimize(obj)
            end
            count += 1
        end
        if queueHead > queueTail then
            pending = {}
            queueHead, queueTail = 1, 0
            task.wait(0.35)
        else
            task.wait()
        end
    end
end)

task.spawn(function()
    while alive do
        task.wait(CONFIG.CULL_INTERVAL)
        local camera = Workspace.CurrentCamera
        if camera then
            local pos = camera.CFrame.Position
            local remaining = {}
            for i, part in ipairs(trackedParts) do
                if part and part.Parent then
                    if protectedPart(part) or not part.Anchored or part.CanCollide then
                        restore(part)
                        trackedLookup[part] = nil
                    else
                        local delta = part.Position - pos
                        local limit = CONFIG.RENDER_DISTANCE + part.Size.Magnitude * 0.5
                        if delta:Dot(delta) > limit * limit then
                            if originalTransparency[part] == nil then
                                originalTransparency[part] = part.LocalTransparencyModifier
                            end
                            pcall(function() part.LocalTransparencyModifier = 1 end)
                        else
                            restore(part)
                        end
                        remaining[#remaining + 1] = part
                    end
                else
                    trackedLookup[part] = nil
                    originalTransparency[part] = nil
                end
                if i % CONFIG.BATCH_SIZE == 0 then task.wait() end
            end
            trackedParts = remaining
        end
    end
end)

-- Compact FPS HUD. Uses smoothed RenderStepped delta time.
local screenGui
pcall(function()
    screenGui = Instance.new("ScreenGui")
    screenGui.Name = "OptimizaderFPS"
    screenGui.ResetOnSpawn = false
    screenGui.IgnoreGuiInset = true
    screenGui.DisplayOrder = 999
    screenGui.Parent = player:WaitForChild("PlayerGui")

    local panel = Instance.new("Frame")
    panel.Name = "Panel"
    panel.Size = UDim2.fromOffset(132, 42)
    panel.Position = UDim2.new(1, -145, 0, 12)
    panel.BackgroundColor3 = Color3.fromRGB(18, 18, 18)
    panel.BackgroundTransparency = 0.12
    panel.BorderSizePixel = 0
    panel.Parent = screenGui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = panel

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(150, 150, 150)
    stroke.Thickness = 1
    stroke.Transparency = 0.25
    stroke.Parent = panel

    local label = Instance.new("TextLabel")
    label.Name = "FPS"
    label.Size = UDim2.new(1, -10, 1, 0)
    label.Position = UDim2.fromOffset(5, 0)
    label.BackgroundTransparency = 1
    label.Font = Enum.Font.GothamBold
    label.Text = "FPS: --"
    label.TextColor3 = Color3.fromRGB(235, 235, 235)
    label.TextSize = 17
    label.TextXAlignment = Enum.TextXAlignment.Center
    label.Parent = panel

    local smoothedDt = 1 / 60
    local elapsed = 0
    local frameCount = 0
    connect(RunService.RenderStepped, function(dt)
        if not alive or dt <= 0 then return end
        smoothedDt = smoothedDt + (dt - smoothedDt) * CONFIG.FPS_SMOOTHING
        elapsed += dt
        frameCount += 1
        if elapsed >= 0.4 then
            local fps = math.floor((1 / smoothedDt) + 0.5)
            label.Text = "FPS: " .. tostring(fps)
            elapsed = 0
            frameCount = 0
        end
    end)
end)

_G.OPTIMIZADER_STOP = function()
    if not alive then return end
    alive = false
    for _, c in ipairs(connections) do pcall(function() c:Disconnect() end) end
    for part in pairs(originalTransparency) do restore(part) end
    if screenGui then pcall(function() screenGui:Destroy() end) end
    trackedParts = {}
    pending = {}
    print("[OPTIMIZADER] Detenido; HUD eliminado y objetos ocultos restaurados.")
end

print("[OPTIMIZADER] v9 CARTON MONOCHROME + FPS HUD activado")
print("[OPTIMIZADER] Para detener: _G.OPTIMIZADER_STOP()")
