-- OPTIMIZADER | ULTRA POTATO v7 - ADAPTIVE TURBO
-- Client-side visual optimization. Does not change actual render resolution,
-- server physics, network replication, or other players' performance.

-- Stop a previous copy cleanly if the script is executed again.
if _G.OPTIMIZADER_STOP then
    pcall(_G.OPTIMIZADER_STOP)
end

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local CONFIG = {
    START_DISTANCE = 220,
    MIN_DISTANCE = 110,
    MAX_DISTANCE = 260,
    TARGET_FPS = 50,
    FPS_SAMPLE_SECONDS = 2,
    CULL_INTERVAL = 3.5,
    BATCH_SIZE = 250,
    HIDE_WATER = false,
    ADAPTIVE_DISTANCE = true,
}

local alive = true
local connections = {}
local optimized = setmetatable({}, {__mode = "k"})
local pendingLookup = setmetatable({}, {__mode = "k"})
local trackedLookup = setmetatable({}, {__mode = "k"})
local originalTransparency = setmetatable({}, {__mode = "k"})
local pending = {}
local queueHead, queueTail = 1, 0
local trackedParts = {}
local renderDistance = CONFIG.START_DISTANCE
local fpsFrames, fpsElapsed, measuredFPS = 0, 0, 60

local function connect(signal, callback)
    local connection = signal:Connect(callback)
    connections[#connections + 1] = connection
    return connection
end

local function isProtected(part)
    local node = part.Parent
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

local function track(part)
    -- Only anchored, non-collidable scenery is eligible for distance hiding.
    if part.Anchored and not part.CanCollide and not trackedLookup[part]
        and not isProtected(part) then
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

local function enqueue(obj)
    if alive and obj and not optimized[obj] and not pendingLookup[obj] then
        pendingLookup[obj] = true
        queueTail += 1
        pending[queueTail] = obj
    end
end

local function restorePart(part)
    local old = originalTransparency[part]
    if old ~= nil then
        pcall(function() part.LocalTransparencyModifier = old end)
        originalTransparency[part] = nil
    end
end

-- Lowest available quality setting. Roblox may ignore this in some clients.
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

-- Build a safe, indexed queue. No table.remove(1) and no # on sparse arrays.
for _, obj in ipairs(Lighting:GetDescendants()) do enqueue(obj) end
for _, obj in ipairs(Workspace:GetDescendants()) do enqueue(obj) end
connect(Workspace.DescendantAdded, enqueue)
connect(Lighting.DescendantAdded, enqueue)

task.spawn(function()
    while alive do
        local processed = 0
        while queueHead <= queueTail and processed < CONFIG.BATCH_SIZE do
            local obj = pending[queueHead]
            pending[queueHead] = nil
            queueHead += 1
            if obj then
                pendingLookup[obj] = nil
                optimize(obj)
            end
            processed += 1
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

-- Lightweight FPS sampling; only adjusts scenery distance, never gameplay parts.
if CONFIG.ADAPTIVE_DISTANCE then
    connect(RunService.RenderStepped, function(dt)
        if not alive then return end
        fpsFrames += 1
        fpsElapsed += dt
        if fpsElapsed >= CONFIG.FPS_SAMPLE_SECONDS then
            measuredFPS = fpsFrames / fpsElapsed
            fpsFrames, fpsElapsed = 0, 0

            if measuredFPS < CONFIG.TARGET_FPS - 7 then
                renderDistance = math.max(CONFIG.MIN_DISTANCE, renderDistance - 25)
            elseif measuredFPS > CONFIG.TARGET_FPS + 10 then
                renderDistance = math.min(CONFIG.MAX_DISTANCE, renderDistance + 10)
            end
        end
    end)
end

task.spawn(function()
    while alive do
        task.wait(CONFIG.CULL_INTERVAL)
        local camera = Workspace.CurrentCamera
        if camera then
            local cameraPosition = camera.CFrame.Position
            local aliveParts = {}
            local cutoff = renderDistance

            for index, part in ipairs(trackedParts) do
                if part and part.Parent then
                    if isProtected(part) or not part.Anchored or part.CanCollide then
                        restorePart(part)
                        trackedLookup[part] = nil
                    else
                        local delta = part.Position - cameraPosition
                        local limit = cutoff + part.Size.Magnitude * 0.5
                        if delta:Dot(delta) > limit * limit then
                            if originalTransparency[part] == nil then
                                originalTransparency[part] = part.LocalTransparencyModifier
                            end
                            pcall(function() part.LocalTransparencyModifier = 1 end)
                        else
                            restorePart(part)
                        end
                        aliveParts[#aliveParts + 1] = part
                    end
                else
                    trackedLookup[part] = nil
                    originalTransparency[part] = nil
                end
                if index % CONFIG.BATCH_SIZE == 0 then task.wait() end
            end
            trackedParts = aliveParts
        end
    end
end)

_G.OPTIMIZADER_STOP = function()
    if not alive then return end
    alive = false
    for _, connection in ipairs(connections) do
        pcall(function() connection:Disconnect() end)
    end
    for part in pairs(originalTransparency) do
        restorePart(part)
    end
    trackedParts = {}
    pending = {}
    print("[OPTIMIZADER] Detenido; transparencia restaurada.")
end

print("[OPTIMIZADER] ULTRA POTATO v7 ADAPTIVE TURBO activado")
print("[OPTIMIZADER] Distancia adaptativa: " .. CONFIG.MIN_DISTANCE .. "-" .. CONFIG.MAX_DISTANCE .. " studs")
print("[OPTIMIZADER] FPS estimados: se ajusta gradualmente segun rendimiento")
print("[OPTIMIZADER] Para detener y restaurar: _G.OPTIMIZADER_STOP()")
