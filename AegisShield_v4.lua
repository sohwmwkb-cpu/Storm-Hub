--[[
    ╔════════════════════════════════════════════════════╗
    ║        A E G I S   S H I E L D   v4.0              ║
    ║        النسخة الأسطورية — حماية على جهازك فقط      ║
    ╚════════════════════════════════════════════════════╝
    • RightShift أو زر الدرع العائم لفتح / إخفاء القائمة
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
if env.__AegisUnload then pcall(env.__AegisUnload) end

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
local T = { FlingVel = 120, SpinVel = 50, BangTime = 2, BangDist = 3.5, Escape = 14, TpDist = 80, FlingerVel = 160 }
local stats = { blocked = 0, start = os.clock(), last = -100 }
local counts = {}
local recent = {}
local UI = { modLabels = {}, renderers = {}, sliders = {} }

local KIND_AR = {
    ["Anti-Fling"] = "مضاد القذف", ["Anti-Flinger"] = "مضاد القاذفين", ["Anti-Bang"] = "مضاد المضايقة",
    ["Anti-Attach"] = "مضاد الالتصاق", ["Anti-BodyMover"] = "مضاد المحركات", ["Anti-Sit"] = "مضاد الجلوس",
    ["Anti-Void"] = "مضاد الهاوية", ["Anti-Anchor"] = "مضاد التجميد", ["Anti-Freeze"] = "مضاد الشلل",
    ["Anti-Teleport"] = "مضاد النقل", ["Anti-Camera"] = "مضاد خطف الكاميرا",
}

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
    local sc = new("UIScale", { Scale = 0.8 }, t)
    new("Frame", { Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = col, BorderSizePixel = 0, ZIndex = 52 }, t)
    lbl(t, { Position = UDim2.fromOffset(14, 5), Size = UDim2.new(1, -20, 0, 20), Text = title, Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = col, ZIndex = 52 })
    lbl(t, { Position = UDim2.fromOffset(14, 27), Size = UDim2.new(1, -20, 0, 28), Text = text, TextSize = 11, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 52 })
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
-- LOADING SCREEN v4 — "تشكيل الدرع الأسطوري"
-- نجوم تنجرف وتتحول لخطوط سرعة، شظايا طاقة تتجمع من أطراف الشاشة،
-- صواعق، مذنّب يدور، والدرع يتشكل ويمتلئ بالذهب. عند 100% ينفجر
-- وتعبر داخل الشاشة إلى القائمة.
---------------------------------------------------------------------
local LOADER

local function runLoader()
    local vp = (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or Vector2.new(1000, 560)
    local u = math.clamp(math.min(vp.X / 900, vp.Y / 520), 0.55, 1.7)
    local function P(n) return math.floor(n * u + 0.5) end
    local diag = math.sqrt(vp.X * vp.X + vp.Y * vp.Y)
    local CXp, CYp = vp.X / 2, vp.Y * 0.5
    local s = P(150)
    local finale, warp = false, 0

    local L = new("CanvasGroup", {
        Name = "Loader", Size = UDim2.fromScale(1, 1), BackgroundColor3 = RGB(60, 44, 190),
        GroupTransparency = 1, BorderSizePixel = 0, ZIndex = 100, Active = true,
    }, gui)
    LOADER = L

    -- 1) cosmic background
    local bg = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 1 }, L)
    local bgG = new("UIGradient", { Color = ColorSequence.new({ KP(0, RGB(58, 42, 190)), KP(0.55, RGB(146, 66, 232)), KP(1, RGB(248, 104, 198)) }), Rotation = 60 }, bg)
    spin(bgG, 9)

    for i, cfg in ipairs({ { 0.22, C.accent2, -9 }, { 0.5, C.accent, 7 }, { 0.8, C.gold, -5 } }) do
        local band = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, cfg[1]), Size = UDim2.new(1.9, 0, 0, P(170)),
            Rotation = cfg[3], BackgroundColor3 = cfg[2], BackgroundTransparency = 0.74, BorderSizePixel = 0, ZIndex = 2,
        }, L)
        new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NK(0, 1), NK(0.5, 0), NK(1, 1) }) }, band)
        loop(band, 3.5 + i * 1.2, { Position = UDim2.fromScale(0.5 + ((i % 2 == 0) and 0.07 or -0.07), cfg[1] + 0.05), Rotation = -cfg[3] })
    end

    local stars = {}
    for i = 1, 90 do
        local layer = (i % 3) + 1
        local sz = P(1 + layer)
        local st = new("Frame", {
            Position = UDim2.fromScale(math.random(), math.random()), Size = UDim2.fromOffset(sz, sz),
            BackgroundColor3 = (i % 6 == 0) and C.gold or Color3.new(1, 1, 1), BackgroundTransparency = math.random() * 0.4,
            BorderSizePixel = 0, ZIndex = 3,
        }, L)
        if i % 2 == 0 then loop(st, 0.5 + math.random() * 1.5, { BackgroundTransparency = 0.9 }) end
        stars[i] = { f = st, x = math.random(), y = math.random(), sz = sz, sp = layer * 0.006 }
    end

    local function rise(col, count, sMin, sMax)
        for _ = 1, count do
            task.spawn(function()
                task.wait(math.random() * 3)
                local sz = P(math.random(sMin, sMax))
                local d = new("Frame", { Size = UDim2.fromOffset(sz, sz), BackgroundColor3 = col, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 4, Rotation = 45 }, L)
                while L.Parent and not finale do
                    local x = math.random()
                    d.Position = UDim2.fromScale(x, 1.03)
                    d.BackgroundTransparency = 0.15
                    local t = math.random(40, 90) / 10
                    tween(d, t, { Position = UDim2.fromScale(x + (math.random() - 0.5) * 0.15, -0.05), BackgroundTransparency = 1, Rotation = 225 }, Enum.EasingStyle.Linear)
                    task.wait(t)
                end
                d:Destroy()
            end)
        end
    end
    rise(C.gold, 22, 3, 6)
    rise(Color3.new(1, 1, 1), 16, 2, 4)
    rise(C.accent2, 10, 3, 5)

    -- 2) world (everything that zooms at the end)
    local world = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 5 }, L)
    local worldScale = new("UIScale", { Scale = 1.3 }, world)

    local glowH = orb(world, RGB(255, 236, 170), s * 3.2, UDim2.fromOffset(CXp, CYp), 12, 0.93, 6)
    loop(glowH, 1.6, { Size = UDim2.fromOffset(s * 3.5, s * 3.5) })

    -- rings
    local function ringFrame(R, z)
        return new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(CXp, CYp), Size = UDim2.fromOffset(R * 2, R * 2),
            BackgroundTransparency = 1, ZIndex = z or 9,
        }, world)
    end
    local RG, RD, RC = P(134), P(118), P(148)
    local r1 = ringFrame(RG)
    round(r1); glowStroke(r1, P(3), 150); spin(r1, 22)
    for k = 0, 3 do
        local a = math.rad(k * 90)
        local dm = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, math.sin(a) * RG, 0.5, -math.cos(a) * RG),
            Size = UDim2.fromOffset(P(16), P(16)), Rotation = 45, BackgroundColor3 = C.gold, BorderSizePixel = 0, ZIndex = 11,
        }, r1)
        stroke(dm, Color3.new(1, 1, 1), 2, 0.1)
        loop(dm, 0.7 + k * 0.1, { Size = UDim2.fromOffset(P(22), P(22)) })
    end

    local ND = 48
    local dashHolder = ringFrame(RD, 8)
    spin(dashHolder, -10)
    local dashes = {}
    for i = 1, ND do
        local a = math.rad((i - 1) * 360 / ND)
        dashes[i] = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, math.sin(a) * RD, 0.5, -math.cos(a) * RD),
            Size = UDim2.fromOffset(P(3), (i % 4 == 1) and P(14) or P(8)), Rotation = (i - 1) * 360 / ND,
            BackgroundColor3 = RGB(190, 176, 255), BorderSizePixel = 0, ZIndex = 9,
        }, dashHolder)
    end

    -- comet with a fading tail
    local trail = {}
    for i = 1, 10 do
        local sz = P(13 - i)
        trail[i] = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(sz, sz), BorderSizePixel = 0, ZIndex = 12,
            BackgroundColor3 = (i == 1) and Color3.new(1, 1, 1) or C.accent2, BackgroundTransparency = (i - 1) * 0.09,
        }, world)
        round(trail[i])
    end
    local cometA = 0

    -- 3) the shield
    local function shield(parent, size, col)
        local rect = new("Frame", { Size = UDim2.fromOffset(size, size * 0.5), BackgroundColor3 = col, BorderSizePixel = 0 }, parent)
        corner(rect, size * 0.11)
        new("Frame", { Position = UDim2.fromOffset(0, size * 0.25), Size = UDim2.fromOffset(size, size * 0.25), BackgroundColor3 = col, BorderSizePixel = 0 }, parent)
        local a = size / math.sqrt(2)
        local d = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(size / 2, size / 2), Size = UDim2.fromOffset(a, a),
            Rotation = 45, BackgroundColor3 = col, BorderSizePixel = 0,
        }, parent)
        corner(d, size * 0.035)
    end
    local function layer(parent, off, size, z)
        return new("Frame", { Position = UDim2.fromOffset(off, off), Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, ZIndex = z }, parent)
    end

    local holder = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(CXp, CYp), Size = UDim2.fromOffset(s, s),
        BackgroundTransparency = 1, ZIndex = 10,
    }, world)
    local hScale = new("UIScale", { Scale = 0.1 }, holder)
    shield(layer(holder, -s * 0.06, s * 1.12, 1), s * 1.12, C.gold)              -- gold outline
    shield(layer(holder, 0, s, 2), s, RGB(50, 34, 148))                         -- dark body
    shield(layer(holder, s * 0.05, s * 0.9, 3), s * 0.9, RGB(88, 64, 206))      -- inner plate

    local clip = new("Frame", {
        AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromOffset(0, s), Size = UDim2.fromOffset(s, 0),
        BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 4,
    }, holder)
    local fillC = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromOffset(s, s), BackgroundTransparency = 1 }, clip)
    shield(layer(fillC, s * 0.05, s * 0.9, 1), s * 0.9, RGB(255, 206, 78))       -- gold liquid
    shield(layer(fillC, s * 0.17, s * 0.66, 2), s * 0.66, RGB(255, 236, 150))    -- bright core

    local pct = lbl(holder, {
        Position = UDim2.fromOffset(0, s * 0.12), Size = UDim2.fromOffset(s, s * 0.34), Text = "0%",
        Font = Enum.Font.GothamBlack, TextSize = P(40), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 8,
    })
    new("UIStroke", { Color = RGB(48, 20, 130), Thickness = P(3) }, pct)
    local ptxt = lbl(holder, {
        Position = UDim2.fromOffset(0, s * 0.47), Size = UDim2.fromOffset(s, s * 0.14), Text = "تشكيل الدرع",
        Font = Enum.Font.GothamBold, TextSize = P(12), TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 8,
    })
    new("UIStroke", { Color = RGB(48, 20, 130), Thickness = P(2) }, ptxt)

    -- 4) lightning
    local function bolt(x1, y1, x2, y2, col)
        local segs = 7
        local dx, dy = x2 - x1, y2 - y1
        local len = math.max(math.sqrt(dx * dx + dy * dy), 1)
        local nx, ny = -dy / len, dx / len
        local pts = { Vector2.new(x1, y1) }
        for i = 1, segs - 1 do
            local t = i / segs
            local off = (math.random() - 0.5) * P(46) * (1 - math.abs(t - 0.5) * 0.8)
            pts[#pts + 1] = Vector2.new(x1 + dx * t + nx * off, y1 + dy * t + ny * off)
        end
        pts[#pts + 1] = Vector2.new(x2, y2)
        local made = {}
        for i = 1, #pts - 1 do
            local a, b = pts[i], pts[i + 1]
            local d = b - a
            local mid = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2)
            local rot = math.deg(math.atan2(d.Y, d.X))
            for pass = 1, 2 do
                local seg = new("Frame", {
                    AnchorPoint = Vector2.new(0.5, 0.5), Position = mid, Size = UDim2.fromOffset(d.Magnitude + 2, (pass == 1) and P(9) or P(3)),
                    Rotation = rot, BackgroundColor3 = (pass == 1) and col or Color3.new(1, 1, 1),
                    BackgroundTransparency = (pass == 1) and 0.7 or 0, BorderSizePixel = 0, ZIndex = 14,
                }, world)
                made[#made + 1] = seg
                tween(seg, 0.32, { BackgroundTransparency = 1 })
            end
        end
        task.delay(0.4, function() for _, f in ipairs(made) do f:Destroy() end end)
    end

    task.spawn(function()
        task.wait(1.5)
        while L.Parent and not finale do
            local a = math.random() * 6.283
            bolt(CXp + math.cos(a) * RG, CYp + math.sin(a) * RG, CXp + math.cos(a + 0.4) * s * 0.18, CYp + math.sin(a + 0.4) * s * 0.18,
                (math.random() < 0.5) and Color3.new(1, 1, 1) or C.accent2)
            task.wait(math.max(0.18, 0.7 - warp * 0.5) + math.random() * 0.25)
        end
    end)

    -- 5) energy shards flying into the shield
    task.spawn(function()
        task.wait(1.0)
        local cols = { C.gold, Color3.new(1, 1, 1), C.accent2, C.accent }
        while L.Parent and not finale do
            local a = math.random() * 6.283
            local R0, R1 = diag * 0.62, s * 0.55
            local sz = P(math.random(7, 13))
            local d = new("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(CXp + math.cos(a) * R0, CYp + math.sin(a) * R0),
                Size = UDim2.fromOffset(sz, sz), Rotation = math.random(0, 90), BackgroundColor3 = cols[math.random(1, #cols)],
                BorderSizePixel = 0, ZIndex = 13,
            }, world)
            tween(d, 0.85, {
                Position = UDim2.fromOffset(CXp + math.cos(a) * R1, CYp + math.sin(a) * R1), Rotation = d.Rotation + 270,
                Size = UDim2.fromOffset(sz * 0.3, sz * 0.3), BackgroundTransparency = 0.5,
            }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
            task.delay(0.9, function() d:Destroy() end)
            task.wait(math.max(0.05, 0.16 - warp * 0.1))
        end
    end)

    -- 6) title  A E G I S  + subtitle
    local TW = P(78)
    local titleRow = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(CXp, vp.Y * 0.105), Size = UDim2.fromOffset(TW * 5, P(80)),
        BackgroundTransparency = 1, ZIndex = 20,
    }, world)
    local tScale = new("UIScale", { Scale = 1 }, titleRow)
    local letters = {}
    for i, ch in ipairs({ "A", "E", "G", "I", "S" }) do
        local t = lbl(titleRow, {
            Position = UDim2.fromOffset((i - 1) * TW, -P(170)), Size = UDim2.fromOffset(TW, P(80)), Text = ch,
            Font = Enum.Font.GothamBlack, TextSize = P(60), TextXAlignment = Enum.TextXAlignment.Center, TextTransparency = 1, ZIndex = 21,
        })
        new("UIGradient", { Color = ColorSequence.new(Color3.new(1, 1, 1), RGB(255, 214, 96)), Rotation = 90 }, t)
        local st = new("UIStroke", { Color = RGB(48, 20, 130), Thickness = P(3), Transparency = 1 }, t)
        letters[i] = { t = t, st = st }
    end
    local sub = lbl(world, {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(CXp, vp.Y * 0.2), Size = UDim2.fromOffset(P(420), P(26)),
        Text = "درع إيجيس  •  الحماية الأسطورية", Font = Enum.Font.GothamBold, TextSize = P(17), TextColor3 = C.gold,
        TextXAlignment = Enum.TextXAlignment.Center, TextTransparency = 1, ZIndex = 20,
    })
    new("UIStroke", { Color = RGB(48, 20, 130), Thickness = P(2) }, sub)

    -- 7) status + segmented bar
    local status = lbl(world, {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(CXp, vp.Y * 0.805), Size = UDim2.fromOffset(vp.X, P(30)),
        Font = Enum.Font.GothamBold, TextSize = P(18), TextXAlignment = Enum.TextXAlignment.Center, TextTransparency = 1, ZIndex = 20,
    })
    new("UIStroke", { Color = RGB(48, 20, 130), Thickness = P(2.5) }, status)
    local function say(txt, col)
        status.Text = txt
        status.TextColor3 = col or Color3.new(1, 1, 1)
        status.TextTransparency = 1
        tween(status, 0.3, { TextTransparency = 0 })
    end

    local CELLS = 28
    local BW, BH = math.min(P(560), vp.X * 0.72), P(18)
    local barBox = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(CXp, vp.Y * 0.875), Size = UDim2.fromOffset(BW, BH),
        BackgroundColor3 = RGB(40, 26, 130), BackgroundTransparency = 0.15, BorderSizePixel = 0, ZIndex = 20,
    }, world)
    corner(barBox, P(6)); stroke(barBox, C.gold, P(2), 0)
    local gap = math.max(P(3), 2)
    local cw = (BW - gap * (CELLS + 1)) / CELLS
    local cells = {}
    for i = 1, CELLS do
        cells[i] = new("Frame", {
            Position = UDim2.fromOffset(gap + (i - 1) * (cw + gap), gap), Size = UDim2.fromOffset(cw, BH - gap * 2),
            BackgroundColor3 = RGB(96, 78, 206), BorderSizePixel = 0, ZIndex = 21,
        }, barBox)
        corner(cells[i], P(2))
    end

    -- credits
    local credit = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -P(12)), Size = UDim2.fromOffset(P(420), P(44)),
        BackgroundTransparency = 1, ZIndex = 20,
    }, L)
    local av = new("ImageLabel", {
        AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(P(40), P(40)),
        BackgroundColor3 = C.panel, BorderSizePixel = 0, Image = "", ZIndex = 21,
    }, credit)
    round(av); stroke(av, C.gold, P(2.5), 0); bindAvatar(av)
    lbl(credit, { Position = UDim2.fromOffset(P(50), 0), Size = UDim2.new(1, -P(50), 0.5, 0), Text = "روبلوكس:  " .. ROBLOX_USER, Font = Enum.Font.GothamBold, TextSize = P(13), ZIndex = 21 })
    lbl(credit, { Position = UDim2.new(0, P(50), 0.5, 0), Size = UDim2.new(1, -P(50), 0.5, 0), Text = "تيك توك:  " .. TIKTOK_USER, Font = Enum.Font.GothamBold, TextSize = P(13), TextColor3 = C.gold, ZIndex = 21 })

    -- 8) per-frame animation (comet, parallax stars that stretch into warp lines)
    local lc
    lc = RunService.RenderStepped:Connect(function(dt)
        if not L.Parent then lc:Disconnect() return end
        cometA += dt * (2.2 + warp * 3)
        for i, d in ipairs(trail) do
            local a = cometA - (i - 1) * 0.1
            d.Position = UDim2.fromOffset(CXp + math.cos(a) * RC, CYp + math.sin(a) * RC)
        end
        for _, st in ipairs(stars) do
            st.x = (st.x + st.sp * dt * (1 + warp * 10)) % 1
            st.f.Position = UDim2.fromScale(st.x, st.y)
            st.f.Size = UDim2.fromOffset(st.sz * (1 + warp * 7), st.sz)
        end
    end)
    conns[#conns + 1] = lc

    -- 9) progress driver
    local nv = new("NumberValue", { Value = 0 })
    local litC, litD = 0, 0
    nv.Changed:Connect(function(v)
        warp = v
        pct.Text = math.floor(v * 100 + 0.5) .. "%"
        clip.Size = UDim2.fromOffset(s, s * v)
        local tc = math.floor(v * CELLS + 0.5)
        while litC < tc do
            litC += 1
            cells[litC].BackgroundColor3 = C.accent2:Lerp(C.gold, litC / CELLS)
        end
        local td = math.floor(v * ND + 0.5)
        while litD < td do
            litD += 1
            dashes[litD].BackgroundColor3 = C.gold
        end
    end)

    local function rumble(mag)
        task.spawn(function()
            for _ = 1, 8 do
                world.Position = UDim2.new(0.5, math.random(-mag, mag), 0.5, math.random(-mag, mag))
                task.wait(0.03)
            end
            world.Position = UDim2.fromScale(0.5, 0.5)
        end)
    end

    local steps = {
        { "استدعاء قوة الدرع", 0.14 },
        { "صهر المعادن الأسطورية", 0.31 },
        { "نقش رموز الحماية", 0.50 },
        { "تشغيل محرك مضاد القذف", 0.68 },
        { "تفعيل رادار التهديدات", 0.86 },
        { "إيقاظ الدرع", 1.00 },
    }

    -- intro
    tween(L, 0.5, { GroupTransparency = 0 })
    tween(worldScale, 1.6, { Scale = 1 }, Enum.EasingStyle.Quint)
    tween(hScale, 1.2, { Scale = 1 }, Enum.EasingStyle.Back)
    for i, l in ipairs(letters) do
        task.delay(0.5 + i * 0.12, function()
            tween(l.t, 0.55, { Position = UDim2.fromOffset((i - 1) * TW, 0), TextTransparency = 0 }, Enum.EasingStyle.Back)
            tween(l.st, 0.4, { Transparency = 0.05 })
            if i == 3 then rumble(P(5)) end
        end)
    end
    task.delay(1.4, function() tween(sub, 0.6, { TextTransparency = 0 }) end)
    task.wait(1.6)

    for idx, st in ipairs(steps) do
        say(string.format("%d / %d   %s", idx, #steps, st[1]))
        tween(nv, 0.7, { Value = st[2] }, Enum.EasingStyle.Quint)
        rumble(P(2 + idx))
        task.wait(0.8)
    end

    -- finale: ignite, shockwave, burst, fly through
    finale = true
    say("اكتمل تشكيل الدرع", C.good)
    ptxt.Text = "الدرع جاهز"
    tween(hScale, 0.35, { Scale = 1.2 }, Enum.EasingStyle.Back)
    task.wait(0.4)
    rumble(P(12))
    for k = 1, 3 do
        task.delay((k - 1) * 0.12, function()
            local wv = new("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(CXp, CYp), Size = UDim2.fromOffset(s, s),
                BackgroundTransparency = 1, ZIndex = 25,
            }, world)
            round(wv)
            local ws = stroke(wv, (k == 2) and C.gold or Color3.new(1, 1, 1), P(8 - k * 1.5), 0)
            tween(wv, 1, { Size = UDim2.fromOffset(diag * 1.6, diag * 1.6) }, Enum.EasingStyle.Quad)
            tween(ws, 1, { Transparency = 1 })
            task.delay(1.05, function() wv:Destroy() end)
        end)
    end
    for k = 1, 32 do
        local a = math.random() * 6.283
        local dist = diag * (0.25 + math.random() * 0.45)
        local sz = P(math.random(6, 14))
        local d = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(CXp, CYp), Size = UDim2.fromOffset(sz, sz),
            Rotation = 45, BackgroundColor3 = (k % 2 == 0) and C.gold or Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 26,
        }, world)
        tween(d, 0.9, { Position = UDim2.fromOffset(CXp + math.cos(a) * dist, CYp + math.sin(a) * dist), BackgroundTransparency = 1, Rotation = 360 }, Enum.EasingStyle.Quad)
        task.delay(1, function() d:Destroy() end)
    end
    local flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 60 }, L)
    tween(flash, 0.1, { BackgroundTransparency = 0.2 })
    for _, c in ipairs(cells) do c.BackgroundColor3 = Color3.new(1, 1, 1) end
    task.wait(0.12)
    tween(flash, 0.6, { BackgroundTransparency = 1 })
    tween(tScale, 0.25, { Scale = 1.25 }, Enum.EasingStyle.Back)
    task.wait(0.3)
    tween(tScale, 0.4, { Scale = 1 })
    tween(hScale, 0.6, { Scale = 1 })
    task.wait(0.5)
    say("مرحبًا بك في درع إيجيس", C.gold)
    task.wait(0.7)
    tween(worldScale, 1.1, { Scale = 3.6 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
    task.wait(0.4)
    tween(L, 0.7, { GroupTransparency = 1 })
    task.wait(0.75)
    lc:Disconnect()
    nv:Destroy()
    L:Destroy()
    LOADER = nil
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
end

---------------------------------------------------------------------
-- SAVED SETTINGS (only if the executor supports files)
---------------------------------------------------------------------
local HttpService = game:GetService("HttpService")
local CFG_FILE = "AegisShield_v4.json"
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
-- PROTECTION ENGINE v4
---------------------------------------------------------------------
local char, hrp, hum
local lastSafe, lastPos, prevV
local spawnTime, safeTimer, sitT, scanT = 0, 0, 0, 0
local origWS = 16
local charConn
local bangT, lastRel = {}, {}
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

local function findGround(pos)
    local filter = { char }
    for _, p in ipairs(Players:GetPlayers()) do
        if p.Character then filter[#filter + 1] = p.Character end
    end
    rayParams.FilterDescendantsInstances = filter
    local hit = workspace:Raycast(pos + Vector3.new(0, 6, 0), Vector3.new(0, -100, 0), rayParams)
    if hit then return hit.Position + Vector3.new(0, 3.5, 0) end
    return pos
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
    sitT, prevV = 0, nil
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
                if collide or gh then part.CanCollide = false end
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
    local now = os.clock()
    local sp = now - spawnTime
    local v, w = hrp.AssemblyLinearVelocity, hrp.AssemblyAngularVelocity
    if sp < 1.2 then prevV = v; return end

    local fh = workspace.FallenPartsDestroyHeight
    local vFlat = Vector3.new(v.X, math.max(v.Y, 0), v.Z).Magnitude
    local seated = hum.SeatPart ~= nil
    local limit = seated and T.FlingVel * 2.5 or T.FlingVel
    local spike = prevV ~= nil and (v - prevV).Magnitude > T.FlingVel * 0.9 and vFlat > T.FlingVel * 0.5
    prevV = v

    -- Anti-Fling (my own character)
    if S.AntiFling and (vFlat > limit or w.Magnitude > T.SpinVel or spike) then
        hrp.AssemblyLinearVelocity = Vector3.zero
        hrp.AssemblyAngularVelocity = Vector3.zero
        hrp.CFrame = lastSafe
        prevV = Vector3.zero
        pcall(function() hum:ChangeState(Enum.HumanoidStateType.GettingUp) end)
        detect("Anti-Fling", string.format("تم إيقاف قذفة بسرعة %.0f", vFlat))
    else
        safeTimer += dt
        if safeTimer > 0.2 and vFlat < 40 and w.Magnitude < 20 and hum.FloorMaterial ~= Enum.Material.Air then
            if not (fh > -1e5 and hrp.Position.Y < fh + 150) then
                lastSafe = hrp.CFrame
                safeTimer = 0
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

    -- Anti-Sit (forced sit with no seat)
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

    -- Anti-Camera (someone forced your camera onto another player)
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

    -- periodic scan for foreign links
    scanT += dt
    if scanT > 0.5 then
        scanT = 0
        if S.AntiAttach then scanLinks() end
    end

    -- other players: flingers + bangers
    local mySpeed = v.Magnitude
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP then
            local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
            if r then
                local rel = hrp.CFrame:PointToObjectSpace(r.Position)
                local dist = rel.Magnitude

                if S.AntiFlinger and dist < 70 then
                    local rv = r.AssemblyLinearVelocity
                    local rs = Vector3.new(rv.X, math.max(rv.Y, 0), rv.Z).Magnitude
                    if rs > T.FlingerVel or r.AssemblyAngularVelocity.Magnitude > T.FlingerVel * 0.6 then
                        if not (ghostUntil[p] and ghostUntil[p] > now) then
                            detect("Anti-Flinger", p.DisplayName .. " يحاول قذفك — تم إخفاؤه 12 ثانية")
                        end
                        if ghostUntil[p] ~= math.huge then ghostUntil[p] = now + 12 end
                        r.AssemblyLinearVelocity = Vector3.zero
                        r.AssemblyAngularVelocity = Vector3.zero
                    end
                end

                if S.AntiBang then
                    local prev = lastRel[p]
                    lastRel[p] = rel
                    local relSpeed = (prev and dt > 0) and (rel - prev).Magnitude / dt or 0
                    if dist < T.BangDist and mySpeed < 6 and relSpeed > 5 then
                        bangT[p] = (bangT[p] or 0) + dt
                        if bangT[p] >= T.BangTime then
                            bangT[p] = 0
                            local away = (hrp.Position - r.Position) * Vector3.new(1, 0, 1)
                            local look = hrp.CFrame.LookVector
                            away = (away.Magnitude > 0.1) and away.Unit or look
                            local target = findGround(hrp.Position + away * T.Escape)
                            hrp.AssemblyLinearVelocity = Vector3.zero
                            hrp.CFrame = CFrame.new(target, target + look)
                            if ghostUntil[p] ~= math.huge then ghostUntil[p] = now + 20 end
                            detect("Anti-Bang", p.DisplayName .. " كان يضايقك — تم الهروب وإخفاؤه 20 ثانية")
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
end

local function buildMain()
    local vp = (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or Vector2.new(900, 500)
    local W = math.min(600, vp.X - 16)
    local H = math.min(390, vp.Y - 16)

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
    end

    Main = new("CanvasGroup", {
        Name = "Main", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1),
        GroupTransparency = 1, BorderSizePixel = 0, ZIndex = 2,
    }, Root)
    corner(Main, 16)
    local bgGrad = new("UIGradient", { Color = ColorSequence.new(RGB(86, 74, 206), RGB(160, 92, 236)), Rotation = 45 }, Main)
    spin(bgGrad, 9)
    glowStroke(Main, 2.5, 80)

    for i = 1, 14 do
        task.spawn(function()
            task.wait(math.random() * 4)
            local d = new("Frame", {
                Size = UDim2.fromOffset(math.random(2, 4), math.random(2, 4)), BackgroundColor3 = (i % 2 == 0) and C.gold or Color3.new(1, 1, 1),
                BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 1,
            }, Main)
            round(d)
            while Main.Parent and gui.Parent do
                local x = math.random()
                d.Position = UDim2.fromScale(x, 1.02)
                d.BackgroundTransparency = 0.3
                local t = math.random(60, 110) / 10
                tween(d, t, { Position = UDim2.fromScale(x, -0.05), BackgroundTransparency = 1 }, Enum.EasingStyle.Linear)
                task.wait(t)
            end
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
    lbl(logo, { Size = UDim2.fromScale(1, 1), Text = "A", TextSize = 18, TextXAlignment = Enum.TextXAlignment.Center, Font = Enum.Font.GothamBlack, ZIndex = 7 })
    lbl(header, { Position = UDim2.fromOffset(52, 5), Size = UDim2.fromOffset(170, 22), Text = "درع إيجيس", Font = Enum.Font.GothamBlack, TextSize = 16, ZIndex = 6 })
    lbl(header, { Position = UDim2.fromOffset(52, 27), Size = UDim2.fromOffset(190, 16), Text = "النسخة الأسطورية  •  v4.0", Font = Enum.Font.GothamMedium, TextSize = 10, TextColor3 = C.gold, ZIndex = 6 })

    local pillF = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -82, 0.5, 0), Size = UDim2.fromOffset(112, 26), BackgroundColor3 = C.panel, ZIndex = 6 }, header)
    round(pillF)
    UI.pillStroke = stroke(pillF, C.good, 1.5, 0)
    UI.pillDot = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = C.good, BorderSizePixel = 0, ZIndex = 7 }, pillF)
    round(UI.pillDot)
    loop(UI.pillDot, 0.8, { BackgroundTransparency = 0.7 })
    UI.pillText = lbl(pillF, { Position = UDim2.fromOffset(25, 0), Size = UDim2.new(1, -28, 1, 0), Text = "محمي", Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = C.good, ZIndex = 7 })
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
    local holder = new("Frame", { Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 0, #TABS * TAB_STEP), BackgroundTransparency = 1, ZIndex = 5 }, side)
    local hl = new("Frame", { Size = UDim2.new(1, 0, 0, TAB_H), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.55, BorderSizePixel = 0, ZIndex = 5 }, holder)
    corner(hl, 10)
    new("UIGradient", { Color = ColorSequence.new(C.accent, C.accent2) }, hl)
    stroke(hl, C.accent2, 1, 0.2)
    local hlBar = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(3, 18), BackgroundColor3 = C.gold, BorderSizePixel = 0, ZIndex = 6 }, hl)
    round(hlBar)

    local content = new("Frame", { Position = UDim2.fromOffset(140, 58), Size = UDim2.new(1, -150, 1, -68), BackgroundTransparency = 1, ZIndex = 4 }, Main)
    local pages, tabBtns = {}, {}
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
            local on = (t == name)
            tween(tabBtns[t], 0.25, { TextColor3 = on and C.text or C.dim })
            if on then tween(hl, 0.45, { Position = UDim2.fromOffset(0, (i - 1) * TAB_STEP) }, Enum.EasingStyle.Back) end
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
        frame.MouseEnter:Connect(function() tween(st, 0.2, { Color = C.gold, Transparency = 0 }) end)
        frame.MouseLeave:Connect(function() tween(st, 0.2, { Color = C.panel2, Transparency = 0 }) end)
    end

    ------------------------------------------------ DASHBOARD
    local dash = makePage("الرئيسية", false)

    local oc = card(dash, UDim2.fromOffset(0, 0), UDim2.new(0.5, -3, 0, 150))
    lbl(oc, { Position = UDim2.fromOffset(12, 7), Size = UDim2.new(1, -24, 0, 14), Text = "حالة الدرع", Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = C.dim, ZIndex = 6 })
    local _, glowLayers = orb(oc, C.good, 130, UDim2.new(0.5, 0, 0.5, -4), 7, 0.9, 5)
    UI.glowLayers = glowLayers
    local r1 = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -4), Size = UDim2.fromOffset(96, 96), BackgroundTransparency = 1, ZIndex = 6 }, oc)
    round(r1); glowStroke(r1, 3, 170); spin(r1, 40)
    local r2 = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -4), Size = UDim2.fromOffset(78, 78), BackgroundTransparency = 1, ZIndex = 6 }, oc)
    round(r2); glowStroke(r2, 1.5, -240)
    local coreF = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -4), Size = UDim2.fromOffset(60, 60), BackgroundColor3 = C.bg, ZIndex = 7 }, oc)
    round(coreF)
    UI.coreStroke = stroke(coreF, C.good, 2.5, 0)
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
    end
    local pb = new("TextButton", {
        Position = UDim2.fromOffset(0, 266), Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = C.warn,
        Text = "وضع الطوارئ  •  زر P", Font = Enum.Font.GothamBlack, TextSize = 13, TextColor3 = RGB(60, 30, 130),
        AutoButtonColor = false, ZIndex = 6,
    }, dash)
    corner(pb, 12)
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
        { "AntiFling", "مضاد القذف", "يلغي السرعة والدوران العنيفين عن شخصيتك", "F", "Anti-Fling" },
        { "AntiFlinger", "مضاد القاذفين", "يكشف اللاعب القاذف ويخفيه ويصفّر سرعته", "FL", "Anti-Flinger" },
        { "AntiCollide", "مضاد التصادم", "الآخرون ما يقدرون يدفعونك", "C", nil },
        { "AntiBang", "مضاد المضايقة", "يكشف المضايقة ويبتعد ويخفي المضايق", "B", "Anti-Bang" },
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
        new("UIGradient", { Color = ColorSequence.new(RGB(150, 100, 240), RGB(30, 190, 230)), Rotation = 45 }, ib)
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
            local t = anim and 0.25 or 0
            tween(sw, t, { BackgroundColor3 = on and C.good or C.off })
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
    local tune = makePage("الضبط", true)
    local PRESETS = {
        { "مرن",     C.good,   { FlingVel = 200, SpinVel = 90, FlingerVel = 260, BangTime = 3.5, BangDist = 3,   Escape = 12, TpDist = 120 } },
        { "متوازن",  C.accent, { FlingVel = 120, SpinVel = 50, FlingerVel = 160, BangTime = 2,   BangDist = 3.5, Escape = 14, TpDist = 80 } },
        { "صارم",    C.bad,    { FlingVel = 80,  SpinVel = 35, FlingerVel = 110, BangTime = 1.2, BangDist = 4.5, Escape = 18, TpDist = 50 } },
    }
    local prow = new("Frame", { Size = UDim2.new(1, -6, 0, 38), BackgroundTransparency = 1, LayoutOrder = 0, ZIndex = 6 }, tune)
    new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, prow)
    for i, p in ipairs(PRESETS) do
        local b = new("TextButton", {
            Size = UDim2.new(1 / 3, -4, 1, 0), BackgroundColor3 = p[2], Text = p[1], Font = Enum.Font.GothamBold, TextSize = 13,
            TextColor3 = RGB(40, 24, 110), AutoButtonColor = false, LayoutOrder = i, ZIndex = 7,
        }, prow)
        corner(b, 10)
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
    slider(3, "حد كشف القاذف (سرعة لاعب آخر)", "FlingerVel", 60, 400, 5, "%d وحدة/ث")
    slider(4, "زمن كشف المضايقة", "BangTime", 0.5, 8, 0.5, "%.1f ث")
    slider(5, "مسافة كشف المضايقة", "BangDist", 2, 8, 0.5, "%.1f وحدة")
    slider(6, "مسافة الهروب", "Escape", 5, 40, 1, "%d وحدة")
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
    orb(pc, C.gold, 150, UDim2.new(0.5, 0, 0, 56), 6, 0.92, 6)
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
    infoCard(4, "عن السكربت", "درع إيجيس v4.0 — النسخة الأسطورية.\nافتح أو أخفِ القائمة بزر RightShift أو بزر الدرع العائم.")
    infoCard(5, "كيف يعمل", "كل شيء يعمل على جهازك أنت فقط: يوقف الحركات العنيفة، ويقطع الوصلات الغريبة، ويلغي تصادم اللاعبين، ويخفي القاذف والمضايق.")
    infoCard(6, "جديد في v4.0", "كاشف القاذفين، مضاد خطف الكاميرا، تبويب اللاعبين (إخفاء يدوي)، وضع الطوارئ بزر P، هروب ذكي على الأرض، وحفظ الإعدادات تلقائيًا إذا كان المنفّذ يدعم الملفات.")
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

    lbl(box, { Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, 0, 0, 28), Text = "إغلاق درع إيجيس؟", Font = Enum.Font.GothamBlack, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 302 })
    lbl(box, { Position = UDim2.fromOffset(16, 50), Size = UDim2.new(1, -32, 0, 36), Text = "ستتوقف الحماية وتُحذف الواجهة بالكامل.", TextSize = 12, TextColor3 = C.dim, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 302 })

    local function dlgBtn(text, col, xScale, xOff, tcol, fn)
        local b = new("TextButton", {
            Position = UDim2.new(xScale, xOff, 1, -16), AnchorPoint = Vector2.new(0, 1), Size = UDim2.new(0.5, -22, 0, 40),
            BackgroundColor3 = col, Text = text, Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = tcol or Color3.new(1, 1, 1),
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
    lbl(f, { Size = UDim2.fromScale(1, 1), Text = "A", TextSize = 24, Font = Enum.Font.GothamBlack, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 41 })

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
                local threat = (bangT[p] or 0) > 0.4 or r.AssemblyLinearVelocity.Magnitude > T.FlingerVel * 0.8 or (ghostUntil[p] and ghostUntil[p] > os.clock())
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
-- STARTUP
---------------------------------------------------------------------
task.spawn(function()
    buildMain()
    buildFloat()
    refreshStatus(true)
    addLog("System", "تم تشغيل درع إيجيس", C.good)
    local okL, errL = pcall(runLoader)
    if not okL then
        warn("[Aegis] loader error: " .. tostring(errL))
        if LOADER then pcall(function() LOADER:Destroy() end); LOADER = nil end
    end
    if not gui.Parent then return end
    UI.float.Visible = true
    tween(UI.floatScale, 0.6, { Scale = 1 }, Enum.EasingStyle.Back)
    setOpen(true)
    notify("درع إيجيس", "الدرع يعمل  •  RightShift لإخفاء القائمة  •  P للطوارئ", C.good)
end)
