-- OPTIMIZADER | EXTREME POTATO v2
-- Aggressive client-side visual optimization.
-- Roblox does not expose a supported universal render-resolution scale in Luau.
-- This script lowers visual quality instead; individual games may override settings.

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

pcall(function()
    settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
end)

pcall(function()
    Lighting.GlobalShadows = false
    Lighting.EnvironmentDiffuseScale = 0
    Lighting.EnvironmentSpecularScale = 0
    Lighting.Brightness = math.min(Lighting.Brightness, 1)
    Lighting.FogEnd = 1000000

    for _, effect in ipairs(Lighting:GetChildren()) do
        if effect:IsA("PostEffect") then
            effect.Enabled = false
        elseif effect:IsA("Atmosphere") then
            effect.Density = 0
            effect.Haze = 0
            effect.Glare = 0
        elseif effect:IsA("Clouds") then
            effect.Enabled = false
        end
    end
end)

local function optimize(obj)
    pcall(function()
        -- MeshPart is also a BasePart, so handle mesh quality independently.
        if obj:IsA("MeshPart") then
            obj.RenderFidelity = Enum.RenderFidelity.Performance
        end

        if obj:IsA("BasePart") then
            obj.CastShadow = false
            obj.Reflectance = 0
            obj.Material = Enum.Material.SmoothPlastic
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
        elseif obj:IsA("Decal") or obj:IsA("Texture") then
            obj.Transparency = 1
        elseif obj:IsA("SurfaceAppearance") then
            obj:Destroy()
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
    local terrain = Workspace.Terrain
    terrain.Decoration = false
    terrain.WaterWaveSize = 0
    terrain.WaterWaveSpeed = 0
    terrain.WaterReflectance = 0
    terrain.WaterTransparency = 1
    terrain.WaterColor = Color3.new(0, 0, 0)
end)

print("[OPTIMIZADER] Extreme Potato v2 enabled")
