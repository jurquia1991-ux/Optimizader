-- BROOKHAVEN CHAOS HUB v1.0
-- Client-side visual menu and local previews.
-- Does not unlock paid content or force server-side changes to other players.

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local player = Players.LocalPlayer
local guiParent = player:WaitForChild("PlayerGui")

local old = guiParent:FindFirstChild("BrookhavenChaosHub")
if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "BrookhavenChaosHub"
gui.ResetOnSpawn = false
gui.DisplayOrder = 10000
gui.Parent = guiParent

local main = Instance.new("Frame")
main.Name = "Main"
main.Size = UDim2.fromOffset(370, 430)
main.Position = UDim2.new(0.5, -185, 0.5, -215)
main.BackgroundColor3 = Color3.fromRGB(17, 17, 22)
main.BorderSizePixel = 0
main.Active = true
main.Parent = gui
Instance.new("UICorner", main).CornerRadius = UDim.new(0, 12)

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(155, 65, 255)
stroke.Thickness = 1.5
stroke.Parent = main

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -55, 0, 48)
title.Position = UDim2.fromOffset(15, 0)
title.BackgroundTransparency = 1
title.Text = "BROOKHAVEN CHAOS HUB"
title.TextColor3 = Color3.fromRGB(220, 175, 255)
title.Font = Enum.Font.GothamBold
title.TextSize = 17
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = main

local minimize = Instance.new("TextButton")
minimize.Size = UDim2.fromOffset(35, 32)
minimize.Position = UDim2.new(1, -43, 0, 8)
minimize.Text = "—"
minimize.TextSize = 20
minimize.Font = Enum.Font.GothamBold
minimize.TextColor3 = Color3.new(1,1,1)
minimize.BackgroundColor3 = Color3.fromRGB(45,45,55)
minimize.Parent = main
Instance.new("UICorner", minimize).CornerRadius = UDim.new(0,8)

local tabs = Instance.new("Frame")
tabs.Size = UDim2.new(1, -20, 0, 38)
tabs.Position = UDim2.fromOffset(10, 55)
tabs.BackgroundTransparency = 1
tabs.Parent = main

local tabLayout = Instance.new("UIListLayout")
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.Padding = UDim.new(0, 5)
tabLayout.Parent = tabs

local content = Instance.new("ScrollingFrame")
content.Size = UDim2.new(1, -20, 1, -105)
content.Position = UDim2.fromOffset(10, 100)
content.BackgroundColor3 = Color3.fromRGB(24,24,30)
content.BorderSizePixel = 0
content.ScrollBarThickness = 3
content.AutomaticCanvasSize = Enum.AutomaticSize.Y
content.CanvasSize = UDim2.new()
content.Parent = main
Instance.new("UICorner", content).CornerRadius = UDim.new(0,8)

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0,7)
layout.Parent = content

local function clear()
    for _,v in ipairs(content:GetChildren()) do
        if v:IsA("GuiObject") then v:Destroy() end
    end
end

local noticeToken = 0
local function notice(message)
    noticeToken += 1
    local token = noticeToken
    local oldNotice = gui:FindFirstChild("Notice")
    if oldNotice then oldNotice:Destroy() end
    local box = Instance.new("TextLabel")
    box.Name = "Notice"
    box.Size = UDim2.fromOffset(330,42)
    box.Position = UDim2.new(0.5,-165,1,-65)
    box.BackgroundColor3 = Color3.fromRGB(35,30,45)
    box.TextColor3 = Color3.new(1,1,1)
    box.TextWrapped = true
    box.Text = message
    box.Font = Enum.Font.GothamMedium
    box.TextSize = 12
    box.Parent = gui
    Instance.new("UICorner",box).CornerRadius = UDim.new(0,8)
    task.delay(3,function()
        if token == noticeToken and box.Parent then box:Destroy() end
    end)
end

local function addButton(label, description, callback)
    local button = Instance.new("TextButton")
    button.Size = UDim2.new(1,-12,0,62)
    button.BackgroundColor3 = Color3.fromRGB(39,35,48)
    button.Text = ""
    button.AutoButtonColor = true
    button.Parent = content
    Instance.new("UICorner",button).CornerRadius = UDim.new(0,8)

    local name = Instance.new("TextLabel")
    name.Size = UDim2.new(1,-15,0,25)
    name.Position = UDim2.fromOffset(10,5)
    name.BackgroundTransparency = 1
    name.Text = label
    name.TextColor3 = Color3.fromRGB(210,155,255)
    name.Font = Enum.Font.GothamBold
    name.TextSize = 14
    name.TextXAlignment = Enum.TextXAlignment.Left
    name.Parent = button

    local desc = Instance.new("TextLabel")
    desc.Size = UDim2.new(1,-15,0,23)
    desc.Position = UDim2.fromOffset(10,31)
    desc.BackgroundTransparency = 1
    desc.Text = description
    desc.TextColor3 = Color3.fromRGB(190,190,200)
    desc.Font = Enum.Font.Gotham
    desc.TextSize = 11
    desc.TextXAlignment = Enum.TextXAlignment.Left
    desc.Parent = button

    button.Activated:Connect(callback)
end

local function page(name)
    clear()
    if name == "CHAOS" then
        addButton("UFO INVASION","Vista previa de evento extraterrestre",function()
            notice("UFO INVASION: el evento global requiere soporte del servidor.")
        end)
        addButton("CAR TORNADO","Concepto de formación de vehículos",function()
            notice("CAR TORNADO: los objetos locales no se replican automáticamente.")
        end)
        addButton("INFINITE CONVOY","Desfile de vehículos",function()
            notice("INFINITE CONVOY: usa vehículos y funciones disponibles en el juego.")
        end)
        addButton("BLACK HOLE","Efecto de agujero negro",function()
            notice("BLACK HOLE: vista previa conceptual local.")
        end)
    elseif name == "VEHICLES" then
        addButton("VEHICLE ARMY","Planificar una formación",function()
            notice("Organiza vehículos que tengas permiso para utilizar.")
        end)
        addButton("SKY TAXI","Concepto de transporte aéreo",function()
            notice("El transporte de pasajeros depende de las mecánicas oficiales.")
        end)
        addButton("MONSTER PARADE","Exhibición de vehículos grandes",function()
            notice("Usa vehículos disponibles en Brookhaven.")
        end)
    elseif name == "WORLD" then
        addButton("METEOR SHOWER","Concepto de evento global",function()
            notice("Los meteoritos globales necesitan autorización del servidor.")
        end)
        addButton("WORLD GLITCH","Efecto de distorsión local",function()
            notice("WORLD GLITCH: esta versión solo muestra una vista previa.")
        end)
        addButton("UNDERWORLD PORTAL","Idea de portal subterráneo",function()
            notice("El portal global requiere objetos o mecánicas replicadas.")
        end)
    elseif name == "PREMIUM" then
        addButton("PREMIUM CONTENT","Información sobre contenido oficial",function()
            notice("El contenido Premium se desbloquea mediante los medios oficiales.")
        end)
        addButton("OWNED ITEMS","Consulta tus elementos disponibles",function()
            notice("Consulta tus artículos y permisos en el juego.")
        end)
    elseif name == "SETTINGS" then
        addButton("CLOSE HUB","Cerrar la interfaz",function()
            gui:Destroy()
        end)
        addButton("RESET PANEL","Restaurar tamaño y posición",function()
            main.Size = UDim2.fromOffset(370,430)
            main.Position = UDim2.new(0.5,-185,0.5,-215)
            content.Visible = true
            tabs.Visible = true
            minimized = false
            minimize.Text = "—"
            notice("Panel restaurado.")
        end)
    end
end

local tabNames = {"CHAOS","VEHICLES","WORLD","PREMIUM","SETTINGS"}
for _,tabName in ipairs(tabNames) do
    local tab = Instance.new("TextButton")
    tab.Size = UDim2.fromOffset(65,32)
    tab.BackgroundColor3 = Color3.fromRGB(48,38,60)
    tab.Text = tabName
    tab.TextColor3 = Color3.new(1,1,1)
    tab.TextSize = 9
    tab.Font = Enum.Font.GothamBold
    tab.Parent = tabs
    Instance.new("UICorner",tab).CornerRadius = UDim.new(0,6)
    tab.Activated:Connect(function()
        page(tabName)
    end)
end

local minimized = false
minimize.Activated:Connect(function()
    minimized = not minimized
    content.Visible = not minimized
    tabs.Visible = not minimized
    main.Size = minimized and UDim2.fromOffset(370,48) or UDim2.fromOffset(370,430)
    minimize.Text = minimized and "+" or "—"
end)

-- Drag only from the title area to avoid intercepting button taps.
local dragging = false
local dragStart, startPos
title.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
    or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = main.Position
    end
end)
UIS.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
    or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        main.Position = UDim2.new(startPos.X.Scale,startPos.X.Offset+delta.X,
            startPos.Y.Scale,startPos.Y.Offset+delta.Y)
    end
end)
UIS.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
    or input.UserInputType == Enum.UserInputType.Touch then
        dragging = false
    end
end)

page("CHAOS")
notice("BROOKHAVEN CHAOS HUB iniciado.")
print("[BROOKHAVEN CHAOS HUB] v1.0 cargado.")
