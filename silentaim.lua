--[[
    👑 Jerry Store 💀
    Violence District - Silent Aim + Multi Crosshair + POV Lingkaran (ON/OFF + Slider)
    GUI ANTI-HILANG — 3 Lapis Proteksi (UI STYLE UPDATE)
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
local CrosshairEnabled = false
local CrosshairStyle = "Plus"
local CrosshairSize  = "Sedang"
local RainbowMode    = false
local RainbowHue     = 0

-- 👇 TAMBAHAN: nilai POV slider (persen 50% - 250%)
local POVScale = 100

-- 👇 TAMBAHAN: on/off POV lingkaran
local POVEnabled = true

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

-- ========== POV LINGKARAN (TAMBAHAN) ==========
local povCircle
local povLine
if hasDrawing then
    povCircle = Drawing.new("Circle")
    povCircle.Filled = false
    povCircle.Thickness = 2
    povCircle.NumSides = 48
    povCircle.Transparency = 0.9
    povCircle.Color = Color3.fromRGB(255, 0, 0)
    povCircle.Visible = false

    povLine = Drawing.new("Line")
    povLine.Thickness = 1.5
    povLine.Transparency = 0.6
    povLine.Color = Color3.fromRGB(255, 0, 0)
    povLine.Visible = false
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

-- ========== FUNGSI DRAW POV LINGKARAN (TAMBAHAN) ==========
local function drawSilentPOV()
    if not hasDrawing then return end

    -- Kalau POV dimatikan / tidak ada target / silent aim off → sembunyikan
    if not POVEnabled or not Config.SilentAimEnabled or not SilentPart or not SilentPart.Parent then
        povCircle.Visible = false
        povLine.Visible = false
        return
    end

    local hum = SilentPart.Parent:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then
        povCircle.Visible = false
        povLine.Visible = false
        return
    end

    -- Posisi target terprediksi (pakai fungsi existing, tidak diubah)
    local worldPos = getTargetPosition(SilentPart)
    local screenPos, onScreen = Camera:WorldToViewportPoint(worldPos)
    if not onScreen then
        povCircle.Visible = false
        povLine.Visible = false
        return
    end

    local vp = Camera.ViewportSize
    local center = Vector2.new(vp.X / 2, vp.Y / 2)
    local target2D = Vector2.new(screenPos.X, screenPos.Y)

    -- Radius lingkaran: skala dengan jarak + POVScale slider
    local dist = (worldPos - Camera.CFrame.Position).Magnitude
    local mult = POVScale / 100
    local radius = math.clamp((1200 / math.max(dist, 1)) * mult, 6 * mult, 120 * mult)

    -- Warna dinamis: merah → rainbow kalau mode rainbow aktif
    local col = RainbowMode and Color3.fromHSV(RainbowHue, 1, 1) or Color3.fromRGB(255, 50, 50)
    povCircle.Color = col
    povLine.Color = col

    -- Lingkaran nempel di target
    povCircle.Position = target2D
    povCircle.Radius = radius
    povCircle.Visible = true

    -- Garis dari crosshair tengah ke target (indikator silent aim aktif)
    povLine.From = center
    povLine.To = target2D
    povLine.Visible = true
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

local function buildGUI()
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

    local parented = pcall(function() gui.Parent = game:GetService("CoreGui") end)
    if not parented then gui.Parent = LocalPlayer:WaitForChild("PlayerGui") end

    main = Instance.new("Frame")
    main.Size = UDim2.new(0, 260, 0, 340)
    main.Position = UDim2.new(0.5, -130, 0.5, -170)
    main.BackgroundColor3 = Color3.fromRGB(25, 24, 30)
    main.BorderSizePixel = 0
    main.Active = true
    main.ClipsDescendants = true
    main.Parent = gui
    Instance.new("UICorner", main).CornerRadius = UDim.new(0, 8)

    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 35)
    header.BackgroundColor3 = Color3.fromRGB(35, 34, 42)
    header.BorderSizePixel = 0
    header.Parent = main
    Instance.new("UICorner", header).CornerRadius = UDim.new(0, 8)

    local titleLayout = Instance.new("Frame")
    titleLayout.Size = UDim2.new(1, -60, 1, 0)
    titleLayout.BackgroundTransparency = 1
    titleLayout.Parent = header

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, 0, 1, 0)
    title.BackgroundTransparency = 1
    title.Text = "👑 JERRY STORE"
    title.TextColor3 = Color3.fromRGB(255, 255, 255)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 12
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = titleLayout
    Instance.new("UIPadding", titleLayout).PaddingLeft = UDim.new(0, 10)

    local btnHolder = Instance.new("Frame")
    btnHolder.Size = UDim2.new(0, 55, 0, 35)
    btnHolder.Position = UDim2.new(1, -60, 0, 0)
    btnHolder.BackgroundTransparency = 1
    btnHolder.Parent = header

    local hideBtn = Instance.new("TextButton")
    hideBtn.Size = UDim2.new(0, 22, 0, 22)
    hideBtn.Position = UDim2.new(0, 0, 0.5, -11)
    hideBtn.BackgroundColor3 = Color3.fromRGB(60, 60, 65)
    hideBtn.Text = "−"
    hideBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    hideBtn.Font = Enum.Font.GothamBold
    hideBtn.TextSize = 14
    hideBtn.BorderSizePixel = 0
    hideBtn.Parent = btnHolder
    Instance.new("UICorner", hideBtn).CornerRadius = UDim.new(0, 4)

    local closeBtn = Instance.new("TextButton")
    closeBtn.Size = UDim2.new(0, 22, 0, 22)
    closeBtn.Position = UDim2.new(0, 28, 0.5, -11)
    closeBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
    closeBtn.Text = "✕"
    closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    closeBtn.Font = Enum.Font.GothamBold
    closeBtn.TextSize = 14
    closeBtn.BorderSizePixel = 0
    closeBtn.Parent = btnHolder
    Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 4)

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

    hideBtn.MouseButton1Click:Connect(function() main.Visible = false; toggleBtn.Visible = true end)
    closeBtn.MouseButton1Click:Connect(function() main.Visible = false; toggleBtn.Visible = true end)
    toggleBtn.MouseButton1Click:Connect(function() main.Visible = true; toggleBtn.Visible = false end)

    local scroll = Instance.new("ScrollingFrame")
    scroll.Size = UDim2.new(1, -20, 1, -70)
    scroll.Position = UDim2.new(0, 10, 0, 45)
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 2
    scroll.ScrollBarImageColor3 = Color3.fromRGB(100, 100, 100)
    scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.Parent = main

    local listLayout = Instance.new("UIListLayout")
    listLayout.Padding = UDim.new(0, 8)
    listLayout.SortOrder = Enum.SortOrder.LayoutOrder
    listLayout.Parent = scroll

    local function createSwitch(labelText, iconText, initialState, callback)
        local bg = Instance.new("Frame")
        bg.Size = UDim2.new(1, 0, 0, 38)
        bg.BackgroundColor3 = Color3.fromRGB(35, 34, 42)
        bg.BorderSizePixel = 0
        bg.Parent = scroll
        Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 6)

        local txt = Instance.new("TextLabel")
        txt.Size = UDim2.new(1, -60, 1, 0)
        txt.Position = UDim2.new(0, 10, 0, 0)
        txt.BackgroundTransparency = 1
        txt.Text = iconText .. " " .. labelText
        txt.TextColor3 = Color3.fromRGB(255, 255, 255)
        txt.Font = Enum.Font.GothamBold
        txt.TextSize = 11
        txt.TextXAlignment = Enum.TextXAlignment.Left
        txt.Parent = bg

        local switchBg = Instance.new("Frame")
        switchBg.Size = UDim2.new(0, 36, 0, 20)
        switchBg.Position = UDim2.new(1, -46, 0.5, -10)
        switchBg.BackgroundColor3 = initialState and Color3.fromRGB(40, 200, 80) or Color3.fromRGB(60, 60, 65)
        switchBg.BorderSizePixel = 0
        switchBg.Parent = bg
        Instance.new("UICorner", switchBg).CornerRadius = UDim.new(1, 0)

        local dot = Instance.new("Frame")
        dot.Size = UDim2.new(0, 16, 0, 16)
        dot.Position = initialState and UDim2.new(1, -18, 0.5, -8) or UDim2.new(0, 2, 0.5, -8)
        dot.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        dot.BorderSizePixel = 0
        dot.Parent = switchBg
        Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)

        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, 0, 1, 0)
        btn.BackgroundTransparency = 1
        btn.Text = ""
        btn.Parent = bg

        local state = initialState
        btn.MouseButton1Click:Connect(function()
            state = not state
            switchBg.BackgroundColor3 = state and Color3.fromRGB(40, 200, 80) or Color3.fromRGB(60, 60, 65)
            dot.Position = state and UDim2.new(1, -18, 0.5, -8) or UDim2.new(0, 2, 0.5, -8)
            callback(state)
        end)
    end

    local function createList(labelText, initialValue, callback, isColor)
        local bg = Instance.new("Frame")
        bg.Size = UDim2.new(1, 0, 0, 32)
        bg.BackgroundColor3 = Color3.fromRGB(35, 34, 42)
        bg.BorderSizePixel = 0
        bg.Parent = scroll
        Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 6)

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(0.4, 0, 1, 0)
        lbl.Position = UDim2.new(0, 10, 0, 0)
        lbl.BackgroundTransparency = 1
        lbl.Text = labelText
        lbl.TextColor3 = Color3.fromRGB(180, 180, 180)
        lbl.Font = Enum.Font.GothamBold
        lbl.TextSize = 11
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Parent = bg

        local val = Instance.new("TextLabel")
        val.Size = UDim2.new(0.4, 0, 1, 0)
        val.Position = UDim2.new(0.4, 0, 0, 0)
        val.BackgroundTransparency = 1
        val.Text = initialValue
        val.TextColor3 = isColor and Color3.fromRGB(255, 50, 50) or Color3.fromRGB(255, 200, 50)
        val.Font = Enum.Font.Gotham
        val.TextSize = 11
        val.TextXAlignment = Enum.TextXAlignment.Left
        val.Parent = bg

        local arrowBtn = Instance.new("TextButton")
        arrowBtn.Size = UDim2.new(0, 24, 0, 24)
        arrowBtn.Position = UDim2.new(1, -30, 0.5, -12)
        arrowBtn.BackgroundColor3 = Color3.fromRGB(50, 50, 55)
        arrowBtn.Text = "▫"
        arrowBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
        arrowBtn.Font = Enum.Font.GothamBold
        arrowBtn.TextSize = 12
        arrowBtn.BorderSizePixel = 0
        arrowBtn.Parent = bg
        Instance.new("UICorner", arrowBtn).CornerRadius = UDim.new(0, 4)

        arrowBtn.MouseButton1Click:Connect(function()
            local newVal, newColor = callback()
            val.Text = newVal
            if newColor then val.TextColor3 = newColor end
        end)
    end

    -- 👇 TAMBAHAN: fungsi slider POV
    local function createPOVSlider()
        local bg = Instance.new("Frame")
        bg.Size = UDim2.new(1, 0, 0, 54)
        bg.BackgroundColor3 = Color3.fromRGB(35, 34, 42)
        bg.BorderSizePixel = 0
        bg.Parent = scroll
        Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 6)

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -20, 0, 20)
        lbl.Position = UDim2.new(0, 10, 0, 5)
        lbl.BackgroundTransparency = 1
        lbl.Text = "POV SIZE: " .. POVScale .. "%"
        lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
        lbl.Font = Enum.Font.GothamBold
        lbl.TextSize = 11
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Parent = bg

        local track = Instance.new("Frame")
        track.Size = UDim2.new(1, -20, 0, 6)
        track.Position = UDim2.new(0, 10, 0, 34)
        track.BackgroundColor3 = Color3.fromRGB(60, 60, 65)
        track.BorderSizePixel = 0
        track.Parent = bg
        Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

        local fill = Instance.new("Frame")
        fill.Size = UDim2.new((POVScale - 50) / 200, 0, 1, 0)
        fill.BackgroundColor3 = Color3.fromRGB(40, 200, 80)
        fill.BorderSizePixel = 0
        fill.Parent = track
        Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

        local knob = Instance.new("Frame")
        knob.Size = UDim2.new(0, 14, 0, 14)
        knob.AnchorPoint = Vector2.new(0.5, 0.5)
        knob.Position = UDim2.new((POVScale - 50) / 200, 0, 0.5, 0)
        knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        knob.BorderSizePixel = 0
        knob.Parent = track
        Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

        local clickArea = Instance.new("TextButton")
        clickArea.Size = UDim2.new(1, 20, 0, 20)
        clickArea.Position = UDim2.new(0, -10, 0.5, -10)
        clickArea.BackgroundTransparency = 1
        clickArea.Text = ""
        clickArea.Parent = track

        local dragging = false

        local function updateFromX(x)
            local rel = math.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
            POVScale = math.floor(50 + rel * 200)
            fill.Size = UDim2.new(rel, 0, 1, 0)
            knob.Position = UDim2.new(rel, 0, 0.5, 0)
            lbl.Text = "POV SIZE: " .. POVScale .. "%"
        end

        clickArea.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1
               or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                updateFromX(input.Position.X)
            end
        end)

        UserInputService.InputChanged:Connect(function(input)
            if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
                             or input.UserInputType == Enum.UserInputType.Touch) then
                updateFromX(input.Position.X)
            end
        end)

        UserInputService.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1
               or input.UserInputType == Enum.UserInputType.Touch then
                dragging = false
            end
        end)
    end

    createSwitch("SILENT AIM", "⚡", Config.SilentAimEnabled, function(state)
        Config.SilentAimEnabled = state
        if not state then SilentPart = nil end
    end)

    createSwitch("CROSSHAIR", "🎯", CrosshairEnabled, function(state)
        CrosshairEnabled = state
        if not state and hasDrawing then hideAll() end
    end)

    local styles = { "Plus", "Dot", "Cross", "T", "X" }
    local styleIcons = { Plus = "➕", Dot = "⚫", Cross = "✚", T = "⊤", X = "✖" }
    local styleIndex = 1
    createList("STYLE", "➕ Plus", function()
        styleIndex = styleIndex % #styles + 1
        CrosshairStyle = styles[styleIndex]
        return styleIcons[CrosshairStyle] .. " " .. CrosshairStyle
    end)

    local sizeList = { "Kecil", "Sedang", "Besar" }
    local sizeIndex = 2
    createList("UKURAN", "Sedang", function()
        sizeIndex = sizeIndex % #sizeList + 1
        CrosshairSize = sizeList[sizeIndex]
        return CrosshairSize
    end)

    local colorIndex = 1
    local colorList = {
        { name = "🔴 Merah",  color = Color3.fromRGB(255, 0, 0) },
        { name = "🔵 Biru",   color = Color3.fromRGB(0, 150, 255) },
        { name = "🟢 Hijau",  color = Color3.fromRGB(0, 255, 80) },
        { name = "🟡 Kuning", color = Color3.fromRGB(255, 220, 0) },
        { name = "🟣 Ungu",   color = Color3.fromRGB(180, 0, 255) },
        { name = "🩷 Pink",   color = Color3.fromRGB(255, 105, 180) },
        { name = "🌈 Rainbow",color = nil },
    }
    createList("WARNA", "🔴 Merah", function()
        colorIndex = colorIndex % #colorList + 1
        local c = colorList[colorIndex]
        if c.name == "🌈 Rainbow" then
            RainbowMode = true
            return c.name, Color3.fromRGB(255, 255, 255)
        else
            RainbowMode = false
            CrosshairColor = c.color
            return c.name, c.color
        end
    end, true)

    -- 👇 TAMBAHAN: switch ON/OFF POV lingkaran
    createSwitch("POV LINGKARAN", "⭕", POVEnabled, function(state)
        POVEnabled = state
        if not state and hasDrawing then
            povCircle.Visible = false
            povLine.Visible = false
        end
    end)

    -- 👇 TAMBAHAN: slider ukuran POV
    createPOVSlider()

    local lockBg = Instance.new("Frame")
    lockBg.Size = UDim2.new(1, 0, 0, 36)
    lockBg.BackgroundColor3 = Color3.fromRGB(35, 34, 42)
    lockBg.BorderSizePixel = 0
    lockBg.Parent = scroll
    Instance.new("UICorner", lockBg).CornerRadius = UDim.new(0, 6)

    local lockTxt = Instance.new("TextLabel")
    lockTxt.Size = UDim2.new(1, 0, 1, 0)
    lockTxt.BackgroundTransparency = 1
    lockTxt.Text = "🔒 GEMBOK: BEBAS"
    lockTxt.TextColor3 = Color3.fromRGB(255, 255, 255)
    lockTxt.Font = Enum.Font.GothamBold
    lockTxt.TextSize = 11
    lockTxt.TextXAlignment = Enum.TextXAlignment.Left
    lockTxt.Parent = lockBg
    Instance.new("UIPadding", lockTxt).PaddingLeft = UDim.new(0, 10)

    local lockBtn = Instance.new("TextButton")
    lockBtn.Size = UDim2.new(1, 0, 1, 0)
    lockBtn.BackgroundTransparency = 1
    lockBtn.Text = ""
    lockBtn.Parent = lockBg

    lockBtn.MouseButton1Click:Connect(function()
        Config.CrownLocked = not Config.CrownLocked
        if Config.CrownLocked then
            lockTxt.Text = "🔓 GEMBOK: TERKUNCI"
            lockTxt.TextColor3 = Color3.fromRGB(40, 200, 80)
        else
            lockTxt.Text = "🔒 GEMBOK: BEBAS"
            lockTxt.TextColor3 = Color3.fromRGB(255, 255, 255)
        end
    end)

    local footer = Instance.new("TextLabel")
    footer.Size = UDim2.new(1, 0, 0, 20)
    footer.Position = UDim2.new(0, 0, 1, -20)
    footer.BackgroundTransparency = 1
    footer.Text = "v2.3 - Violence District 💀"
    footer.TextColor3 = Color3.fromRGB(100, 100, 100)
    footer.Font = Enum.Font.Gotham
    footer.TextSize = 10
    footer.Parent = main
end

buildGUI()

do
    local pg = LocalPlayer:WaitForChild("PlayerGui", 10)
    if pg then
        pg.ChildRemoved:Connect(function(child)
            if child.Name == "JerryStore_AimOnly" then
                task.wait(0.1); buildGUI()
            end
        end)
    end
end

do
    local cg = game:GetService("CoreGui")
    cg.ChildRemoved:Connect(function(child)
        if child.Name == "JerryStore_AimOnly" then
            task.wait(0.1); buildGUI()
        end
    end)
end

if gui then
    gui.AncestryChanged:Connect(function(_, parent)
        if not parent then
            task.wait(0.1); buildGUI()
        end
    end)
end

LocalPlayer.CharacterAdded:Connect(function()
    task.wait(1)
    if not gui or not gui.Parent then buildGUI() end
end)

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

    -- 👇 TAMBAHAN: render POV lingkaran silent aim
    drawSilentPOV()
end)

print("[VD] 👑 Jerry Store 💀 GUI Anti-Hilang — Loaded!")
print("[VD] 3 Lapis Proteksi: CoreGui + Real-time Detect + Watchdog ✅")
print("[VD] 🎯 POV Lingkaran Silent Aim + ON/OFF + Slider aktif ✅")
