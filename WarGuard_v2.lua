--[[
    ⚔  WAR GUARD  v2  —  OBLIVION FORTRESS  ⚔
    ------------------------------------------------------------
    الحمايات:  Anti-Fling • Anti-Bang • Anti-Attach • Ghost Collision
               Anti-Void • Anti-Sit • Anti-Stun • Anti-Teleport
               Auto-Lockdown • Aegis Aura • Threat Radar • Event Log
    الواجهة:   تحميل بملء الشاشة (صواعق + ختم حربي + شاشة اهتزاز)
               واجهة رئيسية كبيرة بأربع صفحات (Shields / Radar / Logs / Config)
    تحكم:      RightShift أو الزر العائم لإظهار/إخفاء الواجهة
]]

local Players      = game:GetService("Players")
local RunService   = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UIS          = game:GetService("UserInputService")
local Workspace    = game:GetService("Workspace")
local LP           = Players.LocalPlayer

local env = (getgenv and getgenv()) or _G
if env.WarGuardUnload then pcall(env.WarGuardUnload) end

--=====================================================================
-- أدوات عامة
--=====================================================================
local Conns, alive = {}, true
local function bind(sig, fn)
	local c = sig:Connect(fn)
	table.insert(Conns, c)
	return c
end

local C = {
	void    = Color3.fromRGB(5, 6, 14),
	panel   = Color3.fromRGB(13, 15, 31),
	panel2  = Color3.fromRGB(21, 24, 48),
	cyan    = Color3.fromRGB(0, 229, 255),
	violet  = Color3.fromRGB(150, 70, 255),
	magenta = Color3.fromRGB(255, 45, 150),
	red     = Color3.fromRGB(255, 55, 75),
	white   = Color3.fromRGB(235, 245, 255),
	dim     = Color3.fromRGB(125, 135, 175),
	ok      = Color3.fromRGB(70, 255, 150),
	amber   = Color3.fromRGB(255, 190, 60),
}

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end
local function corner(p, r) return new("UICorner", { CornerRadius = UDim.new(r >= 100 and 1 or 0, r >= 100 and 0 or r) }, p) end
local function stroke(p, c, t, tr)
	return new("UIStroke", { Color = c, Thickness = t, Transparency = tr or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, p)
end
local function tstroke(p, c, t, tr) -- ستروك للنصوص
	return new("UIStroke", { Color = c, Thickness = t, Transparency = tr or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual }, p)
end
local function grad(p, c0, c1, rot)
	return new("UIGradient", { Color = ColorSequence.new(c0, c1), Rotation = rot or 0 }, p)
end
local function grad3(p, c0, c1, c2, rot)
	return new("UIGradient", { Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, c0), ColorSequenceKeypoint.new(.5, c1), ColorSequenceKeypoint.new(1, c2) }),
		Rotation = rot or 0 }, p)
end
local function tween(o, t, props, style, dir)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end
local function lerpC(a, b, t) return a:Lerp(b, t) end
local R2 = function(n) return math.floor(n + 0.5) end

local function guiParent()
	if gethui then
		local ok, h = pcall(gethui)
		if ok and h then return h end
	end
	local ok, cg = pcall(function()
		local g = Instance.new("ScreenGui")
		g.Parent = game:GetService("CoreGui")
		g:Destroy()
		return game:GetService("CoreGui")
	end)
	if ok and cg then return cg end
	return LP:WaitForChild("PlayerGui")
end

local Gui = new("ScreenGui", {
	Name = "WG_" .. math.random(100000, 999999),
	ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 999,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
pcall(function() if syn and syn.protect_gui then syn.protect_gui(Gui) end end)
Gui.Parent = guiParent()

--=====================================================================
-- الحالة
--=====================================================================
local State = {
	AntiFling = true, AntiBang = true, AntiAttach = true, Ghost = true,
	AntiVoid = true, AntiSit = false, AntiStun = false, AntiTP = false,
	AutoLock = true, Aura = true,
}
local Stats = { Fling = 0, Bang = 0, Attach = 0, Void = 0, Misc = 0 }
local Sens = {
	{ name = "LOW",  bang = 3.0, fling = 1.5 },
	{ name = "MED",  bang = 2.0, fling = 1.0 },
	{ name = "HIGH", bang = 1.2, fling = 0.7 },
}
local SensIdx = 2

-- دوال تُعرَّف لاحقاً في قسم الواجهة
local refreshStats = function(_) end
local notify       = function(_, _) end
local addLog       = function(_, _) end
local flashEdge    = function(_, _) end
local setLockdownUI = function(_) end
local setAuraState = function() end

local lastSafe, lastSafeT, lastPos = nil, 0, nil
local selfTpUntil, alertUntil, lockUntil = 0, 0, 0
local Threats, recent, lastBump = {}, {}, {}

local function getRoot() local c = LP.Character return c and c:FindFirstChild("HumanoidRootPart") end
local function getHum() local c = LP.Character return c and c:FindFirstChildOfClass("Humanoid") end
local function isThreat(pl) local t = Threats[pl] return t ~= nil and t > os.clock() end
local function flag(pl, secs)
	local new_ = not isThreat(pl)
	Threats[pl] = os.clock() + (secs or 8)
	return new_
end
local function lockdown() return os.clock() < lockUntil end
local function curS() if lockdown() then return Sens[3] end return Sens[SensIdx] end

local function registerThreat()
	local now = os.clock()
	table.insert(recent, now)
	for i = #recent, 1, -1 do
		if now - recent[i] > 6 then table.remove(recent, i) end
	end
	if State.AutoLock and #recent >= 3 and now > lockUntil then
		lockUntil = now + 12
		notify("LOCKDOWN ENGAGED — max sensitivity 12s", true)
		addLog("Lock", "Lockdown engaged")
		setLockdownUI(true)
		task.delay(12.2, function()
			if alive and os.clock() >= lockUntil then setLockdownUI(false) end
		end)
	end
end

local function bump(key, msg)
	local now = os.clock()
	if lastBump[key] and now - lastBump[key] < 0.8 then return end
	lastBump[key] = now
	Stats[key] += 1
	alertUntil = now + 0.7
	refreshStats(key)
	addLog(key, msg)
	notify(msg, true)
	flashEdge(C.red, 0.6)
	registerThreat()
end

--=====================================================================
-- منطق الحماية
--=====================================================================
local function isOtherCharPart(inst)
	if not inst then return false end
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl ~= LP and pl.Character and inst:IsDescendantOf(pl.Character) then return true end
	end
	return false
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function findSafeSpot(origin)
	local ignore = {}
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl.Character then table.insert(ignore, pl.Character) end
	end
	rayParams.FilterDescendantsInstances = ignore
	for _ = 1, 16 do
		local ang = math.rad(math.random(0, 359))
		local d = math.random(45, 95)
		local p = origin + Vector3.new(math.cos(ang) * d, 40, math.sin(ang) * d)
		local r = Workspace:Raycast(p, Vector3.new(0, -260, 0), rayParams)
		if r and r.Normal.Y > 0.7 then
			local pos = r.Position + Vector3.new(0, 4, 0)
			if pos.Y > Workspace.FallenPartsDestroyHeight + 30 then
				local clear = true
				for _, pl in ipairs(Players:GetPlayers()) do
					local o = pl ~= LP and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
					if o and (o.Position - pos).Magnitude < 25 then clear = false break end
				end
				if clear then return pos end
			end
		end
	end
	return nil
end

local function escape()
	local root = getRoot()
	if not root then return false end
	local pos = findSafeSpot(root.Position)
	selfTpUntil = os.clock() + 1.2
	if pos then
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		root.CFrame = CFrame.new(pos)
		lastPos = pos
		return true
	elseif lastSafe then
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = lastSafe + Vector3.new(0, 3, 0)
		lastPos = root.Position
		return true
	end
	return false
end

local function applyStates()
	local h = getHum()
	if not h then return end
	pcall(function() h:SetStateEnabled(Enum.HumanoidStateType.Seated, not State.AntiSit) end)
	pcall(function() h:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, not State.AntiStun) end)
	pcall(function() h:SetStateEnabled(Enum.HumanoidStateType.FallingDown, not State.AntiStun) end)
end

-- Aegis Aura
local aura
local function buildAura(char)
	if aura then pcall(function() aura:Destroy() end) aura = nil end
	if not State.Aura or not char then return end
	aura = new("Highlight", {
		FillColor = C.cyan, OutlineColor = C.white, FillTransparency = 0.85, OutlineTransparency = 0.2,
		DepthMode = Enum.HighlightDepthMode.Occluded,
	}, char)
end
setAuraState = function() buildAura(LP.Character) end

-- Anti-Attach
local function weldBetween(inst)
	local a, b
	if inst:IsA("JointInstance") or inst:IsA("WeldConstraint") then
		a, b = inst.Part0, inst.Part1
	elseif inst:IsA("Constraint") then
		a = inst.Attachment0 and inst.Attachment0.Parent
		b = inst.Attachment1 and inst.Attachment1.Parent
	else
		return false
	end
	local mine = LP.Character
	if not (a and b and mine) then return false end
	local am, bm = a:IsDescendantOf(mine), b:IsDescendantOf(mine)
	if am == bm then return false end
	return isOtherCharPart(am and b or a)
end
local function killIfAttach(inst)
	if State.AntiAttach and weldBetween(inst) then
		pcall(function() inst:Destroy() end)
		bump("Attach", "Attach link severed")
	end
end

local charConn
local function onCharacter(char)
	lastSafe, lastSafeT, lastPos, selfTpUntil = nil, 0, nil, 0
	if charConn then charConn:Disconnect() end
	charConn = char.DescendantAdded:Connect(killIfAttach)
	task.defer(function()
		applyStates()
		buildAura(char)
	end)
end
bind(LP.CharacterAdded, onCharacter)
if LP.Character then onCharacter(LP.Character) end

local acc, scanT, lastEsc = 0, 0, 0
local prox = {}

local function othersStep(step, root, h, v)
	local S = curS()
	local myMove = Vector3.new(v.X, 0, v.Z).Magnitude
	local triggered = false
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl ~= LP then
			local o = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
			if o then
				local rel = o.Position - root.Position
				local d = rel.Magnitude

				-- كشف الـ Flinger
				local av = o.AssemblyAngularVelocity.Magnitude
				local lv = o.AssemblyLinearVelocity.Magnitude
				if d < 50 and (av > 70 or lv > 260) then
					if flag(pl, 8) then addLog("Radar", "Threat spotted: " .. pl.Name) end
					if State.AntiFling and d < 14 and os.clock() - lastEsc > 2 then
						if escape() then
							lastEsc = os.clock()
							bump("Fling", "Flinger evaded: " .. pl.Name)
						end
					end
				end

				-- Anti-Bang
				if State.AntiBang and not triggered then
					if d < 3.6 then
						local gain = step
						if d > 0.01 and rel.Unit:Dot(root.CFrame.LookVector) < -0.35 then gain *= 2.5 end
						if lv > 12 then gain *= 1.5 end
						if myMove > 10 then gain *= 0.3 end
						prox[pl] = (prox[pl] or 0) + gain
						if prox[pl] > S.bang then
							prox[pl] = 0
							flag(pl, 10)
							if escape() then
								triggered = true
								bump("Bang", "Clinger escaped: " .. pl.Name)
							end
						end
					else
						prox[pl] = math.max(0, (prox[pl] or 0) - step * 2)
					end
				end
			end
		end
	end
end

bind(RunService.Heartbeat, function(dt)
	-- نبض الهالة
	if aura and aura.Parent then
		local alert = os.clock() < alertUntil or lockdown()
		aura.FillColor = alert and C.red or C.cyan
		aura.OutlineColor = alert and C.amber or C.white
		aura.FillTransparency = 0.8 + math.sin(os.clock() * 3) * 0.08
	end

	local root, h = getRoot(), getHum()
	if not root or not h or h.Health <= 0 then return end
	local S = curS()
	local v = root.AssemblyLinearVelocity
	local w = root.AssemblyAngularVelocity
	local seated = h.SeatPart ~= nil

	-- Anti-Fling
	if State.AntiFling and not seated then
		local flat = Vector3.new(v.X, 0, v.Z).Magnitude
		local limit = (h.WalkSpeed + 110) * S.fling
		if flat > limit or v.Y > 140 * S.fling or w.Magnitude > 45 * S.fling then
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
			if (flat > 350 or v.Y > 350 or w.Magnitude > 200) and lastSafe then
				selfTpUntil = os.clock() + 1
				root.CFrame = lastSafe
			end
			bump("Fling", "Fling attack neutralized")
		end
	end

	-- آخر نقطة آمنة
	lastSafeT += dt
	if lastSafeT > 0.3 and h.FloorMaterial ~= Enum.Material.Air and v.Magnitude < (h.WalkSpeed + 30)
		and root.Position.Y > Workspace.FallenPartsDestroyHeight + 100 then
		lastSafe = root.CFrame
		lastSafeT = 0
	end

	-- Anti-Void
	if State.AntiVoid and lastSafe and root.Position.Y < Workspace.FallenPartsDestroyHeight + 40 then
		selfTpUntil = os.clock() + 1
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = lastSafe + Vector3.new(0, 3, 0)
		bump("Void", "Void fall prevented")
	end

	-- Anti-Sit
	if State.AntiSit and h.Sit then h.Sit = false end

	-- Anti-Stun
	if State.AntiStun and not seated and h.PlatformStand then
		h.PlatformStand = false
		bump("Misc", "Stun cleared")
	end

	-- Anti-Teleport
	if State.AntiTP then
		if lastPos and (root.Position - lastPos).Magnitude > 180 and os.clock() > selfTpUntil then
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = CFrame.new(lastPos)
			bump("Misc", "Forced teleport reverted")
		else
			lastPos = root.Position
		end
	else
		lastPos = nil
	end

	-- فحص اللاعبين (كل 0.1 ثانية)
	acc += dt
	if acc >= 0.1 then
		local step = acc
		acc = 0
		othersStep(step, root, h, v)
	end

	-- مسح دوري للحامات
	scanT += dt
	if scanT > 1 then
		scanT = 0
		if State.AntiAttach then
			for _, pl in ipairs(Players:GetPlayers()) do
				if pl ~= LP and pl.Character then
					for _, d in ipairs(pl.Character:GetDescendants()) do
						if d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("Constraint") then
							killIfAttach(d)
						end
					end
				end
			end
		end
	end
end)

-- Ghost Collision + عزل الخطرين
bind(RunService.Stepped, function()
	if not (State.Ghost or lockdown()) then return end
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl ~= LP and pl.Character then
			local thr = isThreat(pl)
			for _, p in ipairs(pl.Character:GetChildren()) do
				if p:IsA("BasePart") then
					p.CanCollide = false
					if thr then p.CanTouch = false end
				elseif p:IsA("Accessory") or p:IsA("Tool") then
					local hd = p:FindFirstChild("Handle")
					if hd and hd:IsA("BasePart") then
						hd.CanCollide = false
						if thr then hd.CanTouch = false end
					end
				end
			end
		end
	end
end)
bind(Players.PlayerRemoving, function(pl) prox[pl] = nil Threats[pl] = nil end)

--=====================================================================
-- ░░ واجهة التحميل الأسطورية (ملء الشاشة) ░░
--=====================================================================
local Load = new("CanvasGroup", { Name = "Loading", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
	BorderSizePixel = 0, ZIndex = 100 }, Gui)
local Root = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0 }, Load)

local BG = new("Frame", { Size = UDim2.fromScale(1.14, 1.14), Position = UDim2.fromScale(-.07, -.07),
	BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 1 }, Root)
grad3(BG, Color3.fromRGB(2, 3, 10), Color3.fromRGB(20, 10, 52), Color3.fromRGB(2, 3, 10), 90)

-- طبقة المؤثرات (صواعق + شرارات)
local FX = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 4 }, Root)

-- الختم الحربي العملاق
local Sigil = new("Frame", { Size = UDim2.fromScale(.7, .7), SizeConstraint = Enum.SizeConstraint.RelativeYY,
	AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromScale(.5, .42), BackgroundTransparency = 1, ZIndex = 3 }, Root)

local function circle(parent, size, col, tr)
	local f = new("Frame", { Size = UDim2.fromScale(size, size), AnchorPoint = Vector2.new(.5, .5),
		Position = UDim2.fromScale(.5, .5), BackgroundColor3 = col, BackgroundTransparency = tr, BorderSizePixel = 0 }, parent)
	corner(f, 100)
	return f
end
local HaloA = circle(Sigil, 1.7, C.violet, 0.93)
local HaloB = circle(Sigil, 1.2, C.cyan, 0.92)

local function arcRing(parent, size, c1, c2, th, arc)
	local f = new("Frame", { Size = UDim2.fromScale(size, size), AnchorPoint = Vector2.new(.5, .5),
		Position = UDim2.fromScale(.5, .5), BackgroundTransparency = 1 }, parent)
	corner(f, 100)
	local st = new("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = th, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
	local g = new("UIGradient", {
		Color = ColorSequence.new(c1, c2),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(arc, 0),
			NumberSequenceKeypoint.new(math.min(arc + .02, .99), 1), NumberSequenceKeypoint.new(1, 1) }),
	}, st)
	return g
end
local gA = arcRing(Sigil, 1.0, C.cyan, C.violet, 4, 0.5)
local gB = arcRing(Sigil, 0.90, C.magenta, C.violet, 3, 0.35)
local gC = arcRing(Sigil, 0.74, C.cyan, C.white, 3, 0.6)
local gD = arcRing(Sigil, 0.56, C.violet, C.cyan, 2, 0.45)

-- حلقة الشرطات
local TickRing = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, Sigil)
for i = 0, 59 do
	local th = math.rad(i * 6)
	local major = (i % 5 == 0)
	new("Frame", {
		Size = major and UDim2.fromScale(.012, .05) or UDim2.fromScale(.005, .026),
		AnchorPoint = Vector2.new(.5, .5),
		Position = UDim2.fromScale(.5 + .475 * math.cos(th), .5 + .475 * math.sin(th)),
		Rotation = i * 6 + 90,
		BackgroundColor3 = major and C.white or C.cyan,
		BackgroundTransparency = major and 0 or 0.45, BorderSizePixel = 0,
	}, TickRing)
end
-- حلقة النقاط الداخلية
local DotRing = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, Sigil)
for i = 0, 23 do
	local th = math.rad(i * 15)
	local d = new("Frame", { Size = UDim2.fromScale(.014, .014), AnchorPoint = Vector2.new(.5, .5),
		Position = UDim2.fromScale(.5 + .41 * math.cos(th), .5 + .41 * math.sin(th)),
		BackgroundColor3 = (i % 2 == 0) and C.violet or C.magenta, BorderSizePixel = 0 }, DotRing)
	corner(d, 100)
end
-- نجمة ثمانية الرؤوس
local Star = new("Frame", { Size = UDim2.fromScale(.52, .52), AnchorPoint = Vector2.new(.5, .5),
	Position = UDim2.fromScale(.5, .5), BackgroundTransparency = 1 }, Sigil)
for i = 0, 1 do
	local sq = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Rotation = i * 45 }, Star)
	local st = stroke(sq, Color3.new(1, 1, 1), 2, 0.1)
	new("UIGradient", { Color = ColorSequence.new(C.cyan, C.violet), Rotation = 45 }, st)
end
-- النواة
local Orb = circle(Sigil, .34, C.cyan, 0.78)
local Crystal = new("Frame", { Size = UDim2.fromScale(.2, .2), AnchorPoint = Vector2.new(.5, .5),
	Position = UDim2.fromScale(.5, .5), Rotation = 45, BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, Sigil)
grad(Crystal, C.cyan, C.violet, 45); corner(Crystal, 6); stroke(Crystal, C.white, 2, 0)
local Inner = new("Frame", { Size = UDim2.fromScale(.1, .1), AnchorPoint = Vector2.new(.5, .5),
	Position = UDim2.fromScale(.5, .5), Rotation = 45, BackgroundColor3 = C.white, BorderSizePixel = 0 }, Sigil)
corner(Inner, 4)

local Pct = new("TextLabel", { Size = UDim2.fromScale(.4, .12), AnchorPoint = Vector2.new(.5, .5),
	Position = UDim2.fromScale(.5, .8), BackgroundTransparency = 1, Text = "0%", TextScaled = true,
	Font = Enum.Font.GothamBlack, TextColor3 = C.white }, Sigil)
tstroke(Pct, C.cyan, 1.5, 0.3)

-- شعاع المسح
local Beam = new("Frame", { Size = UDim2.fromScale(1, .05), Position = UDim2.fromScale(0, -.06),
	BackgroundColor3 = C.cyan, BorderSizePixel = 0, ZIndex = 5 }, Root)
new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(.5, .7), NumberSequenceKeypoint.new(1, 1) }) }, Beam)

-- أقواس الزوايا
local function bracket(ax, ay)
	local f = new("Frame", { Size = UDim2.fromOffset(52, 52), AnchorPoint = Vector2.new(ax, ay),
		Position = UDim2.new(ax, ax == 0 and 18 or -18, ay, ay == 0 and 18 or -18), BackgroundTransparency = 1, ZIndex = 6 }, Root)
	new("Frame", { Size = UDim2.new(1, 0, 0, 3), AnchorPoint = Vector2.new(0, ay), Position = UDim2.fromScale(0, ay),
		BackgroundColor3 = C.cyan, BorderSizePixel = 0 }, f)
	new("Frame", { Size = UDim2.new(0, 3, 1, 0), AnchorPoint = Vector2.new(ax, 0), Position = UDim2.fromScale(ax, 0),
		BackgroundColor3 = C.cyan, BorderSizePixel = 0 }, f)
end
bracket(0, 0); bracket(1, 0); bracket(0, 1); bracket(1, 1)

-- HUD علوي
local HudL = new("TextLabel", { Size = UDim2.new(.4, 0, 0, 18), Position = UDim2.new(0, 84, 0, 22), BackgroundTransparency = 1,
	Text = "SYS://WAR-GUARD  •  OBLIVION CORE  •  BOOT SEQUENCE", TextXAlignment = Enum.TextXAlignment.Left,
	Font = Enum.Font.Code, TextSize = 13, TextColor3 = C.cyan, ZIndex = 6 }, Root)
local HudR = new("TextLabel", { Size = UDim2.new(.3, 0, 0, 18), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -84, 0, 22),
	BackgroundTransparency = 1, Text = "FPS 60", TextXAlignment = Enum.TextXAlignment.Right,
	Font = Enum.Font.Code, TextSize = 13, TextColor3 = C.violet, ZIndex = 6 }, Root)

-- سجل الطرفية
local Term = new("Frame", { Size = UDim2.new(.3, 0, .24, 0), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 84, .8, 0),
	BackgroundTransparency = 1, ZIndex = 6 }, Root)
new("UIListLayout", { VerticalAlignment = Enum.VerticalAlignment.Bottom, SortOrder = Enum.SortOrder.LayoutOrder }, Term)
local termN = 0
local function logLine(txt)
	termN += 1
	local l = new("TextLabel", { Size = UDim2.new(1, 0, 0, 17), BackgroundTransparency = 1, RichText = true, Text = txt,
		TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.Code, TextSize = 13, TextColor3 = C.dim,
		TextTransparency = 1, LayoutOrder = termN, ZIndex = 6 }, Term)
	tween(l, .25, { TextTransparency = 0 })
	local kids = {}
	for _, k in ipairs(Term:GetChildren()) do if k:IsA("TextLabel") then table.insert(kids, k) end end
	table.sort(kids, function(a, b) return a.LayoutOrder < b.LayoutOrder end)
	if #kids > 8 then kids[1]:Destroy() end
end

-- العنوان (حروف تنزل بقوة)
local TitleBox = new("Frame", { Size = UDim2.fromScale(.62, .105), AnchorPoint = Vector2.new(.5, .5),
	Position = UDim2.fromScale(.5, .835), BackgroundTransparency = 1, ZIndex = 7 }, Root)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
	VerticalAlignment = Enum.VerticalAlignment.Center }, TitleBox)
local letters = {}
local word = { "W", "A", "R", " ", "G", "U", "A", "R", "D" }
for i, ch in ipairs(word) do
	local lb = new("TextLabel", { Size = UDim2.new(.105, 0, 1, 0), BackgroundTransparency = 1, Text = ch, TextScaled = true,
		Font = Enum.Font.GothamBlack, TextColor3 = Color3.new(1, 1, 1), TextTransparency = 1, LayoutOrder = i, ZIndex = 7 }, TitleBox)
	local g = new("UIGradient", { Color = ColorSequence.new(C.white, C.cyan), Rotation = 90 }, lb)
	local sc = new("UIScale", { Scale = 3 }, lb)
	tstroke(lb, C.violet, 2, 0.15)
	letters[i] = { label = lb, scale = sc, grad = g }
end

local Status = new("TextLabel", { Size = UDim2.new(.8, 0, 0, 20), AnchorPoint = Vector2.new(.5, .5),
	Position = UDim2.fromScale(.5, .9), BackgroundTransparency = 1, Text = "", Font = Enum.Font.GothamBold,
	TextSize = 15, TextColor3 = C.dim, ZIndex = 7 }, Root)

-- شريط التقدم المقطّع
local NC = 48
local Bar = new("Frame", { Size = UDim2.new(.62, 0, 0, 12), AnchorPoint = Vector2.new(.5, .5),
	Position = UDim2.fromScale(.5, .955), BackgroundTransparency = 1, ZIndex = 7 }, Root)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 2) }, Bar)
local cells = {}
for i = 1, NC do
	local c = new("Frame", { Size = UDim2.new(1 / NC, -2, 1, 0), BackgroundColor3 = C.cyan, BackgroundTransparency = .85,
		BorderSizePixel = 0, LayoutOrder = i, ZIndex = 7 }, Bar)
	corner(c, 2)
	cells[i] = c
end
local lit = 0
local nv = Instance.new("NumberValue")
nv.Changed:Connect(function(v)
	local n = math.clamp(R2(v * NC), 0, NC)
	while lit < n do
		lit += 1
		local col = lerpC(C.cyan, C.violet, lit / NC)
		cells[lit].BackgroundTransparency = 0
		cells[lit].BackgroundColor3 = C.white
		tween(cells[lit], .45, { BackgroundColor3 = col })
	end
	Pct.Text = R2(v * 100) .. "%"
end)

-- فلاش وشوك وصواعق
local Flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1,
	BorderSizePixel = 0, ZIndex = 20 }, Root)
local function flash(a, t)
	Flash.BackgroundTransparency = a or .6
	tween(Flash, t or .35, { BackgroundTransparency = 1 })
end
local function shake(power, dur)
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < dur and Root.Parent do
			local k = 1 - (os.clock() - t0) / dur
			Root.Position = UDim2.fromOffset(math.floor(math.random(-power, power) * k), math.floor(math.random(-power, power) * k))
			task.wait()
		end
		if Root.Parent then Root.Position = UDim2.new() end
	end)
end
local function bolt(x1, y1, x2, y2)
	local pts = { Vector2.new(x1, y1) }
	local segs = 9
	for i = 1, segs - 1 do
		local t = i / segs
		table.insert(pts, Vector2.new(x1 + (x2 - x1) * t + math.random(-45, 45), y1 + (y2 - y1) * t + math.random(-12, 12)))
	end
	table.insert(pts, Vector2.new(x2, y2))
	local holder = new("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 5 }, FX)
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local d = b - a
		local f = new("Frame", { Size = UDim2.fromOffset(d.Magnitude + 3, 3), AnchorPoint = Vector2.new(.5, .5),
			Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2), Rotation = math.deg(math.atan2(d.Y, d.X)),
			BackgroundColor3 = Color3.fromRGB(200, 245, 255), BorderSizePixel = 0 }, holder)
		stroke(f, C.cyan, 3, 0.35)
	end
	tween(holder, .4, { GroupTransparency = 1 })
	task.delay(.45, function() holder:Destroy() end)
end
local function randomBolt()
	local sz = FX.AbsoluteSize
	if sz.X < 10 then return end
	local x = math.random(R2(sz.X * .1), R2(sz.X * .9))
	local tx = sz.X * .5 + math.random(-160, 160)
	bolt(x, -5, tx, sz.Y * (0.28 + math.random() * .2))
	flash(.8, .25)
	shake(5, .25)
end

local loading = true
-- شرارات صاعدة
task.spawn(function()
	while loading and Load.Parent do
		local sz = math.random(2, 5)
		local e = new("Frame", { Size = UDim2.fromOffset(sz, sz), BorderSizePixel = 0, Rotation = math.random(0, 90),
			BackgroundColor3 = (math.random() > .5) and C.cyan or C.violet,
			Position = UDim2.fromScale(math.random(), 1.03), ZIndex = 4 }, FX)
		local t = math.random(30, 70) / 10
		tween(e, t, { Position = UDim2.fromScale(math.clamp(e.Position.X.Scale + (math.random() - .5) * .25, 0, 1), -.05),
			BackgroundTransparency = 1 }, Enum.EasingStyle.Linear)
		task.delay(t, function() e:Destroy() end)
		task.wait(.05)
	end
end)
-- شعاع المسح
task.spawn(function()
	while loading and Load.Parent do
		Beam.Position = UDim2.fromScale(0, -.06)
		tween(Beam, 2.6, { Position = UDim2.fromScale(0, 1.02) }, Enum.EasingStyle.Linear).Completed:Wait()
	end
end)
-- صواعق عشوائية
task.spawn(function()
	task.wait(1.2)
	while loading and Load.Parent do
		randomBolt()
		task.wait(math.random(12, 26) / 10)
	end
end)
-- تشويش الحروف
task.spawn(function()
	task.wait(2)
	while loading and Load.Parent do
		task.wait(math.random(10, 20) / 10)
		local L = letters[math.random(1, #letters)]
		if L and L.label.Text ~= " " and L.label.Parent then
			L.grad.Enabled = false
			L.label.TextColor3 = C.magenta
			L.label.Rotation = math.random(-10, 10)
			task.wait(.09)
			L.label.TextColor3 = Color3.new(1, 1, 1)
			L.label.Rotation = 0
			L.grad.Enabled = true
		end
	end
end)

-- حركة الختم
local pulseT, fpsAcc, fpsN = 0, 0, 0
local ringConn
ringConn = RunService.RenderStepped:Connect(function(dt)
	if not Load.Parent then ringConn:Disconnect() return end
	gA.Rotation = (gA.Rotation + 120 * dt) % 360
	gB.Rotation = (gB.Rotation - 180 * dt) % 360
	gC.Rotation = (gC.Rotation + 240 * dt) % 360
	gD.Rotation = (gD.Rotation - 90 * dt) % 360
	TickRing.Rotation = (TickRing.Rotation + 12 * dt) % 360
	DotRing.Rotation = (DotRing.Rotation - 30 * dt) % 360
	Star.Rotation = (Star.Rotation + 22 * dt) % 360
	Crystal.Rotation = (Crystal.Rotation + 60 * dt) % 360
	Inner.Rotation = (Inner.Rotation - 120 * dt) % 360
	pulseT += dt
	local s = math.sin(pulseT * 3)
	Orb.BackgroundTransparency = 0.74 + s * 0.1
	HaloB.BackgroundTransparency = 0.91 + s * 0.03
	HaloA.BackgroundTransparency = 0.93 + math.sin(pulseT * 1.7) * 0.03
	fpsAcc += dt; fpsN += 1
	if fpsAcc > .5 then HudR.Text = "FPS " .. R2(fpsN / fpsAcc); fpsAcc, fpsN = 0, 0 end
end)
table.insert(Conns, ringConn)

--=====================================================================
-- ░░ الواجهة الرئيسية ░░
--=====================================================================
local vp = (Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize) or Vector2.new(1280, 720)
local baseScale = math.clamp(math.min(vp.X / 680, vp.Y / 560), 0.5, 1.15)

local Win = new("CanvasGroup", { Name = "Main", Size = UDim2.fromOffset(640, 500), AnchorPoint = Vector2.new(.5, .5),
	Position = UDim2.fromScale(.5, .5), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Visible = false,
	GroupTransparency = 1, ZIndex = 10 }, Gui)
grad3(Win, Color3.fromRGB(14, 12, 36), Color3.fromRGB(7, 8, 20), Color3.fromRGB(4, 5, 12), 90)
local WinScale = new("UIScale", { Scale = baseScale }, Win)
corner(Win, 14)
local WStroke = new("UIStroke", { Thickness = 2.5, Color = Color3.new(1, 1, 1), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, Win)
local WGrad = new("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, C.cyan),
	ColorSequenceKeypoint.new(.5, C.violet), ColorSequenceKeypoint.new(1, C.cyan) }) }, WStroke)

-- شرارات خلفية داخل النافذة
local Ambient = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 1 }, Win)
local function respark(s)
	if not alive or not s.Parent then return end
	s.Position = UDim2.fromScale(math.random(), 1.05)
	s.BackgroundTransparency = 0.5
	local t = math.random(60, 130) / 10
	local tw = tween(s, t, { Position = UDim2.fromScale(math.clamp(s.Position.X.Scale + (math.random() - .5) * .2, 0, 1), -.05),
		BackgroundTransparency = 1 }, Enum.EasingStyle.Linear)
	tw.Completed:Connect(function() respark(s) end)
end
for i = 1, 16 do
	local s = new("Frame", { Size = UDim2.fromOffset(3, 3), Rotation = 45, BorderSizePixel = 0,
		BackgroundColor3 = (i % 2 == 0) and C.cyan or C.violet, BackgroundTransparency = 1 }, Ambient)
	task.delay(math.random() * 5, function() respark(s) end)
end

-- الهيدر
local Header = new("Frame", { Size = UDim2.new(1, 0, 0, 64), BackgroundColor3 = C.panel, BorderSizePixel = 0, ZIndex = 12 }, Win)
grad3(Header, Color3.fromRGB(34, 18, 82), Color3.fromRGB(14, 16, 40), Color3.fromRGB(10, 40, 62), 0)
local HLine = new("Frame", { Size = UDim2.new(1, 0, 0, 2), AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1),
	BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 13 }, Header)
local HLG = grad3(HLine, C.cyan, C.violet, C.magenta, 0)
local Title = new("TextLabel", { Size = UDim2.new(0, 300, 0, 34), Position = UDim2.fromOffset(18, 6), BackgroundTransparency = 1,
	Text = "WAR GUARD", TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.GothamBlack, TextSize = 30,
	TextColor3 = Color3.new(1, 1, 1), ZIndex = 13 }, Header)
local TG = new("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, C.cyan), ColorSequenceKeypoint.new(.5, C.white),
	ColorSequenceKeypoint.new(1, C.violet) }) }, Title)
tstroke(Title, C.violet, 1.2, 0.5)
new("TextLabel", { Size = UDim2.new(0, 360, 0, 16), Position = UDim2.fromOffset(20, 40), BackgroundTransparency = 1,
	Text = "OBLIVION FORTRESS  •  ANTI-EXPLOIT SYSTEM  v2", TextXAlignment = Enum.TextXAlignment.Left,
	Font = Enum.Font.Code, TextSize = 12, TextColor3 = C.dim, ZIndex = 13 }, Header)

local Pill = new("Frame", { Size = UDim2.fromOffset(132, 30), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -92, 0, 17),
	BackgroundColor3 = C.panel2, BorderSizePixel = 0, ZIndex = 13 }, Header)
corner(Pill, 100)
local PillStroke = stroke(Pill, C.ok, 1.5, 0.3)
local Dot = new("Frame", { Size = UDim2.fromOffset(10, 10), Position = UDim2.new(0, 14, .5, -5), BackgroundColor3 = C.ok,
	BorderSizePixel = 0, ZIndex = 14 }, Pill)
corner(Dot, 100)
local PillTxt = new("TextLabel", { Size = UDim2.new(1, -32, 1, 0), Position = UDim2.fromOffset(30, 0), BackgroundTransparency = 1,
	Text = "ARMED", TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.GothamBlack, TextSize = 14,
	TextColor3 = C.ok, ZIndex = 14 }, Pill)

local function headBtn(txt, x, col)
	local b = new("TextButton", { Size = UDim2.fromOffset(34, 34), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, x, 0, 15),
		BackgroundColor3 = col, Text = txt, Font = Enum.Font.GothamBlack, TextSize = 16, TextColor3 = C.white, AutoButtonColor = true,
		ZIndex = 14 }, Header)
	corner(b, 10); stroke(b, C.cyan, 1, 0.55)
	return b
end
local BtnMin = headBtn("—", -50, C.panel2)
local BtnX   = headBtn("✕", -10, Color3.fromRGB(120, 20, 40))

-- الشريط الجانبي
local Side = new("Frame", { Size = UDim2.new(0, 140, 1, -64), Position = UDim2.fromOffset(0, 64), BackgroundColor3 = C.panel,
	BackgroundTransparency = .25, BorderSizePixel = 0, ZIndex = 11 }, Win)
new("Frame", { Size = UDim2.new(0, 1, 1, 0), AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0),
	BackgroundColor3 = C.cyan, BackgroundTransparency = .7, BorderSizePixel = 0, ZIndex = 12 }, Side)
local Indicator = new("Frame", { Size = UDim2.fromOffset(4, 44), Position = UDim2.fromOffset(0, 14), BackgroundColor3 = C.cyan,
	BorderSizePixel = 0, ZIndex = 14 }, Side)
corner(Indicator, 2)
local NearTxt = new("TextLabel", { Size = UDim2.new(1, -16, 0, 40), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -8),
	BackgroundTransparency = 1, Text = "RightShift = toggle", TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Bottom,
	Font = Enum.Font.Code, TextSize = 11, TextColor3 = C.dim, ZIndex = 13 }, Side)

-- منطقة المحتوى
local Content = new("Frame", { Size = UDim2.fromOffset(484, 420), Position = UDim2.fromOffset(150, 72), BackgroundTransparency = 1, ZIndex = 11 }, Win)
local Pages = {}
local function makePage(name)
	local p = new("Frame", { Name = name, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 11 }, Content)
	Pages[name] = p
	return p
end
local PShield, PRadar, PLogs, PConf = makePage("SHIELDS"), makePage("RADAR"), makePage("LOGS"), makePage("CONFIG")

local tabNames = { "SHIELDS", "RADAR", "LOGS", "CONFIG" }
local tabBtns = {}
local function selectTab(name)
	for i, n in ipairs(tabNames) do
		local on = (n == name)
		Pages[n].Visible = on
		tabBtns[n].TextColor3 = on and C.white or C.dim
		tabBtns[n].BackgroundTransparency = on and .6 or 1
		if on then tween(Indicator, .25, { Position = UDim2.fromOffset(0, 14 + (i - 1) * 52) }, Enum.EasingStyle.Back) end
	end
end
for i, n in ipairs(tabNames) do
	local b = new("TextButton", { Size = UDim2.new(1, -20, 0, 44), Position = UDim2.fromOffset(12, 14 + (i - 1) * 52),
		BackgroundColor3 = C.panel2, BackgroundTransparency = 1, Text = "   " .. n, TextXAlignment = Enum.TextXAlignment.Left,
		Font = Enum.Font.GothamBlack, TextSize = 14, TextColor3 = C.dim, AutoButtonColor = false, ZIndex = 13 }, Side)
	corner(b, 8)
	b.MouseButton1Click:Connect(function() selectTab(n) end)
	tabBtns[n] = b
end

-- مفتاح تبديل (Toggle)
local function makeToggle(parent, key, name, desc, order, cb)
	local card = new("TextButton", { Size = UDim2.new(1, -8, 0, 58), BackgroundColor3 = C.panel, BorderSizePixel = 0, Text = "",
		AutoButtonColor = false, LayoutOrder = order, ZIndex = 12 }, parent)
	corner(card, 10)
	local cs = stroke(card, C.cyan, 1.2, 0.7)
	local bar = new("Frame", { Size = UDim2.fromOffset(4, 34), AnchorPoint = Vector2.new(0, .5), Position = UDim2.new(0, 0, .5, 0),
		BackgroundColor3 = C.cyan, BorderSizePixel = 0, ZIndex = 13 }, card)
	corner(bar, 2)
	new("TextLabel", { Size = UDim2.new(1, -90, 0, 22), Position = UDim2.fromOffset(16, 7), BackgroundTransparency = 1, Text = name,
		TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.GothamBlack, TextSize = 15, TextColor3 = C.white, ZIndex = 13 }, card)
	new("TextLabel", { Size = UDim2.new(1, -90, 0, 16), Position = UDim2.fromOffset(16, 31), BackgroundTransparency = 1, Text = desc,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Font = Enum.Font.Gotham, TextSize = 11,
		TextColor3 = C.dim, ZIndex = 13 }, card)
	local pill = new("Frame", { Size = UDim2.fromOffset(48, 24), AnchorPoint = Vector2.new(1, .5), Position = UDim2.new(1, -14, .5, 0),
		BackgroundColor3 = C.dim, BorderSizePixel = 0, ZIndex = 13 }, card)
	corner(pill, 100)
	local knob = new("Frame", { Size = UDim2.fromOffset(20, 20), Position = UDim2.fromOffset(2, 2), BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0, ZIndex = 14 }, pill)
	corner(knob, 100)
	local function paint(anim)
		local on = State[key]
		local pc = on and C.cyan or Color3.fromRGB(48, 52, 80)
		local kp = on and UDim2.fromOffset(26, 2) or UDim2.fromOffset(2, 2)
		if anim then tween(pill, .2, { BackgroundColor3 = pc }); tween(knob, .2, { Position = kp }, Enum.EasingStyle.Back)
		else pill.BackgroundColor3 = pc; knob.Position = kp end
		bar.BackgroundColor3 = on and C.cyan or Color3.fromRGB(60, 64, 96)
		cs.Color = on and C.cyan or C.dim
		cs.Transparency = on and .35 or .75
	end
	card.MouseEnter:Connect(function() tween(card, .15, { BackgroundColor3 = C.panel2 }) end)
	card.MouseLeave:Connect(function() tween(card, .15, { BackgroundColor3 = C.panel }) end)
	card.MouseButton1Click:Connect(function()
		State[key] = not State[key]
		if cb then cb(State[key]) end
		paint(true)
		notify(name .. (State[key] and "  ARMED" or "  OFFLINE"), false)
	end)
	paint(false)
	return card
end

-- ░ صفحة SHIELDS ░
local StatRow = new("Frame", { Size = UDim2.new(1, 0, 0, 56), BackgroundTransparency = 1, ZIndex = 12 }, PShield)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, StatRow)
local statLabels, statScales = {}, {}
for i, k in ipairs({ "Fling", "Bang", "Attach", "Void", "Misc" }) do
	local box = new("Frame", { Size = UDim2.new(.2, -5, 1, 0), BackgroundColor3 = C.panel, BorderSizePixel = 0, LayoutOrder = i, ZIndex = 12 }, StatRow)
	corner(box, 10); stroke(box, C.violet, 1.2, 0.5)
	local lb = new("TextLabel", { Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 5), BackgroundTransparency = 1, Text = "0",
		Font = Enum.Font.GothamBlack, TextSize = 24, TextColor3 = C.cyan, ZIndex = 13 }, box)
	statScales[k] = new("UIScale", { Scale = 1 }, lb)
	statLabels[k] = lb
	new("TextLabel", { Size = UDim2.new(1, 0, 0, 14), Position = UDim2.fromOffset(0, 36), BackgroundTransparency = 1, Text = string.upper(k),
		Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = C.dim, ZIndex = 13 }, box)
end
refreshStats = function(key)
	for k, v in pairs(Stats) do statLabels[k].Text = tostring(v) end
	if key and statScales[key] then
		statScales[key].Scale = 1.5
		tween(statScales[key], .35, { Scale = 1 }, Enum.EasingStyle.Back)
	end
end

local ShieldList = new("ScrollingFrame", { Size = UDim2.new(1, 0, 0, 288), Position = UDim2.fromOffset(0, 66), BackgroundTransparency = 1,
	BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = C.cyan, CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 12 }, PShield)
new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, ShieldList)
local defs = {
	{ "AntiFling",  "ANTI-FLING",     "يلغي الرمي والدوران وينجو من الـ Flingers" },
	{ "AntiBang",   "ANTI-BANG",      "يكشف الملتصقين ويهرب لمكان آمن" },
	{ "AntiAttach", "ANTI-ATTACH",    "يقطع أي ربط/لحام بينك وبين لاعب ثاني" },
	{ "Ghost",      "GHOST FIELD",    "تعطيل التصادم + عزل الخطرين" },
	{ "AntiVoid",   "ANTI-VOID",      "إنقاذ فوري من السقوط للفراغ" },
	{ "AntiSit",    "ANTI-SIT",       "يمنع الجلوس الإجباري" },
	{ "AntiStun",   "ANTI-STUN",      "يفك الشلل والـ Ragdoll الإجباري" },
	{ "AntiTP",     "ANTI-TELEPORT",  "يرجعك لو انسحبت لمكان بعيد غصباً" },
}
for i, d in ipairs(defs) do
	makeToggle(ShieldList, d[1], d[2], d[3], i, function()
		if d[1] == "AntiSit" or d[1] == "AntiStun" then applyStates() end
	end)
end
local Panic = new("TextButton", { Size = UDim2.new(1, -8, 0, 48), Position = UDim2.fromOffset(0, 364), BackgroundColor3 = Color3.new(1, 1, 1),
	Text = "EVADE TO SAFE ZONE", Font = Enum.Font.GothamBlack, TextSize = 16, TextColor3 = C.white, AutoButtonColor = true, ZIndex = 13 }, PShield)
corner(Panic, 12); stroke(Panic, C.white, 1.5, 0.5)
grad3(Panic, C.red, C.magenta, C.violet, 0)
Panic.MouseButton1Click:Connect(function()
	if escape() then notify("Evaded to a safe zone", false); flashEdge(C.cyan, .6) else notify("No safe spot found", true) end
end)

-- ░ صفحة RADAR ░
new("TextLabel", { Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, Text = "THREAT RADAR", TextXAlignment = Enum.TextXAlignment.Left,
	Font = Enum.Font.GothamBlack, TextSize = 18, TextColor3 = C.cyan, ZIndex = 12 }, PRadar)
local RSIZE = 340
local Radar = new("Frame", { Size = UDim2.fromOffset(RSIZE, RSIZE), Position = UDim2.fromOffset(4, 38), BackgroundColor3 = Color3.fromRGB(4, 20, 30),
	BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 12 }, PRadar)
corner(Radar, 100); stroke(Radar, C.cyan, 2, 0.2)
for _, s in ipairs({ .33, .66, .98 }) do
	local rg = new("Frame", { Size = UDim2.fromScale(s, s), AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromScale(.5, .5),
		BackgroundTransparency = 1, ZIndex = 12 }, Radar)
	corner(rg, 100); stroke(rg, C.cyan, 1, 0.65)
end
new("Frame", { Size = UDim2.new(1, 0, 0, 1), Position = UDim2.fromScale(0, .5), BackgroundColor3 = C.cyan, BackgroundTransparency = .75, BorderSizePixel = 0, ZIndex = 12 }, Radar)
new("Frame", { Size = UDim2.new(0, 1, 1, 0), Position = UDim2.fromScale(.5, 0), BackgroundColor3 = C.cyan, BackgroundTransparency = .75, BorderSizePixel = 0, ZIndex = 12 }, Radar)
local Sweep = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 13 }, Radar)
for k = 0, 6 do
	local sub = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Rotation = -k * 5 }, Sweep)
	new("Frame", { Size = UDim2.new(0, 3, .5, 0), AnchorPoint = Vector2.new(.5, 1), Position = UDim2.fromScale(.5, .5),
		BackgroundColor3 = C.cyan, BackgroundTransparency = .1 + k * .13, BorderSizePixel = 0 }, sub)
end
local Me = new("Frame", { Size = UDim2.fromOffset(10, 10), AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromScale(.5, .5),
	BackgroundColor3 = C.white, BorderSizePixel = 0, ZIndex = 16 }, Radar)
corner(Me, 100)

local Info = new("Frame", { Size = UDim2.fromOffset(120, 340), Position = UDim2.fromOffset(360, 38), BackgroundColor3 = C.panel, BorderSizePixel = 0, ZIndex = 12 }, PRadar)
corner(Info, 12); stroke(Info, C.violet, 1.2, 0.5)
local function infoRow(y, label, col)
	new("TextLabel", { Size = UDim2.new(1, 0, 0, 14), Position = UDim2.fromOffset(0, y), BackgroundTransparency = 1, Text = label,
		Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = C.dim, ZIndex = 13 }, Info)
	return new("TextLabel", { Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, y + 14), BackgroundTransparency = 1, Text = "0",
		Font = Enum.Font.GothamBlack, TextSize = 34, TextColor3 = col, ZIndex = 13 }, Info)
end
local NearNum = infoRow(12, "NEARBY", C.cyan)
local ThreatNum = infoRow(86, "THREATS", C.red)
new("TextLabel", { Size = UDim2.new(1, -12, 0, 100), Position = UDim2.fromOffset(6, 170), BackgroundTransparency = 1, TextWrapped = true,
	Text = "RANGE: 120 studs\n\nWHITE = you\nCYAN = player\nRED = threat", Font = Enum.Font.Code, TextSize = 12,
	TextColor3 = C.dim, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 13 }, Info)

local blips = {}
local RAD = 120
local function radarStep()
	local cam, root = Workspace.CurrentCamera, getRoot()
	if not (cam and root) then return end
	local look = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
	if look.Magnitude < 0.01 then return end
	look = look.Unit
	local right = Vector3.new(-look.Z, 0, look.X)
	local half = RSIZE / 2
	local nearby, thr = 0, 0
	local seen = {}
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl ~= LP then
			local o = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
			if o then
				seen[pl] = true
				local rel = o.Position - root.Position
				local x, f = rel:Dot(right), rel:Dot(look)
				local dist = Vector2.new(x, f).Magnitude
				local b = blips[pl]
				if not b then
					b = new("Frame", { Size = UDim2.fromOffset(9, 9), AnchorPoint = Vector2.new(.5, .5), BorderSizePixel = 0,
						BackgroundColor3 = C.cyan, ZIndex = 15 }, Radar)
					corner(b, 100)
					blips[pl] = b
				end
				local k = math.min(dist, RAD) / RAD
				local dir = dist > 0.01 and Vector2.new(x, -f) / dist or Vector2.new()
				b.Position = UDim2.fromOffset(half + dir.X * k * (half - 8), half + dir.Y * k * (half - 8))
				local isThr = isThreat(pl) or dist < 4.5
				if dist <= RAD then nearby += 1 end
				if isThr then thr += 1 end
				b.BackgroundColor3 = isThr and C.red or C.cyan
				local sz = isThr and (13 + math.sin(os.clock() * 8) * 3) or 9
				b.Size = UDim2.fromOffset(sz, sz)
				b.BackgroundTransparency = dist > RAD and 0.6 or 0
			end
		end
	end
	for pl, b in pairs(blips) do
		if not seen[pl] then b:Destroy(); blips[pl] = nil end
	end
	NearNum.Text = tostring(nearby)
	ThreatNum.Text = tostring(thr)
end

-- ░ صفحة LOGS ░
new("TextLabel", { Size = UDim2.new(1, -90, 0, 24), BackgroundTransparency = 1, Text = "EVENT LOG", TextXAlignment = Enum.TextXAlignment.Left,
	Font = Enum.Font.GothamBlack, TextSize = 18, TextColor3 = C.cyan, ZIndex = 12 }, PLogs)
local ClearBtn = new("TextButton", { Size = UDim2.fromOffset(80, 26), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 0),
	BackgroundColor3 = C.panel2, Text = "CLEAR", Font = Enum.Font.GothamBlack, TextSize = 12, TextColor3 = C.white, ZIndex = 13 }, PLogs)
corner(ClearBtn, 8); stroke(ClearBtn, C.cyan, 1, 0.5)
local LogList = new("ScrollingFrame", { Size = UDim2.new(1, -8, 1, -36), Position = UDim2.fromOffset(0, 34), BackgroundColor3 = C.panel,
	BackgroundTransparency = .2, BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = C.cyan, CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 12 }, PLogs)
corner(LogList, 10); stroke(LogList, C.violet, 1, 0.55)
new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, LogList)
new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingTop = UDim.new(0, 6) }, LogList)
local logN = 0
local logColors = { Fling = "#ff3b4b", Bang = "#ff2d96", Attach = "#ffbe3c", Void = "#9646ff", Misc = "#00e5ff", Lock = "#ff3b4b", Radar = "#00e5ff" }
addLog = function(kind, msg)
	logN += 1
	local col = logColors[kind] or "#ffffff"
	new("TextLabel", { Size = UDim2.new(1, -12, 0, 18), BackgroundTransparency = 1, RichText = true, TextXAlignment = Enum.TextXAlignment.Left,
		Text = ('<font color="#7d87af">[%s]</font> <font color="%s">%s</font>  %s'):format(os.date("%H:%M:%S"), col, string.upper(kind), msg),
		Font = Enum.Font.Code, TextSize = 13, TextColor3 = C.white, LayoutOrder = -logN, ZIndex = 13 }, LogList)
	local kids = LogList:GetChildren()
	local count = 0
	for _, k in ipairs(kids) do if k:IsA("TextLabel") then count += 1 end end
	if count > 80 then
		local oldest
		for _, k in ipairs(kids) do
			if k:IsA("TextLabel") and (not oldest or k.LayoutOrder > oldest.LayoutOrder) then oldest = k end
		end
		if oldest then oldest:Destroy() end
	end
end
ClearBtn.MouseButton1Click:Connect(function()
	for _, k in ipairs(LogList:GetChildren()) do if k:IsA("TextLabel") then k:Destroy() end end
end)

-- ░ صفحة CONFIG ░
local ConfList = new("ScrollingFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
	ScrollBarImageColor3 = C.cyan, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 12 }, PConf)
new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, ConfList)
makeToggle(ConfList, "AutoLock", "AUTO-LOCKDOWN", "3 هجمات خلال 6 ثواني = وضع الطوارئ 12 ثانية", 1)
makeToggle(ConfList, "Aura", "AEGIS AURA", "هالة الدرع حول شخصيتك", 2, function() setAuraState() end)

local SensCard = new("Frame", { Size = UDim2.new(1, -8, 0, 92), BackgroundColor3 = C.panel, BorderSizePixel = 0, LayoutOrder = 3, ZIndex = 12 }, ConfList)
corner(SensCard, 10); stroke(SensCard, C.cyan, 1.2, 0.7)
new("TextLabel", { Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(16, 7), BackgroundTransparency = 1, Text = "SENSITIVITY",
	TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.GothamBlack, TextSize = 15, TextColor3 = C.white, ZIndex = 13 }, SensCard)
new("TextLabel", { Size = UDim2.new(1, -20, 0, 14), Position = UDim2.fromOffset(16, 28), BackgroundTransparency = 1, Text = "عالية = حماية أقوى لكن إنذارات كاذبة أكثر بالزحمة",
	TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = C.dim, ZIndex = 13 }, SensCard)
local sensBtns = {}
local function paintSens()
	for i, b in ipairs(sensBtns) do
		local on = (i == SensIdx)
		tween(b, .2, { BackgroundColor3 = on and C.cyan or C.panel2 })
		b.TextColor3 = on and C.void or C.dim
	end
end
for i, s in ipairs(Sens) do
	local b = new("TextButton", { Size = UDim2.new(1 / 3, -10, 0, 30), Position = UDim2.new((i - 1) / 3, 12 - (i - 1) * 2, 0, 52),
		BackgroundColor3 = C.panel2, Text = s.name, Font = Enum.Font.GothamBlack, TextSize = 13, TextColor3 = C.dim, AutoButtonColor = false, ZIndex = 13 }, SensCard)
	corner(b, 8)
	b.MouseButton1Click:Connect(function() SensIdx = i; paintSens(); notify("Sensitivity → " .. s.name, false) end)
	sensBtns[i] = b
end
paintSens()

local Unload = new("TextButton", { Size = UDim2.new(1, -8, 0, 44), BackgroundColor3 = Color3.fromRGB(110, 18, 38), Text = "UNLOAD WAR GUARD",
	Font = Enum.Font.GothamBlack, TextSize = 14, TextColor3 = C.white, LayoutOrder = 4, ZIndex = 13 }, ConfList)
corner(Unload, 10); stroke(Unload, C.red, 1.5, 0.3)

-- الإشعارات
local ToastBox = new("Frame", { Size = UDim2.fromOffset(360, 260), AnchorPoint = Vector2.new(.5, 0), Position = UDim2.new(.5, 0, 0, 12),
	BackgroundTransparency = 1, ZIndex = 95 }, Gui)
new("UIListLayout", { Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, ToastBox)
local toastN = 0
notify = function(msg, danger)
	if not alive then return end
	toastN += 1
	local col = danger and C.red or C.cyan
	local t = new("Frame", { Size = UDim2.fromOffset(330, 34), BackgroundColor3 = C.panel, BorderSizePixel = 0, LayoutOrder = -toastN, ZIndex = 96 }, ToastBox)
	corner(t, 8)
	local st = stroke(t, col, 1.5, 0.15)
	local sc = new("UIScale", { Scale = .6 }, t)
	local ab = new("Frame", { Size = UDim2.new(0, 4, 1, -10), Position = UDim2.fromOffset(6, 5), BackgroundColor3 = col, BorderSizePixel = 0, ZIndex = 97 }, t)
	corner(ab, 2)
	local lb = new("TextLabel", { Size = UDim2.new(1, -24, 1, 0), Position = UDim2.fromOffset(18, 0), BackgroundTransparency = 1, Text = msg,
		TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = C.white, TextTransparency = 1, ZIndex = 97 }, t)
	tween(sc, .25, { Scale = 1 }, Enum.EasingStyle.Back)
	tween(lb, .2, { TextTransparency = 0 })
	local list = {}
	for _, k in ipairs(ToastBox:GetChildren()) do if k:IsA("Frame") then table.insert(list, k) end end
	if #list > 4 then
		table.sort(list, function(a, b) return a.LayoutOrder > b.LayoutOrder end)
		list[1]:Destroy()
	end
	task.delay(2.4, function()
		if t.Parent then
			tween(t, .3, { BackgroundTransparency = 1 }); tween(lb, .3, { TextTransparency = 1 })
			tween(st, .3, { Transparency = 1 }); tween(ab, .3, { BackgroundTransparency = 1 }); tween(sc, .3, { Scale = .8 })
			task.wait(.35)
			t:Destroy()
		end
	end)
end

-- حواف الشاشة (فلاش التنبيه)
local Vig = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 90 }, Gui)
local vigGrads, vigFrames = {}, {}
local function edge(pos, size, rot)
	local f = new("Frame", { Position = pos, Size = size, BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 90 }, Vig)
	local g = new("UIGradient", { Color = ColorSequence.new(C.red), Transparency = NumberSequence.new(0, 1), Rotation = rot }, f)
	table.insert(vigGrads, g); table.insert(vigFrames, f)
end
edge(UDim2.new(0, 0, 0, 0), UDim2.fromScale(1, .16), 90)
edge(UDim2.fromScale(0, .84), UDim2.fromScale(1, .16), 270)
edge(UDim2.new(0, 0, 0, 0), UDim2.fromScale(.1, 1), 0)
edge(UDim2.fromScale(.9, 0), UDim2.fromScale(.1, 1), 180)
flashEdge = function(col, dur)
	if not alive then return end
	for _, g in ipairs(vigGrads) do g.Color = ColorSequence.new(col or C.red) end
	for _, f in ipairs(vigFrames) do
		f.BackgroundTransparency = .3
		tween(f, dur or .6, { BackgroundTransparency = 1 })
	end
end

-- وضع الطوارئ
local lockLoop = false
setLockdownUI = function(on)
	if on then
		PillTxt.Text = "LOCKDOWN"; PillTxt.TextColor3 = C.red
		PillStroke.Color = C.red; Dot.BackgroundColor3 = C.red
		if not lockLoop then
			lockLoop = true
			task.spawn(function()
				while alive and lockdown() do flashEdge(C.red, .9); task.wait(1) end
				lockLoop = false
			end)
		end
	else
		PillTxt.Text = "ARMED"; PillTxt.TextColor3 = C.ok
		PillStroke.Color = C.ok; Dot.BackgroundColor3 = C.ok
		notify("Lockdown lifted", false)
	end
end

-- سحب
local function draggable(handle, target, getScale)
	local st = { moved = false }
	local dragging, startIn, startPos
	handle.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging, startIn, startPos = true, i.Position, target.Position
			st.moved = false
			i.Changed:Connect(function()
				if i.UserInputState == Enum.UserInputState.End then dragging = false end
			end)
		end
	end)
	bind(UIS.InputChanged, function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = (i.Position - startIn) / (getScale and getScale() or 1)
			if d.Magnitude > 6 then st.moved = true end
			target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
	return st
end
draggable(Header, Win, function() return WinScale.Scale end)

-- الزر العائم
local Fab = new("TextButton", { Size = UDim2.fromOffset(52, 52), Position = UDim2.new(0, 16, .5, -26), BackgroundColor3 = C.panel, Text = "WG",
	Font = Enum.Font.GothamBlack, TextSize = 17, TextColor3 = C.cyan, Visible = false, AutoButtonColor = false, ZIndex = 80 }, Gui)
corner(Fab, 100)
local FabStroke = new("UIStroke", { Thickness = 2.5, Color = Color3.new(1, 1, 1), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, Fab)
local FabG = new("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, C.cyan), ColorSequenceKeypoint.new(.5, C.violet),
	ColorSequenceKeypoint.new(1, C.cyan) }) }, FabStroke)
local fabState = draggable(Fab, Fab, function() return 1 end)

local winOpen = false
local function setWin(open)
	winOpen = open
	if open then
		Win.Visible = true
		WinScale.Scale = baseScale * 0.85
		tween(WinScale, .45, { Scale = baseScale }, Enum.EasingStyle.Back)
		tween(Win, .3, { GroupTransparency = 0 })
	else
		tween(Win, .2, { GroupTransparency = 1 })
		tween(WinScale, .2, { Scale = baseScale * 0.9 })
		task.delay(.22, function() if not winOpen then Win.Visible = false end end)
	end
end
Fab.MouseButton1Click:Connect(function()
	if fabState.moved then fabState.moved = false return end
	setWin(not winOpen)
end)
BtnMin.MouseButton1Click:Connect(function() setWin(false) end)
bind(UIS.InputBegan, function(i, gp)
	if not gp and i.KeyCode == Enum.KeyCode.RightShift then setWin(not winOpen) end
end)

-- أنيميشن مستمر للواجهة الرئيسية
local animT = 0
bind(RunService.RenderStepped, function(dt)
	animT += dt
	WGrad.Rotation = (WGrad.Rotation + 70 * dt) % 360
	FabG.Rotation = (FabG.Rotation - 120 * dt) % 360
	TG.Offset = Vector2.new(math.sin(animT * 1.2) * 0.6, 0)
	HLG.Offset = Vector2.new(math.sin(animT * 0.8) * 0.5, 0)
	Dot.BackgroundTransparency = 0.25 + math.abs(math.sin(animT * 3)) * 0.5
	if winOpen and PRadar.Visible then
		Sweep.Rotation = (Sweep.Rotation + 150 * dt) % 360
		radarStep()
	end
	if winOpen then
		local n = 0
		for _, pl in ipairs(Players:GetPlayers()) do if pl ~= LP then n += 1 end end
		NearTxt.Text = ("PLAYERS: %d\nRightShift = toggle"):format(n)
	end
end)

BtnX.MouseButton1Click:Connect(function() if env.WarGuardUnload then env.WarGuardUnload() end end)
Unload.MouseButton1Click:Connect(function() if env.WarGuardUnload then env.WarGuardUnload() end end)
selectTab("SHIELDS")

--=====================================================================
-- ░░ تسلسل التحميل ثم الفتح ░░
--=====================================================================
local function setStatus(str)
	task.spawn(function()
		for i = 1, #str do
			if not Status.Parent then return end
			Status.Text = string.sub(str, 1, i)
			task.wait(0.012)
		end
	end)
end

local stages = {
	{ "Igniting the core reactor...",        .14, '<font color="#00e5ff">[ OK ]</font> core reactor' },
	{ "Forging quantum armor plates...",     .30, '<font color="#00e5ff">[ OK ]</font> armor plating' },
	{ "Calibrating Anti-Fling cannons...",   .46, '<font color="#00e5ff">[ OK ]</font> anti-fling cannons' },
	{ "Arming Anti-Bang barricades...",      .62, '<font color="#00e5ff">[ OK ]</font> anti-bang barricades' },
	{ "Weaving the Ghost collision field...", .76, '<font color="#00e5ff">[ OK ]</font> ghost field' },
	{ "Deploying threat radar...",           .88, '<font color="#00e5ff">[ OK ]</font> threat radar' },
	{ "Sealing the fortress gates...",       .97, '<font color="#9646ff">[ OK ]</font> fortress gates' },
}

task.spawn(function()
	-- دخول الحروف
	for i, L in ipairs(letters) do
		task.delay(.14 * i, function()
			tween(L.scale, .4, { Scale = 1 }, Enum.EasingStyle.Back)
			tween(L.label, .3, { TextTransparency = 0 })
			if L.label.Text ~= " " then flash(.88, .2) end
		end)
	end
	task.wait(1.4)
	logLine('<font color="#7d87af">[ .. ]</font> boot sequence started')

	for i, s in ipairs(stages) do
		setStatus(s[1])
		tween(nv, math.random(75, 115) / 100, { Value = s[2] }, Enum.EasingStyle.Sine).Completed:Wait()
		logLine(s[3])
		if i % 2 == 0 then randomBolt() end
		task.wait(.12)
	end

	-- الخاتمة
	setStatus("FORTRESS ONLINE  —  لا يُخترق")
	tween(nv, .6, { Value = 1 }, Enum.EasingStyle.Sine).Completed:Wait()
	logLine('<font color="#46ff96">[ GO ]</font> war guard armed')
	flash(.2, .6)
	shake(16, .7)
	local wave = new("Frame", { Size = UDim2.fromScale(.2, .2), SizeConstraint = Enum.SizeConstraint.RelativeYY, AnchorPoint = Vector2.new(.5, .5),
		Position = UDim2.fromScale(.5, .42), BackgroundTransparency = 1, ZIndex = 8 }, Root)
	corner(wave, 100)
	local wst = stroke(wave, C.white, 8, 0)
	tween(wave, .9, { Size = UDim2.fromScale(2.6, 2.6) }, Enum.EasingStyle.Quad)
	tween(wst, .9, { Transparency = 1, Thickness = 1 })
	for k = 1, 3 do randomBolt(); task.wait(.12) end
	for i, L in ipairs(letters) do
		task.delay(.05 * i, function()
			tween(L.scale, .18, { Scale = 1.3 }, Enum.EasingStyle.Quad)
			task.wait(.2)
			tween(L.scale, .25, { Scale = 1 }, Enum.EasingStyle.Back)
		end)
	end
	task.wait(1.1)

	-- الانتقال: زوم داخل الختم + تلاشي
	loading = false
	tween(Sigil, 1, { Size = UDim2.fromScale(3.2, 3.2) }, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
	tween(Load, .9, { GroupTransparency = 1 })
	task.wait(1)
	Load:Destroy()

	Fab.Visible = true
	setWin(true)
	flashEdge(C.cyan, .8)
	notify("WAR GUARD armed — fortress online", false)
	addLog("Radar", "Fortress online. All shields armed.")
end)

--=====================================================================
-- إلغاء التحميل
--=====================================================================
local function unload()
	alive = false
	loading = false
	for _, c in ipairs(Conns) do pcall(function() c:Disconnect() end) end
	if charConn then pcall(function() charConn:Disconnect() end) end
	State.AntiSit, State.AntiStun = false, false
	applyStates()
	if aura then pcall(function() aura:Destroy() end) end
	pcall(function() Gui:Destroy() end)
	env.WarGuardUnload = nil
end
env.WarGuardUnload = unload
