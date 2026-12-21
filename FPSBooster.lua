-- OPTIMIZADER | ULTRA POTATO v4
-- Client-side visual optimization. No server changes and no physics edits.
-- Roblox does not expose a supported Luau control for internal render resolution.

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")

-- CONFIG
local ENABLE_DISTANCE_CULLING = true
local MAX_RENDER_DISTANCE = 300 -- studs; raise this if parts disappear too close
local CULL_UPDATE_INTERVAL = 1.25
local CAMERA_MOVE_THRESHOLD = 25
local BATCH_SIZE = 250

local processed = setmetatable({}, { __mode = "k" })
local worldParts = setmetatable({}, { __mode = "k" })
local originalLocalTransparency = setmetatable({}, { __mode = "k" })

pcall(function()
    settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
end)

local function isCharacterOrTool(obj)
    local current = obj
    while current and current ~= Workspace do
        if current:IsA("Tool") then
            return true
        end
        if current:IsA("Model") and current:FindFirstChildOfClass("Humanoid") then
            return true
        end
        current = current.Parent
    end
    return false
end

local function optimize(obj)
    if processed[obj] then return end
    processed[obj] = true

    pcall(function()
        if obj:IsA("BasePart") then
            obj.CastShadow = false
            obj.Reflectance = 0
            obj.Material = Enum.Material.Plastic

            if ENABLE_DISTANCE_CULLING and not isCharacterOrTool(obj) then
                originalLocalTransparency[obj] = obj.LocalTransparencyModifier
                worldParts[obj] = true
            end
        end

        if obj:IsA("MeshPart") then
            obj.RenderFidelity = Enum.RenderFidelity.Performance
        end

        if obj:IsA("PostEffect") then
            obj.Enabled = false
        elseif obj:IsA("ParticleEmitter")
            or obj:IsA("Trail")
            or obj:IsA("Beam")
            or obj:IsA("Fire")
            or obj:IsA("Smoke")
            or obj:IsA("Sparkles") then
            obj.Enabled = false
        elseif obj:IsA("PointLight")
            or obj:IsA("SpotLight")
            or obj:IsA("SurfaceLight") then
            obj.Enabled = false
            obj.Shadows = false
        elseif obj:IsA("Highlight") then
            obj.Enabled = false
        elseif obj:IsA("Decal") or obj:IsA("Texture") then
            obj.Transparency = 1
        elseif obj:IsA("SurfaceAppearance") then
            obj:Destroy()
        elseif obj:IsA("Atmosphere") then
            obj.Density = 0
            obj.Haze = 0
            obj.Glare = 0
        elseif obj:IsA("Clouds") then
            obj.Enabled = false
        end
    end)
end

pcall(function()
    Lighting.GlobalShadows = false
    Lighting.EnvironmentDiffuseScale = 0
    Lighting.EnvironmentSpecularScale = 0
    Lighting.Brightness = 1
    Lighting.FogEnd = 1000000
    Lighting.ExposureCompensation = 0
    Lighting.ShadowSoftness = 0
end)

pcall(function()
    local terrain = Workspace.Terrain
    terrain.Decoration = false
    terrain.WaterWaveSize = 0
    terrain.WaterWaveSpeed = 0
    terrain.WaterReflectance = 0
    terrain.WaterTransparency = 1
end)

local function optimizeExisting(container)
    local descendants = container:GetDescendants()
    for i, obj in ipairs(descendants) do
        optimize(obj)
        if i % BATCH_SIZE == 0 then
            task.wait()
        end
    end
end

optimizeExisting(Lighting)
optimizeExisting(Workspace)

Workspace.DescendantAdded:Connect(function(obj)
    task.defer(optimize, obj)
end)

Lighting.DescendantAdded:Connect(function(obj)
    task.defer(optimize, obj)
end)

-- Lightweight distance culling for static world parts only.
-- Player/NPC character parts and tools are excluded to avoid hiding avatars.
if ENABLE_DISTANCE_CULLING then
    task.spawn(function()
        local lastCameraPosition = nil

        while task.wait(CULL_UPDATE_INTERVAL) do
            local camera = Workspace.CurrentCamera
            if not camera then
                continue
            end

            local cameraPosition = camera.CFrame.Position
            if lastCameraPosition
                and (cameraPosition - lastCameraPosition).Magnitude < CAMERA_MOVE_THRESHOLD then
                continue
            end
            lastCameraPosition = cameraPosition

            for part in pairs(worldParts) do
                if part and part.Parent then
                    pcall(function()
                        local distance = (part.Position - cameraPosition).Magnitude
                        if distance > MAX_RENDER_DISTANCE then
                            part.LocalTransparencyModifier = 1
                        else
                            part.LocalTransparencyModifier = originalLocalTransparency[part] or 0
                        end
                    end)
                else
                    worldParts[part] = nil
                    originalLocalTransparency[part] = nil
                end
            end
        end
    end)
end

print("[OPTIMIZADER] ULTRA POTATO v4 loaded | Distance culling: " .. tostring(ENABLE_DISTANCE_CULLING))
