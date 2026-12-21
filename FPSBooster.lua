-- OPTIMIZADER | ULTRA POTATO v5 - SMART EXTREME
-- Client-side visual optimization. No fake render-scale control:
-- Roblox Luau does not expose a supported global render-resolution scale.

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

local CONFIG = {
    RENDER_DISTANCE = 250, -- aggressive local visual culling, in studs
    CULL_INTERVAL = 3,
    ENABLE_DISTANCE_CULLING = true,
    HIDE_WATER = false, -- safer default for maps that use water
    BATCH_SIZE = 300,
}

local optimized = setmetatable({}, {__mode = "k"})
local originalTransparency = setmetatable({}, {__mode = "k"})
local trackedLookup = setmetatable({}, {__mode = "k"})
local trackedParts = {}
local pending = {}
local pendingLookup = setmetatable({}, {__mode = "k"})

local function track(part)
    if CONFIG.ENABLE_DISTANCE_CULLING and not trackedLookup[part] then
        trackedLookup[part] = true
        trackedParts[#trackedParts + 1] = part
    end
end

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

local function optimize(obj)
    if not obj or optimized[obj] then return end
    optimized[obj] = true

    if obj:IsA("BasePart") then
        track(obj)
        pcall(function()
            obj.CastShadow = false
            obj.Reflectance = 0
            obj.Material = Enum.Material.Plastic
            obj.MaterialVariant = ""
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
    Lighting.Technology = Enum.Technology.Compatibility
end)

pcall(function()
    local terrain = Workspace.Terrain
    terrain.Decoration = false
    terrain.WaterWaveSize = 0
    terrain.WaterWaveSpeed = 0
    terrain.WaterReflectance = 0
    if CONFIG.HIDE_WATER then terrain.WaterTransparency = 1 end
end)

-- Queue additions so a map loading many objects does not create thousands of
-- simultaneous deferred tasks or one large startup hitch.
for _, obj in ipairs(Lighting:GetDescendants()) do queueOptimize(obj) end
for _, obj in ipairs(Workspace:GetDescendants()) do queueOptimize(obj) end

Workspace.DescendantAdded:Connect(queueOptimize)
Lighting.DescendantAdded:Connect(queueOptimize)

task.spawn(function()
    while true do
        local processed = 0
        while #pending > 0 and processed < CONFIG.BATCH_SIZE do
            local obj = table.remove(pending)
            pendingLookup[obj] = nil
            optimize(obj)
            processed += 1
        end
        if #pending > 0 then
            task.wait()
        else
            task.wait(0.25)
        end
    end
end)

if CONFIG.ENABLE_DISTANCE_CULLING then
    task.spawn(function()
        local maxDistanceSquared = CONFIG.RENDER_DISTANCE * CONFIG.RENDER_DISTANCE
        while true do
            task.wait(CONFIG.CULL_INTERVAL)
            local camera = Workspace.CurrentCamera
            if camera then
                local cameraPosition = camera.CFrame.Position
                local alive = {}
                for index, part in ipairs(trackedParts) do
                    if part and part.Parent then
                        if isCharacterPart(part) then
                            local old = originalTransparency[part]
                            if old ~= nil then
                                pcall(function() part.LocalTransparencyModifier = old end)
                                originalTransparency[part] = nil
                            end
                        else
                            local offset = part.Position - cameraPosition
                            local distanceSquared = offset:Dot(offset)
                            local radius = part.Size.Magnitude * 0.5
                            local limit = CONFIG.RENDER_DISTANCE + radius
                            if distanceSquared > limit * limit then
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

print("[OPTIMIZADER] ULTRA POTATO v5 SMART EXTREME enabled")
print("[OPTIMIZADER] Local visual culling: " .. tostring(CONFIG.RENDER_DISTANCE) .. " studs")
print("[OPTIMIZADER] Note: this does not change Roblox's actual render resolution.")
