-- OPTIMIZADER | EXTREME POTATO
-- Client-side visual reductions only. Some games may override these settings.

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

pcall(function()
    settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
end)

pcall(function()
    Lighting.GlobalShadows = false
    Lighting.EnvironmentDiffuseScale = 0
    Lighting.EnvironmentSpecularScale = 0
    Lighting.FogEnd = 1000000
end)

local function optimize(obj)
    pcall(function()
        if obj:IsA("PostEffect") then
            obj.Enabled = false
        elseif obj:IsA("ParticleEmitter")
            or obj:IsA("Trail")
            or obj:IsA("Beam")
            or obj:IsA("Fire")
            or obj:IsA("Smoke")
            or obj:IsA("Sparkles") then
            obj.Enabled = false
        elseif obj:IsA("BasePart") then
            obj.CastShadow = false
            obj.Reflectance = 0
            obj.Material = Enum.Material.SmoothPlastic
        elseif obj:IsA("MeshPart") then
            obj.RenderFidelity = Enum.RenderFidelity.Performance
        elseif obj:IsA("Decal") or obj:IsA("Texture") then
            obj.Transparency = 1
        end
    end)
end

for _, obj in ipairs(Workspace:GetDescendants()) do
    optimize(obj)
end

Workspace.DescendantAdded:Connect(function(obj)
    task.defer(optimize, obj)
end)

pcall(function()
    Workspace.Terrain.Decoration = false
    Workspace.Terrain.WaterWaveSize = 0
    Workspace.Terrain.WaterWaveSpeed = 0
    Workspace.Terrain.WaterReflectance = 0
end)

print("[OPTIMIZADER] Extreme Potato enabled")
