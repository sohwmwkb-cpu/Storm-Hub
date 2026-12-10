--[[
    ⚔  LEGENDARY WARDEN v3  ⚔   |   حارس الأساطير
    Client-side protection suite (Luau)

    DEFENSES
      Anti-Fling · Anti-Velocity · Anti-Bang · Anti-Attach · Anti-Void
      Anti-Ragdoll · Anti-Freeze · Anti-Teleport · Anti-Noise · Anti-Camera · Anti-Seat
    SYSTEM
      Threat radar with per-attacker stats + trust list
      Live threat graph, battle log, toasts
      3 themes, UI scale, rebindable key, save/load profile
      Integrity watchdog: revives the UI and the defense loop if something kills them

    Toggle UI: RightControl (rebindable) or the floating shield button.
    Client-side only: it cannot stop what the server itself does to you.
]]

if getgenv and getgenv().__LEGENDARY_WARDEN then
    pcall(getgenv().__LEGENDARY_WARDEN)
end

------------------------------------------------------------------------
-- Services
------------------------------------------------------------------------
local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local TweenService     = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace        = game:GetService("Workspace")
local CoreGui          = game:GetService("CoreGui")
local Lighting         = game:GetService("Lighting")
local HttpService      = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer

------------------------------------------------------------------------
-- Config / Prefs / Themes
------------------------------------------------------------------------
local Config = {
    AntiFling    = true,
    AntiVelocity = true,
    AntiBang     = true,
    AntiAttach   = true,
    AntiVoid     = true,
    AntiRagdoll  = true,
    AntiNoise    = true,
    AntiFreeze   = false,
    AntiTeleport = false,
    AntiCamera   = false,
    AntiSeat     = false,
    Tamper       = true,

    MaxSpeed      = 200,
    MaxSpin       = 60,
    BangDistance  = 4,
    BangTime      = 1.5,
    TeleportLimit = 80,
}

local Prefs = {
    Theme  = "Crimson",
    Key    = "RightControl",
    UIScale = 1,
}

local Themes = {
    Crimson = {
        Bg = Color3.fromRGB(10, 6, 8),    Panel = Color3.fromRGB(24, 14, 17), Panel2 = Color3.fromRGB(36, 20, 25),
        Edge = Color3.fromRGB(92, 26, 32), Blood = Color3.fromRGB(176, 22, 32), Ember = Color3.fromRGB(255, 96, 32),
        Gold = Color3.fromRGB(222, 178, 64), Text = Color3.fromRGB(238, 228, 212), Dim = Color3.fromRGB(150, 130, 118),
        Ok = Color3.fromRGB(88, 205, 128),
    },
    Inferno = {
        Bg = Color3.fromRGB(12, 7, 3),    Panel = Color3.fromRGB(28, 16, 8),  Panel2 = Color3.fromRGB(42, 24, 10),
        Edge = Color3.fromRGB(110, 54, 14), Blood = Color3.fromRGB(214, 84, 14), Ember = Color3.fromRGB(255, 160, 40),
        Gold = Color3.fromRGB(255, 214, 90), Text = Color3.fromRGB(250, 238, 214), Dim = Color3.fromRGB(160, 130, 100),
        Ok = Color3.fromRGB(120, 220, 120),
    },
    Abyss = {
        Bg = Color3.fromRGB(7, 5, 14),    Panel = Color3.fromRGB(17, 12, 32), Panel2 = Color3.fromRGB(26, 18, 48),
        Edge = Color3.fromRGB(70, 44, 128), Blood = Color3.fromRGB(122, 52, 214), Ember = Color3.fromRGB(190, 110, 255),
        Gold = Color3.fromRGB(226, 190, 255), Text = Color3.fromRGB(232, 226, 250), Dim = Color3.fromRGB(130, 120, 160),
        Ok = Color3.fromRGB(96, 224, 200),
    },
}

local Theme = {}
for k, v in pairs(Themes.Crimson) do Theme[k] = v end

local ToggleKey = Enum.KeyCode.RightControl
local SETTINGS_FILE = "LegendaryWarden_v2.json"

------------------------------------------------------------------------
-- Maid
------------------------------------------------------------------------
local Maid = {}
Maid.__index = Maid
function Maid.new() return setmetatable({ items = {} }, Maid) end
function Maid:Add(item) table.insert(self.items, item) return item end
function Maid:Clean()
    for _, it in ipairs(self.items) do
        if typeof(it) == "RBXScriptConnection" then
            it:Disconnect()
        elseif typeof(it) == "Instance" then
            pcall(function() it:Destroy() end)
        elseif type(it) == "function" then
            pcall(it)
        end
    end
    table.clear(self.items)
end

local MainMaid = Maid.new()   -- everything
local CharMaid = Maid.new()   -- per character
local DefMaid  = Maid.new()   -- defense loops (revivable)
local Alive = true
MainMaid:Add(function() Alive = false end)

------------------------------------------------------------------------
-- Themed UI helpers
------------------------------------------------------------------------
local Themed = {}
local Refreshers = {}

local function Reg(obj, prop, key)
    obj[prop] = Theme[key]
    table.insert(Themed, { obj, prop, key })
end

local function New(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do
        if type(v) == "string" and v:sub(1, 1) == "@" then
            Reg(o, k, v:sub(2))
        else
            o[k] = v
        end
    end
    if parent then o.Parent = parent end
    return o
end

local function Round(obj, r) return New("UICorner", { CornerRadius = UDim.new(0, r or 6) }, obj) end

local function Stroke(obj, colorKey, thick, transp)
    return New("UIStroke", {
        Color = "@" .. (colorKey or "Edge"),
        Thickness = thick or 1,
        Transparency = transp or 0,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, obj)
end

local function ApplyTheme(name)
    local t = Themes[name]
    if not t then return end
    for k, v in pairs(t) do Theme[k] = v end
    Prefs.Theme = name
    for i = #Themed, 1, -1 do
        local e = Themed[i]
        if not e[1]:IsDescendantOf(game) then
            table.remove(Themed, i)
        else
            pcall(function() e[1][e[2]] = Theme[e[3]] end)
        end
    end
    for _, fn in ipairs(Refreshers) do pcall(fn) end
end

local function Tween(obj, t, props, style, dir)
    local tw = TweenService:Create(obj, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
    tw:Play()
    return tw
end

local function GuiParent()
    if gethui then
        local ok, h = pcall(gethui)
        if ok and h then return h end
    end
    local ok = pcall(function() return CoreGui.Name end)
    if ok then return CoreGui end
    return LocalPlayer:WaitForChild("PlayerGui")
end

------------------------------------------------------------------------
-- Settings persistence
------------------------------------------------------------------------
local function SaveSettings()
    if not writefile then return false end
    local ok = pcall(function()
        writefile(SETTINGS_FILE, HttpService:JSONEncode({ Config = Config, Prefs = Prefs }))
    end)
    return ok
end

local function LoadSettings()
    if not (isfile and readfile) then return false end
    local ok, data = pcall(function()
        if not isfile(SETTINGS_FILE) then return nil end
        return HttpService:JSONDecode(readfile(SETTINGS_FILE))
    end)
    if not ok or type(data) ~= "table" then return false end
    if type(data.Config) == "table" then
        for k, v in pairs(data.Config) do
            if Config[k] ~= nil and type(Config[k]) == type(v) then Config[k] = v end
        end
    end
    if type(data.Prefs) == "table" then
        if Themes[data.Prefs.Theme] then Prefs.Theme = data.Prefs.Theme end
        if type(data.Prefs.UIScale) == "number" then Prefs.UIScale = math.clamp(data.Prefs.UIScale, 0.6, 1.4) end
        local okKey, kc = pcall(function() return Enum.KeyCode[data.Prefs.Key] end)
        if okKey and kc then Prefs.Key = data.Prefs.Key ToggleKey = kc end
    end
    for k, v in pairs(Themes[Prefs.Theme]) do Theme[k] = v end
    return true
end

------------------------------------------------------------------------
-- Threat bookkeeping
------------------------------------------------------------------------
local StartTime = tick()
local Stats = { Blocked = 0, Kinds = {}, Buckets = {}, Current = 0 }
local LogStore = {}
local Attackers = {}
local Whitelist = {}
local UIHooks = {}

local function Log(kind, msg)
    local entry = { time = os.date("%H:%M:%S"), kind = kind, msg = msg }
    table.insert(LogStore, entry)
    if #LogStore > 200 then table.remove(LogStore, 1) end
    if UIHooks.OnLog then UIHooks.OnLog(entry) end
end

local function RecordAttacker(p, kind)
    if not p then return end
    local a = Attackers[p.UserId]
    if not a then
        a = { name = p.Name, hits = 0, kinds = {}, last = "" }
        Attackers[p.UserId] = a
    end
    a.hits += 1
    a.kinds[kind] = (a.kinds[kind] or 0) + 1
    a.last = os.date("%H:%M:%S")
    if UIHooks.OnAttacker then UIHooks.OnAttacker(p.UserId, a) end
end

local function Block(kind, msg, culprit)
    Stats.Blocked += 1
    Stats.Current += 1
    Stats.Kinds[kind] = (Stats.Kinds[kind] or 0) + 1
    Log(kind, msg)
    RecordAttacker(culprit, kind)
    if UIHooks.OnStats then UIHooks.OnStats() end
    if UIHooks.Toast then UIHooks.Toast(kind, msg) end
end

------------------------------------------------------------------------
-- DEFENSE ENGINE
------------------------------------------------------------------------
local Defense = {}
local lastSafe, lastSafeStamp, spawnTime = nil, 0, 0
local prevCF, selfMove, beat = nil, 0, tick()
local noiseClock = 0
local cooldowns, Track, PartCache = {}, {}, {}

local FORCE_CLASSES = {
    BodyVelocity = true, BodyPosition = true, BodyGyro = true, BodyForce = true,
    BodyAngularVelocity = true, BodyThrust = true, RocketPropulsion = true,
    AlignPosition = true, AlignOrientation = true, LinearVelocity = true,
    AngularVelocity = true, VectorForce = true, Torque = true, LineForce = true,
}

local function Cooldown(key, secs)
    local now = tick()
    if cooldowns[key] and now - cooldowns[key] < secs then return false end
    cooldowns[key] = now
    return true
end

local function GetRoot(char)
    char = char or LocalPlayer.Character
    return char and char:FindFirstChild("HumanoidRootPart")
end

local function GetHum(char)
    char = char or LocalPlayer.Character
    return char and char:FindFirstChildOfClass("Humanoid")
end

local function MoveSelf(root, cf)
    selfMove = tick()
    root.CFrame = cf
end

local function IsOtherPlayerPart(part)
    if not part or not part:IsA("BasePart") then return false end
    local model = part:FindFirstAncestorOfClass("Model")
    if not model then return false end
    local pl = Players:GetPlayerFromCharacter(model)
    return pl ~= nil and pl ~= LocalPlayer
end

local function NearestPlayer(pos, maxDist)
    local best, bestD = nil, maxDist or math.huge
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and not Whitelist[p.UserId] then
            local r = GetRoot(p.Character)
            if r then
                local d = (r.Position - pos).Magnitude
                if d < bestD then best, bestD = p, d end
            end
        end
    end
    return best, bestD
end

local function ZeroMotion(char)
    for _, d in ipairs(char:GetDescendants()) do
        if d:IsA("BasePart") then
            d.AssemblyLinearVelocity = Vector3.zero
            d.AssemblyAngularVelocity = Vector3.zero
        end
    end
end

local function PartsOf(char)
    local c = PartCache[char]
    local now = tick()
    if not c or now - c.t > 0.75 then
        c = { list = {}, t = now }
        for _, d in ipairs(char:GetDescendants()) do
            if d:IsA("BasePart") then table.insert(c.list, d) end
        end
        PartCache[char] = c
    end
    return c.list
end

function Defense.ApplyStates()
    local hum = GetHum()
    if not hum then return end
    pcall(function()
        hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, not Config.AntiRagdoll)
        hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, not Config.AntiRagdoll)
    end)
end

function Defense.OnChange(key)
    if key == "AntiRagdoll" then Defense.ApplyStates() end
end

function Defense.StepCollisions()
    if not Config.AntiFling then return end
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and p.Character and not Whitelist[p.UserId] then
            for _, part in ipairs(PartsOf(p.Character)) do
                if part.CanCollide then part.CanCollide = false end
            end
        end
    end
end

function Defense.Tick(dt)
    beat = tick()
    local char = LocalPlayer.Character
    local root, hum = GetRoot(char), GetHum(char)
    if not root or not hum or hum.Health <= 0 then return end

    local vel = root.AssemblyLinearVelocity
    local ang = root.AssemblyAngularVelocity
    local horiz = Vector3.new(vel.X, 0, vel.Z).Magnitude
    local seated = hum.SeatPart ~= nil
    local limit = math.max(Config.MaxSpeed, hum.WalkSpeed * 8)
    local bad = (not seated) and (horiz > limit or vel.Y > Config.MaxSpeed * 1.5 or ang.Magnitude > Config.MaxSpin)

    -- Anti-Velocity
    if Config.AntiVelocity and bad then
        ZeroMotion(char)
        if lastSafe then MoveSelf(root, lastSafe) end
        if Cooldown("vel", 0.8) then
            local culprit = NearestPlayer(root.Position, 40)
            Block("FLING", "Fling force neutralized" .. (culprit and (" · " .. culprit.Name) or ""), culprit)
        end
    elseif not bad and hum.FloorMaterial ~= Enum.Material.Air and tick() - lastSafeStamp > 0.25 then
        lastSafe = root.CFrame
        lastSafeStamp = tick()
    end

    -- Anti-Teleport
    if Config.AntiTeleport and prevCF and tick() - spawnTime > 2 and tick() - selfMove > 0.3 then
        if (root.Position - prevCF.Position).Magnitude > Config.TeleportLimit then
            MoveSelf(root, prevCF)
            root.AssemblyLinearVelocity = Vector3.zero
            if Cooldown("tp", 1) then
                local culprit = NearestPlayer(root.Position, 60)
                Block("TELEPORT", "Forced teleport reverted", culprit)
            end
        else
            prevCF = root.CFrame
        end
    else
        prevCF = root.CFrame
    end

    -- Anti-Void
    if Config.AntiVoid then
        if root.Position.Y < Workspace.FallenPartsDestroyHeight + 40 then
            root.AssemblyLinearVelocity = Vector3.zero
            MoveSelf(root, lastSafe or CFrame.new(root.Position.X, 100, root.Position.Z))
            if Cooldown("void", 1) then Block("VOID", "Pulled back from the void") end
        end
    end

    -- Anti-Freeze
    if Config.AntiFreeze and root.Anchored and tick() - spawnTime > 3 then
        root.Anchored = false
        if Cooldown("freeze", 1) then Block("FREEZE", "Unfroze your character") end
    end

    -- Anti-Camera
    if Config.AntiCamera then
        local cam = Workspace.CurrentCamera
        if cam and cam.CameraType == Enum.CameraType.Custom and cam.CameraSubject ~= hum then
            cam.CameraSubject = hum
            if Cooldown("cam", 2) then Block("CAMERA", "Camera subject restored") end
        end
    end

    -- Per-player scan (radar + bang)
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and not Whitelist[p.UserId] then
            local pr = GetRoot(p.Character)
            local t = Track[p]
            if not t then t = { bang = 0 } Track[p] = t end
            if pr then
                local delta = pr.Position - root.Position
                local dist = delta.Magnitude

                if dist < 40 then
                    local pv, pa = pr.AssemblyLinearVelocity, pr.AssemblyAngularVelocity
                    if pa.Magnitude > Config.MaxSpin * 2 or pv.Magnitude > Config.MaxSpeed * 3 then
                        if Cooldown("radar" .. p.UserId, 5) then
                            Log("RADAR", "Fling-style motion from " .. p.Name)
                            RecordAttacker(p, "RADAR")
                            if UIHooks.Toast then UIHooks.Toast("RADAR", "Hostile motion: " .. p.Name) end
                        end
                    end
                end

                if Config.AntiBang and dist > 0.01 and dist < Config.BangDistance then
                    local behind = delta.Unit:Dot(root.CFrame.LookVector) < -0.2
                    if behind then t.bang += dt else t.bang = math.max(0, t.bang - dt * 2) end
                    if t.bang >= Config.BangTime and Cooldown("bang" .. p.UserId, 3) then
                        t.bang = 0
                        local away = root.CFrame.LookVector * 45 + Vector3.new(0, 4, 0)
                        MoveSelf(root, CFrame.new(root.Position + away, root.Position + away + root.CFrame.LookVector))
                        root.AssemblyLinearVelocity = Vector3.zero
                        Block("BANG", "Evaded clinging player: " .. p.Name, p)
                    end
                else
                    t.bang = math.max(0, t.bang - dt * 2)
                end
            else
                t.bang = 0
            end
        end
    end

    -- Anti-Noise (1 Hz)
    noiseClock += dt
    if noiseClock >= 1 then
        noiseClock = 0
        if Config.AntiNoise then
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= LocalPlayer and p.Character and not Whitelist[p.UserId] then
                    for _, d in ipairs(p.Character:GetDescendants()) do
                        if d:IsA("Sound") and d.Playing and d.Looped and d.Volume > 0 then
                            d.Volume = 0
                            if Cooldown("noise" .. p.UserId, 10) then
                                Block("NOISE", "Muted looping sound from " .. p.Name, p)
                            end
                        end
                    end
                end
            end
        end
    end
end

function Defense.BindCharacter(char)
    CharMaid:Clean()
    spawnTime = tick()
    lastSafe, prevCF = nil, nil

    local hum = char:WaitForChild("Humanoid", 10)
    Defense.ApplyStates()

    CharMaid:Add(char.DescendantAdded:Connect(function(d)
        if not Config.AntiAttach or tick() - spawnTime < 2 then return end
        if FORCE_CLASSES[d.ClassName] then
            task.defer(function()
                if d and d.Parent then
                    local n = d.ClassName
                    d:Destroy()
                    Block("ATTACH", "Removed forced mover: " .. n, NearestPlayer((GetRoot(char) or {}).Position or Vector3.zero, 40))
                end
            end)
        elseif d:IsA("WeldConstraint") or d:IsA("Weld") then
            task.wait()
            if not d.Parent then return end
            local other = (d.Part0 and d.Part0:IsDescendantOf(char)) and d.Part1 or d.Part0
            if IsOtherPlayerPart(other) then
                local model = other:FindFirstAncestorOfClass("Model")
                local culprit = model and Players:GetPlayerFromCharacter(model)
                d:Destroy()
                Block("ATTACH", "Cut weld to another player", culprit)
            end
        end
    end))

    if hum then
        CharMaid:Add(hum:GetPropertyChangedSignal("Sit"):Connect(function()
            if Config.AntiSeat and hum.Sit then
                task.defer(function()
                    hum.Sit = false
                    Block("SEAT", "Forced seating blocked")
                end)
            end
        end))
    end
end

function Defense.Connect()
    DefMaid:Clean()
    DefMaid:Add(RunService.Stepped:Connect(Defense.StepCollisions))
    DefMaid:Add(RunService.Heartbeat:Connect(Defense.Tick))
    beat = tick()
end

local defStarted = false
function Defense.Start()
    if defStarted then return end
    defStarted = true
    Defense.Connect()
    if LocalPlayer.Character then task.spawn(Defense.BindCharacter, LocalPlayer.Character) end
    MainMaid:Add(LocalPlayer.CharacterAdded:Connect(Defense.BindCharacter))
    MainMaid:Add(Players.PlayerRemoving:Connect(function(p)
        Track[p] = nil
        if p.Character then PartCache[p.Character] = nil end
    end))
    MainMaid:Add(function() DefMaid:Clean() CharMaid:Clean() end)
end

------------------------------------------------------------------------
-- ROOT GUI
------------------------------------------------------------------------
local Gui = New("ScreenGui", {
    Name = "LW_" .. HttpService:GenerateGUID(false):sub(1, 8),
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    DisplayOrder = 999999,
    IgnoreGuiInset = true,
}, GuiParent())
pcall(function() Gui.ScreenInsets = Enum.ScreenInsets.None end)
MainMaid:Add(Gui)

------------------------------------------------------------------------
-- LOADING SCREEN
------------------------------------------------------------------------
local TIPS = {
    "No blade shall pass the shield wall.",
    "Every fling breaks upon the anvil of the Warden.",
    "The void shall not claim the vigilant.",
    "Stand firm. The walls remember every strike.",
    "Forged in ember, tempered in code.",
}

local function RunLoadingScreen(steps)
    local loadMaid = Maid.new()

    local blur = Instance.new("BlurEffect")
    blur.Name = "LW_" .. HttpService:GenerateGUID(false):sub(1, 6)
    blur.Size = 0
    blur.Parent = Lighting
    MainMaid:Add(blur)
    Tween(blur, 0.8, { Size = 22 })

    local root = New("Frame", {
        Name = "LW_Loading",
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
        ZIndex = 50,
    }, Gui)

    New("UIGradient", {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(46, 8, 12)),
            ColorSequenceKeypoint.new(0.5, Color3.fromRGB(8, 5, 7)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(34, 12, 6)),
        }),
        Rotation = 90,
    }, root)

    local flash = New("Frame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Color3.fromRGB(255, 235, 220),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = 70,
    }, root)

    local center = New("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(440, 440),
        BackgroundTransparency = 1,
        ZIndex = 51,
    }, root)
    local cscale = New("UIScale", { Scale = math.min(1, Workspace.CurrentCamera and (Workspace.CurrentCamera.ViewportSize.Y / 520) or 1) }, center)

    -- rotating arc rings
    local function Ring(size, thick, speed, colorKey, arcs)
        local f = New("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromOffset(220, 110),
            Size = UDim2.fromOffset(size, size),
            BackgroundTransparency = 1,
            ZIndex = 52,
        }, center)
        New("UICorner", { CornerRadius = UDim.new(0.5, 0) }, f)
        local st = New("UIStroke", {
            Color = "@" .. colorKey,
            Thickness = thick,
            ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        }, f)
        local pts = { NumberSequenceKeypoint.new(0, 0) }
        local seg = 1 / arcs
        for i = 0, arcs - 1 do
            local a = i * seg
            if i > 0 then table.insert(pts, NumberSequenceKeypoint.new(a, 0)) end
            table.insert(pts, NumberSequenceKeypoint.new(a + seg * 0.55, 0))
            table.insert(pts, NumberSequenceKeypoint.new(math.min(a + seg * 0.56, 0.999), 1))
            table.insert(pts, NumberSequenceKeypoint.new(math.min(a + seg * 0.98, 0.9995), 1))
        end
        table.insert(pts, NumberSequenceKeypoint.new(1, 1))
        local g = New("UIGradient", { Transparency = NumberSequence.new(pts) }, st)
        loadMaid:Add(RunService.RenderStepped:Connect(function(dt)
            g.Rotation = (g.Rotation + speed * dt) % 360
        end))
        return f
    end
    Ring(210, 3, 70, "Blood", 3)
    Ring(172, 2, -110, "Ember", 4)
    Ring(138, 3, 150, "Gold", 2)
    Ring(104, 1, -60, "Dim", 6)

    local emblem = New("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromOffset(220, 110),
        Size = UDim2.fromOffset(100, 100),
        BackgroundTransparency = 1,
        ZIndex = 54,
    }, center)
    local escale = New("UIScale", { Scale = 0 }, emblem)
    for _, rot in ipairs({ 45, -45 }) do
        local blade = New("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(9, 108),
            Rotation = rot,
            BackgroundColor3 = "@Gold",
            BorderSizePixel = 0,
            ZIndex = 54,
        }, emblem)
        Round(blade, 4)
        New("UIStroke", { Color = "@Blood", Thickness = 1.5 }, blade)
        local guard = New("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.74),
            Size = UDim2.fromOffset(36, 7),
            BackgroundColor3 = "@Ember",
            BorderSizePixel = 0,
            ZIndex = 55,
        }, blade)
        Round(guard, 3)
    end
    local core = New("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(28, 28),
        Rotation = 45,
        BackgroundColor3 = "@Blood",
        BorderSizePixel = 0,
        ZIndex = 56,
    }, emblem)
    Round(core, 4)
    New("UIStroke", { Color = "@Gold", Thickness = 2 }, core)
    Tween(escale, 0.7, { Scale = 1 }, Enum.EasingStyle.Back)

    local title = New("TextLabel", {
        Size = UDim2.new(1, 0, 0, 44),
        Position = UDim2.fromOffset(0, 236),
        BackgroundTransparency = 1,
        Text = "",
        TextSize = 38,
        Font = Enum.Font.Fantasy,
        TextColor3 = "@Text",
        ZIndex = 52,
    }, center)
    New("UIStroke", { Color = "@Blood", Thickness = 1.5, Transparency = 0.3 }, title)

    local sub = New("TextLabel", {
        Size = UDim2.new(1, 0, 0, 24),
        Position = UDim2.fromOffset(0, 280),
        BackgroundTransparency = 1,
        Text = "حارس الأساطير",
        TextTransparency = 1,
        TextSize = 22,
        Font = Enum.Font.SourceSansBold,
        TextColor3 = "@Gold",
        ZIndex = 52,
    }, center)

    local barBg = New("Frame", {
        Size = UDim2.fromOffset(340, 12),
        Position = UDim2.new(0.5, -170, 0, 328),
        BackgroundColor3 = "@Panel",
        BorderSizePixel = 0,
        ZIndex = 52,
    }, center)
    Round(barBg, 6)
    Stroke(barBg, "Edge", 1)
    local fill = New("Frame", {
        Size = UDim2.fromScale(0, 1),
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
        ZIndex = 53,
    }, barBg)
    Round(fill, 6)
    local lava = New("UIGradient", {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Theme.Blood),
            ColorSequenceKeypoint.new(0.5, Theme.Ember),
            ColorSequenceKeypoint.new(1, Theme.Gold),
        }),
    }, fill)
    local spark = New("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Size = UDim2.fromOffset(14, 14),
        Position = UDim2.fromScale(0, 0.5),
        BackgroundColor3 = "@Gold",
        BorderSizePixel = 0,
        ZIndex = 55,
    }, barBg)
    Round(spark, 7)
    New("UIStroke", { Color = "@Ember", Thickness = 3, Transparency = 0.4 }, spark)

    local status = New("TextLabel", {
        Size = UDim2.new(1, 0, 0, 20),
        Position = UDim2.fromOffset(0, 350),
        BackgroundTransparency = 1,
        Text = "Awakening the guardians...",
        TextSize = 14,
        Font = Enum.Font.GothamMedium,
        TextColor3 = "@Dim",
        ZIndex = 52,
    }, center)
    local pct = New("TextLabel", {
        Size = UDim2.new(1, 0, 0, 20),
        Position = UDim2.fromOffset(0, 372),
        BackgroundTransparency = 1,
        Text = "0%",
        TextSize = 15,
        Font = Enum.Font.GothamBlack,
        TextColor3 = "@Gold",
        ZIndex = 52,
    }, center)
    local tip = New("TextLabel", {
        AnchorPoint = Vector2.new(0.5, 1),
        Position = UDim2.new(0.5, 0, 1, -22),
        Size = UDim2.new(1, -40, 0, 20),
        BackgroundTransparency = 1,
        Text = TIPS[1],
        TextSize = 13,
        Font = Enum.Font.GothamMedium,
        TextColor3 = "@Dim",
        ZIndex = 52,
    }, root)

    -- lava shimmer
    task.spawn(function()
        while root.Parent and Alive do
            lava.Offset = Vector2.new(-0.4, 0)
            Tween(lava, 1.2, { Offset = Vector2.new(0.4, 0) }, Enum.EasingStyle.Sine).Completed:Wait()
        end
    end)

    -- embers
    local rng = Random.new()
    task.spawn(function()
        while root.Parent and Alive do
            local size = rng:NextInteger(2, 6)
            local x = rng:NextNumber(0, 1)
            local e = New("Frame", {
                Size = UDim2.fromOffset(size, size),
                Position = UDim2.fromScale(x, 1.02),
                BackgroundColor3 = (rng:NextNumber() > 0.5) and Theme.Ember or Theme.Gold,
                BorderSizePixel = 0,
                ZIndex = 51,
            }, root)
            Round(e, 3)
            local life = rng:NextNumber(2.5, 5)
            Tween(e, life, {
                Position = UDim2.fromScale(x + rng:NextNumber(-0.1, 0.1), rng:NextNumber(0.05, 0.6)),
                BackgroundTransparency = 1,
            }, Enum.EasingStyle.Sine)
            task.delay(life, function() e:Destroy() end)
            task.wait(0.04)
        end
    end)

    -- lightning + shake
    local function Strike()
        flash.BackgroundTransparency = 0.7
        Tween(flash, 0.12, { BackgroundTransparency = 1 })
        task.wait(0.14)
        flash.BackgroundTransparency = 0.82
        Tween(flash, 0.4, { BackgroundTransparency = 1 })
        for _ = 1, 6 do
            center.Position = UDim2.new(0.5, rng:NextInteger(-6, 6), 0.5, rng:NextInteger(-6, 6))
            task.wait(0.02)
        end
        center.Position = UDim2.fromScale(0.5, 0.5)
    end
    task.spawn(function()
        while root.Parent and Alive do
            task.wait(rng:NextNumber(1.2, 2.6))
            if not root.Parent then break end
            Strike()
        end
    end)

    -- emblem pulse
    task.spawn(function()
        while root.Parent and Alive do
            Tween(escale, 0.8, { Scale = 1.08 }, Enum.EasingStyle.Sine)
            task.wait(0.8)
            Tween(escale, 0.8, { Scale = 1 }, Enum.EasingStyle.Sine)
            task.wait(0.8)
        end
    end)

    -- typewriter title
    local full = "LEGENDARY WARDEN"
    task.wait(0.4)
    for i = 1, #full do
        title.Text = full:sub(1, i)
        task.wait(0.05)
    end
    Tween(sub, 0.6, { TextTransparency = 0 })
    task.wait(0.3)

    -- steps
    for i, step in ipairs(steps) do
        status.Text = step.text
        tip.Text = TIPS[(i - 1) % #TIPS + 1]
        local ok, err = pcall(step.run)
        if not ok then Log("ERROR", step.text .. " failed: " .. tostring(err)) end
        local p = i / #steps
        Tween(fill, 0.4, { Size = UDim2.fromScale(p, 1) })
        Tween(spark, 0.4, { Position = UDim2.fromScale(p, 0.5) })
        pct.Text = math.floor(p * 100) .. "%"
        task.wait(0.5)
    end

    status.Text = "SHIELD WALL RAISED"
    status.TextColor3 = Theme.Ok
    task.spawn(Strike)
    task.wait(0.8)

    Tween(blur, 0.7, { Size = 0 })
    Tween(center, 0.3, { Position = UDim2.fromScale(0.5, 0.46) })
    for _, d in ipairs(center:GetDescendants()) do
        if d:IsA("TextLabel") then Tween(d, 0.3, { TextTransparency = 1 }) end
        if d:IsA("Frame") then Tween(d, 0.3, { BackgroundTransparency = 1 }) end
        if d:IsA("UIStroke") then Tween(d, 0.3, { Transparency = 1 }) end
    end
    Tween(root, 0.7, { BackgroundTransparency = 1 }).Completed:Wait()
    loadMaid:Clean()
    root:Destroy()
    blur:Destroy()
end

------------------------------------------------------------------------
-- MAIN UI
------------------------------------------------------------------------
local UI = {}
local ToggleRows = {}

local KIND_COLORS = {
    FLING = "Ember", BANG = "Blood", ATTACH = "Gold", VOID = "Gold", SEAT = "Gold",
    RADAR = "Ember", CONFIG = "Dim", ERROR = "Blood", TELEPORT = "Ember", FREEZE = "Gold",
    CAMERA = "Gold", NOISE = "Gold", TAMPER = "Blood", SYSTEM = "Ok",
}

local MODULES = {
    { "AntiFling",    "Anti-Fling",    "Other players can't collide with or push you" },
    { "AntiVelocity", "Anti-Velocity", "Cancels abnormal speed/spin, restores safe spot" },
    { "AntiBang",     "Anti-Bang",     "Evades players glued behind you" },
    { "AntiAttach",   "Anti-Attach",   "Removes forced movers and welds to other players" },
    { "AntiVoid",     "Anti-Void",     "Pulls you back from the void" },
    { "AntiRagdoll",  "Anti-Ragdoll",  "Blocks ragdoll / falling-down states" },
    { "AntiNoise",    "Anti-Noise",    "Mutes looping sounds from other players" },
    { "AntiFreeze",   "Anti-Freeze",   "Unanchors your character (off: breaks cutscenes)" },
    { "AntiTeleport", "Anti-Teleport", "Reverts sudden forced teleports (off: breaks portals)" },
    { "AntiCamera",   "Anti-Camera",   "Restores camera subject if hijacked" },
    { "AntiSeat",     "Anti-Seat",     "Blocks ALL sitting (off: breaks legit seats)" },
    { "Tamper",       "Integrity Watchdog", "Revives UI + defense loop if killed" },
}

local function BuildUI()
    if UI.Root then pcall(function() UI.Root:Destroy() end) end
    table.clear(Refreshers)
    table.clear(ToggleRows)

    local vp = Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
    local W, H = 600, 380

    local Root = New("Frame", { Name = "Root", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, Gui)
    UI.Root = Root

    local Main = New("Frame", {
        Name = "Main",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(W, H),
        BackgroundColor3 = "@Bg",
        BorderSizePixel = 0,
        ClipsDescendants = true,
    }, Root)
    UI.Main = Main
    Round(Main, 12)
    local mainStroke = Stroke(Main, "Blood", 2)
    New("UIGradient", {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 190, 190)),
        }),
        Rotation = 90,
    }, Main)
    local autoScale = math.min(1, (vp.X - 20) / W, (vp.Y - 20) / H)
    local mainScale = New("UIScale", { Scale = 0.85 * autoScale * Prefs.UIScale }, Main)
    local function TargetScale() return autoScale * Prefs.UIScale end

    task.spawn(function()
        while Main.Parent and Alive do
            Tween(mainStroke, 1.5, { Color = Theme.Ember }, Enum.EasingStyle.Sine)
            task.wait(1.5)
            Tween(mainStroke, 1.5, { Color = Theme.Blood }, Enum.EasingStyle.Sine)
            task.wait(1.5)
        end
    end)

    -- ember dust in the background of the window
    task.spawn(function()
        local rng = Random.new()
        while Main.Parent and Alive do
            if Main.Visible then
                local s = rng:NextInteger(2, 4)
                local x = rng:NextNumber(0.25, 1)
                local e = New("Frame", {
                    Size = UDim2.fromOffset(s, s),
                    Position = UDim2.fromScale(x, 1),
                    BackgroundColor3 = "@Ember",
                    BackgroundTransparency = 0.5,
                    BorderSizePixel = 0,
                    ZIndex = 1,
                }, Main)
                Round(e, 2)
                local life = rng:NextNumber(3, 5)
                Tween(e, life, { Position = UDim2.fromScale(x + rng:NextNumber(-0.05, 0.05), 0.1), BackgroundTransparency = 1 }, Enum.EasingStyle.Sine)
                task.delay(life, function() e:Destroy() end)
            end
            task.wait(0.35)
        end
    end)

    -- Sidebar
    local Side = New("Frame", {
        Size = UDim2.new(0, 140, 1, 0),
        BackgroundColor3 = "@Panel",
        BorderSizePixel = 0,
        ZIndex = 2,
    }, Main)
    New("TextLabel", {
        Size = UDim2.new(1, 0, 0, 42),
        Position = UDim2.fromOffset(0, 8),
        BackgroundTransparency = 1,
        Text = "W",
        TextSize = 34,
        Font = Enum.Font.Fantasy,
        TextColor3 = "@Gold",
        ZIndex = 3,
    }, Side)
    New("TextLabel", {
        Size = UDim2.new(1, 0, 0, 20),
        Position = UDim2.fromOffset(0, 48),
        BackgroundTransparency = 1,
        Text = "WARDEN",
        TextSize = 18,
        Font = Enum.Font.Fantasy,
        TextColor3 = "@Text",
        ZIndex = 3,
    }, Side)
    New("TextLabel", {
        Size = UDim2.new(1, 0, 0, 16),
        Position = UDim2.new(0, 0, 1, -22),
        BackgroundTransparency = 1,
        Text = "v2 · ARMED",
        TextSize = 10,
        Font = Enum.Font.GothamBold,
        TextColor3 = "@Dim",
        ZIndex = 3,
    }, Side)

    local indicator = New("Frame", {
        Size = UDim2.fromOffset(4, 30),
        Position = UDim2.fromOffset(0, 84),
        BackgroundColor3 = "@Ember",
        BorderSizePixel = 0,
        ZIndex = 4,
    }, Side)
    Round(indicator, 2)

    -- Header
    local Header = New("Frame", {
        Size = UDim2.new(1, -140, 0, 48),
        Position = UDim2.fromOffset(140, 0),
        BackgroundColor3 = "@Panel2",
        BorderSizePixel = 0,
        ZIndex = 2,
    }, Main)
    local pageTitle = New("TextLabel", {
        Size = UDim2.new(0.4, 0, 1, 0),
        Position = UDim2.fromOffset(14, 0),
        BackgroundTransparency = 1,
        Text = "SHIELD",
        TextXAlignment = Enum.TextXAlignment.Left,
        TextSize = 20,
        Font = Enum.Font.Fantasy,
        TextColor3 = "@Text",
        ZIndex = 3,
    }, Header)
    local chipBlocked = New("TextLabel", {
        Size = UDim2.fromOffset(110, 22),
        Position = UDim2.new(1, -250, 0.5, -11),
        BackgroundColor3 = "@Panel",
        Text = "BLOCKED 0",
        TextSize = 11,
        Font = Enum.Font.GothamBlack,
        TextColor3 = "@Gold",
        ZIndex = 3,
    }, Header)
    Round(chipBlocked, 11)
    Stroke(chipBlocked, "Edge", 1)
    local chipUptime = New("TextLabel", {
        Size = UDim2.fromOffset(86, 22),
        Position = UDim2.new(1, -134, 0.5, -11),
        BackgroundColor3 = "@Panel",
        Text = "00:00",
        TextSize = 11,
        Font = Enum.Font.GothamBlack,
        TextColor3 = "@Ok",
        ZIndex = 3,
    }, Header)
    Round(chipUptime, 11)
    Stroke(chipUptime, "Edge", 1)
    UIHooks.Uptime = function(txt) if chipUptime.Parent then chipUptime.Text = txt end end

    local function HeaderBtn(txt, xOff, colorKey)
        local b = New("TextButton", {
            Size = UDim2.fromOffset(26, 24),
            Position = UDim2.new(1, xOff, 0.5, -12),
            BackgroundColor3 = "@Panel",
            Text = txt,
            TextSize = 14,
            Font = Enum.Font.GothamBold,
            TextColor3 = "@" .. colorKey,
            ZIndex = 3,
        }, Header)
        Round(b, 6)
        Stroke(b, "Edge", 1)
        return b
    end
    local closeBtn = HeaderBtn("X", -34, "Blood")
    local miniBtn = HeaderBtn("—", -66, "Gold")
    chipBlocked.Position = UDim2.new(1, -266, 0.5, -11)
    chipUptime.Position = UDim2.new(1, -158, 0.5, -11)
    chipBlocked.Size = UDim2.fromOffset(104, 22)
    chipUptime.Size = UDim2.fromOffset(60, 22)

    -- drag (header + sidebar)
    do
        local dragging, dragStart, startPos
        local function Begin(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
                dragging, dragStart, startPos = true, i.Position, Main.Position
            end
        end
        MainMaid:Add(Header.InputBegan:Connect(Begin))
        MainMaid:Add(Side.InputBegan:Connect(Begin))
        MainMaid:Add(UserInputService.InputChanged:Connect(function(i)
            if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
                local d = i.Position - dragStart
                Main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
            end
        end))
        MainMaid:Add(UserInputService.InputEnded:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
                dragging = false
            end
        end))
    end

    -- Pages + tabs
    local Pages, TabButtons, TabOrder = {}, {}, {}
    local function ShowTab(name, label, y)
        for n, pg in pairs(Pages) do pg.Visible = (n == name) end
        for n, b in pairs(TabButtons) do b.TextColor3 = (n == name) and Theme.Text or Theme.Dim end
        pageTitle.Text = label
        Tween(indicator, 0.25, { Position = UDim2.fromOffset(0, y + 4) }, Enum.EasingStyle.Back)
    end

    local function MakeTab(name, label, icon, index)
        local y = 84 + (index - 1) * 42
        local b = New("TextButton", {
            Size = UDim2.new(1, -16, 0, 38),
            Position = UDim2.fromOffset(12, y),
            BackgroundTransparency = 1,
            Text = label,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextSize = 14,
            Font = Enum.Font.GothamBold,
            TextColor3 = "@Dim",
            AutoButtonColor = false,
            ZIndex = 3,
        }, Side)
        TabButtons[name] = b
        local pg = New("ScrollingFrame", {
            Size = UDim2.new(1, -156, 1, -62),
            Position = UDim2.fromOffset(148, 56),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ScrollBarThickness = 3,
            ScrollBarImageColor3 = "@Blood",
            CanvasSize = UDim2.new(),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            Visible = false,
            ZIndex = 2,
        }, Main)
        New("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, pg)
        Pages[name] = pg
        b.MouseButton1Click:Connect(function() ShowTab(name, label, y) end)
        TabOrder[name] = y
        return pg
    end

    local ShieldPage = MakeTab("shield", "SHIELD", "", 1)
    local RadarPage  = MakeTab("radar",  "RADAR",  "", 2)
    local StatsPage  = MakeTab("stats",  "STATS",  "", 3)
    local TunePage   = MakeTab("tune",   "TUNING", "", 4)
    local SysPage    = MakeTab("sys",    "SYSTEM", "", 5)

    ----------------------------------------------------------------
    -- SHIELD PAGE
    ----------------------------------------------------------------
    local card = New("Frame", {
        Size = UDim2.new(1, -6, 0, 76),
        BackgroundColor3 = "@Panel",
        LayoutOrder = 0,
        ZIndex = 2,
    }, ShieldPage)
    Round(card, 10)
    Stroke(card, "Edge", 1)
    local orb = New("Frame", {
        Size = UDim2.fromOffset(46, 46),
        Position = UDim2.fromOffset(16, 15),
        BackgroundColor3 = "@Ok",
        ZIndex = 3,
    }, card)
    Round(orb, 23)
    local orbStroke = New("UIStroke", { Color = "@Ok", Thickness = 4, Transparency = 0.6 }, orb)
    New("TextLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Text = "W",
        TextSize = 24,
        Font = Enum.Font.Fantasy,
        ZIndex = 4,
    }, orb)
    local statusBig = New("TextLabel", {
        Size = UDim2.new(1, -90, 0, 30),
        Position = UDim2.fromOffset(74, 12),
        BackgroundTransparency = 1,
        Text = "PROTECTED",
        TextXAlignment = Enum.TextXAlignment.Left,
        TextSize = 24,
        Font = Enum.Font.Fantasy,
        TextColor3 = "@Ok",
        ZIndex = 3,
    }, card)
    local statusSmall = New("TextLabel", {
        Size = UDim2.new(1, -90, 0, 18),
        Position = UDim2.fromOffset(74, 44),
        BackgroundTransparency = 1,
        Text = "",
        TextXAlignment = Enum.TextXAlignment.Left,
        TextSize = 12,
        Font = Enum.Font.GothamMedium,
        TextColor3 = "@Dim",
        ZIndex = 3,
    }, card)

    task.spawn(function()
        while orb.Parent and Alive do
            Tween(orbStroke, 1, { Thickness = 9, Transparency = 0.85 }, Enum.EasingStyle.Sine)
            task.wait(1)
            Tween(orbStroke, 1, { Thickness = 4, Transparency = 0.6 }, Enum.EasingStyle.Sine)
            task.wait(1)
        end
    end)

    local function RefreshStatus()
        local on, total = 0, 0
        for _, m in ipairs(MODULES) do
            total += 1
            if Config[m[1]] then on += 1 end
        end
        local key, text
        if on >= 8 then key, text = "Ok", "PROTECTED"
        elseif on >= 4 then key, text = "Gold", "PARTIAL"
        else key, text = "Blood", "EXPOSED" end
        statusBig.Text = text
        statusBig.TextColor3 = Theme[key]
        orb.BackgroundColor3 = Theme[key]
        orbStroke.Color = Theme[key]
        statusSmall.Text = on .. " / " .. total .. " modules armed"
    end
    table.insert(Refreshers, RefreshStatus)

    local function MakeToggle(parent, order, key, title, desc)
        local row = New("Frame", {
            Size = UDim2.new(1, -6, 0, 52),
            BackgroundColor3 = "@Panel",
            LayoutOrder = order,
            ZIndex = 2,
        }, parent)
        Round(row, 8)
        Stroke(row, "Edge", 1)
        New("TextLabel", {
            Size = UDim2.new(1, -80, 0, 20),
            Position = UDim2.fromOffset(10, 6),
            BackgroundTransparency = 1,
            Text = title,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextSize = 14,
            Font = Enum.Font.GothamBold,
            TextColor3 = "@Text",
            ZIndex = 3,
        }, row)
        New("TextLabel", {
            Size = UDim2.new(1, -80, 0, 18),
            Position = UDim2.fromOffset(10, 27),
            BackgroundTransparency = 1,
            Text = desc,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextSize = 11,
            Font = Enum.Font.Gotham,
            TextColor3 = "@Dim",
            TextTruncate = Enum.TextTruncate.AtEnd,
            ZIndex = 3,
        }, row)
        local sw = New("TextButton", {
            Size = UDim2.fromOffset(46, 22),
            Position = UDim2.new(1, -58, 0.5, -11),
            Text = "",
            AutoButtonColor = false,
            BackgroundColor3 = "@Panel2",
            ZIndex = 3,
        }, row)
        Round(sw, 11)
        local swStroke = Stroke(sw, "Edge", 1)
        local knob = New("Frame", {
            Size = UDim2.fromOffset(16, 16),
            Position = UDim2.fromOffset(3, 3),
            BackgroundColor3 = "@Dim",
            BorderSizePixel = 0,
            ZIndex = 4,
        }, sw)
        Round(knob, 8)

        local function Render()
            local on = Config[key]
            Tween(knob, 0.15, {
                Position = on and UDim2.fromOffset(27, 3) or UDim2.fromOffset(3, 3),
                BackgroundColor3 = on and Theme.Gold or Theme.Dim,
            })
            Tween(sw, 0.15, { BackgroundColor3 = on and Theme.Blood or Theme.Panel2 })
            swStroke.Color = on and Theme.Ember or Theme.Edge
        end
        Render()
        table.insert(Refreshers, Render)
        ToggleRows[key] = Render

        sw.MouseButton1Click:Connect(function()
            Config[key] = not Config[key]
            Render()
            RefreshStatus()
            Defense.OnChange(key)
            Log("CONFIG", title .. (Config[key] and " enabled" or " disabled"))
        end)
    end

    for i, m in ipairs(MODULES) do MakeToggle(ShieldPage, i, m[1], m[2], m[3]) end
    RefreshStatus()

    ----------------------------------------------------------------
    -- RADAR PAGE
    ----------------------------------------------------------------
    local function SectionLabel(parent, order, text)
        return New("TextLabel", {
            Size = UDim2.new(1, -6, 0, 20),
            BackgroundTransparency = 1,
            Text = text,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextSize = 12,
            Font = Enum.Font.GothamBlack,
            TextColor3 = "@Gold",
            LayoutOrder = order,
            ZIndex = 2,
        }, parent)
    end

    SectionLabel(RadarPage, 1, "HOSTILES")
    local AttackFrame = New("Frame", {
        Size = UDim2.new(1, -6, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        LayoutOrder = 2,
    }, RadarPage)
    New("UIListLayout", { Padding = UDim.new(0, 4) }, AttackFrame)
    local noHostile = New("TextLabel", {
        Size = UDim2.new(1, 0, 0, 26),
        BackgroundTransparency = 1,
        Text = "No hostiles detected. The walls are quiet.",
        TextSize = 12,
        Font = Enum.Font.GothamMedium,
        TextColor3 = "@Dim",
        ZIndex = 2,
    }, AttackFrame)

    local attackerRows = {}
    local function KindsText(a)
        local parts = {}
        for k, n in pairs(a.kinds) do table.insert(parts, k .. "×" .. n) end
        table.sort(parts)
        return table.concat(parts, "  ")
    end

    UIHooks.OnAttacker = function(uid, a)
        noHostile.Visible = false
        local r = attackerRows[uid]
        if not r then
            local row = New("Frame", {
                Size = UDim2.new(1, 0, 0, 44),
                BackgroundColor3 = "@Panel",
                ZIndex = 2,
            }, AttackFrame)
            Round(row, 8)
            Stroke(row, "Blood", 1)
            local nameL = New("TextLabel", {
                Size = UDim2.new(1, -100, 0, 20),
                Position = UDim2.fromOffset(10, 4),
                BackgroundTransparency = 1,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextSize = 13,
                Font = Enum.Font.GothamBold,
                TextColor3 = "@Text",
                ZIndex = 3,
            }, row)
            local infoL = New("TextLabel", {
                Size = UDim2.new(1, -100, 0, 16),
                Position = UDim2.fromOffset(10, 24),
                BackgroundTransparency = 1,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextSize = 11,
                Font = Enum.Font.Gotham,
                TextColor3 = "@Dim",
                TextTruncate = Enum.TextTruncate.AtEnd,
                ZIndex = 3,
            }, row)
            local trust = New("TextButton", {
                Size = UDim2.fromOffset(74, 26),
                Position = UDim2.new(1, -82, 0.5, -13),
                BackgroundColor3 = "@Panel2",
                Text = "TRUST",
                TextSize = 11,
                Font = Enum.Font.GothamBlack,
                TextColor3 = "@Gold",
                ZIndex = 3,
            }, row)
            Round(trust, 6)
            Stroke(trust, "Edge", 1)
            trust.MouseButton1Click:Connect(function()
                Whitelist[uid] = not Whitelist[uid] or nil
                trust.Text = Whitelist[uid] and "TRUSTED" or "TRUST"
                trust.TextColor3 = Whitelist[uid] and Theme.Ok or Theme.Gold
                Log("CONFIG", (Whitelist[uid] and "Trusted " or "Untrusted ") .. a.name)
            end)
            r = { row = row, nameL = nameL, infoL = infoL }
            attackerRows[uid] = r
        end
        r.nameL.Text = string.format("%s  ·  %d hits", a.name, a.hits)
        r.infoL.Text = KindsText(a) .. "   (last " .. a.last .. ")"
    end

    SectionLabel(RadarPage, 3, "BATTLE LOG")
    local LogFrame = New("Frame", {
        Size = UDim2.new(1, -6, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        LayoutOrder = 4,
    }, RadarPage)
    New("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, LogFrame)
    local logRows, logCounter = {}, 0

    local function AddLogRow(entry)
        logCounter += 1
        local row = New("Frame", {
            Size = UDim2.new(1, 0, 0, 30),
            BackgroundColor3 = "@Panel",
            LayoutOrder = -logCounter,
            ZIndex = 2,
        }, LogFrame)
        Round(row, 6)
        New("Frame", {
            Size = UDim2.new(0, 3, 1, -8),
            Position = UDim2.fromOffset(4, 4),
            BackgroundColor3 = "@" .. (KIND_COLORS[entry.kind] or "Dim"),
            BorderSizePixel = 0,
            ZIndex = 3,
        }, row)
        New("TextLabel", {
            Size = UDim2.new(1, -20, 1, 0),
            Position = UDim2.fromOffset(14, 0),
            BackgroundTransparency = 1,
            Text = string.format("[%s] %s · %s", entry.time, entry.kind, entry.msg),
            TextXAlignment = Enum.TextXAlignment.Left,
            TextSize = 11,
            Font = Enum.Font.GothamMedium,
            TextColor3 = "@Text",
            TextTruncate = Enum.TextTruncate.AtEnd,
            ZIndex = 3,
        }, row)
        table.insert(logRows, row)
        if #logRows > 60 then
            local old = table.remove(logRows, 1)
            old:Destroy()
        end
    end
    for _, e in ipairs(LogStore) do AddLogRow(e) end
    UIHooks.OnLog = AddLogRow
    for uid, a in pairs(Attackers) do UIHooks.OnAttacker(uid, a) end

    ----------------------------------------------------------------
    -- STATS PAGE
    ----------------------------------------------------------------
    SectionLabel(StatsPage, 1, "THREATS PER 5s  (last 24 intervals)")
    local graph = New("Frame", {
        Size = UDim2.new(1, -6, 0, 120),
        BackgroundColor3 = "@Panel",
        LayoutOrder = 2,
        ZIndex = 2,
    }, StatsPage)
    Round(graph, 8)
    Stroke(graph, "Edge", 1)
    local bars = {}
    for i = 1, 24 do
        local bar = New("Frame", {
            AnchorPoint = Vector2.new(0, 1),
            Size = UDim2.new(1 / 24, -3, 0, 2),
            Position = UDim2.new((i - 1) / 24, 2, 1, -6),
            BackgroundColor3 = "@Ember",
            BorderSizePixel = 0,
            ZIndex = 3,
        }, graph)
        Round(bar, 2)
        bars[i] = bar
    end
    local function RedrawGraph()
        local data = {}
        local n = #Stats.Buckets
        for i = 1, 24 do data[i] = Stats.Buckets[n - 24 + i] or 0 end
        data[24] = Stats.Current
        local mx = 1
        for _, v in ipairs(data) do mx = math.max(mx, v) end
        for i = 1, 24 do
            Tween(bars[i], 0.3, { Size = UDim2.new(1 / 24, -3, 0, 2 + (108 * data[i] / mx)) })
        end
    end

    SectionLabel(StatsPage, 3, "BY CATEGORY")
    local kindLabel = New("TextLabel", {
        Size = UDim2.new(1, -6, 0, 100),
        BackgroundColor3 = "@Panel",
        LayoutOrder = 4,
        Text = "",
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        TextWrapped = true,
        TextSize = 12,
        Font = Enum.Font.GothamMedium,
        TextColor3 = "@Text",
        ZIndex = 2,
    }, StatsPage)
    Round(kindLabel, 8)
    Stroke(kindLabel, "Edge", 1)
    New("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingTop = UDim.new(0, 8) }, kindLabel)

    local function RedrawKinds()
        local lines = {}
        for k, n in pairs(Stats.Kinds) do table.insert(lines, string.format("%-9s %d", k, n)) end
        table.sort(lines)
        kindLabel.Text = (#lines > 0) and table.concat(lines, "\n") or "Nothing blocked yet."
    end
    RedrawKinds()

    UIHooks.OnStats = function()
        chipBlocked.Text = "BLOCKED " .. Stats.Blocked
        RedrawKinds()
        RedrawGraph()
    end
    UIHooks.OnStats()

    ----------------------------------------------------------------
    -- Steppers
    ----------------------------------------------------------------
    local function MakeStepper(parent, order, tbl, key, title, step, min, max, onChange)
        local row = New("Frame", {
            Size = UDim2.new(1, -6, 0, 44),
            BackgroundColor3 = "@Panel",
            LayoutOrder = order,
            ZIndex = 2,
        }, parent)
        Round(row, 8)
        Stroke(row, "Edge", 1)
        New("TextLabel", {
            Size = UDim2.new(1, -170, 1, 0),
            Position = UDim2.fromOffset(10, 0),
            BackgroundTransparency = 1,
            Text = title,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextSize = 13,
            Font = Enum.Font.GothamBold,
            TextColor3 = "@Text",
            ZIndex = 3,
        }, row)
        local val = New("TextLabel", {
            Size = UDim2.fromOffset(60, 28),
            Position = UDim2.new(1, -102, 0.5, -14),
            BackgroundTransparency = 1,
            Text = tostring(tbl[key]),
            TextSize = 14,
            Font = Enum.Font.GothamBlack,
            TextColor3 = "@Gold",
            ZIndex = 3,
        }, row)
        local function Btn(txt, x, delta)
            local b = New("TextButton", {
                Size = UDim2.fromOffset(28, 28),
                Position = UDim2.new(1, x, 0.5, -14),
                BackgroundColor3 = "@Panel2",
                Text = txt,
                TextSize = 16,
                Font = Enum.Font.GothamBold,
                TextColor3 = "@Text",
                ZIndex = 3,
            }, row)
            Round(b, 6)
            Stroke(b, "Edge", 1)
            b.MouseButton1Click:Connect(function()
                tbl[key] = math.clamp(math.round((tbl[key] + delta) * 100) / 100, min, max)
                val.Text = tostring(tbl[key])
                if onChange then onChange() end
            end)
        end
        Btn("-", -140, -step)
        Btn("+", -38, step)
        table.insert(Refreshers, function() val.Text = tostring(tbl[key]) end)
    end

    ----------------------------------------------------------------
    -- TUNING PAGE
    ----------------------------------------------------------------
    MakeStepper(TunePage, 1, Config, "MaxSpeed",      "Max horizontal speed",  25, 50, 2000)
    MakeStepper(TunePage, 2, Config, "MaxSpin",       "Max spin (rad/s)",      10, 10, 500)
    MakeStepper(TunePage, 3, Config, "BangDistance",  "Bang detect distance",  0.5, 2, 10)
    MakeStepper(TunePage, 4, Config, "BangTime",      "Bang detect time (s)",  0.25, 0.5, 6)
    MakeStepper(TunePage, 5, Config, "TeleportLimit", "Teleport limit (studs)", 10, 20, 500)

    ----------------------------------------------------------------
    -- SYSTEM PAGE
    ----------------------------------------------------------------
    SectionLabel(SysPage, 1, "THEME")
    local themeRow = New("Frame", {
        Size = UDim2.new(1, -6, 0, 44),
        BackgroundColor3 = "@Panel",
        LayoutOrder = 2,
        ZIndex = 2,
    }, SysPage)
    Round(themeRow, 8)
    Stroke(themeRow, "Edge", 1)
    New("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        Padding = UDim.new(0, 8),
        VerticalAlignment = Enum.VerticalAlignment.Center,
        HorizontalAlignment = Enum.HorizontalAlignment.Center,
    }, themeRow)
    for _, name in ipairs({ "Crimson", "Inferno", "Abyss" }) do
        local b = New("TextButton", {
            Size = UDim2.new(0.3, 0, 0, 28),
            BackgroundColor3 = Themes[name].Blood,
            Text = name:upper(),
            TextSize = 12,
            Font = Enum.Font.GothamBlack,
            TextColor3 = Themes[name].Text,
            ZIndex = 3,
        }, themeRow)
        Round(b, 6)
        New("UIStroke", { Color = Themes[name].Gold, Thickness = 1 }, b)
        b.MouseButton1Click:Connect(function()
            ApplyTheme(name)
            Log("CONFIG", "Theme: " .. name)
        end)
    end

    MakeStepper(SysPage, 3, Prefs, "UIScale", "UI scale", 0.1, 0.6, 1.4, function()
        Tween(mainScale, 0.15, { Scale = TargetScale() })
    end)

    local keyRow = New("Frame", {
        Size = UDim2.new(1, -6, 0, 44),
        BackgroundColor3 = "@Panel",
        LayoutOrder = 4,
        ZIndex = 2,
    }, SysPage)
    Round(keyRow, 8)
    Stroke(keyRow, "Edge", 1)
    New("TextLabel", {
        Size = UDim2.new(1, -170, 1, 0),
        Position = UDim2.fromOffset(10, 0),
        BackgroundTransparency = 1,
        Text = "Toggle key",
        TextXAlignment = Enum.TextXAlignment.Left,
        TextSize = 13,
        Font = Enum.Font.GothamBold,
        TextColor3 = "@Text",
        ZIndex = 3,
    }, keyRow)
    local keyBtn = New("TextButton", {
        Size = UDim2.fromOffset(140, 28),
        Position = UDim2.new(1, -148, 0.5, -14),
        BackgroundColor3 = "@Panel2",
        Text = ToggleKey.Name,
        TextSize = 12,
        Font = Enum.Font.GothamBlack,
        TextColor3 = "@Gold",
        ZIndex = 3,
    }, keyRow)
    Round(keyBtn, 6)
    Stroke(keyBtn, "Edge", 1)
    local rebinding = false
    keyBtn.MouseButton1Click:Connect(function()
        rebinding = true
        keyBtn.Text = "PRESS A KEY..."
    end)

    local function ActionButton(order, text, colorKey, fn)
        local b = New("TextButton", {
            Size = UDim2.new(1, -6, 0, 38),
            BackgroundColor3 = "@" .. colorKey,
            Text = text,
            TextSize = 13,
            Font = Enum.Font.GothamBlack,
            TextColor3 = "@Text",
            LayoutOrder = order,
            ZIndex = 2,
        }, SysPage)
        Round(b, 8)
        b.MouseButton1Click:Connect(fn)
        return b
    end

    ActionButton(5, "SAVE PROFILE", "Panel2", function()
        Log("CONFIG", SaveSettings() and "Profile saved" or "Saving unavailable on this executor")
    end)
    ActionButton(6, "LOAD PROFILE", "Panel2", function()
        if LoadSettings() then
            ApplyTheme(Prefs.Theme)
            for _, fn in ipairs(Refreshers) do pcall(fn) end
            Defense.ApplyStates()
            Tween(mainScale, 0.15, { Scale = TargetScale() })
            keyBtn.Text = ToggleKey.Name
            Log("CONFIG", "Profile loaded")
        else
            Log("CONFIG", "No saved profile found")
        end
    end)
    ActionButton(7, "ALL MODULES ON", "Blood", function()
        for _, m in ipairs(MODULES) do Config[m[1]] = true end
        for _, fn in ipairs(Refreshers) do pcall(fn) end
        Defense.ApplyStates()
        Log("CONFIG", "All modules armed")
    end)
    ActionButton(8, "ALL MODULES OFF", "Panel2", function()
        for _, m in ipairs(MODULES) do Config[m[1]] = false end
        for _, fn in ipairs(Refreshers) do pcall(fn) end
        Defense.ApplyStates()
        Log("CONFIG", "All modules disarmed")
    end)
    local unload = ActionButton(9, "UNLOAD WARDEN", "Blood", function()
        MainMaid:Clean()
        CharMaid:Clean()
        if getgenv then getgenv().__LEGENDARY_WARDEN = nil end
    end)
    unload.TextColor3 = Theme.Text

    ----------------------------------------------------------------
    -- Toasts
    ----------------------------------------------------------------
    local ToastHolder = New("Frame", {
        AnchorPoint = Vector2.new(0.5, 0),
        Position = UDim2.new(0.5, 0, 0, 12),
        Size = UDim2.fromOffset(320, 200),
        BackgroundTransparency = 1,
        ZIndex = 20,
    }, Root)
    New("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, ToastHolder)
    local toastN = 0
    UIHooks.Toast = function(kind, msg)
        toastN += 1
        local t = New("Frame", {
            Size = UDim2.new(1, 0, 0, 0),
            BackgroundColor3 = "@Panel",
            LayoutOrder = toastN,
            ClipsDescendants = true,
            ZIndex = 21,
        }, ToastHolder)
        Round(t, 8)
        Stroke(t, KIND_COLORS[kind] or "Ember", 1.5)
        New("TextLabel", {
            Size = UDim2.new(1, -12, 1, 0),
            Position = UDim2.fromOffset(8, 0),
            BackgroundTransparency = 1,
            Text = kind .. " · " .. msg,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextSize = 12,
            Font = Enum.Font.GothamBold,
            TextColor3 = "@Text",
            TextTruncate = Enum.TextTruncate.AtEnd,
            ZIndex = 22,
        }, t)
        Tween(t, 0.25, { Size = UDim2.new(1, 0, 0, 30) })
        task.delay(2.8, function()
            Tween(t, 0.25, { Size = UDim2.new(1, 0, 0, 0) }).Completed:Wait()
            t:Destroy()
        end)
    end

    ----------------------------------------------------------------
    -- Floating button + open/close
    ----------------------------------------------------------------
    local Float = New("TextButton", {
        Size = UDim2.fromOffset(48, 48),
        Position = UDim2.new(0, 14, 0.5, -24),
        BackgroundColor3 = "@Blood",
        Text = "W",
        TextSize = 22,
        Font = Enum.Font.Fantasy,
        TextColor3 = "@Gold",
        Visible = false,
        ZIndex = 10,
    }, Root)
    Round(Float, 24)
    Stroke(Float, "Gold", 2)

    local function SetOpen(open)
        if open then
            Main.Visible = true
            Float.Visible = false
            Tween(mainScale, 0.25, { Scale = TargetScale() }, Enum.EasingStyle.Back)
        else
            Tween(mainScale, 0.15, { Scale = TargetScale() * 0.85 }).Completed:Wait()
            Main.Visible = false
            Float.Visible = true
        end
    end
    closeBtn.MouseButton1Click:Connect(function() task.spawn(SetOpen, false) end)
    miniBtn.MouseButton1Click:Connect(function() task.spawn(SetOpen, false) end)
    Float.MouseButton1Click:Connect(function() task.spawn(SetOpen, true) end)

    UI.InputConn = UserInputService.InputBegan:Connect(function(i, gp)
        if rebinding and i.UserInputType == Enum.UserInputType.Keyboard then
            rebinding = false
            ToggleKey = i.KeyCode
            Prefs.Key = i.KeyCode.Name
            keyBtn.Text = i.KeyCode.Name
            Log("CONFIG", "Toggle key: " .. i.KeyCode.Name)
            return
        end
        if not gp and i.KeyCode == ToggleKey then
            task.spawn(SetOpen, not Main.Visible)
        end
    end)
    MainMaid:Add(UI.InputConn)

    ShowTab("shield", "SHIELD", TabOrder.shield)
    Tween(mainScale, 0.4, { Scale = TargetScale() }, Enum.EasingStyle.Back)
end

------------------------------------------------------------------------
-- Background loops: uptime, graph buckets, integrity watchdog
------------------------------------------------------------------------
local bgStarted = false
local function StartBackground()
    if bgStarted then return end
    bgStarted = true
    task.spawn(function()
        while Alive do
            task.wait(1)
            local s = math.floor(tick() - StartTime)
            local label = string.format("%02d:%02d", math.floor(s / 60) % 100, s % 60)
            if UIHooks.Uptime then UIHooks.Uptime(label) end
        end
    end)

    task.spawn(function()
        while Alive do
            task.wait(5)
            table.insert(Stats.Buckets, Stats.Current)
            if #Stats.Buckets > 24 then table.remove(Stats.Buckets, 1) end
            Stats.Current = 0
            if UIHooks.OnStats then UIHooks.OnStats() end
        end
    end)

    -- integrity watchdog
    task.spawn(function()
        while Alive do
            task.wait(1)
            if Config.Tamper then
                -- GUI removed or reparented?
                if not Gui.Parent or not Gui:IsDescendantOf(game) then
                    pcall(function() Gui.Parent = GuiParent() end)
                    Block("TAMPER", "Interface was removed — restored")
                end
                if not Gui.Enabled then
                    Gui.Enabled = true
                    Block("TAMPER", "Interface was disabled — re-enabled")
                end
                -- window destroyed?
                if not UI.Main or not UI.Main.Parent then
                    pcall(BuildUI)
                    Block("TAMPER", "Window was destroyed — rebuilt")
                end
                -- defense loop stalled/disconnected?
                if tick() - beat > 2.5 then
                    Defense.Connect()
                    Block("TAMPER", "Defense loop revived")
                end
            end
        end
    end)
end

------------------------------------------------------------------------
-- BOOT
------------------------------------------------------------------------
if getgenv then
    getgenv().__LEGENDARY_WARDEN = function()
        MainMaid:Clean()
        CharMaid:Clean()
    end
end

LoadSettings()

local bootSteps = {
    { text = "Igniting the forge...",             run = function() end },
    { text = "Forging the anti-fling armor...",   run = function() ApplyTheme(Prefs.Theme) end },
    { text = "Sharpening velocity wards...",      run = function() end },
    { text = "Posting sentries against bang...",  run = function() end },
    { text = "Sealing the void gates...",         run = function() end },
    { text = "Binding the integrity watchdog...", run = function() StartBackground() end },
    { text = "Raising the shield wall...",        run = function() Defense.Start() end },
}

local finished = false
task.spawn(function()
    local ok, err = pcall(RunLoadingScreen, bootSteps)
    if not ok then Log("ERROR", "Loading screen: " .. tostring(err)) warn("[Warden] loading screen error: " .. tostring(err)) end
    finished = true
end)
local t0 = tick()
while not finished and tick() - t0 < 20 do task.wait(0.1) end

-- fallback: never leave the player stuck behind a loading screen
local stuck = Gui:FindFirstChild("LW_Loading")
if stuck then stuck:Destroy() end
for _, e in ipairs(Lighting:GetChildren()) do
    if e:IsA("BlurEffect") and e.Name:sub(1, 3) == "LW_" then e:Destroy() end
end
pcall(function() StartBackground() end)
pcall(Defense.Start)

local okUI, errUI = pcall(BuildUI)
if not okUI then warn("[Warden] UI error: " .. tostring(errUI)) Log("ERROR", "UI: " .. tostring(errUI)) end

Log("SYSTEM", "Legendary Warden v3 online")
if UIHooks.Toast then UIHooks.Toast("SYSTEM", "Shield wall raised") end
