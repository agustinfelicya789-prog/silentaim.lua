--[[
    👑 Jerry Store 💀
    Violence District - Silent Aim + Multi Crosshair
    GUI ANTI-HILANG — 3 Lapis Proteksi
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera
local Mouse = LocalPlayer:GetMouse()

-- ========== KONFIGURASI ==========
local Config = {
    SilentAimEnabled = true,
    TargetPart = "HumanoidRootPart",
    MaxDistance = 10000,
    PredictMultiplier = 0.18,
    CrownLocked = false,
}

local KILLER_TEAM_KEYWORDS = { "Killer", "Murderer", "Slayer", "Hunter", "TheKiller", "Monster" }
local SilentPart = nil

-- ========== VISUAL STATE ==========
local CrosshairColor = Color3.fromRGB(255, 0, 0)
local CrosshairEnabled = true
local CrosshairStyle = "Plus"
local CrosshairSize  = "Sedang"
local RainbowMode    = false
local RainbowHue     = 0

-- ========== DRAWING OBJECTS ==========
local hasDrawing = pcall(function() return Drawing.new("Line") end)

local lineTop, lineBottom, lineLeft, lineRight
local dotCircle
local lineDiag1, lineDiag2

if hasDrawing then
    lineTop    = Drawing.new("Line")
    lineBottom = Drawing.new("Line")
    lineLeft   = Drawing.new("Line")
    lineRight  = Drawing.new("Line")
    lineDiag1  = Drawing.new("Line")
    lineDiag2  = Drawing.new("Line")

    dotCircle = Drawing.new("Circle")
    dotCircle.Filled = true
    dotCircle.Transparency = 0.95
    dotCircle.Visible = false

    for _, l in ipairs({lineTop, lineBottom, lineLeft, lineRight, lineDiag1, lineDiag2}) do
        l.Thickness = 2
        l.Transparency = 0.9
        l.Visible = false
    end
end

-- ========== UKURAN PER STYLE ==========
local SIZES = {
    Kecil   = { gap = 5,  len = 7,  dot = 4,  thickness = 1.5 },
    Sedang  = { gap = 8,  len = 11, dot = 6,  thickness = 2   },
    Besar   = { gap = 12, len = 16, dot = 8,  thickness = 2.5 },
}

-- ========== DETEKSI KILLER ==========
local function isKiller(plr)
    if plr == LocalPlayer then return false end
    if plr.Team then
        for _, kw in ipairs(KILLER_TEAM_KEYWORDS) do
            if string.find(string.lower(plr.Team.Name), string.lower(kw)) then return true end
        end
    end
    local attr = plr:GetAttribute("Role") or plr:GetAttribute("Team") or plr:GetAttribute("IsKiller")
    if attr then
        local s = tostring(attr):lower()
        for _, kw in ipairs(KILLER_TEAM_KEYWORDS) do
            if string.find(s, string.lower(kw)) then return true end
        end
    end
    local char = plr.Character
    if char then
        for _, obj in ipairs(char:GetChildren()) do
            if obj:IsA("StringValue") or obj:IsA("ObjectValue") then
                local s = tostring(obj.Value):lower()
                for _, kw in ipairs(KILLER_TEAM_KEYWORDS) do
                    if string.find(s, string.lower(kw)) then return true end
                end
            end
        end
    end
    return false
end

local function isValidPlayer(plr)
    if plr == LocalPlayer then return false end
    local char = plr.Character
    if not char then return false end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then return false end
    return true
end

-- ========== TARGET & PREDIKSI ==========
local function getClosestKiller()
    local myChar = LocalPlayer.Character
    if not myChar then return nil, nil end
    local myRoot = myChar:FindFirstChild("HumanoidRootPart")
    if not myRoot then return nil, nil end

    local closest, closestPart = nil, nil
    local shortest = Config.MaxDistance

    for _, plr in ipairs(Players:GetPlayers()) do
        if isValidPlayer(plr) and isKiller(plr) then
            local char = plr.Character
            local part = char:FindFirstChild(Config.TargetPart) or char:FindFirstChild("HumanoidRootPart")
            if part then
                local dist = (part.Position - myRoot.Position).Magnitude
                if dist < shortest then
                    shortest = dist
                    closest = plr
                    closestPart = part
                end
            end
        end
    end
    return closest, closestPart
end

local function getTargetPosition(part)
    if not part then return Vector3.new(0, 0, 0) end
    local velocity = part.AssemblyLinearVelocity
    local pos = part.Position
    local dist = (pos - Camera.CFrame.Position).Magnitude
    local mult = dist > 200 and (Config.PredictMultiplier * 1.4) or Config.PredictMultiplier
    return pos + (velocity * mult)
end

-- ========== HOOK SILUMAN ==========
local mt = getrawmetatable(game)
local oldNamecall = mt.__namecall
setreadonly(mt, false)

mt.__namecall = newcclosure(function(self, ...)
    local method = getnamecallmethod()
    local args = { ... }

    if Config.SilentAimEnabled and SilentPart and SilentPart.Parent then
        local targetPos = getTargetPosition(SilentPart)

        if self == workspace and method == "Raycast" then
            local origin, direction = args[1], args[2]
            if typeof(origin) == "Vector3" and typeof(direction) == "Vector3" then
                if direction.Magnitude > 50 then
                    args[2] = (targetPos - origin).Unit * direction.Magnitude
                    return oldNamecall(self, unpack(args))
                end
            end
        end

        if (method == "ScreenPointToRay" or method == "ViewportPointToRay") and self == Camera then
            local origin = Camera.CFrame.Position
            local direction = (targetPos - origin).Unit
            return Ray.new(origin, direction * 10000)
        end

        if self == Mouse and method == "get" then
            if args[1] == "Hit" then
                return CFrame.new(targetPos)
            elseif args[1] == "UnitRay" then
                local origin = Mouse.Origin.Position
                local direction = (targetPos - origin).Unit
                return Ray.new(origin, direction * 10000)
            end
        end
    end
    return oldNamecall(self, ...)
end)
setreadonly(mt, true)

-- ========== RENDER CROSSHAIR ==========
local function hideAll()
    if not hasDrawing then return end
    lineTop.Visible    = false
    lineBottom.Visible = false
    lineLeft.Visible   = false
    lineRight.Visible  = false
    lineDiag1.Visible  = false
    lineDiag2.Visible  = false
    dotCircle.Visible  = false
end

local function drawCrosshair(center)
    if not hasDrawing then return end
    hideAll()

    local s = SIZES[CrosshairSize] or SIZES.Sedang
    local x, y = center.X, center.Y
    local gap, len, thick = s.gap, s.len, s.thickness

    local drawColor = CrosshairColor
    if RainbowMode then
        drawColor = Color3.fromHSV(RainbowHue, 1, 1)
    end

    for _, l in ipairs({lineTop, lineBottom, lineLeft, lineRight, lineDiag1, lineDiag2}) do
        l.Color = drawColor
        l.Thickness = thick
    end
    dotCircle.Color = drawColor
    dotCircle.Radius = s.dot

    if CrosshairStyle == "Plus" then
        lineTop.From    = Vector2.new(x, y - gap - len)
        lineTop.To      = Vector2.new(x, y - gap)
        lineTop.Visible = true
        lineBottom.From    = Vector2.new(x, y + gap)
        lineBottom.To      = Vector2.new(x, y + gap + len)
        lineBottom.Visible = true
        lineLeft.From    = Vector2.new(x - gap - len, y)
        lineLeft.To      = Vector2.new(x - gap, y)
        lineLeft.Visible = true
        lineRight.From    = Vector2.new(x + gap, y)
        lineRight.To      = Vector2.new(x + gap + len, y)
        lineRight.Visible = true

    elseif CrosshairStyle == "Dot" then
        dotCircle.Position = Vector2.new(x, y)
        dotCircle.Visible  = true

    elseif CrosshairStyle == "Cross" then
        lineTop.From    = Vector2.new(x, y - len)
        lineTop.To      = Vector2.new(x, y + len)
        lineTop.Visible = true
        lineLeft.From    = Vector2.new(x - len, y)
        lineLeft.To      = Vector2.new(x + len, y)
        lineLeft.Visible = true

    elseif CrosshairStyle == "T" then
        lineTop.From    = Vector2.new(x, y - gap - len)
        lineTop.To      = Vector2.new(x, y - gap)
        lineTop.Visible = true
        lineLeft.From    = Vector2.new(x - gap - len, y)
        lineLeft.To      = Vector2.new(x - gap, y)
        lineLeft.Visible = true
        lineRight.From    = Vector2.new(x + gap, y)
        lineRight.To      = Vector2.new(x + gap + len, y)
        lineRight.Visible = true

    elseif CrosshairStyle == "X" then
        local d = (gap + len) * 0.7
        lineDiag1.From    = Vector2.new(x - d, y - d)
        lineDiag1.To      = Vector2.new(x + d, y + d)
        lineDiag1.Visible = true
        lineDiag2.From    = Vector2.new(x + d, y - d)
        lineDiag2.To      = Vector2.new(x - d, y + d)
        lineDiag2.Visible = true
    end
end

-- ========== GUI BUILD ==========
local function makeDraggable(frame, dragArea)
    local dragging, dragInput, dragStart, startPos
    dragArea = dragArea or frame

    dragArea.InputBegan:Connect(function(input)
        if Config.CrownLocked then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = frame.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    dragInput = nil
                end
            end)
        end
    end)

    dragArea.InputChanged:Connect(function(input)
        if Config.CrownLocked then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if Config.CrownLocked then return end
        if dragging and input == dragInput then
            local delta = input.Position - dragStart
            frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
end

local gui, main, toggleBtn

-- 🛡️ FUNGSI BUILD GUI DENGAN 3 LAPIS PROTEKSI
local function buildGUI()
    -- Hapus SEMUA GUI lama bernama sama (anti-dobel)
    local function clearOld()
        for _, container in ipairs({LocalPlayer:FindFirstChild("PlayerGui"), game:GetService("CoreGui")}) do
            if container then
                for _, c in ipairs(container:GetChildren()) do
                    if c.Name == "JerryStore_AimOnly" then
                        pcall(function() c:Destroy() end)
                    end
                end
            end
        end
    end
    clearOld()

    gui = Instance.new("ScreenGui")
    gui.Name = "JerryStore_AimOnly"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

    -- 🔑 LAPIS 1: Parent ke CoreGui (kebal dari game)
    local parented = pcall(function()
        gui.Parent = game:GetService("CoreGui")
    end)
    if not parented then
        -- Fallback ke PlayerGui kalau CoreGui diblokir
        gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
    end

    main = Instance.new("Frame")
    main.Size = UDim2.new(0, 190, 0, 280)
    main.Position = UDim2.new(0, 20, 0, 150)
    main.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
    main.BorderSizePixel = 0
    main.Active = true
    main.ClipsDescendants = true
    main.Parent = gui
    Instance.new("UICorner", main).CornerRadius = UDim.new(0, 8)

    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 28)
    header.BackgroundColor3 = Color3.fromRGB(35, 30, 25)
    header.BorderSizePixel = 0
    header.Parent = main
    Instance.new("UICorner", header).CornerRadius = UDim.new(0, 8)

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -30, 1, 0)
    title.Position = UDim2.new(0, 10, 0, 0)
    title.BackgroundTransparency = 1
    title.Text = "👑 Jerry Store 💀"
    title.TextColor3 = Color3.fromRGB(255, 215, 0)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 11
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = header

    local hideBtn = Instance.new("TextButton")
    hideBtn.Size = UDim2.new(0, 18, 0, 18)
    hideBtn.Position = UDim2.new(1, -24, 0, 5)
    hideBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
    hideBtn.Text = "−"
    hideBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    hideBtn.Font = Enum.Font.GothamBold
    hideBtn.TextSize = 14
    hideBtn.BorderSizePixel = 0
    hideBtn.Parent = header
    Instance.new("UICorner", hideBtn).CornerRadius = UDim.new(0, 4)

    toggleBtn = Instance.new("TextButton")
    toggleBtn.Size = UDim2.new(0, 45, 0, 45)
    toggleBtn.Position = UDim2.new(0, 20, 0, 80)
    toggleBtn.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
    toggleBtn.BackgroundTransparency = 0.3
    toggleBtn.Text = "💀"
    toggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    toggleBtn.Font = Enum.Font.GothamBold
    toggleBtn.TextSize = 24
    toggleBtn.BorderSizePixel = 0
    toggleBtn.Visible = false
    toggleBtn.Parent = gui
    Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(1, 0)

    makeDraggable(main, header)
    makeDraggable(toggleBtn, toggleBtn)

    hideBtn.MouseButton1Click:Connect(function()
        main.Visible = false
        toggleBtn.Visible = true
    end)

    toggleBtn.MouseButton1Click:Connect(function()
        main.Visible = true
        toggleBtn.Visible = false
    end)

    -- ========== TOMBOL FITUR ==========
    local y = 34
    local function makeToggleBtn(label, initialState, callback)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0.9, 0, 0, 26)
        b.Position = UDim2.new(0.05, 0, 0, y)
        b.BackgroundColor3 = initialState and Color3.fromRGB(30, 160, 70) or Color3.fromRGB(80, 80, 80)
        b.TextColor3 = Color3.fromRGB(255, 255, 255)
        b.Font = Enum.Font.GothamBold
        b.TextSize = 10
        b.Text = label .. ": " .. (initialState and "ON" or "OFF")
        b.BorderSizePixel = 0
        b.Parent = main
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 5)

        local state = initialState
        b.MouseButton1Click:Connect(function()
            state = not state
            b.BackgroundColor3 = state and Color3.fromRGB(30, 160, 70) or Color3.fromRGB(80, 80, 80)
            b.Text = label .. ": " .. (state and "ON" or "OFF")
            callback(state)
        end)
        y = y + 30
        return b
    end

    local function makeCycleBtn(label, initialText, bgColor, onClick)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0.9, 0, 0, 26)
        b.Position = UDim2.new(0.05, 0, 0, y)
        b.BackgroundColor3 = bgColor
        b.TextColor3 = Color3.fromRGB(255, 255, 255)
        b.Font = Enum.Font.GothamBold
        b.TextSize = 10
        b.Text = label .. ": " .. initialText
        b.BorderSizePixel = 0
        b.Parent = main
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 5)
        b.MouseButton1Click:Connect(function()
            local newText, newBg = onClick()
            if newText then b.Text = label .. ": " .. newText end
            if newBg then b.BackgroundColor3 = newBg end
        end)
        y = y + 30
        return b
    end

    makeToggleBtn("Silent Aim (Body)", Config.SilentAimEnabled, function(state)
        Config.SilentAimEnabled = state
        if not state then SilentPart = nil end
    end)

    makeToggleBtn("Crosshair", CrosshairEnabled, function(state)
        CrosshairEnabled = state
        if not state and hasDrawing then hideAll() end
    end)

    -- Style
    local styles = { "Plus", "Dot", "Cross", "T", "X" }
    local styleIcons = { Plus = "➕", Dot = "⚫", Cross = "✚", T = "⊤", X = "✖" }
    local styleIndex = 1
    makeCycleBtn("Style", styleIcons[CrosshairStyle] .. " " .. CrosshairStyle, Color3.fromRGB(90, 60, 160), function()
        styleIndex = styleIndex % #styles + 1
        CrosshairStyle = styles[styleIndex]
        return styleIcons[CrosshairStyle] .. " " .. CrosshairStyle
    end)

    -- Ukuran
    local sizeList = { "Kecil", "Sedang", "Besar" }
    local sizeIndex = 2
    makeCycleBtn("Ukuran", CrosshairSize, Color3.fromRGB(90, 60, 160), function()
        sizeIndex = sizeIndex % #sizeList + 1
        CrosshairSize = sizeList[sizeIndex]
        return CrosshairSize
    end)

    -- Warna
    local colorIndex = 1
    local colorList = {
        { name = "🔴 MERAH",  color = Color3.fromRGB(255, 0, 0),   bg = Color3.fromRGB(200, 30, 30)   },
        { name = "🔵 BIRU",   color = Color3.fromRGB(0, 150, 255), bg = Color3.fromRGB(30, 90, 200)   },
        { name = "🟢 HIJAU",  color = Color3.fromRGB(0, 255, 80),  bg = Color3.fromRGB(30, 160, 70)   },
        { name = "🟡 KUNING", color = Color3.fromRGB(255, 220, 0), bg = Color3.fromRGB(160, 140, 20)  },
        { name = "🟣 UNGU",   color = Color3.fromRGB(180, 0, 255), bg = Color3.fromRGB(100, 30, 160)  },
        { name = "🩷 PINK",   color = Color3.fromRGB(255, 105, 180), bg = Color3.fromRGB(200, 70, 140) },
        { name = "🌈 RAINBOW",color = nil,                          bg = Color3.fromRGB(150, 60, 200)  },
    }
    makeCycleBtn("Warna", colorList[1].name, colorList[1].bg, function()
        colorIndex = colorIndex % #colorList + 1
        local c = colorList[colorIndex]
        if c.name == "🌈 RAINBOW" then
            RainbowMode = true
        else
            RainbowMode = false
            CrosshairColor = c.color
        end
        return c.name, c.bg
    end)

    -- Lock GUI
    local lockBtn = Instance.new("TextButton")
    lockBtn.Size = UDim2.new(0.9, 0, 0, 26)
    lockBtn.Position = UDim2.new(0.05, 0, 0, y)
    lockBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
    lockBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    lockBtn.Font = Enum.Font.GothamBold
    lockBtn.TextSize = 10
    lockBtn.Text = "Gembok: 🔓 (Bebas)"
    lockBtn.BorderSizePixel = 0
    lockBtn.Parent = main
    Instance.new("UICorner", lockBtn).CornerRadius = UDim.new(0, 5)

    lockBtn.MouseButton1Click:Connect(function()
        Config.CrownLocked = not Config.CrownLocked
        if Config.CrownLocked then
            lockBtn.Text = "Gembok: 🔒 (Terkunci)"
            lockBtn.BackgroundColor3 = Color3.fromRGB(30, 160, 70)
        else
            lockBtn.Text = "Gembok: 🔓 (Bebas)"
            lockBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
        end
    end)
end

-- 🛡️ LAPIS 2: BUILD PERTAMA + DETEKSI REAL-TIME + WATCHDOG
buildGUI()

-- Deteksi GUI dihapus dari PlayerGui (real-time)
do
    local pg = LocalPlayer:WaitForChild("PlayerGui", 10)
    if pg then
        pg.ChildRemoved:Connect(function(child)
            if child.Name == "JerryStore_AimOnly" then
                task.wait(0.1)
                buildGUI()
            end
        end)
    end
end

-- Deteksi GUI dihapus dari CoreGui (real-time)
do
    local cg = game:GetService("CoreGui")
    cg.ChildRemoved:Connect(function(child)
        if child.Name == "JerryStore_AimOnly" then
            task.wait(0.1)
            buildGUI()
        end
    end)
end

-- Deteksi parent GUI di-set nil
if gui then
    gui.AncestryChanged:Connect(function(_, parent)
        if not parent then
            task.wait(0.1)
            buildGUI()
        end
    end)
end

-- CharacterAdded (respawn)
LocalPlayer.CharacterAdded:Connect(function()
    task.wait(1)
    if not gui or not gui.Parent then
        buildGUI()
    end
end)

-- Watchdog (anti-stack)
local INSTANCE_ID = tostring(os.clock()) .. "_" .. tostring(math.random(1, 99999))
_G.__JerryStoreWatchdogID = INSTANCE_ID
task.spawn(function()
    while _G.__JerryStoreWatchdogID == INSTANCE_ID do
        task.wait(1)
        if _G.__JerryStoreWatchdogID == INSTANCE_ID and (not gui or not gui.Parent) then
            buildGUI()
        end
    end
end)

-- ========== FALLBACK DOT ==========
local fbDot
if not hasDrawing then
    fbDot = Instance.new("Frame")
    fbDot.Size = UDim2.new(0, 10, 0, 10)
    fbDot.AnchorPoint = Vector2.new(0.5, 0.5)
    fbDot.Position = UDim2.new(0.5, 0, 0.5, 0)
    fbDot.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    fbDot.BorderSizePixel = 0
    fbDot.Visible = false
    fbDot.Parent = gui
    Instance.new("UICorner", fbDot).CornerRadius = UDim.new(1, 0)
end

-- ========== LOOP UTAMA ==========
local lastTargetUpdate = 0
RunService.RenderStepped:Connect(function(dt)
    local now = tick()

    if now - lastTargetUpdate >= 0.1 then
        lastTargetUpdate = now
        if Config.SilentAimEnabled then
            local _, part = getClosestKiller()
            SilentPart = part or nil
        else
            SilentPart = nil
        end
    end

    if RainbowMode then
        RainbowHue = (RainbowHue + dt * 0.5) % 1
    end

    if CrosshairEnabled then
        local vp = Camera.ViewportSize
        local center = Vector2.new(vp.X / 2, vp.Y / 2)
        if hasDrawing then
            drawCrosshair(center)
        elseif fbDot then
            if RainbowMode then
                fbDot.BackgroundColor3 = Color3.fromHSV(RainbowHue, 1, 1)
            else
                fbDot.BackgroundColor3 = CrosshairColor
            end
            fbDot.Visible = true
        end
    else
        if hasDrawing then
            hideAll()
        elseif fbDot then
            fbDot.Visible = false
        end
    end
end)

print("[VD] 👑 Jerry Store 💀 GUI Anti-Hilang — Loaded!")
print("[VD] 3 Lapis Proteksi: CoreGui + Real-time Detect + Watchdog ✅")
