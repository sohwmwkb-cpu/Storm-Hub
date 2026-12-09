--[[
	👹 MONSTER LEGENDARY — سكربت واحد متكامل

	التركيب: Script عادي داخل ServerScriptService. وبس. ما تحتاج أي شي ثاني.
	(السكربت ينسخ نفسه تلقائياً للاعبين كجزء العميل.)

	- يتحول تلقائياً أول ما تدخل أو ترجع تنولد (مع مشهد تحول سينمائي)
	- أنميشنات برمجية (بدون أي ملف خارجي / بدون تحميل)
	- كل القدرات لها مفتاح وإعدادات في CONFIG تحت
	- يحتاج شخصية R15  (Game Settings > Avatar > R15)
]]

local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local CollectionService = game:GetService("CollectionService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local IS_SERVER = RunService:IsServer()
local REMOTE_NAME = "MonsterRemote"
local TAG = "MonsterForm"

--[[ ============================================================
	⚙️  الإعدادات — عدّل الأرقام والمفاتيح كما تريد
============================================================ ]]
local CONFIG = {
	-- ===== عام =====
	TransformOnSpawn = true,   -- يتحول تلقائياً عند الدخول/الولادة
	Cinematic = true,          -- مشهد التحول السينمائي (false = تحول فوري)
	CinematicSpeed = 1,        -- 1 عادي ، 2 أسرع ، 0.5 أبطأ
	ToggleKey = "T",           -- زر الرجوع/التحول مرة ثانية (nil لتعطيله)
	Scale = 2.6,               -- حجم الوحش
	HealthMultiplier = 6,      -- الصحة x كم
	WalkSpeed = 26,
	JumpPower = 85,
	DamagePlayers = true,      -- الضرر يأثر على اللاعبين
	DamageNPCs = true,         -- الضرر يأثر على الـ NPC
	ScreenEffects = true,      -- تأثيرات الشاشة (تعتيم، بلور، فلاش)
	Sounds = true,             -- أصوات مدمجة بالنظام (بدون تحميل)
	TransformKnockback = true, -- موجة تدفع اللي حولك لحظة التحول

	-- ===== القدرات =====
	-- Key: اسم الزر (مثل "Q" أو "MouseButton1" للكلك الأيسر) | Enabled=false يعطلها
	Abilities = {
		Claw = {
			Enabled = true, Name = "Claw", Key = "MouseButton1",
			Cooldown = 0.45, Damage = 22, FinisherMultiplier = 2.2,
			Range = 15, Angle = 75, ComboReset = 1.3,
		},
		Slam = {
			Enabled = true, Name = "Slam", Key = "Q",
			Cooldown = 7, Damage = 60, Radius = 34, LeapPower = 85, Knockback = 70,
		},
		Charge = {
			Enabled = true, Name = "Charge", Key = "E",
			Cooldown = 6, Damage = 35, Speed = 120, Duration = 0.7, Width = 12, Knockback = 90,
		},
		Roar = {
			Enabled = true, Name = "Roar", Key = "R",
			Cooldown = 14, Damage = 15, Radius = 55, Stun = 3, Knockback = 95,
		},
		Breath = {
			Enabled = true, Name = "Hellfire", Key = "F",
			Cooldown = 10, DamagePerSecond = 70, Duration = 2.5, Range = 50, Width = 16,
		},
		Meteors = {
			Enabled = true, Name = "Meteors", Key = "G",
			Cooldown = 25, Damage = 80, Radius = 20, Count = 8, Area = 40, Distance = 45, FallTime = 1.1,
		},
	},
}

local ORDER = { "Claw", "Slam", "Charge", "Roar", "Breath", "Meteors" }

--==================== ألوان وملفات مدمجة ====================
local DARK = Color3.fromRGB(25, 10, 12)
local BLOOD = Color3.fromRGB(140, 10, 20)
local FIRE = Color3.fromRGB(255, 120, 20)
local EYE = Color3.fromRGB(255, 30, 30)
local BONE = Color3.fromRGB(230, 220, 200)
local WHITE = Color3.fromRGB(255, 255, 255)
local FIRE_TEX = "rbxasset://textures/particles/fire_main.dds"
local SMOKE_TEX = "rbxasset://textures/particles/smoke_main.dds"
local SPARK_TEX = "rbxasset://textures/particles/sparkles_main.dds"

--[[ ============================================================
	🖥️  السيرفر
============================================================ ]]
local function server()
	local remote = Instance.new("RemoteEvent")
	remote.Name = REMOTE_NAME
	remote.Parent = ReplicatedStorage

	-- نسخة العميل (نفس السكربت يشتغل عند اللاعبين)
	local copy = script:Clone()
	copy.Name = "MonsterClient"
	copy.RunContext = Enum.RunContext.Client
	copy.Parent = ReplicatedStorage

	local SND = {
		Boom = "rbxasset://sounds/bass.wav",
		Roar = "rbxasset://sounds/uuhhh.mp3",
		Slash = "rbxasset://sounds/swordslash.wav",
	}

	local ABILITIES = {}
	local states = {}

	local function getState(player)
		local st = states[player]
		if not st then
			st = { form = false, transforming = false, busy = false, ctx = nil, cd = {}, combo = 0, lastClaw = 0 }
			states[player] = st
		end
		return st
	end

	--==================== أدوات ====================
	local function playAnim(char, name)
		char:SetAttribute("MAnim", name)
		char:SetAttribute("MAnimT", Workspace:GetServerTimeNow())
	end

	local function fx(kind, ...)
		remote:FireAllClients("FX", kind, ...)
	end

	local function shakeAt(pos, intensity, duration, radius)
		remote:FireAllClients("Shake", pos, intensity, duration, radius or 140)
	end

	local function sound(parent, id, vol, speed, deep)
		if not CONFIG.Sounds or not parent then return end
		local s = Instance.new("Sound")
		s.SoundId = id
		s.Volume = vol or 1
		s.PlaybackSpeed = speed or 1
		s.RollOffMinDistance = 30
		s.RollOffMaxDistance = 400
		if deep then
			local d = Instance.new("DistortionSoundEffect")
			d.Level = 0.5
			d.Parent = s
			local r = Instance.new("ReverbSoundEffect")
			r.DecayTime = 2.5
			r.Density = 1
			r.Diffusion = 1
			r.DryLevel = 0
			r.WetLevel = -6
			r.Parent = s
		end
		s.Parent = parent
		s:Play()
		Debris:AddItem(s, 8)
	end

	local function emitter(parent, tex, c0, c1, size0, size1, speed, rate, life, spread)
		local e = Instance.new("ParticleEmitter")
		e.Texture = tex
		e.Color = ColorSequence.new(c0, c1)
		e.LightEmission = 1
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size0), NumberSequenceKeypoint.new(1, size1) })
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.7, 0.3),
			NumberSequenceKeypoint.new(1, 1),
		})
		e.Lifetime = NumberRange.new(life * 0.7, life)
		e.Speed = NumberRange.new(speed * 0.7, speed)
		e.Rate = rate
		e.SpreadAngle = Vector2.new(spread or 180, spread or 180)
		e.Rotation = NumberRange.new(0, 360)
		e.Parent = parent
		return e
	end

	local function feetPos(root, hum)
		return root.Position - Vector3.new(0, hum.HipHeight + root.Size.Y / 2 - 0.3, 0)
	end

	local function flatDir(from, to)
		local d = (to - from) * Vector3.new(1, 0, 1)
		if d.Magnitude < 0.1 then return Vector3.new(0, 0, 1) end
		return d.Unit
	end

	local function charsList()
		local list = {}
		for _, p in ipairs(Players:GetPlayers()) do
			if p.Character then table.insert(list, p.Character) end
		end
		return list
	end

	local function groundAt(pos)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = charsList()
		local r = Workspace:Raycast(pos + Vector3.new(0, 80, 0), Vector3.new(0, -400, 0), params)
		return r and r.Position or pos
	end

	local function onGround(char, hum, root)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { char }
		local d = hum.HipHeight + root.Size.Y / 2 + 1.2
		return Workspace:Raycast(root.Position, Vector3.new(0, -d, 0), params) ~= nil
	end

	local function canHit(model)
		if Players:GetPlayerFromCharacter(model) then return CONFIG.DamagePlayers end
		return CONFIG.DamageNPCs
	end

	local function getTargets(char, origin, radius)
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { char }
		local seen, list = {}, {}
		for _, part in ipairs(Workspace:GetPartBoundsInRadius(origin, radius, params)) do
			local model = part:FindFirstAncestorOfClass("Model")
			local h = model and model:FindFirstChildOfClass("Humanoid")
			if h and h.Health > 0 and not seen[model] and canHit(model) then
				seen[model] = true
				table.insert(list, { humanoid = h, model = model, root = model:FindFirstChild("HumanoidRootPart") })
			end
		end
		return list
	end

	local function coneTargets(P, origin, dir, range, halfAngle)
		local out = {}
		local cosA = math.cos(math.rad(halfAngle))
		for _, t in ipairs(getTargets(P.char, origin, range)) do
			if t.root then
				local d = (t.root.Position - origin) * Vector3.new(1, 0, 1)
				if d.Magnitude < 4 or d.Unit:Dot(dir) >= cosA then
					table.insert(out, t)
				end
			end
		end
		return out
	end

	-- دفع الشخصية (يشتغل على اللاعبين والـ NPC)
	local function launch(model, vec, duration, keepY)
		local root = model:FindFirstChild("HumanoidRootPart")
		if not root then return nil end
		local att = Instance.new("Attachment")
		att.Parent = root
		local lv = Instance.new("LinearVelocity")
		lv.Name = "MonsterLaunch"
		lv.Attachment0 = att
		lv.RelativeTo = Enum.ActuatorRelativeTo.World
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
		lv.VectorVelocity = vec
		lv.ForceLimitMode = Enum.ForceLimitMode.PerAxis
		lv.MaxAxesForce = Vector3.new(1e9, keepY and 0 or 1e9, 1e9)
		lv.Parent = root
		Debris:AddItem(lv, duration)
		Debris:AddItem(att, duration)
		return lv
	end

	local stunned = {}
	local function stun(hum, secs)
		if not secs or secs <= 0 then return end
		if stunned[hum] then
			stunned[hum] = math.max(stunned[hum], os.clock() + secs)
			return
		end
		stunned[hum] = os.clock() + secs
		local ws, jp, jh, uj = hum.WalkSpeed, hum.JumpPower, hum.JumpHeight, hum.UseJumpPower
		hum.WalkSpeed = 0
		hum.JumpPower = 0
		hum.JumpHeight = 0
		task.spawn(function()
			while hum.Parent and stunned[hum] and os.clock() < stunned[hum] do
				task.wait(0.1)
			end
			if hum.Parent then
				hum.WalkSpeed = ws
				hum.JumpPower = jp
				hum.JumpHeight = jh
				hum.UseJumpPower = uj
			end
			stunned[hum] = nil
		end)
	end

	local function hit(t, dmg)
		t.humanoid:TakeDamage(dmg)
		if t.root then fx("Hit", t.root.Position) end
	end

	local function alive(P)
		return P.hum.Health > 0 and P.char.Parent ~= nil and P.st.form
	end

	--==================== بناء شكل الوحش ====================
	local function addPart(folder, base, p)
		local part = Instance.new("Part")
		part.Shape = p.Shape or Enum.PartType.Block
		part.Size = p.Size
		part.Color = p.Color
		part.Material = p.Material or Enum.Material.SmoothPlastic
		part.Transparency = p.Transparency or 0
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.CFrame = base.CFrame * p.Offset
		part.Parent = folder
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = base
		weld.Part1 = part
		weld.Parent = part
		return part
	end

	local function spike(folder, base, offset, h, w, color, material)
		for i = 0, 2 do
			local seg = h / 3
			local width = w * (1 - i * 0.3)
			addPart(folder, base, {
				Size = Vector3.new(width, seg, width),
				Color = color,
				Material = material or Enum.Material.Slate,
				Offset = offset * CFrame.new(0, seg * (i + 0.5), 0),
			})
		end
	end

	local function buildMonster(char, folder)
		local head = char:FindFirstChild("Head")
		local torso = char:FindFirstChild("UpperTorso")
		local lower = char:FindFirstChild("LowerTorso")
		if not (head and torso and lower) then return end
		local hs, ts = head.Size, torso.Size
		local rad = math.rad

		for _, side in ipairs({ -1, 1 }) do
			-- عيون
			addPart(folder, head, {
				Size = Vector3.new(hs.X * 0.22, hs.Y * 0.1, hs.Z * 0.08),
				Color = EYE, Material = Enum.Material.Neon,
				Offset = CFrame.new(side * hs.X * 0.22, hs.Y * 0.08, -hs.Z * 0.5) * CFrame.Angles(0, 0, side * -rad(15)),
			})
			-- أنياب
			addPart(folder, head, {
				Size = Vector3.new(hs.X * 0.06, hs.Y * 0.22, hs.Z * 0.06),
				Color = BONE,
				Offset = CFrame.new(side * hs.X * 0.18, -hs.Y * 0.3, -hs.Z * 0.5),
			})
			-- قرون
			spike(folder, head,
				CFrame.new(side * hs.X * 0.28, hs.Y * 0.4, 0) * CFrame.Angles(rad(20), 0, side * -rad(25)),
				hs.Y * 1.5, hs.X * 0.28, BONE)
		end

		-- تاج أشواك
		for i = -2, 2 do
			spike(folder, head,
				CFrame.new(i * hs.X * 0.13, hs.Y * 0.48, -hs.Z * 0.15) * CFrame.Angles(rad(10), 0, -i * rad(14)),
				hs.Y * 0.5, hs.X * 0.07, BONE)
		end

		-- أشواك الظهر
		for i = 1, 5 do
			spike(folder, torso,
				CFrame.new(0, ts.Y * (0.4 - (i - 1) * 0.18), ts.Z / 2) * CFrame.Angles(rad(65), 0, 0),
				ts.Y * (0.6 - math.abs(i - 2) * 0.06), ts.X * 0.14, DARK)
		end

		-- قلب متوهج
		local core = addPart(folder, torso, {
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(ts.X * 0.3, ts.X * 0.3, ts.X * 0.3),
			Color = FIRE, Material = Enum.Material.Neon,
			Offset = CFrame.new(0, ts.Y * 0.1, -ts.Z / 2),
		})
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 60, 30)
		light.Brightness = 4
		light.Range = 35
		light.Parent = core

		-- أكتاف + مخالب
		for _, side in ipairs({ -1, 1 }) do
			local arm = char:FindFirstChild(side == 1 and "RightUpperArm" or "LeftUpperArm")
			local hand = char:FindFirstChild(side == 1 and "RightHand" or "LeftHand")
			if arm then
				local us = arm.Size
				addPart(folder, arm, {
					Size = Vector3.new(us.X * 1.5, us.Y * 0.35, us.Z * 1.5),
					Color = DARK, Material = Enum.Material.Slate,
					Offset = CFrame.new(side * us.X * 0.1, us.Y * 0.42, 0),
				})
				addPart(folder, arm, {
					Size = Vector3.new(us.X * 1.52, us.Y * 0.06, us.Z * 1.52),
					Color = FIRE, Material = Enum.Material.Neon,
					Offset = CFrame.new(side * us.X * 0.1, us.Y * 0.24, 0),
				})
				spike(folder, arm,
					CFrame.new(side * us.X * 0.3, us.Y * 0.5, 0) * CFrame.Angles(0, 0, side * -rad(35)),
					us.Y * 1.0, us.X * 0.5, DARK)
			end
			if hand then
				local hnd = hand.Size
				for k = -1, 1 do
					spike(folder, hand,
						CFrame.new(k * hnd.X * 0.3, -hnd.Y * 0.4, 0) * CFrame.Angles(rad(180), 0, 0),
						hnd.Y * 1.6, hnd.X * 0.2, BONE)
				end
			end
		end

		-- أجنحة
		local fingerLens = { 2.2, 2.8, 2.5, 1.9 }
		local fingerTilts = { 60, 38, 15, -10 }
		for _, side in ipairs({ -1, 1 }) do
			local wingBase = CFrame.new(side * ts.X * 0.25, ts.Y * 0.3, ts.Z * 0.5 + 0.1)
				* CFrame.Angles(0, side * -rad(35), 0)
			for i = 1, 4 do
				local len = fingerLens[i] * ts.Y
				local fingerCF = wingBase * CFrame.Angles(0, 0, side * rad(fingerTilts[i])) * CFrame.new(side * len / 2, 0, 0)
				addPart(folder, torso, {
					Size = Vector3.new(len, ts.Y * 0.09, ts.Y * 0.09),
					Color = DARK, Material = Enum.Material.Slate,
					Offset = fingerCF,
				})
				addPart(folder, torso, {
					Size = Vector3.new(len * 0.95, ts.Y * 0.03, len * 0.45),
					Color = BLOOD, Transparency = 0.2,
					Offset = fingerCF * CFrame.new(0, -ts.Y * 0.02, len * 0.22),
				})
			end
		end

		-- ذيل
		for i = 1, 7 do
			local size = ts.Y * 0.28 * (1 - i * 0.1)
			local isLast = (i == 7)
			addPart(folder, lower, {
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(size, size, size),
				Color = isLast and FIRE or (i % 2 == 0 and BLOOD or DARK),
				Material = isLast and Enum.Material.Neon or Enum.Material.Slate,
				Offset = CFrame.new(0, -lower.Size.Y * 0.1 + (i * i) * lower.Size.Y * 0.025, lower.Size.Z / 2 + i * ts.Y * 0.22),
			})
		end

		-- نار / جمر / دخان
		emitter(torso, FIRE_TEX, FIRE, BLOOD, ts.Y * 0.9, 0, 5, 60, 1.0)
		local embers = emitter(torso, SPARK_TEX, FIRE, EYE, ts.Y * 0.18, 0, 12, 25, 2.2)
		embers.Acceleration = Vector3.new(0, 8, 0)
		local mist = emitter(lower, SMOKE_TEX, Color3.fromRGB(50, 20, 20), Color3.fromRGB(10, 10, 10), ts.Y * 1.2, ts.Y * 2.4, 4, 14, 2.5)
		mist.LightEmission = 0.1

		local eyeLight = Instance.new("PointLight")
		eyeLight.Color = EYE
		eyeLight.Range = 22
		eyeLight.Brightness = 2
		eyeLight.Parent = head

		local hl = Instance.new("Highlight")
		hl.FillColor = BLOOD
		hl.FillTransparency = 0.85
		hl.OutlineColor = FIRE
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.Adornee = char
		hl.Parent = folder
	end

	--==================== حفظ/استرجاع شكل اللاعب ====================
	local function capture(char, hum, root)
		local saved = {
			parts = {}, decals = {}, loose = {},
			scale = char:GetScale(),
			walk = hum.WalkSpeed, jump = hum.JumpPower, useJump = hum.UseJumpPower,
			jumpHeight = hum.JumpHeight, maxHealth = hum.MaxHealth,
		}
		for _, d in ipairs(char:GetDescendants()) do
			if d:IsA("BasePart") and d ~= root then
				saved.parts[d] = {
					Color = d.Color, Material = d.Material, Transparency = d.Transparency,
					acc = d.Parent:IsA("Accessory"),
				}
			elseif d:IsA("Decal") then
				saved.decals[d] = d.Transparency
			elseif d:IsA("Shirt") or d:IsA("Pants") or d:IsA("ShirtGraphic") then
				saved.loose[d] = d.Parent
			end
		end
		return saved
	end

	local function paintBody(saved, color, material)
		for part, p in pairs(saved.parts) do
			if part.Parent and not p.acc then
				part.Color = color
				part.Material = material
			end
		end
	end

	local function restoreBody(saved)
		for part, p in pairs(saved.parts) do
			if part.Parent and not p.acc then
				part.Color = p.Color
				part.Material = p.Material
			end
		end
	end

	local function hideLoose(saved)
		for part, p in pairs(saved.parts) do
			if part.Parent and p.acc then part.Transparency = 1 end
		end
		for decal in pairs(saved.decals) do
			if decal.Parent then decal.Transparency = 1 end
		end
		for inst in pairs(saved.loose) do
			inst.Parent = nil
		end
	end

	local function restoreAll(saved)
		for part, p in pairs(saved.parts) do
			if part.Parent then
				part.Color, part.Material, part.Transparency = p.Color, p.Material, p.Transparency
			end
		end
		for decal, tr in pairs(saved.decals) do
			if decal.Parent then decal.Transparency = tr end
		end
		for inst, parent in pairs(saved.loose) do
			inst.Parent = parent
		end
	end

	--==================== التحول ====================
	local function transform(player, instant)
		local st = getState(player)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if st.form or st.transforming or not hum or not root or hum.Health <= 0 then return end
		if hum.RigType ~= Enum.HumanoidRigType.R15 then
			warn("[Monster] هذا السكربت يحتاج شخصية R15 (Game Settings > Avatar > R15)")
			return
		end

		st.transforming = true
		local ctx = { char = char, hum = hum }
		st.ctx = ctx
		local saved = capture(char, hum, root)
		ctx.saved = saved
		CollectionService:AddTag(char, TAG)

		hum.Died:Connect(function()
			if st.ctx == ctx then
				st.form, st.transforming, st.busy, st.ctx = false, false, false, nil
			end
			CollectionService:RemoveTag(char, TAG)
			if player.Parent then
				remote:FireClient(player, "State", false)
				remote:FireClient(player, "Cine", "End")
			end
		end)

		local k = 1 / math.max(0.25, CONFIG.CinematicSpeed)
		local cine = CONFIG.Cinematic and not instant
		local function ok()
			return st.ctx == ctx and hum.Health > 0 and char.Parent ~= nil
		end

		local function growTo(mult, duration, steps)
			local from = char:GetScale()
			for i = 1, steps do
				if not ok() then return false end
				local a = 1 - (1 - i / steps) ^ 3
				char:ScaleTo(from + (saved.scale * mult - from) * a)
				task.wait(duration / steps)
			end
			return true
		end

		if cine then
			-- ===== المرحلة 1: تجمع الطاقة والارتجاف =====
			hum.UseJumpPower = true
			hum.WalkSpeed = 0
			hum.JumpPower = 0
			remote:FireClient(player, "Cine", "Start", 1.7 * k)
			playAnim(char, "TransformA")
			fx("Energy", char, 1.7 * k, 1)
			sound(root, SND.Boom, 1.2, 0.3)

			local t0 = os.clock()
			local n = 0
			while os.clock() - t0 < 1.7 * k do
				if not ok() then return end
				n += 1
				if n % 2 == 0 then
					paintBody(saved, EYE, Enum.Material.Neon)
				else
					restoreBody(saved)
				end
				remote:FireClient(player, "Shake", false, 0.5 + 1.5 * ((os.clock() - t0) / (1.7 * k)), 0.25, 0)
				task.wait(0.14)
			end
			restoreBody(saved)

			-- ===== المرحلة 2: النمو =====
			playAnim(char, "TransformRise")
			remote:FireClient(player, "Cine", "Rise", 1.4 * k)
			remote:FireClient(player, "Shake", false, 2.5, 1.4 * k, 0)
			fx("Energy", char, 1.4 * k, 2)
			sound(root, SND.Roar, 1, 0.3, true)
			hideLoose(saved)
			paintBody(saved, BLOOD, Enum.Material.Neon)
			if not growTo(CONFIG.Scale, 1.4 * k, 28) then return end
		else
			hideLoose(saved)
			char:ScaleTo(saved.scale * CONFIG.Scale)
		end

		-- ===== المرحلة 3: الانفجار =====
		if not ok() then return end
		paintBody(saved, DARK, Enum.Material.Basalt)
		local folder = Instance.new("Folder")
		folder.Name = "MonsterParts"
		folder.Parent = char
		ctx.folder = folder
		buildMonster(char, folder)

		hum.MaxHealth = saved.maxHealth * CONFIG.HealthMultiplier
		hum.Health = hum.MaxHealth

		local pos = feetPos(root, hum)
		fx("TransformBurst", pos, CONFIG.Scale)
		shakeAt(pos, 7, 1.5, 250)
		remote:FireClient(player, "Cine", "Burst")
		playAnim(char, "Roar")
		sound(root, SND.Boom, 2, 0.4, true)
		sound(root, SND.Roar, 2, 0.35, true)
		char:SetAttribute("MForm", true)

		if CONFIG.TransformKnockback then
			for _, t in ipairs(getTargets(char, pos, 45)) do
				if t.root then
					launch(t.model, flatDir(pos, t.root.Position) * 70 + Vector3.new(0, 45, 0), 0.3)
				end
			end
		end

		if cine then task.wait(1.2 * k) end
		if not ok() then return end

		hum.UseJumpPower = true
		hum.WalkSpeed = CONFIG.WalkSpeed
		hum.JumpPower = CONFIG.JumpPower
		st.form = true
		st.transforming = false
		remote:FireClient(player, "State", true)
		remote:FireClient(player, "Cine", "End")
	end

	local function untransform(player)
		local st = getState(player)
		local ctx = st.ctx
		if not st.form or st.transforming or not ctx then return end
		local char, hum, saved = ctx.char, ctx.hum, ctx.saved
		st.form = false
		st.busy = false
		st.ctx = nil
		char:SetAttribute("MForm", false)
		playAnim(char, "")
		remote:FireClient(player, "State", false)
		if ctx.folder then ctx.folder:Destroy() end

		local root = char:FindFirstChild("HumanoidRootPart")
		if char.Parent and hum.Parent and root then
			fx("Revert", feetPos(root, hum))
			local from = char:GetScale()
			for i = 1, 14 do
				if hum.Health <= 0 then break end
				char:ScaleTo(from + (saved.scale - from) * (i / 14))
				task.wait(0.03)
			end
			restoreAll(saved)
			hum.UseJumpPower = saved.useJump
			hum.WalkSpeed = saved.walk
			hum.JumpPower = saved.jump
			hum.JumpHeight = saved.jumpHeight
			hum.MaxHealth = saved.maxHealth
		end
		CollectionService:RemoveTag(char, TAG)
	end

	--==================== القدرات ====================
	-- 1) المخالب: كومبو 3 ضربات
	ABILITIES.Claw = function(P)
		local cfg, st = P.cfg, P.st
		local now = os.clock()
		if now - st.lastClaw > cfg.ComboReset then st.combo = 0 end
		st.combo = st.combo % 3 + 1
		st.lastClaw = now
		local n = st.combo

		playAnim(P.char, "Claw" .. n)
		sound(P.root, SND.Slash, 1.2, n == 3 and 0.5 or 0.8)
		task.wait(n == 3 and 0.38 or 0.26)
		if not alive(P) then return end

		local origin = P.root.Position
		local dir = P.aim
		fx("Slash", origin, dir, n, P.sc)
		launch(P.char, dir * 30, 0.15, true)

		local mult = (n == 3) and cfg.FinisherMultiplier or 1
		for _, t in ipairs(coneTargets(P, origin, dir, cfg.Range, cfg.Angle)) do
			hit(t, cfg.Damage * mult)
			if t.root then
				launch(t.model, dir * (n == 3 and 85 or 28) + Vector3.new(0, n == 3 and 50 or 8, 0), 0.25)
			end
		end
		if n == 3 then
			local gp = feetPos(P.root, P.hum) + dir * (cfg.Range * 0.6)
			fx("SlamImpact", gp, 16)
			shakeAt(gp, 3, 0.4, 120)
			sound(P.root, SND.Boom, 1.4, 0.6, true)
		end
	end

	-- 2) ضربة أرضية: يقفز وينزل بقوة
	ABILITIES.Slam = function(P)
		local cfg = P.cfg
		playAnim(P.char, "Slam")
		task.wait(0.28)
		if not alive(P) then return end
		sound(P.root, SND.Roar, 1.2, 0.5, true)
		launch(P.char, Vector3.new(P.aim.X * 28, cfg.LeapPower, P.aim.Z * 28), 0.4)
		task.wait(0.9)
		if not alive(P) then return end

		local dn = launch(P.char, Vector3.new(P.aim.X * 12, -150, P.aim.Z * 12), 2.5)
		local t0 = os.clock()
		repeat
			task.wait()
		until not alive(P) or onGround(P.char, P.hum, P.root) or os.clock() - t0 > 2.5
		if dn then dn:Destroy() end
		if not alive(P) then return end

		playAnim(P.char, "SlamImpact")
		local pos = feetPos(P.root, P.hum)
		fx("SlamImpact", pos, cfg.Radius)
		shakeAt(pos, 6, 0.9, 220)
		sound(P.root, SND.Boom, 2, 0.5, true)
		for _, t in ipairs(getTargets(P.char, pos, cfg.Radius)) do
			hit(t, cfg.Damage)
			if t.root then
				launch(t.model, flatDir(pos, t.root.Position) * cfg.Knockback + Vector3.new(0, 60, 0), 0.3)
			end
		end
		task.wait(0.9)
	end

	-- 3) اندفاع وحشي
	ABILITIES.Charge = function(P)
		local cfg = P.cfg
		playAnim(P.char, "Charge")
		task.wait(0.3)
		if not alive(P) then return end
		sound(P.root, SND.Roar, 1.4, 0.5, true)
		fx("Ring", feetPos(P.root, P.hum), FIRE, 22, 0.4)

		local torso = P.char:FindFirstChild("UpperTorso")
		local trail = torso and emitter(torso, FIRE_TEX, FIRE, BLOOD, 7, 0, 3, 150, 0.6)

		local hitSet = {}
		launch(P.char, P.aim * cfg.Speed, cfg.Duration, true)
		local t0 = os.clock()
		while os.clock() - t0 < cfg.Duration and alive(P) do
			for _, t in ipairs(getTargets(P.char, P.root.Position + P.aim * 6, cfg.Width)) do
				if not hitSet[t.model] then
					hitSet[t.model] = true
					hit(t, cfg.Damage)
					stun(t.humanoid, 0.8)
					if t.root then
						launch(t.model, P.aim * cfg.Knockback + Vector3.new(0, 45, 0), 0.3)
						shakeAt(t.root.Position, 3, 0.3, 100)
					end
				end
			end
			fx("Dust", feetPos(P.root, P.hum))
			task.wait(0.07)
		end
		if trail then
			trail.Enabled = false
			Debris:AddItem(trail, 2)
		end
		task.wait(0.4)
	end

	-- 4) الزئير: موجة صوتية تدفع وتشل
	ABILITIES.Roar = function(P)
		local cfg = P.cfg
		playAnim(P.char, "Roar")
		task.wait(0.55)
		if not alive(P) then return end
		local pos = P.root.Position
		sound(P.root, SND.Roar, 2.5, 0.35, true)
		sound(P.root, SND.Boom, 1.5, 0.35, true)
		fx("RoarWave", pos, cfg.Radius)
		shakeAt(pos, 5, 1.3, cfg.Radius * 3)
		for _, t in ipairs(getTargets(P.char, pos, cfg.Radius)) do
			hit(t, cfg.Damage)
			stun(t.humanoid, cfg.Stun)
			if t.root then
				launch(t.model, flatDir(pos, t.root.Position) * cfg.Knockback + Vector3.new(0, 35, 0), 0.35)
			end
			local plr = Players:GetPlayerFromCharacter(t.model)
			if plr then remote:FireClient(plr, "Flash", Color3.fromRGB(120, 0, 0), 0.9, 0.55) end
		end
		task.wait(1.1)
	end

	-- 5) نفس الجحيم: قناة نار مستمرة
	ABILITIES.Breath = function(P)
		local cfg = P.cfg
		local head = P.char:FindFirstChild("Head")
		if not head then return end
		playAnim(P.char, "Breath")
		task.wait(0.5)
		if not alive(P) then return end

		local sc = P.sc
		local att = Instance.new("Attachment")
		att.Position = Vector3.new(0, -head.Size.Y * 0.25, -head.Size.Z * 0.5)
		att.Parent = head
		local e1 = emitter(att, FIRE_TEX, FIRE, BLOOD, 1.5 * sc, 7 * sc, 70, 350, 0.8, 8)
		local e2 = emitter(att, FIRE_TEX, Color3.fromRGB(255, 240, 160), FIRE, 1 * sc, 4 * sc, 80, 250, 0.5, 5)
		local e3 = emitter(att, SMOKE_TEX, Color3.fromRGB(60, 20, 10), Color3.fromRGB(20, 20, 20), 3 * sc, 10 * sc, 50, 60, 1.2, 12)
		e3.LightEmission = 0.2
		for _, e in ipairs({ e1, e2, e3 }) do e.EmissionDirection = Enum.NormalId.Front end
		local light = Instance.new("PointLight")
		light.Color = FIRE
		light.Range = 40
		light.Brightness = 5
		light.Parent = head

		local oldWalk = P.hum.WalkSpeed
		P.hum.WalkSpeed = oldWalk * 0.4
		sound(P.root, SND.Roar, 1.6, 0.4, true)

		local t0 = os.clock()
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { P.char }
		while os.clock() - t0 < cfg.Duration and alive(P) do
			task.wait(0.12)
			local origin = P.root.Position
			local dir = P.root.CFrame.LookVector
			local box = CFrame.lookAt(origin + dir * (cfg.Range / 2), origin + dir * cfg.Range)
			local seen = {}
			for _, part in ipairs(Workspace:GetPartBoundsInBox(box, Vector3.new(cfg.Width, cfg.Width, cfg.Range), params)) do
				local model = part:FindFirstAncestorOfClass("Model")
				local h = model and model:FindFirstChildOfClass("Humanoid")
				if h and h.Health > 0 and not seen[model] and canHit(model) then
					seen[model] = true
					h:TakeDamage(cfg.DamagePerSecond * 0.12)
				end
			end
			shakeAt(origin + dir * 10, 0.6, 0.15, 80)
		end

		for _, e in ipairs({ e1, e2, e3 }) do e.Enabled = false end
		light:Destroy()
		Debris:AddItem(att, 2)
		if P.hum.Parent and P.hum.Health > 0 then
			P.hum.WalkSpeed = oldWalk
		end
		playAnim(P.char, "")
		task.wait(0.3)
	end

	-- 6) وابل النيازك (الأولتميت)
	ABILITIES.Meteors = function(P)
		local cfg = P.cfg
		playAnim(P.char, "Meteor")
		task.wait(0.9)
		if not alive(P) then return end
		sound(P.root, SND.Roar, 2, 0.3, true)
		local center = P.root.Position + P.aim * cfg.Distance

		for i = 1, cfg.Count do
			task.delay((i - 1) * 0.2, function()
				local ang = math.random() * math.pi * 2
				local r = math.sqrt(math.random()) * cfg.Area
				local flat = center + Vector3.new(math.cos(ang) * r, 0, math.sin(ang) * r)
				local g = groundAt(flat)
				fx("Tele", g, cfg.Radius, cfg.FallTime)
				fx("Meteor", g + Vector3.new(40, 160, 25), g, cfg.FallTime, cfg.Radius)
				task.delay(cfg.FallTime, function()
					shakeAt(g, 3, 0.5, 150)
					for _, t in ipairs(getTargets(P.char, g, cfg.Radius)) do
						t.humanoid:TakeDamage(cfg.Damage)
						if t.root then
							launch(t.model, flatDir(g, t.root.Position) * 60 + Vector3.new(0, 60, 0), 0.3)
						end
					end
				end)
			end)
		end
		task.wait(cfg.Count * 0.2 + 0.9)
	end

	--==================== استقبال الأوامر ====================
	remote.OnServerEvent:Connect(function(player, kind, a, b)
		if kind == "Toggle" then
			local st = getState(player)
			if st.transforming then return end
			task.spawn(function()
				if st.form then untransform(player) else transform(player, false) end
			end)
			return
		end
		if kind ~= "Ability" or typeof(a) ~= "string" then return end

		local fn, cfg = ABILITIES[a], CONFIG.Abilities[a]
		if not fn or not cfg or cfg.Enabled == false then return end

		local st = getState(player)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not (st.form and not st.transforming and hum and root) or hum.Health <= 0 or st.busy then return end

		local now = os.clock()
		if st.cd[a] and now - st.cd[a] < cfg.Cooldown - 0.05 then return end
		st.cd[a] = now
		remote:FireClient(player, "Cooldown", a, cfg.Cooldown)

		local aim = root.CFrame.LookVector * Vector3.new(1, 0, 1)
		if typeof(b) == "Vector3" and b.Magnitude > 0.1 then
			aim = b * Vector3.new(1, 0, 1)
		end
		aim = aim.Magnitude > 0.05 and aim.Unit or Vector3.new(0, 0, -1)

		local P = { player = player, char = char, hum = hum, root = root, aim = aim, cfg = cfg, st = st, sc = char:GetScale() }
		task.spawn(function()
			if a ~= "Claw" then st.busy = true end
			local success, err = pcall(fn, P)
			if not success then warn("[Monster] " .. a .. ": " .. tostring(err)) end
			st.busy = false
		end)
	end)

	--==================== اللاعبين ====================
	local function onPlayer(player)
		local function onChar(char)
			local st = getState(player)
			st.form, st.transforming, st.busy, st.ctx = false, false, false, nil
			st.combo = 0
			remote:FireClient(player, "State", false)
			if not CONFIG.TransformOnSpawn then return end
			task.spawn(function()
				local t0 = os.clock()
				while not player:HasAppearanceLoaded() and os.clock() - t0 < 6 do
					task.wait(0.1)
				end
				if player.Character == char then
					char:WaitForChild("HumanoidRootPart", 5)
					transform(player, false)
				end
			end)
		end
		player.CharacterAdded:Connect(onChar)
		if player.Character then onChar(player.Character) end
	end

	Players.PlayerAdded:Connect(onPlayer)
	for _, p in ipairs(Players:GetPlayers()) do
		task.spawn(onPlayer, p)
	end
	Players.PlayerRemoving:Connect(function(p) states[p] = nil end)
end

--[[ ============================================================
	🎮  العميل (أنميشن + مؤثرات + أزرار)
============================================================ ]]
local function client()
	local player = Players.LocalPlayer
	local remote = ReplicatedStorage:WaitForChild(REMOTE_NAME)
	local FXH = {}

	local fxFolder = Instance.new("Folder")
	fxFolder.Name = "MonsterFX"
	fxFolder.Parent = Workspace

	local function fxPart(shape, size, color, material, transparency)
		local p = Instance.new("Part")
		p.Shape = shape or Enum.PartType.Block
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Size = size
		p.Color = color
		p.Material = material or Enum.Material.Neon
		p.Transparency = transparency or 0
		p.Parent = fxFolder
		return p
	end

	local function tween(inst, t, props, style, dir)
		TweenService:Create(inst, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props):Play()
	end

	--==================== مؤثرات ====================
	FXH.Ring = function(pos, color, radius, t, inward)
		local p = fxPart(Enum.PartType.Cylinder, Vector3.new(0.7, 2, 2), color, Enum.Material.Neon, inward and 0.6 or 0.1)
		p.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
		if inward then
			p.Size = Vector3.new(0.7, radius * 2, radius * 2)
			tween(p, t, { Size = Vector3.new(0.7, 1, 1), Transparency = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		else
			tween(p, t, { Size = Vector3.new(0.7, radius * 2, radius * 2), Transparency = 1 })
		end
		Debris:AddItem(p, t + 0.1)
	end

	FXH.Blast = function(pos, color, radius, t)
		local p = fxPart(Enum.PartType.Ball, Vector3.new(2, 2, 2), color, Enum.Material.Neon, 0.3)
		p.Position = pos
		tween(p, t, { Size = Vector3.new(radius * 2, radius * 2, radius * 2), Transparency = 1 })
		Debris:AddItem(p, t + 0.1)
	end

	FXH.Cracks = function(pos, radius, count, color)
		for i = 1, count do
			local ang = (i / count) * math.pi * 2 + math.random() * 0.3
			local dir = Vector3.new(math.cos(ang), 0, math.sin(ang))
			local len = radius * (0.6 + math.random() * 0.5)
			local a = pos + dir * len * 0.5 + Vector3.new(0, 0.25, 0)
			local b = pos + dir * len + Vector3.new(0, 0.25, 0)
			local seg = fxPart(Enum.PartType.Block, Vector3.new(1.2, 0.25, len), color, Enum.Material.Neon, 0)
			seg.CFrame = CFrame.lookAt(a, b)
			task.delay(1.2, function()
				if seg.Parent then
					tween(seg, 1.2, { Transparency = 1, Size = Vector3.new(0.2, 0.25, len) })
				end
			end)
			Debris:AddItem(seg, 2.6)
		end
	end

	FXH.Rocks = function(pos, count, power)
		for _ = 1, count do
			local s = 1 + math.random() * 3
			local r = Instance.new("Part")
			r.Size = Vector3.new(s, s * 0.8, s)
			r.Material = Enum.Material.Basalt
			r.Color = Color3.fromRGB(60, 48, 48)
			r.CanTouch = false
			r.CanQuery = false
			r.Position = pos + Vector3.new((math.random() - 0.5) * 10, 2, (math.random() - 0.5) * 10)
			r.CFrame = r.CFrame * CFrame.Angles(math.random() * 3, math.random() * 3, math.random() * 3)
			r.Parent = fxFolder
			r:ApplyImpulse(Vector3.new((math.random() - 0.5) * power, power * (0.6 + math.random() * 0.6), (math.random() - 0.5) * power) * r.AssemblyMass)
			Debris:AddItem(r, 3.5)
		end
	end

	local TEX = { fire = FIRE_TEX, smoke = SMOKE_TEX, spark = SPARK_TEX }
	FXH.Burst = function(pos, kind, color, count, speed, size, life)
		local p = fxPart(Enum.PartType.Ball, Vector3.new(1, 1, 1), color, Enum.Material.SmoothPlastic, 1)
		p.Position = pos
		local e = Instance.new("ParticleEmitter")
		e.Enabled = false
		e.Texture = TEX[kind] or SMOKE_TEX
		e.Color = ColorSequence.new(color, Color3.new(color.R * 0.3, color.G * 0.3, color.B * 0.3))
		e.LightEmission = (kind == "smoke") and 0 or 1
		e.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, size),
			NumberSequenceKeypoint.new(1, size * (kind == "smoke" and 2.2 or 0.2)),
		})
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(life * 0.6, life)
		e.Speed = NumberRange.new(speed * 0.4, speed)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Rotation = NumberRange.new(0, 360)
		e.Drag = 2
		e.Parent = p
		e:Emit(count)
		Debris:AddItem(p, life + 0.6)
	end

	FXH.Lightning = function(a, b, color, thick)
		local pts = { a }
		local n = 7
		local dir = b - a
		for i = 1, n - 1 do
			local jitter = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * (dir.Magnitude * 0.18)
			table.insert(pts, a + dir * (i / n) + jitter)
		end
		table.insert(pts, b)
		for i = 1, #pts - 1 do
			local p1, p2 = pts[i], pts[i + 1]
			local d = (p2 - p1).Magnitude
			if d > 0.05 then
				local seg = fxPart(Enum.PartType.Block, Vector3.new(thick, thick, d), color, Enum.Material.Neon, 0)
				seg.CFrame = CFrame.lookAt(p1:Lerp(p2, 0.5), p2)
				Debris:AddItem(seg, 0.12)
			end
		end
	end

	local function feetOf(char)
		local root = char:FindFirstChild("HumanoidRootPart")
		local hum = char:FindFirstChildOfClass("Humanoid")
		if not (root and hum) then return nil end
		return root.Position - Vector3.new(0, hum.HipHeight + root.Size.Y / 2 - 0.3, 0)
	end

	FXH.Energy = function(char, dur, power)
		task.spawn(function()
			local t0 = os.clock()
			local lastRing = 0
			while os.clock() - t0 < dur do
				local root = char:FindFirstChild("HumanoidRootPart")
				if not root then return end
				local sc = char:GetScale()
				for _ = 1, power * 2 do
					local ang = math.random() * math.pi * 2
					local r = (8 + math.random() * 10) * sc
					local from = root.Position + Vector3.new(math.cos(ang) * r, math.random() * 10 * sc - 2, math.sin(ang) * r)
					local to = root.Position + Vector3.new((math.random() - 0.5) * 2 * sc, (math.random() - 0.5) * 4 * sc, (math.random() - 0.5) * 2 * sc)
					FXH.Lightning(from, to, (math.random() < 0.5) and EYE or FIRE, 0.25 * sc)
				end
				if os.clock() - lastRing > 0.45 then
					lastRing = os.clock()
					local f = feetOf(char)
					if f then FXH.Ring(f, EYE, 16 * sc, 0.5, true) end
				end
				task.wait(0.07)
			end
		end)
	end

	FXH.TransformBurst = function(pos, sc)
		FXH.Blast(pos + Vector3.new(0, 8, 0), WHITE, 45, 0.5)
		FXH.Blast(pos + Vector3.new(0, 8, 0), BLOOD, 70, 0.9)
		FXH.Ring(pos, FIRE, 80, 0.9)
		FXH.Ring(pos, EYE, 55, 0.6)
		FXH.Ring(pos, WHITE, 110, 1.1)
		FXH.Cracks(pos, 55, 16, FIRE)
		FXH.Rocks(pos, 26, 75)
		FXH.Burst(pos, "smoke", Color3.fromRGB(90, 70, 60), 80, 70, 20, 2.5)
		FXH.Burst(pos, "fire", FIRE, 60, 60, 12, 1.4)
		FXH.Burst(pos, "spark", FIRE, 80, 90, 3, 2)
		local pillar = fxPart(Enum.PartType.Block, Vector3.new(7, 400, 7), EYE, Enum.Material.Neon, 0.1)
		pillar.Position = pos + Vector3.new(0, 200, 0)
		tween(pillar, 1.4, { Transparency = 1, Size = Vector3.new(1, 400, 1) })
		Debris:AddItem(pillar, 1.6)
	end

	FXH.SlamImpact = function(pos, radius)
		FXH.Ring(pos, FIRE, radius * 1.4, 0.7)
		FXH.Ring(pos, EYE, radius, 0.45)
		FXH.Blast(pos + Vector3.new(0, 3, 0), FIRE, radius * 0.5, 0.4)
		FXH.Cracks(pos, radius * 0.9, 12, FIRE)
		FXH.Rocks(pos, 16, 60)
		FXH.Burst(pos, "smoke", Color3.fromRGB(90, 70, 60), 40, 50, 14, 1.8)
		FXH.Burst(pos, "fire", FIRE, 30, 40, 8, 1)
	end

	FXH.RoarWave = function(pos, radius)
		FXH.Blast(pos, BLOOD, radius, 0.7)
		for i = 0, 2 do
			task.delay(i * 0.12, function()
				FXH.Ring(pos - Vector3.new(0, 2 + i, 0), (i == 1) and FIRE or EYE, radius * (1 - i * 0.12), 0.7)
			end)
		end
		FXH.Burst(pos, "smoke", Color3.fromRGB(80, 30, 30), 50, 60, 16, 2)
	end

	FXH.Dust = function(pos)
		FXH.Burst(pos, "smoke", Color3.fromRGB(110, 90, 80), 5, 14, 6, 1)
	end

	FXH.Hit = function(pos)
		FXH.Burst(pos, "spark", Color3.fromRGB(255, 200, 100), 14, 40, 1.6, 0.6)
		FXH.Blast(pos, WHITE, 5, 0.2)
	end

	FXH.Revert = function(pos)
		FXH.Ring(pos, BLOOD, 25, 0.6)
		FXH.Burst(pos, "smoke", Color3.fromRGB(60, 30, 30), 40, 30, 12, 1.6)
	end

	FXH.Slash = function(origin, dir, variant, sc)
		local base = CFrame.lookAt(origin + dir * (6 * sc), origin + dir * 40)
		local roll = (variant == 1) and 35 or ((variant == 2) and -35 or 0)
		local len = (variant == 3 and 12 or 8) * sc
		for k = -1, 1 do
			local p = fxPart(Enum.PartType.Block, Vector3.new(0.45 * sc, len, 0.2), (variant == 3) and FIRE or EYE, Enum.Material.Neon, 0.05)
			local cf = base * CFrame.Angles(0, 0, math.rad(roll)) * CFrame.new(k * 1.8 * sc, 0, 0)
			p.CFrame = cf
			tween(p, 0.3, {
				CFrame = cf * CFrame.new(0, 0, -5 * sc),
				Size = Vector3.new(0.15 * sc, len * 1.3, 0.2),
				Transparency = 1,
			})
			Debris:AddItem(p, 0.4)
		end
		if variant == 3 then
			FXH.Burst(origin + dir * (8 * sc), "fire", FIRE, 20, 30, 5, 0.8)
		end
	end

	FXH.Tele = function(pos, radius, t)
		local p = fxPart(Enum.PartType.Cylinder, Vector3.new(0.3, radius * 2, radius * 2), EYE, Enum.Material.Neon, 0.65)
		p.CFrame = CFrame.new(pos + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90))
		local inner = fxPart(Enum.PartType.Cylinder, Vector3.new(0.4, 1, 1), FIRE, Enum.Material.Neon, 0.35)
		inner.CFrame = p.CFrame
		tween(inner, t, { Size = Vector3.new(0.4, radius * 2, radius * 2) }, Enum.EasingStyle.Linear)
		Debris:AddItem(p, t + 0.1)
		Debris:AddItem(inner, t + 0.1)
	end

	FXH.Meteor = function(from, to, t, radius)
		local ball = fxPart(Enum.PartType.Ball, Vector3.new(12, 12, 12), FIRE, Enum.Material.Neon, 0)
		ball.Position = from
		local fire = Instance.new("Fire")
		fire.Size = 25
		fire.Heat = 10
		fire.Parent = ball
		local smoke = Instance.new("ParticleEmitter")
		smoke.Texture = SMOKE_TEX
		smoke.Color = ColorSequence.new(Color3.fromRGB(70, 30, 20), Color3.fromRGB(15, 15, 15))
		smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 9), NumberSequenceKeypoint.new(1, 20) })
		smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		smoke.Lifetime = NumberRange.new(0.8, 1.2)
		smoke.Speed = NumberRange.new(0, 2)
		smoke.Rate = 90
		smoke.Parent = ball
		tween(ball, t, { Position = to }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		Debris:AddItem(ball, t + 0.05)
		task.delay(t, function()
			FXH.Blast(to + Vector3.new(0, 4, 0), FIRE, radius, 0.5)
			FXH.Ring(to, EYE, radius * 1.3, 0.5)
			FXH.Cracks(to, radius * 0.9, 8, FIRE)
			FXH.Rocks(to, 8, 50)
			FXH.Burst(to, "fire", FIRE, 40, 50, 9, 1.2)
			FXH.Burst(to, "smoke", Color3.fromRGB(70, 50, 45), 30, 40, 14, 2)
		end)
	end

	--==================== هز الكاميرا ====================
	local shakes = {}
	RunService:BindToRenderStep("MonsterShake", Enum.RenderPriority.Camera.Value + 1, function()
		local cam = Workspace.CurrentCamera
		if not cam or #shakes == 0 then return end
		local now = os.clock()
		local total = 0
		for i = #shakes, 1, -1 do
			local s = shakes[i]
			local age = now - s.t0
			if age >= s.dur then
				table.remove(shakes, i)
			else
				local f = 1 - age / s.dur
				local fall = 1
				if s.pos then
					fall = math.clamp(1 - (cam.CFrame.Position - s.pos).Magnitude / s.radius, 0, 1)
				end
				total += s.mag * f * f * fall
			end
		end
		if total > 0.001 then
			cam.CFrame = cam.CFrame
				* CFrame.new((math.random() - 0.5) * total, (math.random() - 0.5) * total, 0)
				* CFrame.Angles(0, 0, (math.random() - 0.5) * total * 0.02)
		end
	end)

	--==================== شاشة / سينمائي ====================
	local overlay = Instance.new("ScreenGui")
	overlay.Name = "MonsterOverlay"
	overlay.IgnoreGuiInset = true
	overlay.ResetOnSpawn = false
	overlay.DisplayOrder = 100
	overlay.Parent = player:WaitForChild("PlayerGui")

	local function flash(color, dur, strength)
		local f = Instance.new("Frame")
		f.Size = UDim2.fromScale(1, 1)
		f.BackgroundColor3 = color
		f.BorderSizePixel = 0
		f.BackgroundTransparency = 1 - strength
		f.Parent = overlay
		tween(f, dur, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		Debris:AddItem(f, dur + 0.1)
	end

	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "MonsterCC"
	cc.Parent = Lighting
	local blur = Instance.new("BlurEffect")
	blur.Name = "MonsterBlur"
	blur.Size = 0
	blur.Parent = Lighting

	local hud = Instance.new("ScreenGui")
	hud.Name = "MonsterHUD"
	hud.ResetOnSpawn = false
	hud.Enabled = false
	hud.Parent = player:WaitForChild("PlayerGui")

	local formActive = false
	local inCinema = false
	local baseFOV = 70

	local function setHud()
		hud.Enabled = formActive and not inCinema
	end

	local function cine(phase, a)
		local cam = Workspace.CurrentCamera
		if phase == "Start" then
			inCinema = true
			setHud()
			if not CONFIG.ScreenEffects then return end
			baseFOV = cam.FieldOfView
			tween(cc, a, { Saturation = -0.5, Contrast = 0.15, TintColor = Color3.fromRGB(255, 190, 190) })
			tween(blur, a, { Size = 6 })
			tween(cam, a, { FieldOfView = baseFOV - 12 })
		elseif phase == "Rise" then
			if not CONFIG.ScreenEffects then return end
			tween(cc, a, { Saturation = -0.7, Contrast = 0.25, TintColor = Color3.fromRGB(255, 120, 120) })
			tween(blur, a, { Size = 12 })
			tween(cam, a, { FieldOfView = baseFOV + 8 })
		elseif phase == "Burst" then
			if not CONFIG.ScreenEffects then return end
			flash(WHITE, 1.1, 1)
			blur.Size = 28
			cam.FieldOfView = baseFOV + 35
			cc.Saturation = 0.2
			cc.Contrast = 0.3
			cc.TintColor = Color3.fromRGB(255, 220, 220)
			tween(blur, 1.4, { Size = 0 })
			tween(cam, 1.4, { FieldOfView = baseFOV })
			tween(cc, 2.5, { Saturation = 0, Contrast = 0, TintColor = WHITE })
		elseif phase == "End" then
			inCinema = false
			setHud()
			if not CONFIG.ScreenEffects then return end
			tween(cc, 0.6, { Saturation = 0, Contrast = 0, TintColor = WHITE })
			tween(blur, 0.6, { Size = 0 })
			tween(cam, 0.6, { FieldOfView = baseFOV })
		end
	end

	--==================== الأنميشن البرمجي ====================
	local I = CFrame.identity
	local function R(x, y, z)
		return CFrame.Angles(math.rad(x or 0), math.rad(y or 0), math.rad(z or 0))
	end
	-- يطبق نفس الحركة على اليمين واليسار (مع عكس المحاور)
	local function sym(p, base, x, y, z)
		p["Right" .. base] = R(x, y, z)
		p["Left" .. base] = R(x, -(y or 0), -(z or 0))
	end
	local function crouch(p, a)
		local d = 2 * (1 - math.cos(math.rad(a)))
		sym(p, "Hip", a, 0, 0)
		sym(p, "Knee", -2 * a, 0, 0)
		sym(p, "Ankle", a, 0, 0)
		p.Root = CFrame.new(0, -d, 0) * (p.Root or I)
	end
	local function K(t, f)
		local p = {}
		if f then f(p) end
		return { t = t, p = p }
	end

	local ANIMS = {}

	local function claw(s)
		local A = (s == 1) and "Right" or "Left"
		local O = (s == 1) and "Left" or "Right"
		return {
			len = 0.55,
			keys = {
				K(0),
				K(0.13, function(p)
					p.Waist = R(-8, -s * 35, 0)
					p.Root = R(-4, -s * 10, 0)
					p[A .. "Shoulder"] = R(-55, 0, s * 70)
					p[A .. "Elbow"] = R(60, 0, 0)
					p[O .. "Shoulder"] = R(30, 0, -s * 20)
					crouch(p, 14)
				end),
				K(0.27, function(p)
					p.Waist = R(-18, s * 45, 0)
					p.Root = R(-12, s * 18, 0)
					p[A .. "Shoulder"] = R(100, 0, -s * 25)
					p[A .. "Elbow"] = R(15, 0, 0)
					p[O .. "Shoulder"] = R(-30, 0, -s * 40)
					crouch(p, 22)
				end),
				K(0.55),
			},
		}
	end
	ANIMS.Claw1 = claw(1)
	ANIMS.Claw2 = claw(-1)

	local function poseSmash(p)
		p.Waist = R(-40, 0, 0)
		p.Root = R(-25, 0, 0)
		sym(p, "Shoulder", 35, 0, 10)
		sym(p, "Elbow", 10)
		crouch(p, 35)
	end
	ANIMS.Claw3 = {
		len = 1.0,
		keys = {
			K(0),
			K(0.22, function(p)
				p.Waist = R(18, 0, 0)
				p.Root = R(8, 0, 0)
				p.Neck = R(20, 0, 0)
				sym(p, "Shoulder", 175, 0, 15)
				sym(p, "Elbow", 25)
			end),
			K(0.38, poseSmash),
			K(0.65, poseSmash),
			K(1.0),
		},
	}

	local function poseSlamCrouch(p)
		crouch(p, 55)
		p.Waist = R(-25, 0, 0)
		p.Neck = R(15, 0, 0)
		sym(p, "Shoulder", -40, 0, 25)
		sym(p, "Elbow", 20)
	end
	local function poseSlamAir(p)
		p.Waist = R(20, 0, 0)
		p.Neck = R(35, 0, 0)
		sym(p, "Shoulder", 175, 0, 20)
		sym(p, "Elbow", 15)
		sym(p, "Hip", 35)
		sym(p, "Knee", -70)
		sym(p, "Ankle", 20)
	end
	local function poseSlamDive(p)
		p.Waist = R(-35, 0, 0)
		p.Neck = R(-5, 0, 0)
		sym(p, "Shoulder", 60, 0, 10)
		sym(p, "Elbow", 10)
		sym(p, "Hip", 40)
		sym(p, "Knee", -50)
	end
	ANIMS.Slam = {
		len = 1.7,
		keys = { K(0), K(0.25, poseSlamCrouch), K(0.5, poseSlamAir), K(1.0, poseSlamAir), K(1.2, poseSlamDive), K(1.65, poseSlamDive) },
	}

	local function poseImpact(p)
		p.Root = R(-30, 0, 0)
		crouch(p, 50)
		p.Waist = R(-45, 0, 0)
		sym(p, "Shoulder", 25, 0, 15)
	end
	ANIMS.SlamImpact = { len = 1.0, keys = { K(0), K(0.12, poseImpact), K(0.5, poseImpact), K(1.0) } }

	local function poseChargeWind(p)
		p.Waist = R(15, 0, 0)
		sym(p, "Shoulder", -60, 0, 20)
		sym(p, "Elbow", 30)
		crouch(p, 15)
	end
	local function poseChargeGo(p)
		p.Root = R(-38, 0, 0)
		p.Waist = R(-20, 0, 0)
		p.Neck = R(35, 0, 0)
		sym(p, "Shoulder", -75, 0, 15)
		sym(p, "Elbow", 40)
	end
	ANIMS.Charge = { len = 1.2, keys = { K(0), K(0.15, poseChargeWind), K(0.3, poseChargeGo), K(0.9, poseChargeGo), K(1.2) } }

	local function poseInhale(p)
		p.Waist = R(20, 0, 0)
		p.Neck = R(35, 0, 0)
		sym(p, "Shoulder", -10, 0, 55)
		sym(p, "Elbow", 30)
		crouch(p, 15)
	end
	local function poseRoar(p)
		p.Waist = R(30, 0, 0)
		p.Neck = R(45, 0, 0)
		p.Root = R(8, 0, 0)
		sym(p, "Shoulder", 0, 0, 85)
		sym(p, "Elbow", 15)
	end
	ANIMS.Roar = {
		len = 1.7,
		keys = { K(0), K(0.3, poseInhale), K(0.55, poseRoar), K(1.3, poseRoar), K(1.7) },
		shake = { from = 0.55, to = 1.3, amp = 3, freq = 38, joints = { "Waist", "Neck", "RightShoulder", "LeftShoulder" } },
	}

	local function poseBreathBack(p)
		p.Waist = R(25, 0, 0)
		p.Neck = R(45, 0, 0)
		p.Root = R(6, 0, 0)
		sym(p, "Shoulder", 10, 0, 35)
		sym(p, "Elbow", 20)
	end
	local function poseBreathThrust(p)
		p.Root = R(-10, 0, 0)
		crouch(p, 12)
		p.Waist = R(-18, 0, 0)
		p.Neck = R(-8, 0, 0)
		sym(p, "Shoulder", 15, 0, 30)
		sym(p, "Elbow", 20)
	end
	ANIMS.Breath = {
		len = 6,
		keys = { K(0), K(0.28, poseBreathBack), K(0.5, poseBreathThrust), K(5.5, poseBreathThrust), K(6.0) },
		shake = { from = 0.5, to = 5.5, amp = 1.5, freq = 30, joints = { "Waist", "Neck" } },
	}

	local function poseMeteorRaise(p)
		p.Waist = R(25, 0, 0)
		p.Neck = R(40, 0, 0)
		sym(p, "Shoulder", 175, 0, 25)
		sym(p, "Elbow", 10)
		crouch(p, 10)
	end
	local function poseMeteorSmash(p)
		p.Root = R(-20, 0, 0)
		crouch(p, 30)
		p.Waist = R(-35, 0, 0)
		sym(p, "Shoulder", 40, 0, 10)
		sym(p, "Elbow", 10)
	end
	ANIMS.Meteor = {
		len = 2.7,
		keys = { K(0), K(0.5, poseMeteorRaise), K(1.5, poseMeteorRaise), K(1.7, poseMeteorSmash), K(2.2, poseMeteorSmash), K(2.7) },
		shake = { from = 0.5, to = 1.5, amp = 2, freq = 28, joints = { "RightShoulder", "LeftShoulder" } },
	}

	local function poseTA(p)
		crouch(p, 45)
		p.Waist = R(-35, 0, 0)
		p.Neck = R(20, 0, 0)
		sym(p, "Shoulder", 55, 0, -10)
		sym(p, "Elbow", 95)
	end
	local function poseTAdeep(p)
		crouch(p, 60)
		p.Waist = R(-45, 0, 0)
		p.Neck = R(20, 0, 0)
		sym(p, "Shoulder", 55, 0, -10)
		sym(p, "Elbow", 95)
	end
	ANIMS.TransformA = {
		len = 2.5,
		keys = { K(0), K(0.35, poseTA), K(1.7, poseTAdeep), K(2.5, poseTAdeep) },
		shake = { from = 0.1, to = 2.5, amp = 6, freq = 35, joints = { "Waist", "Neck", "RightShoulder", "LeftShoulder", "RightHip", "LeftHip" } },
	}
	ANIMS.TransformRise = {
		len = 3.0,
		keys = {
			K(0, poseTAdeep),
			K(1.0, function(p)
				crouch(p, 25)
				p.Waist = R(-5, 0, 0)
				p.Neck = R(25, 0, 0)
				sym(p, "Shoulder", 20, 0, 50)
				sym(p, "Elbow", 40)
			end),
			K(1.9, function(p)
				crouch(p, 5)
				p.Waist = R(30, 0, 0)
				p.Neck = R(45, 0, 0)
				sym(p, "Shoulder", -5, 0, 80)
				sym(p, "Elbow", 20)
			end),
			K(2.9, function(p)
				crouch(p, 5)
				p.Waist = R(30, 0, 0)
				p.Neck = R(45, 0, 0)
				sym(p, "Shoulder", -5, 0, 80)
				sym(p, "Elbow", 20)
			end),
		},
		shake = { from = 0, to = 1.9, amp = 4, freq = 30, joints = { "Waist", "Neck", "RightShoulder", "LeftShoulder" } },
	}

	-- وقفة الوحش الدائمة (منحني + أذرع للخارج + تنفس)
	local function stance(t)
		local p = {}
		local b = math.sin(t * 2)
		p.Waist = R(-10 + b * 1.5, 0, 0)
		p.Neck = R(12 - b, 0, 0)
		sym(p, "Shoulder", 8, 0, 14 + b * 1.5)
		sym(p, "Elbow", 20 + b * 2)
		return p
	end

	local function samplePose(anim, t)
		local keys = anim.keys
		if t <= keys[1].t then return keys[1].p end
		for i = 1, #keys - 1 do
			local a, b = keys[i], keys[i + 1]
			if t >= a.t and t <= b.t then
				local f = (t - a.t) / (b.t - a.t)
				f = f * f * (3 - 2 * f)
				local out = {}
				for j, cf in pairs(a.p) do
					out[j] = cf:Lerp(b.p[j] or I, f)
				end
				for j, cf in pairs(b.p) do
					if not a.p[j] then out[j] = I:Lerp(cf, f) end
				end
				return out
			end
		end
		return nil
	end

	local JOINTS = {}
	for _, n in ipairs({
		"Root", "Waist", "Neck",
		"RightShoulder", "RightElbow", "RightWrist", "LeftShoulder", "LeftElbow", "LeftWrist",
		"RightHip", "RightKnee", "RightAnkle", "LeftHip", "LeftKnee", "LeftAnkle",
	}) do
		JOINTS[n] = true
	end

	local charData = setmetatable({}, { __mode = "k" })
	local function getData(char)
		local d = charData[char]
		if not d then
			d = { joints = {}, rec = {} }
			charData[char] = d
		end
		if not d.joints.Root then
			for _, m in ipairs(char:GetDescendants()) do
				if m:IsA("Motor6D") and JOINTS[m.Name] then d.joints[m.Name] = m end
			end
		end
		return d
	end

	local function processChar(char, active)
		local d = getData(char)
		local sc = char:GetScale()
		local now = Workspace:GetServerTimeNow()
		local offsets = {}

		if active then
			if char:GetAttribute("MForm") then
				offsets = stance(now)
			end
			local name = char:GetAttribute("MAnim")
			local start = char:GetAttribute("MAnimT")
			local anim = name and name ~= "" and ANIMS[name]
			if anim and start then
				local t = now - start
				if t >= 0 and t <= anim.len then
					local pose = samplePose(anim, t)
					if pose then
						for j, cf in pairs(pose) do
							offsets[j] = (offsets[j] or I) * cf
						end
					end
					local sh = anim.shake
					if sh and t >= sh.from and t <= sh.to then
						for i, j in ipairs(sh.joints) do
							local n = i * 1.7
							local s = R(
								math.sin(t * sh.freq + n) * sh.amp,
								math.cos(t * sh.freq * 1.3 + n) * sh.amp,
								math.sin(t * sh.freq * 0.7 + n) * sh.amp
							)
							offsets[j] = (offsets[j] or I) * s
						end
					end
				end
			end
		end

		for jn, m in pairs(d.joints) do
			if m.Parent then
				local off = offsets[jn]
				local rec = d.rec[jn]
				local cur = m.Transform
				local base = (rec and cur == rec.written) and rec.base or cur
				if off then
					local pos = off.Position
					if pos.Magnitude > 0 then
						off = CFrame.new(pos * sc) * off.Rotation
					end
					local new = base * off
					m.Transform = new
					d.rec[jn] = { base = base, written = new }
				elseif rec then
					if cur == rec.written then m.Transform = rec.base end
					d.rec[jn] = nil
				end
			end
		end
		return next(d.rec) ~= nil
	end

	local function stepAnims()
		local tagged = {}
		for _, char in ipairs(CollectionService:GetTagged(TAG)) do
			tagged[char] = true
			processChar(char, true)
		end
		for char in pairs(charData) do
			if not tagged[char] then
				local pending = processChar(char, false)
				if not pending then charData[char] = nil end
			end
		end
	end

	local warned = false
	local function safeStep()
		local ok, err = pcall(stepAnims)
		if not ok and not warned then
			warned = true
			warn("[Monster] anim error: " .. tostring(err))
		end
	end
	RunService.RenderStepped:Connect(safeStep)
	RunService.Stepped:Connect(safeStep)

	--==================== أزرار القدرات ====================
	local readyAt, cdTotal = {}, {}

	local function aimDir()
		local cam = Workspace.CurrentCamera
		local look = cam.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude < 0.05 then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root then
				flat = root.CFrame.LookVector * Vector3.new(1, 0, 1)
			else
				flat = Vector3.new(0, 0, -1)
			end
		end
		return flat.Unit
	end

	local function useAbility(id)
		if not formActive or inCinema then return end
		if (readyAt[id] or 0) > os.clock() then return end
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not root then return end
		local aim = aimDir()
		root.CFrame = CFrame.lookAt(root.Position, root.Position + aim)
		remote:FireServer("Ability", id, aim)
	end

	local function keyLabel(key)
		if key == "MouseButton1" then return "LMB" end
		if key == "MouseButton2" then return "RMB" end
		return key
	end

	local uiScale = Instance.new("UIScale")
	uiScale.Scale = UserInputService.TouchEnabled and 0.85 or 1
	uiScale.Parent = hud

	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -14)
	bar.Size = UDim2.fromOffset(0, 72)
	bar.AutomaticSize = Enum.AutomaticSize.X
	bar.BackgroundTransparency = 1
	bar.Parent = hud
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 8)
	layout.Parent = bar

	local buttons = {}
	local bindings = {}
	for _, id in ipairs(ORDER) do
		local cfg = CONFIG.Abilities[id]
		if cfg and cfg.Enabled ~= false then
			local b = Instance.new("TextButton")
			b.Size = UDim2.fromOffset(72, 72)
			b.BackgroundColor3 = Color3.fromRGB(28, 10, 12)
			b.Text = ""
			b.ClipsDescendants = true
			b.Parent = bar
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 10)
			corner.Parent = b
			local stroke = Instance.new("UIStroke")
			stroke.Color = Color3.fromRGB(220, 40, 30)
			stroke.Thickness = 2
			stroke.Parent = b

			local nameL = Instance.new("TextLabel")
			nameL.BackgroundTransparency = 1
			nameL.Size = UDim2.new(1, 0, 0, 20)
			nameL.Position = UDim2.new(0, 0, 1, -22)
			nameL.Font = Enum.Font.GothamBold
			nameL.TextSize = 12
			nameL.TextColor3 = Color3.fromRGB(255, 190, 120)
			nameL.Text = cfg.Name or id
			nameL.Parent = b

			local keyL = Instance.new("TextLabel")
			keyL.BackgroundTransparency = 1
			keyL.Size = UDim2.new(1, 0, 0, 34)
			keyL.Position = UDim2.new(0, 0, 0, 6)
			keyL.Font = Enum.Font.GothamBlack
			keyL.TextSize = 22
			keyL.TextColor3 = WHITE
			keyL.Text = keyLabel(cfg.Key or "")
			keyL.Parent = b

			local cover = Instance.new("Frame")
			cover.AnchorPoint = Vector2.new(0, 1)
			cover.Position = UDim2.new(0, 0, 1, 0)
			cover.Size = UDim2.new(1, 0, 0, 0)
			cover.BackgroundColor3 = Color3.new(0, 0, 0)
			cover.BackgroundTransparency = 0.35
			cover.BorderSizePixel = 0
			cover.ZIndex = 2
			cover.Parent = b

			local cdL = Instance.new("TextLabel")
			cdL.BackgroundTransparency = 1
			cdL.Size = UDim2.fromScale(1, 1)
			cdL.Font = Enum.Font.GothamBlack
			cdL.TextSize = 24
			cdL.TextColor3 = WHITE
			cdL.Text = ""
			cdL.ZIndex = 3
			cdL.Parent = b

			b.Activated:Connect(function() useAbility(id) end)
			buttons[id] = { cover = cover, cd = cdL }

			local key = cfg.Key
			if key == "MouseButton1" then
				bindings[id] = { mouse = Enum.UserInputType.MouseButton1 }
			elseif key == "MouseButton2" then
				bindings[id] = { mouse = Enum.UserInputType.MouseButton2 }
			elseif key then
				local okk, kc = pcall(function() return Enum.KeyCode[key] end)
				if okk and kc then bindings[id] = { key = kc } end
			end
		end
	end

	local toggleKey
	if CONFIG.ToggleKey then
		local okk, kc = pcall(function() return Enum.KeyCode[CONFIG.ToggleKey] end)
		if okk then toggleKey = kc end
	end

	local holdClaw = false
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then return end
		for id, bd in pairs(bindings) do
			if (bd.mouse and input.UserInputType == bd.mouse) or (bd.key and input.KeyCode == bd.key) then
				useAbility(id)
				if id == "Claw" then holdClaw = true end
			end
		end
		if toggleKey and input.KeyCode == toggleKey then
			remote:FireServer("Toggle")
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local bd = bindings.Claw
		if bd and ((bd.mouse and input.UserInputType == bd.mouse) or (bd.key and input.KeyCode == bd.key)) then
			holdClaw = false
		end
	end)

	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		for id, b in pairs(buttons) do
			local rem = (readyAt[id] or 0) - now
			if rem > 0 then
				local tot = math.max(cdTotal[id] or 1, 0.01)
				b.cover.Size = UDim2.new(1, 0, math.clamp(rem / tot, 0, 1), 0)
				b.cd.Text = rem >= 1 and tostring(math.ceil(rem)) or string.format("%.1f", rem)
			else
				b.cover.Size = UDim2.new(1, 0, 0, 0)
				b.cd.Text = ""
			end
		end
		if holdClaw then useAbility("Claw") end
	end)

	--==================== أوامر من السيرفر ====================
	remote.OnClientEvent:Connect(function(kind, a, b, c, d, e)
		if kind == "FX" then
			local fn = FXH[a]
			if fn then
				local ok, err = pcall(fn, b, c, d, e)
				if not ok then warn("[Monster] FX " .. tostring(a) .. ": " .. tostring(err)) end
			end
		elseif kind == "Shake" then
			-- a = pos أو false ، b = شدة ، c = مدة ، d = نصف قطر
			table.insert(shakes, { pos = a or nil, mag = b, dur = math.max(c, 0.05), radius = math.max(d or 1, 1), t0 = os.clock() })
		elseif kind == "Flash" then
			flash(a, b, c)
		elseif kind == "Cooldown" then
			readyAt[a] = os.clock() + b
			cdTotal[a] = b
		elseif kind == "State" then
			formActive = a
			if not a then holdClaw = false end
			setHud()
		elseif kind == "Cine" then
			cine(a, b)
		end
	end)
end

--==================== تشغيل ====================
if IS_SERVER then
	server()
else
	client()
end
