--[[
    ╔════════════════════════════════════════════════════╗
    ║        A E G I S   S H I E L D   v2.0              ║
    ║        LEGENDARY EDITION — client-side protection  ║
    ╚════════════════════════════════════════════════════╝
    • Toggle menu: RightShift  (or the floating shield button)
    • Touches ONLY your own client: no remotes fired, no hooks, no spoofing.
]]

if not game:IsLoaded() then game.Loaded:Wait() end

local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local TweenService     = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local LP               = Players.LocalPlayer

---------------------------------------------------------------------
-- Single instance guard
---------------------------------------------------------------------
local env = (getgenv and getgenv()) or _G
if env.__AegisUnload then pcall(env.__AegisUnload) end

---------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------
local function new(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props or {}) do o[k] = v end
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
        BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = Color3.fromRGB(235, 235, 255),
        TextXAlignment = Enum.TextXAlignment.Left, Text = "",
    }
    for k, v in pairs(t) do d[k] = v end
    return new("TextLabel", d, parent)
end

local C = {
    bg     = Color3.fromRGB(9, 9, 20),
    panel  = Color3.fromRGB(18, 18, 36),
    panel2 = Color3.fromRGB(32, 30, 60),
    accent = Color3.fromRGB(145, 80, 255),
    accent2= Color3.fromRGB(0, 230, 255),
    gold   = Color3.fromRGB(255, 205, 90),
    good   = Color3.fromRGB(60, 255, 165),
    bad    = Color3.fromRGB(255, 70, 100),
    warn   = Color3.fromRGB(255, 195, 70),
    text   = Color3.fromRGB(235, 235, 255),
    dim    = Color3.fromRGB(135, 135, 175),
    off    = Color3.fromRGB(50, 50, 80),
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
    Master = true, AntiFling = true, AntiCollide = true, AntiBang = true, AntiAttach = true,
    AntiBodyMover = true, AntiTrip = true, AntiSit = true, AntiVoid = true, AntiAnchor = true,
    AntiFreeze = false, AntiTeleport = false,
}
local T = { FlingVel = 120, SpinVel = 50, BangTime = 2, BangDist = 3.5, Escape = 14, TpDist = 80 }
local stats = { blocked = 0, start = os.clock() }
local counts = {}
local recent = {}
local UI = { modLabels = {}, renderers = {}, sliders = {} }

---------------------------------------------------------------------
-- GUI root
---------------------------------------------------------------------
local gui = new("ScreenGui", {
    Name = "AegisShield", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    IgnoreGuiInset = true, DisplayOrder = 999,
})
pcall(function() if syn and syn.protect_gui then syn.protect_gui(gui) end end)
local okParent = pcall(function() gui.Parent = (gethui and gethui()) or game:GetService("CoreGui") end)
if not okParent or not gui.Parent then gui.Parent = LP:WaitForChild("PlayerGui") end

-- generic rotators (Frame.Rotation / UIGradient.Rotation)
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
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, C.accent), ColorSequenceKeypoint.new(0.33, C.accent2),
            ColorSequenceKeypoint.new(0.66, C.gold), ColorSequenceKeypoint.new(1, C.accent),
        }),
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

---------------------------------------------------------------------
-- Toasts
---------------------------------------------------------------------
local toastHolder = new("Frame", {
    BackgroundTransparency = 1, Size = UDim2.new(0, 270, 1, -20), Position = UDim2.new(1, -280, 0, 10), ZIndex = 50,
}, gui)
new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, toastHolder)

local function notify(title, text, col)
    if not gui.Parent then return end
    col = col or C.accent2
    local t = new("CanvasGroup", {
        Size = UDim2.new(1, 0, 0, 54), BackgroundColor3 = C.panel, GroupTransparency = 1, BorderSizePixel = 0, ZIndex = 51,
    }, toastHolder)
    corner(t, 10)
    stroke(t, col, 1.5, 0.15)
    new("Frame", { Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = col, BorderSizePixel = 0, ZIndex = 52 }, t)
    lbl(t, { Position = UDim2.fromOffset(14, 6), Size = UDim2.new(1, -20, 0, 18), Text = title, Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = col, ZIndex = 52 })
    lbl(t, { Position = UDim2.fromOffset(14, 25), Size = UDim2.new(1, -20, 0, 24), Text = text, TextSize = 11, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 52 })
    tween(t, 0.35, { GroupTransparency = 0 })
    task.delay(3.5, function()
        if t.Parent then
            local tw = tween(t, 0.4, { GroupTransparency = 1 })
            tw.Completed:Wait()
            t:Destroy()
        end
    end)
end

---------------------------------------------------------------------
-- LOADING SCREEN  —  "THE AEGIS GATE"
---------------------------------------------------------------------
local CH = "ABCDEFGHJKLMNPQRSTUVWXYZ0123456789#@%&"
local function decrypt(l, final, dur)
    local n, t0 = #final, os.clock()
    while os.clock() - t0 < dur and l.Parent do
        local rev = math.floor((os.clock() - t0) / dur * n)
        local s = final:sub(1, rev)
        for i = rev + 1, n do
            if final:sub(i, i) == " " then s ..= " "
            else local r = math.random(#CH); s ..= CH:sub(r, r) end
        end
        l.Text = s
        task.wait(0.03)
    end
    if l.Parent then l.Text = final end
end

local function runLoader()
    local vp = (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or Vector2.new(900, 500)
    local L = new("CanvasGroup", {
        Name = "Loader", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0, ZIndex = 100, Active = true,
    }, gui)
    new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(3, 3, 10), Color3.fromRGB(20, 8, 40)), Rotation = 90 }, L)

    -- nebula clouds
    local n1 = orb(L, C.accent, 760, UDim2.fromScale(0.2, 0.3), 9, 0.978, 1)
    local n2 = orb(L, C.accent2, 620, UDim2.fromScale(0.82, 0.72), 9, 0.98, 1)
    loop(n1, 7, { Position = UDim2.fromScale(0.28, 0.4) })
    loop(n2, 9, { Position = UDim2.fromScale(0.72, 0.62) })

    -- parallax starfield
    local stars = {}
    for i = 1, 52 do
        local layer = (i % 3) + 1
        local sz = layer
        local x, y = math.random(), math.random()
        local f = new("Frame", {
            Size = UDim2.fromOffset(sz, sz), Position = UDim2.fromScale(x, y), BackgroundColor3 = (i % 5 == 0) and C.accent2 or Color3.new(1, 1, 1),
            BackgroundTransparency = 0.2 + math.random() * 0.4, BorderSizePixel = 0, ZIndex = 2,
        }, L)
        round(f)
        stars[#stars + 1] = { f = f, x = x, y = y, v = 0.004 * layer }
        loop(f, 1 + math.random() * 2, { BackgroundTransparency = 0.92 })
    end
    local starConn
    starConn = RunService.RenderStepped:Connect(function(dt)
        for _, s in ipairs(stars) do
            s.x -= s.v * dt * 4
            if s.x < -0.02 then s.x = 1.02 end
            s.f.Position = UDim2.fromScale(s.x, s.y)
        end
    end)
    conns[#conns + 1] = starConn

    -- scan line
    local scan = new("Frame", {
        Size = UDim2.new(1, 0, 0, 2), Position = UDim2.fromScale(0, 0), BackgroundColor3 = C.accent2,
        BackgroundTransparency = 0.5, BorderSizePixel = 0, ZIndex = 3,
    }, L)
    new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }, scan)
    TweenService:Create(scan, TweenInfo.new(3.2, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Position = UDim2.fromScale(0, 1) }):Play()

    -- HUD corner brackets
    local function bracket(ax, ay)
        local h = new("Frame", {
            AnchorPoint = Vector2.new(ax, ay), Position = UDim2.new(ax, ax == 0 and 22 or -22, ay, ay == 0 and 22 or -22),
            Size = UDim2.fromOffset(34, 34), BackgroundTransparency = 1, ZIndex = 6,
        }, L)
        for _, sz in ipairs({ UDim2.new(1, 0, 0, 2), UDim2.new(0, 2, 1, 0) }) do
            local f = new("Frame", {
                AnchorPoint = Vector2.new(ax, ay), Position = UDim2.fromScale(ax, ay), Size = sz,
                BackgroundColor3 = C.accent2, BackgroundTransparency = 1, BorderSizePixel = 0,
            }, h)
            tween(f, 0.8, { BackgroundTransparency = 0 })
        end
    end
    bracket(0, 0); bracket(1, 0); bracket(0, 1); bracket(1, 1)

    -- stage (fixed design space, scaled to screen)
    local stage = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(700, 560),
        BackgroundTransparency = 1, ZIndex = 5,
    }, L)
    new("UIScale", { Scale = math.min(1, vp.X / 720, vp.Y / 580) }, stage)

    -- the emblem
    local E = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(350, 225), Size = UDim2.fromOffset(260, 260),
        BackgroundTransparency = 1, ZIndex = 5,
    }, stage)
    local eScale = new("UIScale", { Scale = 0.4 }, E)
    local core = orb(E, C.accent2, 170, UDim2.fromScale(0.5, 0.5), 8, 0.955, 5)
    loop(core, 1.3, { Size = UDim2.fromOffset(196, 196) })

    local ticks = {}
    for i = 0, 71 do
        local a = math.rad(i * 5)
        local major = (i % 6 == 0)
        ticks[i + 1] = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, math.sin(a) * 122, 0.5, -math.cos(a) * 122),
            Size = UDim2.fromOffset(major and 3 or 2, major and 16 or 10), Rotation = i * 5,
            BackgroundColor3 = Color3.fromRGB(45, 45, 85), BorderSizePixel = 0, ZIndex = 6,
        }, E)
    end

    local function shape(size, speed, rot, thick)
        local f = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(size, size),
            BackgroundTransparency = 1, Rotation = rot or 0, ZIndex = 6,
        }, E)
        glowStroke(f, thick or 2, 140)
        spin(f, speed)
        return f
    end
    shape(150, 16, 0, 2)
    shape(150, -16, 45, 2)
    local ring = shape(104, 0, 0, 3); round(ring)
    local ring2 = shape(196, 0, 0, 1.5); round(ring2)
    local pct = lbl(E, {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.47), Size = UDim2.fromOffset(110, 44),
        Text = "0%", Font = Enum.Font.GothamBlack, TextSize = 34, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 8,
    })
    lbl(E, {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.6), Size = UDim2.fromOffset(110, 14),
        Text = "INTEGRITY", Font = Enum.Font.GothamBold, TextSize = 9, TextColor3 = C.accent2, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 8,
    })

    -- title / status
    local title = lbl(stage, {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(350, 420), Size = UDim2.fromOffset(700, 40),
        Font = Enum.Font.GothamBlack, TextSize = 32, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 8,
    })
    new("UIStroke", { Color = C.accent, Thickness = 1.5, Transparency = 0.35 }, title)
    local sub = lbl(stage, {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(350, 456), Size = UDim2.fromOffset(700, 18),
        Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 8,
    })
    local status = lbl(stage, {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(350, 488), Size = UDim2.fromOffset(700, 18),
        Font = Enum.Font.Code, TextSize = 13, TextColor3 = C.accent2, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 8,
    })
    local barBg = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(350, 522), Size = UDim2.fromOffset(320, 4),
        BackgroundColor3 = Color3.fromRGB(28, 26, 56), BorderSizePixel = 0, ZIndex = 8,
    }, stage)
    round(barBg)
    local barFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 9 }, barBg)
    round(barFill)
    new("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, C.accent), ColorSequenceKeypoint.new(0.5, C.accent2), ColorSequenceKeypoint.new(1, C.gold) }) }, barFill)

    -- progress driver
    local nv = new("NumberValue", { Value = 0 })
    local litN = 0
    nv.Changed:Connect(function(v)
        pct.Text = math.floor(v * 100) .. "%"
        barFill.Size = UDim2.fromScale(v, 1)
        local lit = math.floor(v * 72)
        while litN < lit do
            litN += 1
            local t = ticks[litN]
            t.BackgroundColor3 = ((litN - 1) % 6 == 0) and C.gold or C.accent2
        end
    end)

    local steps = {
        { "BOOTING CORE ENGINE", 0.12 },
        { "CALIBRATING PHYSICS SENSORS", 0.30 },
        { "FORGING ANTI-FLING FIELD", 0.50 },
        { "ARMING ANTI-BANG PROTOCOL", 0.68 },
        { "SCANNING JOINTS & CONSTRAINTS", 0.86 },
        { "SYNCING INTERFACE", 1.00 },
    }

    tween(eScale, 1.1, { Scale = 1 }, Enum.EasingStyle.Back)
    task.spawn(decrypt, title, "A E G I S   S H I E L D", 1.5)
    task.spawn(function() task.wait(0.9); decrypt(sub, "L E G E N D A R Y   P R O T E C T I O N", 1.2) end)
    task.wait(0.8)
    for idx, st in ipairs(steps) do
        task.spawn(decrypt, status, string.format("[ %02d / %02d ]  %s", idx, #steps, st[1]), 0.45)
        tween(nv, 0.7, { Value = st[2] }, Enum.EasingStyle.Quint)
        task.wait(0.75)
    end

    -- finale
    status.TextColor3 = C.good
    task.spawn(decrypt, status, "[ ✔ ]  SHIELD ONLINE", 0.4)
    for _, t in ipairs(ticks) do t.BackgroundColor3 = Color3.new(1, 1, 1) end
    local wave = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(240, 240),
        BackgroundTransparency = 1, ZIndex = 7,
    }, E)
    round(wave)
    local ws = stroke(wave, Color3.new(1, 1, 1), 4, 0)
    tween(wave, 0.9, { Size = UDim2.fromOffset(2400, 2400) }, Enum.EasingStyle.Quad)
    tween(ws, 0.9, { Transparency = 1 })
    local flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 30 }, L)
    tween(flash, 0.12, { BackgroundTransparency = 0.55 })
    task.wait(0.14)
    tween(flash, 0.5, { BackgroundTransparency = 1 })
    task.wait(0.35)
    tween(eScale, 0.7, { Scale = 2.6 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
    tween(L, 0.7, { GroupTransparency = 1 })
    task.wait(0.75)
    starConn:Disconnect()
    nv:Destroy()
    L:Destroy()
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
        BackgroundTransparency = 0.2, LayoutOrder = -math.floor(os.clock() * 100), BorderSizePixel = 0,
    }, page)
    corner(row, 8)
    new("Frame", { Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = col or C.bad, BorderSizePixel = 0 }, row)
    local t = lbl(row, {
        Size = UDim2.new(1, -16, 0, 0), Position = UDim2.fromOffset(12, 0), AutomaticSize = Enum.AutomaticSize.Y,
        Text = string.format("[%s]  %s — %s", os.date("%H:%M:%S"), kind, msg), Font = Enum.Font.Code, TextSize = 11,
        TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top,
    })
    new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, t)
end

local function detect(kind, msg)
    stats.blocked += 1
    counts[kind] = (counts[kind] or 0) + 1
    if UI.modLabels[kind] then UI.modLabels[kind].Text = "×" .. counts[kind] end
    local now = os.clock()
    recent[#recent + 1] = now
    if now - (lastDet[kind] or 0) < 1.5 then return end
    lastDet[kind] = now
    addLog(kind, msg)
    notify("🛡 " .. kind, msg, C.bad)
end

---------------------------------------------------------------------
-- PROTECTION ENGINE
---------------------------------------------------------------------
local char, hrp, hum
local lastSafe, lastPos
local spawnTime, safeTimer, sitT = 0, 0, 0
local origWS = 16
local charConn
local bangT, lastRel = {}, {}
local ghostUntil, ghosted = {}, {}
local partsOf = {}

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
        detect("Anti-Attach", "Cut a " .. cls .. " linking you to another player")
    end
end

local function watchOther(p)
    if p == LP then return end
    local function hook(c)
        local set = {}
        partsOf[p] = set
        for _, d in ipairs(c:GetDescendants()) do
            if d:IsA("BasePart") then set[d] = true end
        end
        bind(c.DescendantAdded, function(d)
            if d:IsA("BasePart") then set[d] = true end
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
    sitT = 0
    if hrp then lastSafe = hrp.CFrame; lastPos = hrp.Position end
    if hum then origWS = hum.WalkSpeed end
    applyTrip()
    if charConn then charConn:Disconnect() end
    charConn = c.DescendantAdded:Connect(function(d)
        if os.clock() - spawnTime < 2 or not S.Master then return end
        if S.AntiBodyMover and BODYMOVERS[d.ClassName] then
            local cls = d.ClassName
            task.defer(function()
                if d.Parent then
                    d:Destroy()
                    detect("Anti-BodyMover", "Blocked a " .. cls .. " forced onto you")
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
    bangT[p] = nil; lastRel[p] = nil; ghostUntil[p] = nil; ghosted[p] = nil; partsOf[p] = nil
    if UI.radarDots and UI.radarDots[p] then UI.radarDots[p]:Destroy(); UI.radarDots[p] = nil end
end)

-- collision + ghost loop (runs before physics each step)
bind(RunService.Stepped, function()
    local now = os.clock()
    local collide = S.Master and S.AntiCollide
    for p, set in pairs(partsOf) do
        local gh = ghostUntil[p] and ghostUntil[p] > now
        for part in pairs(set) do
            if part.Parent then
                if collide then part.CanCollide = false end
                if gh then part.LocalTransparencyModifier = 1
                elseif ghosted[p] then part.LocalTransparencyModifier = 0 end
            end
        end
        if gh ~= (ghosted[p] or false) then
            local c = p.Character
            local h = c and c:FindFirstChildOfClass("Humanoid")
            if h then
                pcall(function()
                    h.DisplayDistanceType = gh and Enum.HumanoidDisplayDistanceType.None or Enum.HumanoidDisplayDistanceType.Viewer
                end)
            end
        end
        ghosted[p] = gh or nil
    end
end)

local function engineStep(dt)
    if not (S.Master and char and hrp and hrp.Parent and hum and hum.Health > 0 and lastSafe) then return end
    local sp = os.clock() - spawnTime
    if sp < 1.2 then return end

    local v, w = hrp.AssemblyLinearVelocity, hrp.AssemblyAngularVelocity
    local vFlat = Vector3.new(v.X, math.max(v.Y, 0), v.Z).Magnitude

    -- Anti-Fling
    if S.AntiFling and (vFlat > T.FlingVel or w.Magnitude > T.SpinVel) then
        hrp.AssemblyLinearVelocity = Vector3.zero
        hrp.AssemblyAngularVelocity = Vector3.zero
        hrp.CFrame = lastSafe
        pcall(function() hum:ChangeState(Enum.HumanoidStateType.GettingUp) end)
        detect("Anti-Fling", string.format("Neutralized a fling (%.0f studs/s)", vFlat))
    else
        safeTimer += dt
        if safeTimer > 0.2 and vFlat < 40 and w.Magnitude < 20 then
            local fh = workspace.FallenPartsDestroyHeight
            if not (fh > -1e5 and hrp.Position.Y < fh + 150) then
                lastSafe = hrp.CFrame
                safeTimer = 0
            end
        end
    end

    -- Anti-Void
    local fh = workspace.FallenPartsDestroyHeight
    if S.AntiVoid and fh > -1e5 and hrp.Position.Y < fh + 60 then
        hrp.AssemblyLinearVelocity = Vector3.zero
        hrp.CFrame = lastSafe + Vector3.new(0, 3, 0)
        detect("Anti-Void", "Pulled you back from the void")
    end

    -- Anti-Teleport
    if S.AntiTeleport and lastPos and (hrp.Position - lastPos).Magnitude > T.TpDist then
        hrp.CFrame = CFrame.new(lastPos)
        detect("Anti-Teleport", "Reverted a sudden teleport")
    end
    lastPos = hrp.Position

    -- Anti-Anchor
    if S.AntiAnchor and sp > 3 and hrp.Anchored then
        hrp.Anchored = false
        detect("Anti-Anchor", "Un-anchored your character")
    end

    -- Anti-Freeze
    if S.AntiFreeze then
        if hum.PlatformStand and not hum.SeatPart then
            hum.PlatformStand = false
            detect("Anti-Freeze", "Cancelled forced PlatformStand")
        end
        if hum.WalkSpeed > 0 then origWS = hum.WalkSpeed
        elseif origWS > 0 and sp > 3 then
            hum.WalkSpeed = origWS
            detect("Anti-Freeze", "Restored your walk speed")
        end
    end

    -- Anti-Sit (forced sit with no seat)
    if S.AntiSit and hum.Sit and not hum.SeatPart then
        sitT += dt
        if sitT > 0.6 then
            sitT = 0
            hum.Sit = false
            pcall(function() hum:ChangeState(Enum.HumanoidStateType.GettingUp) end)
            detect("Anti-Sit", "Cancelled a forced sit")
        end
    else
        sitT = 0
    end

    -- Anti-Bang
    if S.AntiBang then
        local mySpeed = v.Magnitude
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP then
                local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
                if r then
                    local rel = hrp.CFrame:PointToObjectSpace(r.Position)
                    local prev = lastRel[p]
                    lastRel[p] = rel
                    local relSpeed = (prev and dt > 0) and (rel - prev).Magnitude / dt or 0
                    if rel.Magnitude < T.BangDist and mySpeed < 6 and relSpeed > 5 then
                        bangT[p] = (bangT[p] or 0) + dt
                        if bangT[p] >= T.BangTime then
                            bangT[p] = 0
                            hrp.AssemblyLinearVelocity = Vector3.zero
                            hrp.CFrame = hrp.CFrame * CFrame.new(0, 0, -T.Escape)
                            ghostUntil[p] = os.clock() + 20
                            detect("Anti-Bang", p.DisplayName .. " was harassing you — escaped & hid them for 20s")
                        end
                    else
                        bangT[p] = math.max(0, (bangT[p] or 0) - dt * 2)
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
local Root, Main, rootScale
local isOpen = false
local refreshStatus

local function buildMain()
    local vp = (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or Vector2.new(900, 500)
    local W = math.min(580, vp.X - 16)
    local H = math.min(372, vp.Y - 16)

    Root = new("Frame", {
        Name = "Root", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(W, H), BackgroundTransparency = 1, Visible = false,
    }, gui)
    rootScale = new("UIScale", { Scale = 0.8 }, Root)

    -- layered outer glow
    local glows, glowTr = {}, {}
    for i, ex in ipairs({ 10, 24, 42 }) do
        local tr = 0.92 + i * 0.015
        local g = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, ex, 1, ex),
            BackgroundColor3 = (i == 2) and C.accent2 or C.accent, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 1,
        }, Root)
        corner(g, 16 + ex / 2)
        glows[i], glowTr[i] = g, tr
    end

    Main = new("CanvasGroup", {
        Name = "Main", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1),
        GroupTransparency = 1, BorderSizePixel = 0, ZIndex = 2,
    }, Root)
    corner(Main, 16)
    local bgGrad = new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(8, 8, 19), Color3.fromRGB(26, 12, 48)), Rotation = 45 }, Main)
    spin(bgGrad, 9)
    glowStroke(Main, 2.5, 80)

    -- drifting dust
    for i = 1, 14 do
        task.spawn(function()
            task.wait(math.random() * 4)
            local d = new("Frame", {
                Size = UDim2.fromOffset(math.random(2, 4), math.random(2, 4)), BackgroundColor3 = (i % 2 == 0) and C.accent or C.accent2,
                BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 1,
            }, Main)
            round(d)
            while Main.Parent and gui.Parent do
                local x = math.random()
                d.Position = UDim2.fromScale(x, 1.02)
                d.BackgroundTransparency = 0.6
                local t = math.random(60, 110) / 10
                tween(d, t, { Position = UDim2.fromScale(x, -0.05), BackgroundTransparency = 1 }, Enum.EasingStyle.Linear)
                task.wait(t)
            end
        end)
    end

    ------------------------------------------------ header
    local header = new("Frame", { Size = UDim2.new(1, 0, 0, 48), BackgroundTransparency = 1, ZIndex = 5, ClipsDescendants = true }, Main)
    local line = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 6 }, header)
    new("UIGradient", {
        Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, C.accent), ColorSequenceKeypoint.new(0.5, C.accent2), ColorSequenceKeypoint.new(1, C.gold) }),
        Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.2), NumberSequenceKeypoint.new(0.8, 0.2), NumberSequenceKeypoint.new(1, 1) }),
    }, line)

    local logo = new("Frame", { Position = UDim2.fromOffset(12, 8), Size = UDim2.fromOffset(32, 32), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 6 }, header)
    corner(logo, 9)
    new("UIGradient", { Color = ColorSequence.new(C.accent, C.accent2), Rotation = 45 }, logo)
    lbl(logo, { Size = UDim2.fromScale(1, 1), Text = "🛡", TextSize = 18, TextXAlignment = Enum.TextXAlignment.Center, Font = Enum.Font.GothamBold, ZIndex = 7 })
    lbl(header, { Position = UDim2.fromOffset(52, 6), Size = UDim2.fromOffset(170, 20), Text = "AEGIS SHIELD", Font = Enum.Font.GothamBlack, TextSize = 16, ZIndex = 6 })
    lbl(header, { Position = UDim2.fromOffset(52, 26), Size = UDim2.fromOffset(190, 14), Text = "LEGENDARY EDITION • v2.0", Font = Enum.Font.GothamMedium, TextSize = 9, TextColor3 = C.gold, ZIndex = 6 })

    -- status pill
    local pillF = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -92, 0.5, 0), Size = UDim2.fromOffset(112, 24), BackgroundColor3 = C.panel, ZIndex = 6 }, header)
    round(pillF)
    UI.pillStroke = stroke(pillF, C.good, 1.2, 0.2)
    UI.pillDot = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = C.good, BorderSizePixel = 0, ZIndex = 7 }, pillF)
    round(UI.pillDot)
    loop(UI.pillDot, 0.8, { BackgroundTransparency = 0.7 })
    UI.pillText = lbl(pillF, { Position = UDim2.fromOffset(25, 0), Size = UDim2.new(1, -28, 1, 0), Text = "PROTECTED", Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = C.good, ZIndex = 7 })
    UI.fps = lbl(header, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -212, 0.5, 0), Size = UDim2.fromOffset(60, 14), Text = "-- FPS", Font = Enum.Font.Code, TextSize = 10, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6 })

    local function hbtn(txt, xOff, col, fn)
        local b = new("TextButton", {
            AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, xOff, 0.5, 0), Size = UDim2.fromOffset(28, 28),
            BackgroundColor3 = C.panel2, Text = txt, Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = col,
            AutoButtonColor = false, ZIndex = 8,
        }, header)
        corner(b, 8)
        b.MouseEnter:Connect(function() tween(b, 0.15, { BackgroundColor3 = col, TextColor3 = C.bg }) end)
        b.MouseLeave:Connect(function() tween(b, 0.15, { BackgroundColor3 = C.panel2, TextColor3 = col }) end)
        b.MouseButton1Click:Connect(fn)
    end

    -- header shimmer
    task.spawn(function()
        while Main.Parent and gui.Parent do
            task.wait(3.5)
            if not Main.Parent then break end
            local sh = new("Frame", { Size = UDim2.new(0, 90, 1, 0), Position = UDim2.new(0, -100, 0, 0), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.88, BorderSizePixel = 0, ZIndex = 5 }, header)
            new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }, sh)
            tween(sh, 1.2, { Position = UDim2.new(1, 10, 0, 0) }, Enum.EasingStyle.Sine)
            task.delay(1.3, function() sh:Destroy() end)
        end
    end)

    ------------------------------------------------ sidebar + tabs
    local side = new("Frame", { Position = UDim2.fromOffset(0, 48), Size = UDim2.new(0, 128, 1, -48), BackgroundTransparency = 1, ZIndex = 4 }, Main)
    local TABS = { { "Dashboard", "◈" }, { "Protections", "🛡" }, { "Tuning", "🎚" }, { "Logs", "📜" }, { "Info", "ℹ" } }
    local TAB_H, TAB_STEP = 38, 42
    local holder = new("Frame", { Position = UDim2.fromOffset(8, 10), Size = UDim2.new(1, -16, 0, #TABS * TAB_STEP), BackgroundTransparency = 1, ZIndex = 5 }, side)
    local hl = new("Frame", { Size = UDim2.new(1, 0, 0, TAB_H), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.78, BorderSizePixel = 0, ZIndex = 5 }, holder)
    corner(hl, 10)
    new("UIGradient", { Color = ColorSequence.new(C.accent, C.accent2) }, hl)
    stroke(hl, C.accent2, 1, 0.5)
    local hlBar = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(3, 18), BackgroundColor3 = C.gold, BorderSizePixel = 0, ZIndex = 6 }, hl)
    round(hlBar)

    local content = new("Frame", { Position = UDim2.fromOffset(136, 56), Size = UDim2.new(1, -146, 1, -66), BackgroundTransparency = 1, ZIndex = 4 }, Main)
    local pages, tabBtns = {}, {}
    local current

    local function makePage(name, scrolling)
        local pg = new("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 5 }, content)
        local body
        if scrolling then
            body = new("ScrollingFrame", {
                Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
                ScrollBarImageColor3 = C.accent, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 5,
            }, pg)
            new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, body)
        else
            body = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 5 }, pg)
        end
        pages[name] = pg
        return body
    end

    local function selectTab(name)
        if current == name then return end
        current = name
        for n, pg in pairs(pages) do if n ~= name then pg.Visible = false end end
        local pg = pages[name]
        pg.Position = UDim2.fromOffset(0, 16)
        pg.GroupTransparency = 1
        pg.Visible = true
        tween(pg, 0.4, { Position = UDim2.fromOffset(0, 0), GroupTransparency = 0 })
        for i, t in ipairs(TABS) do
            local on = (t[1] == name)
            tween(tabBtns[t[1]], 0.25, { TextColor3 = on and C.text or C.dim })
            if on then tween(hl, 0.4, { Position = UDim2.fromOffset(0, (i - 1) * TAB_STEP) }, Enum.EasingStyle.Back) end
        end
    end

    for i, t in ipairs(TABS) do
        local b = new("TextButton", {
            Position = UDim2.fromOffset(0, (i - 1) * TAB_STEP), Size = UDim2.new(1, 0, 0, TAB_H), BackgroundTransparency = 1,
            Text = t[2] .. "  " .. t[1], Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = C.dim,
            TextXAlignment = Enum.TextXAlignment.Left, AutoButtonColor = false, ZIndex = 7,
        }, holder)
        new("UIPadding", { PaddingLeft = UDim.new(0, 14) }, b)
        tabBtns[t[1]] = b
        b.MouseButton1Click:Connect(function() selectTab(t[1]) end)
        b.MouseEnter:Connect(function() if current ~= t[1] then tween(b, 0.15, { TextColor3 = C.text }) end end)
        b.MouseLeave:Connect(function() if current ~= t[1] then tween(b, 0.15, { TextColor3 = C.dim }) end end)
    end

    -- sidebar stat card
    local sc = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -10), Size = UDim2.new(1, -16, 0, 64), BackgroundColor3 = C.panel, BackgroundTransparency = 0.2, ZIndex = 5 }, side)
    corner(sc, 10)
    stroke(sc, C.panel2, 1, 0.1)
    lbl(sc, { Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 0, 12), Text = "THREATS BLOCKED", Font = Enum.Font.GothamBold, TextSize = 8, TextColor3 = C.dim, ZIndex = 6 })
    UI.sideBlocked = lbl(sc, { Position = UDim2.fromOffset(10, 18), Size = UDim2.new(1, -20, 0, 26), Text = "0", Font = Enum.Font.GothamBlack, TextSize = 24, TextColor3 = C.accent2, ZIndex = 6 })
    UI.sideUptime = lbl(sc, { Position = UDim2.fromOffset(10, 46), Size = UDim2.new(1, -20, 0, 12), Text = "UPTIME 00:00", Font = Enum.Font.Code, TextSize = 9, TextColor3 = C.dim, ZIndex = 6 })

    ------------------------------------------------ shared widgets
    local function card(parent, pos, size)
        local f = new("Frame", { Position = pos, Size = size, BackgroundColor3 = C.panel, BackgroundTransparency = 0.25, BorderSizePixel = 0, ZIndex = 5 }, parent)
        corner(f, 12)
        stroke(f, C.panel2, 1, 0.1)
        return f
    end

    local function hover(frame, st)
        frame.MouseEnter:Connect(function() tween(st, 0.2, { Color = C.accent2, Transparency = 0 }) end)
        frame.MouseLeave:Connect(function() tween(st, 0.2, { Color = C.panel2, Transparency = 0.1 }) end)
    end

    local function button(parent, order, text, col, fn, h)
        local b = new("TextButton", {
            Size = UDim2.new(1, -6, 0, h or 36), BackgroundColor3 = col, Text = text, Font = Enum.Font.GothamBold,
            TextSize = 12, TextColor3 = Color3.new(1, 1, 1), AutoButtonColor = false, LayoutOrder = order, ZIndex = 6,
        }, parent)
        corner(b, 10)
        b.MouseEnter:Connect(function() tween(b, 0.15, { BackgroundTransparency = 0.25 }) end)
        b.MouseLeave:Connect(function() tween(b, 0.15, { BackgroundTransparency = 0 }) end)
        b.MouseButton1Click:Connect(fn)
        return b
    end

    ------------------------------------------------ DASHBOARD
    local dash = makePage("Dashboard", false)

    -- shield orb card
    local oc = card(dash, UDim2.fromOffset(0, 0), UDim2.new(0.5, -3, 0, 150))
    lbl(oc, { Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 12), Text = "SHIELD STATUS", Font = Enum.Font.GothamBold, TextSize = 9, TextColor3 = C.dim, ZIndex = 6 })
    local glowOrb, glowLayers = orb(oc, C.good, 130, UDim2.new(0.5, 0, 0.5, -4), 7, 0.93, 5)
    UI.glowLayers = glowLayers
    local r1 = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -4), Size = UDim2.fromOffset(96, 96), BackgroundTransparency = 1, ZIndex = 6 }, oc)
    round(r1); glowStroke(r1, 3, 170); spin(r1, 40)
    local r2 = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -4), Size = UDim2.fromOffset(78, 78), BackgroundTransparency = 1, ZIndex = 6 }, oc)
    round(r2); glowStroke(r2, 1.5, -240)
    local coreF = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -4), Size = UDim2.fromOffset(60, 60), BackgroundColor3 = C.bg, ZIndex = 7 }, oc)
    round(coreF)
    UI.coreStroke = stroke(coreF, C.good, 2.5, 0)
    loop(coreF, 1.1, { Size = UDim2.fromOffset(66, 66) })
    UI.orbText = lbl(coreF, { Size = UDim2.fromScale(1, 1), Text = "SAFE", Font = Enum.Font.GothamBlack, TextSize = 13, TextColor3 = C.good, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 8 })
    UI.orbSub = lbl(oc, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.new(1, -16, 0, 14), Text = "No threats detected", TextSize = 10, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 })

    -- radar card
    local rc = card(dash, UDim2.new(0.5, 3, 0, 0), UDim2.new(0.5, -3, 0, 150))
    lbl(rc, { Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 12), Text = "THREAT RADAR", Font = Enum.Font.GothamBold, TextSize = 9, TextColor3 = C.dim, ZIndex = 6 })
    local RADIUS = 56
    local rad = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 6), Size = UDim2.fromOffset(RADIUS * 2, RADIUS * 2), BackgroundColor3 = Color3.fromRGB(6, 14, 26), ZIndex = 6 }, rc)
    round(rad); stroke(rad, C.accent2, 1.5, 0.2)
    for _, s in ipairs({ 0.66, 0.33 }) do
        local rr = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(s, s), BackgroundTransparency = 1, ZIndex = 7 }, rad)
        round(rr); stroke(rr, C.accent2, 1, 0.75)
    end
    new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = C.accent2, BackgroundTransparency = 0.8, BorderSizePixel = 0, ZIndex = 7 }, rad)
    new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = C.accent2, BackgroundTransparency = 0.8, BorderSizePixel = 0, ZIndex = 7 }, rad)
    local sweep = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 2, 1, 0), BackgroundColor3 = C.good, BackgroundTransparency = 0.25, BorderSizePixel = 0, ZIndex = 8 }, rad)
    spin(sweep, 140)
    local me = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(7, 7), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 10 }, rad)
    round(me)
    UI.radarDots = {}
    local function makeDot(p)
        local d = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(6, 6), BackgroundColor3 = C.accent2, ZIndex = 9, Visible = false }, rad)
        round(d)
        UI.radarDots[p] = d
        return d
    end

    -- stat cards
    local row = new("Frame", { Position = UDim2.fromOffset(0, 156), Size = UDim2.new(1, 0, 0, 58), BackgroundTransparency = 1, ZIndex = 5 }, dash)
    new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, row)
    local function stat(order, name, col)
        local c = card(row, UDim2.new(), UDim2.new(0.25, -4.5, 1, 0))
        c.LayoutOrder = order
        lbl(c, { Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -16, 0, 12), Text = name, Font = Enum.Font.GothamBold, TextSize = 8, TextColor3 = C.dim, ZIndex = 6 })
        return lbl(c, { Position = UDim2.fromOffset(10, 22), Size = UDim2.new(1, -16, 0, 28), Text = "0", Font = Enum.Font.GothamBlack, TextSize = 20, TextColor3 = col, ZIndex = 6 })
    end
    UI.sBlocked = stat(1, "BLOCKED", C.accent2)
    UI.sUptime  = stat(2, "UPTIME", C.gold)
    UI.sFps     = stat(3, "FPS", C.good)
    UI.sNear    = stat(4, "NEARBY", C.accent)

    -- master button
    local mb = new("TextButton", {
        Position = UDim2.fromOffset(0, 222), Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = Color3.new(1, 1, 1),
        Text = "", AutoButtonColor = false, ZIndex = 6,
    }, dash)
    corner(mb, 12)
    UI.masterGrad = new("UIGradient", { Color = ColorSequence.new(C.accent, C.accent2) }, mb)
    spin(UI.masterGrad, 30)
    UI.masterText = lbl(mb, { Size = UDim2.fromScale(1, 1), Text = "", Font = Enum.Font.GothamBlack, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 7 })
    UI.masterBtn = mb
    mb.MouseEnter:Connect(function() tween(mb, 0.15, { BackgroundTransparency = 0.2 }) end)
    mb.MouseLeave:Connect(function() tween(mb, 0.15, { BackgroundTransparency = 0 }) end)
    mb.MouseButton1Click:Connect(function() S.Master = not S.Master; refreshStatus() end)

    ------------------------------------------------ PROTECTIONS
    local prot = makePage("Protections", true)
    local MODS = {
        { "Master", "MASTER SHIELD", "Enable / disable every protection", "⚡", nil },
        { "AntiFling", "Anti-Fling", "Cancels extreme velocity & spin", "🌀", "Anti-Fling" },
        { "AntiCollide", "Anti-Collision", "Other players can't push or fling you", "🧱", nil },
        { "AntiBang", "Anti-Bang", "Detects harassment, escapes & hides attacker", "🚫", "Anti-Bang" },
        { "AntiAttach", "Anti-Attach", "Cuts welds/constraints tying you to others", "🔗", "Anti-Attach" },
        { "AntiBodyMover", "Anti-BodyMover", "Blocks forced movers on your character", "🧲", "Anti-BodyMover" },
        { "AntiTrip", "Anti-Trip", "No forced ragdoll / falling down", "🛑", nil },
        { "AntiSit", "Anti-Sit", "Cancels forced sitting with no seat", "🪑", "Anti-Sit" },
        { "AntiVoid", "Anti-Void", "Pulls you back before the abyss", "🕳", "Anti-Void" },
        { "AntiAnchor", "Anti-Anchor", "Un-anchors your character if frozen", "⚓", "Anti-Anchor" },
        { "AntiFreeze", "Anti-Freeze", "Restores speed / cancels forced stun", "❄", "Anti-Freeze" },
        { "AntiTeleport", "Anti-Teleport", "Reverts sudden jumps (may affect game TPs)", "✦", "Anti-Teleport" },
    }
    for i, m in ipairs(MODS) do
        local key, name, desc, icon, tag = m[1], m[2], m[3], m[4], m[5]
        local r = new("Frame", { Size = UDim2.new(1, -6, 0, 56), BackgroundColor3 = C.panel, BackgroundTransparency = 0.2, LayoutOrder = i, BorderSizePixel = 0, ZIndex = 6 }, prot)
        corner(r, 12)
        local st = stroke(r, C.panel2, 1, 0.1)
        hover(r, st)
        local ib = new("Frame", { Position = UDim2.fromOffset(10, 9), Size = UDim2.fromOffset(38, 38), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 7 }, r)
        corner(ib, 10)
        new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(70, 40, 140), Color3.fromRGB(0, 110, 140)), Rotation = 45 }, ib)
        lbl(ib, { Size = UDim2.fromScale(1, 1), Text = icon, TextSize = 18, Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 8 })
        lbl(r, { Position = UDim2.fromOffset(58, 9), Size = UDim2.new(1, -170, 0, 18), Text = name, Font = Enum.Font.GothamBold, TextSize = 13, ZIndex = 7 })
        lbl(r, { Position = UDim2.fromOffset(58, 28), Size = UDim2.new(1, -150, 0, 20), Text = desc, TextSize = 10, TextColor3 = C.dim, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 7 })
        if tag then
            UI.modLabels[tag] = lbl(r, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -66, 0.5, 0), Size = UDim2.fromOffset(40, 16), Text = "×0", Font = Enum.Font.Code, TextSize = 11, TextColor3 = C.accent2, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 7 })
        end
        local sw = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(44, 24), BackgroundColor3 = C.off, ZIndex = 7 }, r)
        round(sw)
        local knob = new("Frame", { Size = UDim2.fromOffset(18, 18), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 8 }, sw)
        round(knob)
        local function render(anim)
            local on = S[key]
            local t = anim and 0.25 or 0
            tween(sw, t, { BackgroundColor3 = on and C.accent or C.off })
            tween(knob, t, { Position = on and UDim2.fromOffset(23, 3) or UDim2.fromOffset(3, 3) }, Enum.EasingStyle.Back)
        end
        render(false)
        UI.renderers[key] = render
        local hit = new("TextButton", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "", ZIndex = 9 }, r)
        hit.MouseButton1Click:Connect(function()
            S[key] = not S[key]
            render(true)
            if key == "Master" then refreshStatus() elseif key == "AntiTrip" then applyTrip() end
        end)
    end

    ------------------------------------------------ TUNING
    local tune = makePage("Tuning", true)
    local PRESETS = {
        { "RELAXED",  { FlingVel = 200, SpinVel = 90, BangTime = 3.5, BangDist = 3, Escape = 12 } },
        { "BALANCED", { FlingVel = 120, SpinVel = 50, BangTime = 2, BangDist = 3.5, Escape = 14 } },
        { "STRICT",   { FlingVel = 80, SpinVel = 35, BangTime = 1.2, BangDist = 4.5, Escape = 18 } },
    }
    local seg = new("Frame", { Size = UDim2.new(1, -6, 0, 36), BackgroundTransparency = 1, LayoutOrder = 0, ZIndex = 6 }, tune)
    new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }, seg)
    for _, p in ipairs(PRESETS) do
        local b = new("TextButton", {
            Size = UDim2.new(1 / 3, -4, 1, 0), BackgroundColor3 = C.panel2, Text = p[1], Font = Enum.Font.GothamBold,
            TextSize = 11, TextColor3 = C.text, AutoButtonColor = false, ZIndex = 7,
        }, seg)
        corner(b, 10)
        stroke(b, C.accent, 1, 0.5)
        b.MouseEnter:Connect(function() tween(b, 0.15, { BackgroundColor3 = C.accent }) end)
        b.MouseLeave:Connect(function() tween(b, 0.15, { BackgroundColor3 = C.panel2 }) end)
        b.MouseButton1Click:Connect(function()
            for k, v in pairs(p[2]) do T[k] = v end
            for _, s in ipairs(UI.sliders) do s() end
            notify("Preset applied", p[1] .. " sensitivity profile loaded", C.accent2)
        end)
    end

    local function slider(order, label, min, max, key, suffix)
        local r = new("Frame", { Size = UDim2.new(1, -6, 0, 56), BackgroundColor3 = C.panel, BackgroundTransparency = 0.2, LayoutOrder = order, BorderSizePixel = 0, ZIndex = 6 }, tune)
        corner(r, 12)
        local st = stroke(r, C.panel2, 1, 0.1)
        hover(r, st)
        lbl(r, { Position = UDim2.fromOffset(12, 7), Size = UDim2.new(0.62, 0, 0, 18), Text = label, Font = Enum.Font.GothamBold, TextSize = 12, ZIndex = 7 })
        local val = lbl(r, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 7), Size = UDim2.fromOffset(90, 18), Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = C.accent2, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 7 })
        local track = new("Frame", { Position = UDim2.new(0, 12, 0, 39), Size = UDim2.new(1, -24, 0, 6), BackgroundColor3 = C.off, ZIndex = 7 }, r)
        round(track)
        local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 8 }, track)
        round(fill)
        new("UIGradient", { Color = ColorSequence.new(C.accent, C.accent2) }, fill)
        local knob = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 9 }, track)
        round(knob)
        stroke(knob, C.accent2, 2, 0)
        local function visual()
            local a = math.clamp((T[key] - min) / (max - min), 0, 1)
            fill.Size = UDim2.fromScale(a, 1)
            knob.Position = UDim2.fromScale(a, 0.5)
            val.Text = tostring(T[key]) .. (suffix or "")
        end
        visual()
        UI.sliders[#UI.sliders + 1] = visual
        local dragging = false
        local function setFrom(x)
            local a = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
            T[key] = math.floor((min + (max - min) * a) * 10 + 0.5) / 10
            visual()
        end
        local hit = new("TextButton", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 28), Size = UDim2.new(1, 0, 0, 28), Text = "", ZIndex = 10 }, r)
        hit.InputBegan:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                tune.ScrollingEnabled = false
                setFrom(i.Position.X)
            end
        end)
        bind(UserInputService.InputChanged, function(i)
            if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then setFrom(i.Position.X) end
        end)
        bind(UserInputService.InputEnded, function(i)
            if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
                dragging = false
                tune.ScrollingEnabled = true
            end
        end)
    end
    slider(1, "Fling sensitivity (lower = stricter)", 60, 300, "FlingVel", " st/s")
    slider(2, "Spin limit", 20, 200, "SpinVel", " rad/s")
    slider(3, "Bang detection time", 0.5, 6, "BangTime", " s")
    slider(4, "Bang detection distance", 2, 8, "BangDist", " st")
    slider(5, "Bang escape distance", 5, 30, "Escape", " st")
    slider(6, "Teleport threshold", 30, 300, "TpDist", " st")

    ------------------------------------------------ LOGS
    local logs = makePage("Logs", true)
    UI.logs = logs
    button(logs, -999999, "🗑  Clear logs", C.panel2, function()
        for _, c in ipairs(logs:GetChildren()) do
            if c:IsA("Frame") then c:Destroy() end
        end
    end, 32)

    ------------------------------------------------ INFO
    local info = makePage("Info", true)
    local it = lbl(info, {
        Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 0.2, BackgroundColor3 = C.panel,
        Text = "AEGIS SHIELD v2.0 — LEGENDARY EDITION\n\n• Toggle the menu with RightShift or the shield button.\n• Everything runs on YOUR client: it neutralizes physics abuse, removes foreign welds/constraints, disables other players' collisions and hides harassers.\n• It never fires remotes, hooks game functions or spoofs anything.\n• Things the server fully controls can't be blocked from the client.\n• If a game's own mechanics get affected (launchers, teleports), pick a RELAXED preset or turn the matching option off.\n• Use Anti-Teleport / Anti-Freeze only when needed.",
        TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 6,
    })
    corner(it, 12)
    new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 12), PaddingBottom = UDim.new(0, 12) }, it)

    ------------------------------------------------ status refresh
    function refreshStatus()
        local on = S.Master
        if UI.pillText then
            UI.pillText.Text = on and "PROTECTED" or "DISABLED"
            tween(UI.pillText, 0.3, { TextColor3 = on and C.good or C.bad })
            tween(UI.pillDot, 0.3, { BackgroundColor3 = on and C.good or C.bad })
            tween(UI.pillStroke, 0.3, { Color = on and C.good or C.bad })
        end
        if UI.masterText then
            UI.masterText.Text = on and "⚡  SHIELD ARMED  •  TAP TO DISABLE" or "⛔  SHIELD DISABLED  •  TAP TO ARM"
            UI.masterGrad.Enabled = on
            UI.masterBtn.BackgroundColor3 = on and Color3.new(1, 1, 1) or C.off
        end
        if UI.renderers.Master then UI.renderers.Master(true) end
        applyTrip()
    end

    ------------------------------------------------ live update loop
    local fps, acc, lastLvl = 60, 0, nil
    bind(RunService.RenderStepped, function(dt)
        if dt > 0 then fps = fps * 0.92 + (1 / dt) * 0.08 end
    end)
    local function threatState()
        local now, n = os.clock(), 0
        for i = #recent, 1, -1 do
            if now - recent[i] > 8 then table.remove(recent, i) else n += 1 end
        end
        if not S.Master then return "OFF", C.dim, "Shield disabled" end
        if n == 0 then return "SAFE", C.good, "No threats detected" end
        if n < 3 then return "ALERT", C.warn, "Suspicious activity blocked" end
        return "DANGER", C.bad, "Under attack — shield holding"
    end
    local function radarUpdate()
        if not (hrp and hrp.Parent) then return 0 end
        local cam = workspace.CurrentCamera
        if not cam then return 0 end
        local lv = cam.CFrame.LookVector
        local look = Vector3.new(lv.X, 0, lv.Z)
        look = look.Magnitude > 0.01 and look.Unit or Vector3.new(0, 0, -1)
        local right = Vector3.new(-look.Z, 0, look.X)
        local RANGE, nearby, seen = 60, 0, {}
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP then
                local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
                if r then
                    local off = r.Position - hrp.Position
                    local d = off.Magnitude
                    if d < RANGE then nearby += 1 end
                    local x, y = off:Dot(right), -off:Dot(look)
                    local len = math.sqrt(x * x + y * y)
                    local k = math.min(len, RANGE) / RANGE
                    local nx, ny = 0, 0
                    if len > 0 then nx, ny = x / len * k * (RADIUS - 4), y / len * k * (RADIUS - 4) end
                    local dot = UI.radarDots[p] or makeDot(p)
                    dot.Position = UDim2.new(0.5, nx, 0.5, ny)
                    local threat = (bangT[p] or 0) > 0.4 or r.AssemblyLinearVelocity.Magnitude > T.FlingVel * 0.8 or (ghostUntil[p] and ghostUntil[p] > os.clock())
                    dot.BackgroundColor3 = threat and C.bad or (d < 15 and C.warn or C.accent2)
                    dot.BackgroundTransparency = (len > RANGE) and 0.6 or 0
                    dot.Visible = true
                    seen[p] = true
                end
            end
        end
        for p, d in pairs(UI.radarDots) do if not seen[p] then d.Visible = false end end
        return nearby
    end
    bind(RunService.Heartbeat, function(dt)
        acc += dt
        if acc < 0.2 then return end
        acc = 0
        if not Main.Parent then return end
        local up = math.floor(os.clock() - stats.start)
        local up2 = string.format("%02d:%02d", math.floor(up / 60), up % 60)
        UI.sideBlocked.Text = tostring(stats.blocked)
        UI.sideUptime.Text = "UPTIME " .. up2
        UI.fps.Text = math.floor(fps) .. " FPS"
        if isOpen then
            UI.sBlocked.Text = tostring(stats.blocked)
            UI.sUptime.Text = up2
            UI.sFps.Text = tostring(math.floor(fps))
            local near = 0
            if current == "Dashboard" then near = radarUpdate() end
            UI.sNear.Text = tostring(near)
            local txt, col, sub = threatState()
            if txt ~= lastLvl then
                lastLvl = txt
                UI.orbText.Text = txt
                UI.orbSub.Text = sub
                tween(UI.orbText, 0.3, { TextColor3 = col })
                tween(UI.coreStroke, 0.3, { Color = col })
                for _, f in ipairs(UI.glowLayers) do tween(f, 0.3, { BackgroundColor3 = col }) end
            end
        end
    end)

    ------------------------------------------------ drag
    local dragging, dragStart, startPos = false, nil, nil
    header.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging, dragStart, startPos = true, i.Position, Root.Position
            i.Changed:Connect(function() if i.UserInputState == Enum.UserInputState.End then dragging = false end end)
        end
    end)
    bind(UserInputService.InputChanged, function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - dragStart
            Root.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)

    ------------------------------------------------ open / close
    local function setOpen(open)
        if open == isOpen then return end
        isOpen = open
        if open then
            Root.Visible = true
            tween(rootScale, 0.55, { Scale = 1 }, Enum.EasingStyle.Back)
            tween(Main, 0.4, { GroupTransparency = 0 })
            for i, g in ipairs(glows) do tween(g, 0.6, { BackgroundTransparency = glowTr[i] }) end
        else
            tween(rootScale, 0.3, { Scale = 0.85 })
            tween(Main, 0.3, { GroupTransparency = 1 })
            for _, g in ipairs(glows) do tween(g, 0.3, { BackgroundTransparency = 1 }) end
            task.delay(0.32, function() if not isOpen and Root.Parent then Root.Visible = false end end)
        end
    end

    local function unload()
        for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
        for p in pairs(ghosted) do
            local c = p.Character
            if c then
                for _, d in ipairs(c:GetDescendants()) do
                    if d:IsA("BasePart") then d.LocalTransparencyModifier = 0 end
                end
                local h = c:FindFirstChildOfClass("Humanoid")
                if h then pcall(function() h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer end) end
            end
        end
        S.Master = false
        applyTrip()
        gui:Destroy()
        env.__AegisUnload = nil
    end
    env.__AegisUnload = unload

    hbtn("—", -44, C.warn, function() setOpen(false) end)
    hbtn("✕", -10, C.bad, unload)

    -- floating button
    local fb = new("TextButton", {
        Position = UDim2.new(0, 12, 0.5, -24), Size = UDim2.fromOffset(48, 48), BackgroundColor3 = C.panel,
        Text = "🛡", TextSize = 24, Font = Enum.Font.GothamBold, TextColor3 = C.text, AutoButtonColor = false, ZIndex = 30,
    }, gui)
    round(fb)
    glowStroke(fb, 2.5, 200)
    loop(fb, 1.4, { Size = UDim2.fromOffset(52, 52) })
    fb.MouseButton1Click:Connect(function() setOpen(not isOpen) end)
    bind(UserInputService.InputBegan, function(i, gp)
        if not gp and i.KeyCode == Enum.KeyCode.RightShift then setOpen(not isOpen) end
    end)

    selectTab("Dashboard")
    refreshStatus()
    setOpen(true)
    notify("Aegis Shield", "All protections armed. Stay safe!", C.good)
end

---------------------------------------------------------------------
-- START
---------------------------------------------------------------------
task.spawn(function()
    runLoader()
    buildMain()
end)
