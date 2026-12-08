--[[
    👑 Jerry Store 💀 — PC EDITION v5.0
    ✅ Full performance (no frame-skip)
    ✅ Native mouse input
    ✅ Drawing crosshair + fallback UI
    ✅ Wall check real-time | Ping adaptive
    ✅ Watchdog anti rebuild loop
    ✅ FOV circle + POV tracker
]]

-- ============================================================
-- SERVICES
-- ============================================================
local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local UserInputService  = game:GetService("UserInputService")
local CoreGui           = game:GetService("CoreGui")
local Stats             = game:GetService("Stats")

local LocalPlayer = Players.LocalPlayer
local Camera      = workspace.CurrentCamera
local Mouse       = LocalPlayer:GetMouse()
local unpack      = table.unpack or unpack

-- ============================================================
-- CONFIG
-- ============================================================
local Config = {
    SilentAimEnabled  = true,
    TargetPart        = "HumanoidRootPart",
    MaxDistance       = 10000,
    PredictMultiplier = 0.5,
    CrownLocked       = false,
}

local AIConfig = {
    Enabled          = true,
    ZigzagTracking   = true,
    PingCompensation = true,
    AntiDetect       = true,
    MaxDistanceSafe  = 1500,
    CloseRangeSafe   = 50,
}

local AccuracyConfig = {
    FOVEnabled        = true,
    FOVRadius         = 120,
    WallCheckEnabled  = true,
    PingAdaptive      = true,
    PingHighThreshold = 150,
    ConfidenceMin     = 3,
    DelayRandomize    = false,
}

local VisualConfig = {
    CrosshairEnabled = false,
    CrosshairStyle   = "Plus",
    CrosshairSize    = "Sedang",
    CrosshairColor   = Color3.fromRGB(255, 0, 0),
    RainbowMode      = false,
    RainbowHue       = 0,
    POVEnabled       = true,
    POVScale         = 100,
}

local KILLER_TEAM_KEYWORDS = { "Killer", "Murderer", "Slayer", "Hunter", "TheKiller", "Monster" }
local SilentPart = nil

-- ============================================================
-- CACHE & THROTTLE (PC: aggressive/fast)
-- ============================================================
local Cache = {
    KillerCache    = {},
    CharCache      = {},
    TargetPos      = nil,
    TargetPosTime  = 0,
    TargetPosPart  = nil,
    TargetDist     = 0,
    LastCrossStyle = nil,
    LastCrossColor = nil,
}

local CACHE_KILLER_TTL    = 1.0
local CACHE_CHAR_TTL      = 0.3
local SCAN_INTERVAL       = 0.1
local WALL_CHECK_INTERVAL = 0.03
local SWEEP_INTERVAL      = 5

local PingAI = 60
local TrajectoryHistory = setmetatable({}, { __mode = "k" })
local MAX_HISTORY = 10

local lastWallCheck  = 0
local lastWallResult = true

-- ============================================================
-- CLEANUP
-- ============================================================
if _G.__JerryStoreCleanup then pcall(_G.__JerryStoreCleanup) end
_G.__JerryStoreCleanup = function()
    _G.__JerryStoreWatchdogID = nil
    if _G.__JerryDrawingCleanup then pcall(_G.__JerryDrawingCleanup) end
    if _G.__JerryGUI then pcall(function() _G.__JerryGUI:Destroy() end) end
end

-- ============================================================
-- DRAWING
-- ============================================================
local hasDrawing = false
pcall(function()
    local test = Drawing.new("Line")
    if test then test:Remove(); hasDrawing = true end
end)

local lineTop, lineBottom, lineLeft, lineRight
local dotCircle, lineDiag1, lineDiag2
local povCircle, povLine, fovCircle

if _G.__JerryDrawingCleanup then pcall(_G.__JerryDrawingCleanup) end

if hasDrawing then
    local ok = pcall(function()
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

        povCircle = Drawing.new("Circle")
        povCircle.Filled = false
        povCircle.Thickness = 2
        povCircle.NumSides = 64
        povCircle.Transparency = 0.9
        povCircle.Color = Color3.fromRGB(255, 0, 0)
        povCircle.Visible = false

        povLine = Drawing.new("Line")
        povLine.Thickness = 1.5
        povLine.Transparency = 0.6
        povLine.Color = Color3.fromRGB(255, 0, 0)
        povLine.Visible = false

        fovCircle = Drawing.new("Circle")
        fovCircle.Filled = false
        fovCircle.Thickness = 1.5
        fovCircle.NumSides = 64
        fovCircle.Transparency = 0.5
        fovCircle.Color = Color3.fromRGB(0, 200, 255)
        fovCircle.Visible = false
    end)
    if not ok then hasDrawing = false end

    _G.__JerryDrawingCleanup = function()
        for _, d in ipairs({lineTop, lineBottom, lineLeft, lineRight, lineDiag1, lineDiag2, dotCircle, povCircle, povLine, fovCircle}) do
            if d then pcall(function() d:Remove() end) end
        end
    end
end

local SIZES = {
    Kecil  = { gap = 5,  len = 7,  dot = 4, thickness = 1.5 },
    Sedang = { gap = 8,  len = 11, dot = 6, thickness = 2   },
    Besar  = { gap = 12, len = 16, dot = 8, thickness = 2.5 },
}

-- ============================================================
-- KILLER DETECTION
-- ============================================================
local function keywordMatch(s, kw)
    return string.find(s, "%f[%a]" .. string.lower(kw) .. "%f[%A]") ~= nil
end

local function isKiller(plr)
    if plr == LocalPlayer then return false end
    local cached = Cache.KillerCache[plr]
    local now = os.clock()
    if cached and (now - cached.time) < CACHE_KILLER_TTL then return cached.result end

    local result = false
    if plr.Team then
        local tname = string.lower(plr.Team.Name)
        for _, kw in ipairs(KILLER_TEAM_KEYWORDS) do
            if keywordMatch(tname, kw) then result = true; break end
        end
    end
    if not result then
        local attr = plr:GetAttribute("Role") or plr:GetAttribute("Team") or plr:GetAttribute("IsKiller")
        if attr then
            local s = tostring(attr):lower()
            for _, kw in ipairs(KILLER_TEAM_KEYWORDS) do
                if keywordMatch(s, kw) then result = true; break end
            end
        end
    end
    if not result then
        local char = plr.Character
        if char then
            for _, obj in ipairs(char:GetChildren()) do
                if obj:IsA("StringValue") or obj:IsA("ObjectValue") then
                    local s = tostring(obj.Value):lower()
                    for _, kw in ipairs(KILLER_TEAM_KEYWORDS) do
                        if keywordMatch(s, kw) then result = true; break end
                    end
                    if result then break end
                end
            end
        end
    end

    Cache.KillerCache[plr] = { result = result, time = now }
    return result
end

local function getCharInfo(plr)
    local c = Cache.CharCache[plr]
    local now = os.clock()
    if c and (now - c.time) < CACHE_CHAR_TTL and c.char and c.char.Parent then
        return c.char, c.root, c.hum
    end
    local char = plr.Character
    if not char then Cache.CharCache[plr] = nil; return nil, nil, nil end
    local hum  = char:FindFirstChildOfClass("Humanoid")
    local root = char:FindFirstChild("HumanoidRootPart")
    Cache.CharCache[plr] = { char = char, root = root, hum = hum, time = now }
    return char, root, hum
end

local function getClosestKiller()
    local myChar = LocalPlayer.Character
    if not myChar then return nil, nil end
    local myRoot = myChar:FindFirstChild("HumanoidRootPart")
    if not myRoot then return nil, nil end
    local myPos = myRoot.Position

    local closest, closestPart = nil, nil
    local shortest = Config.MaxDistance

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and isKiller(plr) then
            local char, root, hum = getCharInfo(plr)
            if char and root and hum and hum.Health > 0 then
                local dx = root.Position.X - myPos.X
                local dy = root.Position.Y - myPos.Y
                local dz = root.Position.Z - myPos.Z
                local distSq = dx*dx + dy*dy + dz*dz
                if distSq < shortest * shortest then
                    shortest = math.sqrt(distSq)
                    closest = plr
                    closestPart = char:FindFirstChild(Config.TargetPart) or root
                end
            end
        end
    end
    return closest, closestPart
end

-- ============================================================
-- ACCURACY
-- ============================================================
local function isInFOV(worldPos)
    if not AccuracyConfig.FOVEnabled then return true end
    local screenPos, onScreen = Camera:WorldToViewportPoint(worldPos)
    if not onScreen then return false end
    local vp = Camera.ViewportSize
    local dx = screenPos.X - vp.X * 0.5
    local dy = screenPos.Y - vp.Y * 0.5
    return (dx*dx + dy*dy) <= (AccuracyConfig.FOVRadius * AccuracyConfig.FOVRadius)
end

local function isVisible(targetPart)
    if not AccuracyConfig.WallCheckEnabled then return true end
    local now = os.clock()
    if now - lastWallCheck < WALL_CHECK_INTERVAL then return lastWallResult end
    lastWallCheck = now

    local origin = Camera.CFrame.Position
    local dir = targetPart.Position - origin
    local params = RaycastParams.new()
    params.FilterDescendantsInstances = { LocalPlayer.Character }
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.IgnoreWater = true
    local result = workspace:Raycast(origin, dir, params)

    local visible
    if result == nil then
        visible = true
    elseif result.Instance and result.Instance:IsDescendantOf(targetPart.Parent) then
        visible = true
    else
        visible = false
    end
    lastWallResult = visible
    return visible
end

-- ============================================================
-- PING DETECTOR
-- ============================================================
task.spawn(function()
    while AIConfig.Enabled and task.wait(3) do
        local ok, ping = pcall(function()
            return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
        end)
        if ok and ping then PingAI = ping end
    end
end)

-- ============================================================
-- AI PREDICTION
-- ============================================================
local function signNZ(x)
    if math.abs(x) < 0.5 then return 0 else return x > 0 and 1 or -1 end
end

local function getTargetPosition(part)
    if not part then return Vector3.new(0, 0, 0) end
    local now = os.clock()

    if Cache.TargetPosPart == part and (now - Cache.TargetPosTime) < 0.016 then
        return Cache.TargetPos
    end

    local velocity = part.AssemblyLinearVelocity
    local pos = part.Position
    local dist = (pos - Camera.CFrame.Position).Magnitude
    Cache.TargetDist = dist

    local finalPos

    if AIConfig.Enabled then
        local baseMult = Config.PredictMultiplier
        local pingMult = 0
        if AIConfig.PingCompensation then pingMult = (PingAI / 1000) * 0.5 end

        if AccuracyConfig.PingAdaptive and PingAI > AccuracyConfig.PingHighThreshold then
            local penalty = math.clamp((PingAI - AccuracyConfig.PingHighThreshold) / 200, 0, 0.5)
            pingMult = pingMult * (1 - penalty)
        end

        local confidenceOK = true

        if AIConfig.ZigzagTracking then
            if not TrajectoryHistory[part] then TrajectoryHistory[part] = {} end
            local history = TrajectoryHistory[part]
            table.insert(history, { pos = pos, time = now })
            if #history > MAX_HISTORY then table.remove(history, 1) end
            confidenceOK = #history >= AccuracyConfig.ConfidenceMin

            if confidenceOK and #history >= 3 then
                local oldest = history[1]
                local newest = history[#history]
                local dt = newest.time - oldest.time
                if dt > 0.01 then
                    local hv = (newest.pos - oldest.pos) / dt
                    local sx1, sx2 = signNZ(hv.X), signNZ(velocity.X)
                    local sz1, sz2 = signNZ(hv.Z), signNZ(velocity.Z)
                    local isZigzag = (sx1 ~= 0 and sx2 ~= 0 and sx1 ~= sx2)
                                  or (sz1 ~= 0 and sz2 ~= 0 and sz1 ~= sz2)
                    if isZigzag then velocity = hv * 1.2 end
                end
            end
        end

        local finalMult = baseMult + pingMult
        if dist > 200 then finalMult = finalMult * 1.4 end

        if not confidenceOK then
            finalPos = pos
        else
            finalPos = pos + (velocity * finalMult)
            if dist < AIConfig.CloseRangeSafe and AIConfig.AntiDetect then
                finalPos = pos + (velocity * 0.1)
            end
        end

        if AccuracyConfig.DelayRandomize and AIConfig.AntiDetect then
            finalPos = finalPos + Vector3.new(
                (math.random() - 0.5) * 0.15,
                (math.random() - 0.5) * 0.15,
                (math.random() - 0.5) * 0.15
            )
        end
    else
        local mult = dist > 200 and (Config.PredictMultiplier * 1.4) or Config.PredictMultiplier
        finalPos = pos + (velocity * mult)
    end

    Cache.TargetPos     = finalPos
    Cache.TargetPosPart = part
    Cache.TargetPosTime = now
    return finalPos
end

-- ============================================================
-- HOOK NAMECALL
-- ============================================================
local mt, oldNamecall
local hookOK = pcall(function()
    mt = getrawmetatable(game)
    if mt then oldNamecall = mt.__namecall end
end)

local readonlyOK = false
if hookOK and mt and oldNamecall then
    readonlyOK = pcall(function() setreadonly(mt, false) end)
end

if not hookOK or not mt or not oldNamecall or not readonlyOK then
    warn("[VD] ❌ Executor tidak support metatable hook! Silent aim OFF")
    Config.SilentAimEnabled = false
    _G.__JerryNoHook = true
else
    mt.__namecall = newcclosure(function(self, ...)
        if not Config.SilentAimEnabled or not SilentPart or not SilentPart.Parent then
            return oldNamecall(self, ...)
        end

        local method = getnamecallmethod()
        if method ~= "Raycast" and method ~= "ScreenPointToRay"
           and method ~= "ViewportPointToRay" and method ~= "get" then
            return oldNamecall(self, ...)
        end

        if AIConfig.Enabled and AIConfig.AntiDetect then
            if Cache.TargetDist > AIConfig.MaxDistanceSafe then
                return oldNamecall(self, ...)
            end
        end

        local args = { ... }

        -- RAYCAST
        if method == "Raycast" and self == workspace then
            local origin, direction = args[1], args[2]
            if typeof(origin) == "Vector3" and typeof(direction) == "Vector3" then
                local mag = direction.Magnitude
                if mag > 5 and mag < 5000 then
                    local params = args[3]
                    local isGameRay = false
                    if typeof(params) == "RaycastParams" then
                        local ok, filter = pcall(function() return params.FilterDescendantsInstances end)
                        if ok and filter and #filter > 0 then
                            local myChar = LocalPlayer.Character
                            for _, inst in ipairs(filter) do
                                if inst == myChar or inst == SilentPart then
                                    isGameRay = true; break
                                end
                            end
                        end
                    end
                    if not isGameRay then
                        if AccuracyConfig.WallCheckEnabled and not isVisible(SilentPart) then
                            return oldNamecall(self, ...)
                        end
                        local targetPos = getTargetPosition(SilentPart)
                        local newDir = targetPos - origin
                        if newDir.Magnitude > 0.01 then
                            args[2] = newDir.Unit * mag
                            return oldNamecall(self, unpack(args))
                        end
                    end
                end
            end
            return oldNamecall(self, ...)
        end

        -- SCREEN/VIEWPORT RAY
        if (method == "ScreenPointToRay" or method == "ViewportPointToRay") and self == Camera then
            local x, y = args[1], args[2]
            if typeof(x) == "number" and typeof(y) == "number" then
                local vp = Camera.ViewportSize
                local dx, dy = x - vp.X * 0.5, y - vp.Y * 0.5
                local radius = vp.Y * 0.15
                if (dx*dx + dy*dy) < (radius * radius) then
                    local targetPos = getTargetPosition(SilentPart)
                    if not isInFOV(targetPos) then return oldNamecall(self, ...) end
                    if AccuracyConfig.WallCheckEnabled and not isVisible(SilentPart) then
                        return oldNamecall(self, ...)
                    end
                    local origin = Camera.CFrame.Position
                    local dir = targetPos - origin
                    if dir.Magnitude > 0.01 then
                        return Ray.new(origin, dir.Unit * 10000)
                    end
                end
            end
            return oldNamecall(self, ...)
        end

        -- MOUSE
        if method == "get" and self == Mouse then
            local key = args[1]
            if key == "Hit" then
                local origin = Camera.CFrame.Position
                local targetPos = getTargetPosition(SilentPart)
                local dir = targetPos - origin
                if dir.Magnitude < 0.01 then return Mouse.Hit end
                return CFrame.new(origin, origin + dir.Unit)
            elseif key == "UnitRay" then
                local origin = Camera.CFrame.Position
                local dir = getTargetPosition(SilentPart) - origin
                if dir.Magnitude > 0.01 then
                    return Ray.new(origin, dir.Unit * 10000)
                end
            elseif key == "Target" then
                return SilentPart
            end
        end

        return oldNamecall(self, ...)
    end)
    pcall(function() setreadonly(mt, true) end)
end

-- ============================================================
-- CROSSHAIR
-- ============================================================
local function hideAll()
    if not hasDrawing then return end
    for _, l in ipairs({lineTop, lineBottom, lineLeft, lineRight, lineDiag1, lineDiag2}) do
        if l then l.Visible = false end
    end
    if dotCircle then dotCircle.Visible = false end
end

local lastCrossX, lastCrossY = -9999, -9999
local function drawCrosshair(x, y)
    if not hasDrawing then return end
    local s = SIZES[VisualConfig.CrosshairSize] or SIZES.Sedang
    local drawColor = VisualConfig.RainbowMode
        and Color3.fromHSV(VisualConfig.RainbowHue, 1, 1)
        or VisualConfig.CrosshairColor

    local moved = math.abs(x - lastCrossX) > 1 or math.abs(y - lastCrossY) > 1
    local styleChanged = Cache.LastCrossStyle ~= (VisualConfig.CrosshairStyle .. VisualConfig.CrosshairSize)
    local colorChanged = VisualConfig.RainbowMode or (Cache.LastCrossColor ~= drawColor)

    if not moved and not styleChanged and not colorChanged then return end
    lastCrossX, lastCrossY = x, y
    Cache.LastCrossStyle = VisualConfig.CrosshairStyle .. VisualConfig.CrosshairSize
    Cache.LastCrossColor = VisualConfig.RainbowMode and nil or drawColor

    hideAll()
    local gap, len, thick = s.gap, s.len, s.thickness

    for _, l in ipairs({lineTop, lineBottom, lineLeft, lineRight, lineDiag1, lineDiag2}) do
        l.Color = drawColor
        l.Thickness = thick
    end
    dotCircle.Color = drawColor
    dotCircle.Radius = s.dot

    if VisualConfig.CrosshairStyle == "Plus" then
        lineTop.From    = Vector2.new(x, y - gap - len); lineTop.To    = Vector2.new(x, y - gap)
        lineBottom.From = Vector2.new(x, y + gap);        lineBottom.To = Vector2.new(x, y + gap + len)
        lineLeft.From   = Vector2.new(x - gap - len, y); lineLeft.To   = Vector2.new(x - gap, y)
        lineRight.From  = Vector2.new(x + gap, y);       lineRight.To  = Vector2.new(x + gap + len, y)
        lineTop.Visible = true; lineBottom.Visible = true
        lineLeft.Visible = true; lineRight.Visible = true
    elseif VisualConfig.CrosshairStyle == "Dot" then
        dotCircle.Position = Vector2.new(x, y); dotCircle.Visible = true
    elseif VisualConfig.CrosshairStyle == "Cross" then
        lineTop.From  = Vector2.new(x, y - len); lineTop.To  = Vector2.new(x, y + len)
        lineLeft.From = Vector2.new(x - len, y); lineLeft.To = Vector2.new(x + len, y)
        lineTop.Visible = true; lineLeft.Visible = true
    elseif VisualConfig.CrosshairStyle == "T" then
        lineTop.From    = Vector2.new(x, y - gap - len); lineTop.To    = Vector2.new(x, y - gap)
        lineLeft.From   = Vector2.new(x - gap - len, y); lineLeft.To   = Vector2.new(x - gap, y)
        lineRight.From  = Vector2.new(x + gap, y);       lineRight.To  = Vector2.new(x + gap + len, y)
        lineTop.Visible = true; lineLeft.Visible = true; lineRight.Visible = true
    elseif VisualConfig.CrosshairStyle == "X" then
        local d = (gap + len) * 0.7
        lineDiag1.From = Vector2.new(x - d, y - d); lineDiag1.To = Vector2.new(x + d, y + d)
        lineDiag2.From = Vector2.new(x + d, y - d); lineDiag2.To = Vector2.new(x - d, y + d)
        lineDiag1.Visible = true; lineDiag2.Visible = true
    end
end

-- ============================================================
-- DRAGGABLE
-- ============================================================
local function makeDraggable(frame, dragArea)
    dragArea = dragArea or frame
    local dragging, dragStart, startPos, moved
    local DRAG_THRESHOLD = 6
    moved = false

    dragArea.InputBegan:Connect(function(input)
        if Config.CrownLocked then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1
           or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true; moved = false
            dragStart = input.Position
            startPos = frame.Position
        end
    end)

    dragArea.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
           or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)

    local conn = UserInputService.InputChanged:Connect(function(input)
        if not dragging or Config.CrownLocked then return end
        if input.UserInputType == Enum.UserInputType.MouseMovement
           or input.UserInputType == Enum.UserInputType.Touch then
            local delta = input.Position - dragStart
            if math.abs(delta.X) > DRAG_THRESHOLD or math.abs(delta.Y) > DRAG_THRESHOLD then
                moved = true
            end
            if moved then
                frame.Position = UDim2.new(
                    startPos.X.Scale, startPos.X.Offset + delta.X,
                    startPos.Y.Scale, startPos.Y.Offset + delta.Y
                )
            end
        end
    end)

    frame.Destroying:Connect(function()
        if conn then conn:Disconnect() end
    end)

    return function() return moved end
end

-- ============================================================
-- GUI
-- ============================================================
local gui, main, toggleBtn

local function buildGUI()
    for _, container in ipairs({LocalPlayer:FindFirstChild("PlayerGui"), CoreGui}) do
        if container then
            for _, c in ipairs(container:GetChildren()) do
                if c.Name == "JerryStore_PC" then pcall(function() c:Destroy() end) end
            end
        end
    end
    task.wait()

    local Theme = {
        BgMain   = Color3.fromRGB(15, 20, 25),
        BgHeader = Color3.fromRGB(10, 15, 20),
        BgItem   = Color3.fromRGB(20, 28, 35),
        Cyan     = Color3.fromRGB(0, 200, 255),
        TextWhite= Color3.fromRGB(240, 240, 240),
        TextGray = Color3.fromRGB(140, 140, 140),
    }

    gui = Instance.new("ScreenGui")
    gui.Name = "JerryStore_PC"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    _G.__JerryGUI = gui

    local parented = pcall(function() gui.Parent = CoreGui end)
    if not parented then gui.Parent = LocalPlayer:WaitForChild("PlayerGui") end

    -- Fixed comfortable size for PC
    local GUI_W = 240
    local GUI_H = 420

    main = Instance.new("Frame")
    main.Size = UDim2.new(0, GUI_W, 0, GUI_H)
    main.Position = UDim2.new(0.5, -GUI_W/2, 0.5, -GUI_H/2)
    main.BackgroundColor3 = Theme.BgMain
    main.BorderSizePixel = 0
    main.Active = true
    main.ClipsDescendants = true
    main.Parent = gui
    Instance.new("UICorner", main).CornerRadius = UDim.new(0, 8)
    local mainStroke = Instance.new("UIStroke", main)
    mainStroke.Color = Theme.Cyan; mainStroke.Thickness = 1.5

    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 32)
    header.BackgroundColor3 = Theme.BgHeader
    header.BackgroundTransparency = 0.4
    header.BorderSizePixel = 0
    header.Parent = main
    Instance.new("UICorner", header).CornerRadius = UDim.new(0, 8)

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -90, 1, 0); title.Position = UDim2.new(0, 8, 0, 0)
    title.BackgroundTransparency = 1
    title.Text = "👑 BY JERRY 👑"
    title.TextColor3 = Theme.Cyan
    title.Font = Enum.Font.GothamBlack
    title.TextSize = 13
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = header

    local lockBtnHeader = Instance.new("TextButton")
    lockBtnHeader.Size = UDim2.new(0, 24, 0, 24); lockBtnHeader.Position = UDim2.new(1, -78, 0.5, -12)
    lockBtnHeader.BackgroundColor3 = Color3.fromRGB(50, 60, 70)
    lockBtnHeader.Text = "🔒"
    lockBtnHeader.TextColor3 = Color3.fromRGB(200, 200, 200)
    lockBtnHeader.Font = Enum.Font.GothamBold
    lockBtnHeader.TextSize = 12
    lockBtnHeader.BorderSizePixel = 0
    lockBtnHeader.Parent = header
    Instance.new("UICorner", lockBtnHeader).CornerRadius = UDim.new(0, 4)

    local hideBtn = Instance.new("TextButton")
    hideBtn.Size = UDim2.new(0, 24, 0, 24); hideBtn.Position = UDim2.new(1, -52, 0.5, -12)
    hideBtn.BackgroundColor3 = Color3.fromRGB(50, 60, 70)
    hideBtn.Text = "−"
    hideBtn.TextColor3 = Color3.fromRGB(200, 200, 200)
    hideBtn.Font = Enum.Font.GothamBold
    hideBtn.TextSize = 16
    hideBtn.BorderSizePixel = 0
    hideBtn.Parent = header
    Instance.new("UICorner", hideBtn).CornerRadius = UDim.new(0, 4)

    local dragHandle = Instance.new("TextLabel")
    dragHandle.Size = UDim2.new(0, 24, 0, 24); dragHandle.Position = UDim2.new(1, -26, 0.5, -12)
    dragHandle.BackgroundTransparency = 1
    dragHandle.Text = "⋮⋮"
    dragHandle.TextColor3 = Theme.TextGray
    dragHandle.Font = Enum.Font.GothamBold
    dragHandle.TextSize = 16
    dragHandle.Parent = header

    toggleBtn = Instance.new("TextButton")
    toggleBtn.Size = UDim2.new(0, 50, 0, 50)
    toggleBtn.Position = UDim2.new(0, 20, 0, 100)
    toggleBtn.BackgroundColor3 = Color3.fromRGB(10, 15, 20)
    toggleBtn.Text = "JRY"
    toggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    toggleBtn.Font = Enum.Font.GothamBlack
    toggleBtn.TextSize = 16
    toggleBtn.BorderSizePixel = 0
    toggleBtn.Visible = false
    toggleBtn.Parent = gui
    toggleBtn.AutoButtonColor = false
    toggleBtn.ZIndex = 100
    Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(1, 0)

    local toggleStroke = Instance.new("UIStroke", toggleBtn)
    toggleStroke.Color = Theme.Cyan
    toggleStroke.Thickness = 2
    toggleStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border

    toggleBtn.MouseEnter:Connect(function()
        toggleBtn.BackgroundColor3 = Color3.fromRGB(0, 60, 80)
    end)
    toggleBtn.MouseLeave:Connect(function()
        toggleBtn.BackgroundColor3 = Color3.fromRGB(10, 15, 20)
    end)

    makeDraggable(main, header)
    local wasDragged = makeDraggable(toggleBtn, toggleBtn)

    hideBtn.MouseButton1Click:Connect(function()
        main.Visible = false; toggleBtn.Visible = true
    end)
    toggleBtn.MouseButton1Click:Connect(function()
        if wasDragged and wasDragged() then return end
        main.Visible = true; toggleBtn.Visible = false
    end)

    lockBtnHeader.MouseButton1Click:Connect(function()
        Config.CrownLocked = not Config.CrownLocked
        if Config.CrownLocked then
            lockBtnHeader.Text = "🔓"
            lockBtnHeader.BackgroundColor3 = Theme.Cyan
            lockBtnHeader.TextColor3 = Color3.fromRGB(10, 15, 20)
        else
            lockBtnHeader.Text = "🔒"
            lockBtnHeader.BackgroundColor3 = Color3.fromRGB(50, 60, 70)
            lockBtnHeader.TextColor3 = Color3.fromRGB(200, 200, 200)
        end
    end)

    local scroll = Instance.new("ScrollingFrame")
    scroll.Size = UDim2.new(1, -12, 1, -40); scroll.Position = UDim2.new(0, 6, 0, 36)
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 4
    scroll.ScrollBarImageColor3 = Theme.Cyan
    scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.Parent = main

    local listLayout = Instance.new("UIListLayout")
    listLayout.Padding = UDim.new(0, 5)
    listLayout.SortOrder = Enum.SortOrder.LayoutOrder
    listLayout.Parent = scroll

    -- SWITCH
    local function createSwitch(labelText, descText, iconText, initialState, callback)
        local bg = Instance.new("Frame")
        bg.Size = UDim2.new(1, 0, 0, 38); bg.BackgroundColor3 = Theme.BgItem
        bg.BorderSizePixel = 0; bg.Parent = scroll
        Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 5)
        local stroke = Instance.new("UIStroke", bg)
        stroke.Color = Theme.Cyan; stroke.Thickness = 1; stroke.Transparency = 0.6

        local txt = Instance.new("TextLabel")
        txt.Size = UDim2.new(1, -56, 0, 14); txt.Position = UDim2.new(0, 8, 0, 3)
        txt.BackgroundTransparency = 1
        txt.Text = iconText .. " " .. labelText
        txt.TextColor3 = Theme.TextWhite
        txt.Font = Enum.Font.GothamBold
        txt.TextSize = 11
        txt.TextXAlignment = Enum.TextXAlignment.Left
        txt.Parent = bg

        local desc = Instance.new("TextLabel")
        desc.Size = UDim2.new(1, -56, 0, 12); desc.Position = UDim2.new(0, 8, 0, 18)
        desc.BackgroundTransparency = 1
        desc.Text = descText
        desc.TextColor3 = Theme.TextGray
        desc.Font = Enum.Font.Gotham
        desc.TextSize = 9
        desc.TextXAlignment = Enum.TextXAlignment.Left
        desc.Parent = bg

        local switchBg = Instance.new("Frame")
        switchBg.Size = UDim2.new(0, 34, 0, 18); switchBg.Position = UDim2.new(1, -42, 0.5, -9)
        switchBg.BackgroundColor3 = initialState and Theme.Cyan or Color3.fromRGB(50, 60, 70)
        switchBg.BorderSizePixel = 0; switchBg.Parent = bg
        Instance.new("UICorner", switchBg).CornerRadius = UDim.new(1, 0)

        local dot = Instance.new("Frame")
        dot.Size = UDim2.new(0, 14, 0, 14)
        dot.Position = initialState and UDim2.new(1, -16, 0.5, -7) or UDim2.new(0, 2, 0.5, -7)
        dot.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        dot.BorderSizePixel = 0; dot.Parent = switchBg
        Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)

        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, 0, 1, 0)
        btn.BackgroundTransparency = 1
        btn.Text = ""
        btn.Parent = bg

        local state = initialState
        btn.MouseButton1Click:Connect(function()
            state = not state
            switchBg.BackgroundColor3 = state and Theme.Cyan or Color3.fromRGB(50, 60, 70)
            dot.Position = state and UDim2.new(1, -16, 0.5, -7) or UDim2.new(0, 2, 0.5, -7)
            callback(state)
        end)
    end

    -- LIST
    local function createList(labelText, descText, initialValue, callback)
        local bg = Instance.new("Frame")
        bg.Size = UDim2.new(1, 0, 0, 38); bg.BackgroundColor3 = Theme.BgItem
        bg.BorderSizePixel = 0; bg.Parent = scroll
        Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 5)
        local stroke = Instance.new("UIStroke", bg)
        stroke.Color = Theme.Cyan; stroke.Thickness = 1; stroke.Transparency = 0.6

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(0.55, 0, 0, 14); lbl.Position = UDim2.new(0, 8, 0, 3)
        lbl.BackgroundTransparency = 1
        lbl.Text = labelText
        lbl.TextColor3 = Theme.TextWhite
        lbl.Font = Enum.Font.GothamBold
        lbl.TextSize = 11
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Parent = bg

        local desc = Instance.new("TextLabel")
        desc.Size = UDim2.new(0.55, 0, 0, 12); desc.Position = UDim2.new(0, 8, 0, 18)
        desc.BackgroundTransparency = 1
        desc.Text = descText
        desc.TextColor3 = Theme.TextGray
        desc.Font = Enum.Font.Gotham
        desc.TextSize = 9
        desc.TextXAlignment = Enum.TextXAlignment.Left
        desc.Parent = bg

        local val = Instance.new("TextLabel")
        val.Size = UDim2.new(0, 70, 0, 22); val.Position = UDim2.new(1, -78, 0.5, -11)
        val.BackgroundColor3 = Theme.BgMain
        val.Text = initialValue
        val.TextColor3 = Theme.Cyan
        val.Font = Enum.Font.GothamBold
        val.TextSize = 11
        val.Parent = bg
        Instance.new("UICorner", val).CornerRadius = UDim.new(0, 4)

        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, 0, 1, 0)
        btn.BackgroundTransparency = 1
        btn.Text = ""
        btn.Parent = bg

        btn.MouseButton1Click:Connect(function()
            local newVal, newColor = callback()
            val.Text = newVal
            if newColor then val.TextColor3 = newColor end
        end)
    end

    -- SLIDER
    local function createSlider(titleText, minVal, maxVal, getValue, setValue, suffix)
        local bg = Instance.new("Frame")
        bg.Size = UDim2.new(1, 0, 0, 46); bg.BackgroundColor3 = Theme.BgItem
        bg.BorderSizePixel = 0; bg.Parent = scroll
        Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 5)
        local stroke = Instance.new("UIStroke", bg)
        stroke.Color = Theme.Cyan; stroke.Thickness = 1; stroke.Transparency = 0.6

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -70, 0, 14); lbl.Position = UDim2.new(0, 8, 0, 3)
        lbl.BackgroundTransparency = 1
        lbl.Text = titleText
        lbl.TextColor3 = Theme.TextWhite
        lbl.Font = Enum.Font.GothamBold
        lbl.TextSize = 11
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Parent = bg

        local valLbl = Instance.new("TextLabel")
        valLbl.Size = UDim2.new(0, 60, 0, 14); valLbl.Position = UDim2.new(1, -68, 0, 3)
        valLbl.BackgroundTransparency = 1
        valLbl.Text = getValue() .. (suffix or "")
        valLbl.TextColor3 = Theme.Cyan
        valLbl.Font = Enum.Font.GothamBold
        valLbl.TextSize = 11
        valLbl.TextXAlignment = Enum.TextXAlignment.Right
        valLbl.Parent = bg

        local track = Instance.new("Frame")
        track.Size = UDim2.new(1, -16, 0, 6); track.Position = UDim2.new(0, 8, 0, 30)
        track.BackgroundColor3 = Color3.fromRGB(50, 60, 70)
        track.BorderSizePixel = 0; track.Parent = bg
        Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

        local function rel()
            return math.clamp((getValue() - minVal) / (maxVal - minVal), 0, 1)
        end

        local fill = Instance.new("Frame")
        fill.Size = UDim2.new(rel(), 0, 1, 0)
        fill.BackgroundColor3 = Theme.Cyan
        fill.BorderSizePixel = 0; fill.Parent = track
        Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

        local knob = Instance.new("Frame")
        knob.Size = UDim2.new(0, 14, 0, 14)
        knob.AnchorPoint = Vector2.new(0.5, 0.5)
        knob.Position = UDim2.new(rel(), 0, 0.5, 0)
        knob.BackgroundColor3 = Theme.Cyan
        knob.BorderSizePixel = 0; knob.Parent = track
        knob.ZIndex = 5
        Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

        local clickArea = Instance.new("TextButton")
        clickArea.Size = UDim2.new(1, 0, 0, 46)
        clickArea.BackgroundTransparency = 1
        clickArea.Text = ""
        clickArea.Parent = bg
        clickArea.ZIndex = 10

        local dragging = false

        local function updateFromX(x)
            local relX = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
            local newVal = math.floor(minVal + relX * (maxVal - minVal))
            setValue(newVal)
            fill.Size = UDim2.new(relX, 0, 1, 0)
            knob.Position = UDim2.new(relX, 0, 0.5, 0)
            valLbl.Text = newVal .. (suffix or "")
        end

        clickArea.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1
               or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                updateFromX(input.Position.X)
            end
        end)

        clickArea.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1
               or input.UserInputType == Enum.UserInputType.Touch then
                dragging = false
            end
        end)

        local conn = UserInputService.InputChanged:Connect(function(input)
            if not dragging then return end
            if input.UserInputType == Enum.UserInputType.MouseMovement
               or input.UserInputType == Enum.UserInputType.Touch then
                updateFromX(input.Position.X)
            end
        end)

        bg.Destroying:Connect(function()
            if conn then conn:Disconnect() end
            dragging = false
        end)
    end

    -- ITEMS
    createSwitch("SILENT AIM", "AKTIFKAN AIMBOT", "⚡", Config.SilentAimEnabled, function(state)
        Config.SilentAimEnabled = state
        if state then local _, part = getClosestKiller(); SilentPart = part
        else SilentPart = nil end
    end)

    createSwitch("AI PREDICTION", "ZIGZAG & ANTI-DETECT", "🧠", AIConfig.Enabled, function(state)
        AIConfig.Enabled = state
    end)

    createSwitch("ZIGZAG TRACKING", "PREDIKSI BERBELOK", "〰️", AIConfig.ZigzagTracking, function(state)
        AIConfig.ZigzagTracking = state
        for k in pairs(TrajectoryHistory) do TrajectoryHistory[k] = nil end
    end)

    createSwitch("FOV CIRCLE", "BATASI AREA AIM", "🔵", AccuracyConfig.FOVEnabled, function(state)
        AccuracyConfig.FOVEnabled = state
        if not state and hasDrawing and fovCircle then fovCircle.Visible = false end
    end)

    createSwitch("WALL CHECK", "AIM HANYA VISIBLE", "🧱", AccuracyConfig.WallCheckEnabled, function(state)
        AccuracyConfig.WallCheckEnabled = state
    end)

    createSwitch("PING ADAPTIVE", "ANTI OVER-SHOOT", "📡", AccuracyConfig.PingAdaptive, function(state)
        AccuracyConfig.PingAdaptive = state
    end)

    createSwitch("DELAY RANDOM", "ANTI TOO-PERFECT", "🎲", AccuracyConfig.DelayRandomize, function(state)
        AccuracyConfig.DelayRandomize = state
    end)

    createSwitch("CROSSHAIR", "TAMPILKAN CROSSHAIR", "🎯", VisualConfig.CrosshairEnabled, function(state)
        VisualConfig.CrosshairEnabled = state
        if not state then
            lastCrossX = -9999; lastCrossY = -9999
            if hasDrawing then hideAll() end
        end
    end)

    local styles = { "Plus", "Dot", "Cross", "T", "X" }
    local styleIdx = 1
    createList("STYLE", "BENTUK CROSSHAIR", "Plus", function()
        styleIdx = styleIdx % #styles + 1
        VisualConfig.CrosshairStyle = styles[styleIdx]
        Cache.LastCrossStyle = nil
        return VisualConfig.CrosshairStyle
    end)

    local sizeList = { "Kecil", "Sedang", "Besar" }
    local sizeIdx = 2
    createList("UKURAN", "UKURAN CROSSHAIR", "Sedang", function()
        sizeIdx = sizeIdx % #sizeList + 1
        VisualConfig.CrosshairSize = sizeList[sizeIdx]
        Cache.LastCrossStyle = nil
        return VisualConfig.CrosshairSize
    end)

    local colorIdx = 1
    local colorList = {
        { name = "Merah", color = Color3.fromRGB(255, 0, 0) },
        { name = "Biru", color = Color3.fromRGB(0, 150, 255) },
        { name = "Hijau", color = Color3.fromRGB(0, 255, 80) },
        { name = "Kuning", color = Color3.fromRGB(255, 220, 0) },
        { name = "Ungu", color = Color3.fromRGB(180, 0, 255) },
        { name = "Pink", color = Color3.fromRGB(255, 105, 180) },
        { name = "Rainbow", color = nil },
    }
    createList("WARNA", "WARNA CROSSHAIR", "Merah", function()
        colorIdx = colorIdx % #colorList + 1
        local c = colorList[colorIdx]
        Cache.LastCrossStyle = nil
        Cache.LastCrossColor = nil
        if c.name == "Rainbow" then
            VisualConfig.RainbowMode = true
            return c.name, Color3.fromRGB(255, 255, 255)
        else
            VisualConfig.RainbowMode = false
            VisualConfig.CrosshairColor = c.color
            return c.name, c.color
        end
    end)

    createSwitch("POV LINGKARAN", "TAMPILKAN POV", "⭕", VisualConfig.POVEnabled, function(state)
        VisualConfig.POVEnabled = state
        if not state and hasDrawing then
            if povCircle then povCircle.Visible = false end
            if povLine then povLine.Visible = false end
        end
    end)

    createSlider("POV SIZE", 50, 250,
        function() return VisualConfig.POVScale end,
        function(v) VisualConfig.POVScale = v end,
        "%"
    )

    createSlider("FOV RADIUS", 50, 500,
        function() return AccuracyConfig.FOVRadius end,
        function(v) AccuracyConfig.FOVRadius = v end,
        "px"
    )
end

buildGUI()

-- ============================================================
-- ANTI-HILANG
-- ============================================================
do
    local pg = LocalPlayer:WaitForChild("PlayerGui", 10)
    if pg then
        pg.ChildRemoved:Connect(function(child)
            if child.Name == "JerryStore_PC" then
                task.wait(0.2); gui = nil; buildGUI()
            end
        end)
    end
end
do
    local guardParent = gui and gui.Parent or CoreGui
    if guardParent then
        guardParent.ChildRemoved:Connect(function(child)
            if child.Name == "JerryStore_PC" then
                task.wait(0.2); gui = nil; buildGUI()
            end
        end)
    end
end
LocalPlayer.CharacterAdded:Connect(function()
    task.wait(1.5)
    if not gui or not gui.Parent then gui = nil; buildGUI() end
end)

local INSTANCE_ID = tostring(os.clock()) .. "_" .. tostring(math.random(1, 99999))
_G.__JerryStoreWatchdogID = INSTANCE_ID
task.spawn(function()
    local failCount = 0
    while _G.__JerryStoreWatchdogID == INSTANCE_ID do
        task.wait(3)
        if _G.__JerryStoreWatchdogID ~= INSTANCE_ID then break end
        if not gui or not gui.Parent then
            failCount = failCount + 1
            if failCount > 3 then
                warn("[VD] Watchdog: rebuild gagal 3x, stop.")
                break
            end
            pcall(function() if gui then gui:Destroy() end end)
            gui = nil
            local ok, err = pcall(buildGUI)
            if ok then failCount = 0
            else warn("[VD] Watchdog rebuild error:", err) end
        else
            failCount = 0
        end
    end
end)

-- ============================================================
-- FALLBACK CROSSHAIR
-- ============================================================
local fbDot
if not hasDrawing and gui then
    fbDot = Instance.new("Frame")
    fbDot.Size = UDim2.new(0, 14, 0, 14)
    fbDot.AnchorPoint = Vector2.new(0.5, 0.5)
    fbDot.Position = UDim2.new(0.5, 0, 0.5, 0)
    fbDot.BackgroundColor3 = Color3.fromRGB(255, 0, 0)
    fbDot.BorderSizePixel = 0
    fbDot.Visible = false
    fbDot.ZIndex = 999
    fbDot.Parent = gui
    Instance.new("UICorner", fbDot).CornerRadius = UDim.new(1, 0)
end

-- ============================================================
-- MAIN LOOP (PC: full render)
-- ============================================================
local lastTargetUpdate = 0
local lastCacheSweep   = 0
local lastSilentPart   = nil

RunService.Heartbeat:Connect(function(dt)
    local now = os.clock()

    if now - lastTargetUpdate >= SCAN_INTERVAL then
        lastTargetUpdate = now
        if Config.SilentAimEnabled then
            local _, part = getClosestKiller()
            SilentPart = part
        else
            SilentPart = nil
        end
    end

    if lastSilentPart ~= SilentPart then
        if lastSilentPart then TrajectoryHistory[lastSilentPart] = nil end
        lastSilentPart = SilentPart
    end

    if now - lastCacheSweep >= SWEEP_INTERVAL then
        lastCacheSweep = now
        for plr in pairs(Cache.KillerCache) do if not plr.Parent then Cache.KillerCache[plr] = nil end end
        for plr in pairs(Cache.CharCache)   do if not plr.Parent then Cache.CharCache[plr] = nil end end
    end

    if VisualConfig.RainbowMode then
        VisualConfig.RainbowHue = (VisualConfig.RainbowHue + dt * 0.5) % 1
    end

    local sharedTargetPos, sharedScreenPos, sharedOnScreen
    if SilentPart and SilentPart.Parent then
        sharedTargetPos = getTargetPosition(SilentPart)
        sharedScreenPos, sharedOnScreen = Camera:WorldToViewportPoint(sharedTargetPos)
    end

    if VisualConfig.CrosshairEnabled then
        if hasDrawing then
            if sharedOnScreen and sharedScreenPos then
                drawCrosshair(sharedScreenPos.X, sharedScreenPos.Y)
            elseif not SilentPart or not SilentPart.Parent then
                local vp = Camera.ViewportSize
                drawCrosshair(vp.X * 0.5, vp.Y * 0.5)
            else
                hideAll()
            end
        end
        if fbDot then
            fbDot.Visible = true
            fbDot.BackgroundColor3 = VisualConfig.RainbowMode
                and Color3.fromHSV(VisualConfig.RainbowHue, 1, 1)
                or VisualConfig.CrosshairColor
            if sharedOnScreen and sharedScreenPos then
                fbDot.Position = UDim2.new(0, sharedScreenPos.X, 0, sharedScreenPos.Y)
            end
        end
    else
        if hasDrawing then hideAll() end
        if fbDot then fbDot.Visible = false end
    end

    if hasDrawing and fovCircle then
        if AccuracyConfig.FOVEnabled and Config.SilentAimEnabled then
            local vp = Camera.ViewportSize
            fovCircle.Position = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
            fovCircle.Radius = AccuracyConfig.FOVRadius
            fovCircle.Visible = true
        else
            fovCircle.Visible = false
        end
    end

    if hasDrawing and povCircle and povLine then
        if VisualConfig.POVEnabled and Config.SilentAimEnabled
           and SilentPart and SilentPart.Parent then
            local hum = SilentPart.Parent:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health > 0 and sharedOnScreen and sharedScreenPos and sharedTargetPos then
                local vp = Camera.ViewportSize
                local target2D = Vector2.new(sharedScreenPos.X, sharedScreenPos.Y)
                local dist = (sharedTargetPos - Camera.CFrame.Position).Magnitude
                local mult = math.max(VisualConfig.POVScale * 0.01, 0.1)
                local safeDist = math.max(dist, 1)
                local radius = math.clamp((1200 / safeDist) * mult, 6 * mult, 120 * mult)
                local col = VisualConfig.RainbowMode
                    and Color3.fromHSV(VisualConfig.RainbowHue, 1, 1)
                    or Color3.fromRGB(255, 50, 50)

                povCircle.Color = col
                povCircle.Position = target2D
                povCircle.Radius = radius
                povCircle.Visible = true

                povLine.Color = col
                povLine.From = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
                povLine.To = target2D
                povLine.Visible = true
            else
                povCircle.Visible = false
                povLine.Visible = false
            end
        else
            povCircle.Visible = false
            povLine.Visible = false
        end
    end
end)

-- ============================================================
-- BOOT LOG
-- ============================================================
print("[VD] 👑 Jerry Store v5.0 — PC EDITION")
print("[VD] ✅ Drawing:", hasDrawing and "ON" or "FALLBACK UI")
print("[VD] ✅ Hook:", (not _G.__JerryNoHook) and "ACTIVE" or "OFF")
print("[VD] ✅ Mode: PC (full render, no frame-skip)")
