-- OPTIMIZADER | ULTRA POTATO v6 - TURBO SAFE
-- Client-side visual optimization. Does not alter server physics or real render resolution.

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

local CONFIG = {
    RENDER_DISTANCE = 200,
    CULL_INTERVAL = 4,
    ENABLE_DISTANCE_CULLING = true,
    HIDE_WATER = false,
    BATCH_SIZE = 250,
}

local optimized = setmetatable({}, {__mode = "k"})
local trackedLookup = setmetatable({}, {__mode = "k"})
local trackedParts = {}
local pending = {}
local pendingHead = 1
local pendingLookup = setmetatable({}, {__mode = "k"})
local originalTransparency = setmetatable({}, {__mode = "k"})

local function isCharacterPart(part)
    local node = part.Parent
    while node and node ~= Workspace do
        if node:IsA("Model") and node:FindFirstChildOfClass("Humanoid") then
            return true
        end
        node = node.Parent
    end
    return false
end

local function track(part)
    -- Only cull anchored, non-collidable scenery. This avoids hiding doors,
    -- platforms, vehicles, and other parts that may affect gameplay.
    if CONFIG.ENABLE_DISTANCE_CULLING and part.Anchored and not part.CanCollide
        and not trackedLookup[part] then
        trackedLookup[part] = true
        trackedParts[#trackedParts + 1] = part
    end
end

local function optimize(obj)
    if not obj or optimized[obj] then return end
    optimized[obj] = true

    if obj:IsA("BasePart") then
        track(obj)
        pcall(function()
            obj.CastShadow = false
            obj.Reflectance = 0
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

local function queueOptimize(obj)
    if obj and not optimized[obj] and not pendingLookup[obj] then
        pendingLookup[obj] = true
        pending[#pending + 1] = obj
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
    Lighting.FogEnd = 1000000
    Lighting.ShadowSoftness = 0
end)

pcall(function()
    local terrain = Workspace.Terrain
    terrain.Decoration = false
    terrain.WaterWaveSize = 0
    terrain.WaterWaveSpeed = 0
    terrain.WaterReflectance = 0
    if CONFIG.HIDE_WATER then terrain.WaterTransparency = 1 end
end)

for _, obj in ipairs(Lighting:GetDescendants()) do queueOptimize(obj) end
for _, obj in ipairs(Workspace:GetDescendants()) do queueOptimize(obj) end

Workspace.DescendantAdded:Connect(queueOptimize)
Lighting.DescendantAdded:Connect(queueOptimize)

-- Queue uses a moving head index instead of table.remove(1), avoiding repeated
-- array shifts when a large map loads.
task.spawn(function()
    while true do
        local processed = 0
        while pendingHead <= #pending and processed < CONFIG.BATCH_SIZE do
            local obj = pending[pendingHead]
            pending[pendingHead] = nil
            pendingHead += 1
            pendingLookup[obj] = nil
            optimize(obj)
            processed += 1
        end
        if pendingHead > #pending then
            pending = {}
            pendingHead = 1
            task.wait(0.3)
        else
            task.wait()
        end
    end
end)

if CONFIG.ENABLE_DISTANCE_CULLING then
    task.spawn(function()
        while true do
            task.wait(CONFIG.CULL_INTERVAL)
            local camera = Workspace.CurrentCamera
            if camera then
                local cameraPosition = camera.CFrame.Position
                local alive = {}
                local cutoff = CONFIG.RENDER_DISTANCE
                for index, part in ipairs(trackedParts) do
                    if part and part.Parent then
                        if isCharacterPart(part) or not part.Anchored or part.CanCollide then
                            local old = originalTransparency[part]
                            if old ~= nil then
                                pcall(function() part.LocalTransparencyModifier = old end)
                                originalTransparency[part] = nil
                            end
                        else
                            local offset = part.Position - cameraPosition
                            local limit = cutoff + part.Size.Magnitude * 0.5
                            local farAway = offset:Dot(offset) > limit * limit
                            if farAway then
                                if originalTransparency[part] == nil then
                                    originalTransparency[part] = part.LocalTransparencyModifier
                                end
                                pcall(function() part.LocalTransparencyModifier = 1 end)
                            else
                                local old = originalTransparency[part]
                                if old ~= nil then
                                    pcall(function() part.LocalTransparencyModifier = old end)
                                    originalTransparency[part] = nil
                                end
                            end
                        end
                        alive[#alive + 1] = part
                    else
                        trackedLookup[part] = nil
                        originalTransparency[part] = nil
                    end
                    if index % CONFIG.BATCH_SIZE == 0 then task.wait() end
                end
                trackedParts = alive
            end
        end
    end)
end

print("[OPTIMIZADER] ULTRA POTATO v6 TURBO SAFE enabled")
print("[OPTIMIZADER] Culling decoracion no colisionable a " .. CONFIG.RENDER_DISTANCE .. " studs")
print("[OPTIMIZADER] Resolucion real de renderizado: no modificable desde Luau")
