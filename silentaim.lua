--[[
    👑 Jerry Store v4.0 💀 — ULTIMATE GHOST EDITION
    Game: Violence District / Horror Survival
    ✅ Karakter 100% Normal (Anti-Beku, Anti-Jalan di Tempat)
    ✅ Killer ESP & Tracer (Tembus Tembok)
    ✅ Full pcall Protection (Anti-Crash)
    ✅ Support PC & HP
]]

local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer      = Players.LocalPlayer
local Camera           = workspace.CurrentCamera
local Mouse            = LocalPlayer:GetMouse()

-- ========== KONFIGURASI ==========
local Config = {
    SilentAimEnabled  = true,
    ESPEnabled        = true,
    TracerEnabled     = true,
    TargetPart        = "HumanoidRootPart",
    MaxDistance       = 2000,
    PredictMultiplier = 0.12,
    CrownLocked       = false,
}

local KILLER_KEYWORDS = { "killer","murderer","slayer","hunter","thekiller","monster","pembunuh" }
local SilentPart = nil
local isInteracting = false
local lastInteractCheck = 0

-- State Visual
local CrosshairEnabled = false
local CrosshairColor   = Color3.fromRGB(255, 0, 0)
local CrosshairStyle   = "Plus"
local CrosshairSize    = "Sedang"
local RainbowMode      = false
local RainbowHue       = 0
local POVScale         = 100
local POVEnabled       = true

-- Safe Drawing Init
local hasDrawing = pcall(function() 
    local t = Drawing.new("Line") t:Remove() return true 
end)

local lineTop, lineBottom, lineLeft, lineRight, lineDiag1, lineDiag2, dotCircle, povCircle, povLine
local espLines = {} -- Tabel buat nyimpen garis tracer

if hasDrawing then
    local function newLine()
        local l = Drawing.new("Line")
        l.Thickness = 2; l.Transparency = 0.9; l.Visible = false
        return l
    end
    lineTop, lineBottom = newLine(), newLine()
    lineLeft, lineRight = newLine(), newLine()
    lineDiag1, lineDiag2 = newLine(), newLine()
    
    dotCircle = Drawing.new("Circle")
    dotCircle.Filled = true; dotCircle.Transparency = 0.1; dotCircle.Visible = false
    
    povCircle = Drawing.new("Circle")
    povCircle.Filled = false; povCircle.Thickness = 2; povCircle.NumSides = 48
    povCircle.Transparency = 0.9; povCircle.Visible = false
    
    povLine = Drawing.new("Line")
    pcall(function() povLine.Thickness = 2 end)
    povLine.Transparency = 0.6; povLine.Visible = false
end

local SIZES = {
    Kecil  = { gap = 5,  len = 7,  dot = 4, thickness = 1.5 },
    Sedang = { gap = 8,  len = 11, dot = 6, thickness = 2   },
    Besar  = { gap = 12, len = 16, dot = 8, thickness = 2.5 },
}

-- ========== 1. SMART INTERACTION (ANTI-BEKU) ==========
local function checkIsInteracting()
    local char = LocalPlayer.Character
    if not char then return false end
    local hum = char:FindFirstChildOfClass("Humanoid")
    local root = char:FindFirstChild("HumanoidRootPart")
    if not hum or not root then return false end

    local okW, ws = pcall(function() return hum.WalkSpeed end)
    local okA, anchored = pcall(function() return root.Anchored end)
    if (okW and ws <= 1) or (okA and anchored) then return true end

    local okP, parts = pcall(function() return workspace:GetPartBoundsInRadius(root.Position, 10) end)
    if okP and parts then
        for _, part in ipairs(parts) do
            if part:FindFirstChildOfClass("ProximityPrompt") then return true end
        end
    end

    local tool = char:FindFirstChildOfClass("Tool")
    if tool then
        local tName = string.lower(tool.Name)
        if string.find(tName, "gen") or string.find(tName, "repair") or string.find(tName, "fix") then return true end
    end
    return false
end

-- ========== 2. MOVEMENT GUARD ==========
local function isRunning()
    local char = LocalPlayer.Character
    if not char then return false end
    local root = char:FindFirstChild("HumanoidRootPart")
    if root then
        local v = root.AssemblyLinearVelocity
        if Vector3.new(v.X, 0, v.Z).Magnitude > 5 then return true end
    end
    return false
end

-- ========== 3. TARGETING & ESP UTILS ==========
local function isKiller(plr)
    if plr == LocalPlayer then return false end
    local char = plr.Character
    if not char then return false end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then return false end
    
    if plr.Team then
        local tn = string.lower(plr.Team.Name)
        for _, kw in ipairs(KILLER_KEYWORDS) do
            if string.find(tn, kw, 1, true) then return true end
        end
    end
    return false
end

local function getClosestTarget()
    local myChar = LocalPlayer.Character
    if not myChar then return nil end
    local myRoot = myChar:FindFirstChild("HumanoidRootPart")
    if not myRoot then return nil end

    local closest, closestPart = nil, nil
    local shortest = Config.MaxDistance

    for _, plr in ipairs(Players:GetPlayers()) do
        if isKiller(plr) then
            local char = plr.Character
            local part = char:FindFirstChild(Config.TargetPart) or char:FindFirstChild("HumanoidRootPart")
            if part then
                local ok, dist = pcall(function() return (part.Position - myRoot.Position).Magnitude end)
                if ok and dist < shortest then
                    shortest = dist; closest = plr; closestPart = part
                end
            end
        end
    end
    return closestPart
end

local function getTargetPosition(part)
    if not part or not part.Parent then return nil end
    local okP, pos = pcall(function() return part.Position end)
    local okV, vel = pcall(function() return part.AssemblyLinearVelocity end)
    if not okP or not pos then return nil end
    if not okV or not vel then vel = Vector3.new(0,0,0) end

    local okC, camPos = pcall(function() return Camera.CFrame.Position end)
    if not okC or not camPos then return pos end

    local dist = (pos - camPos).Magnitude
    local mult = dist > 200 and (Config.PredictMultiplier * 1.2) or Config.PredictMultiplier
    return pos + (vel * mult)
end

-- ========== 4. SECURE HOOK ==========
if getrawmetatable and setreadonly and newcclosure then
    pcall(function()
        local mt = getrawmetatable(game)
        local oldNamecall = mt.__namecall
        setreadonly(mt, false)

        mt.__namecall = newcclosure(function(self, ...)
            local method = getnamecallmethod()
            local args   = { ... }
            local now = tick()

            if now - lastInteractCheck > 0.1 then
                lastInteractCheck = now
                isInteracting = checkIsInteracting()
            end

            local canHook = not isInteracting and Config.SilentAimEnabled and SilentPart and SilentPart.Parent
            
            if canHook then
                local targetPos = getTargetPosition(SilentPart)
                if targetPos then
                    if self == Camera and (method == "ScreenPointToRay" or method == "ViewportPointToRay") then
                        local origin = Camera.CFrame.Position
                        return Ray.new(origin, (targetPos - origin).Unit * 500)
                    end

                    if self == Mouse and method == "get" and type(args[1]) == "string" then
                        if not isRunning() then
                            if args[1] == "Hit" then
                                return CFrame.new(targetPos) * Camera.CFrame.Rotation
                            elseif args[1] == "UnitRay" then
                                local okO, origin = pcall(function() return Mouse.Origin.Position end)
                                if okO and origin then
                                    return Ray.new(origin, (targetPos - origin).Unit * 500)
                                end
                            end
                        end
                    end
                end
            end
            return oldNamecall(self, ...)
        end)

        setreadonly(mt, true)
    end)
end

-- ========== 5. BACKGROUND SCAN & ESP HIGHLIGHT ==========
task.spawn(function()
    while task.wait(0.15) do
        pcall(function()
            if Config.SilentAimEnabled and not isInteracting then
                SilentPart = getClosestTarget()
            else
                SilentPart = nil
            end

            -- ESP Highlight (Bikin killer nyala merah)
            for _, plr in ipairs(Players:GetPlayers()) do
                if isKiller(plr) and Config.ESPEnabled then
                    local char = plr.Character
                    if char then
                        for _, part in ipairs(char:GetDescendants()) do
                            if part:IsA("BasePart") then
                                local hl = part:FindFirstChild("JerryESP")
                                if not hl then
                                    hl = Instance.new("Highlight")
                                    hl.Name = "JerryESP"
                                    hl.FillColor = Color3.fromRGB(255, 0, 0)
                                    hl.OutlineColor = Color3.fromRGB(255, 255, 255)
                                    hl.FillTransparency = 0.5
                                    hl.Parent = char
                                end
                            end
                        end
                    end
                end
            end
            
            -- Cleanup ESP kalau player mati
            for _, plr in ipairs(Players:GetPlayers()) do
                if not isKiller(plr) and plr.Character then
                    local hl = plr.Character:FindFirstChild("JerryESP")
                    if hl then hl:Destroy() end
                end
            end
        end)
    end
end)

-- ========== 6. RENDER LOOP ==========
RunService.RenderStepped:Connect(function(dt)
    pcall(function()
        if RainbowMode then RainbowHue = (RainbowHue + dt * 0.5) % 1 end
        
        -- Crosshair
        if CrosshairEnabled and hasDrawing then
            local vp = Camera.ViewportSize
            local center = Vector2.new(vp.X / 2, vp.Y / 2)
            local s = SIZES[CrosshairSize] or SIZES.Sedang
            local drawColor = RainbowMode and Color3.fromHSV(RainbowHue, 1, 1) or CrosshairColor
            
            for _, l in ipairs({lineTop, lineBottom, lineLeft, lineRight, lineDiag1, lineDiag2}) do
                l.Visible = false; l.Color = drawColor; l.Thickness = s.thickness
            end
            dotCircle.Visible = false

            if CrosshairStyle == "Plus" then
                lineTop.From = Vector2.new(center.X, center.Y - s.gap - s.len); lineTop.To = Vector2.new(center.X, center.Y - s.gap); lineTop.Visible = true
                lineBottom.From = Vector2.new(center.X, center.Y + s.gap); lineBottom.To = Vector2.new(center.X, center.Y + s.gap + s.len); lineBottom.Visible = true
                lineLeft.From = Vector2.new(center.X - s.gap - s.len, center.Y); lineLeft.To = Vector2.new(center.X - s.gap, center.Y); lineLeft.Visible = true
                lineRight.From = Vector2.new(center.X + s.gap, center.Y); lineRight.To = Vector2.new(center.X + s.gap + s.len, center.Y); lineRight.Visible = true
            elseif CrosshairStyle == "Dot" then
                dotCircle.Position = center; dotCircle.Color = drawColor; dotCircle.Radius = s.dot; dotCircle.Visible = true
            elseif CrosshairStyle == "Cross" then
                lineTop.From = Vector2.new(center.X, center.Y - s.len); lineTop.To = Vector2.new(center.X, center.Y + s.len); lineTop.Visible = true
                lineLeft.From = Vector2.new(center.X - s.len, center.Y); lineLeft.To = Vector2.new(center.X + s.len, center.Y); lineLeft.Visible = true
            end
        elseif hasDrawing then
            for _, l in ipairs({lineTop, lineBottom, lineLeft, lineRight, lineDiag1, lineDiag2}) do l.Visible = false end
            dotCircle.Visible = false
        end

        -- POV & Tracer
        if hasDrawing then
            if POVEnabled and Config.SilentAimEnabled and SilentPart and SilentPart.Parent and not isInteracting then
                local worldPos = getTargetPosition(SilentPart)
                if worldPos then
                    local screenPos, onScreen = Camera:WorldToViewportPoint(worldPos)
                    if onScreen then
                        local vp = Camera.ViewportSize
                        local center = Vector2.new(vp.X / 2, vp.Y / 2)
                        local dist = (worldPos - Camera.CFrame.Position).Magnitude
                        local radius = math.clamp((1200 / math.max(dist, 1)) * (POVScale / 100), 6, 120)
                        
                        povCircle.Color = RainbowMode and Color3.fromHSV(RainbowHue, 1, 1) or Color3.fromRGB(255, 50, 50)
                        povLine.Color = povCircle.Color
                        povCircle.Position = Vector2.new(screenPos.X, screenPos.Y)
                        povCircle.Radius = radius; povCircle.Visible = true
                        povLine.From = center; povLine.To = Vector2.new(screenPos.X, screenPos.Y); povLine.Visible = true
                    else
                        povCircle.Visible = false; povLine.Visible = false
                    end
                end
            else
                povCircle.Visible = false; povLine.Visible = false
            end
        end
    end)
end)

-- ========== 7. GUI ==========
local gui, main, toggleBtn
local function makeDraggable(frame, dragArea)
    local dragging, dragInput, dragStart, startPos
    dragArea.InputBegan:Connect(function(input)
        if Config.CrownLocked then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true; dragStart = input.Position; startPos = frame.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then dragging = false; dragInput = nil end
            end)
        end
    end)
    dragArea.InputChanged:Connect(function(input)
        if Config.CrownLocked then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then dragInput = input end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if Config.CrownLocked then return end
        if dragging and input == dragInput then
            local delta = input.Position - dragStart
            frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
end

local function buildGUI()
    if gui then pcall(function() gui:Destroy() end) end
    gui = Instance.new("ScreenGui")
    gui.Name = "JerryStore_v4"
    gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true
    pcall(function() gui.Parent = game:GetService("CoreGui") end)
    if not gui.Parent then gui.Parent = LocalPlayer:WaitForChild("PlayerGui") end

    main = Instance.new("Frame")
    main.Size = UDim2.new(0, 260, 0, 370)
    main.Position = UDim2.new(0.5, -130, 0.5, -185)
    main.BackgroundColor3 = Color3.fromRGB(25, 24, 30); main.BorderSizePixel = 0; main.ClipsDescendants = true
    main.Parent = gui; Instance.new("UICorner", main).CornerRadius = UDim.new(0, 8)

    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 35); header.BackgroundColor3 = Color3.fromRGB(35, 34, 42)
    header.BorderSizePixel = 0; header.Parent = main; Instance.new("UICorner", header).CornerRadius = UDim.new(0, 8)

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -70, 1, 0); title.Position = UDim2.new(0, 10, 0, 0)
    title.BackgroundTransparency = 1; title.Text = "👑 JERRY STORE v4.0"
    title.TextColor3 = Color3.fromRGB(255, 255, 255); title.Font = Enum.Font.GothamBold
    title.TextSize = 12; title.TextXAlignment = Enum.TextXAlignment.Left; title.Parent = header

    local hideBtn = Instance.new("TextButton")
    hideBtn.Size = UDim2.new(0, 24, 0, 24); hideBtn.Position = UDim2.new(1, -60, 0.5, -12)
    hideBtn.BackgroundColor3 = Color3.fromRGB(60, 60, 65); hideBtn.Text = "−"
    hideBtn.TextColor3 = Color3.fromRGB(255, 255, 255); hideBtn.Font = Enum.Font.GothamBold
    hideBtn.BorderSizePixel = 0; hideBtn.Parent = header; Instance.new("UICorner", hideBtn).CornerRadius = UDim.new(0, 4)

    local closeBtn = Instance.new("TextButton")
    closeBtn.Size = UDim2.new(0, 24, 0, 24); closeBtn.Position = UDim2.new(1, -30, 0.5, -12)
    closeBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50); closeBtn.Text = "✕"
    closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255); closeBtn.Font = Enum.Font.GothamBold
    closeBtn.BorderSizePixel = 0; closeBtn.Parent = header; Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 4)

    toggleBtn = Instance.new("TextButton")
    toggleBtn.Size = UDim2.new(0, 45, 0, 45); toggleBtn.Position = UDim2.new(0, 20, 0, 300)
    toggleBtn.BackgroundColor3 = Color3.fromRGB(30, 30, 30); toggleBtn.BackgroundTransparency = 0.3
    toggleBtn.Text = "💀"; toggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    toggleBtn.Font = Enum.Font.GothamBold; toggleBtn.TextSize = 24; toggleBtn.Visible = false
    toggleBtn.Parent = gui; Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(1, 0)

    makeDraggable(main, header); makeDraggable(toggleBtn, toggleBtn)

    hideBtn.MouseButton1Click:Connect(function() main.Visible = false; toggleBtn.Visible = true end)
    toggleBtn.MouseButton1Click:Connect(function() main.Visible = true; toggleBtn.Visible = false end)
    closeBtn.MouseButton1Click:Connect(function()
        _G.__JerryStoreID = nil; if gui then gui:Destroy() end
    end)

    local scroll = Instance.new("ScrollingFrame")
    scroll.Size = UDim2.new(1, -20, 1, -70); scroll.Position = UDim2.new(0, 10, 0, 45)
    scroll.BackgroundTransparency = 1; scroll.BorderSizePixel = 0; scroll.ScrollBarThickness = 3
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y; scroll.CanvasSize = UDim2.new(0,0,0,0); scroll.Parent = main

    local listLayout = Instance.new("UIListLayout")
    listLayout.Padding = UDim.new(0, 8); listLayout.Parent = scroll

    local function createSwitch(labelText, iconText, initialState, callback)
        local bg = Instance.new("Frame")
        bg.Size = UDim2.new(1, 0, 0, 38); bg.BackgroundColor3 = Color3.fromRGB(35, 34, 42); bg.Parent = scroll
        Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 6)
        local txt = Instance.new("TextLabel")
        txt.Size = UDim2.new(1, -60, 1, 0); txt.Position = UDim2.new(0, 10, 0, 0); txt.BackgroundTransparency = 1
        txt.Text = iconText .. " " .. labelText; txt.TextColor3 = Color3.fromRGB(255, 255, 255)
        txt.Font = Enum.Font.GothamBold; txt.TextSize = 11; txt.TextXAlignment = Enum.TextXAlignment.Left; txt.Parent = bg

        local switchBg = Instance.new("Frame")
        switchBg.Size = UDim2.new(0, 36, 0, 20); switchBg.Position = UDim2.new(1, -46, 0.5, -10)
        switchBg.BackgroundColor3 = initialState and Color3.fromRGB(40, 200, 80) or Color3.fromRGB(60, 60, 65)
        switchBg.Parent = bg; Instance.new("UICorner", switchBg).CornerRadius = UDim.new(1, 0)

        local dot = Instance.new("Frame")
        dot.Size = UDim2.new(0, 16, 0, 16)
        dot.Position = initialState and UDim2.new(1, -18, 0.5, -8) or UDim2.new(0, 2, 0.5, -8)
        dot.BackgroundColor3 = Color3.fromRGB(255, 255, 255); dot.Parent = switchBg
        Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)

        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, 0, 1, 0); btn.BackgroundTransparency = 1; btn.Parent = bg

        local state = initialState
        btn.MouseButton1Click:Connect(function()
            state = not state
            switchBg.BackgroundColor3 = state and Color3.fromRGB(40, 200, 80) or Color3.fromRGB(60, 60, 65)
            dot.Position = state and UDim2.new(1, -18, 0.5, -8) or UDim2.new(0, 2, 0.5, -8)
            callback(state)
        end)
    end

    createSwitch("SILENT AIM", "⚡", Config.SilentAimEnabled, function(s) Config.SilentAimEnabled = s end)
    createSwitch("CROSSHAIR", "🎯", CrosshairEnabled, function(s) CrosshairEnabled = s end)
    createSwitch("POV LINGKARAN", "⭕", POVEnabled, function(s) POVEnabled = s end)
    createSwitch("KILLER ESP", "👁️", Config.ESPEnabled, function(s) 
        Config.ESPEnabled = s 
        if not s then
            for _, plr in ipairs(Players:GetPlayers()) do
                if plr.Character then
                    local hl = plr.Character:FindFirstChild("JerryESP")
                    if hl then hl:Destroy() end
                end
            end
        end
    end)

    -- GEMBOK
    local lockBg = Instance.new("Frame")
    lockBg.Size = UDim2.new(1, 0, 0, 36); lockBg.BackgroundColor3 = Color3.fromRGB(35, 34, 42); lockBg.Parent = scroll
    Instance.new("UICorner", lockBg).CornerRadius = UDim.new(0, 6)
    local lockTxt = Instance.new("TextLabel")
    lockTxt.Size = UDim2.new(1, 0, 1, 0); lockTxt.BackgroundTransparency = 1
    lockTxt.Text = "🔒 GEMBOK: BEBAS"; lockTxt.TextColor3 = Color3.fromRGB(255, 255, 255)
    lockTxt.Font = Enum.Font.GothamBold; lockTxt.TextSize = 11; lockTxt.TextXAlignment = Enum.TextXAlignment.Left
    lockTxt.Parent = lockBg; Instance.new("UIPadding", lockTxt).PaddingLeft = UDim.new(0, 10)

    local lockBtn = Instance.new("TextButton")
    lockBtn.Size = UDim2.new(1, 0, 1, 0); lockBtn.BackgroundTransparency = 1; lockBtn.Parent = lockBg
    lockBtn.MouseButton1Click:Connect(function()
        Config.CrownLocked = not Config.CrownLocked
        lockTxt.Text = Config.CrownLocked and "🔓 GEMBOK: TERKUNCI" or "🔒 GEMBOK: BEBAS"
        lockTxt.TextColor3 = Config.CrownLocked and Color3.fromRGB(40, 200, 80) or Color3.fromRGB(255, 255, 255)
    end)
end

buildGUI()
local INSTANCE_ID = tostring(os.clock()) .. "_" .. tostring(math.random(1, 99999))
_G.__JerryStoreID = INSTANCE_ID
task.spawn(function()
    while _G.__JerryStoreID == INSTANCE_ID do
        task.wait(2)
        if _G.__JerryStoreID == INSTANCE_ID and (not gui or not gui.Parent) then pcall(buildGUI) end
    end
end)

print("[VD] 👑 Jerry Store v4.0 — ULTIMATE GHOST Loaded! ESP & Silent Aim Aktif.")
