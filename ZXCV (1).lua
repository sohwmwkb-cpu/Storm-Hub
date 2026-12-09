--[[
    ╔════════════════════════════════════════════════════╗
    ║                 Z X C V   v6.0                     ║
    ║        النسخة الأسطورية — حماية على جهازك فقط      ║
    ╚════════════════════════════════════════════════════╝
    • RightShift أو زر Z العائم لفتح / إخفاء القائمة
    • زر P = وضع الطوارئ (يفعّل كل الحمايات ويرجعك لمكان آمن)
    • TikTok: w.w.aah   |   Roblox: SJJ_ATRpzx
    • يعمل على جهازك فقط: لا يرسل Remotes ولا يعمل Hooks ولا تزوير.
]]

if not game:IsLoaded() then game.Loaded:Wait() end

local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local TweenService     = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local LP               = Players.LocalPlayer

local TIKTOK_USER = "w.w.aah"
local ROBLOX_USER = "SJJ_ATRpzx"

---------------------------------------------------------------------
-- Single instance guard
---------------------------------------------------------------------
local env = (getgenv and getgenv()) or _G
if env.__ZXCVUnload then pcall(env.__ZXCVUnload) end

---------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------
local FONTMAP = {
    [Enum.Font.Gotham]       = Enum.Font.SourceSansSemibold,
    [Enum.Font.GothamMedium] = Enum.Font.SourceSansSemibold,
    [Enum.Font.GothamBold]   = Enum.Font.SourceSansBold,
    [Enum.Font.GothamBlack]  = Enum.Font.SourceSansBold,
    [Enum.Font.Code]         = Enum.Font.SourceSansSemibold,
}

local function new(class, props, parent)
    local o = Instance.new(class)
    props = props or {}
    if class == "TextLabel" or class == "TextButton" then
        if props.Font then props.Font = FONTMAP[props.Font] or props.Font end
        if props.TextSize then props.TextSize = math.floor(props.TextSize * 1.18 + 0.5) end
    end
    for k, v in pairs(props) do o[k] = v end
    if parent then o.Parent = parent end
    return o
end

local function tween(o, t, props, style, dir)
    local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out), props)
    tw:Play()
    return tw
end

local function loop(o, t, props, style)
    local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), props)
    tw:Play()
    return tw
end

local function corner(o, r) return new("UICorner", { CornerRadius = UDim.new(0, r or 8) }, o) end
local function round(o) return new("UICorner", { CornerRadius = UDim.new(1, 0) }, o) end
local function stroke(o, col, th, tr)
    return new("UIStroke", { Color = col, Thickness = th or 1, Transparency = tr or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o)
end
local function lbl(parent, t)
    local d = {
        BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = Color3.fromRGB(255, 255, 255),
        TextXAlignment = Enum.TextXAlignment.Left, Text = "",
    }
    for k, v in pairs(t) do d[k] = v end
    return new("TextLabel", d, parent)
end
local function RGB(r, g, b) return Color3.fromRGB(r, g, b) end
local function KP(t, c) return ColorSequenceKeypoint.new(t, c) end
local function NK(t, v) return NumberSequenceKeypoint.new(t, v) end

local C = {
    bg     = RGB(66, 54, 170),
    panel  = RGB(104, 92, 218),
    panel2 = RGB(150, 138, 244),
    accent = RGB(196, 148, 255),
    accent2= RGB(64, 242, 255),
    gold   = RGB(255, 222, 112),
    good   = RGB(84, 255, 178),
    bad    = RGB(255, 98, 128),
    warn   = RGB(255, 208, 88),
    text   = RGB(255, 255, 255),
    dim    = RGB(228, 224, 255),
    off    = RGB(116, 110, 182),
}

local conns = {}
local function bind(signal, fn)
    local c = signal:Connect(fn)
    conns[#conns + 1] = c
    return c
end

---------------------------------------------------------------------
-- State
---------------------------------------------------------------------
local S = {
    Master = true, AntiFling = true, AntiFlinger = true, AntiCollide = true, AntiBang = true, AntiAttach = true,
    AntiBodyMover = true, AntiTrip = true, AntiSit = true, AntiVoid = true, AntiAnchor = true,
    AntiFreeze = false, AntiTeleport = false, AntiCamera = false,
}
local T = { FlingVel = 70, SpinVel = 30, BangTime = 0.6, BangDist = 5, Escape = 24, TpDist = 50, FlingerVel = 80 }
local stats = { blocked = 0, start = os.clock(), last = -100 }
local counts = {}
local recent = {}
local UI = { modLabels = {}, renderers = {}, sliders = {} }

local Root, Main, rootScale
local isOpen = false
local refreshStatus, setOpen, askClose

local KIND_AR = {
    ["Anti-Fling"] = "مضاد القذف", ["Anti-Flinger"] = "مضاد القاذفين", ["Anti-Bang"] = "مضاد المضايقة",
    ["Anti-Attach"] = "مضاد الالتصاق", ["Anti-BodyMover"] = "مضاد المحركات", ["Anti-Sit"] = "مضاد الجلوس",
    ["Anti-Void"] = "مضاد الهاوية", ["Anti-Anchor"] = "مضاد التجميد", ["Anti-Freeze"] = "مضاد الشلل",
    ["Anti-Teleport"] = "مضاد النقل", ["Anti-Camera"] = "مضاد خطف الكاميرا", ["System"] = "النظام",
}

---------------------------------------------------------------------
-- GUI root
---------------------------------------------------------------------
local gui = new("ScreenGui", {
    Name = "ZXCV", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    IgnoreGuiInset = true, DisplayOrder = 999,
})
pcall(function() if syn and syn.protect_gui then syn.protect_gui(gui) end end)
local okParent = pcall(function() gui.Parent = (gethui and gethui()) or game:GetService("CoreGui") end)
if not okParent or not gui.Parent then gui.Parent = LP:WaitForChild("PlayerGui") end

local rotors = {}
local function spin(o, speed) rotors[#rotors + 1] = { o = o, s = speed } end
bind(RunService.RenderStepped, function(dt)
    for i = #rotors, 1, -1 do
        local r = rotors[i]
        if r.o.Parent then r.o.Rotation = (r.o.Rotation + r.s * dt) % 360
        else table.remove(rotors, i) end
    end
end)

local function glowStroke(parent, thickness, speed)
    local s = new("UIStroke", { Thickness = thickness or 2, Color = Color3.new(1, 1, 1), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, parent)
    local g = new("UIGradient", {
        Color = ColorSequence.new({ KP(0, C.accent), KP(0.33, C.accent2), KP(0.66, C.gold), KP(1, C.accent) }),
    }, s)
    spin(g, speed or 120)
    return s
end

-- fake radial glow = concentric translucent circles
local function orb(parent, col, size, pos, layers, tr, z)
    local h = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = UDim2.fromOffset(size, size),
        BackgroundTransparency = 1, ZIndex = z or 1,
    }, parent)
    local list = {}
    for i = 1, layers do
        local s = 1 - (i - 1) / layers * 0.85
        local f = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(s, s),
            BackgroundColor3 = col, BackgroundTransparency = tr, BorderSizePixel = 0, ZIndex = z or 1,
        }, h)
        round(f)
        list[i] = f
    end
    return h, list
end

local function makeDraggable(handle, target)
    local dragging, dStart, tStart
    handle.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging, dStart, tStart = true, i.Position, target.Position
            i.Changed:Connect(function()
                if i.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    bind(UserInputService.InputChanged, function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - dStart
            target.Position = UDim2.new(tStart.X.Scale, tStart.X.Offset + d.X, tStart.Y.Scale, tStart.Y.Offset + d.Y)
        end
    end)
end

-- click ripple on any button
local function ripple(btn)
    btn.ClipsDescendants = true
    btn.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            local px = i.Position.X - btn.AbsolutePosition.X
            local py = i.Position.Y - btn.AbsolutePosition.Y
            local r = new("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(px, py), Size = UDim2.fromOffset(0, 0),
                BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.5, BorderSizePixel = 0, ZIndex = btn.ZIndex + 3,
            }, btn)
            round(r)
            local m = math.max(btn.AbsoluteSize.X, btn.AbsoluteSize.Y) * 2.6
            tween(r, 0.6, { Size = UDim2.fromOffset(m, m), BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
            task.delay(0.65, function() r:Destroy() end)
        end
    end)
end

-- staggered pop-in for every card of a page
local function cascade(body)
    if not body then return end
    local i = 0
    for _, c in ipairs(body:GetChildren()) do
        if c:IsA("GuiObject") then
            local sc = c:FindFirstChild("CS") or new("UIScale", { Name = "CS" }, c)
            sc.Scale = 0.82
            i += 1
            task.delay(i * 0.045, function()
                if sc.Parent then tween(sc, 0.5, { Scale = 1 }, Enum.EasingStyle.Back) end
            end)
        end
    end
end

---------------------------------------------------------------------
-- Roblox account avatar (retried until it loads)
---------------------------------------------------------------------
local avatarImages, avatarUrl = {}, nil
local function bindAvatar(img)
    avatarImages[#avatarImages + 1] = img
    local ph = lbl(img, {
        Name = "ph", Size = UDim2.fromScale(1, 1), Text = "S", Font = Enum.Font.GothamBlack, TextSize = 26,
        TextXAlignment = Enum.TextXAlignment.Center, ZIndex = (img.ZIndex or 1) + 1,
    })
    if avatarUrl then img.Image = avatarUrl; ph:Destroy() end
end
task.spawn(function()
    for _ = 1, 8 do
        local ok, id = pcall(function() return Players:GetUserIdFromNameAsync(ROBLOX_USER) end)
        if ok and id then
            local ok2, url = pcall(function()
                return (Players:GetUserThumbnailAsync(id, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150))
            end)
            if not (ok2 and url) then url = "rbxthumb://type=AvatarHeadShot&id=" .. id .. "&w=150&h=150" end
            avatarUrl = url
            for _, img in ipairs(avatarImages) do
                if img.Parent then
                    img.Image = url
                    local ph = img:FindFirstChild("ph")
                    if ph then ph:Destroy() end
                end
            end
            return
        end
        task.wait(2)
    end
end)

---------------------------------------------------------------------
-- Toasts
---------------------------------------------------------------------
local toastHolder = new("Frame", {
    BackgroundTransparency = 1, Size = UDim2.new(0, 280, 1, -20), Position = UDim2.new(1, -290, 0, 10), ZIndex = 50,
}, gui)
new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, toastHolder)

local function notify(title, text, col)
    if not gui.Parent then return end
    col = col or C.accent2
    local t = new("CanvasGroup", {
        Size = UDim2.new(1, 0, 0, 58), BackgroundColor3 = C.panel, GroupTransparency = 1, BorderSizePixel = 0, ZIndex = 51,
    }, toastHolder)
    corner(t, 10)
    stroke(t, col, 1.5, 0.05)
    local sc = new("UIScale", { Scale = 0.7 }, t)
    local bar = new("Frame", { Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = col, BorderSizePixel = 0, ZIndex = 52 }, t)
    lbl(t, { Position = UDim2.fromOffset(14, 5), Size = UDim2.new(1, -20, 0, 20), Text = title, Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = col, ZIndex = 52 })
    lbl(t, { Position = UDim2.fromOffset(14, 27), Size = UDim2.new(1, -20, 0, 28), Text = text, TextSize = 11, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 52 })
    -- timer line
    local tl = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = col, BorderSizePixel = 0, ZIndex = 53 }, t)
    tween(tl, 3.5, { Size = UDim2.new(0, 0, 0, 2) }, Enum.EasingStyle.Linear)
    -- shine sweep
    local sh = new("Frame", { Size = UDim2.new(0, 60, 1, 0), Position = UDim2.new(0, -70, 0, 0), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.7, BorderSizePixel = 0, ZIndex = 54 }, t)
    new("UIGradient", { Transparency = NumberSequence.new({ NK(0, 1), NK(0.5, 0), NK(1, 1) }) }, sh)
    tween(sh, 0.9, { Position = UDim2.new(1, 10, 0, 0) }, Enum.EasingStyle.Sine)
    tween(t, 0.35, { GroupTransparency = 0 })
    tween(sc, 0.5, { Scale = 1 }, Enum.EasingStyle.Back)
    task.delay(3.5, function()
        if t.Parent then
            tween(sc, 0.4, { Scale = 0.85 })
            local tw = tween(t, 0.4, { GroupTransparency = 1 })
            tw.Completed:Wait()
            t:Destroy()
        end
    end)
end

---------------------------------------------------------------------
-- DETECTION / LOGGING
---------------------------------------------------------------------
local lastDet = {}
local function addLog(kind, msg, col)
    local page = UI.logs
    if not page then return end
    local row = new("Frame", {
        Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C.panel,
        BackgroundTransparency = 0.15, LayoutOrder = -math.floor(os.clock() * 100), BorderSizePixel = 0,
    }, page)
    corner(row, 8)
    new("Frame", { Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = col or C.bad, BorderSizePixel = 0 }, row)
    local t = lbl(row, {
        Size = UDim2.new(1, -16, 0, 0), Position = UDim2.fromOffset(12, 0), AutomaticSize = Enum.AutomaticSize.Y,
        Text = string.format("[%s]  %s — %s", os.date("%H:%M:%S"), KIND_AR[kind] or kind, msg), Font = Enum.Font.Code, TextSize = 11,
        TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top,
    })
    new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, t)
end

local function detect(kind, msg)
    stats.blocked += 1
    stats.last = os.clock()
    counts[kind] = (counts[kind] or 0) + 1
    if UI.modLabels[kind] then UI.modLabels[kind].Text = "×" .. counts[kind] end
    local now = os.clock()
    recent[#recent + 1] = now
    if now - (lastDet[kind] or 0) < 1.5 then return end
    lastDet[kind] = now
    addLog(kind, msg)
    notify(KIND_AR[kind] or kind, msg, C.bad)
    if UI.pulse then UI.pulse(C.bad) end
end

---------------------------------------------------------------------
-- SAVED SETTINGS (only if the executor supports files)
---------------------------------------------------------------------
local HttpService = game:GetService("HttpService")
local CFG_FILE = "ZXCV_v6.json"
local canFS = (typeof(writefile) == "function") and (typeof(readfile) == "function") and (typeof(isfile) == "function")

if canFS then
    pcall(function()
        if isfile(CFG_FILE) then
            local data = HttpService:JSONDecode(readfile(CFG_FILE))
            if type(data) == "table" then
                for k, v in pairs(data.S or {}) do if type(S[k]) == "boolean" and type(v) == "boolean" then S[k] = v end end
                for k, v in pairs(data.T or {}) do if type(T[k]) == "number" and type(v) == "number" then T[k] = v end end
            end
        end
    end)
    S.Master = true
    task.spawn(function()
        local last = ""
        while gui.Parent do
            task.wait(3)
            pcall(function()
                local a = {}
                for k, v in pairs(S) do a[#a + 1] = k .. "=" .. tostring(v) end
                for k, v in pairs(T) do a[#a + 1] = k .. "=" .. tostring(v) end
                table.sort(a)
                local sig = table.concat(a, ";")
                if sig ~= last then
                    last = sig
                    writefile(CFG_FILE, HttpService:JSONEncode({ S = S, T = T }))
                end
            end)
        end
    end)
end

---------------------------------------------------------------------
-- PROTECTION ENGINE v6
---------------------------------------------------------------------
local char, hrp, hum
local lastSafe, lastPos, prevV
local spawnTime, safeTimer, sitT, scanT = 0, 0, 0, 0
local origWS = 16
local charConn
local bangS = {}
local hist, histT, stabUntil, attackers, lastFlag = {}, 0, 0, {}, {}
local ghostUntil, ghosted = {}, {}   -- ghostUntil[p] = math.huge  => hidden manually
local partsOf = {}
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local BODYMOVERS = {
    BodyVelocity = true, BodyPosition = true, BodyGyro = true, BodyThrust = true, BodyAngularVelocity = true,
    BodyForce = true, RocketPropulsion = true, AlignPosition = true, AlignOrientation = true, LinearVelocity = true,
    VectorForce = true, AngularVelocity = true, LineForce = true, Torque = true,
}

local function applyTrip()
    if not hum or not hum.Parent then return end
    local en = not (S.Master and S.AntiTrip)
    pcall(function()
        hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, en)
        hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, en)
    end)
end

local function isForeign(part)
    if not part or not part:IsA("BasePart") then return false end
    if char and part:IsDescendantOf(char) then return false end
    local m = part:FindFirstAncestorOfClass("Model")
    return m ~= nil and Players:GetPlayerFromCharacter(m) ~= nil
end

local function jointParts(d)
    if d:IsA("JointInstance") or d:IsA("WeldConstraint") then
        return d.Part0, d.Part1
    elseif d:IsA("Constraint") then
        return d.Attachment0 and d.Attachment0.Parent, d.Attachment1 and d.Attachment1.Parent
    end
end

local function inspectLink(d)
    if not d.Parent or not char then return end
    if not (S.Master and S.AntiAttach) then return end
    local p0, p1 = jointParts(d)
    if not p0 and not p1 then return end
    local mine = (p0 and p0:IsDescendantOf(char)) or (p1 and p1:IsDescendantOf(char))
    if mine and (isForeign(p0) or isForeign(p1)) then
        local cls = d.ClassName
        d:Destroy()
        detect("Anti-Attach", "تم قطع وصلة (" .. cls .. ") تربطك بلاعب آخر")
    end
end

local function scanLinks()
    if not char then return end
    for _, d in ipairs(char:GetDescendants()) do
        if d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("Constraint") then inspectLink(d) end
    end
end

-- returns ground position below `pos`, or nil if there is none nearby
local function findGround(pos)
    local filter = { char }
    for _, p in ipairs(Players:GetPlayers()) do
        if p.Character then filter[#filter + 1] = p.Character end
    end
    rayParams.FilterDescendantsInstances = filter
    local hit = workspace:Raycast(pos + Vector3.new(0, 8, 0), Vector3.new(0, -60, 0), rayParams)
    if hit then return hit.Position + Vector3.new(0, 3.5, 0) end
    return nil
end

-- picks the escape spot (on solid ground) that is farthest from every other player
local function pickEscape(fromPos, awayDir, escDist)
    local best, bestScore
    for _, ang in ipairs({ 0, 50, -50, 100, -100, 150, -150, 180 }) do
        local dir = CFrame.Angles(0, math.rad(ang), 0):VectorToWorldSpace(awayDir)
        local cand = fromPos + dir * escDist
        local g = findGround(cand)
        if g and math.abs(g.Y - fromPos.Y) < 35 then
            local score = math.huge
            for _, p in ipairs(Players:GetPlayers()) do
                local r = p ~= LP and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
                if r then score = math.min(score, (r.Position - g).Magnitude) end
            end
            if not bestScore or score > bestScore then best, bestScore = g, score end
        end
    end
    return best or (fromPos + awayDir * escDist)
end

local function harden(part)
    pcall(function()
        part.Massless = true
        part.CustomPhysicalProperties = PhysicalProperties.new(0.01, 0, 0, 0, 0)
    end)
end

local function watchOther(p)
    if p == LP then return end
    local function hook(c)
        local set = {}
        partsOf[p] = set
        for _, d in ipairs(c:GetDescendants()) do
            if d:IsA("BasePart") then set[d] = true; harden(d) end
        end
        bind(c.DescendantAdded, function(d)
            if d:IsA("BasePart") then set[d] = true; harden(d) end
            if d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("Constraint") then
                task.delay(0.1, inspectLink, d)
            end
        end)
        bind(c.DescendantRemoving, function(d) set[d] = nil end)
    end
    if p.Character then hook(p.Character) end
    bind(p.CharacterAdded, hook)
end

local function bindChar(c)
    char = c
    hrp = c:WaitForChild("HumanoidRootPart", 10)
    hum = c:WaitForChild("Humanoid", 10)
    spawnTime = os.clock()
    sitT, prevV = 0, nil
    hist, histT, stabUntil = {}, 0, 0
    if hrp then lastSafe = hrp.CFrame; lastPos = hrp.Position end
    if hum then origWS = hum.WalkSpeed end
    applyTrip()
    if charConn then charConn:Disconnect() end
    charConn = c.DescendantAdded:Connect(function(d)
        if os.clock() - spawnTime < 2 or not S.Master then return end
        if S.AntiBodyMover and BODYMOVERS[d.ClassName] and not d:FindFirstAncestorOfClass("Tool") then
            local cls = d.ClassName
            task.defer(function()
                if d.Parent then
                    d:Destroy()
                    detect("Anti-BodyMover", "تم حظر محرك (" .. cls .. ") مفروض عليك")
                end
            end)
        elseif d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("Constraint") then
            task.delay(0.1, inspectLink, d)
        end
    end)
    conns[#conns + 1] = charConn
end

if LP.Character then task.spawn(bindChar, LP.Character) end
bind(LP.CharacterAdded, bindChar)
for _, p in ipairs(Players:GetPlayers()) do watchOther(p) end
bind(Players.PlayerAdded, watchOther)
bind(Players.PlayerRemoving, function(p)
    bangS[p] = nil; attackers[p] = nil; lastFlag[p] = nil; ghostUntil[p] = nil; ghosted[p] = nil; partsOf[p] = nil
    if UI.radarDots and UI.radarDots[p] then UI.radarDots[p]:Destroy(); UI.radarDots[p] = nil end
end)

-- ============================================================================
-- ENGINE v6 — طبقات حماية متعددة
--  1) عزل الفيزياء: أجزاء اللاعبين الآخرين بلا تصادم + بلا كتلة + تصفير أي حركة عنيفة
--  2) حارس الحركة: يفحص سرعتك ودورانك قبل/أثناء/بعد الفيزياء (3 مرات كل إطار)
--  3) رجوع ذكي لموقع قديم نظيف + تثبيت الحركة بعد أي ضربة
--  4) تحديد المهاجم (الأقرب وقت الضربة) وإخفاؤه، ولو تكرر يُحظر طوال الجلسة
--  5) مضاد مضايقة متعدد الإشارات: اهتزاز، التصاق، قرب طويل + ذاكرة وهروب أبعد كل مرة
-- ============================================================================
local function killMotion()
    if not (char and hrp and hrp.Parent) then return end
    hrp.AssemblyLinearVelocity = Vector3.zero
    hrp.AssemblyAngularVelocity = Vector3.zero
    for _, d in ipairs(char:GetChildren()) do
        if d:IsA("BasePart") then
            d.AssemblyLinearVelocity = Vector3.zero
            d.AssemblyAngularVelocity = Vector3.zero
        end
    end
end

local function flagAttacker(p, secs)
    local now = os.clock()
    if now - (lastFlag[p] or -100) > 3 then
        lastFlag[p] = now
        attackers[p] = (attackers[p] or 0) + 1
        if attackers[p] >= 3 and ghostUntil[p] ~= math.huge then
            ghostUntil[p] = math.huge
            notify("حظر للجلسة", p.DisplayName .. " كرر الهجوم — تم إخفاؤه حتى تظهره يدويًا", C.bad)
            addLog("System", p.DisplayName .. " محظور طوال الجلسة", C.bad)
            return
        end
    end
    if ghostUntil[p] ~= math.huge then
        ghostUntil[p] = math.max(ghostUntil[p] or 0, now + secs)
    end
end

local function nearestPlayer(radius)
    local best, bd = nil, radius
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP then
            local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
            if r and hrp then
                local d = (r.Position - hrp.Position).Magnitude
                if d < bd then best, bd = p, d end
            end
        end
    end
    return best
end

local function pickRollback(now)
    for i = #hist, 1, -1 do
        if now - hist[i].t >= 0.35 then return hist[i].cf end
    end
    return lastSafe or hrp.CFrame
end

-- حارس الحركة: حدود تتكيف مع WalkSpeed حقك (أقوى بكثير من رقم ثابت)
local function flingCheck()
    if not (S.Master and S.AntiFling and char and hrp and hrp.Parent and hum and hum.Health > 0) then return false end
    local now = os.clock()
    if now - spawnTime < 1.0 then prevV = hrp.AssemblyLinearVelocity; return false end

    local v, w = hrp.AssemblyLinearVelocity, hrp.AssemblyAngularVelocity
    local flat = Vector3.new(v.X, 0, v.Z)
    local seated = hum.SeatPart ~= nil
    local ws = math.max(hum.WalkSpeed, 16)
    local flatLimit = seated and (T.FlingVel * 2.5) or math.min(T.FlingVel, ws * 2.2 + 20)
    local upLimit = seated and (T.FlingVel * 2) or math.max(75, T.FlingVel * 0.9)
    local dFlat = prevV and (flat - Vector3.new(prevV.X, 0, prevV.Z)).Magnitude or 0
    local spike = dFlat > T.FlingVel * 0.45 and flat.Magnitude > 30
    local spinning = (not seated) and w.Magnitude > T.SpinVel
    local bad = flat.Magnitude > flatLimit or v.Y > upLimit or spinning or spike
    prevV = v

    if not bad then return false end

    local peak = math.max(flat.Magnitude, v.Y, w.Magnitude)
    killMotion()
    if not seated then
        hrp.CFrame = pickRollback(now)
        pcall(function()
            hum.PlatformStand = false
            hum:ChangeState(Enum.HumanoidStateType.GettingUp)
        end)
    end
    prevV = Vector3.zero
    stabUntil = now + 0.5

    local culprit = nearestPlayer(25)
    if culprit then
        flagAttacker(culprit, 15)
        local cr = culprit.Character and culprit.Character:FindFirstChild("HumanoidRootPart")
        if cr then
            cr.AssemblyLinearVelocity = Vector3.zero
            cr.AssemblyAngularVelocity = Vector3.zero
        end
    end
    detect("Anti-Fling", string.format("تم إيقاف قذفة بقوة %.0f%s", peak, culprit and ("  •  المهاجم: " .. culprit.DisplayName) or ""))
    return true
end

-- Stepped = قبل الفيزياء
bind(RunService.Stepped, function()
    local now = os.clock()
    pcall(flingCheck)
    if now < stabUntil then pcall(killMotion) end

    local collide = S.Master and S.AntiCollide
    local myPos = (hrp and hrp.Parent) and hrp.Position or nil
    for p, set in pairs(partsOf) do
        local gh = ghostUntil[p] and ghostUntil[p] > now
        local oc = p.Character
        local root = oc and oc:FindFirstChild("HumanoidRootPart")
        local oh = oc and oc:FindFirstChildOfClass("Humanoid")
        local oseat = oh and oh.SeatPart ~= nil
        local near = (myPos and root) and (root.Position - myPos).Magnitude < 45 or false
        local hot = false
        for part in pairs(set) do
            if part.Parent then
                if collide or gh then part.CanCollide = false end
                if collide and near and not oseat then
                    local lv, av = part.AssemblyLinearVelocity, part.AssemblyAngularVelocity
                    if lv.Magnitude > 70 or av.Magnitude > 30 then
                        part.AssemblyLinearVelocity = Vector3.zero
                        part.AssemblyAngularVelocity = Vector3.zero
                        hot = true
                    end
                end
                if gh then part.LocalTransparencyModifier = 1
                elseif ghosted[p] then part.LocalTransparencyModifier = 0 end
            end
        end
        if hot and S.AntiFlinger then
            if not gh then detect("Anti-Flinger", p.DisplayName .. " يحرّك أجزاءه بعنف قربك — تم تحييده") end
            flagAttacker(p, 12)
        end
        if gh ~= (ghosted[p] or false) then
            if oh then
                pcall(function()
                    oh.DisplayDistanceType = gh and Enum.HumanoidDisplayDistanceType.None or Enum.HumanoidDisplayDistanceType.Viewer
                end)
            end
        end
        ghosted[p] = gh or nil
    end
end)

-- فحص إضافي قبل الرسم (بعد الفيزياء)
bind(RunService.RenderStepped, function() pcall(flingCheck) end)

local function engineStep(dt)
    if not (S.Master and char and hrp and hrp.Parent and hum and hum.Health > 0 and lastSafe) then return end
    local now = os.clock()
    local sp = now - spawnTime
    if sp < 1.0 then prevV = hrp.AssemblyLinearVelocity; return end

    local flung = flingCheck()
    local v, w = hrp.AssemblyLinearVelocity, hrp.AssemblyAngularVelocity
    local fh = workspace.FallenPartsDestroyHeight
    local vFlat = Vector3.new(v.X, math.max(v.Y, 0), v.Z).Magnitude
    local seated = hum.SeatPart ~= nil

    -- سجل المواقع النظيفة (للرجوع)
    if not flung then
        safeTimer += dt
        histT += dt
        local calm = vFlat < 30 and w.Magnitude < 15 and hum.FloorMaterial ~= Enum.Material.Air
        if calm and not (fh > -1e5 and hrp.Position.Y < fh + 150) then
            if safeTimer > 0.2 then lastSafe = hrp.CFrame; safeTimer = 0 end
            if histT >= 0.1 then
                hist[#hist + 1] = { t = now, cf = hrp.CFrame }
                if #hist > 30 then table.remove(hist, 1) end
                histT = 0
            end
        end
    end

    -- Anti-Void
    if S.AntiVoid and fh > -1e5 and hrp.Position.Y < fh + 60 then
        hrp.AssemblyLinearVelocity = Vector3.zero
        hrp.CFrame = lastSafe + Vector3.new(0, 3, 0)
        detect("Anti-Void", "تم سحبك من الهاوية")
    end

    -- Anti-Teleport
    if S.AntiTeleport and lastPos and (hrp.Position - lastPos).Magnitude > T.TpDist then
        hrp.CFrame = CFrame.new(lastPos)
        detect("Anti-Teleport", "تم التراجع عن نقل مفاجئ")
    end
    lastPos = hrp.Position

    -- Anti-Anchor
    if S.AntiAnchor and sp > 3 and hrp.Anchored then
        hrp.Anchored = false
        detect("Anti-Anchor", "تم فك تثبيت شخصيتك")
    end

    -- Anti-Freeze
    if S.AntiFreeze then
        if hum.PlatformStand and not hum.SeatPart then
            hum.PlatformStand = false
            detect("Anti-Freeze", "تم إلغاء الشلل الإجباري")
        end
        if hum.WalkSpeed > 0 then origWS = hum.WalkSpeed
        elseif origWS > 0 and sp > 3 then
            hum.WalkSpeed = origWS
            detect("Anti-Freeze", "تمت استعادة سرعة مشيك")
        end
    end

    -- Anti-Sit
    if S.AntiSit and hum.Sit and not hum.SeatPart then
        sitT += dt
        if sitT > 0.6 then
            sitT = 0
            hum.Sit = false
            pcall(function() hum:ChangeState(Enum.HumanoidStateType.GettingUp) end)
            detect("Anti-Sit", "تم إلغاء جلوس إجباري")
        end
    else
        sitT = 0
    end

    -- Anti-Camera
    if S.AntiCamera and not seated then
        local cam = workspace.CurrentCamera
        local sub = cam and cam.CameraSubject
        if sub and sub ~= hum then
            local m = sub:FindFirstAncestorOfClass("Model")
            local pl = m and Players:GetPlayerFromCharacter(m)
            if pl and pl ~= LP then
                cam.CameraSubject = hum
                detect("Anti-Camera", "تم إرجاع كاميرتك بعد أن خطفها " .. pl.DisplayName)
            end
        end
    end

    -- فحص الوصلات الغريبة
    scanT += dt
    if scanT > 0.35 then
        scanT = 0
        if S.AntiAttach then scanLinks() end
    end

    -- اللاعبون الآخرون
    local mySpeed = hrp.AssemblyLinearVelocity.Magnitude
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP then
            local oc = p.Character
            local r = oc and oc:FindFirstChild("HumanoidRootPart")
            if r then
                local oh = oc:FindFirstChildOfClass("Humanoid")
                local oseat = oh and oh.SeatPart ~= nil
                local rel = hrp.CFrame:PointToObjectSpace(r.Position)
                local dist = rel.Magnitude
                local gone = ghostUntil[p] and ghostUntil[p] > now

                -- ANTI-FLINGER: سرعة، دوران، أو اندفاع نحوك
                if S.AntiFlinger and dist < 90 and not oseat then
                    local rv = r.AssemblyLinearVelocity
                    local rs = Vector3.new(rv.X, math.max(rv.Y, 0), rv.Z).Magnitude
                    local ang = r.AssemblyAngularVelocity.Magnitude
                    local closing = (dist > 0.1) and rv:Dot((hrp.Position - r.Position).Unit) or 0
                    local hostile = rs > T.FlingerVel or ang > T.SpinVel * 1.6 or (dist < 35 and closing > T.FlingerVel * 0.6)
                    if hostile then
                        if not gone then
                            detect("Anti-Flinger", p.DisplayName .. " يحاول قذفك — تم إخفاؤه وتصفير حركته")
                        end
                        flagAttacker(p, 12)
                        r.AssemblyLinearVelocity = Vector3.zero
                        r.AssemblyAngularVelocity = Vector3.zero
                    elseif gone and ghostUntil[p] ~= math.huge and dist < 50 then
                        r.AssemblyLinearVelocity = Vector3.zero
                        r.AssemblyAngularVelocity = Vector3.zero
                    end
                end

                -- ANTI-BANG: عينات كل 0.1 ثانية (ثابتة رغم تقطيع الشبكة)
                if S.AntiBang and not hum.SeatPart then
                    local st = bangS[p]
                    if not st then
                        st = { acc = 0, t = 0, flips = 0, sign = 0, ft = 0, mem = -100, reps = 0, glue = 0, relS = rel, distS = dist }
                        bangS[p] = st
                    end
                    st.acc += dt
                    if st.acc >= 0.1 then
                        local ds = st.acc
                        st.acc = 0
                        local relSpeed = (rel - st.relS).Magnitude / ds
                        local dr = (dist - st.distS) / ds
                        st.relS, st.distS = rel, dist

                        local near = dist < T.BangDist + 1
                        local remembered = (now - st.mem) < 45
                        if near then
                            if mySpeed < 10 then
                                if math.abs(dr) > 2 then
                                    local sg = (dr > 0) and 1 or -1
                                    if st.sign ~= 0 and sg ~= st.sign then st.flips += 1; st.ft = now end
                                    st.sign = sg
                                end
                                if relSpeed > 3.5 then st.t += ds else st.t = math.max(0, st.t - ds) end
                            end
                            -- ملتصق بك وأنت تتحرك
                            if dist < 3 and relSpeed < 1.5 and mySpeed > 6 then st.glue += ds
                            else st.glue = math.max(0, st.glue - ds * 2) end
                        else
                            st.t = math.max(0, st.t - ds * 2)
                            st.glue = 0
                            if dist > T.BangDist + 4 then st.flips = 0; st.sign = 0 end
                        end
                        if st.flips > 0 and now - st.ft > 1.2 then st.flips = 0; st.sign = 0 end

                        local need = remembered and math.max(0.2, T.BangTime * 0.3) or T.BangTime
                        local needFlips = remembered and 2 or 3
                        local glued = st.glue > math.max(2, T.BangTime * 3)

                        if near and (st.t >= need or st.flips >= needFlips or glued) then
                            if now - st.mem > 120 then st.reps = 0 end
                            st.reps += 1
                            st.t, st.flips, st.sign, st.glue, st.mem = 0, 0, 0, 0, now
                            local esc = math.min(T.Escape * (1 + 0.5 * math.min(st.reps - 1, 4)), 70)
                            local away = (hrp.Position - r.Position) * Vector3.new(1, 0, 1)
                            local look = hrp.CFrame.LookVector
                            away = (away.Magnitude > 0.1) and away.Unit or -Vector3.new(look.X, 0, look.Z).Unit
                            local target = pickEscape(hrp.Position, away, esc)
                            killMotion()
                            hrp.CFrame = CFrame.new(target, target + look)
                            stabUntil = now + 0.3
                            r.AssemblyLinearVelocity = Vector3.zero
                            flagAttacker(p, 25)
                            detect("Anti-Bang", p.DisplayName .. (glued and " التصق بك" or " كان يضايقك") .. " — هروب " .. math.floor(esc) .. " وحدة وإخفاؤه")
                        elseif near and (st.t > need * 0.5 or st.flips >= 2) and (ghostUntil[p] or 0) < now + 4 then
                            ghostUntil[p] = now + 4   -- إخفاء فوري أول ما يبدأ الشك
                        end
                    end
                end
            end
        end
    end
end

bind(RunService.Heartbeat, function(dt)
    pcall(engineStep, dt)
end)

---------------------------------------------------------------------
-- MAIN WINDOW
---------------------------------------------------------------------
local function paintOrb()
    if not UI.orbText then return end
    local now, n = os.clock(), 0
    for i = #recent, 1, -1 do
        if now - recent[i] > 8 then table.remove(recent, i) else n += 1 end
    end
    local state, txt, sub, col
    if not S.Master then state, txt, sub, col = "off", "متوقف", "الدرع معطّل", C.bad
    elseif n == 0 then state, txt, sub, col = "safe", "آمن", "لا توجد تهديدات", C.good
    elseif n < 3 then state, txt, sub, col = "alert", "تنبيه", "تم صد نشاط مشبوه", C.warn
    else state, txt, sub, col = "danger", "خطر", "هجوم! الدرع صامد", C.bad end
    if UI.orbSub then UI.orbSub.Text = sub end
    if UI.orbState == state then return end
    UI.orbState = state
    UI.orbText.Text = txt
    UI.orbText.TextColor3 = col
    tween(UI.coreStroke, 0.3, { Color = col })
    for _, f in ipairs(UI.glowLayers) do tween(f, 0.3, { BackgroundColor3 = col }) end
    if UI.coreScale then
        UI.coreScale.Scale = 1.25
        tween(UI.coreScale, 0.6, { Scale = 1 }, Enum.EasingStyle.Elastic)
    end
end

local function buildMain()
    local vp = (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or Vector2.new(900, 500)
    local W = math.min(600, vp.X - 16)
    local H = math.min(390, vp.Y - 16)
    UI.W, UI.H = W, H

    Root = new("Frame", {
        Name = "Root", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(W, H), BackgroundTransparency = 1, Visible = false, ZIndex = 10,
    }, gui)
    rootScale = new("UIScale", { Scale = 0.8 }, Root)

    UI.glows, UI.glowTr = {}, {}
    for i, ex in ipairs({ 10, 24, 42 }) do
        local g = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, ex, 1, ex),
            BackgroundColor3 = (i == 2) and C.accent2 or C.accent, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 1,
        }, Root)
        corner(g, 16 + ex / 2)
        UI.glows[i], UI.glowTr[i] = g, 0.82 + i * 0.03
        loop(g, 2.2 + i * 0.5, { Size = UDim2.new(1, ex + 16, 1, ex + 16) })
    end

    Main = new("CanvasGroup", {
        Name = "Main", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1),
        GroupTransparency = 1, BorderSizePixel = 0, ZIndex = 2,
    }, Root)
    corner(Main, 16)
    local bgGrad = new("UIGradient", { Color = ColorSequence.new(RGB(86, 74, 206), RGB(160, 92, 236)), Rotation = 45 }, Main)
    spin(bgGrad, 9)
    glowStroke(Main, 2.5, 80)

    -- aurora bands
    for i, cfg in ipairs({ { 0.25, C.accent2, -12 }, { 0.72, C.gold, 10 } }) do
        local band = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, cfg[1]), Size = UDim2.new(1.8, 0, 0, 120),
            Rotation = cfg[3], BackgroundColor3 = cfg[2], BackgroundTransparency = 0.82, BorderSizePixel = 0, ZIndex = 1,
        }, Main)
        new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NK(0, 1), NK(0.5, 0), NK(1, 1) }) }, band)
        loop(band, 4 + i * 1.5, { Position = UDim2.fromScale(0.5 + ((i == 1) and 0.06 or -0.06), cfg[1] + 0.08), Rotation = -cfg[3] })
    end

    -- rising sparkles
    for i = 1, 24 do
        task.spawn(function()
            task.wait(math.random() * 4)
            local sz = math.random(2, 5)
            local d = new("Frame", {
                Size = UDim2.fromOffset(sz, sz), BackgroundColor3 = (i % 3 == 0) and C.gold or ((i % 3 == 1) and Color3.new(1, 1, 1) or C.accent2),
                BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 1, Rotation = 45,
            }, Main)
            while Main.Parent and gui.Parent do
                local x = math.random()
                d.Position = UDim2.fromScale(x, 1.02)
                d.BackgroundTransparency = 0.25
                local t = math.random(60, 110) / 10
                tween(d, t, { Position = UDim2.fromScale(x + (math.random() - 0.5) * 0.1, -0.05), BackgroundTransparency = 1, Rotation = 225 }, Enum.EasingStyle.Linear)
                task.wait(t)
            end
        end)
    end

    ------------------------------------------------ effects used by open/close/detect
    local function shockwave(col, from, to, th, t)
        local f = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(from, from),
            BackgroundTransparency = 1, ZIndex = 20,
        }, Root)
        round(f)
        local st = stroke(f, col, th, 0)
        tween(f, t, { Size = UDim2.fromOffset(to, to) }, Enum.EasingStyle.Quad)
        tween(st, t, { Transparency = 1 })
        task.delay(t + 0.05, function() f:Destroy() end)
    end
    local function burst(n)
        for k = 1, n do
            local a = math.random() * 6.283
            local dist = math.random(140, 300)
            local sz = math.random(4, 9)
            local d = new("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(sz, sz), Rotation = 45,
                BackgroundColor3 = (k % 3 == 0) and C.gold or ((k % 3 == 1) and Color3.new(1, 1, 1) or C.accent2),
                BorderSizePixel = 0, ZIndex = 30,
            }, Root)
            tween(d, 0.9, { Position = UDim2.new(0.5, math.cos(a) * dist, 0.5, math.sin(a) * dist), BackgroundTransparency = 1, Rotation = 405 }, Enum.EasingStyle.Quad)
            task.delay(1, function() d:Destroy() end)
        end
    end
    UI.shockwave, UI.burst = shockwave, burst

    UI.pulse = function(col)
        if not isOpen or not Main then return end
        for i, g in ipairs(UI.glows) do
            g.BackgroundColor3 = col
            g.BackgroundTransparency = 0.4
            tween(g, 0.7, { BackgroundTransparency = UI.glowTr[i], BackgroundColor3 = (i == 2) and C.accent2 or C.accent })
        end
        task.spawn(function()
            for _ = 1, 6 do
                Main.Position = UDim2.fromOffset(math.random(-3, 3), math.random(-3, 3))
                task.wait(0.02)
            end
            Main.Position = UDim2.new()
        end)
    end

    ------------------------------------------------ header
    local header = new("Frame", { Size = UDim2.new(1, 0, 0, 50), BackgroundTransparency = 1, ZIndex = 5, ClipsDescendants = true }, Main)
    makeDraggable(header, Root)
    local line = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 6 }, header)
    new("UIGradient", {
        Color = ColorSequence.new({ KP(0, C.accent), KP(0.5, C.accent2), KP(1, C.gold) }),
        Transparency = NumberSequence.new({ NK(0, 1), NK(0.2, 0.1), NK(0.8, 0.1), NK(1, 1) }),
    }, line)

    local logo = new("Frame", { Position = UDim2.fromOffset(12, 9), Size = UDim2.fromOffset(32, 32), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 6 }, header)
    corner(logo, 9)
    new("UIGradient", { Color = ColorSequence.new(C.accent, C.accent2), Rotation = 45 }, logo)
    glowStroke(logo, 1.5, 200)
    lbl(logo, { Size = UDim2.fromScale(1, 1), Text = "Z", TextSize = 18, TextXAlignment = Enum.TextXAlignment.Center, Font = Enum.Font.GothamBlack, ZIndex = 7 })
    loop(logo, 1.2, { Rotation = 6 })

    -- ZXCV title: each letter bobs with its own gradient
    for i, ch in ipairs({ "Z", "X", "C", "V" }) do
        local l = lbl(header, {
            Position = UDim2.fromOffset(52 + (i - 1) * 15, 5), Size = UDim2.fromOffset(16, 22), Text = ch,
            Font = Enum.Font.GothamBlack, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6,
        })
        local g = new("UIGradient", { Color = ColorSequence.new({ KP(0, C.accent2), KP(0.5, Color3.new(1, 1, 1)), KP(1, C.gold) }) }, l)
        spin(g, 110)
        task.delay(i * 0.15, function()
            if l.Parent then loop(l, 0.7, { Position = UDim2.fromOffset(52 + (i - 1) * 15, 1) }) end
        end)
    end
    lbl(header, { Position = UDim2.fromOffset(52, 27), Size = UDim2.fromOffset(190, 16), Text = "النسخة الأسطورية  •  v6.0", Font = Enum.Font.GothamMedium, TextSize = 10, TextColor3 = C.gold, ZIndex = 6 })

    local pillF = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -82, 0.5, 0), Size = UDim2.fromOffset(112, 26), BackgroundColor3 = C.panel, ZIndex = 6 }, header)
    round(pillF)
    UI.pillStroke = stroke(pillF, C.good, 1.5, 0)
    UI.pillDot = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = C.good, BorderSizePixel = 0, ZIndex = 7 }, pillF)
    round(UI.pillDot)
    loop(UI.pillDot, 0.8, { BackgroundTransparency = 0.7, Size = UDim2.fromOffset(11, 11) })
    UI.pillText = lbl(pillF, { Position = UDim2.fromOffset(25, 0), Size = UDim2.new(1, -28, 1, 0), Text = "محمي", Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = C.good, ZIndex = 7 })
    UI.fps = lbl(header, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -202, 0.5, 0), Size = UDim2.fromOffset(60, 14), Text = "-- FPS", Font = Enum.Font.Code, TextSize = 10, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6 })

    local function hbtn(txt, xOff, col, fn)
        local b = new("TextButton", {
            AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, xOff, 0.5, 0), Size = UDim2.fromOffset(28, 28),
            BackgroundColor3 = C.panel2, Text = txt, Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = col,
            AutoButtonColor = false, ZIndex = 8,
        }, header)
        corner(b, 8)
        ripple(b)
        b.MouseEnter:Connect(function() tween(b, 0.15, { BackgroundColor3 = col, TextColor3 = C.bg }) end)
        b.MouseLeave:Connect(function() tween(b, 0.15, { BackgroundColor3 = C.panel2, TextColor3 = col }) end)
        b.MouseButton1Click:Connect(fn)
    end
    hbtn("X", -10, C.bad, function() askClose() end)
    hbtn("-", -44, C.gold, function() setOpen(false) end)

    task.spawn(function()
        while Main.Parent and gui.Parent do
            task.wait(3.5)
            if not Main.Parent then break end
            local sh = new("Frame", { Size = UDim2.new(0, 90, 1, 0), Position = UDim2.new(0, -100, 0, 0), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.75, BorderSizePixel = 0, ZIndex = 5 }, header)
            new("UIGradient", { Transparency = NumberSequence.new({ NK(0, 1), NK(0.5, 0), NK(1, 1) }) }, sh)
            tween(sh, 1.2, { Position = UDim2.new(1, 10, 0, 0) }, Enum.EasingStyle.Sine)
            task.delay(1.3, function() sh:Destroy() end)
        end
    end)

    ------------------------------------------------ sidebar + tabs
    local side = new("Frame", { Position = UDim2.fromOffset(0, 50), Size = UDim2.new(0, 132, 1, -50), BackgroundTransparency = 1, ZIndex = 4 }, Main)
    local TABS = { "الرئيسية", "الحمايات", "الضبط", "اللاعبون", "السجل", "معلومات" }
    local TAB_H, TAB_STEP = 34, 38
    UI.TABS, UI.TAB_STEP, UI.tabBtns = TABS, TAB_STEP, {}
    local holder = new("Frame", { Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 0, #TABS * TAB_STEP), BackgroundTransparency = 1, ZIndex = 5 }, side)
    local hl = new("Frame", { Size = UDim2.new(1, 0, 0, TAB_H), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.55, BorderSizePixel = 0, ZIndex = 5 }, holder)
    corner(hl, 10)
    new("UIGradient", { Color = ColorSequence.new(C.accent, C.accent2) }, hl)
    stroke(hl, C.accent2, 1, 0.2)
    local hlBar = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(3, 18), BackgroundColor3 = C.gold, BorderSizePixel = 0, ZIndex = 6 }, hl)
    round(hlBar)
    loop(hlBar, 0.7, { Size = UDim2.fromOffset(3, 26) })

    local content = new("Frame", { Position = UDim2.fromOffset(140, 58), Size = UDim2.new(1, -150, 1, -68), BackgroundTransparency = 1, ZIndex = 4 }, Main)
    local pages, bodies, tabBtns = {}, {}, UI.tabBtns
    local current

    local function makePage(name, scrolling)
        local pg = new("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 5 }, content)
        local body
        if scrolling then
            body = new("ScrollingFrame", {
                Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
                ScrollBarImageColor3 = C.gold, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 5,
            }, pg)
            new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, body)
        else
            body = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 5 }, pg)
        end
        pages[name] = pg
        bodies[name] = body
        return body
    end
    UI.cascadeCurrent = function() if current then cascade(bodies[current]) end end

    local function selectTab(name)
        if current == name then return end
        current = name
        for n, pg in pairs(pages) do if n ~= name then pg.Visible = false end end
        local pg = pages[name]
        pg.Position = UDim2.fromOffset(0, 22)
        pg.GroupTransparency = 1
        pg.Visible = true
        tween(pg, 0.5, { Position = UDim2.fromOffset(0, 0), GroupTransparency = 0 }, Enum.EasingStyle.Back)
        cascade(bodies[name])
        for i, t in ipairs(TABS) do
            local on = (t == name)
            tween(tabBtns[t], 0.25, { TextColor3 = on and C.text or C.dim })
            if on then tween(hl, 0.5, { Position = UDim2.fromOffset(0, (i - 1) * TAB_STEP) }, Enum.EasingStyle.Back) end
        end
    end

    for i, t in ipairs(TABS) do
        local b = new("TextButton", {
            Position = UDim2.fromOffset(0, (i - 1) * TAB_STEP), Size = UDim2.new(1, 0, 0, TAB_H), BackgroundTransparency = 1,
            Text = t, Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = C.dim,
            TextXAlignment = Enum.TextXAlignment.Left, AutoButtonColor = false, ZIndex = 7,
        }, holder)
        new("UIPadding", { PaddingLeft = UDim.new(0, 16) }, b)
        tabBtns[t] = b
        b.MouseButton1Click:Connect(function() selectTab(t) end)
        b.MouseEnter:Connect(function() if current ~= t then tween(b, 0.15, { TextColor3 = C.text }) end end)
        b.MouseLeave:Connect(function() if current ~= t then tween(b, 0.15, { TextColor3 = C.dim }) end end)
    end

    local sc = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -8), Size = UDim2.new(1, -16, 0, 62), BackgroundColor3 = C.panel, BackgroundTransparency = 0.1, ZIndex = 5 }, side)
    corner(sc, 10)
    stroke(sc, C.panel2, 1, 0)
    lbl(sc, { Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -20, 0, 14), Text = "التهديدات المحظورة", Font = Enum.Font.GothamBold, TextSize = 9, TextColor3 = C.dim, ZIndex = 6 })
    UI.sideBlocked = lbl(sc, { Position = UDim2.fromOffset(10, 16), Size = UDim2.new(1, -20, 0, 28), Text = "0", Font = Enum.Font.GothamBlack, TextSize = 22, TextColor3 = C.accent2, ZIndex = 6 })
    UI.sideUptime = lbl(sc, { Position = UDim2.fromOffset(10, 44), Size = UDim2.new(1, -20, 0, 14), Text = "مدة التشغيل 00:00", Font = Enum.Font.Code, TextSize = 9, TextColor3 = C.dim, ZIndex = 6 })

    ------------------------------------------------ shared widgets
    local function card(parent, pos, size)
        local f = new("Frame", { Position = pos, Size = size, BackgroundColor3 = C.panel, BackgroundTransparency = 0.1, BorderSizePixel = 0, ZIndex = 5 }, parent)
        corner(f, 12)
        stroke(f, C.panel2, 1, 0)
        return f
    end

    local function hover(frame, st)
        frame.MouseEnter:Connect(function() tween(st, 0.2, { Color = C.gold, Thickness = 2 }) end)
        frame.MouseLeave:Connect(function() tween(st, 0.2, { Color = C.panel2, Thickness = 1 }) end)
    end

    ------------------------------------------------ DASHBOARD
    local dash = makePage("الرئيسية", false)

    local oc = card(dash, UDim2.fromOffset(0, 0), UDim2.new(0.5, -3, 0, 150))
    lbl(oc, { Position = UDim2.fromOffset(12, 7), Size = UDim2.new(1, -24, 0, 14), Text = "حالة الدرع", Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = C.dim, ZIndex = 6 })
    local orbHolder, glowLayers = orb(oc, C.good, 130, UDim2.new(0.5, 0, 0.5, -4), 7, 0.9, 5)
    UI.glowLayers = glowLayers
    loop(orbHolder, 1.4, { Size = UDim2.fromOffset(150, 150) })
    local r1 = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -4), Size = UDim2.fromOffset(96, 96), BackgroundTransparency = 1, ZIndex = 6 }, oc)
    round(r1); glowStroke(r1, 3, 170); spin(r1, 40)
    local r2 = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -4), Size = UDim2.fromOffset(78, 78), BackgroundTransparency = 1, ZIndex = 6 }, oc)
    round(r2); glowStroke(r2, 1.5, -240)
    local coreF = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -4), Size = UDim2.fromOffset(60, 60), BackgroundColor3 = C.bg, ZIndex = 7 }, oc)
    round(coreF)
    UI.coreStroke = stroke(coreF, C.good, 2.5, 0)
    UI.coreScale = new("UIScale", { Scale = 1 }, coreF)
    loop(coreF, 1.1, { Size = UDim2.fromOffset(66, 66) })
    UI.orbText = lbl(coreF, { Size = UDim2.fromScale(1, 1), Text = "آمن", Font = Enum.Font.GothamBlack, TextSize = 13, TextColor3 = C.good, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 8 })
    UI.orbSub = lbl(oc, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -5), Size = UDim2.new(1, -16, 0, 16), Text = "لا توجد تهديدات", TextSize = 10, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 })

    local rc = card(dash, UDim2.new(0.5, 3, 0, 0), UDim2.new(0.5, -3, 0, 150))
    lbl(rc, { Position = UDim2.fromOffset(12, 7), Size = UDim2.new(1, -24, 0, 14), Text = "رادار التهديدات", Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = C.dim, ZIndex = 6 })
    local RADIUS = 56
    UI.RADIUS = RADIUS
    local rad = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 8), Size = UDim2.fromOffset(RADIUS * 2, RADIUS * 2), BackgroundColor3 = RGB(46, 66, 150), ZIndex = 6 }, rc)
    round(rad); stroke(rad, C.accent2, 1.5, 0)
    for _, sz in ipairs({ 0.66, 0.33 }) do
        local rr = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(sz, sz), BackgroundTransparency = 1, ZIndex = 7 }, rad)
        round(rr); stroke(rr, C.accent2, 1, 0.55)
    end
    new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = C.accent2, BackgroundTransparency = 0.6, BorderSizePixel = 0, ZIndex = 7 }, rad)
    new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = C.accent2, BackgroundTransparency = 0.6, BorderSizePixel = 0, ZIndex = 7 }, rad)
    local sweep = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 2, 1, 0), BackgroundColor3 = C.good, BackgroundTransparency = 0.1, BorderSizePixel = 0, ZIndex = 8 }, rad)
    spin(sweep, 140)
    local me = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(7, 7), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 10 }, rad)
    round(me)
    -- radar ping rings
    task.spawn(function()
        while rad.Parent and gui.Parent do
            local pr = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(6, 6), BackgroundTransparency = 1, ZIndex = 9 }, rad)
            round(pr)
            local ps = stroke(pr, C.good, 1.5, 0.2)
            tween(pr, 1.8, { Size = UDim2.fromOffset(RADIUS * 2 - 4, RADIUS * 2 - 4) }, Enum.EasingStyle.Quad)
            tween(ps, 1.8, { Transparency = 1 })
            task.delay(1.9, function() pr:Destroy() end)
            task.wait(1.7)
        end
    end)
    UI.radarDots = {}
    UI.makeDot = function(p)
        local d = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(6, 6), BackgroundColor3 = C.accent2, ZIndex = 9, Visible = false }, rad)
        round(d)
        UI.radarDots[p] = d
        return d
    end

    local row = new("Frame", { Position = UDim2.fromOffset(0, 156), Size = UDim2.new(1, 0, 0, 58), BackgroundTransparency = 1, ZIndex = 5 }, dash)
    new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, row)
    local function stat(order, name, col)
        local c = card(row, UDim2.new(), UDim2.new(0.25, -4.5, 1, 0))
        c.LayoutOrder = order
        lbl(c, { Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -16, 0, 14), Text = name, Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = C.dim, ZIndex = 6 })
        return lbl(c, { Position = UDim2.fromOffset(10, 22), Size = UDim2.new(1, -16, 0, 30), Text = "0", Font = Enum.Font.GothamBlack, TextSize = 19, TextColor3 = col, ZIndex = 6 })
    end
    UI.sBlocked = stat(1, "المحظور", C.accent2)
    UI.sUptime  = stat(2, "مدة التشغيل", C.gold)
    UI.sFps     = stat(3, "الإطارات", C.good)
    UI.sNear    = stat(4, "القريبون", C.accent)

    local mb = new("TextButton", {
        Position = UDim2.fromOffset(0, 220), Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = Color3.new(1, 1, 1),
        Text = "", AutoButtonColor = false, ZIndex = 6,
    }, dash)
    corner(mb, 12)
    ripple(mb)
    UI.masterGrad = new("UIGradient", { Color = ColorSequence.new(C.accent, C.accent2) }, mb)
    UI.masterText = lbl(mb, { Size = UDim2.fromScale(1, 1), Text = "", Font = Enum.Font.GothamBlack, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 7 })
    new("UIStroke", { Color = RGB(40, 20, 110), Thickness = 1.2, Transparency = 0.4 }, UI.masterText)
    mb.MouseEnter:Connect(function() tween(mb, 0.15, { BackgroundTransparency = 0.2 }) end)
    mb.MouseLeave:Connect(function() tween(mb, 0.15, { BackgroundTransparency = 0 }) end)
    mb.MouseButton1Click:Connect(function() S.Master = not S.Master; refreshStatus() end)

    -- panic / emergency button (also key P)
    local function panic()
        S.Master = true
        for _, k in ipairs({ "AntiFling", "AntiFlinger", "AntiCollide", "AntiAttach", "AntiBodyMover", "AntiBang", "AntiVoid" }) do S[k] = true end
        if hrp and hrp.Parent then
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
            if lastSafe then hrp.CFrame = lastSafe + Vector3.new(0, 3, 0) end
        end
        for _, f in pairs(UI.renderers) do pcall(f, true) end
        refreshStatus(true)
        notify("وضع الطوارئ", "تم تفعيل الحمايات الأساسية وإرجاعك لآخر مكان آمن", C.warn)
        if isOpen then
            UI.pulse(C.warn)
            UI.shockwave(C.warn, 40, UI.W * 1.5, 5, 0.7)
            UI.burst(14)
        end
    end
    local pb = new("TextButton", {
        Position = UDim2.fromOffset(0, 266), Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = C.warn,
        Text = "وضع الطوارئ  •  زر P", Font = Enum.Font.GothamBlack, TextSize = 13, TextColor3 = RGB(60, 30, 130),
        AutoButtonColor = false, ZIndex = 6,
    }, dash)
    corner(pb, 12)
    ripple(pb)
    pb.MouseEnter:Connect(function() tween(pb, 0.15, { BackgroundTransparency = 0.25 }) end)
    pb.MouseLeave:Connect(function() tween(pb, 0.15, { BackgroundTransparency = 0 }) end)
    pb.MouseButton1Click:Connect(panic)
    bind(UserInputService.InputBegan, function(i, gpe)
        if not gpe and i.KeyCode == Enum.KeyCode.P then panic() end
    end)

    ------------------------------------------------ PROTECTIONS
    local prot = makePage("الحمايات", true)
    local MODS = {
        { "Master", "الدرع الرئيسي", "تشغيل / إيقاف كل الحمايات", "M", nil },
        { "AntiFling", "مضاد القذف", "يحد سرعتك حسب WalkSpeed، يوقف القذفة قبل الفيزياء، يرجعك لمكان قديم نظيف ويحدد المهاجم", "F", "Anti-Fling" },
        { "AntiFlinger", "مضاد القاذفين", "يكشف السرعة والدوران والاندفاع نحوك، يخفي المهاجم ويحظره للجلسة إذا كرر", "FL", "Anti-Flinger" },
        { "AntiCollide", "مضاد التصادم", "أجزاء الآخرين بلا تصادم وبلا كتلة، وأي حركة عنيفة منهم تُصفّر", "C", nil },
        { "AntiBang", "مضاد المضايقة", "يكشف الاهتزاز والالتصاق والقرب الطويل، يهرب أبعد كل مرة ويتذكر المضايق", "B", "Anti-Bang" },
        { "AntiAttach", "مضاد الالتصاق", "يقطع الوصلات التي تربطك باللاعبين", "A", "Anti-Attach" },
        { "AntiBodyMover", "مضاد المحركات", "يحذف محركات القوة المفروضة عليك", "BM", "Anti-BodyMover" },
        { "AntiTrip", "مضاد السقوط", "يمنع السقوط والترنح الإجباري", "T", nil },
        { "AntiSit", "مضاد الجلوس", "يلغي الجلوس الإجباري بدون مقعد", "S", "Anti-Sit" },
        { "AntiVoid", "مضاد الهاوية", "يرجعك قبل السقوط للفراغ", "V", "Anti-Void" },
        { "AntiAnchor", "مضاد التجميد", "يفك تثبيت شخصيتك إذا تجمدت", "AN", "Anti-Anchor" },
        { "AntiFreeze", "مضاد الشلل", "يرجع سرعتك ويلغي الشلل", "FZ", "Anti-Freeze" },
        { "AntiCamera", "مضاد خطف الكاميرا", "يرجع كاميرتك إذا أحد خطفها (يعطل المشاهدة)", "CM", "Anti-Camera" },
        { "AntiTeleport", "مضاد النقل", "يعيد النقل المفاجئ (قد يؤثر على لعبتك)", "TP", "Anti-Teleport" },
    }
    for i, m in ipairs(MODS) do
        local key, name, desc, icon, tag = m[1], m[2], m[3], m[4], m[5]
        local r = new("Frame", { Size = UDim2.new(1, -6, 0, 58), BackgroundColor3 = C.panel, BackgroundTransparency = 0.1, LayoutOrder = i, BorderSizePixel = 0, ZIndex = 6 }, prot)
        corner(r, 12)
        local st = stroke(r, C.panel2, 1, 0)
        hover(r, st)
        local ib = new("Frame", { Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(38, 38), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 7 }, r)
        corner(ib, 10)
        local ig = new("UIGradient", { Color = ColorSequence.new(RGB(150, 100, 240), RGB(30, 190, 230)), Rotation = 45 }, ib)
        spin(ig, 40)
        lbl(ib, { Size = UDim2.fromScale(1, 1), Text = icon, TextSize = (#icon > 1) and 12 or 16, Font = Enum.Font.GothamBlack, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 8 })
        lbl(r, { Position = UDim2.fromOffset(58, 7), Size = UDim2.new(1, -170, 0, 20), Text = name, Font = Enum.Font.GothamBold, TextSize = 13, ZIndex = 7 })
        lbl(r, { Position = UDim2.fromOffset(58, 28), Size = UDim2.new(1, -140, 0, 26), Text = desc, TextSize = 10, TextColor3 = C.dim, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 7 })
        if tag then
            UI.modLabels[tag] = lbl(r, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -66, 0.5, 0), Size = UDim2.fromOffset(40, 16), Text = "×0", Font = Enum.Font.Code, TextSize = 11, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 7 })
        end
        local sw = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(44, 24), BackgroundColor3 = C.off, ZIndex = 7 }, r)
        round(sw)
        local knob = new("Frame", { Size = UDim2.fromOffset(18, 18), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 8 }, sw)
        round(knob)
        local function render(anim)
            local on = S[key]
            local t = anim and 0.3 or 0
            tween(sw, t, { BackgroundColor3 = on and C.good or C.off })
            tween(knob, t, { Position = on and UDim2.fromOffset(23, 3) or UDim2.fromOffset(3, 3) }, Enum.EasingStyle.Back)
            if anim then
                knob.Size = UDim2.fromOffset(26, 18)
                tween(knob, 0.35, { Size = UDim2.fromOffset(18, 18) }, Enum.EasingStyle.Elastic)
            end
        end
        render(false)
        UI.renderers[key] = render
        local hit = new("TextButton", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "", ZIndex = 9 }, r)
        ripple(hit)
        hit.MouseButton1Click:Connect(function()
            S[key] = not S[key]
            render(true)
            if key == "Master" then refreshStatus() elseif key == "AntiTrip" then applyTrip() end
        end)
    end

    ------------------------------------------------ TUNING
    local tune = makePage("الضبط", true)
    local PRESETS = {
        { "مرن",     C.good,   { FlingVel = 200, SpinVel = 90, FlingerVel = 260, BangTime = 3.0, BangDist = 3,   Escape = 12, TpDist = 120 } },
        { "متوازن",  C.accent, { FlingVel = 120, SpinVel = 50, FlingerVel = 150, BangTime = 1.5, BangDist = 3.5, Escape = 16, TpDist = 80 } },
        { "صارم",    C.warn,   { FlingVel = 90,  SpinVel = 40, FlingerVel = 110, BangTime = 1.0, BangDist = 4.5, Escape = 20, TpDist = 60 } },
        { "أسطوري",  C.bad,    { FlingVel = 70,  SpinVel = 30, FlingerVel = 80,  BangTime = 0.6, BangDist = 5,   Escape = 24, TpDist = 50 } },
    }
    local prow = new("Frame", { Size = UDim2.new(1, -6, 0, 38), BackgroundTransparency = 1, LayoutOrder = 0, ZIndex = 6 }, tune)
    new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, prow)
    for i, p in ipairs(PRESETS) do
        local b = new("TextButton", {
            Size = UDim2.new(1 / #PRESETS, -5, 1, 0), BackgroundColor3 = p[2], Text = p[1], Font = Enum.Font.GothamBold, TextSize = 13,
            TextColor3 = RGB(40, 24, 110), AutoButtonColor = false, LayoutOrder = i, ZIndex = 7,
        }, prow)
        corner(b, 10)
        ripple(b)
        b.MouseEnter:Connect(function() tween(b, 0.15, { BackgroundTransparency = 0.25 }) end)
        b.MouseLeave:Connect(function() tween(b, 0.15, { BackgroundTransparency = 0 }) end)
        b.MouseButton1Click:Connect(function()
            for k, v in pairs(p[3]) do if UI.sliders[k] then UI.sliders[k](v) end end
            notify("تم تطبيق الإعداد", "الوضع: " .. p[1], p[2])
        end)
    end

    local function slider(order, name, key, min, max, step, fmt)
        local r = new("Frame", { Size = UDim2.new(1, -6, 0, 56), BackgroundColor3 = C.panel, BackgroundTransparency = 0.1, LayoutOrder = order, BorderSizePixel = 0, ZIndex = 6 }, tune)
        corner(r, 12)
        local st = stroke(r, C.panel2, 1, 0)
        hover(r, st)
        lbl(r, { Position = UDim2.fromOffset(14, 6), Size = UDim2.new(1, -120, 0, 20), Text = name, Font = Enum.Font.GothamBold, TextSize = 12, ZIndex = 7 })
        local val = lbl(r, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 6), Size = UDim2.fromOffset(100, 20), Text = "", Font = Enum.Font.Code, TextSize = 12, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 7 })
        local track = new("Frame", { Position = UDim2.new(0, 14, 0, 38), Size = UDim2.new(1, -28, 0, 6), BackgroundColor3 = C.off, BorderSizePixel = 0, ZIndex = 7 }, r)
        round(track)
        local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 8 }, track)
        round(fill)
        new("UIGradient", { Color = ColorSequence.new(C.accent, C.accent2) }, fill)
        local knob = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 9 }, track)
        round(knob); stroke(knob, C.gold, 2.5, 0)
        local function setV(v)
            v = math.clamp(math.floor(v / step + 0.5) * step, min, max)
            T[key] = v
            local a = (v - min) / (max - min)
            fill.Size = UDim2.fromScale(a, 1)
            knob.Position = UDim2.fromScale(a, 0.5)
            val.Text = string.format(fmt, v)
        end
        setV(T[key])
        UI.sliders[key] = setV

        local hit = new("TextButton", { Position = UDim2.new(0, 8, 0, 26), Size = UDim2.new(1, -16, 0, 30), BackgroundTransparency = 1, Text = "", ZIndex = 10 }, r)
        local dragging = false
        local function fromX(x)
            local a = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
            setV(min + (max - min) * a)
        end
        hit.InputBegan:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                tune.ScrollingEnabled = false
                tween(knob, 0.15, { Size = UDim2.fromOffset(22, 22) }, Enum.EasingStyle.Back)
                fromX(i.Position.X)
            end
        end)
        bind(UserInputService.InputChanged, function(i)
            if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
                fromX(i.Position.X)
            end
        end)
        bind(UserInputService.InputEnded, function(i)
            if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
                dragging = false
                tune.ScrollingEnabled = true
                tween(knob, 0.2, { Size = UDim2.fromOffset(16, 16) }, Enum.EasingStyle.Back)
            end
        end)
    end
    slider(1, "حد سرعة القذف (أقل = أصرم)", "FlingVel", 40, 400, 5, "%d وحدة/ث")
    slider(2, "حد الدوران", "SpinVel", 10, 200, 5, "%d")
    slider(3, "حد كشف القاذف (سرعة لاعب آخر)", "FlingerVel", 40, 400, 5, "%d وحدة/ث")
    slider(4, "زمن كشف المضايقة", "BangTime", 0.3, 8, 0.1, "%.1f ث")
    slider(5, "مسافة كشف المضايقة", "BangDist", 2, 8, 0.5, "%.1f وحدة")
    slider(6, "مسافة الهروب", "Escape", 5, 60, 1, "%d وحدة")
    slider(7, "حد النقل المفاجئ", "TpDist", 20, 300, 5, "%d وحدة")

    ------------------------------------------------ PLAYERS
    local plPage = makePage("اللاعبون", true)
    local rowsOf = {}
    local function addPlayerRow(p)
        if p == LP or rowsOf[p] then return end
        local r = new("Frame", { Size = UDim2.new(1, -6, 0, 46), BackgroundColor3 = C.panel, BackgroundTransparency = 0.1, BorderSizePixel = 0, ZIndex = 6 }, plPage)
        corner(r, 12)
        local st = stroke(r, C.panel2, 1, 0)
        hover(r, st)
        lbl(r, { Position = UDim2.fromOffset(12, 4), Size = UDim2.new(1, -110, 0, 20), Text = p.DisplayName, Font = Enum.Font.GothamBold, TextSize = 12, ZIndex = 7 })
        local ds = lbl(r, { Position = UDim2.fromOffset(12, 24), Size = UDim2.new(1, -110, 0, 16), Text = "--", Font = Enum.Font.Code, TextSize = 10, TextColor3 = C.dim, ZIndex = 7 })
        local b = new("TextButton", {
            AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(84, 30), BackgroundColor3 = C.accent,
            Text = "إخفاء", Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = RGB(40, 24, 110), AutoButtonColor = false, ZIndex = 8,
        }, r)
        corner(b, 9)
        ripple(b)
        b.MouseButton1Click:Connect(function()
            if ghostUntil[p] == math.huge then ghostUntil[p] = nil else ghostUntil[p] = math.huge end
        end)
        rowsOf[p] = { r = r, ds = ds, b = b }
    end
    for _, p in ipairs(Players:GetPlayers()) do addPlayerRow(p) end
    bind(Players.PlayerAdded, addPlayerRow)
    bind(Players.PlayerRemoving, function(p)
        local o = rowsOf[p]
        if o then o.r:Destroy(); rowsOf[p] = nil end
    end)
    task.spawn(function()
        while gui.Parent do
            task.wait(0.5)
            for p, o in pairs(rowsOf) do
                local rr = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
                local d = (rr and hrp and hrp.Parent) and math.floor((rr.Position - hrp.Position).Magnitude) or nil
                local manual = ghostUntil[p] == math.huge
                local hidden = ghostUntil[p] and ghostUntil[p] > os.clock()
                o.ds.Text = (d and (d .. " وحدة") or "غير متاح") .. (hidden and (manual and "  •  مخفي يدويًا" or "  •  مخفي تلقائيًا") or "")
                o.ds.TextColor3 = hidden and C.warn or C.dim
                o.b.Text = manual and "إظهار" or "إخفاء"
                o.b.BackgroundColor3 = manual and C.good or C.accent
            end
        end
    end)

    ------------------------------------------------ LOGS
    local logsPage = makePage("السجل", false)
    local clr = new("TextButton", {
        Size = UDim2.new(1, -6, 0, 30), BackgroundColor3 = C.bad, Text = "مسح السجل", Font = Enum.Font.GothamBold, TextSize = 12,
        TextColor3 = Color3.new(1, 1, 1), AutoButtonColor = false, ZIndex = 6,
    }, logsPage)
    corner(clr, 9)
    ripple(clr)
    clr.MouseEnter:Connect(function() tween(clr, 0.15, { BackgroundTransparency = 0.25 }) end)
    clr.MouseLeave:Connect(function() tween(clr, 0.15, { BackgroundTransparency = 0 }) end)
    local logScroll = new("ScrollingFrame", {
        Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 1, -36), BackgroundTransparency = 1, BorderSizePixel = 0,
        ScrollBarThickness = 3, ScrollBarImageColor3 = C.gold, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 5,
    }, logsPage)
    new("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, logScroll)
    UI.logs = logScroll
    clr.MouseButton1Click:Connect(function()
        for _, c in ipairs(logScroll:GetChildren()) do
            if c:IsA("Frame") then c:Destroy() end
        end
        notify("السجل", "تم مسح السجل", C.warn)
    end)

    ------------------------------------------------ INFO
    local info = makePage("معلومات", true)
    local clip = setclipboard or toclipboard or (Clipboard and Clipboard.set)

    local pc = new("Frame", { Size = UDim2.new(1, -6, 0, 168), BackgroundColor3 = C.panel, BackgroundTransparency = 0.08, LayoutOrder = 1, BorderSizePixel = 0, ZIndex = 6 }, info)
    corner(pc, 14)
    glowStroke(pc, 2, 100)
    local pcOrb = orb(pc, C.gold, 150, UDim2.new(0.5, 0, 0, 56), 6, 0.92, 6)
    loop(pcOrb, 1.6, { Size = UDim2.fromOffset(176, 176) })
    local ringAv = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(100, 100), BackgroundTransparency = 1, ZIndex = 7 }, pc)
    round(ringAv); glowStroke(ringAv, 3.5, 200); spin(ringAv, 30)
    local avBig = new("ImageLabel", {
        AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14), Size = UDim2.fromOffset(88, 88),
        BackgroundColor3 = C.panel2, BorderSizePixel = 0, Image = "", ZIndex = 8,
    }, pc)
    round(avBig)
    bindAvatar(avBig)
    lbl(pc, { Position = UDim2.fromOffset(0, 110), Size = UDim2.new(1, 0, 0, 24), Text = ROBLOX_USER, Font = Enum.Font.GothamBlack, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 8 })
    lbl(pc, { Position = UDim2.fromOffset(0, 136), Size = UDim2.new(1, 0, 0, 20), Text = "صاحب السكربت  •  حساب روبلوكس", TextSize = 11, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 8 })

    local function accountRow(order, code, grad, title, user)
        local r = new("Frame", { Size = UDim2.new(1, -6, 0, 56), BackgroundColor3 = C.panel, BackgroundTransparency = 0.1, LayoutOrder = order, BorderSizePixel = 0, ZIndex = 6 }, info)
        corner(r, 12)
        local st = stroke(r, C.panel2, 1, 0)
        hover(r, st)
        local ib = new("Frame", { Position = UDim2.fromOffset(10, 9), Size = UDim2.fromOffset(38, 38), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 7 }, r)
        corner(ib, 10)
        new("UIGradient", { Color = grad, Rotation = 45 }, ib)
        lbl(ib, { Size = UDim2.fromScale(1, 1), Text = code, TextSize = 13, Font = Enum.Font.GothamBlack, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 8 })
        lbl(r, { Position = UDim2.fromOffset(58, 6), Size = UDim2.new(1, -150, 0, 18), Text = title, TextSize = 11, TextColor3 = C.dim, ZIndex = 7 })
        lbl(r, { Position = UDim2.fromOffset(58, 24), Size = UDim2.new(1, -150, 0, 24), Text = user, Font = Enum.Font.GothamBlack, TextSize = 16, ZIndex = 7 })
        local cb = new("TextButton", {
            AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(66, 30), BackgroundColor3 = C.gold,
            Text = "نسخ", Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = RGB(60, 30, 130), AutoButtonColor = false, ZIndex = 8,
        }, r)
        corner(cb, 9)
        ripple(cb)
        cb.MouseEnter:Connect(function() tween(cb, 0.15, { BackgroundTransparency = 0.25 }) end)
        cb.MouseLeave:Connect(function() tween(cb, 0.15, { BackgroundTransparency = 0 }) end)
        cb.MouseButton1Click:Connect(function()
            local ok = clip and pcall(clip, user)
            notify(ok and "تم النسخ" or "الحساب", ok and user or ("الحساب: " .. user), C.good)
        end)
    end
    accountRow(2, "TT", ColorSequence.new(RGB(255, 70, 140), RGB(40, 220, 255)), "حساب تيك توك", TIKTOK_USER)
    accountRow(3, "RB", ColorSequence.new(RGB(255, 120, 90), RGB(255, 80, 150)), "حساب روبلوكس", ROBLOX_USER)

    local function infoCard(order, head, body)
        local f = new("Frame", { Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C.panel, BackgroundTransparency = 0.1, LayoutOrder = order, BorderSizePixel = 0, ZIndex = 6 }, info)
        corner(f, 12)
        stroke(f, C.panel2, 1, 0)
        new("UIPadding", { PaddingTop = UDim.new(0, 9), PaddingBottom = UDim.new(0, 9), PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, f)
        new("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, f)
        lbl(f, { Size = UDim2.new(1, 0, 0, 20), Text = head, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = C.gold, LayoutOrder = 1, ZIndex = 7 })
        lbl(f, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = body, TextSize = 11, TextColor3 = C.dim, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 2, ZIndex = 7 })
    end
    infoCard(4, "عن السكربت", "ZXCV v6.0 — النسخة الأسطورية.\nافتح أو أخفِ القائمة بزر RightShift أو بزر Z العائم.")
    infoCard(5, "كيف يعمل", "كل شيء يعمل على جهازك أنت فقط: يوقف الحركات العنيفة قبل الفيزياء، ويقطع الوصلات الغريبة، ويلغي تصادم اللاعبين، ويخفي القاذف والمضايق.")
    infoCard(6, "جديد في v6.0", "طبقات حماية جديدة: عزل فيزياء اللاعبين (بلا تصادم وبلا كتلة)، حارس حركة يتكيف مع سرعتك ويفحص 3 مرات كل إطار، رجوع لموقع نظيف مع تثبيت الحركة، تحديد المهاجم وحظره، ومضاد مضايقة متعدد الإشارات يهرب أبعد كل مرة. الإعداد الافتراضي: أسطوري.")
    infoCard(7, "آمن بالتصميم", "لا يرسل Remotes ولا يعمل Hooks ولا يزوّر شيئًا. الأشياء التي يتحكم بها السيرفر بالكامل لا يمكن منعها من جهازك.")
    infoCard(8, "نصيحة", "إذا أثّر الدرع على ميزات اللعبة (قواذف، نقل، مشاهدة)، اختر وضع \"مرن\" أو أطفئ الخيار المناسب.")

    selectTab("الرئيسية")
end

---------------------------------------------------------------------
-- Status / window control / confirm dialog / floating button
---------------------------------------------------------------------
local OK_GRAD = ColorSequence.new(RGB(30, 190, 130), RGB(44, 220, 255))
local OFF_GRAD = ColorSequence.new(RGB(235, 62, 104), RGB(255, 140, 90))

refreshStatus = function(silent)
    if not UI.pillText then return end
    local on = S.Master
    local col = on and C.good or C.bad
    UI.pillText.Text = on and "محمي" or "معطّل"
    tween(UI.pillText, 0.3, { TextColor3 = col })
    tween(UI.pillStroke, 0.3, { Color = col })
    tween(UI.pillDot, 0.3, { BackgroundColor3 = col })
    UI.masterText.Text = on and "الدرع يعمل  •  اضغط للإيقاف" or "الدرع متوقف  •  اضغط للتشغيل"
    UI.masterGrad.Color = on and OK_GRAD or OFF_GRAD
    if UI.renderers.Master then UI.renderers.Master(true) end
    applyTrip()
    UI.orbState = nil
    paintOrb()
    if not silent then
        notify(on and "الدرع يعمل" or "الدرع متوقف", on and "كل الحمايات المفعّلة تعمل الآن." or "أنت لست محميًا الآن!", col)
        if UI.pulse then UI.pulse(col) end
        if isOpen and UI.shockwave then UI.shockwave(col, 40, UI.W * 1.3, 4, 0.6) end
    end
end

setOpen = function(v)
    if not Root or v == isOpen then return end
    isOpen = v
    if v then
        Root.Visible = true
        rootScale.Scale = 0.45
        Root.Rotation = -5
        tween(rootScale, 0.7, { Scale = 1 }, Enum.EasingStyle.Back)
        tween(Root, 0.7, { Rotation = 0 }, Enum.EasingStyle.Back)
        tween(Main, 0.4, { GroupTransparency = 0 })
        for i, g in ipairs(UI.glows) do tween(g, 0.7, { BackgroundTransparency = UI.glowTr[i] }) end
        UI.shockwave(C.accent2, 40, UI.W * 1.5, 4, 0.8)
        task.delay(0.12, function() if isOpen then UI.shockwave(C.gold, 40, UI.W * 1.3, 3, 0.8) end end)
        UI.burst(18)
        for i, t in ipairs(UI.TABS) do
            local b = UI.tabBtns[t]
            b.Position = UDim2.fromOffset(-26, (i - 1) * UI.TAB_STEP)
            b.TextTransparency = 1
            task.delay(0.15 + i * 0.06, function()
                tween(b, 0.45, { Position = UDim2.fromOffset(0, (i - 1) * UI.TAB_STEP), TextTransparency = 0 }, Enum.EasingStyle.Back)
            end)
        end
        if UI.cascadeCurrent then UI.cascadeCurrent() end
    else
        tween(rootScale, 0.35, { Scale = 0.6 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
        tween(Root, 0.35, { Rotation = 5 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
        tween(Main, 0.3, { GroupTransparency = 1 })
        for _, g in ipairs(UI.glows) do tween(g, 0.25, { BackgroundTransparency = 1 }) end
        task.delay(0.38, function() if not isOpen and Root then Root.Visible = false; Root.Rotation = 0 end end)
    end
end

local function unload()
    pcall(function()
        for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
        for _, set in pairs(partsOf) do
            for part in pairs(set) do pcall(function() part.LocalTransparencyModifier = 0 end) end
        end
        for p in pairs(ghosted) do
            local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
            if h then pcall(function() h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer end) end
        end
        if hum and hum.Parent then
            pcall(function()
                hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
                hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
            end)
        end
        gui:Destroy()
    end)
    env.__ZXCVUnload = nil
end
env.__ZXCVUnload = unload

askClose = function()
    if UI.confirm then return end
    local dim = new("TextButton", {
        Name = "ConfirmDim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = RGB(30, 20, 80), BackgroundTransparency = 1,
        Text = "", AutoButtonColor = false, ZIndex = 300,
    }, gui)
    UI.confirm = dim
    tween(dim, 0.3, { BackgroundTransparency = 0.55 })

    local box = new("CanvasGroup", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(310, 156),
        BackgroundColor3 = Color3.new(1, 1, 1), GroupTransparency = 1, BorderSizePixel = 0, ZIndex = 301,
    }, dim)
    corner(box, 16)
    glowStroke(box, 2.5, 120)
    local bs = new("UIScale", { Scale = 0.6 }, box)
    new("UIGradient", { Color = ColorSequence.new(RGB(96, 84, 214), RGB(168, 98, 240)), Rotation = 60 }, box)

    lbl(box, { Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, 0, 0, 28), Text = "إغلاق ZXCV؟", Font = Enum.Font.GothamBlack, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 302 })
    lbl(box, { Position = UDim2.fromOffset(16, 50), Size = UDim2.new(1, -32, 0, 36), Text = "ستتوقف الحماية وتُحذف الواجهة بالكامل.", TextSize = 12, TextColor3 = C.dim, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 302 })

    local function dlgBtn(text, col, xScale, xOff, tcol, fn)
        local b = new("TextButton", {
            Position = UDim2.new(xScale, xOff, 1, -16), AnchorPoint = Vector2.new(0, 1), Size = UDim2.new(0.5, -22, 0, 40),
            BackgroundColor3 = col, Text = text, Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = tcol or Color3.new(1, 1, 1),
            AutoButtonColor = false, ZIndex = 303,
        }, box)
        corner(b, 10)
        ripple(b)
        b.MouseEnter:Connect(function() tween(b, 0.15, { BackgroundTransparency = 0.25 }) end)
        b.MouseLeave:Connect(function() tween(b, 0.15, { BackgroundTransparency = 0 }) end)
        b.MouseButton1Click:Connect(fn)
    end

    local function dismiss(after)
        tween(bs, 0.25, { Scale = 0.7 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
        tween(box, 0.25, { GroupTransparency = 1 })
        tween(dim, 0.25, { BackgroundTransparency = 1 })
        task.delay(0.28, function()
            if dim.Parent then dim:Destroy() end
            UI.confirm = nil
            if after then after() end
        end)
    end

    dlgBtn("إغلاق", C.bad, 0, 16, nil, function()
        dismiss(function()
            setOpen(false)
            if UI.float then
                tween(UI.floatScale, 0.4, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
            end
            task.delay(0.5, unload)
        end)
    end)
    dlgBtn("لا", C.gold, 0.5, 6, RGB(60, 30, 130), function() dismiss() end)

    tween(box, 0.3, { GroupTransparency = 0 })
    tween(bs, 0.5, { Scale = 1 }, Enum.EasingStyle.Back)
end

local function buildFloat()
    local f = new("TextButton", {
        Name = "Float", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 38, 0.5, 0), Size = UDim2.fromOffset(52, 52),
        BackgroundColor3 = Color3.new(1, 1, 1), Text = "", AutoButtonColor = false, ZIndex = 40, Visible = false,
    }, gui)
    round(f)
    new("UIGradient", { Color = ColorSequence.new(C.accent, C.accent2), Rotation = 45 }, f)
    glowStroke(f, 2.5, 160)
    UI.float = f
    UI.floatScale = new("UIScale", { Scale = 0 }, f)
    lbl(f, { Size = UDim2.fromScale(1, 1), Text = "Z", TextSize = 24, Font = Enum.Font.GothamBlack, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 41 })

    -- orbiting spark
    local orbit = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(64, 64), BackgroundTransparency = 1, ZIndex = 42 }, f)
    local dot = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = C.gold, BorderSizePixel = 0, ZIndex = 43 }, orbit)
    round(dot)
    stroke(dot, Color3.new(1, 1, 1), 1.5, 0.1)
    spin(orbit, 200)

    task.spawn(function()
        while f.Parent and gui.Parent do
            local ring = new("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(52, 52),
                BackgroundTransparency = 1, ZIndex = 39,
            }, f)
            round(ring)
            local rs = stroke(ring, C.gold, 2.5, 0.05)
            tween(ring, 1.4, { Size = UDim2.fromOffset(96, 96) }, Enum.EasingStyle.Quad)
            tween(rs, 1.4, { Transparency = 1 })
            task.delay(1.45, function() ring:Destroy() end)
            task.wait(2.2)
        end
    end)

    local dragging, moved, dStart, fStart = false, false, nil, nil
    f.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging, moved, dStart, fStart = true, false, i.Position, f.Position
            tween(UI.floatScale, 0.15, { Scale = 0.88 })
            i.Changed:Connect(function()
                if i.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    tween(UI.floatScale, 0.4, { Scale = 1 }, Enum.EasingStyle.Elastic)
                    if not moved then setOpen(not isOpen) end
                end
            end)
        end
    end)
    bind(UserInputService.InputChanged, function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - dStart
            if d.Magnitude > 6 then moved = true end
            if moved then
                f.Position = UDim2.new(fStart.X.Scale, fStart.X.Offset + d.X, fStart.Y.Scale, fStart.Y.Offset + d.Y)
            end
        end
    end)
    f.MouseEnter:Connect(function() if not dragging then tween(UI.floatScale, 0.25, { Scale = 1.15 }, Enum.EasingStyle.Back) end end)
    f.MouseLeave:Connect(function() if not dragging then tween(UI.floatScale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back) end end)
end

---------------------------------------------------------------------
-- LIVE UI UPDATES
---------------------------------------------------------------------
local fpsAcc, fpsN, uiT = 0, 0, 0
bind(RunService.Heartbeat, function(dt)
    fpsAcc += dt; fpsN += 1; uiT += dt
    if uiT < 0.25 or not UI.sBlocked then return end
    local fps = math.floor(fpsN / math.max(fpsAcc, 1e-3) + 0.5)
    fpsAcc, fpsN, uiT = 0, 0, 0
    local up = math.floor(os.clock() - stats.start)
    local upS = string.format("%02d:%02d", math.floor(up / 60) % 100, up % 60)
    UI.sBlocked.Text = tostring(stats.blocked)
    UI.sideBlocked.Text = tostring(stats.blocked)
    UI.sUptime.Text = upS
    UI.sideUptime.Text = "مدة التشغيل " .. upS
    UI.sFps.Text = tostring(fps)
    UI.fps.Text = fps .. " FPS"
    UI.sFps.TextColor3 = (fps >= 50 and C.good) or (fps >= 30 and C.warn) or C.bad
    paintOrb()
end)

bind(RunService.RenderStepped, function()
    if not (isOpen and UI.radarDots and UI.makeDot) then return end
    local cam = workspace.CurrentCamera
    if not cam then return end
    local near = 0
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP then
            local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
            local d = UI.radarDots[p] or UI.makeDot(p)
            if r and hrp and hrp.Parent then
                local v = r.Position - hrp.Position
                local lv = cam.CFrame:VectorToObjectSpace(v)
                local range = 80
                local nx, ny = lv.X / range, lv.Z / range
                local mag = math.sqrt(nx * nx + ny * ny)
                if mag > 1 then nx, ny = nx / mag, ny / mag end
                d.Position = UDim2.new(0.5, nx * (UI.RADIUS - 4), 0.5, ny * (UI.RADIUS - 4))
                local st = bangS[p]
                local threat = (st and st.t > 0.4) or r.AssemblyLinearVelocity.Magnitude > T.FlingerVel * 0.8 or (ghostUntil[p] and ghostUntil[p] > os.clock())
                d.BackgroundColor3 = threat and C.bad or (v.Magnitude < 15 and C.warn or C.accent2)
                d.Visible = true
                if v.Magnitude < 60 then near += 1 end
            else
                d.Visible = false
            end
        end
    end
    UI.sNear.Text = tostring(near)
end)

bind(UserInputService.InputBegan, function(input, gpe)
    if gpe then return end
    if input.KeyCode == Enum.KeyCode.RightShift then setOpen(not isOpen) end
end)

---------------------------------------------------------------------
-- STARTUP  (no loading screen — straight into the menu)
---------------------------------------------------------------------
task.spawn(function()
    buildMain()
    buildFloat()
    refreshStatus(true)
    addLog("System", "تم تشغيل ZXCV", C.good)
    if not gui.Parent then return end
    UI.float.Visible = true
    tween(UI.floatScale, 0.7, { Scale = 1 }, Enum.EasingStyle.Back)
    task.wait(0.1)
    setOpen(true)
    notify("ZXCV", "الدرع يعمل  •  RightShift لإخفاء القائمة  •  P للطوارئ", C.good)
end)
