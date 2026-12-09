--[[
    ╔════════════════════════════════════════════════════╗
    ║        A E G I S   S H I E L D   v2.1              ║
    ║        LEGENDARY EDITION — client-side protection  ║
    ╚════════════════════════════════════════════════════╝
    • Toggle menu: RightShift  (or the floating shield button)
    • Drag the window by its header, drag the floating button anywhere.
    • X button = confirmation popup (CLOSE / NO).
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
        BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = Color3.fromRGB(255, 255, 255),
        TextXAlignment = Enum.TextXAlignment.Left, Text = "",
    }
    for k, v in pairs(t) do d[k] = v end
    return new("TextLabel", d, parent)
end

-- brighter palette
local C = {
    bg     = Color3.fromRGB(26, 22, 62),
    panel  = Color3.fromRGB(50, 44, 104),
    panel2 = Color3.fromRGB(84, 74, 160),
    accent = Color3.fromRGB(176, 118, 255),
    accent2= Color3.fromRGB(44, 236, 255),
    gold   = Color3.fromRGB(255, 216, 105),
    good   = Color3.fromRGB(72, 255, 172),
    bad    = Color3.fromRGB(255, 88, 118),
    warn   = Color3.fromRGB(255, 202, 82),
    text   = Color3.fromRGB(255, 255, 255),
    dim    = Color3.fromRGB(198, 192, 236),
    off    = Color3.fromRGB(88, 80, 136),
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
local stats = { blocked = 0, start = os.clock(), last = -100 }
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

-- draggable helper (no click action)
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
        Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = C.panel, GroupTransparency = 1, BorderSizePixel = 0, ZIndex = 51,
    }, toastHolder)
    corner(t, 10)
    stroke(t, col, 1.5, 0.1)
    local sc = new("UIScale", { Scale = 0.8 }, t)
    new("Frame", { Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = col, BorderSizePixel = 0, ZIndex = 52 }, t)
    lbl(t, { Position = UDim2.fromOffset(14, 6), Size = UDim2.new(1, -20, 0, 18), Text = title, Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = col, ZIndex = 52 })
    lbl(t, { Position = UDim2.fromOffset(14, 26), Size = UDim2.new(1, -20, 0, 26), Text = text, TextSize = 11, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 52 })
    tween(t, 0.35, { GroupTransparency = 0 })
    tween(sc, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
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
-- LOADING SCREEN  —  "THE AEGIS ASCENSION"  (bright & vivid)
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

local function rise(parent, col, count, z)
    for i = 1, count do
        task.spawn(function()
            task.wait(math.random() * 4)
            local d = new("Frame", {
                Size = UDim2.fromOffset(math.random(2, 5), math.random(2, 5)), BackgroundColor3 = col,
                BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = z or 2,
            }, parent)
            round(d)
            while d.Parent and gui.Parent do
                local x = math.random()
                d.Position = UDim2.fromScale(x, 1.03)
                d.BackgroundTransparency = 0.25
                local t = math.random(40, 90) / 10
                tween(d, t, { Position = UDim2.fromScale(x + (math.random() - 0.5) * 0.15, -0.05), BackgroundTransparency = 1 }, Enum.EasingStyle.Linear)
                task.wait(t)
            end
        end)
    end
end

local function runLoader()
    local vp = (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or Vector2.new(900, 500)
    local L = new("CanvasGroup", {
        Name = "Loader", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0, ZIndex = 100, Active = true,
    }, gui)
    local bgG = new("UIGradient", {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(52, 34, 150)),
            ColorSequenceKeypoint.new(0.5, Color3.fromRGB(112, 48, 196)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(24, 128, 214)),
        }), Rotation = 40,
    }, L)
    spin(bgG, 6)

    -- aurora blobs (bright, clearly visible)
    local a1 = orb(L, Color3.fromRGB(255, 96, 210), 860, UDim2.fromScale(0.12, 0.25), 9, 0.93, 1)
    local a2 = orb(L, C.accent2, 780, UDim2.fromScale(0.88, 0.78), 9, 0.93, 1)
    local a3 = orb(L, C.gold, 620, UDim2.fromScale(0.75, 0.12), 8, 0.95, 1)
    loop(a1, 6, { Position = UDim2.fromScale(0.34, 0.55) })
    loop(a2, 7.5, { Position = UDim2.fromScale(0.62, 0.38) })
    loop(a3, 5, { Position = UDim2.fromScale(0.35, 0.3) })

    -- parallax starfield
    local stars = {}
    for i = 1, 60 do
        local layer = (i % 3) + 1
        local x, y = math.random(), math.random()
        local f = new("Frame", {
            Size = UDim2.fromOffset(layer + 1, layer + 1), Position = UDim2.fromScale(x, y),
            BackgroundColor3 = (i % 5 == 0) and C.gold or Color3.new(1, 1, 1),
            BackgroundTransparency = 0.05 + math.random() * 0.3, BorderSizePixel = 0, ZIndex = 2,
        }, L)
        round(f)
        stars[#stars + 1] = { f = f, x = x, y = y, v = 0.004 * layer }
        loop(f, 0.8 + math.random() * 1.8, { BackgroundTransparency = 0.85 })
    end
    rise(L, C.gold, 18, 3)
    rise(L, Color3.new(1, 1, 1), 12, 3)

    -- HUD corner brackets
    local function bracket(ax, ay)
        local h = new("Frame", {
            AnchorPoint = Vector2.new(ax, ay), Position = UDim2.new(ax, ax == 0 and 22 or -22, ay, ay == 0 and 22 or -22),
            Size = UDim2.fromOffset(38, 38), BackgroundTransparency = 1, ZIndex = 6,
        }, L)
        for _, sz in ipairs({ UDim2.new(1, 0, 0, 3), UDim2.new(0, 3, 1, 0) }) do
            local f = new("Frame", {
                AnchorPoint = Vector2.new(ax, ay), Position = UDim2.fromScale(ax, ay), Size = sz,
                BackgroundColor3 = C.gold, BackgroundTransparency = 1, BorderSizePixel = 0,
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

    -- rotating sunburst behind the emblem
    local burst = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(350, 225), Size = UDim2.fromOffset(1600, 1600),
        BackgroundTransparency = 1, ZIndex = 3,
    }, stage)
    for i = 0, 7 do
        local ray = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(64, 1600),
            Rotation = i * 22.5, BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.78, BorderSizePixel = 0, ZIndex = 3,
        }, burst)
        new("UIGradient", {
            Rotation = 90,
            Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1),
            }),
        }, ray)
    end
    spin(burst, 7)
    local burstScale = new("UIScale", { Scale = 0.2 }, burst)
    tween(burstScale, 1.6, { Scale = 1 }, Enum.EasingStyle.Quad)

    -- the emblem
    local E = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(350, 225), Size = UDim2.fromOffset(260, 260),
        BackgroundTransparency = 1, ZIndex = 5,
    }, stage)
    local eScale = new("UIScale", { Scale = 0.3 }, E)
    local core = orb(E, Color3.fromRGB(190, 255, 255), 200, UDim2.fromScale(0.5, 0.5), 9, 0.93, 5)
    loop(core, 1.2, { Size = UDim2.fromOffset(236, 236) })

    local ticks = {}
    for i = 0, 71 do
        local a = math.rad(i * 5)
        local major = (i % 6 == 0)
        ticks[i + 1] = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, math.sin(a) * 124, 0.5, -math.cos(a) * 124),
            Size = UDim2.fromOffset(major and 4 or 2, major and 16 or 10), Rotation = i * 5,
            BackgroundColor3 = Color3.fromRGB(120, 108, 210), BorderSizePixel = 0, ZIndex = 6,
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
    shape(150, 16, 0, 3)
    shape(150, -16, 30, 3)
    shape(150, 10, 60, 2)
    local ring = shape(106, 0, 0, 4); round(ring)
    local ring2 = shape(200, 0, 0, 2); round(ring2)

    local disc = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(98, 98),
        BackgroundColor3 = Color3.fromRGB(30, 20, 84), BackgroundTransparency = 0.1, BorderSizePixel = 0, ZIndex = 7,
    }, E)
    round(disc)
    local pct = lbl(E, {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.47), Size = UDim2.fromOffset(110, 44),
        Text = "0%", Font = Enum.Font.GothamBlack, TextSize = 32, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 8,
    })
    lbl(E, {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.6), Size = UDim2.fromOffset(110, 14),
        Text = "INTEGRITY", Font = Enum.Font.GothamBold, TextSize = 9, TextColor3 = C.accent2, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 8,
    })

    -- orbiting sparks
    local sparks = {}
    for i = 1, 9 do
        local sz = 5 + (i % 3) * 2
        local d = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(sz, sz), BorderSizePixel = 0,
            BackgroundColor3 = (i % 2 == 0) and C.gold or Color3.new(1, 1, 1), ZIndex = 9,
        }, E)
        round(d)
        sparks[i] = { d = d, a = math.random() * 6.28, r = 98 + (i % 3) * 24, s = ((i % 2 == 0) and 1 or -1) * (0.8 + i * 0.13) }
    end

    local loadConn
    loadConn = RunService.RenderStepped:Connect(function(dt)
        for _, s in ipairs(stars) do
            s.x -= s.v * dt * 4
            if s.x < -0.02 then s.x = 1.02 end
            s.f.Position = UDim2.fromScale(s.x, s.y)
        end
        for _, o in ipairs(sparks) do
            o.a += o.s * dt
            o.d.Position = UDim2.new(0.5, math.cos(o.a) * o.r, 0.5, math.sin(o.a) * o.r)
        end
    end)
    conns[#conns + 1] = loadConn

    -- title: letters slam in one by one
    local function letters(text, y, size)
        local h = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(350, y), Size = UDim2.fromOffset(700, size + 12),
            BackgroundTransparency = 1, ZIndex = 8,
        }, stage)
        new("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
            VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder,
        }, h)
        local out = {}
        for i = 1, #text do
            local ch = text:sub(i, i)
            local l = lbl(h, {
                Size = UDim2.fromOffset(ch == " " and 18 or math.floor(size * 0.82), size + 8), Text = ch, Font = Enum.Font.GothamBlack,
                TextSize = size, TextXAlignment = Enum.TextXAlignment.Center, TextTransparency = 1, LayoutOrder = i, ZIndex = 9,
            })
            new("UIGradient", { Color = ColorSequence.new(Color3.new(1, 1, 1), C.gold), Rotation = 90 }, l)
            local sc = new("UIScale", { Scale = 2.4 }, l)
            local st = new("UIStroke", { Color = Color3.fromRGB(58, 22, 124), Thickness = 2.5, Transparency = 1 }, l)
            out[i] = { l = l, sc = sc, st = st }
        end
        return out
    end

    local title = letters("AEGIS SHIELD", 418, 40)
    local sub = lbl(stage, {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(350, 458), Size = UDim2.fromOffset(700, 18),
        Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 8,
    })
    new("UIStroke", { Color = Color3.fromRGB(58, 22, 124), Thickness = 1.5 }, sub)
    local status = lbl(stage, {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(350, 490), Size = UDim2.fromOffset(700, 18),
        Font = Enum.Font.Code, TextSize = 13, TextColor3 = Color3.new(1, 1, 1), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 8,
    })
    new("UIStroke", { Color = Color3.fromRGB(58, 22, 124), Thickness = 1.5 }, status)

    local barBg = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(350, 526), Size = UDim2.fromOffset(360, 8),
        BackgroundColor3 = Color3.fromRGB(30, 18, 90), BackgroundTransparency = 0.25, BorderSizePixel = 0, ZIndex = 8,
    }, stage)
    round(barBg)
    stroke(barBg, Color3.new(1, 1, 1), 1.5, 0.5)
    local barFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 9 }, barBg)
    round(barFill)
    new("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, C.accent), ColorSequenceKeypoint.new(0.5, C.accent2), ColorSequenceKeypoint.new(1, C.gold) }) }, barFill)
    local head = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(16, 16),
        BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 10,
    }, barBg)
    round(head); stroke(head, C.gold, 2.5, 0)
    loop(head, 0.5, { Size = UDim2.fromOffset(22, 22) })

    -- progress driver
    local nv = new("NumberValue", { Value = 0 })
    local litN = 0
    nv.Changed:Connect(function(v)
        pct.Text = math.floor(v * 100) .. "%"
        barFill.Size = UDim2.fromScale(v, 1)
        head.Position = UDim2.fromScale(v, 0.5)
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

    tween(eScale, 1.2, { Scale = 1 }, Enum.EasingStyle.Back)
    for i, o in ipairs(title) do
        task.delay(0.7 + i * 0.07, function()
            if not o.l.Parent then return end
            tween(o.sc, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
            tween(o.l, 0.3, { TextTransparency = 0 })
            tween(o.st, 0.3, { Transparency = 0.1 })
        end)
    end
    task.spawn(function() task.wait(1.2); decrypt(sub, "L E G E N D A R Y   P R O T E C T I O N", 1.2) end)
    task.wait(0.9)
    for idx, st in ipairs(steps) do
        task.spawn(decrypt, status, string.format("[ %02d / %02d ]  %s", idx, #steps, st[1]), 0.45)
        tween(nv, 0.7, { Value = st[2] }, Enum.EasingStyle.Quint)
        task.wait(0.75)
    end

    -- finale
    status.TextColor3 = C.good
    task.spawn(decrypt, status, "[ OK ]  SHIELD ONLINE", 0.4)
    for _, t in ipairs(ticks) do t.BackgroundColor3 = Color3.new(1, 1, 1) end
    for k = 1, 3 do
        task.delay((k - 1) * 0.14, function()
            local wave = new("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(230, 230),
                BackgroundTransparency = 1, ZIndex = 7,
            }, E)
            round(wave)
            local ws = stroke(wave, (k == 2) and C.gold or Color3.new(1, 1, 1), 5 - k, 0)
            tween(wave, 1, { Size = UDim2.fromOffset(2600, 2600) }, Enum.EasingStyle.Quad)
            tween(ws, 1, { Transparency = 1 })
            task.delay(1.05, function() wave:Destroy() end)
        end)
    end
    local flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 30 }, L)
    tween(flash, 0.12, { BackgroundTransparency = 0.35 })
    task.wait(0.14)
    tween(flash, 0.6, { BackgroundTransparency = 1 })
    task.wait(0.55)
    tween(eScale, 0.7, { Scale = 3 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
    tween(burstScale, 0.7, { Scale = 2 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
    tween(L, 0.7, { GroupTransparency = 1 })
    task.wait(0.75)
    loadConn:Disconnect()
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
    stats.last = os.clock()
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
local refreshStatus, setOpen, askClose

local function paintOrb()
    if not UI.orbText then return end
    local alert = S.Master and (os.clock() - stats.last < 3)
    local state = (not S.Master and "off") or (alert and "alert") or "safe"
    if UI.orbState == state then return end
    UI.orbState = state
    local col = (state == "off" and C.bad) or (state == "alert" and C.warn) or C.good
    UI.orbText.Text = (state == "off" and "OFF") or (state == "alert" and "BLOCK") or "SAFE"
    UI.orbText.TextColor3 = col
    tween(UI.coreStroke, 0.3, { Color = col })
    for _, f in ipairs(UI.glowLayers) do tween(f, 0.3, { BackgroundColor3 = col }) end
end

local function buildMain()
    local vp = (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or Vector2.new(900, 500)
    local W = math.min(580, vp.X - 16)
    local H = math.min(380, vp.Y - 16)

    Root = new("Frame", {
        Name = "Root", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(W, H), BackgroundTransparency = 1, Visible = false, ZIndex = 10,
    }, gui)
    rootScale = new("UIScale", { Scale = 0.8 }, Root)

    -- layered outer glow
    UI.glows, UI.glowTr = {}, {}
    for i, ex in ipairs({ 10, 24, 42 }) do
        local g = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, ex, 1, ex),
            BackgroundColor3 = (i == 2) and C.accent2 or C.accent, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 1,
        }, Root)
        corner(g, 16 + ex / 2)
        UI.glows[i], UI.glowTr[i] = g, 0.88 + i * 0.02
    end

    Main = new("CanvasGroup", {
        Name = "Main", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1),
        GroupTransparency = 1, BorderSizePixel = 0, ZIndex = 2,
    }, Root)
    corner(Main, 16)
    local bgGrad = new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(38, 30, 96), Color3.fromRGB(92, 44, 150)), Rotation = 45 }, Main)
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
                d.BackgroundTransparency = 0.4
                local t = math.random(60, 110) / 10
                tween(d, t, { Position = UDim2.fromScale(x, -0.05), BackgroundTransparency = 1 }, Enum.EasingStyle.Linear)
                task.wait(t)
            end
        end)
    end

    ------------------------------------------------ header
    local header = new("Frame", { Size = UDim2.new(1, 0, 0, 48), BackgroundTransparency = 1, ZIndex = 5, ClipsDescendants = true }, Main)
    makeDraggable(header, Root)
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
    lbl(header, { Position = UDim2.fromOffset(52, 26), Size = UDim2.fromOffset(190, 14), Text = "LEGENDARY EDITION • v2.1", Font = Enum.Font.GothamMedium, TextSize = 9, TextColor3 = C.gold, ZIndex = 6 })

    -- status pill
    local pillF = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -82, 0.5, 0), Size = UDim2.fromOffset(112, 24), BackgroundColor3 = C.panel, ZIndex = 6 }, header)
    round(pillF)
    UI.pillStroke = stroke(pillF, C.good, 1.2, 0.1)
    UI.pillDot = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = C.good, BorderSizePixel = 0, ZIndex = 7 }, pillF)
    round(UI.pillDot)
    loop(UI.pillDot, 0.8, { BackgroundTransparency = 0.7 })
    UI.pillText = lbl(pillF, { Position = UDim2.fromOffset(25, 0), Size = UDim2.new(1, -28, 1, 0), Text = "PROTECTED", Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = C.good, ZIndex = 7 })
    UI.fps = lbl(header, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -202, 0.5, 0), Size = UDim2.fromOffset(60, 14), Text = "-- FPS", Font = Enum.Font.Code, TextSize = 10, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6 })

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
    hbtn("✕", -10, C.bad, function() askClose() end)
    hbtn("–", -44, C.gold, function() setOpen(false) end)

    -- header shimmer
    task.spawn(function()
        while Main.Parent and gui.Parent do
            task.wait(3.5)
            if not Main.Parent then break end
            local sh = new("Frame", { Size = UDim2.new(0, 90, 1, 0), Position = UDim2.new(0, -100, 0, 0), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.8, BorderSizePixel = 0, ZIndex = 5 }, header)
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
    local hl = new("Frame", { Size = UDim2.new(1, 0, 0, TAB_H), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.65, BorderSizePixel = 0, ZIndex = 5 }, holder)
    corner(hl, 10)
    new("UIGradient", { Color = ColorSequence.new(C.accent, C.accent2) }, hl)
    stroke(hl, C.accent2, 1, 0.4)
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
        pg.Position = UDim2.fromOffset(0, 18)
        pg.GroupTransparency = 1
        pg.Visible = true
        tween(pg, 0.45, { Position = UDim2.fromOffset(0, 0), GroupTransparency = 0 }, Enum.EasingStyle.Back)
        for i, t in ipairs(TABS) do
            local on = (t[1] == name)
            tween(tabBtns[t[1]], 0.25, { TextColor3 = on and C.text or C.dim })
            if on then tween(hl, 0.45, { Position = UDim2.fromOffset(0, (i - 1) * TAB_STEP) }, Enum.EasingStyle.Back) end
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
    local sc = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -10), Size = UDim2.new(1, -16, 0, 64), BackgroundColor3 = C.panel, BackgroundTransparency = 0.15, ZIndex = 5 }, side)
    corner(sc, 10)
    stroke(sc, C.panel2, 1, 0.1)
    lbl(sc, { Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 0, 12), Text = "THREATS BLOCKED", Font = Enum.Font.GothamBold, TextSize = 8, TextColor3 = C.dim, ZIndex = 6 })
    UI.sideBlocked = lbl(sc, { Position = UDim2.fromOffset(10, 18), Size = UDim2.new(1, -20, 0, 26), Text = "0", Font = Enum.Font.GothamBlack, TextSize = 24, TextColor3 = C.accent2, ZIndex = 6 })
    UI.sideUptime = lbl(sc, { Position = UDim2.fromOffset(10, 46), Size = UDim2.new(1, -20, 0, 12), Text = "UPTIME 00:00", Font = Enum.Font.Code, TextSize = 9, TextColor3 = C.dim, ZIndex = 6 })

    ------------------------------------------------ shared widgets
    local function card(parent, pos, size)
        local f = new("Frame", { Position = pos, Size = size, BackgroundColor3 = C.panel, BackgroundTransparency = 0.2, BorderSizePixel = 0, ZIndex = 5 }, parent)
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
    local _, glowLayers = orb(oc, C.good, 130, UDim2.new(0.5, 0, 0.5, -4), 7, 0.93, 5)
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
    UI.RADIUS = RADIUS
    local rad = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 6), Size = UDim2.fromOffset(RADIUS * 2, RADIUS * 2), BackgroundColor3 = Color3.fromRGB(16, 30, 64), ZIndex = 6 }, rc)
    round(rad); stroke(rad, C.accent2, 1.5, 0.1)
    for _, s in ipairs({ 0.66, 0.33 }) do
        local rr = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(s, s), BackgroundTransparency = 1, ZIndex = 7 }, rad)
        round(rr); stroke(rr, C.accent2, 1, 0.65)
    end
    new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = C.accent2, BackgroundTransparency = 0.7, BorderSizePixel = 0, ZIndex = 7 }, rad)
    new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = C.accent2, BackgroundTransparency = 0.7, BorderSizePixel = 0, ZIndex = 7 }, rad)
    local sweep = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 2, 1, 0), BackgroundColor3 = C.good, BackgroundTransparency = 0.15, BorderSizePixel = 0, ZIndex = 8 }, rad)
    spin(sweep, 140)
    local me = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(7, 7), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 10 }, rad)
    round(me)
    UI.radarDots = {}
    UI.makeDot = function(p)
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
    UI.masterText = lbl(mb, { Size = UDim2.fromScale(1, 1), Text = "", Font = Enum.Font.GothamBlack, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 7 })
    new("UIStroke", { Color = Color3.fromRGB(40, 20, 90), Thickness = 1.2, Transparency = 0.4 }, UI.masterText)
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
        local r = new("Frame", { Size = UDim2.new(1, -6, 0, 56), BackgroundColor3 = C.panel, BackgroundTransparency = 0.15, LayoutOrder = i, BorderSizePixel = 0, ZIndex = 6 }, prot)
        corner(r, 12)
        local st = stroke(r, C.panel2, 1, 0.1)
        hover(r, st)
        local ib = new("Frame", { Position = UDim2.fromOffset(10, 9), Size = UDim2.fromOffset(38, 38), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 7 }, r)
        corner(ib, 10)
        new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(110, 70, 200), Color3.fromRGB(0, 150, 190)), Rotation = 45 }, ib)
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
        { "RELAXED",  C.good,   { FlingVel = 180, SpinVel = 80, BangTime = 3,   BangDist = 3,   Escape = 12, TpDist = 120 } },
        { "BALANCED", C.accent, { FlingVel = 120, SpinVel = 50, BangTime = 2,   BangDist = 3.5, Escape = 14, TpDist = 80 } },
        { "STRICT",   C.bad,    { FlingVel = 80,  SpinVel = 30, BangTime = 1.5, BangDist = 4.5, Escape = 18, TpDist = 50 } },
    }
    local prow = new("Frame", { Size = UDim2.new(1, -6, 0, 38), BackgroundTransparency = 1, LayoutOrder = 0, ZIndex = 6 }, tune)
    new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, prow)
    for i, p in ipairs(PRESETS) do
        local b = new("TextButton", {
            Size = UDim2.new(1 / 3, -4, 1, 0), BackgroundColor3 = p[2], Text = p[1], Font = Enum.Font.GothamBold, TextSize = 12,
            TextColor3 = Color3.new(1, 1, 1), AutoButtonColor = false, LayoutOrder = i, ZIndex = 7,
        }, prow)
        corner(b, 10)
        b.MouseEnter:Connect(function() tween(b, 0.15, { BackgroundTransparency = 0.25 }) end)
        b.MouseLeave:Connect(function() tween(b, 0.15, { BackgroundTransparency = 0 }) end)
        b.MouseButton1Click:Connect(function()
            for k, v in pairs(p[3]) do if UI.sliders[k] then UI.sliders[k](v) end end
            notify("🎚 Preset", p[1] .. " preset applied", p[2])
        end)
    end

    local function slider(order, name, key, min, max, step, fmt)
        local r = new("Frame", { Size = UDim2.new(1, -6, 0, 54), BackgroundColor3 = C.panel, BackgroundTransparency = 0.15, LayoutOrder = order, BorderSizePixel = 0, ZIndex = 6 }, tune)
        corner(r, 12)
        local st = stroke(r, C.panel2, 1, 0.1)
        hover(r, st)
        lbl(r, { Position = UDim2.fromOffset(14, 7), Size = UDim2.new(1, -120, 0, 16), Text = name, Font = Enum.Font.GothamBold, TextSize = 12, ZIndex = 7 })
        local val = lbl(r, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 7), Size = UDim2.fromOffset(90, 16), Text = "", Font = Enum.Font.Code, TextSize = 12, TextColor3 = C.accent2, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 7 })
        local track = new("Frame", { Position = UDim2.new(0, 14, 0, 36), Size = UDim2.new(1, -28, 0, 6), BackgroundColor3 = C.off, BorderSizePixel = 0, ZIndex = 7 }, r)
        round(track)
        local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 8 }, track)
        round(fill)
        new("UIGradient", { Color = ColorSequence.new(C.accent, C.accent2) }, fill)
        local knob = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 9 }, track)
        round(knob); stroke(knob, C.accent, 2.5, 0)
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

        local hit = new("TextButton", { Position = UDim2.new(0, 8, 0, 24), Size = UDim2.new(1, -16, 0, 30), BackgroundTransparency = 1, Text = "", ZIndex = 10 }, r)
        local dragging = false
        local function fromX(x)
            local a = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
            setV(min + (max - min) * a)
        end
        hit.InputBegan:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
                dragging = true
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
                tween(knob, 0.2, { Size = UDim2.fromOffset(16, 16) }, Enum.EasingStyle.Back)
            end
        end)
    end
    slider(1, "Fling velocity limit",  "FlingVel", 40, 400, 5,   "%d st/s")
    slider(2, "Spin limit",            "SpinVel",  10, 200, 5,   "%d rad/s")
    slider(3, "Bang detect time",      "BangTime", 0.5, 8, 0.5,  "%.1f s")
    slider(4, "Bang detect distance",  "BangDist", 2, 8, 0.5,    "%.1f st")
    slider(5, "Bang escape distance",  "Escape",   5, 40, 1,     "%d st")
    slider(6, "Teleport threshold",    "TpDist",   20, 300, 5,   "%d st")

    ------------------------------------------------ LOGS
    local logsPage = makePage("Logs", false)
    local clr = new("TextButton", {
        Size = UDim2.new(1, -6, 0, 30), BackgroundColor3 = C.bad, Text = "CLEAR LOGS", Font = Enum.Font.GothamBold, TextSize = 11,
        TextColor3 = Color3.new(1, 1, 1), AutoButtonColor = false, ZIndex = 6,
    }, logsPage)
    corner(clr, 9)
    clr.MouseEnter:Connect(function() tween(clr, 0.15, { BackgroundTransparency = 0.25 }) end)
    clr.MouseLeave:Connect(function() tween(clr, 0.15, { BackgroundTransparency = 0 }) end)
    local logScroll = new("ScrollingFrame", {
        Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 1, -36), BackgroundTransparency = 1, BorderSizePixel = 0,
        ScrollBarThickness = 3, ScrollBarImageColor3 = C.accent, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 5,
    }, logsPage)
    new("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, logScroll)
    UI.logs = logScroll
    clr.MouseButton1Click:Connect(function()
        for _, c in ipairs(logScroll:GetChildren()) do
            if c:IsA("Frame") then c:Destroy() end
        end
        notify("📜 Logs", "Log history cleared", C.warn)
    end)

    ------------------------------------------------ INFO
    local info = makePage("Info", true)
    local function infoCard(order, head, body)
        local f = new("Frame", { Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C.panel, BackgroundTransparency = 0.15, LayoutOrder = order, BorderSizePixel = 0, ZIndex = 6 }, info)
        corner(f, 12)
        stroke(f, C.panel2, 1, 0.1)
        new("UIPadding", { PaddingTop = UDim.new(0, 9), PaddingBottom = UDim.new(0, 9), PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, f)
        new("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, f)
        lbl(f, { Size = UDim2.new(1, 0, 0, 16), Text = head, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = C.gold, LayoutOrder = 1, ZIndex = 7 })
        lbl(f, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = body, TextSize = 11, TextColor3 = C.dim, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 2, ZIndex = 7 })
    end
    infoCard(1, "ABOUT", "Aegis Shield v2.1 — Legendary Edition.\nA client-side protection layer for your own character.")
    infoCard(2, "CONTROLS", "RightShift — open / hide menu\nFloating shield — tap to toggle, drag to move\nHeader — drag to move the window\n✕ — asks for confirmation before closing")
    infoCard(3, "SAFE BY DESIGN", "Touches only your own client. No remotes are fired, nothing is hooked, nothing is spoofed.")
    infoCard(4, "TIPS", "Use RELAXED if a game's own mechanics (launch pads, teleports) get blocked, or turn off Anti-Teleport / Anti-Freeze.")

    selectTab("Dashboard")
end

---------------------------------------------------------------------
-- Status / window control / confirm dialog / floating button
---------------------------------------------------------------------
local OK_GRAD = ColorSequence.new(Color3.fromRGB(34, 190, 130), Color3.fromRGB(44, 220, 255))
local OFF_GRAD = ColorSequence.new(Color3.fromRGB(230, 60, 100), Color3.fromRGB(255, 140, 90))

refreshStatus = function(silent)
    if not UI.pillText then return end
    local on = S.Master
    local col = on and C.good or C.bad
    UI.pillText.Text = on and "PROTECTED" or "DISABLED"
    tween(UI.pillText, 0.3, { TextColor3 = col })
    tween(UI.pillStroke, 0.3, { Color = col })
    tween(UI.pillDot, 0.3, { BackgroundColor3 = col })
    UI.masterText.Text = on and "SHIELD ACTIVE  •  TAP TO DISABLE" or "SHIELD OFFLINE  •  TAP TO ENABLE"
    UI.masterGrad.Color = on and OK_GRAD or OFF_GRAD
    if UI.renderers.Master then UI.renderers.Master(true) end
    applyTrip()
    UI.orbState = nil
    paintOrb()
    if not silent then
        notify(on and "🛡 SHIELD ONLINE" or "⚠ SHIELD OFFLINE", on and "All enabled protections are active." or "You are no longer protected!", col)
    end
end

setOpen = function(v)
    if not Root or v == isOpen then return end
    isOpen = v
    if v then
        Root.Visible = true
        rootScale.Scale = 0.75
        tween(rootScale, 0.55, { Scale = 1 }, Enum.EasingStyle.Back)
        tween(Main, 0.35, { GroupTransparency = 0 })
        for i, g in ipairs(UI.glows) do tween(g, 0.6, { BackgroundTransparency = UI.glowTr[i] }) end
    else
        tween(rootScale, 0.3, { Scale = 0.8 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
        tween(Main, 0.25, { GroupTransparency = 1 })
        for _, g in ipairs(UI.glows) do tween(g, 0.25, { BackgroundTransparency = 1 }) end
        task.delay(0.32, function() if not isOpen and Root then Root.Visible = false end end)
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
    env.__AegisUnload = nil
end
env.__AegisUnload = unload

askClose = function()
    if UI.confirm then return end
    local dim = new("TextButton", {
        Name = "ConfirmDim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1,
        Text = "", AutoButtonColor = false, ZIndex = 300,
    }, gui)
    UI.confirm = dim
    tween(dim, 0.3, { BackgroundTransparency = 0.45 })

    local box = new("CanvasGroup", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(300, 150),
        BackgroundColor3 = C.panel, GroupTransparency = 1, BorderSizePixel = 0, ZIndex = 301,
    }, dim)
    corner(box, 16)
    glowStroke(box, 2.5, 120)
    local bs = new("UIScale", { Scale = 0.6 }, box)
    local bg = new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(52, 42, 120), Color3.fromRGB(96, 46, 156)), Rotation = 60 }, box)
    box.BackgroundColor3 = Color3.new(1, 1, 1)

    lbl(box, { Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, 0, 0, 22), Text = "CLOSE AEGIS SHIELD?", Font = Enum.Font.GothamBlack, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 302 })
    lbl(box, { Position = UDim2.fromOffset(16, 46), Size = UDim2.new(1, -32, 0, 30), Text = "Protection will stop and the interface will be removed.", TextSize = 11, TextColor3 = C.dim, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 302 })

    local function dlgBtn(text, col, xScale, xOff, fn)
        local b = new("TextButton", {
            Position = UDim2.new(xScale, xOff, 1, -16), AnchorPoint = Vector2.new(0, 1), Size = UDim2.new(0.5, -22, 0, 38),
            BackgroundColor3 = col, Text = text, Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = Color3.new(1, 1, 1),
            AutoButtonColor = false, ZIndex = 303,
        }, box)
        corner(b, 10)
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

    dlgBtn("CLOSE", C.bad, 0, 16, function()
        dismiss(function()
            setOpen(false)
            if UI.float then
                tween(UI.floatScale, 0.4, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
            end
            task.delay(0.5, unload)
        end)
    end)
    dlgBtn("NO", C.accent, 0.5, 6, function() dismiss() end)

    tween(box, 0.3, { GroupTransparency = 0 })
    tween(bs, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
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
    lbl(f, { Size = UDim2.fromScale(1, 1), Text = "🛡", TextSize = 24, Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 41 })

    task.spawn(function()
        while f.Parent and gui.Parent do
            local ring = new("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(52, 52),
                BackgroundTransparency = 1, ZIndex = 39,
            }, f)
            round(ring)
            local rs = stroke(ring, C.accent2, 2.5, 0.1)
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
            i.Changed:Connect(function()
                if i.UserInputState == Enum.UserInputState.End then
                    dragging = false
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
    f.MouseEnter:Connect(function() tween(UI.floatScale, 0.2, { Scale = 1.12 }, Enum.EasingStyle.Back) end)
    f.MouseLeave:Connect(function() tween(UI.floatScale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back) end)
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
    UI.sideUptime.Text = "UPTIME " .. upS
    UI.sFps.Text = tostring(fps)
    UI.fps.Text = fps .. " FPS"
    UI.sFps.TextColor3 = (fps >= 50 and C.good) or (fps >= 30 and C.warn) or C.bad
    if os.clock() - stats.last < 3 and S.Master then
        UI.orbSub.Text = "Threat neutralized!"
    elseif stats.blocked > 0 then
        UI.orbSub.Text = stats.blocked .. " threats blocked"
    else
        UI.orbSub.Text = S.Master and "No threats detected" or "Shield is disabled"
    end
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
                d.BackgroundColor3 = (v.Magnitude < T.BangDist * 2.5) and C.bad or C.accent2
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
-- STARTUP
---------------------------------------------------------------------
task.spawn(function()
    buildMain()
    buildFloat()
    refreshStatus(true)
    addLog("System", "Aegis Shield initialised", C.good)
    runLoader()
    if not gui.Parent then return end
    UI.float.Visible = true
    tween(UI.floatScale, 0.6, { Scale = 1 }, Enum.EasingStyle.Back)
    setOpen(true)
    notify("🛡 AEGIS SHIELD", "Online • RightShift toggles the menu", C.good)
end)
