-- OPTIMIZADER | ULTRA POTATO v3
-- Client-side visual load reduction only.
-- Roblox Luau has no supported global render-resolution scale or universal render-distance control.

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

pcall(function()
    settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
end)

local function optimize(obj)
    pcall(function()
        if obj:IsA("MeshPart") then
            obj.RenderFidelity = Enum.RenderFidelity.Performance
        end

        if obj:IsA("BasePart") then
            obj.CastShadow = false
            obj.Reflectance = 0
            obj.Material = Enum.Material.Plastic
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
        elseif obj:IsA("Decal")
            or obj:IsA("Texture")
            or obj:IsA("SurfaceAppearance") then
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
end)

for _, obj in ipairs(Lighting:GetDescendants()) do
    optimize(obj)
end

for _, obj in ipairs(Workspace:GetDescendants()) do
    optimize(obj)
end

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
    terrain.WaterTransparency = 1
end)

print("[OPTIMIZADER] ULTRA POTATO v3 enabled")
