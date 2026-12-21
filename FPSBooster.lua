-- OPTIMIZADER v10 | MONOCHROME TURBO + FPS HUD
-- Client-side visual changes only. No true render-resolution control.
-- Non-destructive approach: original properties are saved and restored on STOP.

if _G.OPTIMIZADER_STOP then pcall(_G.OPTIMIZADER_STOP) end

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local CONFIG = {
    DISTANCE = 145,
    CULL_INTERVAL = 2.5,
    BATCH_SIZE = 220,
    HUD_UPDATE = 0.25,
    FPS_SMOOTHING = 0.16,
}

local player = Players.LocalPlayer
local alive = true
local connections = {}
local queue, head, tail = {}, 1, 0
local queued = setmetatable({}, {__mode = "k"})
local processed = setmetatable({}, {__mode = "k"})
local saved = setmetatable({}, {__mode = "k"})
local tracked, trackedSet = {}, setmetatable({}, {__mode = "k"})
local hiddenOriginal = setmetatable({}, {__mode = "k"})
local screenGui
local monoEffect

local function connect(signal, fn)
    local c = signal:Connect(fn)
    connections[#connections + 1] = c
    return c
end

local function save(obj, key)
    if not saved[obj] then saved[obj] = {} end
    local bucket = saved[obj]
    if bucket[key] == nil then
        local ok, value = pcall(function() return obj[key] end)
        if ok then bucket[key] = value end
    end
end

local function setSaved(obj, key, value)
    save(obj, key)
    pcall(function() obj[key] = value end)
end

local function isProtected(obj)
    local node = obj
    while node and node ~= Workspace do
        if node:IsA("Model") then
            if node:FindFirstChildOfClass("Humanoid")
                or node:FindFirstChildOfClass("VehicleSeat")
                or node:FindFirstChildOfClass("Seat") then
                return true
            end
        end
        if node:IsA("Tool") then return true end
        node = node.Parent
    end
    return false
end

local function gray(color)
    local luminance = 0.299 * color.R + 0.587 * color.G + 0.114 * color.B
    return Color3.new(luminance, luminance, luminance)
end

local function track(part)
    if part.Anchored and not part.CanCollide and not isProtected(part)
        and not trackedSet[part] then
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
        setSaved(obj, "CastShadow", false)
        setSaved(obj, "Reflectance", 0)
        setSaved(obj, "Color", gray(obj.Color))
        setSaved(obj, "Material", Enum.Material.Plastic)
        pcall(function()
            if obj.MaterialVariant ~= "" then
                save(obj, "MaterialVariant")
                obj.MaterialVariant = ""
            end
        end)
        if obj:IsA("MeshPart") then
            setSaved(obj, "RenderFidelity", Enum.RenderFidelity.Performance)
        end
    elseif obj:IsA("PostEffect") then
        if obj ~= monoEffect then setSaved(obj, "Enabled", false) end
    elseif obj:IsA("ParticleEmitter") or obj:IsA("Trail")
        or obj:IsA("Beam") or obj:IsA("Fire")
        or obj:IsA("Smoke") or obj:IsA("Sparkles") then
        setSaved(obj, "Enabled", false)
    elseif obj:IsA("PointLight") or obj:IsA("SpotLight")
        or obj:IsA("SurfaceLight") then
        setSaved(obj, "Enabled", false)
        setSaved(obj, "Shadows", false)
    elseif obj:IsA("Highlight") then
        setSaved(obj, "Enabled", false)
    elseif obj:IsA("Decal") or obj:IsA("Texture") then
        setSaved(obj, "Transparency", 1)
    elseif obj:IsA("Atmosphere") then
        setSaved(obj, "Density", 0)
        setSaved(obj, "Haze", 0)
        setSaved(obj, "Glare", 0)
    elseif obj:IsA("Clouds") then
        setSaved(obj, "Enabled", false)
    elseif obj:IsA("Sky") then
        setSaved(obj, "CelestialBodiesShown", false)
        setSaved(obj, "StarCount", 0)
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

pcall(function()
    local render = settings().Rendering
    render.QualityLevel = Enum.QualityLevel.Level01
    render.MeshPartDetailLevel = Enum.MeshPartDetailLevel.Level01
end)

pcall(function()
    save(Lighting, "GlobalShadows")
    save(Lighting, "EnvironmentDiffuseScale")
    save(Lighting, "EnvironmentSpecularScale")
    save(Lighting, "Brightness")
    save(Lighting, "FogEnd")
    save(Lighting, "ShadowSoftness")
    Lighting.GlobalShadows = false
    Lighting.EnvironmentDiffuseScale = 0
    Lighting.EnvironmentSpecularScale = 0
    Lighting.Brightness = 1
    Lighting.FogEnd = 1000000
    Lighting.ShadowSoftness = 0
end)

local terrain = Workspace:FindFirstChildOfClass("Terrain")
if terrain then
    setSaved(terrain, "Decoration", false)
    setSaved(terrain, "WaterWaveSize", 0)
    setSaved(terrain, "WaterWaveSpeed", 0)
    setSaved(terrain, "WaterReflectance", 0)
    setSaved(terrain, "WaterTransparency", 1)
end

-- A single monochrome correction removes remaining colored textures/UI-like world surfaces.
pcall(function()
    monoEffect = Instance.new("ColorCorrectionEffect")
    monoEffect.Name = "Optimizader_Monochrome"
    monoEffect.Saturation = -1
    monoEffect.Contrast = 0.04
    monoEffect.Parent = Lighting
end)

for _, obj in ipairs(Lighting:GetDescendants()) do enqueue(obj) end
for _, obj in ipairs(Workspace:GetDescendants()) do enqueue(obj) end
connect(Workspace.DescendantAdded, enqueue)
connect(Lighting.DescendantAdded, enqueue)

task.spawn(function()
    while alive do
        local done = 0
        while head <= tail and done < CONFIG.BATCH_SIZE do
            local obj = queue[head]
            queue[head] = nil
            head += 1
            if obj then
                queued[obj] = nil
                optimize(obj)
            end
            done += 1
        end
        if head > tail then
            queue = {}
            head, tail = 1, 0
            task.wait(0.3)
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
            local cameraPos = camera.CFrame.Position
            local keep = {}
            for i = 1, #tracked do
                local part = tracked[i]
                if part and part.Parent then
                    if isProtected(part) or not part.Anchored or part.CanCollide then
                        restoreHidden(part)
                        trackedSet[part] = nil
                    else
                        local limit = CONFIG.DISTANCE + part.Size.Magnitude * 0.5
                        local offset = part.Position - cameraPos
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
                if i % CONFIG.BATCH_SIZE == 0 then task.wait() end
            end
            tracked = keep
        end
    end
end)

-- FPS + frame-time HUD, updated four times per second.
pcall(function()
    screenGui = Instance.new("ScreenGui")
    screenGui.Name = "OptimizaderFPS"
    screenGui.ResetOnSpawn = false
    screenGui.IgnoreGuiInset = true
    screenGui.DisplayOrder = 999
    screenGui.Parent = player:WaitForChild("PlayerGui")

    local panel = Instance.new("Frame")
    panel.Size = UDim2.fromOffset(150, 48)
    panel.Position = UDim2.new(1, -162, 0, 12)
    panel.BackgroundColor3 = Color3.fromRGB(12, 12, 12)
    panel.BackgroundTransparency = 0.08
    panel.BorderSizePixel = 0
    panel.Parent = screenGui
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = panel
    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(185, 185, 185)
    stroke.Transparency = 0.25
    stroke.Parent = panel

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -8, 1, 0)
    label.Position = UDim2.fromOffset(4, 0)
    label.BackgroundTransparency = 1
    label.Font = Enum.Font.GothamBold
    label.TextColor3 = Color3.fromRGB(245, 245, 245)
    label.TextSize = 15
    label.Text = "FPS: --  |  -- ms"
    label.Parent = panel

    local smooth = 1 / 60
    local elapsed = 0
    connect(RunService.RenderStepped, function(dt)
        if not alive or dt <= 0 then return end
        smooth += (dt - smooth) * CONFIG.FPS_SMOOTHING
        elapsed += dt
        if elapsed >= CONFIG.HUD_UPDATE then
            local fps = math.floor(1 / smooth + 0.5)
            local ms = math.floor(smooth * 1000 + 0.5)
            label.Text = "FPS: " .. fps .. "  |  " .. ms .. " ms"
            elapsed = 0
        end
    end)
end)

_G.OPTIMIZADER_STOP = function()
    if not alive then return end
    alive = false
    for _, c in ipairs(connections) do pcall(function() c:Disconnect() end) end
    for part in pairs(hiddenOriginal) do restoreHidden(part) end
    for obj, props in pairs(saved) do
        if obj and obj.Parent then
            for key, value in pairs(props) do
                pcall(function() obj[key] = value end)
            end
        end
    end
    if monoEffect then pcall(function() monoEffect:Destroy() end) end
    if screenGui then pcall(function() screenGui:Destroy() end) end
    tracked, queue = {}, {}
    print("[OPTIMIZADER] v10 detenido; cambios visuales restaurados.")
end

print("[OPTIMIZADER] v10 MONOCHROME TURBO + FPS/MS HUD activado")
print("[OPTIMIZADER] STOP: _G.OPTIMIZADER_STOP()")
