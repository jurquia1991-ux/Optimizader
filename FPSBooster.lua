-- OPTIMIZADER | ULTRA POTATO v4 - EXTREME
-- Client-side visual optimization only.
-- Roblox Luau does not expose a supported global render-resolution scale.

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

local CONFIG = {
    RENDER_DISTANCE = 400,
    CULL_INTERVAL = 2.5,
    ENABLE_DISTANCE_CULLING = true,
    HIDE_WATER = true,
}

local optimized = setmetatable({}, {__mode = "k"})
local originalTransparency = setmetatable({}, {__mode = "k"})
local trackedParts = {}
local trackedLookup = setmetatable({}, {__mode = "k"})

local function track(part)
    if CONFIG.ENABLE_DISTANCE_CULLING and not trackedLookup[part] then
        trackedLookup[part] = true
        trackedParts[#trackedParts + 1] = part
    end
end

local function isCharacterPart(part)
    local parent = part.Parent
    while parent and parent ~= Workspace do
        if parent:IsA("Model") and parent:FindFirstChildOfClass("Humanoid") then
            return true
        end
        parent = parent.Parent
    end
    return false
end

local function optimize(obj)
    if obj:IsA("BasePart") then track(obj) end
    if optimized[obj] then return end
    optimized[obj] = true

    pcall(function()
        if obj:IsA("BasePart") then
            obj.CastShadow = false
            obj.Reflectance = 0
            obj.Material = Enum.Material.Plastic
            pcall(function() obj.MaterialVariant = "" end)
            if obj:IsA("MeshPart") then
                obj.RenderFidelity = Enum.RenderFidelity.Performance
            end
        elseif obj:IsA("PostEffect") then
            obj.Enabled = false
        elseif obj:IsA("ParticleEmitter") or obj:IsA("Trail")
            or obj:IsA("Beam") or obj:IsA("Fire")
            or obj:IsA("Smoke") or obj:IsA("Sparkles") then
            obj.Enabled = false
        elseif obj:IsA("PointLight") or obj:IsA("SpotLight")
            or obj:IsA("SurfaceLight") then
            obj.Enabled = false
            obj.Shadows = false
        elseif obj:IsA("Highlight") then
            obj.Enabled = false
        elseif obj:IsA("Decal") or obj:IsA("Texture")
            or obj:IsA("SurfaceAppearance") then
            obj:Destroy()
        elseif obj:IsA("Atmosphere") then
            obj.Density = 0
            obj.Haze = 0
            obj.Glare = 0
        elseif obj:IsA("Clouds") then
            obj.Enabled = false
        elseif obj:IsA("Sky") then
            obj.CelestialBodiesShown = false
            obj.StarCount = 0
        end
    end)
end

pcall(function()
    local rendering = settings().Rendering
    rendering.QualityLevel = Enum.QualityLevel.Level01
    pcall(function()
        rendering.MeshPartDetailLevel = Enum.MeshPartDetailLevel.Level01
    end)
end)

pcall(function()
    Lighting.GlobalShadows = false
    Lighting.EnvironmentDiffuseScale = 0
    Lighting.EnvironmentSpecularScale = 0
    Lighting.FogEnd = 1000000
    Lighting.ShadowSoftness = 0
    pcall(function() Lighting.Technology = Enum.Technology.Compatibility end)
end)

for _, obj in ipairs(Lighting:GetDescendants()) do optimize(obj) end
for _, obj in ipairs(Workspace:GetDescendants()) do optimize(obj) end

Workspace.DescendantAdded:Connect(function(obj)
    task.defer(optimize, obj)
end)
Lighting.DescendantAdded:Connect(function(obj)
    task.defer(optimize, obj)
end)

pcall(function()
    local terrain = Workspace.Terrain
    terrain.Decoration = false
    terrain.WaterWaveSize = 0
    terrain.WaterWaveSpeed = 0
    terrain.WaterReflectance = 0
    if CONFIG.HIDE_WATER then terrain.WaterTransparency = 1 end
end)

if CONFIG.ENABLE_DISTANCE_CULLING then
    task.spawn(function()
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
                            local distance = (part.Position - cameraPosition).Magnitude
                                - (part.Size.Magnitude * 0.5)
                            if distance > CONFIG.RENDER_DISTANCE then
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
                    if index % 250 == 0 then task.wait() end
                end
                trackedParts = alive
            end
        end
    end)
end

print("[OPTIMIZADER] ULTRA POTATO v4 EXTREME enabled")
print("[OPTIMIZADER] Render distance: " .. tostring(CONFIG.RENDER_DISTANCE) .. " studs")
