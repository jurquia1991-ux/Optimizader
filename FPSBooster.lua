-- OPTIMIZADER | ULTRA POTATO v8 - CARTON MONOCHROME
-- Client-side visual style/performance changes only.
-- Roblox Luau does not expose a supported global render-resolution scale.

if _G.OPTIMIZADER_STOP then pcall(_G.OPTIMIZADER_STOP) end

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local CONFIG = {
    RENDER_DISTANCE = 160,
    CULL_INTERVAL = 3.5,
    BATCH_SIZE = 250,
    HIDE_WATER = true,

    -- Cardboard / monochrome look:
    MONOCHROME = true,
    CARTON_COLOR = Color3.fromRGB(145, 145, 145),
    FORCE_PLASTIC = true,
    REMOVE_SURFACE_TEXTURES = true,
    DISABLE_ALL_LIGHTS = true,
    DISABLE_ALL_PARTICLES = true,
}

local alive = true
local connections = {}
local optimized = setmetatable({}, {__mode = "k"})
local pendingLookup = setmetatable({}, {__mode = "k"})
local trackedLookup = setmetatable({}, {__mode = "k"})
local originalTransparency = setmetatable({}, {__mode = "k"})
local pending, queueHead, queueTail = {}, 1, 0
local trackedParts = {}

local function connect(signal, callback)
    local c = signal:Connect(callback)
    connections[#connections + 1] = c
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
            if CONFIG.MONOCHROME and not protectedPart(obj) then
                obj.Color = CONFIG.CARTON_COLOR
            end
            if CONFIG.FORCE_PLASTIC then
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
        if CONFIG.DISABLE_ALL_PARTICLES then
            pcall(function() obj.Enabled = false end)
        end
    elseif obj:IsA("PointLight") or obj:IsA("SpotLight")
        or obj:IsA("SurfaceLight") then
        if CONFIG.DISABLE_ALL_LIGHTS then
            pcall(function()
                obj.Enabled = false
                obj.Shadows = false
            end)
        end
    elseif obj:IsA("Highlight") then
        pcall(function() obj.Enabled = false end)
    elseif obj:IsA("Decal") or obj:IsA("Texture")
        or obj:IsA("SurfaceAppearance") then
        if CONFIG.REMOVE_SURFACE_TEXTURES then
            pcall(function() obj:Destroy() end)
        end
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

-- Minimum quality and simple lighting.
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

-- Hide only distant, anchored, non-collidable decorative parts.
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

_G.OPTIMIZADER_STOP = function()
    if not alive then return end
    alive = false
    for _, c in ipairs(connections) do pcall(function() c:Disconnect() end) end
    for part in pairs(originalTransparency) do restore(part) end
    trackedParts = {}
    pending = {}
    print("[OPTIMIZADER] Detenido; objetos ocultos restaurados.")
end

print("[OPTIMIZADER] v8 CARTON MONOCHROME activado")
print("[OPTIMIZADER] Graficos minimos + estilo monocromatico tipo carton")
print("[OPTIMIZADER] Detener: _G.OPTIMIZADER_STOP()")
