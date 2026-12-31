local Fluent = loadstring(game:HttpGet("https://github.com/dawid-scripts/Fluent/releases/latest/download/main.lua"))()

local Window = Fluent:CreateWindow({
    Title = "My Scripts Hub",
    SubTitle = "by senaya123123(Niko)",
    TabWidth = 160,
    Size = UDim2.fromOffset(580, 460),
    Acrylic = true, -- Эффект размытия фона
    Theme = "Dark",
    MinimizeKey = Enum.KeyCode.K -- Кнопка сворачивания меню
})

-- Создаем вкладку (если её еще нет)
local Tabs = {
    Main = Window:AddTab({ Title = "Home", Icon = "home" })
}

-- Добавляем кнопку активации
Tabs.Main:AddButton({
    Title = "Blood System",
    Description = "Запускает основной функционал",
    Callback = function()
-- language: Luau, file: BloodSystem.lua
-- Multiplayer perf: static pools freeze, drop budget, sound throttle, cam distance

local TS = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local CoreGui = game:GetService("CoreGui")
local ContentProvider = game:GetService("ContentProvider")
local LocalPlayer = Players.LocalPlayer

local workspace = workspace
local Vector3_new, Vector3_zero = Vector3.new, Vector3.zero
local CFrame_new, CFrame_lookAt, CFrame_Angles = CFrame.new, CFrame.lookAt, CFrame.Angles
local UDim2_new = UDim2.new
local Color3_new, Color3_fromRGB = Color3.new, Color3.fromRGB
local math_clamp, math_floor, math_random = math.clamp, math.floor, math.random
local math_rad, math_sin, math_cos = math.rad, math.sin, math.cos
local math_log10, math_min, math_max, math_pi = math.log10, math.min, math.max, math.pi
local os_clock = os.clock
local task_delay, task_spawn, task_wait = task.delay, task.spawn, task.wait
local table_insert, table_remove = table.insert, table.remove

local tweenInfoIn = TweenInfo.new(0.14, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
local tweenInfoOut = TweenInfo.new(2.8, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
local tweenSecado = TweenInfo.new(22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local tweenPoolGrow = TweenInfo.new(4, Enum.EasingStyle.Sine)
local tweenBodyPool = TweenInfo.new(2.4, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
local tweenPoolGrow2 = TweenInfo.new(6, Enum.EasingStyle.Sine)
local tweenScreenFlash = TweenInfo.new(0.45, Enum.EasingStyle.Quad)
local tweenVignette = TweenInfo.new(0.85, Enum.EasingStyle.Quad)
local tweenSoundFade = TweenInfo.new(1.3, Enum.EasingStyle.Linear)

local bloodDecals = {
	"rbxassetid://9893638760", "rbxassetid://9893615086", "rbxassetid://9893636391",
	"rbxassetid://241641289", "rbxassetid://241641323", "rbxassetid://241641348",
}
local splatSounds = {
	"rbxassetid://105425307471344", "rbxassetid://105425307471344",
	"rbxassetid://105425307471344", "rbxassetid://105425307471344",
}
local deathSoundId = "rbxassetid://131946209631632"
local deathSplatSoundId = "rbxassetid://124606578932734"

task.spawn(function()
	local batch = {}
	for i = 1, #bloodDecals do batch[#batch + 1] = bloodDecals[i] end
	for i = 1, #splatSounds do batch[#batch + 1] = splatSounds[i] end
	if deathSoundId ~= "" then batch[#batch + 1] = deathSoundId end
	if deathSplatSoundId ~= "" then batch[#batch + 1] = deathSplatSoundId end
	pcall(function() ContentProvider:PreloadAsync(batch) end)
end)

local bloodSettings = {
	Duration = 45,
	MaxDecals = 450,
	UnlimitedDecals = false,
	ProximityRange = 40,
	Enabled = true,
	Intensity = 1.0,
	ScreenFX = true,
	Footsteps = true,
	Mist = true,
	Dripping = true,
	Arterial = true,
	SoundVolume = 0.55,
	PoolGrowth = true,
	ColorVariation = true,
	WindInfluence = 0.15,
	MaxActiveDrops = 80,
}

-- perf constants (не убирают фичи, только бюджет)
local PERF = {
	DropBudget = 40,          -- капель за 1 Heartbeat
	SoundMinInterval = 0.08,  -- мин. интервал splat-звука
	MaxSoundsPerSec = 12,
	CamCull = 120,            -- дальше камеры — упрощённая физика
	AttachCheckEvery = 0.12,  -- как часто трогаем static attach
}

local bloodService = {}
local Pool = table.create(128)
local ActiveDrops = {}
local ActiveDecalsTrack = {}
local ActiveDecalsSet = {}
local AttachedDecals = {} -- part → {HitPart, RelativeCFrame, Moving, NextCheck}
local ActivePools = {}
local DrippingCharacters = {}
local MAX_POOL_SIZE = 700

local newPartsFolder = workspace:FindFirstChild("BloodParticles") or Instance.new("Folder")
newPartsFolder.Name = "BloodParticles"
newPartsFolder.Parent = workspace

local freshBlood = Color3_fromRGB(140, 8, 8)
local midBlood = Color3_fromRGB(95, 12, 12)
local dryBlood = Color3_fromRGB(55, 18, 18)
local COLOR_WHITE = Color3_new(1, 1, 1)
local COLOR_GRAY85 = Color3_fromRGB(85, 85, 85)
local COLOR_GRAY90 = Color3_fromRGB(90, 90, 90)
local COLOR_GRAY80 = Color3_fromRGB(80, 80, 80)

local excludeList = { newPartsFolder }
local sharedRayParams = RaycastParams.new()
sharedRayParams.FilterType = Enum.RaycastFilterType.Exclude
sharedRayParams.FilterDescendantsInstances = excludeList
sharedRayParams.IgnoreWater = true
sharedRayParams.RespectCanCollide = true

local function rebuildExclude()
	table.clear(excludeList)
	excludeList[1] = newPartsFolder
	local n = 1
	for _, plyr in ipairs(Players:GetPlayers()) do
		local ch = plyr.Character
		if ch then n += 1; excludeList[n] = ch end
	end
	sharedRayParams.FilterDescendantsInstances = excludeList
end
rebuildExclude()
Players.PlayerAdded:Connect(function(plr)
	plr.CharacterAdded:Connect(rebuildExclude)
	plr.CharacterRemoving:Connect(rebuildExclude)
end)
Players.PlayerRemoving:Connect(rebuildExclude)
LocalPlayer.CharacterAdded:Connect(rebuildExclude)
LocalPlayer.CharacterRemoving:Connect(rebuildExclude)

local function isWaterSurface(hitPart)
	if not hitPart or not hitPart:IsA("BasePart") then return false end
	if hitPart.Material == Enum.Material.Water then return true end
	return CollectionService:HasTag(hitPart, "Water")
end

local function clearAllBlood()
	for part in pairs(ActiveDrops) do
		if part.Parent then part:Destroy() end
	end
	table.clear(ActiveDrops)
	for i = 1, #ActiveDecalsTrack do
		local p = ActiveDecalsTrack[i]
		if p and p.Parent then p:Destroy() end
	end
	table.clear(ActiveDecalsTrack)
	table.clear(ActiveDecalsSet)
	table.clear(AttachedDecals)
	table.clear(ActivePools)
	table.clear(DrippingCharacters)
	table.clear(Pool)
	newPartsFolder:ClearAllChildren()
end

-- Screen
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "BloodScreenFX"
screenGui.ResetOnSpawn = false
pcall(function()
	if syn and syn.protect_gui then syn.protect_gui(screenGui); screenGui.Parent = CoreGui
	elseif gethui then screenGui.Parent = gethui()
	else screenGui.Parent = CoreGui end
end)
if not screenGui.Parent and LocalPlayer then
	local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 5)
	if pg then screenGui.Parent = pg end
end

local damageOverlay = Instance.new("Frame")
damageOverlay.Size = UDim2_new(1, 0, 1, 0)
damageOverlay.BackgroundColor3 = Color3_fromRGB(90, 0, 0)
damageOverlay.BackgroundTransparency = 1
damageOverlay.BorderSizePixel = 0
damageOverlay.ZIndex = 5
damageOverlay.Parent = screenGui

local vignette = Instance.new("ImageLabel")
vignette.Size = UDim2_new(1, 0, 1, 0)
vignette.BackgroundTransparency = 1
vignette.Image = "rbxassetid://514175317"
vignette.ImageColor3 = Color3_fromRGB(130, 0, 0)
vignette.ImageTransparency = 1
vignette.ZIndex = 6
vignette.Parent = screenGui

local function flashScreenDamage(damageAmount)
	if not bloodSettings.Enabled or not bloodSettings.ScreenFX then return end
	local intensity = math_clamp(damageAmount / 40, 0.18, 0.75)
	damageOverlay.BackgroundTransparency = 1 - intensity
	vignette.ImageTransparency = 1 - intensity * 0.85
	TS:Create(damageOverlay, tweenScreenFlash, { BackgroundTransparency = 1 }):Play()
	TS:Create(vignette, tweenVignette, { ImageTransparency = 1 }):Play()
end

local function triggerScreenBloodSplatter()
	if not bloodSettings.Enabled or not bloodSettings.ScreenFX or #bloodDecals == 0 then return end
	local dur = bloodSettings.Duration
	for _ = 1, math_random(3, 6) do
		local splatter = Instance.new("ImageLabel")
		splatter.Size = UDim2_new(0, math_random(70, 200), 0, math_random(70, 200))
		splatter.Position = UDim2_new(math_random(5, 95) / 100, 0, math_random(5, 95) / 100, 0)
		splatter.BackgroundTransparency = 1
		splatter.Image = bloodDecals[math_random(1, #bloodDecals)]
		splatter.ImageColor3 = Color3_fromRGB(180 + math_random(-20, 20), 10, 10)
		splatter.ImageTransparency = math_random(15, 40) / 100
		splatter.Rotation = math_random(0, 360)
		splatter.ZIndex = 7
		splatter.Parent = screenGui
		TS:Create(splatter, TweenInfo.new(dur * 0.35, Enum.EasingStyle.Sine), {
			Position = splatter.Position + UDim2_new(0, math_random(-8, 8), 0, math_random(20, 50)),
		}):Play()
		task_delay(dur * 0.4, function()
			if splatter.Parent then
				local tw = TS:Create(splatter, TweenInfo.new(dur * 0.55, Enum.EasingStyle.Linear), { ImageTransparency = 1 })
				tw:Play()
				tw.Completed:Connect(function() splatter:Destroy() end)
			end
		end)
	end
end

-- Pool + cache
local partDecal = setmetatable({}, { __mode = "k" })
local partBgui = setmetatable({}, { __mode = "k" })
local partImg = setmetatable({}, { __mode = "k" })

local function createPart()
	local p = Instance.new("Part")
	p.Name = "BloodDropPart"
	p.Shape = Enum.PartType.Block
	p.Size = Vector3_new(0.12, 0.12, 0.12)
	p.Transparency = 1
	p.CanCollide = false
	p.Massless = true
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = false
	p.CastShadow = false

	local decal = Instance.new("Decal")
	decal.Name = "Splatter"
	decal.Face = Enum.NormalId.Top
	decal.Transparency = 1
	decal.Parent = p

	local bgui = Instance.new("BillboardGui")
	bgui.Name = "FlyingImage"
	bgui.Size = UDim2_new(1.8, 0, 1.8, 0)
	bgui.AlwaysOnTop = false
	bgui.LightInfluence = 0.25
	bgui.Enabled = false
	bgui.Parent = p

	local img = Instance.new("ImageLabel")
	img.Name = "Img"
	img.Size = UDim2_new(1, 0, 1, 0)
	img.BackgroundTransparency = 1
	img.Parent = bgui

	partDecal[p], partBgui[p], partImg[p] = decal, bgui, img
	return p
end

local function GetPart()
	local n = #Pool
	if n > 0 then
		local p = Pool[n]
		Pool[n] = nil
		if p and not p.Parent then
			if not partDecal[p] then
				partDecal[p] = p:FindFirstChild("Splatter")
				partBgui[p] = p:FindFirstChild("FlyingImage")
				partImg[p] = partBgui[p] and partBgui[p]:FindFirstChild("Img")
			end
			return p
		end
	end
	return createPart()
end

local function ReturnPart(part)
	if not part or not part:IsA("Part") then return end
	ActiveDrops[part] = nil
	AttachedDecals[part] = nil
	ActivePools[part] = nil
	if ActiveDecalsSet[part] then
		ActiveDecalsSet[part] = nil
		for i = 1, #ActiveDecalsTrack do
			if ActiveDecalsTrack[i] == part then
				table_remove(ActiveDecalsTrack, i)
				break
			end
		end
	end
	part.Anchored = false
	part.Transparency = 1
	part.CanCollide = false
	part.Parent = nil
	part.Size = Vector3_new(0.12, 0.12, 0.12)
	part.AssemblyLinearVelocity = Vector3_zero
	part.AssemblyAngularVelocity = Vector3_zero
	local decal = partDecal[part]
	if decal then decal.Transparency = 1; decal.Color3 = COLOR_WHITE end
	local bgui = partBgui[part]
	if bgui then bgui.Enabled = false end
	if #Pool < MAX_POOL_SIZE then
		Pool[#Pool + 1] = part
	else
		partDecal[part], partBgui[part], partImg[part] = nil, nil, nil
		part:Destroy()
	end
end

local function RegisterNewDecal(part)
	if ActiveDecalsSet[part] then return end
	ActiveDecalsSet[part] = true
	ActiveDecalsTrack[#ActiveDecalsTrack + 1] = part
	if not bloodSettings.UnlimitedDecals and #ActiveDecalsTrack > bloodSettings.MaxDecals then
		local oldest = table_remove(ActiveDecalsTrack, 1)
		if oldest then
			ActiveDecalsSet[oldest] = nil
			if oldest.Parent then
				local nm = oldest.Name
				if nm == "BloodDropPart" or nm == "BloodPool" then ReturnPart(oldest)
				else oldest:Destroy() end
			end
		end
	end
end

-- sound throttle
local lastSoundT = 0
local soundsThisSec = 0
local soundSecStamp = 0

local function playSplatSound(position, volMult)
	if not bloodSettings.Enabled or #splatSounds == 0 then return end
	local now = os_clock()
	if now - soundSecStamp >= 1 then
		soundSecStamp = now
		soundsThisSec = 0
	end
	if soundsThisSec >= PERF.MaxSoundsPerSec then return end
	if now - lastSoundT < PERF.SoundMinInterval then return end
	lastSoundT = now
	soundsThisSec += 1

	local soundPart = Instance.new("Part")
	soundPart.Size = Vector3_new(0.1, 0.1, 0.1)
	soundPart.Position = position
	soundPart.Anchored = true
	soundPart.Transparency = 1
	soundPart.CanCollide = false
	soundPart.Parent = workspace
	local sound = Instance.new("Sound")
	sound.SoundId = splatSounds[math_random(1, #splatSounds)]
	sound.Volume = bloodSettings.SoundVolume * (volMult or 1)
	sound.RollOffMaxDistance = 45
	sound.Parent = soundPart
	sound:Play()
	Debris:AddItem(soundPart, 1.6)
end

local mistColor = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3_fromRGB(70, 4, 4)),
	ColorSequenceKeypoint.new(1, Color3_fromRGB(35, 2, 2)),
})
local mistTrans = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.25),
	NumberSequenceKeypoint.new(0.6, 0.7),
	NumberSequenceKeypoint.new(1, 1),
})

local function createBloodMist(position, scaleMultiplier)
	if not bloodSettings.Enabled or not bloodSettings.Mist then return end
	-- skip far mist (GPU)
	local cam = workspace.CurrentCamera
	if cam and (cam.CFrame.Position - position).Magnitude > PERF.CamCull then return end
	scaleMultiplier = scaleMultiplier or 1
	local mistPart = Instance.new("Part")
	mistPart.Size = Vector3_new(0.1, 0.1, 0.1)
	mistPart.Position = position
	mistPart.Anchored = true
	mistPart.Transparency = 1
	mistPart.CanCollide = false
	mistPart.Parent = newPartsFolder
	local pe = Instance.new("ParticleEmitter")
	pe.Color = mistColor
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.8 * scaleMultiplier),
		NumberSequenceKeypoint.new(0.4, 2.2 * scaleMultiplier),
		NumberSequenceKeypoint.new(1, 4.0 * scaleMultiplier),
	})
	pe.Texture = "rbxassetid://243664672"
	pe.Transparency = mistTrans
	pe.Lifetime = NumberRange.new(0.35, 0.7)
	pe.Rate = 0
	pe.Speed = NumberRange.new(1.5, 5 * scaleMultiplier)
	pe.SpreadAngle = Vector2.new(160, 160)
	pe.Drag = 2
	pe.Parent = mistPart
	pe:Emit(math_floor(10 * scaleMultiplier * bloodSettings.Intensity))
	Debris:AddItem(mistPart, 1.2)
end

local function hitPartIsMoving(hitPart)
	if not hitPart or not hitPart:IsA("BasePart") then return false end
	if hitPart.Anchored then return false end
	local v = hitPart.AssemblyLinearVelocity
	local w = hitPart.AssemblyAngularVelocity
	return v.Magnitude > 0.05 or w.Magnitude > 0.05
end

-- Heartbeat: budgeted drops + static attach freeze
local dropCursor = nil
local DOWN_RAY = Vector3_new(0, -1, 0)

RunService.Heartbeat:Connect(function(dt)
	local cam = workspace.CurrentCamera
	local camPos = cam and cam.CFrame.Position
	local now = os_clock()

	local windVec
	local wi = bloodSettings.WindInfluence
	if wi > 0 then
		local s = wi * 0.4 * dt * 60
		windVec = Vector3_new(math_sin(now * 0.7) * s, 0, math_cos(now * 0.5) * s)
	end

	-- process limited drops per frame (round-robin)
	local budget = PERF.DropBudget
	local processed = 0
	local maxDrops = bloodSettings.MaxActiveDrops
	local count = 0

	-- first pass: count + hard cap
	for part, data in pairs(ActiveDrops) do
		count += 1
		if count > maxDrops then
			ReturnPart(part)
		end
	end

	for part, data in pairs(ActiveDrops) do
		if processed >= budget then break end
		processed += 1

		if not part.Parent then
			ActiveDrops[part] = nil
		else
			local pos = part.Position
			local far = camPos and (pos - camPos).Magnitude > PERF.CamCull

			if windVec and not far then
				part.AssemblyLinearVelocity += windVec
			end

			local displacement = pos - data.lastPos
			if displacement.Magnitude > 0.001 then
				local raycast = workspace:Raycast(data.lastPos, displacement, data.params)
				if raycast then
					data:Impact(raycast)
					ActiveDrops[part] = nil
				else
					data.lastPos = pos
				end
			end

			if ActiveDrops[part] and part.AssemblyLinearVelocity.Magnitude < 0.12 then
				local downRay = workspace:Raycast(pos, DOWN_RAY, data.params)
				if downRay then data:Impact(downRay)
				else ReturnPart(part) end
				ActiveDrops[part] = nil
			end
		end
	end

	-- Attached: static surfaces almost free
	for part, attachData in pairs(AttachedDecals) do
		local hitPart = attachData.HitPart
		if not hitPart or not hitPart.Parent or hitPart.Transparency >= 0.9 or not hitPart:IsA("BasePart") then
			local nm = part.Name
			if nm == "BloodDropPart" or nm == "BloodPool" then ReturnPart(part)
			else part:Destroy() end
			AttachedDecals[part] = nil
			ActivePools[part] = nil
		else
			-- only update moving hosts every frame; static on interval
			local moving = hitPartIsMoving(hitPart)
			attachData.Moving = moving
			if moving then
				part.CFrame = hitPart.CFrame * attachData.RelativeCFrame
			else
				local nc = attachData.NextCheck or 0
				if now >= nc then
					attachData.NextCheck = now + PERF.AttachCheckEvery
					-- rare re-snap (in case of streamed physics)
					part.CFrame = hitPart.CFrame * attachData.RelativeCFrame
				end
			end
		end
	end
end)

local FACES = {
	Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left,
	Enum.NormalId.Right, Enum.NormalId.Top, Enum.NormalId.Bottom,
}

local function applyBloodToCharacterModel(character, scaleMultiplier)
	if not bloodSettings.Enabled or #bloodDecals == 0 then return end
	scaleMultiplier = scaleMultiplier or 1
	local partsList = {}
	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("BasePart") and child.Transparency < 1 then
			local name = child.Name
			if name ~= "HumanoidRootPart" and name ~= "Handle" and not child:FindFirstChildOfClass("Accessory") then
				partsList[#partsList + 1] = child
			end
		end
	end
	if #partsList == 0 then return end
	local targetPart = partsList[math_random(1, #partsList)]
	local decalId = bloodDecals[math_random(1, #bloodDecals)]
	local count = math_clamp(math_floor(2 + scaleMultiplier * 2), 2, 6)
	local useVar = bloodSettings.ColorVariation
	local dur = bloodSettings.Duration
	for _ = 1, count do
		local decal = Instance.new("Decal")
		decal.Name = "CharacterBloodDecal"
		decal.Texture = decalId
		decal.Color3 = useVar and freshBlood or COLOR_WHITE
		decal.Face = FACES[math_random(1, 6)]
		decal.Parent = targetPart
		TS:Create(decal, tweenSecado, { Color3 = useVar and dryBlood or COLOR_GRAY90 }):Play()
		task_delay(dur, function()
			if decal.Parent then
				local tw = TS:Create(decal, tweenInfoOut, { Transparency = 1 })
				tw:Play()
				tw.Completed:Connect(function() decal:Destroy() end)
			end
		end)
	end
end

function bloodService.CreateBlood(anchorPart, parent, particles, hitDirection, damageScale, isArterial)
	if not bloodSettings.Enabled or not anchorPart or not anchorPart:IsA("BasePart") or #bloodDecals == 0 then return end

	-- cam cull: still spawn a bit less if far
	local cam = workspace.CurrentCamera
	local far = cam and (cam.CFrame.Position - anchorPart.Position).Magnitude > PERF.CamCull

	damageScale = (damageScale or 1) * bloodSettings.Intensity
	local finalParticles = math_clamp(math_floor(particles * damageScale), 3, isArterial and 55 or 40)
	if far then finalParticles = math_max(2, math_floor(finalParticles * 0.35)) end

	rebuildExclude()
	if parent and parent:IsA("Model") then
		excludeList[#excludeList + 1] = parent
		sharedRayParams.FilterDescendantsInstances = excludeList
	end

	local rng = Random.new()
	if not far then
		createBloodMist(anchorPart.Position, math_clamp(damageScale, 0.5, 2.2))
	end

	local useVar = bloodSettings.ColorVariation
	local poolGrowth = bloodSettings.PoolGrowth
	local duration = bloodSettings.Duration
	local anchorPos = anchorPart.Position
	local look = -anchorPart.CFrame.LookVector
	local nDecals = #bloodDecals

	for _ = 1, finalParticles do
		local baseDir
		if isArterial then
			baseDir = hitDirection or Vector3_new(rng:NextNumber(-0.4, 0.4), 1.2, rng:NextNumber(-0.4, 0.4))
		else
			baseDir = hitDirection or (look + Vector3_new(0, rng:NextNumber(0.15, 0.7), 0))
		end
		if baseDir.Magnitude < 0.01 then baseDir = Vector3_new(0, 1, 0) end

		local speed = (isArterial and rng:NextNumber(18, 42) or rng:NextNumber(9, 30)) * math_min(damageScale, 1.8)
		local spread = isArterial
			and Vector3_new(rng:NextNumber(-3, 3), rng:NextNumber(-1, 4), rng:NextNumber(-3, 3))
			or Vector3_new(rng:NextNumber(-7, 7), rng:NextNumber(-2, 9), rng:NextNumber(-7, 7))
		local velocity = baseDir.Unit * speed + spread

		local bloodDrop = GetPart()
		bloodDrop.Parent = newPartsFolder
		local startPos = anchorPos + Vector3_new(0, 0.12, 0)
		bloodDrop.CFrame = CFrame_new(startPos)
		bloodDrop.AssemblyLinearVelocity = velocity

		local tex = bloodDecals[rng:NextInteger(1, nDecals)]
		local decal = partDecal[bloodDrop]
		if decal then
			decal.Texture = tex
			decal.Color3 = useVar and freshBlood or COLOR_WHITE
		end
		local bgui = partBgui[bloodDrop]
		if bgui then
			-- far: no billboard (cheap)
			bgui.Enabled = not far
			local img = partImg[bloodDrop]
			if img then
				img.Image = tex
				img.ImageColor3 = useVar and Color3_fromRGB(200, 20, 20) or COLOR_WHITE
			end
		end

		ActiveDrops[bloodDrop] = {
			part = bloodDrop,
			lastPos = startPos,
			params = sharedRayParams,
			Impact = function(self, raycast)
				local part = self.part
				local hitPart = raycast.Instance
				if not part or not part.Parent then return end
				if not hitPart or not hitPart:IsA("BasePart") then ReturnPart(part) return end
				if hitPart.Transparency >= 0.9 and hitPart.Name ~= "HumanoidRootPart" then ReturnPart(part) return end

				playSplatSound(raycast.Position, isArterial and 1.3 or 1)
				local sizeX = rng:NextNumber(2.8, 9.0) * math_min(damageScale, 1.6)
				local sizeZ = rng:NextNumber(2.2, 7.5) * math_min(damageScale, 1.6)
				if isArterial then sizeX *= 1.25; sizeZ *= 1.15 end

				part.Anchored = true
				part.CanCollide = false
				part.Transparency = 1
				local bg = partBgui[part]
				if bg then bg.Enabled = false end
				local dc = partDecal[part]
				if dc then
					dc.Transparency = 0
					if useVar then dc.Color3 = freshBlood end
				end

				local nrm = raycast.Normal
				part.CFrame = CFrame_lookAt(raycast.Position + nrm * 0.006, raycast.Position + nrm + nrm)
					* CFrame_Angles(math_rad(-90), 0, 0)
					* CFrame_Angles(0, rng:NextNumber(0, math_pi * 2), 0)

				AttachedDecals[part] = {
					HitPart = hitPart,
					RelativeCFrame = hitPart.CFrame:Inverse() * part.CFrame,
					Moving = hitPartIsMoving(hitPart),
					NextCheck = os_clock() + PERF.AttachCheckEvery,
				}

				local lifeDuration = duration
				if isWaterSurface(hitPart) then lifeDuration = lifeDuration / 2.2 end
				ActivePools[part] = true

				TS:Create(part, tweenInfoIn, { Size = Vector3_new(sizeX, 0.035, sizeZ) }):Play()
				if dc then
					TS:Create(dc, tweenSecado, { Color3 = useVar and dryBlood or COLOR_GRAY85 }):Play()
				end
				RegisterNewDecal(part)

				if poolGrowth and sizeX > 4 then
					task_delay(1.5, function()
						if part.Parent then
							TS:Create(part, tweenPoolGrow, {
								Size = Vector3_new(sizeX * 1.35, 0.035, sizeZ * 1.35),
							}):Play()
						end
					end)
				end

				task_delay(lifeDuration, function()
					if not part.Parent then return end
					if dc then
						local tween = TS:Create(dc, tweenInfoOut, { Transparency = 1 })
						tween:Play()
						tween.Completed:Wait()
					end
					ReturnPart(part)
				end)
			end,
		}

		task_delay(isArterial and 3.2 or 2.4, function()
			if ActiveDrops[bloodDrop] then ReturnPart(bloodDrop) end
		end)
	end
end

function createBodyPool(char, healthScale)
	if not bloodSettings.Enabled or #bloodDecals == 0 then return end
	local root = char.PrimaryPart or char:FindFirstChild("HumanoidRootPart")
		or char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso")
	if not root then return end

	rebuildExclude()
	excludeList[#excludeList + 1] = char
	sharedRayParams.FilterDescendantsInstances = excludeList

	local raycast = workspace:Raycast(root.Position, Vector3_new(0, -7, 0), sharedRayParams)
	if not raycast then return end
	local hitPart = raycast.Instance
	if not hitPart or hitPart.Transparency >= 0.9 then return end

	local poolPart = Instance.new("Part")
	poolPart.Name = "BloodPool"
	poolPart.Size = Vector3_new(0.25, 0.035, 0.25)
	poolPart.Anchored = true
	poolPart.CanCollide = false
	poolPart.Massless = true
	poolPart.Transparency = 1
	local nrm = raycast.Normal
	poolPart.CFrame = CFrame_lookAt(raycast.Position + nrm * 0.006, raycast.Position + nrm + nrm)
		* CFrame_Angles(math_rad(-90), 0, 0)
	poolPart.Parent = newPartsFolder

	local decal = Instance.new("Decal")
	decal.Texture = bloodDecals[math_random(1, #bloodDecals)]
	decal.Face = Enum.NormalId.Top
	decal.Color3 = bloodSettings.ColorVariation and freshBlood or COLOR_WHITE
	decal.Parent = poolPart

	AttachedDecals[poolPart] = {
		HitPart = hitPart,
		RelativeCFrame = hitPart.CFrame:Inverse() * poolPart.CFrame,
		Moving = hitPartIsMoving(hitPart),
		NextCheck = os_clock() + PERF.AttachCheckEvery,
	}
	ActivePools[poolPart] = true

	local targetSize = math_random(11, 18) * healthScale * bloodSettings.Intensity
	TS:Create(poolPart, tweenBodyPool, { Size = Vector3_new(targetSize, 0.035, targetSize) }):Play()
	TS:Create(decal, tweenSecado, {
		Color3 = bloodSettings.ColorVariation and dryBlood or COLOR_GRAY80,
	}):Play()
	RegisterNewDecal(poolPart)

	local lifeDuration = bloodSettings.Duration
	if isWaterSurface(hitPart) then lifeDuration = lifeDuration / 2.2 end

	if bloodSettings.PoolGrowth then
		task_delay(3, function()
			if poolPart.Parent then
				TS:Create(poolPart, tweenPoolGrow2, {
					Size = Vector3_new(targetSize * 1.4, 0.035, targetSize * 1.4),
				}):Play()
			end
		end)
	end

	task_delay(lifeDuration, function()
		if poolPart.Parent then
			local tw = TS:Create(decal, tweenInfoOut, { Transparency = 1 })
			tw:Play()
			tw.Completed:Wait()
			poolPart:Destroy()
		end
	end)
end

local function startDripping(character, hum, intensity)
	if not bloodSettings.Dripping or DrippingCharacters[character] then return end
	DrippingCharacters[character] = true
	local duration = math_clamp(8 + intensity * 6, 8, 25)
	local endTime = os_clock() + duration
	local down = Vector3_new(0, -1, 0)
	task_spawn(function()
		while character.Parent and hum.Health > 0 and os_clock() < endTime and bloodSettings.Enabled do
			local parts = {}
			for _, p in ipairs(character:GetChildren()) do
				if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" and p.Transparency < 1 then
					parts[#parts + 1] = p
				end
			end
			if #parts > 0 then
				bloodService.CreateBlood(parts[math_random(1, #parts)], character, 2, down, 0.4 + intensity * 0.3)
			end
			task_wait(math_random(35, 70) / 100)
		end
		DrippingCharacters[character] = nil
	end)
end

local function initBleedingFootsteps(character, hum)
	local leftFoot = character:FindFirstChild("LeftFoot") or character:FindFirstChild("Left Leg")
	local rightFoot = character:FindFirstChild("RightFoot") or character:FindFirstChild("Right Leg")
	if not leftFoot or not rightFoot then return end
	local lastStepPos = leftFoot.Position
	local hasBloodyFeet = false
	local bloodFeetTimer = 0
	local downFoot = Vector3_new(0, -2.6, 0)

	task_spawn(function()
		while character.Parent and hum.Health > 0 do
			if bloodSettings.Enabled and bloodSettings.Footsteps then
				local isMoving = hum.MoveDirection.Magnitude > 0.1
				local lfPos, rfPos = leftFoot.Position, rightFoot.Position
				for poolPart in pairs(ActivePools) do
					if poolPart.Parent then
						local half = poolPart.Size.X * 0.55
						local pp = poolPart.Position
						if (lfPos - pp).Magnitude < half or (rfPos - pp).Magnitude < half then
							hasBloodyFeet = true
							bloodFeetTimer = 14
							if not leftFoot:FindFirstChild("BloodyShoe") and #bloodDecals > 0 then
								local dL = Instance.new("Decal")
								dL.Name = "BloodyShoe"
								dL.Texture = bloodDecals[math_random(1, #bloodDecals)]
								dL.Face = Enum.NormalId.Bottom
								dL.Color3 = midBlood
								dL.Parent = leftFoot
								Debris:AddItem(dL, 14)
							end
							if not rightFoot:FindFirstChild("BloodyShoe") and #bloodDecals > 0 then
								local dR = Instance.new("Decal")
								dR.Name = "BloodyShoe"
								dR.Texture = bloodDecals[math_random(1, #bloodDecals)]
								dR.Face = Enum.NormalId.Bottom
								dR.Color3 = midBlood
								dR.Parent = rightFoot
								Debris:AddItem(dR, 14)
							end
							break
						end
					end
				end
				if bloodFeetTimer > 0 then
					bloodFeetTimer -= 0.32
					if bloodFeetTimer <= 0 then
						hasBloodyFeet = false
						local a = leftFoot:FindFirstChild("BloodyShoe"); if a then a:Destroy() end
						local b = rightFoot:FindFirstChild("BloodyShoe"); if b then b:Destroy() end
					end
				end
				local isWounded = hum.Health < hum.MaxHealth * 0.4
				if (isWounded or hasBloodyFeet) and isMoving then
					local foot = math_random() > 0.5 and leftFoot or rightFoot
					if (foot.Position - lastStepPos).Magnitude > 2.9 then
						lastStepPos = foot.Position
						rebuildExclude()
						excludeList[#excludeList + 1] = character
						sharedRayParams.FilterDescendantsInstances = excludeList
						local ray = workspace:Raycast(foot.Position, downFoot, sharedRayParams)
						if ray and ray.Instance and ray.Instance.Transparency < 0.9 then
							local hitPart = ray.Instance
							if isWaterSurface(hitPart) then
								hasBloodyFeet = false
								bloodFeetTimer = 0
								local a = leftFoot:FindFirstChild("BloodyShoe"); if a then a:Destroy() end
								local b = rightFoot:FindFirstChild("BloodyShoe"); if b then b:Destroy() end
							else
								local stepPart = GetPart()
								stepPart.Parent = newPartsFolder
								stepPart.Anchored = true
								stepPart.Transparency = 1
								stepPart.Size = Vector3_new(0.9, 0.03, 0.9)
								local nrm = ray.Normal
								stepPart.CFrame = CFrame_lookAt(ray.Position + nrm * 0.005, ray.Position + nrm + nrm)
									* CFrame_Angles(math_rad(-90), 0, math_random(0, 360))
								AttachedDecals[stepPart] = {
									HitPart = hitPart,
									RelativeCFrame = hitPart.CFrame:Inverse() * stepPart.CFrame,
									Moving = hitPartIsMoving(hitPart),
									NextCheck = os_clock() + PERF.AttachCheckEvery,
								}
								local d = partDecal[stepPart]
								if d then
									d.Transparency = 0
									d.Texture = bloodDecals[math_random(1, #bloodDecals)]
									d.Color3 = midBlood
									TS:Create(d, tweenSecado, { Color3 = dryBlood }):Play()
								end
								RegisterNewDecal(stepPart)
								task_delay(bloodSettings.Duration * 0.45, function()
									if stepPart.Parent then
										local dd = partDecal[stepPart]
										if dd then
											local tw = TS:Create(dd, tweenInfoOut, { Transparency = 1 })
											tw:Play()
											tw.Completed:Wait()
										end
										ReturnPart(stepPart)
									end
								end)
							end
						end
					end
				end
			end
			task_wait(0.32)
		end
	end)
end

-- HUB (same as before — UI only, truncated identically in structure)
local function createSettingsHUB()
	local function makeBtn(parent, size, pos, bg, text)
		local b = Instance.new("TextButton")
		b.Size = size
		b.Position = pos or UDim2_new(0, 0, 0, 0)
		b.BackgroundColor3 = bg
		b.TextColor3 = Color3_fromRGB(255, 255, 255)
		b.Text = text
		b.Font = Enum.Font.SourceSansBold
		b.TextSize = 13
		b.Parent = parent
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)
		return b
	end
	local function makeHub(size, pos)
		local f = Instance.new("Frame")
		f.Size = size
		f.Position = pos
		f.BackgroundColor3 = Color3_fromRGB(12, 12, 12)
		f.BackgroundTransparency = 0.08
		f.Visible = false
		f.Parent = screenGui
		Instance.new("UICorner", f).CornerRadius = UDim.new(0, 8)
		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 4)
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = f
		return f
	end

	local timeCont = Instance.new("Frame")
	timeCont.Size = UDim2_new(0, 155, 0, 32)
	timeCont.Position = UDim2_new(0, 12, 0.5, -160)
	timeCont.BackgroundTransparency = 1
	timeCont.Parent = screenGui
	local timeBtn = makeBtn(timeCont, UDim2_new(1, -22, 1, 0), nil, Color3_fromRGB(90, 12, 12), "🩸 Время: 45с")
	local closeBtn = makeBtn(timeCont, UDim2_new(0, 20, 1, 0), UDim2_new(1, -20, 0, 0), Color3_fromRGB(150, 25, 25), "X")
	local timeHub = makeHub(UDim2_new(0, 165, 0, 280), UDim2_new(0, 175, 0.5, -170))
	local timeTitle = Instance.new("TextLabel")
	timeTitle.Size = UDim2_new(1, 0, 0, 26)
	timeTitle.BackgroundTransparency = 1
	timeTitle.Text = "Время жизни"
	timeTitle.TextColor3 = COLOR_WHITE
	timeTitle.Font = Enum.Font.SourceSansBold
	timeTitle.TextSize = 13
	timeTitle.Parent = timeHub
	local timeOptions = {
		{ text = "15 сек", time = 15, max = 180 }, { text = "30 сек", time = 30, max = 280 },
		{ text = "45 сек", time = 45, max = 380 }, { text = "1 мин", time = 60, max = 450 },
		{ text = "2 мин", time = 120, max = 550 }, { text = "3 мин", time = 180, max = 650 },
		{ text = "5 мин", time = 300, max = 800 }, { text = "10 мин", time = 600, max = 1000 },
	}
	local timeButtons = {}
	for i, opt in ipairs(timeOptions) do
		local btn = makeBtn(timeHub, UDim2_new(0.9, 0, 0, 26), nil, Color3_fromRGB(35, 35, 35), opt.text)
		btn.LayoutOrder = i
		btn.MouseButton1Click:Connect(function()
			bloodSettings.Duration = opt.time
			if not bloodSettings.UnlimitedDecals then bloodSettings.MaxDecals = opt.max end
			for _, bd in ipairs(timeButtons) do
				bd.button.BackgroundColor3 = bd.time == bloodSettings.Duration and Color3_fromRGB(150, 18, 18) or Color3_fromRGB(35, 35, 35)
			end
			timeBtn.Text = "🩸 Время: " .. (opt.time >= 60 and (opt.time / 60 .. "м") or (opt.time .. "с"))
		end)
		timeButtons[#timeButtons + 1] = { button = btn, time = opt.time }
	end
	timeBtn.MouseButton1Click:Connect(function() timeHub.Visible = not timeHub.Visible end)

	local limitCont = Instance.new("Frame")
	limitCont.Size = UDim2_new(0, 155, 0, 32)
	limitCont.Position = UDim2_new(0, 12, 0.5, -122)
	limitCont.BackgroundTransparency = 1
	limitCont.Parent = screenGui
	local limitBtn = makeBtn(limitCont, UDim2_new(1, 0, 1, 0), nil, Color3_fromRGB(25, 55, 95), "🎯 Лимит: 450")
	local limitHub = makeHub(UDim2_new(0, 165, 0, 240), UDim2_new(0, 175, 0.5, -130))
	local limitTitle = Instance.new("TextLabel")
	limitTitle.Size = UDim2_new(1, 0, 0, 26)
	limitTitle.BackgroundTransparency = 1
	limitTitle.Text = "Лимит декалей"
	limitTitle.TextColor3 = COLOR_WHITE
	limitTitle.Font = Enum.Font.SourceSansBold
	limitTitle.TextSize = 13
	limitTitle.Parent = limitHub
	local limitOptions = {
		{ text = "150", limit = 150, unlim = false }, { text = "300", limit = 300, unlim = false },
		{ text = "450", limit = 450, unlim = false }, { text = "700", limit = 700, unlim = false },
		{ text = "1200", limit = 1200, unlim = false }, { text = "🔥 БЕЗ ЛИМИТА", limit = 999999, unlim = true },
	}
	local limitButtons = {}
	for i, opt in ipairs(limitOptions) do
		local btn = makeBtn(limitHub, UDim2_new(0.9, 0, 0, 26), nil, Color3_fromRGB(35, 35, 35), opt.text)
		btn.LayoutOrder = i
		btn.MouseButton1Click:Connect(function()
			bloodSettings.UnlimitedDecals = opt.unlim
			bloodSettings.MaxDecals = opt.limit
			for _, bd in ipairs(limitButtons) do
				bd.button.BackgroundColor3 = bd.limit == bloodSettings.MaxDecals and Color3_fromRGB(20, 85, 130) or Color3_fromRGB(35, 35, 35)
			end
			limitBtn.Text = opt.unlim and "🎯 Лимит: ∞" or ("🎯 Лимит: " .. opt.limit)
		end)
		limitButtons[#limitButtons + 1] = { button = btn, limit = opt.limit }
	end
	limitBtn.MouseButton1Click:Connect(function() limitHub.Visible = not limitHub.Visible end)

	local intCont = Instance.new("Frame")
	intCont.Size = UDim2_new(0, 155, 0, 32)
	intCont.Position = UDim2_new(0, 12, 0.5, -84)
	intCont.BackgroundTransparency = 1
	intCont.Parent = screenGui
	local intBtn = makeBtn(intCont, UDim2_new(1, 0, 1, 0), nil, Color3_fromRGB(70, 30, 90), "⚡ Интенс: 1.0")
	local intHub = makeHub(UDim2_new(0, 165, 0, 200), UDim2_new(0, 175, 0.5, -100))
	local intTitle = Instance.new("TextLabel")
	intTitle.Size = UDim2_new(1, 0, 0, 26)
	intTitle.BackgroundTransparency = 1
	intTitle.Text = "Интенсивность"
	intTitle.TextColor3 = COLOR_WHITE
	intTitle.Font = Enum.Font.SourceSansBold
	intTitle.TextSize = 13
	intTitle.Parent = intHub
	local intOptions = {
		{ text = "0.5× Слабо", val = 0.5 }, { text = "0.75×", val = 0.75 },
		{ text = "1.0× Норма", val = 1.0 }, { text = "1.5× Сильно", val = 1.5 },
		{ text = "2.0× Кровавая баня", val = 2.0 },
	}
	local intButtons = {}
	for i, opt in ipairs(intOptions) do
		local btn = makeBtn(intHub, UDim2_new(0.9, 0, 0, 26), nil, Color3_fromRGB(35, 35, 35), opt.text)
		btn.LayoutOrder = i
		btn.MouseButton1Click:Connect(function()
			bloodSettings.Intensity = opt.val
			for _, bd in ipairs(intButtons) do
				bd.button.BackgroundColor3 = bd.val == bloodSettings.Intensity and Color3_fromRGB(100, 40, 130) or Color3_fromRGB(35, 35, 35)
			end
			intBtn.Text = "⚡ Интенс: " .. opt.val
		end)
		intButtons[#intButtons + 1] = { button = btn, val = opt.val }
	end
	intBtn.MouseButton1Click:Connect(function() intHub.Visible = not intHub.Visible end)

	local function makeToggle(yOffset, labelOn, labelOff, colorOn, colorOff, getState, setState)
		local cont = Instance.new("Frame")
		cont.Size = UDim2_new(0, 155, 0, 30)
		cont.Position = UDim2_new(0, 12, 0.5, yOffset)
		cont.BackgroundTransparency = 1
		cont.Parent = screenGui
		local btn = makeBtn(cont, UDim2_new(1, 0, 1, 0), nil, colorOn, labelOn)
		btn.MouseButton1Click:Connect(function()
			local ns = not getState()
			setState(ns)
			btn.BackgroundColor3 = ns and colorOn or colorOff
			btn.Text = ns and labelOn or labelOff
		end)
		return cont
	end

	local stateCont = makeToggle(-46, "🟢 Кровь: Вкл", "🔴 Кровь: Выкл", Color3_fromRGB(35, 110, 35), Color3_fromRGB(110, 35, 35),
		function() return bloodSettings.Enabled end, function(v) bloodSettings.Enabled = v; if not v then clearAllBlood() end end)
	local screenCont = makeToggle(-12, "📺 Экран FX: Вкл", "📺 Экран FX: Выкл", Color3_fromRGB(50, 70, 110), Color3_fromRGB(70, 40, 40),
		function() return bloodSettings.ScreenFX end, function(v) bloodSettings.ScreenFX = v end)
	local footCont = makeToggle(22, "👟 Следы: Вкл", "👟 Следы: Выкл", Color3_fromRGB(60, 80, 40), Color3_fromRGB(80, 40, 40),
		function() return bloodSettings.Footsteps end, function(v) bloodSettings.Footsteps = v end)
	local mistCont = makeToggle(56, "💨 Мист: Вкл", "💨 Мист: Выкл", Color3_fromRGB(70, 50, 90), Color3_fromRGB(80, 40, 40),
		function() return bloodSettings.Mist end, function(v) bloodSettings.Mist = v end)
	local dripCont = makeToggle(90, "💧 Капание: Вкл", "💧 Капание: Выкл", Color3_fromRGB(90, 40, 50), Color3_fromRGB(80, 40, 40),
		function() return bloodSettings.Dripping end, function(v) bloodSettings.Dripping = v end)
	local artCont = makeToggle(124, "🩸 Артерия: Вкл", "🩸 Артерия: Выкл", Color3_fromRGB(120, 25, 25), Color3_fromRGB(80, 40, 40),
		function() return bloodSettings.Arterial end, function(v) bloodSettings.Arterial = v end)

	local clearCont = Instance.new("Frame")
	clearCont.Size = UDim2_new(0, 155, 0, 30)
	clearCont.Position = UDim2_new(0, 12, 0.5, 158)
	clearCont.BackgroundTransparency = 1
	clearCont.Parent = screenGui
	makeBtn(clearCont, UDim2_new(1, 0, 1, 0), nil, Color3_fromRGB(95, 55, 15), "🧹 Очистить всё").MouseButton1Click:Connect(clearAllBlood)

	local testCont = Instance.new("Frame")
	testCont.Size = UDim2_new(0, 155, 0, 30)
	testCont.Position = UDim2_new(0, 12, 0.5, 192)
	testCont.BackgroundTransparency = 1
	testCont.Parent = screenGui
	makeBtn(testCont, UDim2_new(1, 0, 1, 0), nil, Color3_fromRGB(30, 95, 45), "🧪 Тест брызг").MouseButton1Click:Connect(function()
		if not bloodSettings.Enabled or not LocalPlayer.Character then return end
		local root = LocalPlayer.Character.PrimaryPart or LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
		if root then bloodService.CreateBlood(root, LocalPlayer.Character, 12, root.CFrame.LookVector, 1.4) end
	end)

	local testArtCont = Instance.new("Frame")
	testArtCont.Size = UDim2_new(0, 155, 0, 30)
	testArtCont.Position = UDim2_new(0, 12, 0.5, 226)
	testArtCont.BackgroundTransparency = 1
	testArtCont.Parent = screenGui
	makeBtn(testArtCont, UDim2_new(1, 0, 1, 0), nil, Color3_fromRGB(110, 20, 30), "💉 Тест артерии").MouseButton1Click:Connect(function()
		if not bloodSettings.Enabled or not LocalPlayer.Character then return end
		local root = LocalPlayer.Character.PrimaryPart or LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
		if root then bloodService.CreateBlood(root, LocalPlayer.Character, 18, Vector3_new(0, 1.1, 0), 2.0, true) end
	end)

	closeBtn.MouseButton1Click:Connect(function()
		for _, c in ipairs({ timeCont, limitCont, intCont, stateCont, screenCont, footCont, mistCont, dripCont, artCont, clearCont, testCont, testArtCont, timeHub, limitHub, intHub }) do
			c.Visible = false
		end
	end)
end
createSettingsHUB()

function isNearLocalPlayer(targetModel)
	if not LocalPlayer.Character then return false end
	local localRoot = LocalPlayer.Character.PrimaryPart or LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	local targetRoot = targetModel.PrimaryPart or targetModel:FindFirstChild("HumanoidRootPart")
		or targetModel:FindFirstChild("Torso") or targetModel:FindFirstChild("UpperTorso")
	if localRoot and targetRoot then
		return (localRoot.Position - targetRoot.Position).Magnitude <= bloodSettings.ProximityRange
	end
	return false
end

function registerCharacter(character)
	if not character or not character:IsA("Model") then return end
	if CollectionService:HasTag(character, "BloodSystemRegistered") then return end
	CollectionService:AddTag(character, "BloodSystemRegistered")
	local hum = character:FindFirstChildOfClass("Humanoid") or character:WaitForChild("Humanoid", 3)
	if not hum then return end
	hum:SetAttribute("OldHealth", hum.Health)
	initBleedingFootsteps(character, hum)

	hum.HealthChanged:Connect(function(newHealth)
		if not bloodSettings.Enabled then return end
		local oldHealth = hum:GetAttribute("OldHealth") or newHealth
		if oldHealth > newHealth then
			local damageAmount = oldHealth - newHealth
			local isLocal = LocalPlayer.Character == character
			local isNearby = isNearLocalPlayer(character)
			if isLocal or isNearby then
				if isLocal then flashScreenDamage(damageAmount) end
				triggerScreenBloodSplatter()
				applyBloodToCharacterModel(character, math_clamp(damageAmount / 14, 0.35, 2.2))
			end
			local damageScale = math_clamp(damageAmount / 14, 0.45, 3.2)
			local isHeavy = damageAmount > hum.MaxHealth * 0.28
			pcall(function()
				local targetPart = character.PrimaryPart or character:FindFirstChild("HumanoidRootPart")
					or character:FindFirstChild("Torso") or character:FindFirstChild("UpperTorso")
				if targetPart then
					bloodService.CreateBlood(targetPart, character, 6, nil, damageScale, isHeavy and bloodSettings.Arterial)
					if bloodSettings.Dripping and damageAmount > 8 then
						startDripping(character, hum, damageScale)
					end
				end
			end)
		end
		hum:SetAttribute("OldHealth", newHealth)
	end)

	hum.Died:Connect(function()
		if not bloodSettings.Enabled then return end
		if character:GetAttribute("HasDiedOfBlood") == true then return end
		character:SetAttribute("HasDiedOfBlood", true)
		local isLocal = LocalPlayer.Character == character
		local isNearby = isNearLocalPlayer(character)
		if isLocal or isNearby then
			if isLocal then flashScreenDamage(60) end
			triggerScreenBloodSplatter()
			applyBloodToCharacterModel(character, 2.4)
		end
		if deathSoundId ~= "" then
			local soundPart = Instance.new("Part")
			soundPart.Position = character:GetPivot().Position
			soundPart.Anchored = true
			soundPart.Transparency = 1
			soundPart.Parent = workspace
			local s = Instance.new("Sound")
			s.SoundId = deathSoundId
			s.Volume = 0.95
			s.Parent = soundPart
			s:Play()
			Debris:AddItem(soundPart, 2.2)
		end
		if deathSplatSoundId ~= "" and deathSplatSoundId ~= "rbxassetid://0" then
			task_spawn(function()
				local soundPart = Instance.new("Part")
				local rootPart = character.PrimaryPart or character:FindFirstChild("HumanoidRootPart")
					or character:FindFirstChild("Torso") or character:FindFirstChild("UpperTorso")
				soundPart.Position = rootPart and rootPart.Position or character:GetPivot().Position
				soundPart.Anchored = true
				soundPart.Transparency = 1
				soundPart.Parent = workspace
				local s = Instance.new("Sound")
				s.SoundId = deathSplatSoundId
				s.Volume = 1.05
				s.RollOffMaxDistance = 65
				s.Parent = soundPart
				s:Play()
				task_wait(3.6)
				local tw = TS:Create(s, tweenSoundFade, { Volume = 0 })
				tw:Play()
				tw.Completed:Wait()
				soundPart:Destroy()
			end)
		end
		local maxH = math_max(hum.MaxHealth, 100)
		local healthScale = math_clamp(1 + math_log10(maxH / 100) * 1.6, 1.0, 5.5)
		task_spawn(function()
			local head = character:FindFirstChild("Head") or character.PrimaryPart
			local torso = character:FindFirstChild("Torso") or character:FindFirstChild("UpperTorso") or head
			if head and torso then
				local bursts = math_clamp(math_floor(5 * healthScale * 0.65), 4, 12)
				for _ = 1, bursts do
					bloodService.CreateBlood(head, character, 9, Vector3_new(0, 1.1, 0), 2.3 * healthScale, true)
					bloodService.CreateBlood(torso, character, 11, nil, 2.7 * healthScale, false)
					task_wait(0.07)
				end
			end
		end)
		task_delay(0.18, function() createBodyPool(character, healthScale) end)
	end)
end

function registerPlayer(player)
	if CollectionService:HasTag(player, "BloodPlayerReg") then return end
	CollectionService:AddTag(player, "BloodPlayerReg")
	if player.Character then registerCharacter(player.Character) end
	player.CharacterAdded:Connect(registerCharacter)
end

for _, p in pairs(Players:GetPlayers()) do registerPlayer(p) end
Players.PlayerAdded:Connect(registerPlayer)
for _, obj in ipairs(workspace:GetDescendants()) do
	if obj:IsA("Humanoid") and obj.Parent and obj.Parent:IsA("Model") then
		registerCharacter(obj.Parent)
	end
end
workspace.DescendantAdded:Connect(function(desc)
	if desc:IsA("Humanoid") then
		local m = desc.Parent
		if m and m:IsA("Model") then registerCharacter(m) end
	end
end)
        Fluent:Notify({
            Title = "Loaded!",
            Content = "Blood System loaded",
            Duration = 3
        })
    end
})

Tabs.Main:AddButton({
    Title = "All In One!(ESP and etc.)",
    Description = "Activate Script",
    Callback = function()
 -- Minimal Utilities v3.32 (Compact Main GUI + Advanced Music Player + Click Sounds + Resizable GUIs)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")
local StarterGui = game:GetService("StarterGui")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera
local Mouse = LocalPlayer:GetMouse()

local PlayerESP_Enabled = false
local NpcESP_Enabled = false
local Fly_Enabled = false
local CameraLockEnabled = false
local ResetEnabled_State = false
local WallClimb_Enabled = false
local Noclip_Enabled = false

local CustomClimbAnimationId = "rbxassetid://180436334"
local isClimbing = false
local activeClimbTrack = nil

local Show_HPBar = true
local Show_Text = true
local Show_Highlight = true

local Aimbot_Players = false
local Aimbot_Npc = false
local Aimbot_Key = Enum.UserInputType.MouseButton2
local Aimbot_Smoothness = 0.2

local Fly_Speed = 50
local IsQPressed, IsEPressed = false, false
local DeathTimes = {}

local SavedWaypoint = nil
local SaveKey = Enum.KeyCode.B
local TeleportKey = Enum.KeyCode.C
local BindingState = nil

local ObjESP_Enabled = false
local ObjPickMode = false
local ActiveObjHighlight = nil
local TargetObjectName = ""

-- Переменные для Спина
local Spin_Enabled = false
local Spin_Speed = 20

-- Функция для добавления звука клика на кнопку и плавной анимации увеличения (Hover)
local function AddClickSound(button)
    if not button:IsA("TextButton") and not button:IsA("ImageButton") then return end
    
    local sound = Instance.new("Sound")
    sound.Name = "ClickSound"
    sound.SoundId = "rbxassetid://88442833509532"
    sound.Volume = 1
    sound.Parent = button
    
    button.MouseButton1Click:Connect(function()
        sound:Play()
    end)
    
    local originalSize = button.Size
    local hoverSize = UDim2.new(originalSize.X.Scale, originalSize.X.Offset + 6, originalSize.Y.Scale, originalSize.Y.Offset + 3)
    
    local tweenInfo = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    
    button.MouseEnter:Connect(function()
        TweenService:Create(button, tweenInfo, {Size = hoverSize}):Play()
    end)
    
    button.MouseLeave:Connect(function()
        TweenService:Create(button, tweenInfo, {Size = originalSize}):Play()
    end)
end

-- Функция для добавления возможности менять размер окна мышкой
local function MakeResizable(frame, minSize)
    minSize = minSize or Vector2.new(180, 150)
    local resizing = false
    local resizeButton = Instance.new("TextButton")
    resizeButton.Size = UDim2.new(0, 16, 0, 16)
    resizeButton.Position = UDim2.new(1, -16, 1, -16)
    resizeButton.BackgroundTransparency = 1
    resizeButton.Text = "◢"
    resizeButton.TextColor3 = Color3.fromRGB(120, 120, 140)
    resizeButton.TextSize = 12
    resizeButton.Parent = frame

    resizeButton.MouseButton1Down:Connect(function()
        resizing = true
    end)

    UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            resizing = false
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if resizing and input.UserInputType == Enum.UserInputType.MouseMovement then
            local mousePos = UserInputService:GetMouseLocation()
            local newWidth = math.clamp(mousePos.X - frame.AbsolutePosition.X, minSize.X, 800)
            local newHeight = math.clamp(mousePos.Y - frame.AbsolutePosition.Y, minSize.Y, 800)
            frame.Size = UDim2.new(0, newWidth, 0, newHeight)
        end
    end)
end

-- Очистка старого GUI
local successGui, parentGui = pcall(function()
    if CoreGui:FindFirstChild("MinimalUtilsGui") then CoreGui.MinimalUtilsGui:Destroy() end
    if CoreGui:FindFirstChild("AnimManagerGui") then CoreGui.AnimManagerGui:Destroy() end
    if CoreGui:FindFirstChild("ObjManagerGui") then CoreGui.ObjManagerGui:Destroy() end
    if CoreGui:FindFirstChild("SpinManagerGui") then CoreGui.SpinManagerGui:Destroy() end
    if CoreGui:FindFirstChild("LightingManagerGui") then CoreGui.LightingManagerGui:Destroy() end
    if CoreGui:FindFirstChild("OtherManagerGui") then CoreGui.OtherManagerGui:Destroy() end
    if CoreGui:FindFirstChild("MusicManagerGui") then CoreGui.MusicManagerGui:Destroy() end
    if CoreGui:FindFirstChild("TeleportsManagerGui") then CoreGui.TeleportsManagerGui:Destroy() end
    return CoreGui
end)
if not successGui then
    parentGui = LocalPlayer:WaitForChild("PlayerGui")
    if parentGui:FindFirstChild("MinimalUtilsGui") then parentGui.MinimalUtilsGui:Destroy() end
    if parentGui:FindFirstChild("AnimManagerGui") then parentGui.AnimManagerGui:Destroy() end
    if parentGui:FindFirstChild("ObjManagerGui") then parentGui.ObjManagerGui:Destroy() end
    if parentGui:FindFirstChild("SpinManagerGui") then parentGui.SpinManagerGui:Destroy() end
    if parentGui:FindFirstChild("LightingManagerGui") then parentGui.LightingManagerGui:Destroy() end
    if parentGui:FindFirstChild("OtherManagerGui") then parentGui.OtherManagerGui:Destroy() end
    if parentGui:FindFirstChild("MusicManagerGui") then parentGui.MusicManagerGui:Destroy() end
    if parentGui:FindFirstChild("TeleportsManagerGui") then parentGui.TeleportsManagerGui:Destroy() end
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "MinimalUtilsGui"
ScreenGui.Parent = parentGui
ScreenGui.ResetOnSpawn = false

local MouseOverMenu = false

-- ОСНОВНОЙ ГУИ
local MainFrame = Instance.new("Frame")
MainFrame.Size = UDim2.new(0, 240, 0, 440)
MainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
MainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
MainFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Draggable = true
MainFrame.Parent = ScreenGui
MainFrame.MouseEnter:Connect(function() MouseOverMenu = true end)
MainFrame.MouseLeave:Connect(function() MouseOverMenu = false end)
MakeResizable(MainFrame, Vector2.new(200, 250))

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 8)
MainCorner.Parent = MainFrame

local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Color3.fromRGB(45, 45, 55)
MainStroke.Thickness = 1.5
MainStroke.Parent = MainFrame

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, 0, 0, 35)
Title.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
Title.BorderSizePixel = 0
Title.Text = "  Minimal Utils (v3.32)"
Title.TextColor3 = Color3.fromRGB(240, 240, 255)
Title.Font = Enum.Font.GothamBold
Title.TextSize = 14
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = MainFrame

local TitleCorner = Instance.new("UICorner")
TitleCorner.CornerRadius = UDim.new(0, 8)
TitleCorner.Parent = Title

local TitleCover = Instance.new("Frame")
TitleCover.Size = UDim2.new(1, 0, 0, 5)
TitleCover.Position = UDim2.new(0, 0, 1, -5)
TitleCover.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
TitleCover.BorderSizePixel = 0
TitleCover.Parent = Title

local ScrollingFrame = Instance.new("ScrollingFrame")
ScrollingFrame.Size = UDim2.new(1, 0, 1, -35)
ScrollingFrame.Position = UDim2.new(0, 0, 0, 35)
ScrollingFrame.BackgroundTransparency = 1
ScrollingFrame.CanvasSize = UDim2.new(0, 0, 0, 990)
ScrollingFrame.ScrollBarThickness = 4
ScrollingFrame.ScrollBarImageColor3 = Color3.fromRGB(80, 80, 100)
ScrollingFrame.Parent = MainFrame

local function CreateToggle(text, pos, default, callback)
    local button = Instance.new("TextButton")
    button.Size = UDim2.new(0.9, 0, 0, 32)
    button.Position = pos
    button.BackgroundColor3 = default and Color3.fromRGB(20, 110, 50) or Color3.fromRGB(110, 25, 25)
    button.Text = text .. (default and ": Вкл" or ": Выкл")
    button.TextColor3 = Color3.fromRGB(240, 240, 240)
    button.Font = Enum.Font.GothamSemibold
    button.TextSize = 12
    button.AutoButtonColor = false
    button.Parent = ScrollingFrame
    
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = button
    
    AddClickSound(button)
    
    local state = default
    button.MouseButton1Click:Connect(function()
        state = not state
        button.Text = text .. (state and ": Вкл" or ": Выкл")
        button.BackgroundColor3 = state and Color3.fromRGB(20, 110, 50) or Color3.fromRGB(110, 25, 25)
        callback(state)
    end)
    return button
end

local function CreateButton(text, pos, callback)
    local button = Instance.new("TextButton")
    button.Size = UDim2.new(0.9, 0, 0, 32)
    button.Position = pos
    button.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
    button.Text = text
    button.TextColor3 = Color3.fromRGB(240, 240, 240)
    button.Font = Enum.Font.GothamBold
    button.TextSize = 12
    button.AutoButtonColor = false
    button.Parent = ScrollingFrame
    
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = button
    
    AddClickSound(button)
    button.MouseButton1Click:Connect(callback)
    return button
end

local currentY = 15

CreateToggle("ESP Оверлей (Игроки)", UDim2.new(0.05, 0, 0, currentY), PlayerESP_Enabled, function(v) 
    PlayerESP_Enabled = v 
    UpdatePlayerESPState() 
end) 
currentY = currentY + 40

CreateToggle("ESP Оверлей (NPC)", UDim2.new(0.05, 0, 0, currentY), NpcESP_Enabled, function(v) 
    NpcESP_Enabled = v 
    UpdateNpcESPState() 
end) 
currentY = currentY + 40

CreateToggle("Аимбот (Игроки) [Зажми ПКМ]", UDim2.new(0.05, 0, 0, currentY), Aimbot_Players, function(v) 
    Aimbot_Players = v 
end) 
currentY = currentY + 40

CreateToggle("Аимбот (NPC) [Зажми ПКМ]", UDim2.new(0.05, 0, 0, currentY), Aimbot_Npc, function(v) 
    Aimbot_Npc = v 
end) 
currentY = currentY + 40

CreateToggle("Показывать: Полоску HP", UDim2.new(0.05, 0, 0, currentY), Show_HPBar, function(v) 
    Show_HPBar = v 
end) 
currentY = currentY + 40

CreateToggle("Показывать: Текст (Имя/HP)", UDim2.new(0.05, 0, 0, currentY), Show_Text, function(v) 
    Show_Text = v 
end) 
currentY = currentY + 40

CreateToggle("Показывать: Подсветку", UDim2.new(0.05, 0, 0, currentY), Show_Highlight, function(v) 
    Show_Highlight = v 
end) 
currentY = currentY + 40

CreateToggle("Авто-залазанье по стенам", UDim2.new(0.05, 0, 0, currentY), WallClimb_Enabled, function(v) 
    WallClimb_Enabled = v 
end) 
currentY = currentY + 40

CreateToggle("Ресет кнопка / Нажми R", UDim2.new(0.05, 0, 0, currentY), ResetEnabled_State, function(v) 
    ResetEnabled_State = v 
end) 
currentY = currentY + 40

CreateToggle("Режим Полета (Full 3D Fly)", UDim2.new(0.05, 0, 0, currentY), Fly_Enabled, function(v) 
    Fly_Enabled = v 
end) 
currentY = currentY + 40

CreateToggle("Слежка камерой [Наведи + X]", UDim2.new(0.05, 0, 0, currentY), CameraLockEnabled, function(v) 
    CameraLockEnabled = v 
    if not v then 
        Camera.CameraType = Enum.CameraType.Custom 
        if LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("Humanoid") then 
            Camera.CameraSubject = LocalPlayer.Character.Humanoid 
        end 
    end 
end) 
currentY = currentY + 40

CreateButton("Сесть / Встать", UDim2.new(0.05, 0, 0, currentY), function()
    local char = LocalPlayer.Character
    if char then
        local humanoid = char:FindFirstChildOfClass("Humanoid")
        if humanoid then
            if humanoid.Sit then
                humanoid.Sit = false
                humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
            else
                humanoid.Sit = true
            end
        end
    end
end)
currentY = currentY + 40

CreateButton("Сохранить точку телепорта", UDim2.new(0.05, 0, 0, currentY), function()
    local char = LocalPlayer.Character
    if char and char:FindFirstChild("HumanoidRootPart") then
        SavedWaypoint = char.HumanoidRootPart.CFrame
    end
end)
currentY = currentY + 40

CreateButton("Телепортироваться к точке", UDim2.new(0.05, 0, 0, currentY), function()
    local char = LocalPlayer.Character
    if char and char:FindFirstChild("HumanoidRootPart") and SavedWaypoint then
        char.HumanoidRootPart.CFrame = SavedWaypoint
    end
end)
currentY = currentY + 40

local SaveKeyButton = CreateButton("Клавиша сохранения: " .. SaveKey.Name, UDim2.new(0.05, 0, 0, currentY), function()
    BindingState = "Save"
end)
SaveKeyButton.Name = "SaveKeyButton"
currentY = currentY + 40

local TPKeyButton = CreateButton("Клавиша телепорта: " .. TeleportKey.Name, UDim2.new(0.05, 0, 0, currentY), function()
    BindingState = "Teleport"
end)
TPKeyButton.Name = "TPKeyButton"
currentY = currentY + 40

local AnimGuiOpen = false
CreateButton("Открыть панель анимаций", UDim2.new(0.05, 0, 0, currentY), function()
    AnimGuiOpen = not AnimGuiOpen
    local subGui = parentGui:FindFirstChild("AnimManagerGui")
    if subGui then subGui.Enabled = AnimGuiOpen end
end)
currentY = currentY + 40

local ObjGuiOpen = false
CreateButton("Менеджер объектов", UDim2.new(0.05, 0, 0, currentY), function()
    ObjGuiOpen = not ObjGuiOpen
    local subGui = parentGui:FindFirstChild("ObjManagerGui")
    if subGui then subGui.Enabled = ObjGuiOpen end
end)
currentY = currentY + 40

local SpinGuiOpen = false
CreateButton("Настройки Спина", UDim2.new(0.05, 0, 0, currentY), function()
    SpinGuiOpen = not SpinGuiOpen
    local subGui = parentGui:FindFirstChild("SpinManagerGui")
    if subGui then subGui.Enabled = SpinGuiOpen end
end)
currentY = currentY + 40

local TeleportsGuiOpen = false
CreateButton("Телепорты", UDim2.new(0.05, 0, 0, currentY), function()
    TeleportsGuiOpen = not TeleportsGuiOpen
    local subGui = parentGui:FindFirstChild("TeleportsManagerGui")
    if subGui then subGui.Enabled = TeleportsGuiOpen end
end)
currentY = currentY + 40

local LightingGuiOpen = false
CreateButton("Настройки Света и Графики", UDim2.new(0.05, 0, 0, currentY), function()
    LightingGuiOpen = not LightingGuiOpen
    local subGui = parentGui:FindFirstChild("LightingManagerGui")
    if subGui then subGui.Enabled = LightingGuiOpen end
end)
currentY = currentY + 40

local MusicGuiOpen = false
CreateButton("Музыкальный Плеер", UDim2.new(0.05, 0, 0, currentY), function()
    MusicGuiOpen = not MusicGuiOpen
    local subGui = parentGui:FindFirstChild("MusicManagerGui")
    if subGui then subGui.Enabled = MusicGuiOpen end
end)
currentY = currentY + 40

local OtherGuiOpen = false
CreateButton("Другое (Ноуклип и т.д.)", UDim2.new(0.05, 0, 0, currentY), function()
    OtherGuiOpen = not OtherGuiOpen
    local subGui = parentGui:FindFirstChild("OtherManagerGui")
    if subGui then subGui.Enabled = OtherGuiOpen end
end)


-- МЕНЮ "ТЕЛЕПОРТЫ"
local TeleportsScreenGui = Instance.new("ScreenGui")
TeleportsScreenGui.Name = "TeleportsManagerGui"
TeleportsScreenGui.Parent = parentGui
TeleportsScreenGui.ResetOnSpawn = false
TeleportsScreenGui.Enabled = false

local TeleportsMainFrame = Instance.new("Frame")
TeleportsMainFrame.Size = UDim2.new(0, 260, 0, 360)
TeleportsMainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
TeleportsMainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
TeleportsMainFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
TeleportsMainFrame.BorderSizePixel = 0
TeleportsMainFrame.Active = true
TeleportsMainFrame.Draggable = true
TeleportsMainFrame.Parent = TeleportsScreenGui
MakeResizable(TeleportsMainFrame, Vector2.new(200, 200))

local TeleportsCorner = Instance.new("UICorner")
TeleportsCorner.CornerRadius = UDim.new(0, 8)
TeleportsCorner.Parent = TeleportsMainFrame

local TeleportsStroke = Instance.new("UIStroke")
TeleportsStroke.Color = Color3.fromRGB(45, 45, 55)
TeleportsStroke.Thickness = 1.5
TeleportsStroke.Parent = TeleportsMainFrame

local TeleportsTitle = Instance.new("TextLabel")
TeleportsTitle.Size = UDim2.new(1, 0, 0, 35)
TeleportsTitle.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
TeleportsTitle.BorderSizePixel = 0
TeleportsTitle.Text = "  Телепорты к игрокам"
TeleportsTitle.TextColor3 = Color3.fromRGB(240, 240, 255)
TeleportsTitle.Font = Enum.Font.GothamBold
TeleportsTitle.TextSize = 14
TeleportsTitle.TextXAlignment = Enum.TextXAlignment.Left
TeleportsTitle.Parent = TeleportsMainFrame

local TeleportsTitleCorner = Instance.new("UICorner")
TeleportsTitleCorner.CornerRadius = UDim.new(0, 8)
TeleportsTitleCorner.Parent = TeleportsTitle

local TeleportsTitleCover = Instance.new("Frame")
TeleportsTitleCover.Size = UDim2.new(1, 0, 0, 5)
TeleportsTitleCover.Position = UDim2.new(0, 0, 1, -5)
TeleportsTitleCover.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
TeleportsTitleCover.BorderSizePixel = 0
TeleportsTitleCover.Parent = TeleportsTitle

local PlayersScrollingFrame = Instance.new("ScrollingFrame")
PlayersScrollingFrame.Size = UDim2.new(0.9, 0, 1, -50)
PlayersScrollingFrame.Position = UDim2.new(0.05, 0, 0, 45)
PlayersScrollingFrame.BackgroundTransparency = 1
PlayersScrollingFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
PlayersScrollingFrame.ScrollBarThickness = 4
PlayersScrollingFrame.ScrollBarImageColor3 = Color3.fromRGB(80, 80, 100)
PlayersScrollingFrame.Parent = TeleportsMainFrame

local function ShowNotification(title, msg)
    pcall(function()
        StarterGui:SetCore("SendNotification", {
            Title = title,
            Text = msg,
            Duration = 3
        })
    end)
end

local function RefreshPlayerList()
    for _, child in ipairs(PlayersScrollingFrame:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end

    local posY = 0
    local totalHeight = 0

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local pButton = Instance.new("TextButton")
            pButton.Size = UDim2.new(1, 0, 0, 36)
            pButton.Position = UDim2.new(0, 0, 0, posY)
            pButton.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
            pButton.Text = ""
            pButton.AutoButtonColor = false
            pButton.Parent = PlayersScrollingFrame

            local bCorner = Instance.new("UICorner")
            bCorner.CornerRadius = UDim.new(0, 6)
            bCorner.Parent = pButton
            AddClickSound(pButton)

            local avatarImg = Instance.new("ImageLabel")
            avatarImg.Size = UDim2.new(0, 28, 0, 28)
            avatarImg.Position = UDim2.new(0, 4, 0.5, -14)
            avatarImg.BackgroundTransparency = 1
            avatarImg.Image = Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
            avatarImg.Parent = pButton

            local imgCorner = Instance.new("UICorner")
            imgCorner.CornerRadius = UDim.new(1, 0)
            imgCorner.Parent = avatarImg

            local nameLabel = Instance.new("TextLabel")
            nameLabel.Size = UDim2.new(1, -38, 1, 0)
            nameLabel.Position = UDim2.new(0, 38, 0, 0)
            nameLabel.BackgroundTransparency = 1
            nameLabel.Text = string.format(" %s (@%s)", player.DisplayName, player.Name)
            nameLabel.TextColor3 = Color3.fromRGB(240, 240, 240)
            nameLabel.Font = Enum.Font.GothamSemibold
            nameLabel.TextSize = 12
            nameLabel.TextXAlignment = Enum.TextXAlignment.Left
            nameLabel.Parent = pButton

            pButton.MouseButton1Click:Connect(function()
                local char = LocalPlayer.Character
                local targetChar = player.Character
                if char and char:FindFirstChild("HumanoidRootPart") and targetChar and targetChar:FindFirstChild("HumanoidRootPart") then
                    char.HumanoidRootPart.CFrame = targetChar.HumanoidRootPart.CFrame + Vector3.new(0, 3, 0)
                    ShowNotification("Телепорт", "Телепортация к " .. player.DisplayName)
                else
                    ShowNotification("Ошибка", "Игрок недоступен для телепортации!")
                end
            end)

            posY = posY + 40
            totalHeight = totalHeight + 40
        end
    end
    PlayersScrollingFrame.CanvasSize = UDim2.new(0, 0, 0, totalHeight)
end

Players.PlayerAdded:Connect(function() RefreshPlayerList() end)
Players.PlayerRemoving:Connect(function() RefreshPlayerList() end)
task.spawn(RefreshPlayerList)


-- МЕНЮ "МУЗЫКА"
local MusicScreenGui = Instance.new("ScreenGui")
MusicScreenGui.Name = "MusicManagerGui"
MusicScreenGui.Parent = parentGui
MusicScreenGui.ResetOnSpawn = false
MusicScreenGui.Enabled = false

local MusicMainFrame = Instance.new("Frame")
MusicMainFrame.Size = UDim2.new(0, 270, 0, 360)
MusicMainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
MusicMainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
MusicMainFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
MusicMainFrame.BorderSizePixel = 0
MusicMainFrame.Active = true
MusicMainFrame.Draggable = true
MusicMainFrame.Parent = MusicScreenGui
MakeResizable(MusicMainFrame, Vector2.new(220, 300))

local MusicCorner = Instance.new("UICorner")
MusicCorner.CornerRadius = UDim.new(0, 8)
MusicCorner.Parent = MusicMainFrame

local MusicStroke = Instance.new("UIStroke")
MusicStroke.Color = Color3.fromRGB(45, 45, 55)
MusicStroke.Thickness = 1.5
MusicStroke.Parent = MusicMainFrame

local MusicTitle = Instance.new("TextLabel")
MusicTitle.Size = UDim2.new(1, 0, 0, 35)
MusicTitle.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
MusicTitle.BorderSizePixel = 0
MusicTitle.Text = "  Музыкальный Плеер"
MusicTitle.TextColor3 = Color3.fromRGB(240, 240, 255)
MusicTitle.Font = Enum.Font.GothamBold
MusicTitle.TextSize = 14
MusicTitle.TextXAlignment = Enum.TextXAlignment.Left
MusicTitle.Parent = MusicMainFrame

local MusicTitleCorner = Instance.new("UICorner")
MusicTitleCorner.CornerRadius = UDim.new(0, 8)
MusicTitleCorner.Parent = MusicTitle

local MusicTitleCover = Instance.new("Frame")
MusicTitleCover.Size = UDim2.new(1, 0, 0, 5)
MusicTitleCover.Position = UDim2.new(0, 0, 1, -5)
MusicTitleCover.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
MusicTitleCover.BorderSizePixel = 0
MusicTitleCover.Parent = MusicTitle

local MusicIdBox = Instance.new("TextBox")
MusicIdBox.Size = UDim2.new(0.9, 0, 0, 32)
MusicIdBox.Position = UDim2.new(0.05, 0, 0, 45)
MusicIdBox.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
MusicIdBox.TextColor3 = Color3.fromRGB(255, 255, 255)
MusicIdBox.PlaceholderText = "ID аудио..."
MusicIdBox.PlaceholderColor3 = Color3.fromRGB(120, 120, 140)
MusicIdBox.Text = ""
MusicIdBox.Font = Enum.Font.Gotham
MusicIdBox.TextSize = 12
MusicIdBox.Parent = MusicMainFrame

local MusicIdBoxCorner = Instance.new("UICorner")
MusicIdBoxCorner.CornerRadius = UDim.new(0, 6)
MusicIdBoxCorner.Parent = MusicIdBox

local TimelineBar = Instance.new("TextButton")
TimelineBar.Size = UDim2.new(0.9, 0, 0, 14)
TimelineBar.Position = UDim2.new(0.05, 0, 0, 85)
TimelineBar.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
TimelineBar.BorderSizePixel = 0
TimelineBar.AutoButtonColor = false
TimelineBar.Text = ""
TimelineBar.Parent = MusicMainFrame
AddClickSound(TimelineBar)

local TimelineBarCorner = Instance.new("UICorner")
TimelineBarCorner.CornerRadius = UDim.new(0, 4)
TimelineBarCorner.Parent = TimelineBar

local TimelineFill = Instance.new("Frame")
TimelineFill.Size = UDim2.new(0, 0, 1, 0)
TimelineFill.BackgroundColor3 = Color3.fromRGB(0, 150, 255)
TimelineFill.BorderSizePixel = 0
TimelineFill.Parent = TimelineBar

local TimelineFillCorner = Instance.new("UICorner")
TimelineFillCorner.CornerRadius = UDim.new(0, 4)
TimelineFillCorner.Parent = TimelineFill

local TimeLabel = Instance.new("TextLabel")
TimeLabel.Size = UDim2.new(0.9, 0, 0, 16)
TimeLabel.Position = UDim2.new(0.05, 0, 0, 103)
TimeLabel.BackgroundTransparency = 1
TimeLabel.Text = "00:00 / 00:00"
TimeLabel.TextColor3 = Color3.fromRGB(180, 180, 200)
TimeLabel.Font = Enum.Font.Gotham
TimeLabel.TextSize = 11
TimeLabel.TextXAlignment = Enum.TextXAlignment.Center
TimeLabel.Parent = MusicMainFrame

local PlayMusicBtn = Instance.new("TextButton")
PlayMusicBtn.Size = UDim2.new(0.43, 0, 0, 32)
PlayMusicBtn.Position = UDim2.new(0.05, 0, 0, 125)
PlayMusicBtn.BackgroundColor3 = Color3.fromRGB(20, 110, 50)
PlayMusicBtn.Text = "Включить"
PlayMusicBtn.TextColor3 = Color3.fromRGB(240, 240, 240)
PlayMusicBtn.Font = Enum.Font.GothamBold
PlayMusicBtn.TextSize = 12
PlayMusicBtn.AutoButtonColor = false
PlayMusicBtn.Parent = MusicMainFrame

local PlayCorner = Instance.new("UICorner")
PlayCorner.CornerRadius = UDim.new(0, 6)
PlayCorner.Parent = PlayMusicBtn
AddClickSound(PlayMusicBtn)

local PauseMusicBtn = Instance.new("TextButton")
PauseMusicBtn.Size = UDim2.new(0.43, 0, 0, 32)
PauseMusicBtn.Position = UDim2.new(0.52, 0, 0, 125)
PauseMusicBtn.BackgroundColor3 = Color3.fromRGB(130, 90, 10)
PauseMusicBtn.Text = "Пауза"
PauseMusicBtn.TextColor3 = Color3.fromRGB(240, 240, 240)
PauseMusicBtn.Font = Enum.Font.GothamBold
PauseMusicBtn.TextSize = 12
PauseMusicBtn.AutoButtonColor = false
PauseMusicBtn.Parent = MusicMainFrame

local PauseCorner = Instance.new("UICorner")
PauseCorner.CornerRadius = UDim.new(0, 6)
PauseCorner.Parent = PauseMusicBtn
AddClickSound(PauseMusicBtn)

local LoopToggleBtn = Instance.new("TextButton")
LoopToggleBtn.Size = UDim2.new(0.9, 0, 0, 32)
LoopToggleBtn.Position = UDim2.new(0.05, 0, 0, 163)
LoopToggleBtn.BackgroundColor3 = Color3.fromRGB(20, 110, 50)
LoopToggleBtn.Text = "Повтор (Loop): Вкл"
LoopToggleBtn.TextColor3 = Color3.fromRGB(240, 240, 240)
LoopToggleBtn.Font = Enum.Font.GothamBold
LoopToggleBtn.TextSize = 12
LoopToggleBtn.AutoButtonColor = false
LoopToggleBtn.Parent = MusicMainFrame

local LoopCorner = Instance.new("UICorner")
LoopCorner.CornerRadius = UDim.new(0, 6)
LoopCorner.Parent = LoopToggleBtn
AddClickSound(LoopToggleBtn)

local VolumeLabel = Instance.new("TextLabel")
VolumeLabel.Size = UDim2.new(0.9, 0, 0, 16)
VolumeLabel.Position = UDim2.new(0.05, 0, 0, 202)
VolumeLabel.BackgroundTransparency = 1
VolumeLabel.Text = "Громкость (0 - 2):"
VolumeLabel.TextColor3 = Color3.fromRGB(200, 200, 220)
VolumeLabel.Font = Enum.Font.Gotham
VolumeLabel.TextSize = 11
VolumeLabel.TextXAlignment = Enum.TextXAlignment.Left
VolumeLabel.Parent = MusicMainFrame

local VolumeBox = Instance.new("TextBox")
VolumeBox.Size = UDim2.new(0.9, 0, 0, 28)
VolumeBox.Position = UDim2.new(0.05, 0, 0, 220)
VolumeBox.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
VolumeBox.TextColor3 = Color3.fromRGB(255, 255, 255)
VolumeBox.Text = "0.5"
VolumeBox.Font = Enum.Font.Gotham
VolumeBox.TextSize = 12
VolumeBox.Parent = MusicMainFrame

local VolCorner = Instance.new("UICorner")
VolCorner.CornerRadius = UDim.new(0, 6)
VolCorner.Parent = VolumeBox

local SpeedLabel = Instance.new("TextLabel")
SpeedLabel.Size = UDim2.new(0.9, 0, 0, 16)
SpeedLabel.Position = UDim2.new(0.05, 0, 0, 254)
SpeedLabel.BackgroundTransparency = 1
SpeedLabel.Text = "Скорость музыки (0.1 - 3):"
SpeedLabel.TextColor3 = Color3.fromRGB(200, 200, 220)
SpeedLabel.Font = Enum.Font.Gotham
SpeedLabel.TextSize = 11
SpeedLabel.TextXAlignment = Enum.TextXAlignment.Left
SpeedLabel.Parent = MusicMainFrame

local SpeedBox = Instance.new("TextBox")
SpeedBox.Size = UDim2.new(0.9, 0, 0, 28)
SpeedBox.Position = UDim2.new(0.05, 0, 0, 272)
SpeedBox.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
SpeedBox.TextColor3 = Color3.fromRGB(255, 255, 255)
SpeedBox.Text = "1"
SpeedBox.Font = Enum.Font.Gotham
SpeedBox.TextSize = 12
SpeedBox.Parent = MusicMainFrame

local SpeedCorner = Instance.new("UICorner")
SpeedCorner.CornerRadius = UDim.new(0, 6)
SpeedCorner.Parent = SpeedBox

local StopMusicBtn = Instance.new("TextButton")
StopMusicBtn.Size = UDim2.new(0.9, 0, 0, 32)
StopMusicBtn.Position = UDim2.new(0.05, 0, 0, 310)
StopMusicBtn.BackgroundColor3 = Color3.fromRGB(110, 25, 25)
StopMusicBtn.Text = "Остановить полностью"
StopMusicBtn.TextColor3 = Color3.fromRGB(240, 240, 240)
StopMusicBtn.Font = Enum.Font.GothamBold
StopMusicBtn.TextSize = 12
StopMusicBtn.AutoButtonColor = false
StopMusicBtn.Parent = MusicMainFrame

local StopCorner = Instance.new("UICorner")
StopCorner.CornerRadius = UDim.new(0, 6)
StopCorner.Parent = StopMusicBtn
AddClickSound(StopMusicBtn)

local BackgroundSound = Instance.new("Sound")
BackgroundSound.Name = "CustomBackgroundMusic"
BackgroundSound.Looped = true
BackgroundSound.Volume = 0.5
BackgroundSound.PlaybackSpeed = 1
BackgroundSound.Parent = SoundService

local function FormatTime(seconds)
    if not seconds or seconds ~= seconds or seconds == math.huge then return "00:00" end
    local mins = math.floor(seconds / 60)
    local secs = math.floor(seconds % 60)
    return string.format("%02d:%02d", mins, secs)
end

PlayMusicBtn.MouseButton1Click:Connect(function()
    local rawId = MusicIdBox.Text:match("%d+")
    if rawId then
        BackgroundSound.SoundId = "rbxassetid://" .. rawId
        BackgroundSound.TimePosition = 0
        BackgroundSound:Play()
        PauseMusicBtn.Text = "Пауза"
    end
end)

local isPaused = false
PauseMusicBtn.MouseButton1Click:Connect(function()
    if BackgroundSound.IsPlaying then
        BackgroundSound:Pause()
        isPaused = true
        PauseMusicBtn.Text = "Продолжить"
    elseif isPaused then
        BackgroundSound:Resume()
        isPaused = false
        PauseMusicBtn.Text = "Пауза"
    end
end)

StopMusicBtn.MouseButton1Click:Connect(function()
    BackgroundSound:Stop()
    BackgroundSound.TimePosition = 0
    isPaused = false
    PauseMusicBtn.Text = "Пауза"
end)

LoopToggleBtn.MouseButton1Click:Connect(function()
    BackgroundSound.Looped = not BackgroundSound.Looped
    if BackgroundSound.Looped then
        LoopToggleBtn.Text = "Повтор (Loop): Вкл"
        LoopToggleBtn.BackgroundColor3 = Color3.fromRGB(20, 110, 50)
    else
        LoopToggleBtn.Text = "Повтор (Loop): Выкл"
        LoopToggleBtn.BackgroundColor3 = Color3.fromRGB(110, 25, 25)
    end
end)

VolumeBox.FocusLost:Connect(function()
    local val = tonumber(VolumeBox.Text)
    if val then
        BackgroundSound.Volume = math.clamp(val, 0, 5)
    else
        VolumeBox.Text = tostring(BackgroundSound.Volume)
    end
end)

SpeedBox.FocusLost:Connect(function()
    local val = tonumber(SpeedBox.Text)
    if val then
        BackgroundSound.PlaybackSpeed = math.clamp(val, 0.1, 3)
    else
        SpeedBox.Text = tostring(BackgroundSound.PlaybackSpeed)
    end
end)

TimelineBar.MouseButton1Down:Connect(function()
    if BackgroundSound.TimeLength > 0 then
        local mousePos = UserInputService:GetMouseLocation()
        local barAbsolutePosition = TimelineBar.AbsolutePosition
        local barAbsoluteSize = TimelineBar.AbsoluteSize
        
        local relativeX = math.clamp(mousePos.X - barAbsolutePosition.X, 0, barAbsoluteSize.X)
        local percentage = relativeX / barAbsoluteSize.X
        
        BackgroundSound.TimePosition = percentage * BackgroundSound.TimeLength
    end
end)

RunService.RenderStepped:Connect(function()
    if MusicScreenGui.Enabled and BackgroundSound.SoundId ~= "" then
        local current = BackgroundSound.TimePosition
        local length = BackgroundSound.TimeLength
        
        if length > 0 then
            local progress = math.clamp(current / length, 0, 1)
            TimelineFill.Size = UDim2.new(progress, 0, 1, 0)
            TimeLabel.Text = FormatTime(current) .. " / " .. FormatTime(length)
        else
            TimelineFill.Size = UDim2.new(0, 0, 1, 0)
            TimeLabel.Text = FormatTime(current) .. " / 00:00"
        end
    end
end)


-- МЕНЮ "ДРУГОЕ"
local OtherScreenGui = Instance.new("ScreenGui")
OtherScreenGui.Name = "OtherManagerGui"
OtherScreenGui.Parent = parentGui
OtherScreenGui.ResetOnSpawn = false
OtherScreenGui.Enabled = false

local OtherMainFrame = Instance.new("Frame")
OtherMainFrame.Size = UDim2.new(0, 240, 0, 190) -- Увеличили высоту под новую кнопку
OtherMainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
OtherMainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
OtherMainFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
OtherMainFrame.BorderSizePixel = 0
OtherMainFrame.Active = true
OtherMainFrame.Draggable = true
OtherMainFrame.Parent = OtherScreenGui
MakeResizable(OtherMainFrame, Vector2.new(200, 150))

local OtherCorner = Instance.new("UICorner")
OtherCorner.CornerRadius = UDim.new(0, 8)
OtherCorner.Parent = OtherMainFrame

local OtherStroke = Instance.new("UIStroke")
OtherStroke.Color = Color3.fromRGB(45, 45, 55)
OtherStroke.Thickness = 1.5
OtherStroke.Parent = OtherMainFrame

local OtherTitle = Instance.new("TextLabel")
OtherTitle.Size = UDim2.new(1, 0, 0, 35)
OtherTitle.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
OtherTitle.BorderSizePixel = 0
OtherTitle.Text = "  Другое"
OtherTitle.TextColor3 = Color3.fromRGB(240, 240, 255)
OtherTitle.Font = Enum.Font.GothamBold
OtherTitle.TextSize = 14
OtherTitle.TextXAlignment = Enum.TextXAlignment.Left
OtherTitle.Parent = OtherMainFrame

local OtherTitleCorner = Instance.new("UICorner")
OtherTitleCorner.CornerRadius = UDim.new(0, 8)
OtherTitleCorner.Parent = OtherTitle

local OtherTitleCover = Instance.new("Frame")
OtherTitleCover.Size = UDim2.new(1, 0, 0, 5)
OtherTitleCover.Position = UDim2.new(0, 0, 1, -5)
OtherTitleCover.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
OtherTitleCover.BorderSizePixel = 0
OtherTitleCover.Parent = OtherTitle

local NoclipToggleBtn = Instance.new("TextButton")
NoclipToggleBtn.Size = UDim2.new(0.9, 0, 0, 32)
NoclipToggleBtn.Position = UDim2.new(0.05, 0, 0, 50)
NoclipToggleBtn.BackgroundColor3 = Color3.fromRGB(110, 25, 25)
NoclipToggleBtn.Text = "Ноуклип (NoClip): Выкл"
NoclipToggleBtn.TextColor3 = Color3.fromRGB(240, 240, 240)
NoclipToggleBtn.Font = Enum.Font.GothamBold
NoclipToggleBtn.TextSize = 12
NoclipToggleBtn.AutoButtonColor = false
NoclipToggleBtn.Parent = OtherMainFrame

local NoclipCorner = Instance.new("UICorner")
NoclipCorner.CornerRadius = UDim.new(0, 6)
NoclipCorner.Parent = NoclipToggleBtn
AddClickSound(NoclipToggleBtn)

NoclipToggleBtn.MouseButton1Click:Connect(function()
    Noclip_Enabled = not Noclip_Enabled
    NoclipToggleBtn.Text = "Ноуклип (NoClip): " .. (Noclip_Enabled and "Вкл" or "Выкл")
    NoclipToggleBtn.BackgroundColor3 = Noclip_Enabled and Color3.fromRGB(20, 110, 50) or Color3.fromRGB(110, 25, 25)
end)

-- НОВАЯ КНОПКА: Автозапуск скрипта при смене плейса
local Reexecute_Enabled = false
local ReexecuteToggleBtn = Instance.new("TextButton")
ReexecuteToggleBtn.Size = UDim2.new(0.9, 0, 0, 32)
ReexecuteToggleBtn.Position = UDim2.new(0.05, 0, 0, 90)
ReexecuteToggleBtn.BackgroundColor3 = Color3.fromRGB(110, 25, 25)
ReexecuteToggleBtn.Text = "Автозапуск при телепорте: Выкл"
ReexecuteToggleBtn.TextColor3 = Color3.fromRGB(240, 240, 240)
ReexecuteToggleBtn.Font = Enum.Font.GothamBold
ReexecuteToggleBtn.TextSize = 11
ReexecuteToggleBtn.AutoButtonColor = false
ReexecuteToggleBtn.Parent = OtherMainFrame

local ReexecuteCorner = Instance.new("UICorner")
ReexecuteCorner.CornerRadius = UDim.new(0, 6)
ReexecuteCorner.Parent = ReexecuteToggleBtn
AddClickSound(ReexecuteToggleBtn)

ReexecuteToggleBtn.MouseButton1Click:Connect(function()
    Reexecute_Enabled = not Reexecute_Enabled
    ReexecuteToggleBtn.Text = "Автозапуск при телепорте: " .. (Reexecute_Enabled and "Вкл" or "Выкл")
    ReexecuteToggleBtn.BackgroundColor3 = Reexecute_Enabled and Color3.fromRGB(20, 110, 50) or Color3.fromRGB(110, 25, 25)
    
    if Reexecute_Enabled then
        pcall(function()
            local queueFunction = syn and syn.queue_on_teleport or queue_on_teleport or qot
            if queueFunction then
                -- Получаем исходный код текущего скрипта (если поддерживается чтение/активен в буфере) или передаем команду загрузки
                -- Убедитесь, что ваш инжектор поддерживает автоматический перенос окружения
                queueFunction([[
                    task.spawn(function()
                        loadstring(game:HttpGet("ВАШ_ССЫЛКА_ИЛИ_КОД_СКРИПТА"))()
                    end)
                ]])
                ShowNotification("Успех", "Автозапуск при телепорте активирован!")
            else
                ShowNotification("Ошибка", "Ваш инжектор не поддерживает queue_on_teleport!")
            end
        end)
    end
end)

-- МЕНЮ СВЕТА И ТЕХНОЛОГИЙ
local LightingScreenGui = Instance.new("ScreenGui")
LightingScreenGui.Name = "LightingManagerGui"
LightingScreenGui.Parent = parentGui
LightingScreenGui.ResetOnSpawn = false
LightingScreenGui.Enabled = false

local LightingMainFrame = Instance.new("Frame")
LightingMainFrame.Size = UDim2.new(0, 250, 0, 290)
LightingMainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
LightingMainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
LightingMainFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
LightingMainFrame.BorderSizePixel = 0
LightingMainFrame.Active = true
LightingMainFrame.Draggable = true
LightingMainFrame.Parent = LightingScreenGui
MakeResizable(LightingMainFrame, Vector2.new(220, 250))

local LightingCorner = Instance.new("UICorner")
LightingCorner.CornerRadius = UDim.new(0, 8)
LightingCorner.Parent = LightingMainFrame

local LightingStroke = Instance.new("UIStroke")
LightingStroke.Color = Color3.fromRGB(45, 45, 55)
LightingStroke.Thickness = 1.5
LightingStroke.Parent = LightingMainFrame

local LightingTitle = Instance.new("TextLabel")
LightingTitle.Size = UDim2.new(1, 0, 0, 35)
LightingTitle.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
LightingTitle.BorderSizePixel = 0
LightingTitle.Text = "  Настройки Света и Графики"
LightingTitle.TextColor3 = Color3.fromRGB(240, 240, 255)
LightingTitle.Font = Enum.Font.GothamBold
LightingTitle.TextSize = 13
LightingTitle.TextXAlignment = Enum.TextXAlignment.Left
LightingTitle.Parent = LightingMainFrame

local LightingTitleCorner = Instance.new("UICorner")
LightingTitleCorner.CornerRadius = UDim.new(0, 8)
LightingTitleCorner.Parent = LightingTitle

local LightingTitleCover = Instance.new("Frame")
LightingTitleCover.Size = UDim2.new(1, 0, 0, 5)
LightingTitleCover.Position = UDim2.new(0, 0, 1, -5)
LightingTitleCover.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
LightingTitleCover.BorderSizePixel = 0
LightingTitleCover.Parent = LightingTitle

local LightTypeLabel = Instance.new("TextLabel")
LightTypeLabel.Size = UDim2.new(0.9, 0, 0, 18)
LightTypeLabel.Position = UDim2.new(0.05, 0, 0, 43)
LightTypeLabel.BackgroundTransparency = 1
LightTypeLabel.Text = "Тип освещения:"
LightTypeLabel.TextColor3 = Color3.fromRGB(200, 200, 220)
LightTypeLabel.Font = Enum.Font.Gotham
LightTypeLabel.TextSize = 11
LightTypeLabel.TextXAlignment = Enum.TextXAlignment.Left
LightTypeLabel.Parent = LightingMainFrame

local SoftLightBtn = Instance.new("TextButton")
SoftLightBtn.Size = UDim2.new(0.43, 0, 0, 30)
SoftLightBtn.Position = UDim2.new(0.05, 0, 0, 65)
SoftLightBtn.BackgroundColor3 = Color3.fromRGB(20, 110, 50)
SoftLightBtn.Text = "Soft"
SoftLightBtn.TextColor3 = Color3.fromRGB(240, 240, 240)
SoftLightBtn.Font = Enum.Font.GothamBold
SoftLightBtn.TextSize = 12
SoftLightBtn.AutoButtonColor = false
SoftLightBtn.Parent = LightingMainFrame

local SoftCorner = Instance.new("UICorner")
SoftCorner.CornerRadius = UDim.new(0, 6)
SoftCorner.Parent = SoftLightBtn
AddClickSound(SoftLightBtn)

local RealisticLightBtn = Instance.new("TextButton")
RealisticLightBtn.Size = UDim2.new(0.43, 0, 0, 30)
RealisticLightBtn.Position = UDim2.new(0.52, 0, 0, 65)
RealisticLightBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
RealisticLightBtn.Text = "Realistic"
RealisticLightBtn.TextColor3 = Color3.fromRGB(240, 240, 240)
RealisticLightBtn.Font = Enum.Font.GothamBold
RealisticLightBtn.TextSize = 12
RealisticLightBtn.AutoButtonColor = false
RealisticLightBtn.Parent = LightingMainFrame

local RealCorner = Instance.new("UICorner")
RealCorner.CornerRadius = UDim.new(0, 6)
RealCorner.Parent = RealisticLightBtn
AddClickSound(RealisticLightBtn)

local TechTypeLabel = Instance.new("TextLabel")
TechTypeLabel.Size = UDim2.new(0.9, 0, 0, 18)
TechTypeLabel.Position = UDim2.new(0.05, 0, 0, 105)
TechTypeLabel.BackgroundTransparency = 1
TechTypeLabel.Text = "Технология рендеринга:"
TechTypeLabel.TextColor3 = Color3.fromRGB(200, 200, 220)
TechTypeLabel.Font = Enum.Font.Gotham
TechTypeLabel.TextSize = 11
TechTypeLabel.TextXAlignment = Enum.TextXAlignment.Left
TechTypeLabel.Parent = LightingMainFrame

local FutureTechBtn = Instance.new("TextButton")
FutureTechBtn.Size = UDim2.new(0.9, 0, 0, 30)
FutureTechBtn.Position = UDim2.new(0.05, 0, 0, 127)
FutureTechBtn.BackgroundColor3 = Color3.fromRGB(0, 120, 180)
FutureTechBtn.Text = "Future (Максимум)"
FutureTechBtn.TextColor3 = Color3.fromRGB(240, 240, 240)
FutureTechBtn.Font = Enum.Font.GothamBold
FutureTechBtn.TextSize = 12
FutureTechBtn.AutoButtonColor = false
FutureTechBtn.Parent = LightingMainFrame

local FutCorner = Instance.new("UICorner")
FutCorner.CornerRadius = UDim.new(0, 6)
FutCorner.Parent = FutureTechBtn
AddClickSound(FutureTechBtn)

local ShadowMapTechBtn = Instance.new("TextButton")
ShadowMapTechBtn.Size = UDim2.new(0.43, 0, 0, 30)
ShadowMapTechBtn.Position = UDim2.new(0.05, 0, 0, 165)
ShadowMapTechBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
ShadowMapTechBtn.Text = "ShadowMap"
ShadowMapTechBtn.TextColor3 = Color3.fromRGB(240, 240, 240)
ShadowMapTechBtn.Font = Enum.Font.GothamBold
ShadowMapTechBtn.TextSize = 11
ShadowMapTechBtn.AutoButtonColor = false
ShadowMapTechBtn.Parent = LightingMainFrame

local ShadCorner = Instance.new("UICorner")
ShadCorner.CornerRadius = UDim.new(0, 6)
ShadCorner.Parent = ShadowMapTechBtn
AddClickSound(ShadowMapTechBtn)

local CompatTechBtn = Instance.new("TextButton")
CompatTechBtn.Size = UDim2.new(0.43, 0, 0, 30)
CompatTechBtn.Position = UDim2.new(0.52, 0, 0, 165)
CompatTechBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
CompatTechBtn.Text = "Compatibility"
CompatTechBtn.TextColor3 = Color3.fromRGB(240, 240, 240)
CompatTechBtn.Font = Enum.Font.GothamBold
CompatTechBtn.TextSize = 11
CompatTechBtn.AutoButtonColor = false
CompatTechBtn.Parent = LightingMainFrame

local CompCorner = Instance.new("UICorner")
CompCorner.CornerRadius = UDim.new(0, 6)
CompCorner.Parent = CompatTechBtn
AddClickSound(CompatTechBtn)

local FullBrightToggle = Instance.new("TextButton")
FullBrightToggle.Size = UDim2.new(0.9, 0, 0, 32)
FullBrightToggle.Position = UDim2.new(0.05, 0, 0, 205)
FullBrightToggle.BackgroundColor3 = Color3.fromRGB(110, 25, 25)
FullBrightToggle.Text = "FullBright (Убрать темноту): Выкл"
FullBrightToggle.TextColor3 = Color3.fromRGB(240, 240, 240)
FullBrightToggle.Font = Enum.Font.GothamBold
FullBrightToggle.TextSize = 11
FullBrightToggle.AutoButtonColor = false
FullBrightToggle.Parent = LightingMainFrame

local FBendCorner = Instance.new("UICorner")
FBendCorner.CornerRadius = UDim.new(0, 6)
FBendCorner.Parent = FullBrightToggle
AddClickSound(FullBrightToggle)

SoftLightBtn.MouseButton1Click:Connect(function()
    SoftLightBtn.BackgroundColor3 = Color3.fromRGB(20, 110, 50)
    RealisticLightBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
    pcall(function()
        Lighting.Brightness = 2
        Lighting.ClockTime = 14
        Lighting.OutdoorAmbient = Color3.fromRGB(120, 120, 120)
        Lighting.Ambient = Color3.fromRGB(100, 100, 100)
        Lighting.GlobalShadows = true
    end)
end)

RealisticLightBtn.MouseButton1Click:Connect(function()
    RealisticLightBtn.BackgroundColor3 = Color3.fromRGB(20, 110, 50)
    SoftLightBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
    pcall(function()
        Lighting.Brightness = 1.5
        Lighting.ClockTime = 12
        Lighting.OutdoorAmbient = Color3.fromRGB(50, 50, 50)
        Lighting.Ambient = Color3.fromRGB(40, 40, 40)
        Lighting.GlobalShadows = true
        if not Lighting:FindFirstChildOfClass("Atmosphere") then
            local atm = Instance.new("Atmosphere")
            atm.Density = 0.3
            atm.Haze = 2
            atm.Parent = Lighting
        end
    end)
end)

FutureTechBtn.MouseButton1Click:Connect(function()
    FutureTechBtn.BackgroundColor3 = Color3.fromRGB(0, 120, 180)
    ShadowMapTechBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
    CompatTechBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
    pcall(function() Lighting.Technology = Enum.Technology.Future end)
end)

ShadowMapTechBtn.MouseButton1Click:Connect(function()
    ShadowMapTechBtn.BackgroundColor3 = Color3.fromRGB(0, 120, 180)
    FutureTechBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
    CompatTechBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
    pcall(function() Lighting.Technology = Enum.Technology.ShadowMap end)
end)

CompatTechBtn.MouseButton1Click:Connect(function()
    CompatTechBtn.BackgroundColor3 = Color3.fromRGB(0, 120, 180)
    FutureTechBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
    ShadowMapTechBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
    pcall(function() Lighting.Technology = Enum.Technology.Compatibility end)
end)

local FullBrightActive = false
FullBrightToggle.MouseButton1Click:Connect(function()
    FullBrightActive = not FullBrightActive
    FullBrightToggle.Text = "FullBright (Убрать темноту): " .. (FullBrightActive and "Вкл" or "Выкл")
    FullBrightToggle.BackgroundColor3 = FullBrightActive and Color3.fromRGB(20, 110, 50) or Color3.fromRGB(110, 25, 25)
    
    pcall(function()
        if FullBrightActive then
            Lighting.Brightness = 3
            Lighting.ClockTime = 12
            Lighting.OutdoorAmbient = Color3.fromRGB(255, 255, 255)
            Lighting.Ambient = Color3.fromRGB(255, 255, 255)
            Lighting.GlobalShadows = false
        else
            Lighting.Brightness = 2
            Lighting.GlobalShadows = true
        end
    end)
end)


-- МЕНЮ СПИНА
local SpinScreenGui = Instance.new("ScreenGui")
SpinScreenGui.Name = "SpinManagerGui"
SpinScreenGui.Parent = parentGui
SpinScreenGui.ResetOnSpawn = false
SpinScreenGui.Enabled = false

local SpinMainFrame = Instance.new("Frame")
SpinMainFrame.Size = UDim2.new(0, 240, 0, 175)
SpinMainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
SpinMainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
SpinMainFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
SpinMainFrame.BorderSizePixel = 0
SpinMainFrame.Active = true
SpinMainFrame.Draggable = true
SpinMainFrame.Parent = SpinScreenGui
MakeResizable(SpinMainFrame, Vector2.new(200, 150))

local SpinCorner = Instance.new("UICorner")
SpinCorner.CornerRadius = UDim.new(0, 8)
SpinCorner.Parent = SpinMainFrame

local SpinStroke = Instance.new("UIStroke")
SpinStroke.Color = Color3.fromRGB(45, 45, 55)
SpinStroke.Thickness = 1.5
SpinStroke.Parent = SpinMainFrame

local SpinTitle = Instance.new("TextLabel")
SpinTitle.Size = UDim2.new(1, 0, 0, 35)
SpinTitle.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
SpinTitle.BorderSizePixel = 0
SpinTitle.Text = "  Настройки Спина"
SpinTitle.TextColor3 = Color3.fromRGB(240, 240, 255)
SpinTitle.Font = Enum.Font.GothamBold
SpinTitle.TextSize = 14
SpinTitle.TextXAlignment = Enum.TextXAlignment.Left
SpinTitle.Parent = SpinMainFrame

local SpinTitleCorner = Instance.new("UICorner")
SpinTitleCorner.CornerRadius = UDim.new(0, 8)
SpinTitleCorner.Parent = SpinTitle

local SpinTitleCover = Instance.new("Frame")
SpinTitleCover.Size = UDim2.new(1, 0, 0, 5)
SpinTitleCover.Position = UDim2.new(0, 0, 1, -5)
SpinTitleCover.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
SpinTitleCover.BorderSizePixel = 0
SpinTitleCover.Parent = SpinTitle

local SpinToggleBtn = Instance.new("TextButton")
SpinToggleBtn.Size = UDim2.new(0.9, 0, 0, 32)
SpinToggleBtn.Position = UDim2.new(0.05, 0, 0, 45)
SpinToggleBtn.BackgroundColor3 = Color3.fromRGB(110, 25, 25)
SpinToggleBtn.Text = "Спин: Выкл"
SpinToggleBtn.TextColor3 = Color3.fromRGB(240, 240, 240)
SpinToggleBtn.Font = Enum.Font.GothamBold
SpinToggleBtn.TextSize = 12
SpinToggleBtn.AutoButtonColor = false
SpinToggleBtn.Parent = SpinMainFrame

local SpinTglCorner = Instance.new("UICorner")
SpinTglCorner.CornerRadius = UDim.new(0, 6)
SpinTglCorner.Parent = SpinToggleBtn
AddClickSound(SpinToggleBtn)

SpinToggleBtn.MouseButton1Click:Connect(function()
    Spin_Enabled = not Spin_Enabled
    SpinToggleBtn.Text = "Спин: " .. (Spin_Enabled and "Вкл" or "Выкл")
    SpinToggleBtn.BackgroundColor3 = Spin_Enabled and Color3.fromRGB(20, 110, 50) or Color3.fromRGB(110, 25, 25)
end)

local SpinSpeedLabel = Instance.new("TextLabel")
SpinSpeedLabel.Size = UDim2.new(0.9, 0, 0, 18)
SpinSpeedLabel.Position = UDim2.new(0.05, 0, 0, 88)
SpinSpeedLabel.BackgroundTransparency = 1
SpinSpeedLabel.Text = "Скорость вращения:"
SpinSpeedLabel.TextColor3 = Color3.fromRGB(200, 200, 220)
SpinSpeedLabel.Font = Enum.Font.Gotham
SpinSpeedLabel.TextSize = 11
SpinSpeedLabel.TextXAlignment = Enum.TextXAlignment.Left
SpinSpeedLabel.Parent = SpinMainFrame

local SpinSpeedBox = Instance.new("TextBox")
SpinSpeedBox.Size = UDim2.new(0.9, 0, 0, 30)
SpinSpeedBox.Position = UDim2.new(0.05, 0, 0, 108)
SpinSpeedBox.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
SpinSpeedBox.TextColor3 = Color3.fromRGB(255, 255, 255)
SpinSpeedBox.Text = tostring(Spin_Speed)
SpinSpeedBox.Font = Enum.Font.Gotham
SpinSpeedBox.TextSize = 12
SpinSpeedBox.Parent = SpinMainFrame

local SpinBoxCorner = Instance.new("UICorner")
SpinBoxCorner.CornerRadius = UDim.new(0, 6)
SpinBoxCorner.Parent = SpinSpeedBox

SpinSpeedBox.FocusLost:Connect(function()
    local val = tonumber(SpinSpeedBox.Text)
    if val then
        Spin_Speed = val
    else
        SpinSpeedBox.Text = tostring(Spin_Speed)
    end
end)


-- МЕНЮ АНИМАЦИЙ
local AnimScreenGui = Instance.new("ScreenGui")
AnimScreenGui.Name = "AnimManagerGui"
AnimScreenGui.Parent = parentGui
AnimScreenGui.ResetOnSpawn = false
AnimScreenGui.Enabled = false

local AnimMainFrame = Instance.new("Frame")
AnimMainFrame.Size = UDim2.new(0, 250, 0, 460)
AnimMainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
AnimMainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
AnimMainFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
AnimMainFrame.BorderSizePixel = 0
AnimMainFrame.Active = true
AnimMainFrame.Draggable = true
AnimMainFrame.Parent = AnimScreenGui
MakeResizable(AnimMainFrame, Vector2.new(220, 300))

local AnimCorner = Instance.new("UICorner")
AnimCorner.CornerRadius = UDim.new(0, 8)
AnimCorner.Parent = AnimMainFrame

local AnimStroke = Instance.new("UIStroke")
AnimStroke.Color = Color3.fromRGB(45, 45, 55)
AnimStroke.Thickness = 1.5
AnimStroke.Parent = AnimMainFrame

local AnimTitle = Instance.new("TextLabel")
AnimTitle.Size = UDim2.new(1, 0, 0, 35)
AnimTitle.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
AnimTitle.BorderSizePixel = 0
AnimTitle.Text = "  Менеджер Анимаций"
AnimTitle.TextColor3 = Color3.fromRGB(240, 240, 255)
AnimTitle.Font = Enum.Font.GothamBold
AnimTitle.TextSize = 14
AnimTitle.TextXAlignment = Enum.TextXAlignment.Left
AnimTitle.Parent = AnimMainFrame

local AnimTitleCorner = Instance.new("UICorner")
AnimTitleCorner.CornerRadius = UDim.new(0, 8)
AnimTitleCorner.Parent = AnimTitle

local AnimTitleCover = Instance.new("Frame")
AnimTitleCover.Size = UDim2.new(1, 0, 0, 5)
AnimTitleCover.Position = UDim2.new(0, 0, 1, -5)
AnimTitleCover.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
AnimTitleCover.BorderSizePixel = 0
AnimTitleCover.Parent = AnimTitle

local AnimScrolling = Instance.new("ScrollingFrame")
AnimScrolling.Size = UDim2.new(1, 0, 1, -35)
AnimScrolling.Position = UDim2.new(0, 0, 0, 35)
AnimScrolling.BackgroundTransparency = 1
AnimScrolling.CanvasSize = UDim2.new(0, 0, 0, 580)
AnimScrolling.ScrollBarThickness = 4
AnimScrolling.ScrollBarImageColor3 = Color3.fromRGB(80, 80, 100)
AnimScrolling.Parent = AnimMainFrame

local animBoxes = {}
local animTypes = {"Walk", "Run", "Jump", "Fall", "Climb", "Idle"}
local boxY = 10

for _, animName in ipairs(animTypes) do
    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(0.9, 0, 0, 16)
    label.Position = UDim2.new(0.05, 0, 0, boxY)
    label.BackgroundTransparency = 1
    label.Text = animName .. " ID:"
    label.TextColor3 = Color3.fromRGB(200, 200, 220)
    label.Font = Enum.Font.Gotham
    label.TextSize = 11
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = AnimScrolling
    boxY = boxY + 18

    local box = Instance.new("TextBox")
    box.Size = UDim2.new(0.9, 0, 0, 28)
    box.Position = UDim2.new(0.05, 0, 0, boxY)
    box.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
    box.TextColor3 = Color3.fromRGB(255, 255, 255)
    box.PlaceholderText = "rbxassetid://..."
    box.PlaceholderColor3 = Color3.fromRGB(120, 120, 140)
    box.Text = ""
    box.Font = Enum.Font.Gotham
    box.TextSize = 12
    box.Parent = AnimScrolling
    
    local bCorner = Instance.new("UICorner")
    bCorner.CornerRadius = UDim.new(0, 6)
    bCorner.Parent = box
    
    animBoxes[animName:lower()] = box
    boxY = boxY + 34
end

local ApplyAnimButton = Instance.new("TextButton")
ApplyAnimButton.Size = UDim2.new(0.9, 0, 0, 32)
ApplyAnimButton.Position = UDim2.new(0.05, 0, 0, boxY)
ApplyAnimButton.BackgroundColor3 = Color3.fromRGB(20, 100, 50)
ApplyAnimButton.Text = "Применить анимации"
ApplyAnimButton.TextColor3 = Color3.fromRGB(240, 240, 240)
ApplyAnimButton.Font = Enum.Font.GothamBold
ApplyAnimButton.TextSize = 12
ApplyAnimButton.AutoButtonColor = false
ApplyAnimButton.Parent = AnimScrolling

local AppCorner = Instance.new("UICorner")
AppCorner.CornerRadius = UDim.new(0, 6)
AppCorner.Parent = ApplyAnimButton
AddClickSound(ApplyAnimButton)
boxY = boxY + 40

local PresetNameLabel = Instance.new("TextLabel")
PresetNameLabel.Size = UDim2.new(0.9, 0, 0, 16)
PresetNameLabel.Position = UDim2.new(0.05, 0, 0, boxY)
PresetNameLabel.BackgroundTransparency = 1
PresetNameLabel.Text = "Название пресета:"
PresetNameLabel.TextColor3 = Color3.fromRGB(200, 200, 220)
PresetNameLabel.Font = Enum.Font.Gotham
PresetNameLabel.TextSize = 11
PresetNameLabel.TextXAlignment = Enum.TextXAlignment.Left
PresetNameLabel.Parent = AnimScrolling
boxY = boxY + 18

local PresetNameBox = Instance.new("TextBox")
PresetNameBox.Size = UDim2.new(0.9, 0, 0, 28)
PresetNameBox.Position = UDim2.new(0.05, 0, 0, boxY)
PresetNameBox.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
PresetNameBox.TextColor3 = Color3.fromRGB(255, 255, 255)
PresetNameBox.Text = "MyPreset"
PresetNameBox.Font = Enum.Font.Gotham
PresetNameBox.TextSize = 12
PresetNameBox.Parent = AnimScrolling

local PreCorner = Instance.new("UICorner")
PreCorner.CornerRadius = UDim.new(0, 6)
PreCorner.Parent = PresetNameBox
boxY = boxY + 34

local SavePresetButton = Instance.new("TextButton")
SavePresetButton.Size = UDim2.new(0.9, 0, 0, 32)
SavePresetButton.Position = UDim2.new(0.05, 0, 0, boxY)
SavePresetButton.BackgroundColor3 = Color3.fromRGB(50, 50, 100)
SavePresetButton.Text = "Сохранить пресет"
SavePresetButton.TextColor3 = Color3.fromRGB(240, 240, 240)
SavePresetButton.Font = Enum.Font.GothamBold
SavePresetButton.TextSize = 12
SavePresetButton.AutoButtonColor = false
SavePresetButton.Parent = AnimScrolling

local SavePreCorner = Instance.new("UICorner")
SavePreCorner.CornerRadius = UDim.new(0, 6)
SavePreCorner.Parent = SavePresetButton
AddClickSound(SavePresetButton)
boxY = boxY + 40

local ListTitle = Instance.new("TextLabel")
ListTitle.Size = UDim2.new(0.9, 0, 0, 16)
ListTitle.Position = UDim2.new(0.05, 0, 0, boxY)
ListTitle.BackgroundTransparency = 1
ListTitle.Text = "Сохраненные пресеты:"
ListTitle.TextColor3 = Color3.fromRGB(180, 180, 200)
ListTitle.Font = Enum.Font.GothamBold
ListTitle.TextSize = 11
ListTitle.TextXAlignment = Enum.TextXAlignment.Left
ListTitle.Parent = AnimScrolling
boxY = boxY + 20

local PresetsContainer = Instance.new("ScrollingFrame")
PresetsContainer.Size = UDim2.new(0.9, 0, 0, 100)
PresetsContainer.Position = UDim2.new(0.05, 0, 0, boxY)
PresetsContainer.BackgroundColor3 = Color3.fromRGB(25, 25, 32)
PresetsContainer.BorderSizePixel = 0
PresetsContainer.CanvasSize = UDim2.new(0, 0, 0, 0)
PresetsContainer.ScrollBarThickness = 3
PresetsContainer.Parent = AnimScrolling

local PresetsContainerCorner = Instance.new("UICorner")
PresetsContainerCorner.CornerRadius = UDim.new(0, 6)
PresetsContainerCorner.Parent = PresetsContainer


-- МЕНЕДЖЕР ОБЪЕКТОВ
local ObjScreenGui = Instance.new("ScreenGui")
ObjScreenGui.Name = "ObjManagerGui"
ObjScreenGui.Parent = parentGui
ObjScreenGui.ResetOnSpawn = false
ObjScreenGui.Enabled = false

local ObjMainFrame = Instance.new("Frame")
ObjMainFrame.Size = UDim2.new(0, 250, 0, 320)
ObjMainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
ObjMainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
ObjMainFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
ObjMainFrame.BorderSizePixel = 0
ObjMainFrame.Active = true
ObjMainFrame.Draggable = true
ObjMainFrame.Parent = ObjScreenGui
MakeResizable(ObjMainFrame, Vector2.new(220, 250))

local ObjCorner = Instance.new("UICorner")
ObjCorner.CornerRadius = UDim.new(0, 8)
ObjCorner.Parent = ObjMainFrame

local ObjStroke = Instance.new("UIStroke")
ObjStroke.Color = Color3.fromRGB(45, 45, 55)
ObjStroke.Thickness = 1.5
ObjStroke.Parent = ObjMainFrame

local ObjTitle = Instance.new("TextLabel")
ObjTitle.Size = UDim2.new(1, 0, 0, 35)
ObjTitle.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
ObjTitle.BorderSizePixel = 0
ObjTitle.Text = "  Менеджер Объектов"
ObjTitle.TextColor3 = Color3.fromRGB(240, 240, 255)
ObjTitle.Font = Enum.Font.GothamBold
ObjTitle.TextSize = 14
ObjTitle.TextXAlignment = Enum.TextXAlignment.Left
ObjTitle.Parent = ObjMainFrame

local ObjTitleCorner = Instance.new("UICorner")
ObjTitleCorner.CornerRadius = UDim.new(0, 8)
ObjTitleCorner.Parent = ObjTitle

local ObjTitleCover = Instance.new("Frame")
ObjTitleCover.Size = UDim2.new(1, 0, 0, 5)
ObjTitleCover.Position = UDim2.new(0, 0, 1, -5)
ObjTitleCover.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
ObjTitleCover.BorderSizePixel = 0
ObjTitleCover.Parent = ObjTitle

local ObjInputBox = Instance.new("TextBox")
ObjInputBox.Size = UDim2.new(0.9, 0, 0, 32)
ObjInputBox.Position = UDim2.new(0.05, 0, 0, 45)
ObjInputBox.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
ObjInputBox.TextColor3 = Color3.fromRGB(255, 255, 255)
ObjInputBox.PlaceholderText = "Введите имя объекта..."
ObjInputBox.PlaceholderColor3 = Color3.fromRGB(120, 120, 140)
ObjInputBox.Text = ""
ObjInputBox.Font = Enum.Font.Gotham
ObjInputBox.TextSize = 12
ObjInputBox.Parent = ObjMainFrame

local ObjBoxCorner = Instance.new("UICorner")
ObjBoxCorner.CornerRadius = UDim.new(0, 6)
ObjBoxCorner.Parent = ObjInputBox

local TPObjButton = Instance.new("TextButton")
TPObjButton.Size = UDim2.new(0.9, 0, 0, 32)
TPObjButton.Position = UDim2.new(0.05, 0, 0, 85)
TPObjButton.BackgroundColor3 = Color3.fromRGB(0, 100, 150)
TPObjButton.Text = "Телепорт к объекту"
TPObjButton.TextColor3 = Color3.fromRGB(240, 240, 240)
TPObjButton.Font = Enum.Font.GothamBold
TPObjButton.TextSize = 12
TPObjButton.AutoButtonColor = false
TPObjButton.Parent = ObjMainFrame

local TPObjCorner = Instance.new("UICorner")
TPObjCorner.CornerRadius = UDim.new(0, 6)
TPObjCorner.Parent = TPObjButton
AddClickSound(TPObjButton)

local ESPObjToggle = Instance.new("TextButton")
ESPObjToggle.Size = UDim2.new(0.9, 0, 0, 32)
ESPObjToggle.Position = UDim2.new(0.05, 0, 0, 125)
ESPObjToggle.BackgroundColor3 = Color3.fromRGB(110, 25, 25)
ESPObjToggle.Text = "ESP Объекта: Выкл"
ESPObjToggle.TextColor3 = Color3.fromRGB(240, 240, 240)
ESPObjToggle.Font = Enum.Font.GothamBold
ESPObjToggle.TextSize = 12
ESPObjToggle.AutoButtonColor = false
ESPObjToggle.Parent = ObjMainFrame

local ESPObjCorner = Instance.new("UICorner")
ESPObjCorner.CornerRadius = UDim.new(0, 6)
ESPObjCorner.Parent = ESPObjToggle
AddClickSound(ESPObjToggle)

local PickModeToggle = Instance.new("TextButton")
PickModeToggle.Size = UDim2.new(0.9, 0, 0, 32)
PickModeToggle.Position = UDim2.new(0.05, 0, 0, 165)
PickModeToggle.BackgroundColor3 = Color3.fromRGB(110, 25, 25)
PickModeToggle.Text = "Режим выбора по клику: Выкл"
PickModeToggle.TextColor3 = Color3.fromRGB(240, 240, 240)
PickModeToggle.Font = Enum.Font.GothamBold
PickModeToggle.TextSize = 11
PickModeToggle.AutoButtonColor = false
PickModeToggle.Parent = ObjMainFrame

local PickCorner = Instance.new("UICorner")
PickCorner.CornerRadius = UDim.new(0, 6)
PickCorner.Parent = PickModeToggle
AddClickSound(PickModeToggle)

local DexPlusButton = Instance.new("TextButton")
DexPlusButton.Size = UDim2.new(0.9, 0, 0, 32)
DexPlusButton.Position = UDim2.new(0.05, 0, 0, 205)
DexPlusButton.BackgroundColor3 = Color3.fromRGB(90, 35, 140)
DexPlusButton.Text = "Открыть Dex++"
DexPlusButton.TextColor3 = Color3.fromRGB(240, 240, 240)
DexPlusButton.Font = Enum.Font.GothamBold
DexPlusButton.TextSize = 12
DexPlusButton.AutoButtonColor = false
DexPlusButton.Parent = ObjMainFrame

local DexCorner = Instance.new("UICorner")
DexCorner.CornerRadius = UDim.new(0, 6)
DexCorner.Parent = DexPlusButton
AddClickSound(DexPlusButton)

DexPlusButton.MouseButton1Click:Connect(function()
    pcall(function()
        loadstring(game:HttpGet("https://github.com/AZYsGithub/DexPlusPlus/releases/latest/download/out.lua"))()
    end)
end)

local ObjInfoLabel = Instance.new("TextLabel")
ObjInfoLabel.Size = UDim2.new(0.9, 0, 0, 45)
ObjInfoLabel.Position = UDim2.new(0.05, 0, 0, 248)
ObjInfoLabel.BackgroundTransparency = 1
ObjInfoLabel.Text = "Клик по точной детали выбирает ее имя в поле."
ObjInfoLabel.TextColor3 = Color3.fromRGB(150, 150, 170)
ObjInfoLabel.Font = Enum.Font.Gotham
ObjInfoLabel.TextSize = 11
ObjInfoLabel.TextWrapped = true
ObjInfoLabel.Parent = ObjMainFrame

local function RefreshPresetList()
    for _, child in ipairs(PresetsContainer:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end
    if not listfiles then return end
    local success, files = pcall(function() return listfiles("") end)
    if not success or not files then return end
    local posY = 2
    local totalHeight = 0
    for _, filePath in ipairs(files) do
        if filePath:match("AnimPreset_.*%.txt$") then
            local fileName = filePath:match("([^/\\]+)$")
            local presetName = fileName:match("AnimPreset_(.+)%.txt$")
            if presetName then
                local btn = Instance.new("TextButton")
                btn.Size = UDim2.new(1, -4, 0, 26)
                btn.Position = UDim2.new(0, 2, 0, posY)
                btn.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
                btn.Text = "  " .. presetName
                btn.TextColor3 = Color3.fromRGB(240, 240, 240)
                btn.Font = Enum.Font.Gotham
                btn.TextSize = 11
                btn.TextXAlignment = Enum.TextXAlignment.Left
                btn.AutoButtonColor = false
                btn.Parent = PresetsContainer
                
                local bBtnCorner = Instance.new("UICorner")
                bBtnCorner.CornerRadius = UDim.new(0, 4)
                bBtnCorner.Parent = btn
                
                AddClickSound(btn)
                
                btn.MouseButton1Click:Connect(function()
                    local readSuccess, content = pcall(function() return readfile(fileName) end)
                    if readSuccess and content then
                        local decodeSuccess, decoded = pcall(function() return HttpService:JSONDecode(content) end)
                        if decodeSuccess and type(decoded) == "table" then
                            for animName, box in pairs(animBoxes) do
                                if decoded[animName] then box.Text = tostring(decoded[animName]) end
                            end
                            PresetNameBox.Text = presetName
                            ShowNotification("Успех", "Пресет '" .. presetName .. "' загружен!")
                        end
                    end
                end)
                posY = posY + 28
                totalHeight = totalHeight + 28
            end
        end
    end
    PresetsContainer.CanvasSize = UDim2.new(0, 0, 0, totalHeight)
end

SavePresetButton.MouseButton1Click:Connect(function()
    if not writefile then ShowNotification("Ошибка", "Инжектор не поддерживает writefile!") return end
    local name = PresetNameBox.Text
    if name == "" then ShowNotification("Ошибка", "Введите название пресета!") return end
    local data = {}
    for animName, box in pairs(animBoxes) do data[animName] = box.Text end
    local success, encoded = pcall(function() return HttpService:JSONEncode(data) end)
    if success then
        writefile("AnimPreset_" .. name .. ".txt", encoded)
        ShowNotification("Успех", "Пресет '" .. name .. "' сохранен!")
        RefreshPresetList()
    else
        ShowNotification("Ошибка", "Не удалось закодировать пресет.")
    end
end)

task.spawn(RefreshPresetList)

ApplyAnimButton.MouseButton1Click:Connect(function()
    local char = LocalPlayer.Character
    if not char then ShowNotification("Ошибка", "Персонаж не найден!") return end
    local humanoid = char:FindFirstChildOfClass("Humanoid")
    local animate = char:FindFirstChild("Animate")
    if not humanoid or not animate then ShowNotification("Ошибка", "Анимации недоступны!") return end

    for animName, box in pairs(animBoxes) do
        local idText = box.Text
        if idText ~= "" and idText:match("%d+") then
            local targetValue = animate:FindFirstChild(animName)
            if targetValue then
                for _, animObj in ipairs(targetValue:GetChildren()) do
                    if animObj:IsA("Animation") then animObj.AnimationId = idText end
                end
            end
        end
    end
    pcall(function()
        animate.Disabled = true
        task.wait(0.05)
        animate.Disabled = false
    end)
    ShowNotification("Анимации", "Анимации успешно применены!")
end)

local function FindObjectInWorkspace(name)
    if name == "" then return nil end
    local found = workspace:FindFirstChild(name, true)
    return found
end

local function UpdateObjHighlight()
    if ActiveObjHighlight then
        ActiveObjHighlight:Destroy()
        ActiveObjHighlight = nil
    end
    
    if not ObjESP_Enabled then return end
    
    TargetObjectName = ObjInputBox.Text
    local obj = FindObjectInWorkspace(TargetObjectName)
    if obj then
        local targetPart = obj
        if obj:IsA("Model") then
            targetPart = obj.PrimaryPart or obj:FindFirstChildOfClass("BasePart")
        end
        if targetPart and targetPart:IsA("BasePart") then
            ActiveObjHighlight = Instance.new("Highlight")
            ActiveObjHighlight.Name = "ObjManagerHighlight"
            ActiveObjHighlight.FillColor = Color3.fromRGB(0, 255, 255)
            ActiveObjHighlight.FillTransparency = 0.5
            ActiveObjHighlight.OutlineColor = Color3.fromRGB(255, 255, 255)
            ActiveObjHighlight.Parent = obj
        end
    end
end

TPObjButton.MouseButton1Click:Connect(function()
    TargetObjectName = ObjInputBox.Text
    local obj = FindObjectInWorkspace(TargetObjectName)
    if not obj then
        ShowNotification("Ошибка", "Объект '" .. TargetObjectName .. "' не найден в workspace!")
        return
    end
    
    local char = LocalPlayer.Character
    if not char or not char:FindFirstChild("HumanoidRootPart") then return end
    
    local targetPart = obj
    if obj:IsA("Model") then
        targetPart = obj.PrimaryPart or obj:FindFirstChildOfClass("BasePart")
    end
    
    if targetPart and targetPart:IsA("BasePart") then
        char.HumanoidRootPart.CFrame = targetPart.CFrame + Vector3.new(0, 3, 0)
        ShowNotification("Успех", "Телепортация к " .. TargetObjectName)
    else
        ShowNotification("Ошибка", "У объекта нет физической части (BasePart)!")
    end
end)

ESPObjToggle.MouseButton1Click:Connect(function()
    ObjESP_Enabled = not ObjESP_Enabled
    ESPObjToggle.Text = "ESP Объекта: " .. (ObjESP_Enabled and "Вкл" or "Выкл")
    ESPObjToggle.BackgroundColor3 = ObjESP_Enabled and Color3.fromRGB(20, 110, 50) or Color3.fromRGB(110, 25, 25)
    UpdateObjHighlight()
end)

PickModeToggle.MouseButton1Click:Connect(function()
    ObjPickMode = not ObjPickMode
    PickModeToggle.Text = "Режим выбора по клику: " .. (ObjPickMode and "Вкл" or "Выкл")
    PickModeToggle.BackgroundColor3 = ObjPickMode and Color3.fromRGB(20, 110, 50) or Color3.fromRGB(110, 25, 25)
end)

Mouse.Button1Down:Connect(function()
    if MouseOverMenu or not ObjPickMode then return end
    
    local target = Mouse.Target
    if target then
        local nameToUse = target.Name
        ObjInputBox.Text = nameToUse
        ShowNotification("Выбрано", "Точный объект: " .. nameToUse)
        
        if ObjESP_Enabled then
            UpdateObjHighlight()
        end
    end
end)

UserInputService.InputBegan:Connect(function(input, processed)
    if BindingState then
        if input.UserInputType == Enum.UserInputType.Keyboard then
            if BindingState == "Save" then
                SaveKey = input.KeyCode
                SaveKeyButton.Text = "Клавиша сохранения: " .. SaveKey.Name
            elseif BindingState == "Teleport" then
                TeleportKey = input.KeyCode
                TPKeyButton.Text = "Клавиша телепорта: " .. TeleportKey.Name
            end
            BindingState = nil
            return
        end
    end

    if processed then return end

    if input.KeyCode == SaveKey then
        local char = LocalPlayer.Character
        if char and char:FindFirstChild("HumanoidRootPart") then SavedWaypoint = char.HumanoidRootPart.CFrame end
    elseif input.KeyCode == TeleportKey then
        local char = LocalPlayer.Character
        if char and char:FindFirstChild("HumanoidRootPart") and SavedWaypoint then char.HumanoidRootPart.CFrame = SavedWaypoint end
    elseif input.KeyCode == Enum.KeyCode.E then 
        IsEPressed = true
    elseif input.KeyCode == Enum.KeyCode.Q then 
        IsQPressed = true
    elseif input.KeyCode == Enum.KeyCode.R and ResetEnabled_State then
        local char = LocalPlayer.Character
        if char then
            local humanoid = char:FindFirstChildOfClass("Humanoid")
            if humanoid then humanoid:TakeDamage(humanoid.MaxHealth + 9999) end
        end
    elseif input.KeyCode == Enum.KeyCode.X and CameraLockEnabled and not MouseOverMenu then
        if Mouse.Target then
            local model = Mouse.Target.Parent
            if model then
                local humanoid = model:FindFirstChildOfClass("Humanoid")
                if humanoid then Camera.CameraSubject = humanoid end
            end
        end
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.KeyCode == Enum.KeyCode.E then IsEPressed = false
    elseif input.KeyCode == Enum.KeyCode.Q then IsQPressed = false end
end)

task.spawn(function()
    while true do
        task.wait(0.5)
        if ResetEnabled_State then
            pcall(function()
                StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.ResetButton, true)
            end)
        end
    end
end)

local function SetupESPBillboard(rootPart)
    local billboard = Instance.new("BillboardGui")
    billboard.Size = UDim2.new(0, 200, 0, 45)
    billboard.AlwaysOnTop = true
    billboard.ExtentsOffset = Vector3.new(0, 3, 0)
    billboard.Parent = rootPart
    
    local textLabel = Instance.new("TextLabel")
    textLabel.Name = "TagText"
    textLabel.Size = UDim2.new(1, 0, 0, 24)
    textLabel.BackgroundTransparency = 1
    textLabel.Font = Enum.Font.SourceSansBold
    textLabel.TextSize = 12
    textLabel.Parent = billboard
    
    local barBg = Instance.new("Frame")
    barBg.Name = "HPBarBackground"
    barBg.Size = UDim2.new(0.85, 0, 0, 4)
    barBg.Position = UDim2.new(0.075, 0, 0, 26)
    barBg.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
    barBg.BorderSizePixel = 0
    barBg.Parent = billboard
    
    local cornerBg = Instance.new("UICorner")
    cornerBg.CornerRadius = UDim.new(1, 0)
    cornerBg.Parent = barBg
    
    local strokeBg = Instance.new("UIStroke")
    strokeBg.Color = Color3.fromRGB(60, 60, 60)
    strokeBg.Thickness = 1
    strokeBg.Parent = barBg
    
    local barFill = Instance.new("Frame")
    barFill.Name = "HPBarFill"
    barFill.Size = UDim2.new(1, 0, 1, 0)
    barFill.BackgroundColor3 = Color3.fromRGB(0, 255, 0)
    barFill.BorderSizePixel = 0
    barFill.Parent = barBg
    
    local cornerFill = Instance.new("UICorner")
    cornerFill.CornerRadius = UDim.new(1, 0)
    cornerFill.Parent = barFill
    
    return billboard
end

local function ClearPlayerESP(character)
    DeathTimes[character] = nil
    if character:FindFirstChild("PlayerESP_Highlight") then character.PlayerESP_Highlight:Destroy() end
    local root = character:FindFirstChild("HumanoidRootPart") or character:FindFirstChildOfClass("BasePart")
    if root and root:FindFirstChild("PlayerESP_Tag") then root.PlayerESP_Tag:Destroy() end
end

local function ApplyPlayerESP(player)
    if player == LocalPlayer or not player.Character then return end
    local character = player.Character
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if not humanoid then return end
    
    local rootPart = character:FindFirstChild("HumanoidRootPart") or character:FindFirstChildOfClass("BasePart")
    if not rootPart then return end
    
    local isAlive = humanoid.Health > 0
    if not isAlive then
        if not DeathTimes[character] then DeathTimes[character] = tick() end
    else
        DeathTimes[character] = nil
    end
    
    local highlight = character:FindFirstChild("PlayerESP_Highlight")
    if not highlight and PlayerESP_Enabled and Show_Highlight then
        highlight = Instance.new("Highlight")
        highlight.Name = "PlayerESP_Highlight"
        highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
        highlight.Parent = character
    elseif highlight and (not PlayerESP_Enabled or not Show_Highlight) then
        highlight:Destroy()
        highlight = nil
    end
    
    local billboard = rootPart:FindFirstChild("PlayerESP_Tag")
    if not billboard and PlayerESP_Enabled then
        billboard = SetupESPBillboard(rootPart)
        billboard.Name = "PlayerESP_Tag"
    end
    
    if not PlayerESP_Enabled then
        ClearPlayerESP(character)
        return
    end
    
    local health = math.clamp(humanoid.Health, 0, humanoid.MaxHealth)
    local maxHealth = math.max(humanoid.MaxHealth, 1)
    local hpPercent = health / maxHealth
    
    local themeColor = Color3.fromRGB(255 * (1 - hpPercent), 255 * hpPercent, 0)
    if not isAlive then themeColor = Color3.fromRGB(255, 0, 0) end
    local statusText = isAlive and "[ЖИВ]" or "[МЕРТВ]"
    
    local isFriend = false
    pcall(function()
        isFriend = LocalPlayer:IsFriendsWith(player.UserId)
    end)
    local friendText = isFriend and "[Друг] " or ""
    
    if highlight then
        highlight.FillColor = themeColor
        highlight.FillTransparency = 0.6
    end
    
    if billboard then
        local tLabel = billboard:FindFirstChild("TagText")
        if tLabel then
            tLabel.Visible = Show_Text
            if Show_Text then
                tLabel.TextColor3 = themeColor
                tLabel.Text = string.format("[P] %s%s (@%s) | %d/%d %s", friendText, player.DisplayName, player.Name, math.floor(health), math.floor(maxHealth), statusText)
            end
        end
        
        local barBg = billboard:FindFirstChild("HPBarBackground")
        if barBg then
            local shouldHideBar = (not Show_HPBar) or (not isAlive and DeathTimes[character] and (tick() - DeathTimes[character] > 3))
            barBg.Visible = not shouldHideBar
            
            if not shouldHideBar then
                local barFill = barBg:FindFirstChild("HPBarFill")
                if barFill then
                    barFill.Size = UDim2.new(hpPercent, 0, 1, 0)
                    barFill.BackgroundColor3 = themeColor
                end
            end
        end
    end
end

function UpdatePlayerESPState()
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and player.Character then
            if PlayerESP_Enabled then ApplyPlayerESP(player) else ClearPlayerESP(player.Character) end
        end
    end
end

local function ClearNpcESP(model)
    DeathTimes[model] = nil
    if model:FindFirstChild("NpcESP_Highlight") then model.NpcESP_Highlight:Destroy() end
    local root = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChildOfClass("BasePart")
    if root and root:FindFirstChild("NpcESP_Tag") then root.NpcESP_Tag:Destroy() end
end

local function ApplyNpcESP(model)
    local humanoid = model:FindFirstChildOfClass("Humanoid")
    if not humanoid or Players:GetPlayerFromCharacter(model) then ClearNpcESP(model) return end
    
    local rootPart = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChildOfClass("BasePart")
    if not rootPart then return end
    
    local isAlive = humanoid.Health > 0
    if not isAlive then
        if not DeathTimes[model] then DeathTimes[model] = tick() end
    else
        DeathTimes[model] = nil
    end
    
    local highlight = model:FindFirstChild("NpcESP_Highlight")
    if not highlight and NpcESP_Enabled and Show_Highlight then
        highlight = Instance.new("Highlight")
        highlight.Name = "NpcESP_Highlight"
        highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
        highlight.Parent = model
    elseif highlight and (not NpcESP_Enabled or not Show_Highlight) then
        highlight:Destroy()
        highlight = nil
    end
    
    local billboard = rootPart:FindFirstChild("NpcESP_Tag")
    if not billboard and NpcESP_Enabled then
        billboard = SetupESPBillboard(rootPart)
        billboard.Name = "NpcESP_Tag"
    end
    
    if not NpcESP_Enabled then
        ClearNpcESP(model)
        return
    end
    
    local health = math.clamp(humanoid.Health, 0, humanoid.MaxHealth)
    local maxHealth = math.max(humanoid.MaxHealth, 1)
    local hpPercent = health / maxHealth
    
    local themeColor = Color3.fromRGB(255 * (1 - hpPercent), 255 * hpPercent, 0)
    if not isAlive then themeColor = Color3.fromRGB(255, 0, 0) end
    local statusText = isAlive and "[ЖИВ]" or "[МЕРТВ]"
    
    if highlight then
        highlight.FillColor = themeColor
        highlight.FillTransparency = 0.6
    end
    
    if billboard then
        local tLabel = billboard:FindFirstChild("TagText")
        if tLabel then
            tLabel.Visible = Show_Text
            if Show_Text then
                tLabel.TextColor3 = themeColor
                tLabel.Text = string.format("%s | %d/%d %s", model.Name, math.floor(health), math.floor(maxHealth), statusText)
            end
        end
        
        local barBg = billboard:FindFirstChild("HPBarBackground")
        if barBg then
            local shouldHideBar = (not Show_HPBar) or (not isAlive and DeathTimes[model] and (tick() - DeathTimes[model] > 3))
            barBg.Visible = not shouldHideBar
            
            if not shouldHideBar then
                local barFill = barBg:FindFirstChild("HPBarFill")
                if barFill then
                    barFill.Size = UDim2.new(hpPercent, 0, 1, 0)
                    barFill.BackgroundColor3 = themeColor
                end
            end
        end
    end
end

function UpdateNpcESPState()
    for _, desc in ipairs(workspace:GetDescendants()) do
        if desc:IsA("Model") and desc:FindFirstChildOfClass("Humanoid") then
            if NpcESP_Enabled then ApplyNpcESP(desc) else ClearNpcESP(desc) end
        end
    end
end

local function GetClosestTarget()
    local closestTarget = nil
    local shortestDistance = math.huge
    local mousePos = Vector2.new(Mouse.X, Mouse.Y)

    if Aimbot_Players then
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LocalPlayer and player.Character then
                local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
                local rootPart = player.Character:FindFirstChild("Head") or player.Character:FindFirstChild("HumanoidRootPart")
                if humanoid and humanoid.Health > 0 and rootPart then
                    local screenPos, onScreen = Camera:WorldToViewportPoint(rootPart.Position)
                    if onScreen then
                        local distance = (Vector2.new(screenPos.X, screenPos.Y) - mousePos).Magnitude
                        if distance < shortestDistance then
                            shortestDistance = distance
                            closestTarget = rootPart
                        end
                    end
                end
            end
        end
    end

    if Aimbot_Npc then
        for _, desc in ipairs(workspace:GetDescendants()) do
            if desc:IsA("Model") and desc:FindFirstChildOfClass("Humanoid") and not Players:GetPlayerFromCharacter(desc) then
                local humanoid = desc:FindFirstChildOfClass("Humanoid")
                local rootPart = desc:FindFirstChild("Head") or desc:FindFirstChild("HumanoidRootPart")
                if humanoid and humanoid.Health > 0 and rootPart then
                    local screenPos, onScreen = Camera:WorldToViewportPoint(rootPart.Position)
                    if onScreen then
                        local distance = (Vector2.new(screenPos.X, screenPos.Y) - mousePos).Magnitude
                        if distance < shortestDistance then
                            shortestDistance = distance
                            closestTarget = rootPart
                        end
                    end
                end
            end
        end
    end

    return closestTarget
end

task.spawn(function()
    while true do
        task.wait(0.1)
        if PlayerESP_Enabled then
            for _, player in ipairs(Players:GetPlayers()) do
                if player ~= LocalPlayer and player.Character then ApplyPlayerESP(player) end
            end
        end
        if NpcESP_Enabled then UpdateNpcESPState() end
        if ObjESP_Enabled then UpdateObjHighlight() end
    end
end)

RunService.RenderStepped:Connect(function(dt)
    if Noclip_Enabled then
        local char = LocalPlayer.Character
        if char then
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") then
                    part.CanCollide = false
                end
            end
        end
    end

    if (Aimbot_Players or Aimbot_Npc) and UserInputService:IsMouseButtonPressed(Aimbot_Key) then
        local target = GetClosestTarget()
        if target then
            local targetPos = target.Position
            Camera.CFrame = Camera.CFrame:Lerp(CFrame.new(Camera.CFrame.Position, targetPos), Aimbot_Smoothness)
        end
    end

    local character = LocalPlayer.Character
    if not character then return end
    local rootPart = character:FindFirstChild("HumanoidRootPart")
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if not rootPart or not humanoid then return end

    local spinAtt = rootPart:FindFirstChild("CustomSpinAttachment")
    local spinAV = rootPart:FindFirstChild("CustomSpinAngularVelocity")
    if Spin_Enabled then
        if not spinAV then
            spinAtt = Instance.new("Attachment")
            spinAtt.Name = "CustomSpinAttachment"
            spinAtt.Parent = rootPart
            
            spinAV = Instance.new("BodyAngularVelocity")
            spinAV.Name = "CustomSpinAngularVelocity"
            spinAV.MaxTorque = Vector3.new(0, math.huge, 0)
            spinAV.P = 10000
            spinAV.Parent = rootPart
        end
        spinAV.AngularVelocity = Vector3.new(0, Spin_Speed, 0)
    else
        if spinAV then spinAV:Destroy() end
        if spinAtt then spinAtt:Destroy() end
    end

    if WallClimb_Enabled then
        local rayOrigin = rootPart.Position
        local rayDirection = -rootPart.CFrame.ZVector * 2.0
        
        local hitPart, hitPos, hitNormal = workspace:FindPartOnRayWithIgnoreList(Ray.new(rayOrigin, rayDirection), {character})
        
        if hitPart then
            if not isClimbing then
                isClimbing = true
                humanoid:ChangeState(Enum.HumanoidStateType.Climbing)
                
                local animateScript = character:FindFirstChild("Animate")
                if animateScript then animateScript.Disabled = true end
                
                local animator = humanoid:FindFirstChildOfClass("Animator")
                if animator then
                    for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
                        track:Stop(0)
                    end
                end
                
                if CustomClimbAnimationId ~= "rbxassetid://0" then
                    local anim = Instance.new("Animation")
                    anim.AnimationId = CustomClimbAnimationId
                    pcall(function()
                        activeClimbTrack = animator:LoadAnimation(anim)
                        activeClimbTrack.Looped = true
                        activeClimbTrack:Play()
                    end)
                end
            end

            local bv = rootPart:FindFirstChild("WallClimbVelocity")
            local bg = rootPart:FindFirstChild("WallClimbGyro")
            
            if not bv then
                bv = Instance.new("BodyVelocity")
                bv.Name = "WallClimbVelocity"
                bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
                bv.Velocity = Vector3.new(0, 0, 0)
                bv.Parent = rootPart
                
                bg = Instance.new("BodyGyro")
                bg.Name = "WallClimbGyro"
                bg.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
                bg.P = 30000
                bg.Parent = rootPart
            end
            
            if hitNormal then
                bg.CFrame = CFrame.lookAt(rootPart.Position, rootPart.Position - hitNormal)
            end
            
            local climbMove = Vector3.new(0, 0, 0)
            if UserInputService:IsKeyDown(Enum.KeyCode.W) or IsEPressed then climbMove = climbMove + Vector3.new(0, 1, 0) end
            if UserInputService:IsKeyDown(Enum.KeyCode.S) or IsQPressed then climbMove = climbMove - Vector3.new(0, 1, 0) end
            if UserInputService:IsKeyDown(Enum.KeyCode.D) then climbMove = climbMove + Camera.CFrame.RightVector * 0.7 end
            if UserInputService:IsKeyDown(Enum.KeyCode.A) then climbMove = climbMove - Camera.CFrame.RightVector * 0.7 end
            
            if climbMove.Magnitude > 0 then
                bv.Velocity = climbMove.Unit * 16
                if activeClimbTrack then
                    activeClimbTrack:AdjustSpeed(1)
                    if not activeClimbTrack.IsPlaying then activeClimbTrack:Play() end
                end
            else
                bv.Velocity = Vector3.new(0, 0, 0)
                if activeClimbTrack then activeClimbTrack:AdjustSpeed(0) end
            end
        else
            if isClimbing then
                isClimbing = false
                humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
                if activeClimbTrack then
                    activeClimbTrack:Stop(0)
                    activeClimbTrack = nil
                end
                local animateScript = character:FindFirstChild("Animate")
                if animateScript then animateScript.Disabled = false end
            end
            local bv = rootPart:FindFirstChild("WallClimbVelocity")
            local bg = rootPart:FindFirstChild("WallClimbGyro")
            if bv then bv:Destroy() end
            if bg then bg:Destroy() end
        end
    else
        if isClimbing then
            isClimbing = false
            humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
            if activeClimbTrack then
                activeClimbTrack:Stop(0)
                activeClimbTrack = nil
            end
            local animateScript = character:FindFirstChild("Animate")
            if animateScript then animateScript.Disabled = false end
        end
        local bv = rootPart:FindFirstChild("WallClimbVelocity")
        local bg = rootPart:FindFirstChild("WallClimbGyro")
        if bv then bv:Destroy() end
        if bg then bg:Destroy() end
    end

    if Fly_Enabled then
        local bv = rootPart:FindFirstChild("ClassicFlyVelocity")
        local bg = rootPart:FindFirstChild("ClassicFlyGyro")
        
        if not bv then
            bv = Instance.new("BodyVelocity")
            bv.Name = "ClassicFlyVelocity"
            bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
            bv.Velocity = Vector3.new(0, 0, 0)
            bv.Parent = rootPart
            
            bg = Instance.new("BodyGyro")
            bg.Name = "ClassicFlyGyro"
            bg.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
            bg.P = 20000
            bg.Parent = rootPart
        end
        
        bg.CFrame = Camera.CFrame
        
        local moveDir = Vector3.new(0, 0, 0)
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then moveDir = moveDir + Camera.CFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then moveDir = moveDir - Camera.CFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then moveDir = moveDir + Camera.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then moveDir = moveDir - Camera.CFrame.RightVector end
        if IsEPressed then moveDir = moveDir + Vector3.new(0, 1, 0) end
        if IsQPressed then moveDir = moveDir - Vector3.new(0, 1, 0) end
        
        if moveDir.Magnitude > 0 then
            bv.Velocity = moveDir.Unit * Fly_Speed
        else
            bv.Velocity = Vector3.new(0, 0, 0)
        end
    else
        local bv = rootPart:FindFirstChild("ClassicFlyVelocity")
        local bg = rootPart:FindFirstChild("ClassicFlyGyro")
        if bv then bv:Destroy() end
        if bg then bg:Destroy() end
    end
end)

        Fluent:Notify({
            Title = "Loaded!",
            Content = "All In One loaded",
            Duration = 3 -- Время в секундах, сколько висит сообщение
        })
    end
})

Tabs.Main:AddButton({
    Title = "PathfindingGui",
    Description = "just pathfinding gui",
    Callback = function()
  -- Защищенный скрипт меню через gethui()
local player = game.Players.LocalPlayer

-- Получаем защищенный контейнер (если gethui не поддерживается, падает на CoreGui или PlayerGui)
local protectedParent = (gethui and gethui()) or (syn and syn.protect_gui and game:GetService("CoreGui")) or player:WaitForChild("PlayerGui")

if protectedParent:FindFirstChild("PathfindGUI") then
    protectedParent.PathfindGUI:Destroy()
end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "PathfindGUI"
screenGui.ResetOnSpawn = false

-- Применяем защиту GUI, если она доступна в окружении инжектора
if protectgui then
    protectgui(screenGui)
elseif syn and syn.protect_gui then
    syn.protect_gui(screenGui)
end

screenGui.Parent = protectedParent

-- Контейнер для всплывающих уведомлений (справа сверху)
local achievementContainer = Instance.new("Frame")
achievementContainer.Name = "AchievementContainer"
achievementContainer.Size = UDim2.new(0, 300, 0, 500)
achievementContainer.Position = UDim2.new(1, -320, 0, 20)
achievementContainer.BackgroundTransparency = 1
achievementContainer.Parent = screenGui

local uiList = Instance.new("UIListLayout")
uiList.SortOrder = Enum.SortOrder.LayoutOrder
uiList.VerticalAlignment = Enum.VerticalAlignment.Top
uiList.HorizontalAlignment = Enum.HorizontalAlignment.Right
uiList.Padding = UDim.new(0, 8)
uiList.Parent = achievementContainer

-- Функция показа сообщения / уведомления
local function showOnScreenMessage(text, isError, isSuccess)
    local msgFrame = Instance.new("Frame")
    msgFrame.Size = UDim2.new(0, 0, 0, 48)
    
    local bgCol = Color3.fromRGB(40, 40, 40)
    if isError then
        bgCol = Color3.fromRGB(160, 35, 35)
    elseif isSuccess then
        bgCol = Color3.fromRGB(35, 130, 60)
    end
    
    msgFrame.BackgroundColor3 = bgCol
    msgFrame.BackgroundTransparency = 0.1
    msgFrame.BorderSizePixel = 0
    msgFrame.ClipsDescendants = true
    msgFrame.Parent = achievementContainer

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = msgFrame

    local titleLabel = Instance.new("TextLabel")
    titleLabel.Size = UDim2.new(1, -20, 1, 0)
    titleLabel.Position = UDim2.new(0, 10, 0, 0)
    titleLabel.BackgroundTransparency = 1
    titleLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
    titleLabel.TextSize = 13
    titleLabel.Font = Enum.Font.SourceSansBold
    titleLabel.Text = text
    titleLabel.TextXAlignment = Enum.TextXAlignment.Left
    titleLabel.Parent = msgFrame

    local tweenService = game:GetService("TweenService")
    local tweenInfo = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    
    tweenService:Create(msgFrame, tweenInfo, {Size = UDim2.new(0, 280, 0, 48)}):Play()

    task.delay(4, function()
        if msgFrame and msgFrame.Parent then
            local closeTween = tweenService:Create(msgFrame, tweenInfo, {Size = UDim2.new(0, 0, 0, 48)})
            closeTween:Play()
            closeTween.Completed:Connect(function()
                msgFrame:Destroy()
            end)
        end
    end)
end

-- Главное меню
local frame = Instance.new("Frame")
frame.Size = UDim2.new(0, 230, 0, 435)
frame.Position = UDim2.new(0, 50, 0, 50)
frame.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
frame.BorderSizePixel = 0
frame.Active = true
frame.Parent = screenGui

local uiCorner = Instance.new("UICorner")
uiCorner.CornerRadius = UDim.new(0, 10)
uiCorner.Parent = frame

-- Заголовок меню
local headerLabel = Instance.new("TextLabel")
headerLabel.Size = UDim2.new(1, 0, 0, 30)
headerLabel.BackgroundTransparency = 1
headerLabel.Text = "   PATHFINDER ULTRA"
headerLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
headerLabel.TextSize = 13
headerLabel.Font = Enum.Font.SourceSansBold
headerLabel.TextXAlignment = Enum.TextXAlignment.Left
headerLabel.Parent = frame

local line = Instance.new("Frame")
line.Size = UDim2.new(1, -20, 0, 1)
line.Position = UDim2.new(0, 10, 0, 30)
line.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
line.BorderSizePixel = 0
line.Parent = frame

-- Перетаскивание окна
local userInputService = game:GetService("UserInputService")
local dragging, dragInput, dragStart, startPos

frame.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = frame.Position
        
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                dragging = false
            end
        end)
    end
end)

frame.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        dragInput = input
    end
end)

userInputService.InputChanged:Connect(function(input)
    if input == dragInput and dragging then
        local delta = input.Position - dragStart
        frame.Position = UDim2.new(
            startPos.X.Scale, 
            startPos.X.Offset + delta.X, 
            startPos.Y.Scale, 
            startPos.Y.Offset + delta.Y
        )
    end
end)

-- Функция создания кнопки
local function createMenuButton(name, posY, defaultStateText)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -20, 0, 32)
    btn.Position = UDim2.new(0, 10, 0, posY)
    btn.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
    btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    btn.TextSize = 12
    btn.Font = Enum.Font.SourceSansBold
    btn.Text = name .. ": " .. defaultStateText
    btn.Parent = frame

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = btn
    
    return btn
end

-- Кнопки интерфейса
local toggleClickBtn = createMenuButton("Click-Move", 40, "OFF")
local toggleFollowBtn = createMenuButton("Follow Player", 78, "OFF")

-- Выпадающий список выбора игрока
local playerSelectBtn = Instance.new("TextButton")
playerSelectBtn.Size = UDim2.new(1, -20, 0, 28)
playerSelectBtn.Position = UDim2.new(0, 10, 0, 114)
playerSelectBtn.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
playerSelectBtn.TextColor3 = Color3.fromRGB(200, 220, 255)
playerSelectBtn.TextSize = 11
playerSelectBtn.Font = Enum.Font.SourceSansBold
playerSelectBtn.Text = "Target: Выберите игрока"
playerSelectBtn.Parent = frame

local playerSelectCorner = Instance.new("UICorner")
playerSelectCorner.CornerRadius = UDim.new(0, 5)
playerSelectCorner.Parent = playerSelectBtn

-- Контейнер со списком игроков
local playersListFrame = Instance.new("ScrollingFrame")
playersListFrame.Size = UDim2.new(1, -20, 0, 100)
playersListFrame.Position = UDim2.new(0, 10, 0, 146)
playersListFrame.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
playersListFrame.BorderSizePixel = 0
playersListFrame.Visible = false
playersListFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
playersListFrame.ScrollBarThickness = 4
playersListFrame.Parent = frame

local listLayout = Instance.new("UIListLayout")
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Padding = UDim.new(0, 2)
listLayout.Parent = playersListFrame

local listCorner = Instance.new("UICorner")
listCorner.CornerRadius = UDim.new(0, 5)
listCorner.Parent = playersListFrame

-- Остальные кнопки настроек меню
local toggleVisBtn = createMenuButton("Visualization", 252, "ON")
local toggleStyleBtn = createMenuButton("Style", 290, "Images (New)")
local toggleLinksBtn = createMenuButton("Links & Modifiers", 328, "OFF")
local toggleErrorsBtn = createMenuButton("Errors Log", 366, "ON")
local toggleStatsBtn = createMenuButton("Path Stats", 404, "ON")

-- Подсветка кнопок цветом
local function updateBtnColor(btn, state)
    if state then
        btn.BackgroundColor3 = Color3.fromRGB(40, 120, 60)
    else
        btn.BackgroundColor3 = Color3.fromRGB(120, 40, 40)
    end
end
updateBtnColor(toggleClickBtn, false)
updateBtnColor(toggleFollowBtn, false)
updateBtnColor(toggleVisBtn, true)
toggleStyleBtn.BackgroundColor3 = Color3.fromRGB(50, 90, 160)
updateBtnColor(toggleLinksBtn, false)
updateBtnColor(toggleErrorsBtn, true)
updateBtnColor(toggleStatsBtn, true)

-- Логика сервисов
local pathfindingService = game:GetService("PathfindingService")
local mouse = player:GetMouse()

local visualizingEnabled = true
local useImageStyle = true
local clickMoveEnabled = false
local followPlayerEnabled = false
local linksEspEnabled = false
local errorsLogEnabled = true
local statsEnabled = true

local customTargetPosition = nil
local lastComputedTarget = nil
local targetMarkerPart = nil
local linksFolder = nil
local espConnection = nil
local selectedTargetPlayer = nil

local function logPathError(message)
    if errorsLogEnabled then
        showOnScreenMessage("[ERROR] " .. message, true, false)
    end
end

local function logSuccess(message)
    showOnScreenMessage(message, false, true)
end

local function createTargetMarker(pos)
    if targetMarkerPart then
        targetMarkerPart:Destroy()
        targetMarkerPart = nil
    end

    if not useImageStyle then return end

    local part = Instance.new("Part")
    part.Size = Vector3.new(0.1, 0.1, 0.1)
    part.Transparency = 1
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.Position = pos
    part.Name = "ClickTargetMarker"
    part.Parent = workspace

    local bb = Instance.new("BillboardGui")
    bb.Size = UDim2.new(0, 50, 0, 50)
    bb.StudsOffset = Vector3.new(0, 1, 0)
    bb.AlwaysOnTop = true

    local img = Instance.new("ImageLabel")
    img.Size = UDim2.new(1, 0, 1, 0)
    img.BackgroundTransparency = 1
    img.Image = "rbxassetid://72326833313675"
    img.Parent = bb

    bb.Parent = part
    targetMarkerPart = part
end

local function removeTargetMarker()
    if targetMarkerPart then
        targetMarkerPart:Destroy()
        targetMarkerPart = nil
    end
end

-- Динамическое обновление списка игроков
local function refreshPlayersList()
    for _, child in ipairs(playersListFrame:GetChildren()) do
        if child:IsA("TextButton") then
            child:Destroy()
        end
    end

    local count = 0
    for _, p in ipairs(game.Players:GetPlayers()) do
        if p ~= player then
            count = count + 1
            local pBtn = Instance.new("TextButton")
            pBtn.Size = UDim2.new(1, 0, 0, 24)
            pBtn.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
            pBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
            pBtn.TextSize = 11
            pBtn.Font = Enum.Font.SourceSans
            pBtn.Text = p.Name
            pBtn.Parent = playersListFrame

            pBtn.MouseButton1Click:Connect(function()
                selectedTargetPlayer = p
                playerSelectBtn.Text = "Target: " .. p.Name
                playersListFrame.Visible = false
                showOnScreenMessage("Цель выбрана: " .. p.Name, false, false)
            end)
        end
    end
    playersListFrame.CanvasSize = UDim2.new(0, 0, 0, count * 26)
end

game.Players.PlayerAdded:Connect(refreshPlayersList)
game.Players.PlayerRemoving:Connect(function(leavingPlayer)
    if selectedTargetPlayer == leavingPlayer then
        selectedTargetPlayer = nil
        playerSelectBtn.Text = "Target: Выберите игрока"
        followPlayerEnabled = false
        toggleFollowBtn.Text = "Follow Player: OFF"
        updateBtnColor(toggleFollowBtn, false)
        logPathError("Выбранный игрок вышел из игры!")
    end
    refreshPlayersList()
end)

playerSelectBtn.MouseButton1Click:Connect(function()
    refreshPlayersList()
    playersListFrame.Visible = not playersListFrame.Visible
end)

local function visualizeLink(obj)
    if not linksFolder or not obj:IsA("PathfindingLink") then return end
    local att0 = obj.Attachment0
    local att1 = obj.Attachment1
    if att0 and att1 then
        local linkText = (obj.Label ~= "" and obj.Label) or (obj.Name ~= "" and obj.Name) or "Link"
        
        local function createMarker(attachment)
            local part = Instance.new("Part")
            part.Size = Vector3.new(1.2, 1.2, 1.2)
            part.Shape = Enum.PartType.Ball
            part.Anchored = true
            part.CanCollide = false
            part.Transparency = 0.3
            part.Color = Color3.fromRGB(255, 165, 0)
            part.Material = Enum.Material.Neon
            part.Position = attachment.WorldPosition
            part.Parent = linksFolder

            local bb = Instance.new("BillboardGui")
            bb.Size = UDim2.new(0, 120, 0, 40)
            bb.StudsOffset = Vector3.new(0, 1.5, 0)
            bb.AlwaysOnTop = true
            
            local txt = Instance.new("TextLabel")
            txt.Size = UDim2.new(1, 0, 1, 0)
            txt.BackgroundTransparency = 0.5
            txt.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
            txt.TextColor3 = Color3.fromRGB(255, 255, 0)
            txt.TextScaled = true
            txt.Font = Enum.Font.SourceSansBold
            txt.Text = "Link: " .. linkText
            txt.TextStrokeTransparency = 0
            txt.Parent = bb
            bb.Parent = part
        end

        createMarker(att0)
        createMarker(att1)
    end
end

local function visualizeModifier(obj)
    if not linksFolder or not obj:IsA("PathfindingModifier") then return end
    local parentPart = obj.Parent
    if parentPart and parentPart:IsA("BasePart") then
        local modBox = Instance.new("BoxHandleAdornment")
        modBox.Size = parentPart.Size + Vector3.new(0.2, 0.2, 0.2)
        modBox.Adornee = parentPart
        modBox.AlwaysOnTop = true
        modBox.ZIndex = 5
        modBox.Color3 = Color3.fromRGB(0, 255, 128)
        modBox.Transparency = 0.5
        modBox.Parent = linksFolder
    end
end

local function updateLinksEsp()
    if linksEspEnabled then
        if not linksFolder then
            linksFolder = Instance.new("Folder")
            linksFolder.Name = "PathfindingExtrasESP"
            linksFolder.Parent = workspace
        else
            linksFolder:ClearAllChildren()
        end

        for _, obj in ipairs(workspace:GetDescendants()) do
            if obj:IsA("PathfindingLink") then
                visualizeLink(obj)
            elseif obj:IsA("PathfindingModifier") then
                visualizeModifier(obj)
            end
        end

        if not espConnection then
            espConnection = workspace.DescendantAdded:Connect(function(obj)
                if linksEspEnabled then
                    if obj:IsA("PathfindingLink") then
                        visualizeLink(obj)
                    elseif obj:IsA("PathfindingModifier") then
                        visualizeModifier(obj)
                    end
                end
            end)
        end
    else
        if espConnection then
            espConnection:Disconnect()
            espConnection = nil
        end
        if linksFolder then
            linksFolder:Destroy()
            linksFolder = nil
        end
    end
end

local function setupCharacter(character)
    local humanoid = character:WaitForChild("Humanoid")
    local hrp = character:WaitForChild("HumanoidRootPart")
    local visualFolder2

    local function updateFolders()
        if visualizingEnabled then
            visualFolder2 = character:FindFirstChild("visualFolder2") or Instance.new("Folder")
            visualFolder2.Name = "visualFolder2"
            visualFolder2.Parent = character
        else
            local f = character:FindFirstChild("visualFolder2")
            if f then f:ClearAllChildren() end
        end
    end
    updateFolders()

    local function cancelCurrentPath()
        customTargetPosition = nil
        lastComputedTarget = nil
        removeTargetMarker()
        if humanoid and humanoid.Health > 0 then
            humanoid:MoveTo(hrp.Position)
        end
        if visualFolder2 then 
            visualFolder2:ClearAllChildren() 
        end
    end

    humanoid.Died:Connect(function()
        cancelCurrentPath()
    end)

    local path = pathfindingService:CreatePath({  
        AgentRadius = 2.0;    
        AgentHeight = 5;
        AgentCanClimb = true; 
        AgentCanJump = true;
        WaypointSpacing = 6;  
    })

    local blocked = false
    path.Blocked:Connect(function()
        blocked = true
        cancelCurrentPath()
    end)

    local function visualizePath(pathwp)
        if not visualizingEnabled then return end
        visualFolder2 = character:FindFirstChild("visualFolder2")
        if not visualFolder2 then return end
        visualFolder2:ClearAllChildren()
        
        for i, wp in pathwp do
            if i % math.ceil(#pathwp / 15) == 0 then
                local wpPart = Instance.new("Part")
                wpPart.Anchored = true
                wpPart.CanCollide = false
                wpPart.Transparency = useImageStyle and 1 or 0.8
                wpPart.Size = Vector3.one
                wpPart.Position = wp.Position
                wpPart.Parent = visualFolder2

                if useImageStyle then
                    local bb = Instance.new("BillboardGui")
                    bb.Size = UDim2.new(0, 40, 0, 40)
                    bb.StudsOffset = Vector3.new(0, 0.5, 0)
                    bb.AlwaysOnTop = true

                    local img = Instance.new("ImageLabel")
                    img.Size = UDim2.new(1, 0, 1, 0)
                    img.BackgroundTransparency = 1
                    img.Image = "rbxassetid://108399110390896"
                    img.Parent = bb

                    bb.Parent = wpPart
                else
                    wpPart.Shape = Enum.PartType.Ball
                    wpPart.Color = Color3.fromRGB(255, 0, 0)
                    wpPart.Material = Enum.Material.Neon
                end
            end
        end
    end

    task.spawn(function()
        local lastFollowCalc = 0
        
        while character and character.Parent and humanoid.Health > 0 do
            task.wait(0.08)
            
            if followPlayerEnabled and selectedTargetPlayer then
                local targetChar = selectedTargetPlayer.Character
                if targetChar and targetChar:FindFirstChild("HumanoidRootPart") then
                    local targetHrp = targetChar.HumanoidRootPart
                    local distToTarget = (hrp.Position - targetHrp.Position).Magnitude
                    
                    if distToTarget > 4 then
                        if os.clock() - lastFollowCalc > 0.3 then
                            lastFollowCalc = os.clock()
                            blocked = false
                            
                            local computePos = targetHrp.Position
                            if distToTarget > 45 then
                                local dir = (targetHrp.Position - hrp.Position).Unit
                                computePos = hrp.Position + dir * 40
                            end
                            
                            local success = pcall(function() 
                                path:ComputeAsync(hrp.Position, computePos) 
                            end)

                            if success and path.Status == Enum.PathStatus.Success then
                                local waypoints = path:GetWaypoints()
                                visualizePath(waypoints)
                                
                                if #waypoints >= 2 then
                                    humanoid:MoveTo(waypoints[2].Position)
                                end
                            end
                        end
                    else
                        humanoid:MoveTo(hrp.Position)
                    end
                else
                    logPathError("Цель потеряна (игрок вышел или умер)")
                    followPlayerEnabled = false
                    toggleFollowBtn.Text = "Follow Player: OFF"
                    updateBtnColor(toggleFollowBtn, false)
                end
                
            elseif clickMoveEnabled and customTargetPosition then
                if customTargetPosition == lastComputedTarget then
                    continue
                end

                if (hrp.Position - customTargetPosition).Magnitude < 4 then
                    cancelCurrentPath()
                    continue
                end

                local targetToCompute = customTargetPosition
                blocked = false
                
                local startTimeStats = os.clock()
                local startPosStats = hrp.Position
                
                local success = pcall(function() 
                    path:ComputeAsync(hrp.Position, targetToCompute) 
                end)

                if success and path.Status == Enum.PathStatus.Success then
                    lastComputedTarget = nil
                    local waypoints = path:GetWaypoints()
                    visualizePath(waypoints)

                    -- Плавное движение по точкам с использованием MoveToFinished
                    for i = 2, #waypoints do
                        if not character.Parent or humanoid.Health <= 0 or blocked or not customTargetPosition or not clickMoveEnabled or customTargetPosition ~= targetToCompute then 
                            break 
                        end

                        local waypoint = waypoints[i]
                        
                        if waypoint.Action == Enum.PathWaypointAction.Jump then
                            humanoid.Jump = true
                        end

                        humanoid:MoveTo(waypoint.Position)
                        
                        local reached = false
                        local conn
                        conn = humanoid.MoveToFinished:Connect(function(isReached)
                            reached = true
                            if conn then conn:Disconnect() end
                        end)

                        local startTime = os.clock()
                        while not reached and os.clock() - startTime < 3.0 do
                            task.wait()
                            if not character.Parent or humanoid.Health <= 0 or not customTargetPosition or not clickMoveEnabled or customTargetPosition ~= targetToCompute then 
                                if conn then conn:Disconnect() end
                                break 
                            end
                            if (hrp.Position - waypoint.Position).Magnitude <= 3.5 then
                                break
                            end
                        end
                        if conn then conn:Disconnect() end
                    end

                    if statsEnabled and customTargetPosition == targetToCompute and not blocked then
                        local timeTaken = string.format("%.1f", os.clock() - startTimeStats)
                        local distance = string.format("%.0f", (hrp.Position - startPosStats).Magnitude)
                        logSuccess("Путь пройден! Расстояние: " .. distance .. " studs (" .. timeTaken .. " сек)")
                        cancelCurrentPath()
                    end

                else
                    lastComputedTarget = targetToCompute
                    logPathError("Путь не найден (NoPath)")
                    if visualFolder2 then visualFolder2:ClearAllChildren() end
                    removeTargetMarker()
                    humanoid:MoveTo(hrp.Position)
                end
            end
        end
    end)
end

if player.Character then
    setupCharacter(player.Character)
end
player.CharacterAdded:Connect(setupCharacter)

toggleClickBtn.MouseButton1Click:Connect(function()
    clickMoveEnabled = not clickMoveEnabled
    if clickMoveEnabled then
        followPlayerEnabled = false
        toggleFollowBtn.Text = "Follow Player: OFF"
        updateBtnColor(toggleFollowBtn, false)
    end
    toggleClickBtn.Text = "Click-Move: " .. (clickMoveEnabled and "ON" or "OFF")
    updateBtnColor(toggleClickBtn, clickMoveEnabled)
    if not clickMoveEnabled then
        if player.Character and player.Character:FindFirstChild("Humanoid") then
            player.Character.Humanoid:MoveTo(player.Character.HumanoidRootPart.Position)
        end
        if player.Character and player.Character:FindFirstChild("visualFolder2") then
            player.Character.visualFolder2:ClearAllChildren()
        end
    end
end)

toggleFollowBtn.MouseButton1Click:Connect(function()
    if not selectedTargetPlayer then
        logPathError("Сначала выберите игрока из списка выше!")
        return
    end
    
    followPlayerEnabled = not followPlayerEnabled
    if followPlayerEnabled then
        clickMoveEnabled = false
        toggleClickBtn.Text = "Click-Move: OFF"
        updateBtnColor(toggleClickBtn, false)
    end
    
    toggleFollowBtn.Text = "Follow Player: " .. (followPlayerEnabled and "ON" or "OFF")
    updateBtnColor(toggleFollowBtn, followPlayerEnabled)
    
    if not followPlayerEnabled and player.Character and player.Character:FindFirstChild("visualFolder2") then
        player.Character.visualFolder2:ClearAllChildren()
    end
end)

toggleVisBtn.MouseButton1Click:Connect(function()
    visualizingEnabled = not visualizingEnabled
    toggleVisBtn.Text = "Visualization: " .. (visualizingEnabled and "ON" or "OFF")
    updateBtnColor(toggleVisBtn, visualizingEnabled)
    if not visualizingEnabled and player.Character and player.Character:FindFirstChild("visualFolder2") then
        player.Character.visualFolder2:ClearAllChildren()
    end
end)

toggleStyleBtn.MouseButton1Click:Connect(function()
    useImageStyle = not useImageStyle
    toggleStyleBtn.Text = "Style: " .. (useImageStyle and "Images (New)" or "Dots (Classic)")
    showOnScreenMessage(useImageStyle and "Визуализация: Картинки" or "Визуализация: Шарики", false, false)
end)

toggleLinksBtn.MouseButton1Click:Connect(function()
    linksEspEnabled = not linksEspEnabled
    toggleLinksBtn.Text = "Links & Modifiers: " .. (linksEspEnabled and "ON" or "OFF")
    updateBtnColor(toggleLinksBtn, linksEspEnabled)
    updateLinksEsp()
end)

toggleErrorsBtn.MouseButton1Click:Connect(function()
    errorsLogEnabled = not errorsLogEnabled
    toggleErrorsBtn.Text = "Errors Log: " .. (errorsLogEnabled and "ON" or "OFF")
    updateBtnColor(toggleErrorsBtn, errorsLogEnabled)
end)

toggleStatsBtn.MouseButton1Click:Connect(function()
    statsEnabled = not statsEnabled
    toggleStatsBtn.Text = "Path Stats: " .. (statsEnabled and "ON" or "OFF")
    updateBtnColor(toggleStatsBtn, statsEnabled)
end)

-- Обработка нажатия клавиш: Пробел игнорируется, а WASD сбрасывает путь
userInputService.InputBegan:Connect(function(input)
    local keyName = input.KeyCode.Name
    if keyName == "W" or keyName == "A" or keyName == "S" or keyName == "D" then
        if clickMoveEnabled or followPlayerEnabled then
            customTargetPosition = nil
            lastComputedTarget = nil
            followPlayerEnabled = false
            toggleFollowBtn.Text = "Follow Player: OFF"
            updateBtnColor(toggleFollowBtn, false)
            
            removeTargetMarker()
            if player.Character and player.Character:FindFirstChild("Humanoid") then
                player.Character.Humanoid:MoveTo(player.Character.HumanoidRootPart.Position)
            end
            if player.Character and player.Character:FindFirstChild("visualFolder2") then
                player.Character.visualFolder2:ClearAllChildren()
            end
        end
    end
end)

mouse.Button1Down:Connect(function()
    if clickMoveEnabled then
        local guiObjects = protectedParent:GetGuiObjectsAtPosition(mouse.X, mouse.Y)
        local clickedOnGui = false
        for _, gui in ipairs(guiObjects) do
            if gui:IsDescendantOf(frame) then
                clickedOnGui = true
                break
            end
        end

        if not clickedOnGui then
            local hitPos = mouse.Hit.Position
            customTargetPosition = Vector3.new(hitPos.X, hitPos.Y + 0.5, hitPos.Z)
            createTargetMarker(customTargetPosition)
        end
    end
end)

        Fluent:Notify({
            Title = "Loaded!",
            Content = "PathfindingGui loaded",
            Duration = 3 -- Время в секундах, сколько висит сообщение
        })
    end
})

Tabs.Main:AddButton({
    Title = "Footsteps Sounds",
    Description = "walk souns",
    Callback = function()
-- this was made by uglyburger0, all credits to them. none to me

local players = game:GetService("Players")
local localPlayer = players.LocalPlayer

--// 1. Модуль со звуками и маппингом материалов
local main = {}

main.SoundIds = {
	["Bass"] = {
		"rbxassetid://9126748907", "rbxassetid://9126748813", "rbxassetid://9126748580", "rbxassetid://9126748691", "rbxassetid://9126748431", "rbxassetid://9126748324", "rbxassetid://9126748239", "rbxassetid://9126748185", "rbxassetid://9126748045", "rbxassetid://9126747958"
	},
	["Carpet"] = {
		"rbxassetid://9126748130", "rbxassetid://9126747861", "rbxassetid://9126747720", "rbxassetid://9126747529", "rbxassetid://9126747412", "rbxassetid://9126747283", "rbxassetid://9126746732", "rbxassetid://9126746837", "rbxassetid://9126747132", "rbxassetid://9126746984", "rbxassetid://9126746598", "rbxassetid://9126746481", "rbxassetid://9126746371", "rbxassetid://9126746291"
	},
	["Concrete"] = {
		"rbxassetid://9126746167", "rbxassetid://9126746098", "rbxassetid://9126745995", "rbxassetid://9126745877", "rbxassetid://9126745774", "rbxassetid://9126745574", "rbxassetid://9126745336", "rbxassetid://9126745241", "rbxassetid://9126745445", "rbxassetid://9126745052", "rbxassetid://9126745141", "rbxassetid://9126745676", "rbxassetid://9126744969", "rbxassetid://9126744894", "rbxassetid://9126744639", "rbxassetid://9126744789", "rbxassetid://9126744481"
	},
	["Dirt"] = {
		"rbxassetid://9126744390", "rbxassetid://9126744718", "rbxassetid://9126744263", "rbxassetid://9126744157", "rbxassetid://9126744066", "rbxassetid://9126744009", "rbxassetid://9126743796", "rbxassetid://9126743938", "rbxassetid://9126743711", "rbxassetid://9126743879", "rbxassetid://9126743613", "rbxassetid://9126743481", "rbxassetid://9126743338", "rbxassetid://9126743086"
	},
	["Glass"] = {
		"rbxassetid://9126742971", "rbxassetid://9126742461", "rbxassetid://9126742875", "rbxassetid://9126742786", "rbxassetid://9126743193", "rbxassetid://9126742680", "rbxassetid://9126742582", "rbxassetid://9126742510"
	},
	["Grass"] = {
		"rbxassetid://9126742396", "rbxassetid://9126741427", "rbxassetid://9126742333", "rbxassetid://9126742215", "rbxassetid://9126742271", "rbxassetid://9126742031", "rbxassetid://9126741934", "rbxassetid://9126742105", "rbxassetid://9126741826", "rbxassetid://9126741594", "rbxassetid://9126741512", "rbxassetid://9126741741", "rbxassetid://9126741674"
	},
	["Gravel"] = {
		"rbxassetid://9126741273", "rbxassetid://9126740393", "rbxassetid://9126741200", "rbxassetid://9126741051", "rbxassetid://9126741128", "rbxassetid://9126740951", "rbxassetid://9126740802", "rbxassetid://9126740724", "rbxassetid://9126740524", "rbxassetid://9126740623"
	},
	["Ladder"] = {
		"rbxassetid://9126740217", "rbxassetid://9126739039", "rbxassetid://9126740133", "rbxassetid://9126739947", "rbxassetid://9126740044", "rbxassetid://9126740305", "rbxassetid://9126739834", "rbxassetid://9126739622", "rbxassetid://9126739505", "rbxassetid://9126739406", "rbxassetid://9126739332", "rbxassetid://9126739229"
	},
	["Metal_Auto"] = {
		"rbxassetid://9126739090", "rbxassetid://9126738967", "rbxassetid://9126738896", "rbxassetid://9126738732", "rbxassetid://9126738543", "rbxassetid://9126738634"
	},
	["Metal_Chainlink"] = {
		"rbxassetid://9126738423", "rbxassetid://9126737791", "rbxassetid://9126738338", "rbxassetid://9126738197", "rbxassetid://9126738113", "rbxassetid://9126738032", "rbxassetid://9126737943", "rbxassetid://9126737853"
	},
	["Metal_Grate"] = {
		"rbxassetid://9126737728", "rbxassetid://9126736554", "rbxassetid://9126737597", "rbxassetid://9126737668", "rbxassetid://9126737506", "rbxassetid://9126737412", "rbxassetid://9126737315", "rbxassetid://9126737212", "rbxassetid://9126736947", "rbxassetid://9126737081", "rbxassetid://9126736863", "rbxassetid://9126736806", "rbxassetid://9126736642", "rbxassetid://9126736721"
	},
	["Metal_Solid"] = {
		"rbxassetid://9126736470", "rbxassetid://9126734921", "rbxassetid://9126736274", "rbxassetid://9126736354", "rbxassetid://9126736186", "rbxassetid://9126736049", "rbxassetid://9126735913", "rbxassetid://9126735734", "rbxassetid://9126735546", "rbxassetid://9126735474", "rbxassetid://9126735265", "rbxassetid://9126735374", "rbxassetid://9126735161", "rbxassetid://9126735028", "rbxassetid://9126735089", "rbxassetid://9126734972"
	},
	["Mud"] = {
		"rbxassetid://9126734842", "rbxassetid://9126734314", "rbxassetid://9126734778", "rbxassetid://9126734710", "rbxassetid://9126734613", "rbxassetid://9126734499", "rbxassetid://9126734365", "rbxassetid://9126734432", "rbxassetid://9126734244"
	},
	["Rubber"] = {
		"rbxassetid://9126734172", "rbxassetid://9126733896", "rbxassetid://9126734560", "rbxassetid://9126734010", "rbxassetid://9126733324", "rbxassetid://9126733766", "rbxassetid://9126733614", "rbxassetid://9126733493"
	},
	["Sand"] = {
		"rbxassetid://9126733118", "rbxassetid://9126733408", "rbxassetid://9126733225", "rbxassetid://9126732675", "rbxassetid://9126732571", "rbxassetid://9126732962", "rbxassetid://9126732457", "rbxassetid://9126732862", "rbxassetid://9126732776", "rbxassetid://9126732334", "rbxassetid://9126732253"
	},
	["Snow"] = {
		"rbxassetid://9126732128", "rbxassetid://9126731099", "rbxassetid://9126732016", "rbxassetid://9126731951", "rbxassetid://9126731877", "rbxassetid://9126731632", "rbxassetid://9126731493", "rbxassetid://9126731343", "rbxassetid://9126731790", "rbxassetid://9126731243", "rbxassetid://9126731169", "rbxassetid://9126730861"
	},
	["Tile"] = {
		"rbxassetid://9126730713", "rbxassetid://9126730782", "rbxassetid://9126731037", "rbxassetid://9126730980", "rbxassetid://9126730651", "rbxassetid://9126730563", "rbxassetid://9126730279", "rbxassetid://9126730403", "rbxassetid://9126730056", "rbxassetid://9126730172", "rbxassetid://9126729836", "rbxassetid://9126730472", "rbxassetid://9126729938", "rbxassetid://9126729706"
	},
	["Wood"] = {
		"rbxassetid://9126931624", "rbxassetid://9126931515", "rbxassetid://9126931417", "rbxassetid://9126931322", "rbxassetid://9126931699", "rbxassetid://9126931235", "rbxassetid://9126931169", "rbxassetid://9126931026", "rbxassetid://9126930953", "rbxassetid://9126930885", "rbxassetid://9126930789", "rbxassetid://9126930647", "rbxassetid://9126930516", "rbxassetid://9126930598", "rbxassetid://9126930718"
	}
}

main.MaterialMap = {
	[Enum.Material.Slate] = main.SoundIds.Concrete,
	[Enum.Material.Concrete] = main.SoundIds.Concrete,
	[Enum.Material.Brick] = main.SoundIds.Concrete,
	[Enum.Material.Cobblestone] = main.SoundIds.Concrete,
	[Enum.Material.Sandstone] = main.SoundIds.Concrete,
	[Enum.Material.Rock] = main.SoundIds.Concrete,
	[Enum.Material.Basalt] = main.SoundIds.Concrete,
	[Enum.Material.CrackedLava] = main.SoundIds.Concrete,
	[Enum.Material.Asphalt] = main.SoundIds.Concrete,
	[Enum.Material.Limestone] = main.SoundIds.Concrete,
	[Enum.Material.Pavement] = main.SoundIds.Concrete,

	[Enum.Material.Plastic] = main.SoundIds.Tile,
	[Enum.Material.Marble] = main.SoundIds.Tile,
	[Enum.Material.Neon] = main.SoundIds.Tile,
	[Enum.Material.Granite] = main.SoundIds.Tile,
	
	[Enum.Material.Wood] = main.SoundIds.Wood,
	[Enum.Material.WoodPlanks] = main.SoundIds.Wood,
	
	[Enum.Material.CorrodedMetal] = main.SoundIds.Metal_Solid,
	[Enum.Material.DiamondPlate] = main.SoundIds.Metal_Solid,
	[Enum.Material.Metal] = main.SoundIds.Metal_Solid,
	
	[Enum.Material.Foil] = main.SoundIds.Metal_Grate,
	[Enum.Material.Ground] = main.SoundIds.Dirt,
	[Enum.Material.Grass] = main.SoundIds.Grass,
	[Enum.Material.LeafyGrass] = main.SoundIds.Grass,
	[Enum.Material.Fabric] = main.SoundIds.Carpet,
	[Enum.Material.Pebble] = main.SoundIds.Gravel,
	[Enum.Material.Snow] = main.SoundIds.Snow,
	[Enum.Material.Sand] = main.SoundIds.Sand,
	[Enum.Material.Salt] = main.SoundIds.Sand,
	[Enum.Material.Ice] = main.SoundIds.Glass,
	[Enum.Material.Glacier] = main.SoundIds.Glass,
	[Enum.Material.Glass] = main.SoundIds.Glass,
	[Enum.Material.SmoothPlastic] = main.SoundIds.Rubber,
	[Enum.Material.ForceField] = main.SoundIds.Rubber,
	[Enum.Material.Mud] = main.SoundIds.Mud
}

function main:GetTableFromMaterial(EnumItem)
	if typeof(EnumItem) == "string" then
		EnumItem = Enum.Material[EnumItem]
	end
	return main.MaterialMap[EnumItem]
end

function main:GetRandomSound(SoundTable)
	if not SoundTable or #SoundTable == 0 then return "" end
	return SoundTable[math.random(#SoundTable)]
end

--// 2. Логика шагов для локального игрока
local function setupCharacter(character)
	local humanoid = character:WaitForChild("Humanoid")
	local rootPart = character:WaitForChild("HumanoidRootPart")

	-- Глушим стандартный звук бега Roblox
	if rootPart:FindFirstChild("Running") then
		rootPart.Running.Volume = 0
	end

	local cooldown = 0.4
	local lastSound = ""

	local function check_movement()
		if humanoid.WalkSpeed > 0 and humanoid.MoveDirection.Magnitude > 0 and humanoid.FloorMaterial ~= Enum.Material.Air then
			return true
		else
			return false
		end
	end

	local function check_repetition(sound)
		if sound ~= lastSound then
			lastSound = sound
			return false
		else
			return true
		end
	end

	local function get_material()
		local soundTable = main:GetTableFromMaterial(humanoid.FloorMaterial)
		if not soundTable then return "" end
		
		local randomSound = main:GetRandomSound(soundTable)
		
		if not check_repetition(randomSound) then
			return randomSound
		else
			return get_material()
		end
	end

	humanoid:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
		if humanoid.WalkSpeed <= 16 then
			cooldown = 0.4
		else
			cooldown = 0.25
		end
	end)

	task.spawn(function()
		while character and character.Parent and humanoid.Health > 0 do
			task.wait(cooldown)
			
			if check_movement() then
				local soundId = get_material()
				if soundId ~= "" then
					-- Создаем временный объект звука с поддержкой PlayOnRemove для плавности
					local footstepsSound = Instance.new("Sound")
					footstepsSound.Name = "FootstepsFX"
					footstepsSound.SoundId = soundId
					footstepsSound.Volume = 0.5
					footstepsSound.RollOffMaxDistance = 40
					footstepsSound.RollOffMode = Enum.RollOffMode.Linear
					footstepsSound.PlayOnRemove = true
					footstepsSound.Parent = rootPart
					
					-- Сразу уничтожаем: благодаря PlayOnRemove звук плавно доиграет свой хвост
					footstepsSound:Destroy()
				end
			end
		end
	end)
end

if localPlayer.Character then
	task.spawn(setupCharacter, localPlayer.Character)
end

localPlayer.CharacterAdded:Connect(function(newChar)
	task.spawn(setupCharacter, newChar)
end)

print("Advanced PlayOnRemove Footsteps successfully loaded!")
        Fluent:Notify({
            Title = "Loaded!",
            Content = "Footsteps Sound loaded",
            Duration = 3 -- Время в секундах, сколько висит сообщение
        })
    end
})

Tabs.Main:AddButton({
    Title = "Remote Test Controller",
    Description = "control every remoteevent",
    Callback = function()
    	--// Сервисы
local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local LocalPlayer = Players.LocalPlayer

--// Создание GUI
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "RemoteTesterGui"
screenGui.ResetOnSpawn = false

pcall(function()
	if syn and syn.protect_gui then
		syn.protect_gui(screenGui)
		screenGui.Parent = CoreGui
	elseif gethui then
		screenGui.Parent = gethui()
	else
		screenGui.Parent = CoreGui
	end
end)

if not screenGui.Parent and LocalPlayer then
	local pGui = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 5)
	if pGui then screenGui.Parent = pGui end
end

--// Главная панель
local mainFrame = Instance.new("Frame")
mainFrame.Size = UDim2.new(0, 280, 0, 160)
mainFrame.Position = UDim2.new(0.5, -140, 0.5, -80)
mainFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
mainFrame.BorderSizePixel = 0
mainFrame.Active = true
mainFrame.Draggable = true -- Можно перетаскивать мышкой
mainFrame.Parent = screenGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = mainFrame

--// Заголовок
local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 35)
title.BackgroundTransparency = 1
title.Text = "Remote Test Controller"
title.TextColor3 = Color3.fromRGB(255, 255, 255)
title.Font = Enum.Font.SourceSansBold
title.TextSize = 16
title.Parent = mainFrame

--// Поле ввода названия Remote-объекта
local nameBox = Instance.new("TextBox")
nameBox.Size = UDim2.new(0.9, 0, 0, 30)
nameBox.Position = UDim2.new(0.05, 0, 0, 40)
nameBox.BackgroundColor3 = Color3.fromRGB(35, 35, 35)
nameBox.TextColor3 = Color3.fromRGB(255, 255, 255)
nameBox.PlaceholderText = "Введите имя Remote (например: HitEvent)"
nameBox.Text = ""
nameBox.Font = Enum.Font.SourceSans
nameBox.TextSize = 14
nameBox.Parent = mainFrame

local boxCorner = Instance.new("UICorner")
boxCorner.CornerRadius = UDim.new(0, 6)
boxCorner.Parent = nameBox

--// Кнопка 1: Вызвать (Fire / Invoke)
local actionBtn = Instance.new("TextButton")
actionBtn.Size = UDim2.new(0.42, 0, 0, 35)
actionBtn.Position = UDim2.new(0.05, 0, 0, 85)
actionBtn.BackgroundColor3 = Color3.fromRGB(40, 140, 60)
actionBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
actionBtn.Text = "Вызвать"
actionBtn.Font = Enum.Font.SourceSansBold
actionBtn.TextSize = 14
actionBtn.Parent = mainFrame

local actionCorner = Instance.new("UICorner")
actionCorner.CornerRadius = UDim.new(0, 6)
actionCorner.Parent = actionBtn

--// Кнопка 2: Заблокировать / Разблокировать вызывание
local lockBtn = Instance.new("TextButton")
lockBtn.Size = UDim2.new(0.42, 0, 0, 35)
lockBtn.Position = UDim2.new(0.53, 0, 0, 85)
lockBtn.BackgroundColor3 = Color3.fromRGB(160, 40, 40)
lockBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
lockBtn.Text = "Заблокировать"
lockBtn.Font = Enum.Font.SourceSansBold
lockBtn.TextSize = 14
lockBtn.Parent = mainFrame

local lockCorner = Instance.new("UICorner")
lockCorner.CornerRadius = UDim.new(0, 6)
lockCorner.Parent = lockBtn

--// Статусная строка снизу
local statusLabel = Instance.new("TextLabel")
statusLabel.Size = UDim2.new(1, 0, 0, 25)
statusLabel.Position = UDim2.new(0, 0, 1, -25)
statusLabel.BackgroundTransparency = 1
statusLabel.Text = "Статус: Готово"
statusLabel.TextColor3 = Color3.fromRGB(150, 150, 150)
statusLabel.Font = Enum.Font.SourceSansItalic
statusLabel.TextSize = 12
statusLabel.Parent = mainFrame

--// Логика работы кнопок
local isBlocked = false

lockBtn.MouseButton1Click:Connect(function()
	isBlocked = not isBlocked
	if isBlocked then
		lockBtn.BackgroundColor3 = Color3.fromRGB(80, 80, 80)
		lockBtn.Text = "Разблокировать"
		actionBtn.BackgroundColor3 = Color3.fromRGB(90, 90, 90)
		statusLabel.Text = "Статус: Вызовы заблокированы"
	else
		lockBtn.BackgroundColor3 = Color3.fromRGB(160, 40, 40)
		lockBtn.Text = "Заблокировать"
		actionBtn.BackgroundColor3 = Color3.fromRGB(40, 140, 60)
		statusLabel.Text = "Статус: Готово"
	end
end)

actionBtn.MouseButton1Click:Connect(function()
	if isBlocked then
		statusLabel.Text = "Ошибка: Вызовы заблокированы!"
		return
	end

	local remoteName = nameBox.Text
	if remoteName == "" then
		statusLabel.Text = "Ошибка: Введите имя Remote!"
		return
	end

	-- Поиск RemoteEvent или RemoteFunction по всему ReplicatedStorage (или Workspace)
	local remoteObject = nil
	for _, descendant in ipairs(game:GetDescendants()) do
		if (descendant:IsA("RemoteEvent") or descendant:IsA("RemoteFunction")) and descendant.Name == remoteName then
			remoteObject = descendant
			break
		end
	end

	if not remoteObject then
		statusLabel.Text = "Ошибка: Не найден Remote объект!"
		return
	end

	-- Безопасный вызов в зависимости от типа
	local success, err = pcall(function()
		if remoteObject:IsA("RemoteEvent") then
			remoteObject:FireServer()
		elseif remoteObject:IsA("RemoteFunction") then
			remoteObject:InvokeServer()
		end
	end)

	if success then
		statusLabel.Text = "Успешно вызван: " .. remoteName
	else
		statusLabel.Text = "Ошибка вызова: " .. tostring(err)
	end
end)
        Fluent:Notify({
            Title = "Loaded!",
            Content = "Remote Test Controller loaded",
            Duration = 3 -- Время в секундах, сколько висит сообщение
        })
    end
})

Tabs.Main:AddButton({
    Title = "Rick Portal Gun",
    Description = "gives you tool",
    Callback = function()
    	local success, err = pcall(function()
    loadstring(game:HttpGet("https://pastebin.com/raw/t9CP7JtZ", true))()
end)

if not success then
    warn("Script yükleme hatası: " .. tostring(err))
end

        Fluent:Notify({
            Title = "Loaded!",
            Content = "Rick Portal Gun loaded!",
            Duration = 3 -- Время в секундах, сколько висит сообщение
        })
    end
})
Tabs.Main:AddButton({
    Title = "Reverb Sounds",
    Description = "reverb sounds in any place",
    Callback = function()
    	local players = game:GetService("Players")
local workspace = game:GetService("Workspace")
local collectionService = game:GetService("CollectionService")

local localPlayer = players.LocalPlayer

-- Создание GUI с кнопкой управления для локального игрока
local playerGui = localPlayer:WaitForChild("PlayerGui")
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "AcousticsControlGUI"
screenGui.ResetOnSpawn = false
screenGui.Parent = playerGui

local toggleButton = Instance.new("TextButton")
toggleButton.Name = "ToggleOutdoorReverb"
toggleButton.Size = UDim2.new(0, 210, 0, 45)
toggleButton.Position = UDim2.new(0, 20, 1, -65)
toggleButton.BackgroundColor3 = Color3.fromRGB(40, 180, 80)
toggleButton.TextColor3 = Color3.fromRGB(255, 255, 255)
toggleButton.TextSize = 14
toggleButton.Font = Enum.Font.GothamBold
toggleButton.Text = "Эхо на улице: ВКЛ"
toggleButton.Parent = screenGui

local uiCorner = Instance.new("UICorner")
uiCorner.CornerRadius = UDim.new(0, 8)
uiCorner.Parent = toggleButton

local outdoorCalculationEnabled = true

toggleButton.MouseButton1Click:Connect(function()
	outdoorCalculationEnabled = not outdoorCalculationEnabled
	if outdoorCalculationEnabled then
		toggleButton.Text = "Эхо на улице: ВКЛ"
		toggleButton.BackgroundColor3 = Color3.fromRGB(40, 180, 80)
	else
		toggleButton.Text = "Эхо на улице: ВЫКЛ"
		toggleButton.BackgroundColor3 = Color3.fromRGB(180, 40, 40)
	end
end)

-- Таблица физических материалов
local materialMultipliers = {
	[Enum.Material.Metal] = 1.5, [Enum.Material.DiamondPlate] = 1.5, [Enum.Material.CorrodedMetal] = 1.45,
	[Enum.Material.Foil] = 1.4, [Enum.Material.Glass] = 1.4, [Enum.Material.Concrete] = 1.35,
	[Enum.Material.Marble] = 1.35, [Enum.Material.Glacier] = 1.3, [Enum.Material.Granite] = 1.3,
	[Enum.Material.Basalt] = 1.3, [Enum.Material.CeramicTiles] = 1.3, [Enum.Material.SmoothPlastic] = 1.2,
	[Enum.Material.Plastic] = 1.2, [Enum.Material.Neon] = 1.2, [Enum.Material.Brick] = 1.1,
	[Enum.Material.ClayRoofTiles] = 1.1, [Enum.Material.RoofShingles] = 1.1, [Enum.Material.CrackedLava] = 1.1,
	[Enum.Material.Cobblestone] = 1.0, [Enum.Material.Pavement] = 1.0, [Enum.Material.Rock] = 1.0,
	[Enum.Material.Limestone] = 1.0, [Enum.Material.Sandstone] = 1.0, [Enum.Material.Salt] = 1.0,
	[Enum.Material.Ice] = 1.0, [Enum.Material.ForceField] = 1.0, [Enum.Material.Wood] = 0.85,
	[Enum.Material.WoodPlanks] = 0.85, [Enum.Material.Plaster] = 0.8, [Enum.Material.Asphalt] = 0.8,
	[Enum.Material.Slate] = 0.75, [Enum.Material.Pebble] = 0.7, [Enum.Material.Rubber] = 0.6,
	[Enum.Material.Ground] = 0.6, [Enum.Material.Grass] = 0.5, [Enum.Material.LeafyGrass] = 0.5,
	[Enum.Material.Sand] = 0.4, [Enum.Material.Mud] = 0.35, [Enum.Material.Cardboard] = 0.3,
	[Enum.Material.Snow] = 0.25, [Enum.Material.Leather] = 0.2, [Enum.Material.Fabric] = 0.2, [Enum.Material.Carpet] = 0.15
}

local activeExplosions = {}

workspace.DescendantAdded:Connect(function(descendant)
	if descendant:IsA("Explosion") then
		table.insert(activeExplosions, {
			Position = descendant.Position,
			Radius = descendant.BlastRadius or 15,
			Time = tick()
		})
	end
end)

local function shouldIgnoreSound(sound)
	if sound:GetAttribute("IgnoreReverb") == true then return true end
	if collectionService:HasTag(sound, "NoDynamicReverb") then return true end
	local ancestor = sound.Parent
	while ancestor and ancestor ~= game do
		if ancestor:GetAttribute("IgnoreReverb") == true or collectionService:HasTag(ancestor, "NoDynamicReverb") then
			return true
		end
		ancestor = ancestor.Parent
	end
	return false
end

-- Проверка конкретной точки (на улице ли она)
local function checkIsOutside(pos, excludeCharacter)
	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	if excludeCharacter then
		raycastParams.FilterDescendantsInstances = {excludeCharacter}
	end
	raycastParams.IgnoreWater = true

	local ceilingCheck = workspace:Raycast(pos, Vector3.new(0, 1, 0) * 100, raycastParams)
	return ceilingCheck == nil
end

local function generateSphericalDirections(numDirections)
	local directions = {}
	local angleIncrement = math.pi * (3 - math.sqrt(5))
	for i = 0, numDirections - 1 do
		local y = 1 - (i / (numDirections - 1)) * 2
		local radius = math.sqrt(1 - y * y)
		local theta = angleIncrement * i
		local x = math.cos(theta) * radius
		local z = math.sin(theta) * radius
		table.insert(directions, Vector3.new(x, y, z))
	end
	return directions
end

local directionsCache = generateSphericalDirections(20)

-- Функция расчета акустики для конкретной позиции источника звука / персонажа
local function calculateAcousticsAtPosition(pos, character)
	local isOutside = checkIsOutside(pos, character)

	if isOutside and not outdoorCalculationEnabled then
		return { DecayTime = 0.3, Density = 0.3, Diffusion = 0.3, IsOutside = true, IsUnderwater = false }
	end

	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	if character then
		raycastParams.FilterDescendantsInstances = {character}
	end
	raycastParams.IgnoreWater = true

	local hits = {}
	local totalMaterialMultiplier = 0
	local validHitsCount = 0
	local escapedRays = 0
	
	local rayLength = 80
	local minimumDistance = 1.0

	for _, direction in ipairs(directionsCache) do
		local raycastResult = workspace:Raycast(pos, direction * rayLength, raycastParams)

		if raycastResult then
			local distance = (raycastResult.Position - pos).Magnitude
			if distance > minimumDistance then
				local mat = raycastResult.Material
				local mult = materialMultipliers[mat] or 1.0
				totalMaterialMultiplier = totalMaterialMultiplier + mult
				validHitsCount = validHitsCount + 1
				table.insert(hits, distance)
			else
				escapedRays = escapedRays + 1
			end
		else
			escapedRays = escapedRays + 1
		end
	end

	if #hits < 2 or (isOutside and #hits < 5) then
		return { DecayTime = 0.4, Density = 0.3, Diffusion = 0.3, IsOutside = isOutside, IsUnderwater = false }
	end

	local sumOfDistances = 0
	for _, distance in ipairs(hits) do
		sumOfDistances = sumOfDistances + distance
	end
	local averageDistance = sumOfDistances / #hits
	local averageMaterialMultiplier = validHitsCount > 0 and (totalMaterialMultiplier / validHitsCount) or 1.0

	local baseDecay = (averageDistance / 14) * averageMaterialMultiplier
	local decayTime = math.clamp(baseDecay, 0.3, 5.5)
	
	local density = math.clamp(averageMaterialMultiplier * 0.6, 0.2, 1.0)
	local diffusion = math.clamp(averageMaterialMultiplier * 0.5, 0.2, 1.0)

	return { DecayTime = decayTime, Density = density, Diffusion = diffusion, IsOutside = isOutside, IsUnderwater = false }
end

local function updateSoundEffect(sound)
	if not sound:IsA("Sound") then return end
	if shouldIgnoreSound(sound) then return end

	local reverb = sound:FindFirstChildOfClass("ReverbSoundEffect")
	if not reverb then
		reverb = Instance.new("ReverbSoundEffect")
		reverb.Name = "DynamicRaycastReverb"
		reverb.Parent = sound
	end

	local eq = sound:FindFirstChildOfClass("EqualizerSoundEffect")
	if not eq then
		eq = Instance.new("EqualizerSoundEffect")
		eq.Name = "DynamicWallOcclusion"
		eq.Parent = sound
	end

	-- Находим владельца звука (игрока или NPC, если звук прикреплен к персонажу)
	local ownerCharacter = nil
	local ancestor = sound.Parent
	while ancestor and ancestor ~= workspace do
		if ancestor:IsA("Model") and (ancestor:FindFirstChildOfClass("Humanoid") or ancestor == localPlayer.Character) then
			ownerCharacter = ancestor
			break
		end
		ancestor = ancestor.Parent
	end

	-- Определяем мировые координаты источника звука
	local soundWorldPos = sound.Parent and sound.Parent:IsA("BasePart") and sound.Parent.Position 
		or (ownerCharacter and ownerCharacter:FindFirstChild("HumanoidRootPart") and ownerCharacter.HumanoidRootPart.Position)
		or (localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart") and localPlayer.Character.HumanoidRootPart.Position)

	if not soundWorldPos then return end

	-- Рассчитываем акустику конкретно для этого источника/персонажа
	local acoustics = calculateAcousticsAtPosition(soundWorldPos, ownerCharacter)

	-- Проверка на взрывы
	local nameLower = string.lower(sound.Name)
	local isExplosion = nameLower:find("explosion") or nameLower:find("boom") or nameLower:find("blast") 
		or nameLower:find("bang") or nameLower:find("detonate") or nameLower:find("grenade") or nameLower:find("rocket")

	if not isExplosion then
		for _, exp in ipairs(activeExplosions) do
			if tick() - exp.Time < 0.4 and (soundWorldPos - exp.Position).Magnitude < (exp.Radius * 2.5) then
				isExplosion = true
				break
			end
		end
	end

	if isExplosion then
		reverb.Enabled = true
		reverb.DecayTime = 4.5
		reverb.Density = 1.0
		reverb.Diffusion = 1.0

		eq.Enabled = true
		eq.LowGain = 6.0
		eq.MidGain = 1.0
		eq.HighGain = -1.0

		if not sound:GetAttribute("OriginalVolumeSet") then
			sound:SetAttribute("OriginalVolume", sound.Volume)
			sound:SetAttribute("OriginalVolumeSet", true)
		end
		sound.Volume = math.clamp((sound:GetAttribute("OriginalVolume") or 1) * 3.0, 2.0, 10.0)
	elseif acoustics.IsOutside and not outdoorCalculationEnabled then
		-- Источник на улице и эхо выключено кнопкой — чистый звук
		reverb.Enabled = false
		eq.Enabled = false
	else
		-- Источник в помещении или эхо на улице включено
		reverb.Enabled = true
		reverb.DecayTime = acoustics.DecayTime
		reverb.Density = acoustics.Density
		reverb.Diffusion = acoustics.Diffusion
		eq.Enabled = false
	end
end

game.DescendantAdded:Connect(function(descendant)
	if descendant:IsA("Sound") then
		task.defer(function()
			updateSoundEffect(descendant)
		end)
	end
end)

-- Бесконечный цикл обновления всех играющих звуков в мире
while true do
	task.wait(0.15)
	
	for i = #activeExplosions, 1, -1 do
		if tick() - activeExplosions[i].Time > 2.0 then
			table.remove(activeExplosions, i)
		end
	end

	for _, descendant in ipairs(workspace:GetDescendants()) do
		if descendant:IsA("Sound") and descendant.IsPlaying then
			updateSoundEffect(descendant)
		end
	end
end
        Fluent:Notify({
            Title = "Loaded!",
            Content = "Reverb Sounds loaded",
            Duration = 3 -- Время в секундах, сколько висит сообщение
        })
    end
})
Tabs.Main:AddButton({
    Title = "Hpc Hitbox Expander",
    Description = "just hitbox expander but for npc",
    Callback = function()
    	-- [[ Rscripts Risk Notice ]]
-- This script is not verified by rscripts.net. Deal with caution.
--
-- Stay safe:
--   • Never log in on unofficial Roblox sites or lookalike domains.
--   • Real Roblox links use roblox.com (check the .com ending).
--   • Treat fake Roblox login / "claim reward" pages as phishing.
-- [[ End Rscripts Risk Notice ]]

-- NPC Hitbox v5 Adaptive FINAL

local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local UserInputService = game:GetService("UserInputService")

local enabled = false
local hitboxSize = 6

local originals = {}

local priorityParts = {
	"Head",
	"HumanoidRootPart",
	"UpperTorso",
	"Torso"
}

-- NPC check

local function isNPC(model)

	if Players:GetPlayerFromCharacter(model) then
		return false
	end

	if model:FindFirstChildOfClass("Humanoid") then
		return true
	end

	if model:FindFirstChild("AnimationController") then
		return true
	end

	return false

end

-- store original

local function store(part)

	if not originals[part] then
		originals[part] = part.Size
	end

end

-- expand part

local function expand(part)

	store(part)

	part.Size = Vector3.new(hitboxSize,hitboxSize,hitboxSize)
	part.Transparency = 0.35
	part.Material = Enum.Material.Neon
	part.Color = Color3.fromRGB(255,70,70)
	part.CanCollide = false

end

-- adaptive expand

local function expandNPC(model)

	local found = false

	for _,name in ipairs(priorityParts) do

		local part = model:FindFirstChild(name)

		if part and part:IsA("BasePart") then
			expand(part)
			found = true
		end

	end

	if model.PrimaryPart then
		expand(model.PrimaryPart)
		found = true
	end

	if not found then

		for _,v in pairs(model:GetDescendants()) do
			if v:IsA("BasePart") then
				expand(v)
			end
		end

	end

end

-- restore

local function restoreNPC(model)

	for _,v in pairs(model:GetDescendants()) do

		if v:IsA("BasePart") and originals[v] then

			v.Size = originals[v]
			v.Transparency = 0
			v.Material = Enum.Material.Plastic

			originals[v] = nil

		end

	end

end

-- apply

local function applyAll()

	for _,v in pairs(workspace:GetDescendants()) do

		if v:IsA("Model") and isNPC(v) then
			expandNPC(v)
		end

	end

end

local function removeAll()

	for _,v in pairs(workspace:GetDescendants()) do

		if v:IsA("Model") and isNPC(v) then
			restoreNPC(v)
		end

	end

end

workspace.DescendantAdded:Connect(function(obj)

	if not enabled then return end

	if obj:IsA("Model") and isNPC(obj) then

		task.wait(0.2)
		expandNPC(obj)

	end

end)

-- GUI

local gui = Instance.new("ScreenGui")
gui.Parent = CoreGui
gui.ResetOnSpawn = false

local frame = Instance.new("Frame")
frame.Size = UDim2.new(0,180,0,120)
frame.Position = UDim2.new(0,50,0,160)
frame.BackgroundColor3 = Color3.fromRGB(30,30,30)
frame.Parent = gui

Instance.new("UICorner",frame).CornerRadius = UDim.new(0,8)

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1,-60,0,28)
title.Position = UDim2.new(0,10,0,0)
title.Text = "NPC Hitbox v5"
title.TextColor3 = Color3.new(1,1,1)
title.BackgroundTransparency = 1
title.Font = Enum.Font.GothamBold
title.TextSize = 15
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = frame

-- close

local close = Instance.new("TextButton")
close.Size = UDim2.new(0,22,0,22)
close.Position = UDim2.new(1,-26,0,4)
close.Text = "X"
close.BackgroundColor3 = Color3.fromRGB(200,60,60)
close.TextColor3 = Color3.new(1,1,1)
close.Font = Enum.Font.GothamBold
close.Parent = frame

Instance.new("UICorner",close)

-- minimize

local minimize = Instance.new("TextButton")
minimize.Size = UDim2.new(0,22,0,22)
minimize.Position = UDim2.new(1,-52,0,4)
minimize.Text = "-"
minimize.BackgroundColor3 = Color3.fromRGB(80,80,80)
minimize.TextColor3 = Color3.new(1,1,1)
minimize.Parent = frame

Instance.new("UICorner",minimize)

-- size label

local sizeLabel = Instance.new("TextLabel")
sizeLabel.Size = UDim2.new(1,0,0,20)
sizeLabel.Position = UDim2.new(0,0,0,32)
sizeLabel.Text = "Size "..hitboxSize
sizeLabel.BackgroundTransparency = 1
sizeLabel.TextColor3 = Color3.new(1,1,1)
sizeLabel.Font = Enum.Font.Gotham
sizeLabel.TextSize = 13
sizeLabel.Parent = frame

-- minus

local minus = Instance.new("TextButton")
minus.Size = UDim2.new(0,36,0,28)
minus.Position = UDim2.new(0,20,0,55)
minus.Text = "-"
minus.BackgroundColor3 = Color3.fromRGB(70,70,70)
minus.TextColor3 = Color3.new(1,1,1)
minus.Font = Enum.Font.GothamBold
minus.Parent = frame

Instance.new("UICorner",minus)

-- plus

local plus = Instance.new("TextButton")
plus.Size = UDim2.new(0,36,0,28)
plus.Position = UDim2.new(0,124,0,55)
plus.Text = "+"
plus.BackgroundColor3 = Color3.fromRGB(70,70,70)
plus.TextColor3 = Color3.new(1,1,1)
plus.Font = Enum.Font.GothamBold
plus.Parent = frame

Instance.new("UICorner",plus)

-- toggle

local toggle = Instance.new("TextButton")
toggle.Size = UDim2.new(0,130,0,28)
toggle.Position = UDim2.new(0,25,0,85)
toggle.Text = "Enable"
toggle.BackgroundColor3 = Color3.fromRGB(180,60,60)
toggle.TextColor3 = Color3.new(1,1,1)
toggle.Font = Enum.Font.GothamBold
toggle.TextSize = 14
toggle.Parent = frame

Instance.new("UICorner",toggle)

-- open button

local open = Instance.new("TextButton")
open.Size = UDim2.new(0,120,0,32)
open.Position = frame.Position
open.Visible = false
open.Text = "Open Hitbox"
open.BackgroundColor3 = Color3.fromRGB(30,30,30)
open.TextColor3 = Color3.new(1,1,1)
open.Font = Enum.Font.GothamBold
open.TextSize = 14
open.Parent = gui

Instance.new("UICorner",open)

-- logic

toggle.MouseButton1Click:Connect(function()

	enabled = not enabled

	if enabled then
		applyAll()
		toggle.Text = "Disable"
		toggle.BackgroundColor3 = Color3.fromRGB(60,180,90)
	else
		removeAll()
		toggle.Text = "Enable"
		toggle.BackgroundColor3 = Color3.fromRGB(180,60,60)
	end

end)

plus.MouseButton1Click:Connect(function()

	if hitboxSize < 25 then
		hitboxSize += 1
	end

	sizeLabel.Text = "Size "..hitboxSize

	if enabled then
		applyAll()
	end

end)

minus.MouseButton1Click:Connect(function()

	if hitboxSize > 3 then
		hitboxSize -= 1
	end

	sizeLabel.Text = "Size "..hitboxSize

	if enabled then
		applyAll()
	end

end)

minimize.MouseButton1Click:Connect(function()

	frame.Visible = false
	open.Visible = true

end)

open.MouseButton1Click:Connect(function()

	frame.Visible = true
	open.Visible = false

end)

close.MouseButton1Click:Connect(function()

	removeAll()
	gui:Destroy()

end)

-- drag system

local function draggable(obj)

	local dragging
	local dragStart
	local startPos

	obj.InputBegan:Connect(function(input)

		if input.UserInputType == Enum.UserInputType.Touch
		or input.UserInputType == Enum.UserInputType.MouseButton1 then

			dragging = true
			dragStart = input.Position
			startPos = obj.Position

		end

	end)

	obj.InputEnded:Connect(function(input)

		if input.UserInputType == Enum.UserInputType.Touch
		or input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = false
		end

	end)

	UserInputService.InputChanged:Connect(function(input)

		if dragging and (input.UserInputType == Enum.UserInputType.Touch
		or input.UserInputType == Enum.UserInputType.MouseMovement) then

			local delta = input.Position - dragStart

			obj.Position = UDim2.new(
				startPos.X.Scale,
				startPos.X.Offset + delta.X,
				startPos.Y.Scale,
				startPos.Y.Offset + delta.Y
			)

		end

	end)

end

draggable(frame)
draggable(open)
        Fluent:Notify({
            Title = "Loaded!",
            Content = "Npc Hitbox Expander loaded",
            Duration = 3
        })
    end
})

Tabs.Main:AddButton({
    Title = "Physgun Script",
    Description = "FE Physgun script",
    Callback = function()
    	loadstring(game:HttpGet(('https://raw.githubusercontent.com/LOLKEK12322/PhysicsGunLuaScript/refs/heads/main/PhysicsGun'),true))()
        Fluent:Notify({
            Title = "Loaded!",
            Content = "Physgun Script loaded",
            Duration = 3 -- Время в секундах, сколько висит сообщение
        })
    end
})

Tabs.Main:AddButton({
    Title = "Emotes Wheel Script",
    Description = "New emotes wheel(only for R15)",
    Callback = function()
    	loadstring(game:HttpGet("https://obj.wearedevs.net/s/69eb7c19da685847149709a5.lua"))()
        Fluent:Notify({
            Title = "Loaded!",
            Content = "Emotes Wheel Script loaded",
            Duration = 3 -- Время в секундах, сколько висит сообщение
        })
    end
})
Tabs.Main:AddButton({
    Title = "BendyHubX",
    Description = "Script For Bendy And The Ink Machine",
    Callback = function()
loadstring(game:HttpGet("https://raw.githubusercontent.com/ADSKerOffical/Bendy/main/BendyHubX"))()
        Fluent:Notify({
            Title = "Loaded!",
            Content = "BendyHubX loaded!",
            Duration = 3 -- Время в секундах, сколько висит сообщение
        })
    end
})

Tabs.Main:AddButton({
    Title = "Telekinesis",
    Description = "gives you tool",
    Callback = function()
    	--[[
	WARNING: Heads up! This script has not been verified by ScriptBlox. Use at your own risk!
]]
local re=game:GetService("Workspace")
local sandbox=function(var,func)
	local env=getfenv(func)
	local newenv=setmetatable({},{
		__index=function(self,k)
			if k=="script" then
				return var
			else
				return env[k]
			end
		end,
	})
	setfenv(func,newenv)
	return func
end
cors={}
local _Name="Telekinesis V5"
local uis=game:GetService("UserInputService")
local _Ins, _CF_new, _VTR_new=Instance.new, CFrame.new, Vector3.new
mas=_Ins("Model",game:GetService("Lighting"))
local con=getfenv().sethiddenproperty
Tool0=_Ins("Tool")
Part1=_Ins("Part")
Script2=_Ins("Script")
local selectionbox=Instance.new("SelectionBox", game:GetService("Players").LocalPlayer.Character)
selectionbox.LineThickness=0.3
selectionbox.Color3=Color3.fromRGB(255, 255, 255)	
LocalScript3=_Ins("LocalScript")
re=game:GetService("RunService")
Tool0.Name=_Name
Tool0.Parent=mas
Tool0.Grip=_CF_new(0, 0, 1, 1, 0, 0, 0, 1, 0, 0, 0, 1)
Tool0.GripPos=_VTR_new(0, 0, 1)
Part1.Name="Handle"
Part1.Parent=Tool0
local changed="Changed"
Part1.CFrame=_CF_new(-3.5, 5.30000019, -3.5, 1, 0, 0, 0, -1, 0, 0, 0, -1)
Part1.Orientation=_VTR_new(0, 180, 180)
Part1.Position=_VTR_new(-3.5, 5.300000190734863, -3.5)
Part1.Rotation=_VTR_new(-180, 0, 0)
Part1.Color=Color3.new(0.972549, 0.972549, 0.972549)
Part1.Transparency=1
local cam=re.RenderStepped
local w=wait
Part1.Size=_VTR_new(1, 1, 1)
Part1.BottomSurface=Enum.SurfaceType.Smooth
Part1.BrickColor=BrickColor.new("Institutional white")
Part1.Locked=true
local speed=31
local mb=uis.TouchEnabled
Part1.TopSurface=Enum.SurfaceType.Smooth
Part1.brickColor=BrickColor.new("Institutional white")
Script2.Name="LineConnect"
Script2.Parent=Tool0
local Sound=_Ins("Sound", game.Workspace)
Sound.SoundId="rbxassetid://1092093337"
Sound:Play()
cam:Connect(function() if con then con(game:GetService("Players").LocalPlayer, changed, speed) end end)
table.insert(cors,sandbox(Script2,function()
	w()
	local check=script.Part2
	local part1=script.Part1.Value
	local part2=script.Part2.Value
	local parent=script.Par.Value
	local color=script.Color
	local line=_Ins("Part")
	line.TopSurface=0
	line.BottomSurface=0
	line.Reflectance=.5
	line.Name="Laser"
	line.Locked=true
	line.CanCollide=false
	line.Anchored=true
	line.formFactor=0
	line.Size=_VTR_new(1,1,1)
	local mesh=_Ins("BlockMesh")
	mesh.Parent=line
	while true do
		if (check.Value==nil) then break end
		if (part1==nil or part2==nil or parent==nil) then break end
		if (part1.Parent==nil or part2.Parent==nil) then break end
		if (parent.Parent==nil) then break end
		local lv=_CF_new(part1.Position,part2.Position)
		local dist=(part1.Position-part2.Position).magnitude
		line.Parent=parent
		line.BrickColor=color.Value.BrickColor
		line.Reflectance=color.Value.Reflectance
		line.Transparency=color.Value.Transparency
		line.CFrame=_CF_new(part1.Position+lv.lookVector*dist/2)
		line.CFrame=_CF_new(line.Position,part2.Position)
		mesh.Scale=_VTR_new(.25,.25,dist)
		w()
	end
	line:remove()
	script:remove() 
end))
changed="SimulationRadius"
Script2.Disabled=true
LocalScript3.Name="MainScript"
LocalScript3.Parent=Tool0
table.insert(cors,sandbox(LocalScript3,function()
	w() 
	tool=script.Parent
	lineconnect=tool.LineConnect
	object=nil
	mousedown=false
	found=false
	BP=_Ins("BodyPosition")
	BP.maxForce=_VTR_new(math.huge*math.huge,math.huge*math.huge,math.huge*math.huge) --pwns everyone elses bodyposition
	BP.P=BP.P*3
	dist=nil
	point=_Ins("Part")
	point.Locked=true
	point.Anchored=true
	point.formFactor=0
	point.Shape=0
	point.BrickColor=BrickColor.Blue() 
	point.Size=_VTR_new(1,1,1)
	point.CanCollide=false
	local mesh=_Ins("SpecialMesh")
	mesh.MeshType="Sphere"
	mesh.Scale=_VTR_new(.7,.7,.7)
	mesh.Parent=point
	handle=tool.Handle
	front=tool.Handle
	color=tool.Handle
	objval=nil
	local hooked=false 
	local hookBP=BP:clone() 
	hookBP.maxForce=_VTR_new(30000,30000,30000) 

	local LineConnect=function(part1,part2,parent)
		local p1=_Ins("ObjectValue")
		p1.Value=part1
		p1.Name="Part1"
		local p2=_Ins("ObjectValue")
		p2.Value=part2
		p2.Name="Part2"
		local par=_Ins("ObjectValue")
		par.Value=parent
		par.Name="Par"
		local col=_Ins("ObjectValue")
		col.Value=color
		col.Name="Color"
		local s=lineconnect:clone()
		s.Disabled=false
		p1.Parent=s
		p2.Parent=s
		par.Parent=s
		col.Parent=s
		s.Parent=workspace
		if (part2==object) then
			objval=p2
		end
	end

	local onButton1Down=function(mouse)
		if (mousedown==true) then return end
		mousedown=true
		coroutine.resume(coroutine.create(function()
			local p=point:clone()
			p.Parent=tool
			LineConnect(front,p,workspace)
			while (mousedown==true) do
				p.Parent=tool
				if (object==nil) then
					if (mouse.Target==nil) then
						local lv=_CF_new(front.Position,mouse.Hit.p)
						p.CFrame=_CF_new(front.Position+(lv.lookVector*1000))
					else
						p.CFrame=_CF_new(mouse.Hit.p)
					end
				else
					LineConnect(front,object,workspace)
					break
				end
				w()
			end
			p:remove()
		end))
		while (mousedown==true) do
			if (mouse.Target~=nil) then
				local t=mouse.Target
				if (t.Anchored==false) then
					object=t
					selectionbox.Adornee=object
					dist=(object.Position-front.Position).magnitude
					break
				end
			end
			w()
		end
		while (mousedown==true) do
			if (object.Parent==nil) then break end
			local lv=_CF_new(front.Position,mouse.Hit.p)
			BP.Parent=object
			BP.position=front.Position+lv.lookVector*dist
			w()
		end
		BP:remove()
		object=nil
		objval.Value=nil
		selectionbox.Adornee=nil
	end

	local onKeyDown=function(key,mouse) 
		local key=key:lower() 
		local yesh=false 
		if (key=="q") then 
			if (dist>=5) then 
				dist=dist-5 
			end 
		end
		if (key=="u") then 
			if (dist ~=1) then 
				BX=_Ins("BodyGyro")
				BX.MaxTorque=_VTR_new(math.huge,0,math.huge)
				BX.CFrame=BX.CFrame * CFrame.Angles(0, math.rad(45), 0)
				BX.D=0
				BX.Parent=object
				--object.CFrame=CFrame.Angles(math.rad(90), 0,0) -- not used
				--object.Orientation=_VTR_new(50,0,0)
				--BX.Orientation=_VTR_new(23,0,0)
			end 
		end 
		if (key=="p") then 
			if (dist ~=1) then
				BX=_Ins("BodyVelocity")
				BX.maxForce=_VTR_new(0,math.huge,0)
				BX.velocity=_VTR_new(0,1,0)
				--BX.CFrame=BX.CFrame * CFrame.Angles(0, math.rad(45), 0)
				BX.Parent=object
			end 
		end 
		if key == "l" then 
			if (object==nil) then return end 
			for _,v in pairs(object:children()) do 
				if v.className == "BodyGyro" then 
					return nil 
				end 
			end 
			BG=_Ins("BodyGyro") 
			BG.maxTorque=_VTR_new(math.huge,math.huge,math.huge) 
			BG.cframe=_CF_new(object.CFrame.p) 
			BG.Parent=object 
			repeat w() until(object.CFrame == _CF_new(object.CFrame.p))
			BG.Parent=nil 
			if (object==nil) then return end 
			for _,v in pairs(object:children()) do 
				if v.className == "BodyGyro" then 
					v.Parent=nil 
				end 
			end 
			object.Velocity=_VTR_new(0,0,0) 
			object.RotVelocity=_VTR_new(0,0,0) 
		end 
		if (key=="y") then 
			if (dist ~=100) then 
				dist=100 
			end 
		end 
		if (key=="j") then 
			if (dist~=5000) then 
				dist=5000 
			end 
		end
		if (key=="e") then
			dist=dist+5
		end
		if (key=="x") then 
			if dist ~= 15 then 
				dist=15 
			end 
		end 
	end
	local onEquipped=function(mouse)
		keymouse=mouse
		local char=tool.Parent
		human=char.Humanoid
		human.Changed:connect(function() if (human.Health==0) then mousedown=false BP:remove() point:remove() tool:remove() end end)
		mouse.Button1Down:connect(function() onButton1Down(mouse) end)
		mouse.KeyDown:connect(function(key) onKeyDown(key,mouse) end)
		mouse.Icon="rbxasset://textures\\GunCursor.png"
		if mb then
			uis.TouchLongPress:Connect(function() onKeyDown("y",mouse) end)
			uis.TouchEnded:Connect(function() mousedown=false end)
		else
			mouse.Button1Up:connect(function() mousedown=false end)
		end
	end
	tool.Equipped:connect(onEquipped)
	tool.Unequipped:connect(function() mousedown=false end)
end))
for i,v in pairs(mas:GetChildren()) do
	v.Parent=game:GetService("Players").LocalPlayer.Backpack
	pcall(function() v:MakeJoints() end)
end
mas:Destroy()
for i,v in pairs(cors) do
	spawn(function()
		pcall(v)
	end)
end
        Fluent:Notify({
            Title = "Loaded!",
            Content = "Telekinesis loaded",
            Duration = 3 -- Время в секундах, сколько висит сообщение
        })
    end
})

Tabs.Main:AddButton({
    Title = "Telekinesis V2",
    Description = "same",
    Callback = function()
    	local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer

local function setupUI()
    local oldGui = player.PlayerGui:FindFirstChild("SurvivalUI")
    if oldGui then oldGui:Destroy() end

    local dragging = false
    local selectedPart = nil
    local highlightedPart = nil
    local currentWeld = nil
    local weldTarget = nil
    
    -- Переменные для броска
    local isChargingThrow = false
    local throwChargeTime = 0

    local ScreenGui = Instance.new("ScreenGui", player:WaitForChild("PlayerGui"))
    ScreenGui.Name = "SurvivalUI"
    ScreenGui.ResetOnSpawn = false

    local ropeBtn = Instance.new("TextButton")
    ropeBtn.Size = UDim2.new(0, 100, 0, 100)
    ropeBtn.Position = UDim2.new(1, -120, 1, -140)
    ropeBtn.AnchorPoint = Vector2.new(1, 1)
    ropeBtn.Text = "Grab"
    ropeBtn.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
    ropeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    ropeBtn.TextScaled = true
    ropeBtn.Font = Enum.Font.FredokaOne
    ropeBtn.BorderSizePixel = 0
    ropeBtn.AutoButtonColor = true
    ropeBtn.Visible = false
    ropeBtn.Parent = ScreenGui
    Instance.new("UICorner", ropeBtn).CornerRadius = UDim.new(0.3, 0)

    local weldBtn = Instance.new("TextButton")
    weldBtn.Size = UDim2.new(0, 100, 0, 50)
    weldBtn.Position = UDim2.new(1, -120, 1, -250)
    weldBtn.AnchorPoint = Vector2.new(1, 1)
    weldBtn.Text = "Weld"
    weldBtn.BackgroundColor3 = Color3.fromRGB(20, 120, 80)
    weldBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    weldBtn.TextScaled = true
    weldBtn.Font = Enum.Font.FredokaOne
    weldBtn.BorderSizePixel = 0
    weldBtn.AutoButtonColor = true
    weldBtn.Visible = false
    weldBtn.Parent = ScreenGui
    Instance.new("UICorner", weldBtn).CornerRadius = UDim.new(0.3, 0)

    local throwBtn = Instance.new("TextButton")
    throwBtn.Size = UDim2.new(0, 100, 0, 50)
    throwBtn.Position = UDim2.new(1, -120, 1, -310)
    throwBtn.AnchorPoint = Vector2.new(1, 1)
    throwBtn.Text = "Throw"
    throwBtn.BackgroundColor3 = Color3.fromRGB(180, 60, 60)
    throwBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    throwBtn.TextScaled = true
    throwBtn.Font = Enum.Font.FredokaOne
    throwBtn.BorderSizePixel = 0
    throwBtn.AutoButtonColor = true
    throwBtn.Visible = false
    throwBtn.Parent = ScreenGui
    Instance.new("UICorner", throwBtn).CornerRadius = UDim.new(0.3, 0)

    local grabLabel = Instance.new("TextLabel")
    grabLabel.Size = UDim2.new(0, 250, 0, 30)
    grabLabel.Position = UDim2.new(0.5, -125, 0.85, 0)
    grabLabel.Text = ""
    grabLabel.BackgroundTransparency = 1
    grabLabel.TextColor3 = Color3.fromRGB(255, 255, 100)
    grabLabel.TextStrokeTransparency = 0.4
    grabLabel.TextScaled = true
    grabLabel.Font = Enum.Font.GothamBold
    grabLabel.Parent = ScreenGui

    local crosshair = Instance.new("Frame", ScreenGui)
    crosshair.Size = UDim2.new(0, 20, 0, 20)
    crosshair.Position = UDim2.new(0.5, -10, 0.5, -10)
    crosshair.BackgroundTransparency = 1
    crosshair.Name = "CoolCrosshair"

    local outer = Instance.new("ImageLabel", crosshair)
    outer.Size = UDim2.new(1, 0, 1, 0)
    outer.Image = "rbxassetid://6031091002"
    outer.ImageColor3 = Color3.fromRGB(255, 255, 255)
    outer.BackgroundTransparency = 1

    local dot = Instance.new("Frame", crosshair)
    dot.Size = UDim2.new(0, 4, 0, 4)
    dot.Position = UDim2.new(0.5, -2, 0.5, -2)
    dot.BackgroundColor3 = Color3.fromRGB(255, 0, 0)
    dot.BorderSizePixel = 0
    Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)

    local function getTarget(ignore)
        local cam = workspace.CurrentCamera
        local ray = Ray.new(cam.CFrame.Position, cam.CFrame.LookVector * 20)
        local part = workspace:FindPartOnRay(ray, ignore or player.Character)
        return part
    end

    local function clearHighlight()
        if highlightedPart then
            local glow = highlightedPart:FindFirstChild("GlowFX")
            if glow then glow:Destroy() end
            highlightedPart = nil
        end
    end

    local function highlightPart(part)
        if part ~= highlightedPart then
            clearHighlight()
            if part and part:IsA("BasePart") and not part.Anchored then
                local glow = Instance.new("Highlight", part)
                glow.Name = "GlowFX"
                glow.FillColor = Color3.fromRGB(255, 255, 100)
                glow.OutlineColor = Color3.fromRGB(255, 255, 255)
                glow.FillTransparency = 0.4
                glow.OutlineTransparency = 0.1
                highlightedPart = part
            end
        end
    end

    local function startDragging(part)
        selectedPart = part
        dragging = true
        isChargingThrow = false
        throwChargeTime = 0
        ropeBtn.Text = "Drop"
        throwBtn.Visible = true
        clearHighlight()
    end

    local function stopDragging()
        selectedPart = nil
        dragging = false
        isChargingThrow = false
        throwChargeTime = 0
        ropeBtn.Text = "Grab"
        grabLabel.Text = ""
        weldBtn.Visible = false
        throwBtn.Visible = false
    end

    local function triggerGrab()
        if not dragging then
            local part = getTarget()
            if part and part:IsA("BasePart") and not part.Anchored and not (player.Character and part:IsDescendantOf(player.Character)) then
                startDragging(part)
            end
        else
            if currentWeld then
                currentWeld:Destroy()
                currentWeld = nil
            end
            stopDragging()
        end
    end

    local function triggerWeld()
        if currentWeld then
            currentWeld:Destroy()
            currentWeld = nil
            ropeBtn.Visible = true
            weldBtn.Text = "Weld"
        else
            if selectedPart and weldTarget and not currentWeld then
                local weld = Instance.new("WeldConstraint")
                weld.Part0 = selectedPart
                weld.Part1 = weldTarget
                weld.Parent = selectedPart
                currentWeld = weld
                stopDragging()
                ropeBtn.Visible = false
                weldBtn.Text = "Unweld"
            end
        end
    end

    -- Начало подготовки броска (при зажатии)
    local function startThrowCharge()
        if dragging and selectedPart then
            isChargingThrow = true
            throwChargeTime = 0
        end
    end

    -- Отпускание броска (сам бросок с расчетом силы)
    local function releaseThrow()
        if dragging and selectedPart and isChargingThrow then
            local cam = workspace.CurrentCamera
            
            -- Расчет силы: первые 2 секунды идет медленный набор (множитель 1), после 2 секунд — резкий рост
            local multiplier = 1
            if throwChargeTime > 2 then
                multiplier = 1 + (throwChargeTime - 2) * 3
            end
            
            local throwPower = math.min(60 + (throwChargeTime * 40 * multiplier), 500)
            selectedPart.Velocity = cam.CFrame.LookVector * throwPower
            stopDragging()
        end
    end

    -- Для экранных кнопок: клик сразу бросает с минимальной силой, либо можно сделать удержание (для простоты клик делает быстрый бросок)
    throwBtn.MouseButton1Click:Connect(function()
        if selectedPart then
            local cam = workspace.CurrentCamera
            selectedPart.Velocity = cam.CFrame.LookVector * 80
            stopDragging()
        end
    end)

    ropeBtn.MouseButton1Click:Connect(triggerGrab)
    weldBtn.MouseButton1Click:Connect(triggerWeld)

    -- Управление с клавиатуры (ПК)
    local uisConn
    uisConn = UIS.InputBegan:Connect(function(input, gameProcessed)
        if not ScreenGui.Parent then 
            if uisConn then uisConn:Disconnect() end
            return 
        end
        if gameProcessed then return end
        
        if input.KeyCode == Enum.KeyCode.E then
            triggerGrab()
        elseif input.KeyCode == Enum.KeyCode.R then
            triggerWeld()
        elseif input.KeyCode == Enum.KeyCode.F then
            startThrowCharge() -- Начинаем копить силу броска по клавише F
        end
    end)

    UIS.InputEnded:Connect(function(input, gameProcessed)
        if input.KeyCode == Enum.KeyCode.F and isChargingThrow then
            releaseThrow() -- Бросаем, когда отпустили клавишу F
        end
    end)

    RunService.RenderStepped:Connect(function(dt)
        if not ScreenGui.Parent then return end
        
        if dragging and selectedPart then
            if selectedPart.Parent == nil then
                stopDragging()
                return
            end
            
            -- Если зажата кнопка броска, копим время
            if isChargingThrow then
                throwChargeTime = throwChargeTime + dt
                grabLabel.Text = string.format("Charging Throw: %.1fs", throwChargeTime)
            else
                grabLabel.Text = "Holding: " + selectedPart.Name
            end

            local cam = workspace.CurrentCamera
            local targetPos = cam.CFrame.Position + cam.CFrame.LookVector * 8
            selectedPart.Velocity = (targetPos - selectedPart.Position) * 5

            local target = getTarget(selectedPart)
            if target and target:IsA("BasePart") and not target.Anchored and not (player.Character and target:IsDescendantOf(player.Character)) then
                weldBtn.Visible = true
                weldBtn.Text = currentWeld and "Unweld" or "Weld"
                weldTarget = target
            else
                weldBtn.Visible = false
                weldTarget = nil
            end
        else
            local part = getTarget()
            if part and part:IsA("BasePart") and not part.Anchored and not (player.Character and part:IsDescendantOf(player.Character)) then
                ropeBtn.Visible = true
                grabLabel.Text = "Hold to Grab: " .. part.Name
                highlightPart(part)
            else
                ropeBtn.Visible = false
                grabLabel.Text = ""
                clearHighlight()
            end
        end
    end)
end

setupUI()

player.CharacterAdded:Connect(function()
    task.wait(0.5)
    setupUI()
end)

print("ULTRA Grab & Throw with Long Charge ready!")
        Fluent:Notify({
            Title = "Loaded!",
            Content = "Telekinesis V2 loaded",
            Duration = 3 -- Время в секундах, сколько висит сообщение
        })
    end
})
Tabs.Main:AddButton({
    Title = "M7",
    Description = "other hub",
    Callback = function()
    	loadstring(game:HttpGet("https://mois7.xyz/loader"))()
        Fluent:Notify({
            Title = "Loaded!",
            Content = "M7 loaded",
            Duration = 3 -- Время в секундах, сколько висит сообщение
        })
    end
})
Tabs.Main:AddButton({
    Title = "Zero Gravity",
    Description = "???",
    Callback = function()
    	loadstring(game:HttpGet("https://raw.githubusercontent.com/Bac0nHck/Scripts/refs/heads/main/zerogravity"))()
        Fluent:Notify({
            Title = "Loaded!",
            Content = "Zero Gravity loaded",
            Duration = 3 -- Время в секундах, сколько висит сообщение
        })
    end
})
Tabs.Main:AddButton({
    Title = "Nameless Admin",
    Description = "cool admin panel",
    Callback = function()
    	loadstring(game:HttpGet("https://raw.githubusercontent.com/ltseverydayyou/Nameless-Admin/main/Source.lua"))()
        Fluent:Notify({
            Title = "Loaded!",
            Content = "Nameless Admin loaded",
            Duration = 3 -- Время в секундах, сколько висит сообщение
        })
    end
})
Tabs.Main:AddButton({
    Title = "Dex++",
    Description = "just dex++",
    Callback = function()
    	loadstring(game:HttpGet("https://github.com/AZYsGithub/DexPlusPlus/releases/latest/download/out.lua"))() 
        Fluent:Notify({
            Title = "Loaded!",
            Content = "Dex++ loaded",
            Duration = 3 -- Время в секундах, сколько висит сообщение
        })
    end
})
Tabs.Main:AddButton({
    Title = "Lidar Script",
    Description = "lidar",
    Callback = function()
    	local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local LP = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local MAX_DISTANCE = 250
local RAYS = 1000
local RAYS_PER_FRAME = 50

local black = false
local scanning = false
local points = {}

local gui = Instance.new("ScreenGui", LP:WaitForChild("PlayerGui"))
gui.Name = "Lidar"
gui.DisplayOrder = -100
gui.IgnoreGuiInset = true

local screen = Instance.new("Frame", gui)
screen.Size = UDim2.fromScale(1,1)
screen.BackgroundColor3 = Color3.new(0,0,0)
screen.Visible = false

local container = Instance.new("Frame", gui)
container.Size = UDim2.fromScale(1,1)
container.BackgroundTransparency = 1
container.Visible = false

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

local function clear()
	for _,p in ipairs(points) do
		p.gui:Destroy()
	end
	table.clear(points)
	container.Visible = false
end

local function add(pos, dist, color, text)
	local p = Instance.new("TextLabel", container)
	p.BackgroundTransparency = 1
	p.Text = text or "▲"
	p.TextColor3 = color or Color3.new(1,1,1)
	p.TextScaled = true
	p.Size = UDim2.fromOffset(
		text and 8 or math.clamp(8 - dist / 50, 2, 6),
		text and 8 or math.clamp(8 - dist / 50, 2, 6)
	)
	p.AnchorPoint = Vector2.new(.5,.5)

	table.insert(points,{
		pos = pos,
		gui = p
	})
end

local function scanPlayers()
	local origin = Camera.CFrame.Position

	for _,plr in ipairs(Players:GetPlayers()) do
		if plr ~= LP and plr.Character then
			local root = plr.Character:FindFirstChild("HumanoidRootPart")
			local hum = plr.Character:FindFirstChildOfClass("Humanoid")

			if root and hum and hum.Health > 0 then
				local offset = root.Position - origin

				if offset.Magnitude <= MAX_DISTANCE then
					local screenPos, visible = Camera:WorldToViewportPoint(root.Position)

					if visible and screenPos.Z > 0 then
						local hit = workspace:Raycast(origin, offset, params)

						if not hit or hit.Instance:IsDescendantOf(plr.Character) then
							add(root.Position, offset.Magnitude,
								plr.Team == LP.Team
								and Color3.fromRGB(50,255,100)
								or Color3.fromRGB(255,50,50),
								"◆")
						end
					end
				end
			end
		end
	end
end

local function scan()
	if scanning then return end
	scanning = true
	black = true
	screen.Visible = true
	container.Visible = true

	params.FilterDescendantsInstances = {LP.Character}
	scanPlayers()

	local origin = Camera.CFrame.Position

	for i = 1, RAYS do
		local yaw = math.rad(math.random(-5500,5500)/100)
		local pitch = math.rad(math.random(-3800,3800)/100)

		local dir = Camera.CFrame:VectorToWorldSpace(
			CFrame.Angles(pitch,yaw,0).LookVector
		)

		local hit = workspace:Raycast(origin, dir * MAX_DISTANCE, params)

		if hit then
			add(hit.Position, (hit.Position - origin).Magnitude)
		end

		if i % RAYS_PER_FRAME == 0 then
			RunService.RenderStepped:Wait()
			origin = Camera.CFrame.Position
		end
	end

	scanning = false
end

-- Обновляем позиции точек на экране, но больше их не удаляем со временем
RunService.RenderStepped:Connect(function()
	for i = 1, #points do
		local p = points[i]
		local pos, visible = Camera:WorldToViewportPoint(p.pos)

		p.gui.Position = UDim2.fromOffset(pos.X, pos.Y)
		p.gui.Visible = visible and pos.Z > 0
	end

	container.Visible = black or scanning
end)

UIS.InputBegan:Connect(function(input, processed)
	if processed then return end

	if input.KeyCode == Enum.KeyCode.N then
		black = not black
		screen.Visible = black

		if not black then
			clear() -- Очищает точки только при выключении режима клавишей N
		end
	elseif input.KeyCode == Enum.KeyCode.X then
		task.spawn(scan)
	end
end)
        Fluent:Notify({
            Title = "Loaded!",
            Content = "Lidar Script loaded",
            Duration = 3 -- Время в секундах, сколько висит сообщение
        })
    end
})
Tabs.Main:AddButton({
    Title = "ChatGPT in Roblox!",
    Description = "really!!?",
    Callback = function()
    	loadstring(game:HttpGet("https://raw.githubusercontent.com/NOOB-IIT/Script-/d9da2e1b813d09cbc5cfed5d8600220470070974/ChatGPT%20Extended"))()
        Fluent:Notify({
            Title = "Loaded!",
            Content = "ChatGPT loaded",
            Duration = 3 -- Время в секундах, сколько висит сообщение
        })
    end
})
Tabs.Main:AddButton({
    Title = "Infinite Yield",
    Description = "popular admin panel",
    Callback = function()
    	loadstring(game:HttpGet('https://raw.githubusercontent.com/EdgeIY/infiniteyield/master/source'))()
        Fluent:Notify({
            Title = "Loaded!",
            Content = "Infinite Yield loaded",
            Duration = 3 -- Время в секундах, сколько висит сообщение
        })
    end
})

Tabs.Main:AddButton({
    Title = "Btr X Client Brookhaven",
    Description = "cool fe brookhaven script",
    Callback = function()
    	loadstring(game:HttpGet("https://btr-x-client.btrxclient.workers.dev/"))()
        Fluent:Notify({
            Title = "Loaded!",
            Content = "Btr X Client Brookhaven loaded",
            Duration = 3 -- Время в секундах, сколько висит сообщение
        })
    end
})

Tabs.Main:AddButton({
    Title = "All In One V2",
    Description = "same but so much better",
    Callback = function()
    	-- Minimal Utilities v4.0 (Full + WallClimb deprecated ray + no tracers)
-- language: Luau, target: Roblox Executor

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")
local StarterGui = game:GetService("StarterGui")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local TeleportService = game:GetService("TeleportService")
local VirtualUser = game:GetService("VirtualUser")
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera
local Mouse = LocalPlayer:GetMouse()

-- ===================== STATE =====================
local PlayerESP_Enabled = false
local NpcESP_Enabled = false
local Fly_Enabled = false
local CameraLockEnabled = false
local ResetEnabled_State = false
local WallClimb_Enabled = false
local Noclip_Enabled = false
local Spin_Enabled = false
local InfiniteJump_Enabled = false
local ClickTP_Enabled = false
local AntiAFK_Enabled = false
local GodMode_Enabled = false
local XRay_Enabled = false
local Freecam_Enabled = false
local TeamCheck_Enabled = true

local Show_HPBar = true
local Show_Text = true
local Show_Highlight = true
local Show_Distance = true

local Aimbot_Players = false
local Aimbot_Npc = false
local Aimbot_Key = Enum.UserInputType.MouseButton2
local Aimbot_Smoothness = 0.18
local Aimbot_FOV = 180

local Fly_Speed = 50
local WalkSpeed_Value = 16
local JumpPower_Value = 50
local Spin_Speed = 20
local FOV_Value = 70

local IsQPressed, IsEPressed = false, false
local DeathTimes = {}
local SavedWaypoint = nil
local SaveKey = Enum.KeyCode.B
local TeleportKey = Enum.KeyCode.C
local BindingState = nil
local ObjESP_Enabled = false
local ObjPickMode = false
local ActiveObjHighlight = nil
local TargetObjectName = ""
local CustomClimbAnimationId = "rbxassetid://180436334"
local isClimbing = false
local activeClimbTrack = nil
local OriginalMaterials = {}
local FreecamPart = nil
local MouseOverMenu = false

-- ===================== UTILS =====================
local function AddClickSound(button)
	if not button:IsA("TextButton") and not button:IsA("ImageButton") then return end
	local sound = Instance.new("Sound")
	sound.Name = "ClickSound"
	sound.SoundId = "rbxassetid://88442833509532"
	sound.Volume = 0.7
	sound.Parent = button
	button.MouseButton1Click:Connect(function() sound:Play() end)
	local originalSize = button.Size
	local hoverSize = UDim2.new(originalSize.X.Scale, originalSize.X.Offset + 5, originalSize.Y.Scale, originalSize.Y.Offset + 2)
	local tweenInfo = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	button.MouseEnter:Connect(function()
		TweenService:Create(button, tweenInfo, {Size = hoverSize}):Play()
	end)
	button.MouseLeave:Connect(function()
		TweenService:Create(button, tweenInfo, {Size = originalSize}):Play()
	end)
end

local function MakeResizable(frame, minSize)
	minSize = minSize or Vector2.new(180, 150)
	local resizing = false
	local resizeButton = Instance.new("TextButton")
	resizeButton.Size = UDim2.new(0, 16, 0, 16)
	resizeButton.Position = UDim2.new(1, -16, 1, -16)
	resizeButton.BackgroundTransparency = 1
	resizeButton.Text = "◢"
	resizeButton.TextColor3 = Color3.fromRGB(120, 120, 140)
	resizeButton.TextSize = 12
	resizeButton.ZIndex = 10
	resizeButton.Parent = frame
	resizeButton.MouseButton1Down:Connect(function() resizing = true end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then resizing = false end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if resizing and input.UserInputType == Enum.UserInputType.MouseMovement then
			local mousePos = UserInputService:GetMouseLocation()
			local newWidth = math.clamp(mousePos.X - frame.AbsolutePosition.X, minSize.X, 900)
			local newHeight = math.clamp(mousePos.Y - frame.AbsolutePosition.Y, minSize.Y, 900)
			frame.Size = UDim2.new(0, newWidth, 0, newHeight)
		end
	end)
end

local function ShowNotification(title, msg)
	pcall(function()
		StarterGui:SetCore("SendNotification", {Title = title, Text = msg, Duration = 3})
	end)
end

-- ===================== GUI CLEANUP =====================
local parentGui
local okGui = pcall(function()
	for _, name in ipairs({
		"MinimalUtilsGui","AnimManagerGui","ObjManagerGui","SpinManagerGui",
		"LightingManagerGui","OtherManagerGui","MusicManagerGui","TeleportsManagerGui",
		"MovementManagerGui","CombatManagerGui"
	}) do
		if CoreGui:FindFirstChild(name) then CoreGui[name]:Destroy() end
	end
	parentGui = CoreGui
end)
if not okGui or not parentGui then
	parentGui = LocalPlayer:WaitForChild("PlayerGui")
	for _, name in ipairs({
		"MinimalUtilsGui","AnimManagerGui","ObjManagerGui","SpinManagerGui",
		"LightingManagerGui","OtherManagerGui","MusicManagerGui","TeleportsManagerGui",
		"MovementManagerGui","CombatManagerGui"
	}) do
		if parentGui:FindFirstChild(name) then parentGui[name]:Destroy() end
	end
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "MinimalUtilsGui"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = parentGui

-- ===================== MAIN FRAME =====================
local MainFrame = Instance.new("Frame")
MainFrame.Size = UDim2.new(0, 255, 0, 520)
MainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
MainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
MainFrame.BackgroundColor3 = Color3.fromRGB(16, 16, 20)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Draggable = true
MainFrame.Parent = ScreenGui
MainFrame.MouseEnter:Connect(function() MouseOverMenu = true end)
MainFrame.MouseLeave:Connect(function() MouseOverMenu = false end)
MakeResizable(MainFrame, Vector2.new(220, 300))

Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 8)
local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Color3.fromRGB(50, 50, 65)
MainStroke.Thickness = 1.5
MainStroke.Parent = MainFrame

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -60, 0, 34)
Title.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
Title.BorderSizePixel = 0
Title.Text = "  Minimal Utils v4.0"
Title.TextColor3 = Color3.fromRGB(240, 240, 255)
Title.Font = Enum.Font.GothamBold
Title.TextSize = 13
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = MainFrame
Instance.new("UICorner", Title).CornerRadius = UDim.new(0, 8)

local MinBtn = Instance.new("TextButton")
MinBtn.Size = UDim2.new(0, 28, 0, 28)
MinBtn.Position = UDim2.new(1, -58, 0, 3)
MinBtn.BackgroundColor3 = Color3.fromRGB(40, 40, 55)
MinBtn.Text = "—"
MinBtn.TextColor3 = Color3.new(1,1,1)
MinBtn.Font = Enum.Font.GothamBold
MinBtn.TextSize = 14
MinBtn.Parent = MainFrame
Instance.new("UICorner", MinBtn).CornerRadius = UDim.new(0, 6)
AddClickSound(MinBtn)

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 28, 0, 28)
CloseBtn.Position = UDim2.new(1, -28, 0, 3)
CloseBtn.BackgroundColor3 = Color3.fromRGB(140, 30, 30)
CloseBtn.Text = "X"
CloseBtn.TextColor3 = Color3.new(1,1,1)
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.TextSize = 13
CloseBtn.Parent = MainFrame
Instance.new("UICorner", CloseBtn).CornerRadius = UDim.new(0, 6)
AddClickSound(CloseBtn)

local minimized = false
MinBtn.MouseButton1Click:Connect(function()
	minimized = not minimized
	MainFrame.Size = minimized and UDim2.new(0, 255, 0, 38) or UDim2.new(0, 255, 0, 520)
end)
CloseBtn.MouseButton1Click:Connect(function()
	ScreenGui.Enabled = false
	for _, g in ipairs(parentGui:GetChildren()) do
		if g.Name:match("ManagerGui$") then g.Enabled = false end
	end
end)

local ScrollingFrame = Instance.new("ScrollingFrame")
ScrollingFrame.Size = UDim2.new(1, 0, 1, -34)
ScrollingFrame.Position = UDim2.new(0, 0, 0, 34)
ScrollingFrame.BackgroundTransparency = 1
ScrollingFrame.CanvasSize = UDim2.new(0, 0, 0, 1450)
ScrollingFrame.ScrollBarThickness = 4
ScrollingFrame.ScrollBarImageColor3 = Color3.fromRGB(80, 80, 110)
ScrollingFrame.Parent = MainFrame

local function CreateToggle(text, pos, default, callback)
	local button = Instance.new("TextButton")
	button.Size = UDim2.new(0.9, 0, 0, 30)
	button.Position = pos
	button.BackgroundColor3 = default and Color3.fromRGB(18, 105, 48) or Color3.fromRGB(105, 22, 22)
	button.Text = text .. (default and ": Вкл" or ": Выкл")
	button.TextColor3 = Color3.fromRGB(240, 240, 240)
	button.Font = Enum.Font.GothamSemibold
	button.TextSize = 11
	button.AutoButtonColor = false
	button.Parent = ScrollingFrame
	Instance.new("UICorner", button).CornerRadius = UDim.new(0, 6)
	AddClickSound(button)
	local state = default
	button.MouseButton1Click:Connect(function()
		state = not state
		button.Text = text .. (state and ": Вкл" or ": Выкл")
		button.BackgroundColor3 = state and Color3.fromRGB(18, 105, 48) or Color3.fromRGB(105, 22, 22)
		callback(state)
	end)
	return button
end

local function CreateButton(text, pos, callback, color)
	local button = Instance.new("TextButton")
	button.Size = UDim2.new(0.9, 0, 0, 30)
	button.Position = pos
	button.BackgroundColor3 = color or Color3.fromRGB(32, 32, 42)
	button.Text = text
	button.TextColor3 = Color3.fromRGB(240, 240, 240)
	button.Font = Enum.Font.GothamBold
	button.TextSize = 11
	button.AutoButtonColor = false
	button.Parent = ScrollingFrame
	Instance.new("UICorner", button).CornerRadius = UDim.new(0, 6)
	AddClickSound(button)
	button.MouseButton1Click:Connect(callback)
	return button
end

local function CreateSliderBox(labelText, posY, defaultVal, minV, maxV, onChange)
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(0.9, 0, 0, 16)
	label.Position = UDim2.new(0.05, 0, 0, posY)
	label.BackgroundTransparency = 1
	label.Text = labelText
	label.TextColor3 = Color3.fromRGB(190, 190, 210)
	label.Font = Enum.Font.Gotham
	label.TextSize = 11
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = ScrollingFrame
	local box = Instance.new("TextBox")
	box.Size = UDim2.new(0.9, 0, 0, 26)
	box.Position = UDim2.new(0.05, 0, 0, posY + 16)
	box.BackgroundColor3 = Color3.fromRGB(28, 28, 38)
	box.TextColor3 = Color3.new(1,1,1)
	box.Text = tostring(defaultVal)
	box.Font = Enum.Font.Gotham
	box.TextSize = 12
	box.Parent = ScrollingFrame
	Instance.new("UICorner", box).CornerRadius = UDim.new(0, 5)
	box.FocusLost:Connect(function()
		local v = tonumber(box.Text)
		if v then
			v = math.clamp(v, minV, maxV)
			box.Text = tostring(v)
			onChange(v)
		else
			box.Text = tostring(defaultVal)
		end
	end)
	return box
end

local y = 12

-- ESP / AIM
CreateToggle("ESP Игроки", UDim2.new(0.05,0,0,y), false, function(v) PlayerESP_Enabled = v; UpdatePlayerESPState() end); y = y + 36
CreateToggle("ESP NPC", UDim2.new(0.05,0,0,y), false, function(v) NpcESP_Enabled = v; UpdateNpcESPState() end); y = y + 36
CreateToggle("Аимбот Игроки [ПКМ]", UDim2.new(0.05,0,0,y), false, function(v) Aimbot_Players = v end); y = y + 36
CreateToggle("Аимбот NPC [ПКМ]", UDim2.new(0.05,0,0,y), false, function(v) Aimbot_Npc = v end); y = y + 36
CreateToggle("Team Check (ESP/Aim)", UDim2.new(0.05,0,0,y), true, function(v) TeamCheck_Enabled = v end); y = y + 36
CreateToggle("HP Bar", UDim2.new(0.05,0,0,y), true, function(v) Show_HPBar = v end); y = y + 36
CreateToggle("Текст ESP", UDim2.new(0.05,0,0,y), true, function(v) Show_Text = v end); y = y + 36
CreateToggle("Подсветка", UDim2.new(0.05,0,0,y), true, function(v) Show_Highlight = v end); y = y + 36
CreateToggle("Дистанция в ESP", UDim2.new(0.05,0,0,y), true, function(v) Show_Distance = v end); y = y + 36

CreateSliderBox("Aimbot Smooth (0.05-1)", y, Aimbot_Smoothness, 0.05, 1, function(v) Aimbot_Smoothness = v end); y = y + 48
CreateSliderBox("Aimbot FOV px", y, Aimbot_FOV, 40, 600, function(v) Aimbot_FOV = v end); y = y + 48

-- MOVEMENT
CreateToggle("Полёт (Q/E вверх/вниз)", UDim2.new(0.05,0,0,y), false, function(v) Fly_Enabled = v end); y = y + 36
CreateToggle("Ноуклип", UDim2.new(0.05,0,0,y), false, function(v) Noclip_Enabled = v end); y = y + 36
CreateToggle("Стенолаз", UDim2.new(0.05,0,0,y), false, function(v) WallClimb_Enabled = v end); y = y + 36
CreateToggle("Бесконечный прыжок", UDim2.new(0.05,0,0,y), false, function(v) InfiniteJump_Enabled = v end); y = y + 36
CreateToggle("Click TP (ЛКМ)", UDim2.new(0.05,0,0,y), false, function(v) ClickTP_Enabled = v end); y = y + 36
CreateToggle("Спин", UDim2.new(0.05,0,0,y), false, function(v) Spin_Enabled = v end); y = y + 36

CreateSliderBox("Скорость полёта", y, Fly_Speed, 10, 300, function(v) Fly_Speed = v end); y = y + 48
CreateSliderBox("WalkSpeed", y, WalkSpeed_Value, 1, 200, function(v)
	WalkSpeed_Value = v
	local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
	if hum then hum.WalkSpeed = v end
end); y = y + 48
CreateSliderBox("JumpPower", y, JumpPower_Value, 1, 200, function(v)
	JumpPower_Value = v
	local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		pcall(function() hum.JumpPower = v end)
		pcall(function() hum.JumpHeight = v / 2.5 end)
	end
end); y = y + 48
CreateSliderBox("Скорость спина", y, Spin_Speed, 1, 100, function(v) Spin_Speed = v end); y = y + 48

-- OTHER TOGGLES
CreateToggle("GodMode (локальный)", UDim2.new(0.05,0,0,y), false, function(v) GodMode_Enabled = v end); y = y + 36
CreateToggle("Anti-AFK", UDim2.new(0.05,0,0,y), false, function(v) AntiAFK_Enabled = v end); y = y + 36
CreateToggle("XRay (прозрачные стены)", UDim2.new(0.05,0,0,y), false, function(v)
	XRay_Enabled = v
	ApplyXRay(v)
end); y = y + 36
CreateToggle("Freecam (F)", UDim2.new(0.05,0,0,y), false, function(v)
	Freecam_Enabled = v
	ToggleFreecam(v)
end); y = y + 36
CreateToggle("Камера-лок [X]", UDim2.new(0.05,0,0,y), false, function(v)
	CameraLockEnabled = v
	if not v then
		Camera.CameraType = Enum.CameraType.Custom
		if LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid") then
			Camera.CameraSubject = LocalPlayer.Character.Humanoid
		end
	end
end); y = y + 36
CreateToggle("Ресет кнопка + R", UDim2.new(0.05,0,0,y), false, function(v) ResetEnabled_State = v end); y = y + 36

CreateSliderBox("FOV камеры", y, FOV_Value, 30, 120, function(v)
	FOV_Value = v
	Camera.FieldOfView = v
end); y = y + 48

-- BUTTONS
CreateButton("Сесть / Встать", UDim2.new(0.05,0,0,y), function()
	local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		if hum.Sit then
			hum.Sit = false
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		else
			hum.Sit = true
		end
	end
end); y = y + 36

CreateButton("Сохранить точку (B)", UDim2.new(0.05,0,0,y), function()
	local root = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	if root then SavedWaypoint = root.CFrame; ShowNotification("Waypoint", "Точка сохранена") end
end); y = y + 36

CreateButton("ТП к точке (C)", UDim2.new(0.05,0,0,y), function()
	local root = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	if root and SavedWaypoint then root.CFrame = SavedWaypoint end
end); y = y + 36

local SaveKeyButton = CreateButton("Клавиша Save: " .. SaveKey.Name, UDim2.new(0.05,0,0,y), function() BindingState = "Save" end)
SaveKeyButton.Name = "SaveKeyButton"; y = y + 36
local TPKeyButton = CreateButton("Клавиша TP: " .. TeleportKey.Name, UDim2.new(0.05,0,0,y), function() BindingState = "Teleport" end)
TPKeyButton.Name = "TPKeyButton"; y = y + 36

CreateButton("Копировать Position", UDim2.new(0.05,0,0,y), function()
	local root = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	if root then
		local p = root.Position
		local str = string.format("%.1f, %.1f, %.1f", p.X, p.Y, p.Z)
		pcall(function() setclipboard(str) end)
		ShowNotification("Copied", str)
	end
end); y = y + 36

CreateButton("Rejoin / Server Hop", UDim2.new(0.05,0,0,y), function()
	pcall(function()
		TeleportService:Teleport(game.PlaceId, LocalPlayer)
	end)
end, Color3.fromRGB(80, 40, 20)); y = y + 36

CreateButton("Открыть Анимации", UDim2.new(0.05,0,0,y), function()
	local g = parentGui:FindFirstChild("AnimManagerGui")
	if g then g.Enabled = not g.Enabled end
end); y = y + 36
CreateButton("Менеджер объектов", UDim2.new(0.05,0,0,y), function()
	local g = parentGui:FindFirstChild("ObjManagerGui")
	if g then g.Enabled = not g.Enabled end
end); y = y + 36
CreateButton("Телепорты к игрокам", UDim2.new(0.05,0,0,y), function()
	local g = parentGui:FindFirstChild("TeleportsManagerGui")
	if g then g.Enabled = not g.Enabled end
end); y = y + 36
CreateButton("Музыкальный плеер", UDim2.new(0.05,0,0,y), function()
	local g = parentGui:FindFirstChild("MusicManagerGui")
	if g then g.Enabled = not g.Enabled end
end); y = y + 36
CreateButton("Свет / Графика", UDim2.new(0.05,0,0,y), function()
	local g = parentGui:FindFirstChild("LightingManagerGui")
	if g then g.Enabled = not g.Enabled end
end); y = y + 36
CreateButton("Другое", UDim2.new(0.05,0,0,y), function()
	local g = parentGui:FindFirstChild("OtherManagerGui")
	if g then g.Enabled = not g.Enabled end
end); y = y + 36

ScrollingFrame.CanvasSize = UDim2.new(0, 0, 0, y + 20)

-- ===================== XRAY =====================
function ApplyXRay(enable)
	if enable then
		for _, obj in ipairs(workspace:GetDescendants()) do
			if obj:IsA("BasePart") and not obj:IsDescendantOf(LocalPlayer.Character or workspace) then
				if obj.Transparency < 0.8 and obj.CanCollide then
					OriginalMaterials[obj] = {trans = obj.Transparency, mat = obj.Material}
					obj.Transparency = 0.65
					obj.Material = Enum.Material.ForceField
				end
			end
		end
	else
		for part, data in pairs(OriginalMaterials) do
			if part and part.Parent then
				part.Transparency = data.trans
				part.Material = data.mat
			end
		end
		OriginalMaterials = {}
	end
end

-- ===================== FREECAM =====================
function ToggleFreecam(on)
	if on then
		if FreecamPart then FreecamPart:Destroy() end
		FreecamPart = Instance.new("Part")
		FreecamPart.Size = Vector3.new(1,1,1)
		FreecamPart.Transparency = 1
		FreecamPart.Anchored = true
		FreecamPart.CanCollide = false
		FreecamPart.CFrame = Camera.CFrame
		FreecamPart.Parent = workspace
		Camera.CameraType = Enum.CameraType.Scriptable
		Camera.CameraSubject = FreecamPart
	else
		if FreecamPart then FreecamPart:Destroy(); FreecamPart = nil end
		Camera.CameraType = Enum.CameraType.Custom
		if LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid") then
			Camera.CameraSubject = LocalPlayer.Character.Humanoid
		end
	end
end

-- ===================== TELEPORTS GUI =====================
local TeleportsScreenGui = Instance.new("ScreenGui")
TeleportsScreenGui.Name = "TeleportsManagerGui"
TeleportsScreenGui.Parent = parentGui
TeleportsScreenGui.ResetOnSpawn = false
TeleportsScreenGui.Enabled = false

local TeleportsMainFrame = Instance.new("Frame")
TeleportsMainFrame.Size = UDim2.new(0, 270, 0, 380)
TeleportsMainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
TeleportsMainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
TeleportsMainFrame.BackgroundColor3 = Color3.fromRGB(16, 16, 20)
TeleportsMainFrame.BorderSizePixel = 0
TeleportsMainFrame.Active = true
TeleportsMainFrame.Draggable = true
TeleportsMainFrame.Parent = TeleportsScreenGui
MakeResizable(TeleportsMainFrame, Vector2.new(200, 200))
Instance.new("UICorner", TeleportsMainFrame).CornerRadius = UDim.new(0, 8)
Instance.new("UIStroke", TeleportsMainFrame).Color = Color3.fromRGB(50, 50, 65)

local TeleportsTitle = Instance.new("TextLabel")
TeleportsTitle.Size = UDim2.new(1, 0, 0, 34)
TeleportsTitle.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
TeleportsTitle.Text = "  Телепорты к игрокам"
TeleportsTitle.TextColor3 = Color3.fromRGB(240, 240, 255)
TeleportsTitle.Font = Enum.Font.GothamBold
TeleportsTitle.TextSize = 13
TeleportsTitle.TextXAlignment = Enum.TextXAlignment.Left
TeleportsTitle.Parent = TeleportsMainFrame
Instance.new("UICorner", TeleportsTitle).CornerRadius = UDim.new(0, 8)

local PlayersScrollingFrame = Instance.new("ScrollingFrame")
PlayersScrollingFrame.Size = UDim2.new(0.92, 0, 1, -48)
PlayersScrollingFrame.Position = UDim2.new(0.04, 0, 0, 42)
PlayersScrollingFrame.BackgroundTransparency = 1
PlayersScrollingFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
PlayersScrollingFrame.ScrollBarThickness = 4
PlayersScrollingFrame.Parent = TeleportsMainFrame

local function RefreshPlayerList()
	for _, c in ipairs(PlayersScrollingFrame:GetChildren()) do
		if c:IsA("TextButton") then c:Destroy() end
	end
	local posY, total = 0, 0
	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LocalPlayer then
			local pButton = Instance.new("TextButton")
			pButton.Size = UDim2.new(1, 0, 0, 34)
			pButton.Position = UDim2.new(0, 0, 0, posY)
			pButton.BackgroundColor3 = Color3.fromRGB(28, 28, 38)
			pButton.Text = ""
			pButton.AutoButtonColor = false
			pButton.Parent = PlayersScrollingFrame
			Instance.new("UICorner", pButton).CornerRadius = UDim.new(0, 6)
			AddClickSound(pButton)

			local avatarImg = Instance.new("ImageLabel")
			avatarImg.Size = UDim2.new(0, 26, 0, 26)
			avatarImg.Position = UDim2.new(0, 4, 0.5, -13)
			avatarImg.BackgroundTransparency = 1
			pcall(function()
				avatarImg.Image = Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
			end)
			avatarImg.Parent = pButton
			Instance.new("UICorner", avatarImg).CornerRadius = UDim.new(1, 0)

			local nameLabel = Instance.new("TextLabel")
			nameLabel.Size = UDim2.new(1, -36, 1, 0)
			nameLabel.Position = UDim2.new(0, 36, 0, 0)
			nameLabel.BackgroundTransparency = 1
			nameLabel.Text = string.format(" %s (@%s)", player.DisplayName, player.Name)
			nameLabel.TextColor3 = Color3.fromRGB(235, 235, 245)
			nameLabel.Font = Enum.Font.GothamSemibold
			nameLabel.TextSize = 11
			nameLabel.TextXAlignment = Enum.TextXAlignment.Left
			nameLabel.Parent = pButton

			pButton.MouseButton1Click:Connect(function()
				local char = LocalPlayer.Character
				local targetChar = player.Character
				if char and char:FindFirstChild("HumanoidRootPart") and targetChar and targetChar:FindFirstChild("HumanoidRootPart") then
					char.HumanoidRootPart.CFrame = targetChar.HumanoidRootPart.CFrame + Vector3.new(0, 3, 0)
					ShowNotification("Телепорт", "→ " .. player.DisplayName)
				else
					ShowNotification("Ошибка", "Игрок недоступен")
				end
			end)
			posY = posY + 38
			total = total + 38
		end
	end
	PlayersScrollingFrame.CanvasSize = UDim2.new(0, 0, 0, total)
end
Players.PlayerAdded:Connect(RefreshPlayerList)
Players.PlayerRemoving:Connect(RefreshPlayerList)
task.spawn(RefreshPlayerList)

-- ===================== MUSIC =====================
local MusicScreenGui = Instance.new("ScreenGui")
MusicScreenGui.Name = "MusicManagerGui"
MusicScreenGui.Parent = parentGui
MusicScreenGui.ResetOnSpawn = false
MusicScreenGui.Enabled = false

local MusicMainFrame = Instance.new("Frame")
MusicMainFrame.Size = UDim2.new(0, 270, 0, 360)
MusicMainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
MusicMainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
MusicMainFrame.BackgroundColor3 = Color3.fromRGB(16, 16, 20)
MusicMainFrame.BorderSizePixel = 0
MusicMainFrame.Active = true
MusicMainFrame.Draggable = true
MusicMainFrame.Parent = MusicScreenGui
MakeResizable(MusicMainFrame, Vector2.new(220, 280))
Instance.new("UICorner", MusicMainFrame).CornerRadius = UDim.new(0, 8)

local MusicTitle = Instance.new("TextLabel")
MusicTitle.Size = UDim2.new(1, 0, 0, 34)
MusicTitle.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
MusicTitle.Text = "  Музыкальный Плеер"
MusicTitle.TextColor3 = Color3.fromRGB(240, 240, 255)
MusicTitle.Font = Enum.Font.GothamBold
MusicTitle.TextSize = 13
MusicTitle.TextXAlignment = Enum.TextXAlignment.Left
MusicTitle.Parent = MusicMainFrame
Instance.new("UICorner", MusicTitle).CornerRadius = UDim.new(0, 8)

local MusicIdBox = Instance.new("TextBox")
MusicIdBox.Size = UDim2.new(0.9, 0, 0, 30)
MusicIdBox.Position = UDim2.new(0.05, 0, 0, 44)
MusicIdBox.BackgroundColor3 = Color3.fromRGB(28, 28, 38)
MusicIdBox.TextColor3 = Color3.new(1,1,1)
MusicIdBox.PlaceholderText = "ID аудио (только цифры)"
MusicIdBox.PlaceholderColor3 = Color3.fromRGB(110, 110, 130)
MusicIdBox.Text = ""
MusicIdBox.Font = Enum.Font.Gotham
MusicIdBox.TextSize = 12
MusicIdBox.Parent = MusicMainFrame
Instance.new("UICorner", MusicIdBox).CornerRadius = UDim.new(0, 6)

local TimelineBar = Instance.new("TextButton")
TimelineBar.Size = UDim2.new(0.9, 0, 0, 12)
TimelineBar.Position = UDim2.new(0.05, 0, 0, 82)
TimelineBar.BackgroundColor3 = Color3.fromRGB(28, 28, 38)
TimelineBar.Text = ""
TimelineBar.AutoButtonColor = false
TimelineBar.Parent = MusicMainFrame
Instance.new("UICorner", TimelineBar).CornerRadius = UDim.new(0, 4)
AddClickSound(TimelineBar)

local TimelineFill = Instance.new("Frame")
TimelineFill.Size = UDim2.new(0, 0, 1, 0)
TimelineFill.BackgroundColor3 = Color3.fromRGB(0, 140, 255)
TimelineFill.BorderSizePixel = 0
TimelineFill.Parent = TimelineBar
Instance.new("UICorner", TimelineFill).CornerRadius = UDim.new(0, 4)

local TimeLabel = Instance.new("TextLabel")
TimeLabel.Size = UDim2.new(0.9, 0, 0, 15)
TimeLabel.Position = UDim2.new(0.05, 0, 0, 98)
TimeLabel.BackgroundTransparency = 1
TimeLabel.Text = "00:00 / 00:00"
TimeLabel.TextColor3 = Color3.fromRGB(170, 170, 190)
TimeLabel.Font = Enum.Font.Gotham
TimeLabel.TextSize = 11
TimeLabel.TextXAlignment = Enum.TextXAlignment.Center
TimeLabel.Parent = MusicMainFrame

local function makeMusicBtn(text, pos, color)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0.43, 0, 0, 30)
	b.Position = pos
	b.BackgroundColor3 = color
	b.Text = text
	b.TextColor3 = Color3.new(1,1,1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 12
	b.AutoButtonColor = false
	b.Parent = MusicMainFrame
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
	AddClickSound(b)
	return b
end

local PlayMusicBtn = makeMusicBtn("Включить", UDim2.new(0.05,0,0,120), Color3.fromRGB(18,105,48))
local PauseMusicBtn = makeMusicBtn("Пауза", UDim2.new(0.52,0,0,120), Color3.fromRGB(120,85,10))

local LoopToggleBtn = Instance.new("TextButton")
LoopToggleBtn.Size = UDim2.new(0.9, 0, 0, 30)
LoopToggleBtn.Position = UDim2.new(0.05, 0, 0, 158)
LoopToggleBtn.BackgroundColor3 = Color3.fromRGB(18,105,48)
LoopToggleBtn.Text = "Повтор: Вкл"
LoopToggleBtn.TextColor3 = Color3.new(1,1,1)
LoopToggleBtn.Font = Enum.Font.GothamBold
LoopToggleBtn.TextSize = 12
LoopToggleBtn.Parent = MusicMainFrame
Instance.new("UICorner", LoopToggleBtn).CornerRadius = UDim.new(0, 6)
AddClickSound(LoopToggleBtn)

local VolumeBox = Instance.new("TextBox")
VolumeBox.Size = UDim2.new(0.9, 0, 0, 26)
VolumeBox.Position = UDim2.new(0.05, 0, 0, 210)
VolumeBox.BackgroundColor3 = Color3.fromRGB(28,28,38)
VolumeBox.TextColor3 = Color3.new(1,1,1)
VolumeBox.Text = "0.5"
VolumeBox.Font = Enum.Font.Gotham
VolumeBox.TextSize = 12
VolumeBox.Parent = MusicMainFrame
Instance.new("UICorner", VolumeBox).CornerRadius = UDim.new(0, 5)

local SpeedBox = Instance.new("TextBox")
SpeedBox.Size = UDim2.new(0.9, 0, 0, 26)
SpeedBox.Position = UDim2.new(0.05, 0, 0, 255)
SpeedBox.BackgroundColor3 = Color3.fromRGB(28,28,38)
SpeedBox.TextColor3 = Color3.new(1,1,1)
SpeedBox.Text = "1"
SpeedBox.Font = Enum.Font.Gotham
SpeedBox.TextSize = 12
SpeedBox.Parent = MusicMainFrame
Instance.new("UICorner", SpeedBox).CornerRadius = UDim.new(0, 5)

local volLbl = Instance.new("TextLabel")
volLbl.Size = UDim2.new(0.9,0,0,14)
volLbl.Position = UDim2.new(0.05,0,0,196)
volLbl.BackgroundTransparency = 1
volLbl.Text = "Громкость 0-5"
volLbl.TextColor3 = Color3.fromRGB(180,180,200)
volLbl.Font = Enum.Font.Gotham
volLbl.TextSize = 10
volLbl.TextXAlignment = Enum.TextXAlignment.Left
volLbl.Parent = MusicMainFrame

local spdLbl = Instance.new("TextLabel")
spdLbl.Size = UDim2.new(0.9,0,0,14)
spdLbl.Position = UDim2.new(0.05,0,0,241)
spdLbl.BackgroundTransparency = 1
spdLbl.Text = "Скорость 0.1-3"
spdLbl.TextColor3 = Color3.fromRGB(180,180,200)
spdLbl.Font = Enum.Font.Gotham
spdLbl.TextSize = 10
spdLbl.TextXAlignment = Enum.TextXAlignment.Left
spdLbl.Parent = MusicMainFrame

local StopMusicBtn = Instance.new("TextButton")
StopMusicBtn.Size = UDim2.new(0.9, 0, 0, 30)
StopMusicBtn.Position = UDim2.new(0.05, 0, 0, 295)
StopMusicBtn.BackgroundColor3 = Color3.fromRGB(105,22,22)
StopMusicBtn.Text = "Стоп"
StopMusicBtn.TextColor3 = Color3.new(1,1,1)
StopMusicBtn.Font = Enum.Font.GothamBold
StopMusicBtn.TextSize = 12
StopMusicBtn.Parent = MusicMainFrame
Instance.new("UICorner", StopMusicBtn).CornerRadius = UDim.new(0, 6)
AddClickSound(StopMusicBtn)

local BackgroundSound = Instance.new("Sound")
BackgroundSound.Name = "CustomBackgroundMusic"
BackgroundSound.Looped = true
BackgroundSound.Volume = 0.5
BackgroundSound.PlaybackSpeed = 1
BackgroundSound.Parent = SoundService

local function FormatTime(sec)
	if not sec or sec ~= sec or sec == math.huge then return "00:00" end
	return string.format("%02d:%02d", math.floor(sec/60), math.floor(sec%60))
end

local isPaused = false
PlayMusicBtn.MouseButton1Click:Connect(function()
	local rawId = MusicIdBox.Text:match("%d+")
	if rawId then
		BackgroundSound.SoundId = "rbxassetid://" .. rawId
		BackgroundSound.TimePosition = 0
		BackgroundSound:Play()
		isPaused = false
		PauseMusicBtn.Text = "Пауза"
	end
end)
PauseMusicBtn.MouseButton1Click:Connect(function()
	if BackgroundSound.IsPlaying then
		BackgroundSound:Pause()
		isPaused = true
		PauseMusicBtn.Text = "Продолжить"
	elseif isPaused then
		BackgroundSound:Resume()
		isPaused = false
		PauseMusicBtn.Text = "Пауза"
	end
end)
StopMusicBtn.MouseButton1Click:Connect(function()
	BackgroundSound:Stop()
	BackgroundSound.TimePosition = 0
	isPaused = false
	PauseMusicBtn.Text = "Пауза"
end)
LoopToggleBtn.MouseButton1Click:Connect(function()
	BackgroundSound.Looped = not BackgroundSound.Looped
	LoopToggleBtn.Text = BackgroundSound.Looped and "Повтор: Вкл" or "Повтор: Выкл"
	LoopToggleBtn.BackgroundColor3 = BackgroundSound.Looped and Color3.fromRGB(18,105,48) or Color3.fromRGB(105,22,22)
end)
VolumeBox.FocusLost:Connect(function()
	local v = tonumber(VolumeBox.Text)
	if v then BackgroundSound.Volume = math.clamp(v, 0, 5) else VolumeBox.Text = tostring(BackgroundSound.Volume) end
end)
SpeedBox.FocusLost:Connect(function()
	local v = tonumber(SpeedBox.Text)
	if v then BackgroundSound.PlaybackSpeed = math.clamp(v, 0.1, 3) else SpeedBox.Text = tostring(BackgroundSound.PlaybackSpeed) end
end)
TimelineBar.MouseButton1Down:Connect(function()
	if BackgroundSound.TimeLength > 0 then
		local mx = UserInputService:GetMouseLocation()
		local rel = math.clamp(mx.X - TimelineBar.AbsolutePosition.X, 0, TimelineBar.AbsoluteSize.X)
		BackgroundSound.TimePosition = (rel / TimelineBar.AbsoluteSize.X) * BackgroundSound.TimeLength
	end
end)
RunService.RenderStepped:Connect(function()
	if MusicScreenGui.Enabled and BackgroundSound.SoundId ~= "" then
		local cur, len = BackgroundSound.TimePosition, BackgroundSound.TimeLength
		if len > 0 then
			TimelineFill.Size = UDim2.new(math.clamp(cur/len, 0, 1), 0, 1, 0)
			TimeLabel.Text = FormatTime(cur) .. " / " .. FormatTime(len)
		end
	end
end)

-- ===================== OTHER =====================
local OtherScreenGui = Instance.new("ScreenGui")
OtherScreenGui.Name = "OtherManagerGui"
OtherScreenGui.Parent = parentGui
OtherScreenGui.ResetOnSpawn = false
OtherScreenGui.Enabled = false
local OtherMainFrame = Instance.new("Frame")
OtherMainFrame.Size = UDim2.new(0, 250, 0, 160)
OtherMainFrame.AnchorPoint = Vector2.new(0.5,0.5)
OtherMainFrame.Position = UDim2.new(0.5,0,0.5,0)
OtherMainFrame.BackgroundColor3 = Color3.fromRGB(16,16,20)
OtherMainFrame.Active = true
OtherMainFrame.Draggable = true
OtherMainFrame.Parent = OtherScreenGui
Instance.new("UICorner", OtherMainFrame).CornerRadius = UDim.new(0,8)
MakeResizable(OtherMainFrame)
local OtherTitle = Instance.new("TextLabel")
OtherTitle.Size = UDim2.new(1,0,0,34)
OtherTitle.BackgroundColor3 = Color3.fromRGB(22,22,28)
OtherTitle.Text = "  Другое"
OtherTitle.TextColor3 = Color3.new(1,1,1)
OtherTitle.Font = Enum.Font.GothamBold
OtherTitle.TextSize = 13
OtherTitle.TextXAlignment = Enum.TextXAlignment.Left
OtherTitle.Parent = OtherMainFrame
Instance.new("UICorner", OtherTitle).CornerRadius = UDim.new(0,8)

local NoclipToggleBtn = Instance.new("TextButton")
NoclipToggleBtn.Size = UDim2.new(0.9,0,0,30)
NoclipToggleBtn.Position = UDim2.new(0.05,0,0,48)
NoclipToggleBtn.BackgroundColor3 = Color3.fromRGB(105,22,22)
NoclipToggleBtn.Text = "Ноуклип: Выкл"
NoclipToggleBtn.TextColor3 = Color3.new(1,1,1)
NoclipToggleBtn.Font = Enum.Font.GothamBold
NoclipToggleBtn.TextSize = 12
NoclipToggleBtn.Parent = OtherMainFrame
Instance.new("UICorner", NoclipToggleBtn).CornerRadius = UDim.new(0,6)
AddClickSound(NoclipToggleBtn)
NoclipToggleBtn.MouseButton1Click:Connect(function()
	Noclip_Enabled = not Noclip_Enabled
	NoclipToggleBtn.Text = "Ноуклип: " .. (Noclip_Enabled and "Вкл" or "Выкл")
	NoclipToggleBtn.BackgroundColor3 = Noclip_Enabled and Color3.fromRGB(18,105,48) or Color3.fromRGB(105,22,22)
end)

local RejoinBtn = Instance.new("TextButton")
RejoinBtn.Size = UDim2.new(0.9,0,0,30)
RejoinBtn.Position = UDim2.new(0.05,0,0,90)
RejoinBtn.BackgroundColor3 = Color3.fromRGB(90,40,20)
RejoinBtn.Text = "Rejoin сервер"
RejoinBtn.TextColor3 = Color3.new(1,1,1)
RejoinBtn.Font = Enum.Font.GothamBold
RejoinBtn.TextSize = 12
RejoinBtn.Parent = OtherMainFrame
Instance.new("UICorner", RejoinBtn).CornerRadius = UDim.new(0,6)
AddClickSound(RejoinBtn)
RejoinBtn.MouseButton1Click:Connect(function()
	pcall(function() TeleportService:Teleport(game.PlaceId, LocalPlayer) end)
end)

-- ===================== LIGHTING =====================
local LightingScreenGui = Instance.new("ScreenGui")
LightingScreenGui.Name = "LightingManagerGui"
LightingScreenGui.Parent = parentGui
LightingScreenGui.ResetOnSpawn = false
LightingScreenGui.Enabled = false
local LightingMainFrame = Instance.new("Frame")
LightingMainFrame.Size = UDim2.new(0, 250, 0, 300)
LightingMainFrame.AnchorPoint = Vector2.new(0.5,0.5)
LightingMainFrame.Position = UDim2.new(0.5,0,0.5,0)
LightingMainFrame.BackgroundColor3 = Color3.fromRGB(16,16,20)
LightingMainFrame.Active = true
LightingMainFrame.Draggable = true
LightingMainFrame.Parent = LightingScreenGui
Instance.new("UICorner", LightingMainFrame).CornerRadius = UDim.new(0,8)
MakeResizable(LightingMainFrame)
local LightingTitle = Instance.new("TextLabel")
LightingTitle.Size = UDim2.new(1,0,0,34)
LightingTitle.BackgroundColor3 = Color3.fromRGB(22,22,28)
LightingTitle.Text = "  Свет и Графика"
LightingTitle.TextColor3 = Color3.new(1,1,1)
LightingTitle.Font = Enum.Font.GothamBold
LightingTitle.TextSize = 13
LightingTitle.TextXAlignment = Enum.TextXAlignment.Left
LightingTitle.Parent = LightingMainFrame
Instance.new("UICorner", LightingTitle).CornerRadius = UDim.new(0,8)

local function lightBtn(text, yPos, col, fn)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0.9,0,0,28)
	b.Position = UDim2.new(0.05,0,0,yPos)
	b.BackgroundColor3 = col
	b.Text = text
	b.TextColor3 = Color3.new(1,1,1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 11
	b.Parent = LightingMainFrame
	Instance.new("UICorner", b).CornerRadius = UDim.new(0,6)
	AddClickSound(b)
	b.MouseButton1Click:Connect(fn)
	return b
end
lightBtn("Soft Light", 48, Color3.fromRGB(18,105,48), function()
	pcall(function()
		Lighting.Brightness = 2; Lighting.ClockTime = 14
		Lighting.OutdoorAmbient = Color3.fromRGB(120,120,120)
		Lighting.Ambient = Color3.fromRGB(100,100,100)
		Lighting.GlobalShadows = true
	end)
end)
lightBtn("Realistic", 82, Color3.fromRGB(35,35,45), function()
	pcall(function()
		Lighting.Brightness = 1.5; Lighting.ClockTime = 12
		Lighting.OutdoorAmbient = Color3.fromRGB(50,50,50)
		Lighting.Ambient = Color3.fromRGB(40,40,40)
		Lighting.GlobalShadows = true
	end)
end)
lightBtn("Future Tech", 116, Color3.fromRGB(0,110,170), function()
	pcall(function() Lighting.Technology = Enum.Technology.Future end)
end)
lightBtn("ShadowMap", 150, Color3.fromRGB(35,35,45), function()
	pcall(function() Lighting.Technology = Enum.Technology.ShadowMap end)
end)
lightBtn("Compatibility", 184, Color3.fromRGB(35,35,45), function()
	pcall(function() Lighting.Technology = Enum.Technology.Compatibility end)
end)
local FullBrightActive = false
local fbBtn = lightBtn("FullBright: Выкл", 218, Color3.fromRGB(105,22,22), function()
	FullBrightActive = not FullBrightActive
	fbBtn.Text = "FullBright: " .. (FullBrightActive and "Вкл" or "Выкл")
	fbBtn.BackgroundColor3 = FullBrightActive and Color3.fromRGB(18,105,48) or Color3.fromRGB(105,22,22)
	pcall(function()
		if FullBrightActive then
			Lighting.Brightness = 3; Lighting.ClockTime = 12
			Lighting.OutdoorAmbient = Color3.fromRGB(255,255,255)
			Lighting.Ambient = Color3.fromRGB(255,255,255)
			Lighting.GlobalShadows = false
		else
			Lighting.Brightness = 2; Lighting.GlobalShadows = true
		end
	end)
end)

-- ===================== SPIN =====================
local SpinScreenGui = Instance.new("ScreenGui")
SpinScreenGui.Name = "SpinManagerGui"
SpinScreenGui.Parent = parentGui
SpinScreenGui.ResetOnSpawn = false
SpinScreenGui.Enabled = false
local SpinMainFrame = Instance.new("Frame")
SpinMainFrame.Size = UDim2.new(0, 240, 0, 150)
SpinMainFrame.AnchorPoint = Vector2.new(0.5,0.5)
SpinMainFrame.Position = UDim2.new(0.5,0,0.5,0)
SpinMainFrame.BackgroundColor3 = Color3.fromRGB(16,16,20)
SpinMainFrame.Active = true
SpinMainFrame.Draggable = true
SpinMainFrame.Parent = SpinScreenGui
Instance.new("UICorner", SpinMainFrame).CornerRadius = UDim.new(0,8)
local SpinTitle = Instance.new("TextLabel")
SpinTitle.Size = UDim2.new(1,0,0,34)
SpinTitle.BackgroundColor3 = Color3.fromRGB(22,22,28)
SpinTitle.Text = "  Спин"
SpinTitle.TextColor3 = Color3.new(1,1,1)
SpinTitle.Font = Enum.Font.GothamBold
SpinTitle.TextSize = 13
SpinTitle.TextXAlignment = Enum.TextXAlignment.Left
SpinTitle.Parent = SpinMainFrame
Instance.new("UICorner", SpinTitle).CornerRadius = UDim.new(0,8)
local SpinToggleBtn = Instance.new("TextButton")
SpinToggleBtn.Size = UDim2.new(0.9,0,0,30)
SpinToggleBtn.Position = UDim2.new(0.05,0,0,48)
SpinToggleBtn.BackgroundColor3 = Color3.fromRGB(105,22,22)
SpinToggleBtn.Text = "Спин: Выкл"
SpinToggleBtn.TextColor3 = Color3.new(1,1,1)
SpinToggleBtn.Font = Enum.Font.GothamBold
SpinToggleBtn.TextSize = 12
SpinToggleBtn.Parent = SpinMainFrame
Instance.new("UICorner", SpinToggleBtn).CornerRadius = UDim.new(0,6)
AddClickSound(SpinToggleBtn)
SpinToggleBtn.MouseButton1Click:Connect(function()
	Spin_Enabled = not Spin_Enabled
	SpinToggleBtn.Text = "Спин: " .. (Spin_Enabled and "Вкл" or "Выкл")
	SpinToggleBtn.BackgroundColor3 = Spin_Enabled and Color3.fromRGB(18,105,48) or Color3.fromRGB(105,22,22)
end)
local SpinSpeedBox = Instance.new("TextBox")
SpinSpeedBox.Size = UDim2.new(0.9,0,0,28)
SpinSpeedBox.Position = UDim2.new(0.05,0,0,90)
SpinSpeedBox.BackgroundColor3 = Color3.fromRGB(28,28,38)
SpinSpeedBox.TextColor3 = Color3.new(1,1,1)
SpinSpeedBox.Text = tostring(Spin_Speed)
SpinSpeedBox.Font = Enum.Font.Gotham
SpinSpeedBox.TextSize = 12
SpinSpeedBox.Parent = SpinMainFrame
Instance.new("UICorner", SpinSpeedBox).CornerRadius = UDim.new(0,5)
SpinSpeedBox.FocusLost:Connect(function()
	local v = tonumber(SpinSpeedBox.Text)
	if v then Spin_Speed = v else SpinSpeedBox.Text = tostring(Spin_Speed) end
end)

-- ===================== ANIM (minimal stub that opens) =====================
local AnimScreenGui = Instance.new("ScreenGui")
AnimScreenGui.Name = "AnimManagerGui"
AnimScreenGui.Parent = parentGui
AnimScreenGui.ResetOnSpawn = false
AnimScreenGui.Enabled = false

-- ===================== OBJ MANAGER =====================
local ObjScreenGui = Instance.new("ScreenGui")
ObjScreenGui.Name = "ObjManagerGui"
ObjScreenGui.Parent = parentGui
ObjScreenGui.ResetOnSpawn = false
ObjScreenGui.Enabled = false
local ObjMainFrame = Instance.new("Frame")
ObjMainFrame.Size = UDim2.new(0, 250, 0, 280)
ObjMainFrame.AnchorPoint = Vector2.new(0.5,0.5)
ObjMainFrame.Position = UDim2.new(0.5,0,0.5,0)
ObjMainFrame.BackgroundColor3 = Color3.fromRGB(16,16,20)
ObjMainFrame.Active = true
ObjMainFrame.Draggable = true
ObjMainFrame.Parent = ObjScreenGui
Instance.new("UICorner", ObjMainFrame).CornerRadius = UDim.new(0,8)
MakeResizable(ObjMainFrame)
local ObjTitle = Instance.new("TextLabel")
ObjTitle.Size = UDim2.new(1,0,0,34)
ObjTitle.BackgroundColor3 = Color3.fromRGB(22,22,28)
ObjTitle.Text = "  Объекты"
ObjTitle.TextColor3 = Color3.new(1,1,1)
ObjTitle.Font = Enum.Font.GothamBold
ObjTitle.TextSize = 13
ObjTitle.TextXAlignment = Enum.TextXAlignment.Left
ObjTitle.Parent = ObjMainFrame
Instance.new("UICorner", ObjTitle).CornerRadius = UDim.new(0,8)
local ObjInputBox = Instance.new("TextBox")
ObjInputBox.Size = UDim2.new(0.9,0,0,30)
ObjInputBox.Position = UDim2.new(0.05,0,0,44)
ObjInputBox.BackgroundColor3 = Color3.fromRGB(28,28,38)
ObjInputBox.TextColor3 = Color3.new(1,1,1)
ObjInputBox.PlaceholderText = "Имя объекта"
ObjInputBox.Text = ""
ObjInputBox.Font = Enum.Font.Gotham
ObjInputBox.TextSize = 12
ObjInputBox.Parent = ObjMainFrame
Instance.new("UICorner", ObjInputBox).CornerRadius = UDim.new(0,6)

local function FindObjectInWorkspace(name)
	if name == "" then return nil end
	return workspace:FindFirstChild(name, true)
end
local function UpdateObjHighlight()
	if ActiveObjHighlight then ActiveObjHighlight:Destroy(); ActiveObjHighlight = nil end
	if not ObjESP_Enabled then return end
	local obj = FindObjectInWorkspace(ObjInputBox.Text)
	if obj then
		ActiveObjHighlight = Instance.new("Highlight")
		ActiveObjHighlight.FillColor = Color3.fromRGB(0,255,255)
		ActiveObjHighlight.FillTransparency = 0.5
		ActiveObjHighlight.OutlineColor = Color3.new(1,1,1)
		ActiveObjHighlight.Parent = obj
	end
end

local TPObjButton = Instance.new("TextButton")
TPObjButton.Size = UDim2.new(0.9,0,0,30)
TPObjButton.Position = UDim2.new(0.05,0,0,82)
TPObjButton.BackgroundColor3 = Color3.fromRGB(0,95,140)
TPObjButton.Text = "ТП к объекту"
TPObjButton.TextColor3 = Color3.new(1,1,1)
TPObjButton.Font = Enum.Font.GothamBold
TPObjButton.TextSize = 12
TPObjButton.Parent = ObjMainFrame
Instance.new("UICorner", TPObjButton).CornerRadius = UDim.new(0,6)
AddClickSound(TPObjButton)
TPObjButton.MouseButton1Click:Connect(function()
	local obj = FindObjectInWorkspace(ObjInputBox.Text)
	local root = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	if not obj or not root then ShowNotification("Ошибка", "Не найдено"); return end
	local part = obj:IsA("BasePart") and obj or (obj.PrimaryPart or obj:FindFirstChildOfClass("BasePart"))
	if part then root.CFrame = part.CFrame + Vector3.new(0,3,0) end
end)

local ESPObjToggle = Instance.new("TextButton")
ESPObjToggle.Size = UDim2.new(0.9,0,0,30)
ESPObjToggle.Position = UDim2.new(0.05,0,0,118)
ESPObjToggle.BackgroundColor3 = Color3.fromRGB(105,22,22)
ESPObjToggle.Text = "ESP Объекта: Выкл"
ESPObjToggle.TextColor3 = Color3.new(1,1,1)
ESPObjToggle.Font = Enum.Font.GothamBold
ESPObjToggle.TextSize = 12
ESPObjToggle.Parent = ObjMainFrame
Instance.new("UICorner", ESPObjToggle).CornerRadius = UDim.new(0,6)
AddClickSound(ESPObjToggle)
ESPObjToggle.MouseButton1Click:Connect(function()
	ObjESP_Enabled = not ObjESP_Enabled
	ESPObjToggle.Text = "ESP Объекта: " .. (ObjESP_Enabled and "Вкл" or "Выкл")
	ESPObjToggle.BackgroundColor3 = ObjESP_Enabled and Color3.fromRGB(18,105,48) or Color3.fromRGB(105,22,22)
	UpdateObjHighlight()
end)

local PickModeToggle = Instance.new("TextButton")
PickModeToggle.Size = UDim2.new(0.9,0,0,30)
PickModeToggle.Position = UDim2.new(0.05,0,0,154)
PickModeToggle.BackgroundColor3 = Color3.fromRGB(105,22,22)
PickModeToggle.Text = "Pick Mode: Выкл"
PickModeToggle.TextColor3 = Color3.new(1,1,1)
PickModeToggle.Font = Enum.Font.GothamBold
PickModeToggle.TextSize = 12
PickModeToggle.Parent = ObjMainFrame
Instance.new("UICorner", PickModeToggle).CornerRadius = UDim.new(0,6)
AddClickSound(PickModeToggle)
PickModeToggle.MouseButton1Click:Connect(function()
	ObjPickMode = not ObjPickMode
	PickModeToggle.Text = "Pick Mode: " .. (ObjPickMode and "Вкл" or "Выкл")
	PickModeToggle.BackgroundColor3 = ObjPickMode and Color3.fromRGB(18,105,48) or Color3.fromRGB(105,22,22)
end)

local DexPlusButton = Instance.new("TextButton")
DexPlusButton.Size = UDim2.new(0.9,0,0,30)
DexPlusButton.Position = UDim2.new(0.05,0,0,190)
DexPlusButton.BackgroundColor3 = Color3.fromRGB(85,30,130)
DexPlusButton.Text = "Dex++"
DexPlusButton.TextColor3 = Color3.new(1,1,1)
DexPlusButton.Font = Enum.Font.GothamBold
DexPlusButton.TextSize = 12
DexPlusButton.Parent = ObjMainFrame
Instance.new("UICorner", DexPlusButton).CornerRadius = UDim.new(0,6)
AddClickSound(DexPlusButton)
DexPlusButton.MouseButton1Click:Connect(function()
	pcall(function()
		loadstring(game:HttpGet("https://github.com/AZYsGithub/DexPlusPlus/releases/latest/download/out.lua"))()
	end)
end)

Mouse.Button1Down:Connect(function()
	if MouseOverMenu then return end
	if ObjPickMode and Mouse.Target then
		ObjInputBox.Text = Mouse.Target.Name
		ShowNotification("Выбрано", Mouse.Target.Name)
		if ObjESP_Enabled then UpdateObjHighlight() end
	end
	if ClickTP_Enabled and Mouse.Target then
		local root = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
		if root then
			local hit = Mouse.Hit
			root.CFrame = CFrame.new(hit.Position + Vector3.new(0, 3, 0))
		end
	end
end)

-- ===================== INPUT =====================
UserInputService.InputBegan:Connect(function(input, processed)
	if BindingState and input.UserInputType == Enum.UserInputType.Keyboard then
		if BindingState == "Save" then
			SaveKey = input.KeyCode
			SaveKeyButton.Text = "Клавиша Save: " .. SaveKey.Name
		elseif BindingState == "Teleport" then
			TeleportKey = input.KeyCode
			TPKeyButton.Text = "Клавиша TP: " .. TeleportKey.Name
		end
		BindingState = nil
		return
	end
	if processed then return end
	if input.KeyCode == SaveKey then
		local root = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
		if root then SavedWaypoint = root.CFrame end
	elseif input.KeyCode == TeleportKey then
		local root = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
		if root and SavedWaypoint then root.CFrame = SavedWaypoint end
	elseif input.KeyCode == Enum.KeyCode.E then IsEPressed = true
	elseif input.KeyCode == Enum.KeyCode.Q then IsQPressed = true
	elseif input.KeyCode == Enum.KeyCode.R and ResetEnabled_State then
		local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
		if hum then hum:TakeDamage(hum.MaxHealth + 9999) end
	elseif input.KeyCode == Enum.KeyCode.X and CameraLockEnabled and not MouseOverMenu then
		if Mouse.Target then
			local model = Mouse.Target:FindFirstAncestorOfClass("Model") or Mouse.Target.Parent
			local hum = model and model:FindFirstChildOfClass("Humanoid")
			if hum then Camera.CameraSubject = hum end
		end
	elseif input.KeyCode == Enum.KeyCode.Space and InfiniteJump_Enabled then
		local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
		if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.E then IsEPressed = false
	elseif input.KeyCode == Enum.KeyCode.Q then IsQPressed = false end
end)

task.spawn(function()
	while true do
		task.wait(0.6)
		if ResetEnabled_State then
			pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.ResetButton, true) end)
		end
	end
end)

task.spawn(function()
	while true do
		task.wait(60)
		if AntiAFK_Enabled then
			pcall(function()
				VirtualUser:CaptureController()
				VirtualUser:ClickButton2(Vector2.new())
			end)
		end
	end
end)

-- ===================== ESP =====================
local function SetupESPBillboard(rootPart)
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.new(0, 210, 0, 48)
	billboard.AlwaysOnTop = true
	billboard.ExtentsOffset = Vector3.new(0, 3.2, 0)
	billboard.Parent = rootPart
	local textLabel = Instance.new("TextLabel")
	textLabel.Name = "TagText"
	textLabel.Size = UDim2.new(1, 0, 0, 24)
	textLabel.BackgroundTransparency = 1
	textLabel.Font = Enum.Font.GothamBold
	textLabel.TextSize = 11
	textLabel.Parent = billboard
	local barBg = Instance.new("Frame")
	barBg.Name = "HPBarBackground"
	barBg.Size = UDim2.new(0.85, 0, 0, 4)
	barBg.Position = UDim2.new(0.075, 0, 0, 26)
	barBg.BackgroundColor3 = Color3.fromRGB(20,20,20)
	barBg.BorderSizePixel = 0
	barBg.Parent = billboard
	Instance.new("UICorner", barBg).CornerRadius = UDim.new(1,0)
	local barFill = Instance.new("Frame")
	barFill.Name = "HPBarFill"
	barFill.Size = UDim2.new(1,0,1,0)
	barFill.BackgroundColor3 = Color3.fromRGB(0,255,0)
	barFill.BorderSizePixel = 0
	barFill.Parent = barBg
	Instance.new("UICorner", barFill).CornerRadius = UDim.new(1,0)
	return billboard
end

local function ClearPlayerESP(character)
	DeathTimes[character] = nil
	if character:FindFirstChild("PlayerESP_Highlight") then character.PlayerESP_Highlight:Destroy() end
	local root = character:FindFirstChild("HumanoidRootPart") or character:FindFirstChildOfClass("BasePart")
	if root and root:FindFirstChild("PlayerESP_Tag") then root.PlayerESP_Tag:Destroy() end
end

local function sameTeam(player)
	if not TeamCheck_Enabled then return false end
	if not LocalPlayer.Team or not player.Team then return false end
	return LocalPlayer.Team == player.Team
end

local function ApplyPlayerESP(player)
	if player == LocalPlayer or not player.Character then return end
	if sameTeam(player) then ClearPlayerESP(player.Character); return end
	local character = player.Character
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then return end
	local rootPart = character:FindFirstChild("HumanoidRootPart") or character:FindFirstChildOfClass("BasePart")
	if not rootPart then return end
	local isAlive = humanoid.Health > 0
	if not isAlive then
		if not DeathTimes[character] then DeathTimes[character] = tick() end
	else
		DeathTimes[character] = nil
	end
	local highlight = character:FindFirstChild("PlayerESP_Highlight")
	if not highlight and PlayerESP_Enabled and Show_Highlight then
		highlight = Instance.new("Highlight")
		highlight.Name = "PlayerESP_Highlight"
		highlight.OutlineColor = Color3.new(1,1,1)
		highlight.Parent = character
	elseif highlight and (not PlayerESP_Enabled or not Show_Highlight) then
		highlight:Destroy(); highlight = nil
	end
	local billboard = rootPart:FindFirstChild("PlayerESP_Tag")
	if not billboard and PlayerESP_Enabled then
		billboard = SetupESPBillboard(rootPart)
		billboard.Name = "PlayerESP_Tag"
	end
	if not PlayerESP_Enabled then ClearPlayerESP(character); return end
	local health = math.clamp(humanoid.Health, 0, humanoid.MaxHealth)
	local maxHealth = math.max(humanoid.MaxHealth, 1)
	local hpPercent = health / maxHealth
	local themeColor = Color3.fromRGB(255 * (1 - hpPercent), 255 * hpPercent, 0)
	if not isAlive then themeColor = Color3.fromRGB(255,0,0) end
	local dist = 0
	if LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") then
		dist = (LocalPlayer.Character.HumanoidRootPart.Position - rootPart.Position).Magnitude
	end
	if highlight then
		highlight.FillColor = themeColor
		highlight.FillTransparency = 0.55
	end
	if billboard then
		local tLabel = billboard:FindFirstChild("TagText")
		if tLabel then
			tLabel.Visible = Show_Text
			if Show_Text then
				tLabel.TextColor3 = themeColor
				local distStr = Show_Distance and string.format(" | %.0fm", dist) or ""
				tLabel.Text = string.format("[P] %s (@%s) %d/%d%s", player.DisplayName, player.Name, math.floor(health), math.floor(maxHealth), distStr)
			end
		end
		local barBg = billboard:FindFirstChild("HPBarBackground")
		if barBg then
			local hide = (not Show_HPBar) or (not isAlive and DeathTimes[character] and tick() - DeathTimes[character] > 3)
			barBg.Visible = not hide
			if not hide then
				local barFill = barBg:FindFirstChild("HPBarFill")
				if barFill then
					barFill.Size = UDim2.new(hpPercent, 0, 1, 0)
					barFill.BackgroundColor3 = themeColor
				end
			end
		end
	end
end

function UpdatePlayerESPState()
	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LocalPlayer and player.Character then
			if PlayerESP_Enabled then ApplyPlayerESP(player) else ClearPlayerESP(player.Character) end
		end
	end
end

local function ClearNpcESP(model)
	DeathTimes[model] = nil
	if model:FindFirstChild("NpcESP_Highlight") then model.NpcESP_Highlight:Destroy() end
	local root = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChildOfClass("BasePart")
	if root and root:FindFirstChild("NpcESP_Tag") then root.NpcESP_Tag:Destroy() end
end

local function ApplyNpcESP(model)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid or Players:GetPlayerFromCharacter(model) then ClearNpcESP(model); return end
	local rootPart = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChildOfClass("BasePart")
	if not rootPart then return end
	local isAlive = humanoid.Health > 0
	if not isAlive then
		if not DeathTimes[model] then DeathTimes[model] = tick() end
	else DeathTimes[model] = nil end
	local highlight = model:FindFirstChild("NpcESP_Highlight")
	if not highlight and NpcESP_Enabled and Show_Highlight then
		highlight = Instance.new("Highlight")
		highlight.Name = "NpcESP_Highlight"
		highlight.OutlineColor = Color3.new(1,1,1)
		highlight.Parent = model
	elseif highlight and (not NpcESP_Enabled or not Show_Highlight) then
		highlight:Destroy(); highlight = nil
	end
	local billboard = rootPart:FindFirstChild("NpcESP_Tag")
	if not billboard and NpcESP_Enabled then
		billboard = SetupESPBillboard(rootPart)
		billboard.Name = "NpcESP_Tag"
	end
	if not NpcESP_Enabled then ClearNpcESP(model); return end
	local health = math.clamp(humanoid.Health, 0, humanoid.MaxHealth)
	local maxHealth = math.max(humanoid.MaxHealth, 1)
	local hpPercent = health / maxHealth
	local themeColor = Color3.fromRGB(255*(1-hpPercent), 255*hpPercent, 0)
	if not isAlive then themeColor = Color3.fromRGB(255,0,0) end
	if highlight then highlight.FillColor = themeColor; highlight.FillTransparency = 0.55 end
	if billboard then
		local tLabel = billboard:FindFirstChild("TagText")
		if tLabel then
			tLabel.Visible = Show_Text
			if Show_Text then
				tLabel.TextColor3 = themeColor
				tLabel.Text = string.format("%s | %d/%d", model.Name, math.floor(health), math.floor(maxHealth))
			end
		end
		local barBg = billboard:FindFirstChild("HPBarBackground")
		if barBg then
			local hide = (not Show_HPBar) or (not isAlive and DeathTimes[model] and tick()-DeathTimes[model] > 3)
			barBg.Visible = not hide
			if not hide then
				local barFill = barBg:FindFirstChild("HPBarFill")
				if barFill then barFill.Size = UDim2.new(hpPercent,0,1,0); barFill.BackgroundColor3 = themeColor end
			end
		end
	end
end

function UpdateNpcESPState()
	for _, desc in ipairs(workspace:GetDescendants()) do
		if desc:IsA("Model") and desc:FindFirstChildOfClass("Humanoid") then
			if NpcESP_Enabled then ApplyNpcESP(desc) else ClearNpcESP(desc) end
		end
	end
end

local function GetClosestTarget()
	local closest, shortest = nil, Aimbot_FOV
	local mousePos = Vector2.new(Mouse.X, Mouse.Y)
	local function check(rootPart, humanoid)
		if not humanoid or humanoid.Health <= 0 or not rootPart then return end
		local screenPos, onScreen = Camera:WorldToViewportPoint(rootPart.Position)
		if onScreen then
			local dist = (Vector2.new(screenPos.X, screenPos.Y) - mousePos).Magnitude
			if dist < shortest then
				shortest = dist
				closest = rootPart
			end
		end
	end
	if Aimbot_Players then
		for _, player in ipairs(Players:GetPlayers()) do
			if player ~= LocalPlayer and player.Character and not sameTeam(player) then
				local hum = player.Character:FindFirstChildOfClass("Humanoid")
				local head = player.Character:FindFirstChild("Head") or player.Character:FindFirstChild("HumanoidRootPart")
				check(head, hum)
			end
		end
	end
	if Aimbot_Npc then
		for _, desc in ipairs(workspace:GetDescendants()) do
			if desc:IsA("Model") and desc:FindFirstChildOfClass("Humanoid") and not Players:GetPlayerFromCharacter(desc) then
				local hum = desc:FindFirstChildOfClass("Humanoid")
				local head = desc:FindFirstChild("Head") or desc:FindFirstChild("HumanoidRootPart")
				check(head, hum)
			end
		end
	end
	return closest
end

task.spawn(function()
	while true do
		task.wait(0.12)
		if PlayerESP_Enabled then
			for _, p in ipairs(Players:GetPlayers()) do
				if p ~= LocalPlayer and p.Character then ApplyPlayerESP(p) end
			end
		end
		if NpcESP_Enabled then UpdateNpcESPState() end
		if ObjESP_Enabled then UpdateObjHighlight() end
		if GodMode_Enabled then
			local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health < hum.MaxHealth then
				hum.Health = hum.MaxHealth
			end
		end
	end
end)

local function onCharacter(char)
	task.wait(0.4)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = WalkSpeed_Value
		pcall(function() hum.JumpPower = JumpPower_Value end)
	end
end
if LocalPlayer.Character then onCharacter(LocalPlayer.Character) end
LocalPlayer.CharacterAdded:Connect(onCharacter)

-- ===================== MAIN RENDER LOOP =====================
RunService.RenderStepped:Connect(function(dt)
	-- Noclip
	if Noclip_Enabled then
		local char = LocalPlayer.Character
		if char then
			for _, part in ipairs(char:GetDescendants()) do
				if part:IsA("BasePart") then part.CanCollide = false end
			end
		end
	end

	-- Aimbot
	if (Aimbot_Players or Aimbot_Npc) and UserInputService:IsMouseButtonPressed(Aimbot_Key) then
		local target = GetClosestTarget()
		if target then
			Camera.CFrame = Camera.CFrame:Lerp(CFrame.new(Camera.CFrame.Position, target.Position), Aimbot_Smoothness)
		end
	end

	local character = LocalPlayer.Character
	if not character then return end
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not rootPart or not humanoid then return end

	-- Spin
	local spinAV = rootPart:FindFirstChild("CustomSpinAngularVelocity")
	if Spin_Enabled then
		if not spinAV then
			spinAV = Instance.new("BodyAngularVelocity")
			spinAV.Name = "CustomSpinAngularVelocity"
			spinAV.MaxTorque = Vector3.new(0, math.huge, 0)
			spinAV.P = 10000
			spinAV.Parent = rootPart
		end
		spinAV.AngularVelocity = Vector3.new(0, Spin_Speed, 0)
	else
		if spinAV then spinAV:Destroy() end
	end

	-- Wall Climb (DEPRECATED ray — stable on most executors)
	if WallClimb_Enabled then
		local rayOrigin = rootPart.Position
		local rayDirection = -rootPart.CFrame.ZVector * 2.0
		local hitPart, hitPos, hitNormal = workspace:FindPartOnRayWithIgnoreList(
			Ray.new(rayOrigin, rayDirection),
			{character}
		)

		if hitPart then
			if not isClimbing then
				isClimbing = true
				humanoid:ChangeState(Enum.HumanoidStateType.Climbing)

				local animateScript = character:FindFirstChild("Animate")
				if animateScript then animateScript.Disabled = true end

				local animator = humanoid:FindFirstChildOfClass("Animator")
				if animator then
					for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
						track:Stop(0)
					end
				end

				if CustomClimbAnimationId ~= "rbxassetid://0" then
					local anim = Instance.new("Animation")
					anim.AnimationId = CustomClimbAnimationId
					pcall(function()
						activeClimbTrack = animator:LoadAnimation(anim)
						activeClimbTrack.Looped = true
						activeClimbTrack:Play()
					end)
				end
			end

			local bv = rootPart:FindFirstChild("WallClimbVelocity")
			local bg = rootPart:FindFirstChild("WallClimbGyro")

			if not bv then
				bv = Instance.new("BodyVelocity")
				bv.Name = "WallClimbVelocity"
				bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
				bv.Velocity = Vector3.new(0, 0, 0)
				bv.Parent = rootPart

				bg = Instance.new("BodyGyro")
				bg.Name = "WallClimbGyro"
				bg.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
				bg.P = 30000
				bg.Parent = rootPart
			end

			if hitNormal then
				bg.CFrame = CFrame.lookAt(rootPart.Position, rootPart.Position - hitNormal)
			end

			local climbMove = Vector3.new(0, 0, 0)
			if UserInputService:IsKeyDown(Enum.KeyCode.W) or IsEPressed then climbMove = climbMove + Vector3.new(0, 1, 0) end
			if UserInputService:IsKeyDown(Enum.KeyCode.S) or IsQPressed then climbMove = climbMove - Vector3.new(0, 1, 0) end
			if UserInputService:IsKeyDown(Enum.KeyCode.D) then climbMove = climbMove + Camera.CFrame.RightVector * 0.7 end
			if UserInputService:IsKeyDown(Enum.KeyCode.A) then climbMove = climbMove - Camera.CFrame.RightVector * 0.7 end

			if climbMove.Magnitude > 0 then
				bv.Velocity = climbMove.Unit * 16
				if activeClimbTrack then
					activeClimbTrack:AdjustSpeed(1)
					if not activeClimbTrack.IsPlaying then activeClimbTrack:Play() end
				end
			else
				bv.Velocity = Vector3.new(0, 0, 0)
				if activeClimbTrack then activeClimbTrack:AdjustSpeed(0) end
			end
		else
			if isClimbing then
				isClimbing = false
				humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
				if activeClimbTrack then
					activeClimbTrack:Stop(0)
					activeClimbTrack = nil
				end
				local animateScript = character:FindFirstChild("Animate")
				if animateScript then animateScript.Disabled = false end
			end
			local bv = rootPart:FindFirstChild("WallClimbVelocity")
			local bg = rootPart:FindFirstChild("WallClimbGyro")
			if bv then bv:Destroy() end
			if bg then bg:Destroy() end
		end
	else
		if isClimbing then
			isClimbing = false
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
			if activeClimbTrack then
				activeClimbTrack:Stop(0)
				activeClimbTrack = nil
			end
			local animateScript = character:FindFirstChild("Animate")
			if animateScript then animateScript.Disabled = false end
		end
		local bv = rootPart:FindFirstChild("WallClimbVelocity")
		local bg = rootPart:FindFirstChild("WallClimbGyro")
		if bv then bv:Destroy() end
		if bg then bg:Destroy() end
	end

	-- Fly
	if Fly_Enabled then
		local bv = rootPart:FindFirstChild("ClassicFlyVelocity")
		local bg = rootPart:FindFirstChild("ClassicFlyGyro")
		if not bv then
			bv = Instance.new("BodyVelocity")
			bv.Name = "ClassicFlyVelocity"
			bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
			bv.Parent = rootPart
			bg = Instance.new("BodyGyro")
			bg.Name = "ClassicFlyGyro"
			bg.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
			bg.P = 20000
			bg.Parent = rootPart
		end
		bg.CFrame = Camera.CFrame
		local moveDir = Vector3.zero
		if UserInputService:IsKeyDown(Enum.KeyCode.W) then moveDir = moveDir + Camera.CFrame.LookVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.S) then moveDir = moveDir - Camera.CFrame.LookVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.D) then moveDir = moveDir + Camera.CFrame.RightVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.A) then moveDir = moveDir - Camera.CFrame.RightVector end
		if IsEPressed then moveDir = moveDir + Vector3.new(0,1,0) end
		if IsQPressed then moveDir = moveDir - Vector3.new(0,1,0) end
		bv.Velocity = moveDir.Magnitude > 0 and moveDir.Unit * Fly_Speed or Vector3.zero
	else
		local bv = rootPart:FindFirstChild("ClassicFlyVelocity")
		local bg = rootPart:FindFirstChild("ClassicFlyGyro")
		if bv then bv:Destroy() end
		if bg then bg:Destroy() end
	end

	-- Freecam movement
	if Freecam_Enabled and FreecamPart then
		local speed = 60 * dt
		local dir = Vector3.zero
		if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir = dir + Camera.CFrame.LookVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir = dir - Camera.CFrame.LookVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir = dir + Camera.CFrame.RightVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir = dir - Camera.CFrame.RightVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.E) then dir = dir + Vector3.new(0,1,0) end
		if UserInputService:IsKeyDown(Enum.KeyCode.Q) then dir = dir - Vector3.new(0,1,0) end
		if dir.Magnitude > 0 then
			FreecamPart.CFrame = FreecamPart.CFrame + dir.Unit * speed
			Camera.CFrame = FreecamPart.CFrame
		end
	end
end)

ShowNotification("Minimal Utils", "v4.0 loaded")
            Fluent:Notify({
            Title = "Loaded!",
            Content = "All In One V2 loaded",
            Duration = 3 -- Время в секундах, сколько висит сообщение
        })
    end
})
Tabs.Main:AddButton({
    Title = "HD Admin fast",
    Description = "fast chat for bloody playground with VIP gamepass",
    Callback = function()
    	-- Admin Abuse Kit v1.5 — HD Admin (ForceField ;ff + Saver + Target Batch char/name)
-- language: Luau, target: Roblox Executor + HD Admin

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")
local LocalPlayer = Players.LocalPlayer

local PREFIX = ";"
local AUTO_FF = false
local SavedCommands = {}
local hadForceField = false
local lastSend = 0
local COOLDOWN = 0.8
local SelectedPlayers = {}

local function SendChat(msg)
	if not msg or msg == "" then return end
	local ok = pcall(function()
		local channel = TextChatService.TextChannels:FindFirstChild("RBXGeneral")
		if channel then
			channel:SendAsync(msg)
			return true
		end
	end)
	if ok then return end
	pcall(function()
		local chat = game:GetService("Chat")
		local head = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("Head")
		if chat and head then chat:Chat(head, msg) end
	end)
	pcall(function() if chat then chat(msg) end end)
	pcall(function() Players:Chat(msg) end)
end

local function FireRaw(cmd)
	if not cmd or cmd == "" then return end
	local full = cmd:match("^[%:;]") and cmd or (PREFIX .. cmd)
	SendChat(full)
end

local function Notify(title, text)
	pcall(function()
		StarterGui:SetCore("SendNotification", {Title = title, Text = text, Duration = 3})
	end)
end

-- ===================== GUI =====================
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "AdminAbuseKit"
ScreenGui.ResetOnSpawn = false
pcall(function()
	if syn and syn.protect_gui then
		syn.protect_gui(ScreenGui)
		ScreenGui.Parent = game:GetService("CoreGui")
	elseif gethui then
		ScreenGui.Parent = gethui()
	else
		ScreenGui.Parent = game:GetService("CoreGui")
	end
end)
if not ScreenGui.Parent then
	ScreenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")
end

local Main = Instance.new("Frame")
Main.Size = UDim2.new(0, 330, 0, 560)
Main.Position = UDim2.new(0.5, -165, 0.5, -280)
Main.BackgroundColor3 = Color3.fromRGB(14, 14, 18)
Main.BorderSizePixel = 0
Main.Active = true
Main.Draggable = true
Main.Parent = ScreenGui
Instance.new("UICorner", Main).CornerRadius = UDim.new(0, 10)

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -40, 0, 36)
Title.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
Title.Text = "  HD Admin Kit  |  ;"
Title.TextColor3 = Color3.fromRGB(240, 240, 255)
Title.Font = Enum.Font.GothamBold
Title.TextSize = 14
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = Main
Instance.new("UICorner", Title).CornerRadius = UDim.new(0, 10)

local Close = Instance.new("TextButton")
Close.Size = UDim2.new(0, 32, 0, 28)
Close.Position = UDim2.new(1, -36, 0, 4)
Close.BackgroundColor3 = Color3.fromRGB(140, 30, 30)
Close.Text = "X"
Close.TextColor3 = Color3.new(1, 1, 1)
Close.Font = Enum.Font.GothamBold
Close.TextSize = 13
Close.Parent = Main
Instance.new("UICorner", Close).CornerRadius = UDim.new(0, 6)
Close.MouseButton1Click:Connect(function()
	ScreenGui.Enabled = false
end)

local PrefixBox = Instance.new("TextBox")
PrefixBox.Size = UDim2.new(0, 50, 0, 26)
PrefixBox.Position = UDim2.new(0, 12, 0, 46)
PrefixBox.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
PrefixBox.Text = PREFIX
PrefixBox.TextColor3 = Color3.new(1, 1, 1)
PrefixBox.Font = Enum.Font.Gotham
PrefixBox.TextSize = 13
PrefixBox.Parent = Main
Instance.new("UICorner", PrefixBox).CornerRadius = UDim.new(0, 5)
PrefixBox.FocusLost:Connect(function()
	PREFIX = PrefixBox.Text ~= "" and PrefixBox.Text or ";"
	Title.Text = "  HD Admin Kit  |  " .. PREFIX
end)

local CmdBox = Instance.new("TextBox")
CmdBox.Size = UDim2.new(1, -24, 0, 30)
CmdBox.Position = UDim2.new(0, 12, 0, 80)
CmdBox.BackgroundColor3 = Color3.fromRGB(28, 28, 38)
CmdBox.PlaceholderText = "команда без префикса (ff / kill all / forceField me)"
CmdBox.PlaceholderColor3 = Color3.fromRGB(120, 120, 140)
CmdBox.Text = ""
CmdBox.TextColor3 = Color3.new(1, 1, 1)
CmdBox.Font = Enum.Font.Gotham
CmdBox.TextSize = 12
CmdBox.ClearTextOnFocus = false
CmdBox.Parent = Main
Instance.new("UICorner", CmdBox).CornerRadius = UDim.new(0, 6)

local FireBtn = Instance.new("TextButton")
FireBtn.Size = UDim2.new(0.48, 0, 0, 30)
FireBtn.Position = UDim2.new(0.02, 0, 0, 118)
FireBtn.BackgroundColor3 = Color3.fromRGB(20, 110, 50)
FireBtn.Text = "Отправить"
FireBtn.TextColor3 = Color3.new(1, 1, 1)
FireBtn.Font = Enum.Font.GothamBold
FireBtn.TextSize = 12
FireBtn.Parent = Main
Instance.new("UICorner", FireBtn).CornerRadius = UDim.new(0, 6)
FireBtn.MouseButton1Click:Connect(function()
	FireRaw(CmdBox.Text)
end)

local SaveBtn = Instance.new("TextButton")
SaveBtn.Size = UDim2.new(0.48, 0, 0, 30)
SaveBtn.Position = UDim2.new(0.5, 0, 0, 118)
SaveBtn.BackgroundColor3 = Color3.fromRGB(40, 80, 140)
SaveBtn.Text = "Сохранить"
SaveBtn.TextColor3 = Color3.new(1, 1, 1)
SaveBtn.Font = Enum.Font.GothamBold
SaveBtn.TextSize = 12
SaveBtn.Parent = Main
Instance.new("UICorner", SaveBtn).CornerRadius = UDim.new(0, 6)

local ListFrame = Instance.new("ScrollingFrame")
ListFrame.Size = UDim2.new(1, -24, 0, 100)
ListFrame.Position = UDim2.new(0, 12, 0, 156)
ListFrame.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
ListFrame.BorderSizePixel = 0
ListFrame.ScrollBarThickness = 4
ListFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
ListFrame.Parent = Main
Instance.new("UICorner", ListFrame).CornerRadius = UDim.new(0, 6)

local function RefreshList()
	for _, c in ipairs(ListFrame:GetChildren()) do
		if c:IsA("TextButton") or c:IsA("Frame") then c:Destroy() end
	end
	local y = 4
	for i, data in ipairs(SavedCommands) do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -8, 0, 28)
		row.Position = UDim2.new(0, 4, 0, y)
		row.BackgroundColor3 = Color3.fromRGB(32, 32, 42)
		row.Parent = ListFrame
		Instance.new("UICorner", row).CornerRadius = UDim.new(0, 5)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(0.55, 0, 1, 0)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Text = "  " .. data.name
		nameLbl.TextColor3 = Color3.fromRGB(230, 230, 245)
		nameLbl.Font = Enum.Font.Gotham
		nameLbl.TextSize = 11
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.Parent = row

		local fire = Instance.new("TextButton")
		fire.Size = UDim2.new(0, 50, 0, 22)
		fire.Position = UDim2.new(1, -100, 0.5, -11)
		fire.BackgroundColor3 = Color3.fromRGB(20, 110, 50)
		fire.Text = "▶"
		fire.TextColor3 = Color3.new(1, 1, 1)
		fire.Font = Enum.Font.GothamBold
		fire.TextSize = 12
		fire.Parent = row
		Instance.new("UICorner", fire).CornerRadius = UDim.new(0, 4)
		fire.MouseButton1Click:Connect(function()
			FireRaw(data.cmd)
		end)

		local del = Instance.new("TextButton")
		del.Size = UDim2.new(0, 40, 0, 22)
		del.Position = UDim2.new(1, -44, 0.5, -11)
		del.BackgroundColor3 = Color3.fromRGB(130, 30, 30)
		del.Text = "X"
		del.TextColor3 = Color3.new(1, 1, 1)
		del.Font = Enum.Font.GothamBold
		del.TextSize = 11
		del.Parent = row
		Instance.new("UICorner", del).CornerRadius = UDim.new(0, 4)
		del.MouseButton1Click:Connect(function()
			table.remove(SavedCommands, i)
			RefreshList()
		end)
		y = y + 32
	end
	ListFrame.CanvasSize = UDim2.new(0, 0, 0, y + 4)
end

SaveBtn.MouseButton1Click:Connect(function()
	local txt = CmdBox.Text
	if txt == "" then return end
	table.insert(SavedCommands, {name = txt:sub(1, 18), cmd = txt})
	RefreshList()
	Notify("Saved", txt:sub(1, 18))
end)

-- ===================== QUICK COMMANDS =====================
local QuickLabel = Instance.new("TextLabel")
QuickLabel.Size = UDim2.new(1, -24, 0, 18)
QuickLabel.Position = UDim2.new(0, 12, 0, 264)
QuickLabel.BackgroundTransparency = 1
QuickLabel.Text = "HD Admin — быстрые"
QuickLabel.TextColor3 = Color3.fromRGB(180, 180, 200)
QuickLabel.Font = Enum.Font.GothamBold
QuickLabel.TextSize = 12
QuickLabel.TextXAlignment = Enum.TextXAlignment.Left
QuickLabel.Parent = Main

local QuickFrame = Instance.new("ScrollingFrame")
QuickFrame.Size = UDim2.new(1, -24, 0, 150)
QuickFrame.Position = UDim2.new(0, 12, 0, 284)
QuickFrame.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
QuickFrame.BorderSizePixel = 0
QuickFrame.ScrollBarThickness = 3
QuickFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
QuickFrame.Parent = Main
Instance.new("UICorner", QuickFrame).CornerRadius = UDim.new(0, 6)

local QuickCommands = {
	{"ff", "ff"}, {"ff all", "ff all"}, {"forceField me", "forceField me"},
	{"fire me", "fire me"}, {"smoke me", "smoke me"}, {"sparkles me", "sparkles me"},
	{"neon me", "neon me"}, {"glass me", "glass me"}, {"gold me", "gold me"},
	{"ghost me", "ghost me"}, {"shine me", "shine me"}, {"bigHead me", "bigHead me"},
	{"smallHead me", "smallHead me"}, {"potatoHead me", "potatoHead me"},
	{"spin me 5", "spin me 5"}, {"jump me", "jump me"}, {"sit me", "sit me"},
	{"warp me", "warp me"}, {"blur me 10", "blur me 10"},
	{"hideGuis me", "hideGuis me"}, {"showGuis me", "showGuis me"},
	{"nightVision me", "nightVision me"}, {"clearHats me", "clearHats me"},
	{"cmdbar me", "cmdbar me"}, {"dino me", "dino me"},
	{"kill all", "kill all"}, {"explode all", "explode all"}, {"bring all", "bring all"},
	{"heal all", "heal all"}, {"freeze all", "freeze all"}, {"thaw all", "thaw all"},
	{"god me", "god me"}, {"ungod me", "ungod me"},
	{"invisible me", "invisible me"}, {"visible me", "visible me"},
	{"speed me 50", "speed me 50"}, {"speed me 100", "speed me 100"},
	{"time day", "time day"}, {"time night", "time night"}, {"fog 0", "fog 0"},
	{"respawn me", "respawn me"}, {"rejoin", "rejoin"},
}

local qy = 1
for _, pair in ipairs(QuickCommands) do
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0.48, -4, 0, 26)
	local col = (qy % 2 == 1) and 0.02 or 0.5
	local row = math.floor((qy - 1) / 2)
	b.Position = UDim2.new(col, 0, 0, row * 30 + 4)
	b.BackgroundColor3 = Color3.fromRGB(35, 35, 48)
	b.Text = pair[1]
	b.TextColor3 = Color3.fromRGB(230, 230, 245)
	b.Font = Enum.Font.Gotham
	b.TextSize = 11
	b.Parent = QuickFrame
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 5)
	b.MouseButton1Click:Connect(function()
		FireRaw(pair[2])
	end)
	qy = qy + 1
end
QuickFrame.CanvasSize = UDim2.new(0, 0, 0, math.ceil(#QuickCommands / 2) * 30 + 8)

local TargetBox = Instance.new("TextBox")
TargetBox.Size = UDim2.new(0.55, 0, 0, 26)
TargetBox.Position = UDim2.new(0.02, 0, 0, 442)
TargetBox.BackgroundColor3 = Color3.fromRGB(28, 28, 38)
TargetBox.PlaceholderText = "ник цели"
TargetBox.PlaceholderColor3 = Color3.fromRGB(110, 110, 130)
TargetBox.Text = ""
TargetBox.TextColor3 = Color3.new(1, 1, 1)
TargetBox.Font = Enum.Font.Gotham
TargetBox.TextSize = 11
TargetBox.Parent = Main
Instance.new("UICorner", TargetBox).CornerRadius = UDim.new(0, 5)

local function TargetCmd(cmd)
	local name = TargetBox.Text
	if name == "" then Notify("Цель", "введи ник") return end
	FireRaw(cmd .. " " .. name)
end

local TKill = Instance.new("TextButton")
TKill.Size = UDim2.new(0.2, 0, 0, 26)
TKill.Position = UDim2.new(0.58, 0, 0, 442)
TKill.BackgroundColor3 = Color3.fromRGB(130, 30, 30)
TKill.Text = "kill"
TKill.TextColor3 = Color3.new(1, 1, 1)
TKill.Font = Enum.Font.GothamBold
TKill.TextSize = 11
TKill.Parent = Main
Instance.new("UICorner", TKill).CornerRadius = UDim.new(0, 5)
TKill.MouseButton1Click:Connect(function() TargetCmd("kill") end)

local TFF = Instance.new("TextButton")
TFF.Size = UDim2.new(0.2, 0, 0, 26)
TFF.Position = UDim2.new(0.79, 0, 0, 442)
TFF.BackgroundColor3 = Color3.fromRGB(20, 100, 140)
TFF.Text = "ff"
TFF.TextColor3 = Color3.new(1, 1, 1)
TFF.Font = Enum.Font.GothamBold
TFF.TextSize = 11
TFF.Parent = Main
Instance.new("UICorner", TFF).CornerRadius = UDim.new(0, 5)
TFF.MouseButton1Click:Connect(function() TargetCmd("ff") end)

-- ===================== AUTO FF =====================
local AutoFFBtn = Instance.new("TextButton")
AutoFFBtn.Size = UDim2.new(1, -24, 0, 30)
AutoFFBtn.Position = UDim2.new(0, 12, 0, 478)
AutoFFBtn.BackgroundColor3 = Color3.fromRGB(105, 25, 25)
AutoFFBtn.Text = "Auto ;ff (ForceField)  →  Выкл"
AutoFFBtn.TextColor3 = Color3.new(1, 1, 1)
AutoFFBtn.Font = Enum.Font.GothamBold
AutoFFBtn.TextSize = 12
AutoFFBtn.Parent = Main
Instance.new("UICorner", AutoFFBtn).CornerRadius = UDim.new(0, 7)

AutoFFBtn.MouseButton1Click:Connect(function()
	AUTO_FF = not AUTO_FF
	AutoFFBtn.Text = AUTO_FF and "Auto ;ff (ForceField)  →  Вкл" or "Auto ;ff (ForceField)  →  Выкл"
	AutoFFBtn.BackgroundColor3 = AUTO_FF and Color3.fromRGB(20, 110, 50) or Color3.fromRGB(105, 25, 25)
	if AUTO_FF then
		hadForceField = false
		lastSend = 0
		Notify("Auto FF", "следит за ForceField → ;ff")
	end
end)

task.spawn(function()
	while true do
		task.wait(0.12)
		if not AUTO_FF then
			hadForceField = false
			continue
		end
		local char = LocalPlayer.Character
		if not char then
			hadForceField = false
			continue
		end
		local ff = char:FindFirstChildOfClass("ForceField")
		if ff then
			hadForceField = true
		else
			if hadForceField then
				if (tick() - lastSend) > COOLDOWN then
					FireRaw("ff")
					lastSend = tick()
				end
				hadForceField = false
			else
				if (tick() - lastSend) > 2.5 then
					FireRaw("ff")
					lastSend = tick()
				end
			end
		end
	end
end)

LocalPlayer.CharacterAdded:Connect(function()
	hadForceField = false
	if AUTO_FF then
		task.wait(0.6)
		FireRaw("ff")
		lastSend = tick()
	end
end)

-- ===================== TARGET BATCH + PLAYER PICKER =====================
local BatchFrame = Instance.new("Frame")
BatchFrame.Size = UDim2.new(0, 340, 0, 420)
BatchFrame.Position = UDim2.new(0.5, -170, 0.5, 200)
BatchFrame.BackgroundColor3 = Color3.fromRGB(14, 14, 18)
BatchFrame.BorderSizePixel = 0
BatchFrame.Active = true
BatchFrame.Draggable = true
BatchFrame.Visible = false
BatchFrame.Parent = ScreenGui
Instance.new("UICorner", BatchFrame).CornerRadius = UDim.new(0, 10)

local BatchTitle = Instance.new("TextLabel")
BatchTitle.Size = UDim2.new(1, -40, 0, 34)
BatchTitle.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
BatchTitle.Text = "  Target Batch  |  char / name"
BatchTitle.TextColor3 = Color3.fromRGB(240, 240, 255)
BatchTitle.Font = Enum.Font.GothamBold
BatchTitle.TextSize = 13
BatchTitle.TextXAlignment = Enum.TextXAlignment.Left
BatchTitle.Parent = BatchFrame
Instance.new("UICorner", BatchTitle).CornerRadius = UDim.new(0, 10)

local BatchClose = Instance.new("TextButton")
BatchClose.Size = UDim2.new(0, 32, 0, 28)
BatchClose.Position = UDim2.new(1, -36, 0, 3)
BatchClose.BackgroundColor3 = Color3.fromRGB(140, 30, 30)
BatchClose.Text = "X"
BatchClose.TextColor3 = Color3.new(1, 1, 1)
BatchClose.Font = Enum.Font.GothamBold
BatchClose.TextSize = 13
BatchClose.Parent = BatchFrame
Instance.new("UICorner", BatchClose).CornerRadius = UDim.new(0, 6)
BatchClose.MouseButton1Click:Connect(function()
	BatchFrame.Visible = false
end)

local PlayersScroll = Instance.new("ScrollingFrame")
PlayersScroll.Size = UDim2.new(1, -24, 0, 280)
PlayersScroll.Position = UDim2.new(0, 12, 0, 44)
PlayersScroll.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
PlayersScroll.BorderSizePixel = 0
PlayersScroll.ScrollBarThickness = 4
PlayersScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
PlayersScroll.Parent = BatchFrame
Instance.new("UICorner", PlayersScroll).CornerRadius = UDim.new(0, 6)

local function RefreshPlayerPicker()
	for _, c in ipairs(PlayersScroll:GetChildren()) do
		if c:IsA("TextButton") or c:IsA("Frame") then c:Destroy() end
	end
	local y = 4
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr == LocalPlayer then continue end

		local row = Instance.new("TextButton")
		row.Size = UDim2.new(1, -8, 0, 36)
		row.Position = UDim2.new(0, 4, 0, y)
		row.BackgroundColor3 = SelectedPlayers[plr.UserId] and Color3.fromRGB(30, 90, 50) or Color3.fromRGB(32, 32, 42)
		row.Text = ""
		row.AutoButtonColor = false
		row.Parent = PlayersScroll
		Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)

		local avatar = Instance.new("ImageLabel")
		avatar.Size = UDim2.new(0, 28, 0, 28)
		avatar.Position = UDim2.new(0, 4, 0.5, -14)
		avatar.BackgroundTransparency = 1
		pcall(function()
			avatar.Image = Players:GetUserThumbnailAsync(plr.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
		end)
		avatar.Parent = row
		Instance.new("UICorner", avatar).CornerRadius = UDim.new(1, 0)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(1, -40, 1, 0)
		nameLbl.Position = UDim2.new(0, 38, 0, 0)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Text = string.format("%s (%s)", plr.DisplayName, plr.Name)
		nameLbl.TextColor3 = Color3.fromRGB(230, 230, 245)
		nameLbl.Font = Enum.Font.GothamSemibold
		nameLbl.TextSize = 12
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.Parent = row

		row.MouseButton1Click:Connect(function()
			if SelectedPlayers[plr.UserId] then
				SelectedPlayers[plr.UserId] = nil
				row.BackgroundColor3 = Color3.fromRGB(32, 32, 42)
			else
				SelectedPlayers[plr.UserId] = true
				row.BackgroundColor3 = Color3.fromRGB(30, 90, 50)
			end
		end)

		y = y + 40
	end
	PlayersScroll.CanvasSize = UDim2.new(0, 0, 0, y + 4)
end

Players.PlayerAdded:Connect(function()
	task.wait(0.3)
	if BatchFrame.Visible then RefreshPlayerPicker() end
end)
Players.PlayerRemoving:Connect(function(plr)
	SelectedPlayers[plr.UserId] = nil
	if BatchFrame.Visible then RefreshPlayerPicker() end
end)

local FireChar = Instance.new("TextButton")
FireChar.Size = UDim2.new(0.48, -6, 0, 36)
FireChar.Position = UDim2.new(0, 12, 0, 336)
FireChar.BackgroundColor3 = Color3.fromRGB(20, 110, 50)
FireChar.Text = "char me"
FireChar.TextColor3 = Color3.new(1, 1, 1)
FireChar.Font = Enum.Font.GothamBold
FireChar.TextSize = 13
FireChar.Parent = BatchFrame
Instance.new("UICorner", FireChar).CornerRadius = UDim.new(0, 7)

local FireName = Instance.new("TextButton")
FireName.Size = UDim2.new(0.48, -6, 0, 36)
FireName.Position = UDim2.new(0.52, 0, 0, 336)
FireName.BackgroundColor3 = Color3.fromRGB(40, 80, 140)
FireName.Text = "name me"
FireName.TextColor3 = Color3.new(1, 1, 1)
FireName.Font = Enum.Font.GothamBold
FireName.TextSize = 13
FireName.Parent = BatchFrame
Instance.new("UICorner", FireName).CornerRadius = UDim.new(0, 7)

FireChar.MouseButton1Click:Connect(function()
	local list = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if SelectedPlayers[plr.UserId] then
			table.insert(list, plr.Name)
		end
	end
	if #list == 0 then
		Notify("Batch", "выбери игроков")
		return
	end
	task.spawn(function()
		for _, name in ipairs(list) do
			FireRaw("char me " .. name)
			task.wait(0.35)
		end
		Notify("Batch", "char me × " .. #list)
	end)
end)

FireName.MouseButton1Click:Connect(function()
	local list = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if SelectedPlayers[plr.UserId] then
			table.insert(list, plr.DisplayName)
		end
	end
	if #list == 0 then
		Notify("Batch", "выбери игроков")
		return
	end
	task.spawn(function()
		for _, dname in ipairs(list) do
			FireRaw("name me " .. dname)
			task.wait(0.35)
		end
		Notify("Batch", "name me × " .. #list)
	end)
end)

local RefreshBtn = Instance.new("TextButton")
RefreshBtn.Size = UDim2.new(0.48, -6, 0, 28)
RefreshBtn.Position = UDim2.new(0, 12, 0, 380)
RefreshBtn.BackgroundColor3 = Color3.fromRGB(50, 50, 70)
RefreshBtn.Text = "↻ Обновить"
RefreshBtn.TextColor3 = Color3.new(1, 1, 1)
RefreshBtn.Font = Enum.Font.GothamBold
RefreshBtn.TextSize = 12
RefreshBtn.Parent = BatchFrame
Instance.new("UICorner", RefreshBtn).CornerRadius = UDim.new(0, 6)
RefreshBtn.MouseButton1Click:Connect(RefreshPlayerPicker)

local ClearSel = Instance.new("TextButton")
ClearSel.Size = UDim2.new(0.48, -6, 0, 28)
ClearSel.Position = UDim2.new(0.52, 0, 0, 380)
ClearSel.BackgroundColor3 = Color3.fromRGB(80, 40, 40)
ClearSel.Text = "Снять выделение"
ClearSel.TextColor3 = Color3.new(1, 1, 1)
ClearSel.Font = Enum.Font.GothamBold
ClearSel.TextSize = 12
ClearSel.Parent = BatchFrame
Instance.new("UICorner", ClearSel).CornerRadius = UDim.new(0, 6)
ClearSel.MouseButton1Click:Connect(function()
	SelectedPlayers = {}
	RefreshPlayerPicker()
end)

local OpenBatch = Instance.new("TextButton")
OpenBatch.Size = UDim2.new(1, -24, 0, 28)
OpenBatch.Position = UDim2.new(0, 12, 0, 516)
OpenBatch.BackgroundColor3 = Color3.fromRGB(50, 40, 90)
OpenBatch.Text = "Target Batch  (выбор игроков)"
OpenBatch.TextColor3 = Color3.new(1, 1, 1)
OpenBatch.Font = Enum.Font.GothamBold
OpenBatch.TextSize = 11
OpenBatch.Parent = Main
Instance.new("UICorner", OpenBatch).CornerRadius = UDim.new(0, 6)
OpenBatch.MouseButton1Click:Connect(function()
	BatchFrame.Visible = not BatchFrame.Visible
	if BatchFrame.Visible then
		RefreshPlayerPicker()
	end
end)

UserInputService.InputBegan:Connect(function(input, gpe)
	if gpe then return end
	if input.KeyCode == Enum.KeyCode.RightControl then
		FireRaw(CmdBox.Text)
	end
end)
        Fluent:Notify({
            Title = "Loaded!",
            Content = "HD Admin fast loaded",
            Duration = 3 -- Время в секундах, сколько висит сообщение
        })
    end
})
Tabs.Main:AddButton({
    Title = "Realistic camera",
    Description = "cool viewmodel",
    Callback = function()
    	loadstring(game:HttpGet("https://pastebin.com/raw/A1PdqRsP"))()
        Fluent:Notify({
            Title = "Loaded!",
            Content = "Realistic camera loaded",
            Duration = 3 -- Время в секундах, сколько висит сообщение
        })
    end
})
Tabs.Main:AddButton({
    Title = "Realistic ragdoll",
    Description = "i love it",
    Callback = function()
-- Ragdoll Hub FULL R6+R15
-- R15 softened to match R6 feel
-- language: Luau

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer

local State = {
	Ragdolled = false,
	Binds = true,
	Power = 70,
	WaitingBind = nil,
	Built = false,
	DeathFirm = false,
	IsR15 = false,
	ExplosionWatch = false,
	FallWatch = false,
	FireWatch = false,
	TouchFling = false,
	FallThreshold = 60,
}

local joints, constraints = {}, {}
local stateConn, settleConn, touchConn = nil, nil, nil
local savedCanCollide, savedProps, savedStateEnabled = {}, {}, {}
local lastVelY = 0
local savedCameraSubject = nil

local Binds = {
	Toggle = Enum.KeyCode.R,
	Push = Enum.KeyCode.F,
	Recover = Enum.KeyCode.Y,
}

-- R6 baseline (angle, frictionTorque)
local JOINT_R6 = {
	Root = { 18, 180 }, RootJoint = { 18, 180 },
	Waist = { 40, 90 },
	Neck = { 35, 45 },
	Shoulder = { 100, 28 }, Elbow = { 120, 18 }, Wrist = { 55, 10 },
	Hip = { 85, 70 }, Knee = { 110, 35 }, Ankle = { 45, 22 },
	default = { 80, 35 },
}

-- R15: softer friction (more joints in chain → felt stiff before)
local JOINT_R15 = {
	Root = { 22, 90 }, RootJoint = { 22, 90 },
	Waist = { 45, 55 },
	Neck = { 38, 28 },
	Shoulder = { 110, 16 }, Elbow = { 125, 10 }, Wrist = { 60, 6 },
	Hip = { 90, 40 }, Knee = { 120, 18 }, Ankle = { 50, 12 },
	default = { 90, 20 },
}

local JOINT_DEATH_R6 = {
	Root = { 12, 400 }, RootJoint = { 12, 400 },
	Waist = { 18, 320 },
	Neck = { 16, 140 },
	Shoulder = { 55, 90 }, Elbow = { 70, 70 }, Wrist = { 30, 35 },
	Hip = { 50, 220 }, Knee = { 70, 130 }, Ankle = { 25, 70 },
	default = { 40, 110 },
}

local JOINT_DEATH_R15 = {
	Root = { 14, 220 }, RootJoint = { 14, 220 },
	Waist = { 22, 160 },
	Neck = { 18, 80 },
	Shoulder = { 60, 50 }, Elbow = { 75, 35 }, Wrist = { 35, 18 },
	Hip = { 55, 120 }, Knee = { 75, 70 }, Ankle = { 28, 35 },
	default = { 45, 60 },
}

local DENSITY = {
	Head = 0.5,
	UpperTorso = 1.05, LowerTorso = 1.1, Torso = 1.1,
	HumanoidRootPart = 0.75,
	["Left Arm"] = 0.4, ["Right Arm"] = 0.4,
	["Left Leg"] = 0.55, ["Right Leg"] = 0.55,
}

local function jointTable(death)
	if State.IsR15 then
		return death and JOINT_DEATH_R15 or JOINT_R15
	end
	return death and JOINT_DEATH_R6 or JOINT_R6
end

local function params(name, death)
	local t = jointTable(death)
	name = name or ""
	for k, v in pairs(t) do
		if k ~= "default" and string.find(name, k) then
			return v[1], v[2]
		end
	end
	local d = t.default
	return d[1], d[2]
end

local function dens(name)
	if DENSITY[name] then return DENSITY[name] end
	if string.find(name, "Hand") or string.find(name, "Foot") then return 0.25 end
	if string.find(name, "LowerArm") or string.find(name, "UpperArm") then return 0.38 end
	if string.find(name, "LowerLeg") or string.find(name, "UpperLeg") then return 0.5 end
	if string.find(name, "Arm") then return 0.4 end
	if string.find(name, "Leg") then return 0.55 end
	return 0.65
end

local function keyName(code)
	return string.gsub(tostring(code), "Enum.KeyCode.", "")
end

-- ===================== GUI =====================
local gui = Instance.new("ScreenGui")
gui.Name = "RagdollHubFull"
gui.ResetOnSpawn = false
pcall(function()
	if gethui then gui.Parent = gethui() else gui.Parent = game:GetService("CoreGui") end
end)
if not gui.Parent then gui.Parent = LocalPlayer:WaitForChild("PlayerGui") end

local Main = Instance.new("Frame")
Main.Size = UDim2.fromOffset(280, 520)
Main.Position = UDim2.new(0.02, 0, 0.15, 0)
Main.BackgroundColor3 = Color3.fromRGB(14, 14, 18)
Main.BorderSizePixel = 0
Main.Active = true
Main.Draggable = true
Main.Parent = gui
Instance.new("UICorner", Main).CornerRadius = UDim.new(0, 10)

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -40, 0, 28)
Title.BackgroundColor3 = Color3.fromRGB(26, 24, 32)
Title.Text = "  Ragdoll Hub R6+R15 soft"
Title.TextColor3 = Color3.fromRGB(230, 220, 240)
Title.Font = Enum.Font.GothamBold
Title.TextSize = 13
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = Main
Instance.new("UICorner", Title).CornerRadius = UDim.new(0, 10)

local Close = Instance.new("TextButton")
Close.Size = UDim2.fromOffset(28, 22)
Close.Position = UDim2.new(1, -34, 0, 3)
Close.BackgroundColor3 = Color3.fromRGB(110, 35, 35)
Close.Text = "X"
Close.TextColor3 = Color3.new(1, 1, 1)
Close.Font = Enum.Font.GothamBold
Close.TextSize = 12
Close.Parent = Main
Instance.new("UICorner", Close).CornerRadius = UDim.new(0, 5)
Close.MouseButton1Click:Connect(function() gui.Enabled = false end)

local Status = Instance.new("TextLabel")
Status.Size = UDim2.new(1, -16, 0, 24)
Status.Position = UDim2.new(0, 8, 0, 30)
Status.BackgroundTransparency = 1
Status.Text = "ready"
Status.TextColor3 = Color3.fromRGB(150, 155, 175)
Status.Font = Enum.Font.Gotham
Status.TextSize = 11
Status.TextXAlignment = Enum.TextXAlignment.Left
Status.Parent = Main

local function mk(y, text, color)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, -16, 0, 28)
	b.Position = UDim2.new(0, 8, 0, y)
	b.BackgroundColor3 = color
	b.Text = text
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 11
	b.Parent = Main
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
	return b
end

local y = 56
local RagdollBtn = mk(y, "Ragdoll", Color3.fromRGB(90, 40, 50)); y += 32
local PushBtn = mk(y, "Push Forward", Color3.fromRGB(45, 55, 105)); y += 32
local SlamBtn = mk(y, "Slam", Color3.fromRGB(90, 35, 40)); y += 32
local RecoverBtn = mk(y, "Recover", Color3.fromRGB(30, 95, 55)); y += 36
local ExpBtn = mk(y, "Explosion Ragdoll: OFF", Color3.fromRGB(60, 40, 40)); y += 32
local FallBtn = mk(y, "Fall Ragdoll: OFF", Color3.fromRGB(60, 40, 40)); y += 32
local FireBtn = mk(y, "Fire Ragdoll: OFF", Color3.fromRGB(60, 40, 40)); y += 32
local TouchBtn = mk(y, "Touch Fling: OFF", Color3.fromRGB(60, 40, 40)); y += 36

local BindTitle = Instance.new("TextLabel")
BindTitle.Size = UDim2.new(1, -16, 0, 16)
BindTitle.Position = UDim2.new(0, 8, 0, y)
BindTitle.BackgroundTransparency = 1
BindTitle.Text = "Бинды (клик → клавиша, Esc = отмена)"
BindTitle.TextColor3 = Color3.fromRGB(130, 140, 160)
BindTitle.Font = Enum.Font.Gotham
BindTitle.TextSize = 10
BindTitle.TextXAlignment = Enum.TextXAlignment.Left
BindTitle.Parent = Main
y += 18

local BindToggle = mk(y, "Ragdoll: [R]", Color3.fromRGB(40, 45, 60)); y += 32
local BindPush = mk(y, "Push: [F]", Color3.fromRGB(40, 45, 60)); y += 32
local BindRecover = mk(y, "Recover: [Y]", Color3.fromRGB(40, 45, 60)); y += 34

local Foot = Instance.new("TextLabel")
Foot.Size = UDim2.new(1, -16, 0, 16)
Foot.Position = UDim2.new(0, 8, 0, y)
Foot.BackgroundTransparency = 1
Foot.Text = "Power " .. State.Power .. "  ·  клик = сильнее"
Foot.TextColor3 = Color3.fromRGB(130, 135, 155)
Foot.Font = Enum.Font.Gotham
Foot.TextSize = 10
Foot.TextXAlignment = Enum.TextXAlignment.Left
Foot.Parent = Main
Foot.InputBegan:Connect(function(i)
	if i.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
	State.Power += 20
	if State.Power > 140 then State.Power = 50 end
	Foot.Text = "Power " .. State.Power .. "  ·  клик = сильнее"
end)

local function refreshBindLabels()
	BindToggle.Text = "Ragdoll: [" .. keyName(Binds.Toggle) .. "]"
	BindPush.Text = "Push: [" .. keyName(Binds.Push) .. "]"
	BindRecover.Text = "Recover: [" .. keyName(Binds.Recover) .. "]"
	if not State.WaitingBind then
		local rig = State.IsR15 and "R15" or "R6"
		Status.Text = string.format("%s %s | %s %s %s",
			State.Built and "joints ok" or "ready", rig,
			keyName(Binds.Toggle), keyName(Binds.Push), keyName(Binds.Recover))
	end
end
refreshBindLabels()

local function startRebind(which, btn)
	State.WaitingBind = which
	btn.Text = "нажми клавишу..."
	btn.BackgroundColor3 = Color3.fromRGB(80, 70, 30)
end
BindToggle.MouseButton1Click:Connect(function() startRebind("Toggle", BindToggle) end)
BindPush.MouseButton1Click:Connect(function() startRebind("Push", BindPush) end)
BindRecover.MouseButton1Click:Connect(function() startRebind("Recover", BindRecover) end)

-- ===================== CHAR =====================
local function getChar() return LocalPlayer.Character end
local function getHum()
	local c = getChar()
	return c and c:FindFirstChildOfClass("Humanoid")
end
local function getRoot()
	local c = getChar()
	return c and (c:FindFirstChild("HumanoidRootPart") or c:FindFirstChild("Torso") or c.PrimaryPart)
end
local function getTorso(c)
	return c:FindFirstChild("UpperTorso") or c:FindFirstChild("Torso")
		or c:FindFirstChild("LowerTorso") or c:FindFirstChild("HumanoidRootPart")
end
local function isDead()
	local h = getHum()
	return not h or h.Health <= 0
end

local function detectR15(h)
	State.IsR15 = h and h.RigType == Enum.HumanoidRigType.R15 or false
	return State.IsR15
end

local function setCameraToTorso(c)
	local cam = workspace.CurrentCamera
	if not cam then return end
	savedCameraSubject = cam.CameraSubject
	local t = getTorso(c)
	if t then cam.CameraSubject = t end
end

local function restoreCamera()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local h = getHum()
	if savedCameraSubject and savedCameraSubject.Parent then
		cam.CameraSubject = savedCameraSubject
	elseif h then
		cam.CameraSubject = h
	end
	savedCameraSubject = nil
end

local function clearBuild(c)
	local old = c and c:FindFirstChild("RagdollConstraints")
	if old then old:Destroy() end
	for _, o in ipairs(constraints) do pcall(function() o:Destroy() end) end
	table.clear(constraints)
	table.clear(joints)
	State.Built = false
	if c then
		for _, d in ipairs(c:GetDescendants()) do
			if string.sub(d.Name, 1, 3) == "RH_" then
				pcall(function() d:Destroy() end)
			end
		end
	end
end

local function hardenSockets(death)
	local c = getChar()
	if not c then return end
	local folder = c:FindFirstChild("RagdollConstraints")
	if not folder then return end
	local twistMul = State.IsR15 and 0.55 or 0.4
	for _, d in ipairs(folder:GetDescendants()) do
		if d:IsA("BallSocketConstraint") then
			local name = string.gsub(d.Name, "^RH_", "")
			local ang, fric = params(name, death)
			d.LimitsEnabled = true
			d.UpperAngle = ang
			d.MaxFrictionTorque = fric
			d.Restitution = 0.02
			d.TwistLimitsEnabled = true
			d.TwistLowerAngle = -ang * twistMul
			d.TwistUpperAngle = ang * twistMul
		end
	end
end

local function addSocket(folder, name, a0, a1, p0, p1, joint)
	local ang, fric = params(name, false)
	local twistMul = State.IsR15 and 0.55 or 0.45
	local sock = Instance.new("BallSocketConstraint")
	sock.Name = "RH_" .. name
	sock.Attachment0 = a0
	sock.Attachment1 = a1
	sock.LimitsEnabled = true
	sock.TwistLimitsEnabled = true
	sock.UpperAngle = ang
	sock.TwistLowerAngle = -ang * twistMul
	sock.TwistUpperAngle = ang * twistMul
	sock.MaxFrictionTorque = fric
	sock.Restitution = 0.02
	sock.Parent = folder
	local nc = Instance.new("NoCollisionConstraint")
	nc.Name = "RH_NC_" .. name
	nc.Part0 = p0
	nc.Part1 = p1
	nc.Parent = folder
	constraints[#constraints + 1] = sock
	constraints[#constraints + 1] = nc
	if joint then joints[#joints + 1] = joint end
end

local function buildAttachmentMap(character)
	local map = {}
	for _, part in pairs(character:GetChildren()) do
		if part:IsA("BasePart") then
			for _, att in pairs(part:GetChildren()) do
				if att:IsA("Attachment") then
					local jn = string.match(att.Name, "^(.+)RigAttachment$")
					if jn then
						local joint = part:FindFirstChild(jn)
						if joint and joint:IsA("Motor6D") and joint.Part0 and joint.Part1 then
							local a0 = joint.Part0:FindFirstChild(att.Name)
							local a1 = joint.Part1:FindFirstChild(att.Name)
							if a0 and a1 then
								map[att.Name] = { Joint = joint, A0 = a0, A1 = a1, Name = jn }
							end
						end
					end
				end
			end
		end
	end
	return map
end

local function buildRig(character, humanoid)
	clearBuild(character)
	detectR15(humanoid)
	pcall(function() humanoid.BreakJointsOnDeath = false end)
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if hrp then hrp.CanCollide = false end

	local folder = Instance.new("Folder")
	folder.Name = "RagdollConstraints"
	folder.Parent = character

	local n = 0
	for _, data in pairs(buildAttachmentMap(character)) do
		addSocket(folder, data.Name, data.A0, data.A1, data.Joint.Part0, data.Joint.Part1, data.Joint)
		n += 1
	end
	if n < 5 then
		for _, m in ipairs(character:GetDescendants()) do
			if m:IsA("Motor6D") and m.Part0 and m.Part1 then
				local skip = false
				for _, j in ipairs(joints) do if j == m then skip = true break end end
				if not skip then
					local a0 = Instance.new("Attachment")
					a0.Name = "RH_A0_" .. m.Name
					a0.CFrame = m.C0
					a0.Parent = m.Part0
					local a1 = Instance.new("Attachment")
					a1.Name = "RH_A1_" .. m.Name
					a1.CFrame = m.C1
					a1.Parent = m.Part1
					constraints[#constraints + 1] = a0
					constraints[#constraints + 1] = a1
					addSocket(folder, m.Name, a0, a1, m.Part0, m.Part1, m)
					n += 1
				end
			end
		end
	end
	if n < 5 then
		local groups = {}
		for _, part in ipairs(character:GetChildren()) do
			if part:IsA("BasePart") then
				for _, att in ipairs(part:GetChildren()) do
					if att:IsA("Attachment") and string.match(att.Name, "RigAttachment$") then
						groups[att.Name] = groups[att.Name] or {}
						table.insert(groups[att.Name], att)
					end
				end
			end
		end
		for attName, list in pairs(groups) do
			for i = 1, #list do
				for j = i + 1, #list do
					local a0, a1 = list[i], list[j]
					if a0.Parent ~= a1.Parent then
						local jn = string.match(attName, "^(.+)RigAttachment$") or attName
						addSocket(folder, jn, a0, a1, a0.Parent, a1.Parent, nil)
						n += 1
						break
					end
				end
			end
		end
	end
	if n < 5 then
		local links = {
			{ "HumanoidRootPart", "LowerTorso", "Root" },
			{ "LowerTorso", "UpperTorso", "Waist" },
			{ "UpperTorso", "Head", "Neck" },
			{ "UpperTorso", "LeftUpperArm", "LeftShoulder" },
			{ "UpperTorso", "RightUpperArm", "RightShoulder" },
			{ "LeftUpperArm", "LeftLowerArm", "LeftElbow" },
			{ "RightUpperArm", "RightLowerArm", "RightElbow" },
			{ "LeftLowerArm", "LeftHand", "LeftWrist" },
			{ "RightLowerArm", "RightHand", "RightWrist" },
			{ "LowerTorso", "LeftUpperLeg", "LeftHip" },
			{ "LowerTorso", "RightUpperLeg", "RightHip" },
			{ "LeftUpperLeg", "LeftLowerLeg", "LeftKnee" },
			{ "RightUpperLeg", "RightLowerLeg", "RightKnee" },
			{ "LeftLowerLeg", "LeftFoot", "LeftAnkle" },
			{ "RightLowerLeg", "RightFoot", "RightAnkle" },
		}
		for _, link in ipairs(links) do
			local p0 = character:FindFirstChild(link[1])
			local p1 = character:FindFirstChild(link[2])
			if p0 and p1 then
				local a0 = Instance.new("Attachment")
				a0.Name = "RH_A0_" .. link[3]
				a0.Parent = p0
				local a1 = Instance.new("Attachment")
				a1.Name = "RH_A1_" .. link[3]
				a1.Parent = p1
				local mid = p0.Position:Lerp(p1.Position, 0.5)
				a0.WorldCFrame = CFrame.new(mid)
				a1.WorldCFrame = CFrame.new(mid)
				constraints[#constraints + 1] = a0
				constraints[#constraints + 1] = a1
				addSocket(folder, link[3], a0, a1, p0, p1, nil)
				n += 1
			end
		end
	end

	State.Built = n > 0
	return n
end

local function killAnims(c)
	local h = c:FindFirstChildOfClass("Humanoid")
	if h then
		local an = h:FindFirstChildOfClass("Animator")
		if an then
			for _, t in ipairs(an:GetPlayingAnimationTracks()) do
				pcall(function() t:Stop(0) end)
			end
		end
	end
	local a = c:FindFirstChild("Animate")
	if a then pcall(function() a.Disabled = true end) end
end

local function lockStates(h, on)
	if on then
		table.clear(savedStateEnabled)
		for _, st in ipairs(Enum.HumanoidStateType:GetEnumItems()) do
			if st ~= Enum.HumanoidStateType.None then
				savedStateEnabled[st] = h:GetStateEnabled(st)
				h:SetStateEnabled(st, st == Enum.HumanoidStateType.Physics or st == Enum.HumanoidStateType.Dead)
			end
		end
	else
		for st, en in pairs(savedStateEnabled) do
			pcall(function() h:SetStateEnabled(st, en) end)
		end
		table.clear(savedStateEnabled)
	end
end

local function startSettle(c)
	if settleConn then settleConn:Disconnect() end
	-- R15: softer damping so limbs stay loose like R6
	local dampSlow = State.IsR15 and 1.6 or 3.2
	local maxSpin = State.IsR15 and 55 or 45
	local slowLin = State.IsR15 and 18 or 28
	settleConn = RunService.Heartbeat:Connect(function(dt)
		if not State.Ragdolled or not c or not c.Parent then return end
		for _, p in ipairs(c:GetDescendants()) do
			if p:IsA("BasePart") and not p:FindFirstAncestorOfClass("Accessory") then
				local lin = p.AssemblyLinearVelocity
				local ang = p.AssemblyAngularVelocity
				if lin.Magnitude < slowLin then
					p.AssemblyAngularVelocity = ang * (1 - math.clamp(dt * dampSlow, 0, 0.35))
				elseif ang.Magnitude > maxSpin then
					p.AssemblyAngularVelocity = ang.Unit * maxSpin
				end
			end
		end
	end)
end

local function enableRagdoll(fromDeath)
	local c = getChar()
	local h = getHum()
	local r = getRoot()
	if not c or not h or not r then return end
	if State.Ragdolled and not fromDeath then return end

	detectR15(h)
	h.BreakJointsOnDeath = false

	if not State.Built then
		local n = buildRig(c, h)
		Status.Text = "joints: " .. n .. (State.IsR15 and " R15 soft" or " R6")
		if n == 0 then return end
	end

	State.Ragdolled = true
	State.DeathFirm = fromDeath == true
	RagdollBtn.Text = "Ragdoll: ON"
	RagdollBtn.BackgroundColor3 = Color3.fromRGB(140, 45, 55)

	local keepVel = r.AssemblyLinearVelocity
	local keepAng = r.AssemblyAngularVelocity

	for _, j in ipairs(joints) do
		if j and j.Parent then j.Enabled = false end
	end
	for _, m in ipairs(c:GetDescendants()) do
		if m:IsA("Motor6D") or m:IsA("AnimationConstraint") then
			m.Enabled = false
		end
	end

	hardenSockets(State.DeathFirm)
	killAnims(c)
	lockStates(h, true)
	h.PlatformStand = true
	h.AutoRotate = false
	pcall(function() h:ChangeState(Enum.HumanoidStateType.Physics) end)
	setCameraToTorso(c)

	table.clear(savedCanCollide)
	table.clear(savedProps)
	local fric = State.IsR15 and 0.85 or 1.0
	for _, p in ipairs(c:GetDescendants()) do
		if p:IsA("BasePart") and not p:FindFirstAncestorOfClass("Accessory") then
			savedCanCollide[p] = p.CanCollide
			savedProps[p] = p.CustomPhysicalProperties
			p.Anchored = false
			p.Massless = false
			p.CanCollide = (p.Name ~= "HumanoidRootPart")
			p.CustomPhysicalProperties = PhysicalProperties.new(dens(p.Name), fric, 0.0, 1, 1)
		end
	end
	local head = c:FindFirstChild("Head")
	if head then head.CanCollide = true end

	if fromDeath then
		task.defer(function()
			for _, p in ipairs(c:GetDescendants()) do
				if p:IsA("BasePart") and not p:FindFirstAncestorOfClass("Accessory") then
					p.AssemblyLinearVelocity = p.AssemblyLinearVelocity * 0.4
					p.AssemblyAngularVelocity = p.AssemblyAngularVelocity * 0.3
				end
			end
		end)
	else
		task.defer(function()
			if r and r.Parent then
				r.AssemblyLinearVelocity = keepVel + Vector3.new((math.random()-0.5)*4, -2, (math.random()-0.5)*4)
				r.AssemblyAngularVelocity = keepAng + Vector3.new(0.5, 0, 0.35)
			end
			-- R15: slight limb impulse so it doesn't look stiff
			if State.IsR15 then
				for _, name in ipairs({
					"LeftUpperArm", "RightUpperArm", "LeftUpperLeg", "RightUpperLeg", "Head"
				}) do
					local p = c:FindFirstChild(name)
					if p then
						p.AssemblyAngularVelocity += Vector3.new(
							(math.random()-0.5)*5, (math.random()-0.5)*3, (math.random()-0.5)*5
						)
					end
				end
			end
		end)
	end

	if stateConn then stateConn:Disconnect() end
	stateConn = RunService.Heartbeat:Connect(function()
		if not State.Ragdolled then return end
		local hum = getHum()
		local ch = getChar()
		if not hum then return end
		hum.BreakJointsOnDeath = false
		if hum:GetState() ~= Enum.HumanoidStateType.Dead
			and hum:GetState() ~= Enum.HumanoidStateType.Physics then
			pcall(function() hum:ChangeState(Enum.HumanoidStateType.Physics) end)
		end
		hum.PlatformStand = true
		hum.AutoRotate = false
		if ch then
			killAnims(ch)
			for _, m in ipairs(ch:GetDescendants()) do
				if (m:IsA("Motor6D") or m:IsA("AnimationConstraint")) and m.Enabled then
					m.Enabled = false
				end
			end
			for _, p in ipairs(ch:GetDescendants()) do
				if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart"
					and not p:FindFirstAncestorOfClass("Accessory") and not p.CanCollide then
					p.CanCollide = true
				end
			end
			if not ch:FindFirstChild("RagdollConstraints") and State.Built then
				buildRig(ch, hum)
				hardenSockets(State.DeathFirm)
			end
			local cam = workspace.CurrentCamera
			local t = getTorso(ch)
			if cam and t and cam.CameraSubject ~= t then
				cam.CameraSubject = t
			end
		end
	end)
	startSettle(c)
	Status.Text = (State.DeathFirm and "RAGDOLL death " or "RAGDOLL ") .. (State.IsR15 and "R15 soft" or "R6")
end

local function disableRagdoll()
	if isDead() then
		Status.Text = "мёртв — recover недоступен"
		return
	end
	local c = getChar()
	local h = getHum()
	if not c or not h or not State.Ragdolled then return end

	State.Ragdolled = false
	State.DeathFirm = false
	RagdollBtn.Text = "Ragdoll"
	RagdollBtn.BackgroundColor3 = Color3.fromRGB(90, 40, 50)
	if stateConn then stateConn:Disconnect() stateConn = nil end
	if settleConn then settleConn:Disconnect() settleConn = nil end

	for _, j in ipairs(joints) do
		if j and j.Parent then j.Enabled = true end
	end
	for _, m in ipairs(c:GetDescendants()) do
		if m:IsA("Motor6D") or m:IsA("AnimationConstraint") then
			m.Enabled = true
		end
	end

	for p, cc in pairs(savedCanCollide) do
		if p and p.Parent then p.CanCollide = cc end
	end
	for p, props in pairs(savedProps) do
		if p and p.Parent then
			p.CustomPhysicalProperties = props or PhysicalProperties.new(0.7, 0.3, 0.5)
		end
	end
	table.clear(savedCanCollide)
	table.clear(savedProps)
	lockStates(h, false)
	restoreCamera()

	local a = c:FindFirstChild("Animate")
	if a then pcall(function() a.Disabled = false end) end
	h.PlatformStand = false
	h.AutoRotate = true
	pcall(function() h:ChangeState(Enum.HumanoidStateType.GettingUp) end)
	refreshBindLabels()
end

local function pushForward()
	if not State.Ragdolled then enableRagdoll(false) end
	local r = getRoot()
	if not r then return end
	r.AssemblyLinearVelocity = r.CFrame.LookVector * State.Power * 2.2
		+ Vector3.new(0, State.Power * 0.25, 0)
	r.AssemblyAngularVelocity = Vector3.new(
		(math.random()-0.5)*16, (math.random()-0.5)*10, (math.random()-0.5)*16
	)
end

local function slam()
	if not State.Ragdolled then enableRagdoll(false) end
	local r = getRoot()
	if r then r.AssemblyLinearVelocity = Vector3.new(0, -State.Power * 3, 0) end
end

local function applyKnock(dir, power)
	if not State.Ragdolled then enableRagdoll(false) end
	task.defer(function()
		local r = getRoot()
		if not r then return end
		if dir.Magnitude < 0.05 then dir = Vector3.yAxis end
		r.AssemblyLinearVelocity = dir.Unit * power
	end)
end

workspace.DescendantAdded:Connect(function(obj)
	if not obj:IsA("Explosion") then return end
	task.defer(function()
		if not State.ExplosionWatch or not obj.Parent then return end
		local r = getRoot()
		if not r or isDead() then return end
		local dist = (r.Position - obj.Position).Magnitude
		local radius = math.max(obj.BlastRadius, 1)
		if dist > radius * 1.35 then return end
		local pressure = typeof(obj.BlastPressure) == "number" and obj.BlastPressure or 500000
		local falloff = 1 - math.clamp(dist / (radius * 1.35), 0, 1)
		local power = math.clamp((pressure / 500000) * 90 * falloff, 25, 200)
		local dir = r.Position - obj.Position
		if dir.Magnitude < 0.1 then dir = Vector3.yAxis else dir = dir.Unit end
		applyKnock(dir + Vector3.new(0, 0.35, 0), power)
	end)
end)

RunService.Heartbeat:Connect(function()
	if not State.FallWatch or State.Ragdolled then
		local r = getRoot()
		lastVelY = r and r.AssemblyLinearVelocity.Y or 0
		return
	end
	local r = getRoot()
	if not r or isDead() then return end
	local vy = r.AssemblyLinearVelocity.Y
	if lastVelY < -State.FallThreshold and vy > lastVelY * 0.3 and vy > -30 then
		enableRagdoll(false)
	end
	lastVelY = vy
end)

RunService.Heartbeat:Connect(function()
	if not State.FireWatch or State.Ragdolled then return end
	local r = getRoot()
	if not r or isDead() then return end
	for _, obj in ipairs(workspace:GetChildren()) do
		if obj:IsA("Fire") or obj:IsA("Smoke") then
			local par = obj.Parent
			local pos = par and ((par:IsA("BasePart") and par.Position) or (par:IsA("Attachment") and par.WorldPosition))
			if pos and (r.Position - pos).Magnitude < 8 then
				enableRagdoll(false)
				applyKnock(r.Position - pos + Vector3.new(0, 2, 0), 45)
				return
			end
		end
	end
end)

local function hookTouch(c)
	if touchConn then touchConn:Disconnect() end
	local torso = c:FindFirstChild("Torso") or c:FindFirstChild("UpperTorso") or c:FindFirstChild("HumanoidRootPart")
	if not torso then return end
	touchConn = torso.Touched:Connect(function(hit)
		if not State.TouchFling or State.Ragdolled then return end
		if not hit or not hit:IsA("BasePart") or hit:IsDescendantOf(c) then return end
		local speed = hit.AssemblyLinearVelocity.Magnitude
		if speed < 40 then return end
		local r = getRoot()
		if not r or isDead() then return end
		local dir = r.Position - hit.Position
		if dir.Magnitude < 0.1 then dir = hit.AssemblyLinearVelocity end
		applyKnock(dir + Vector3.new(0, 0.3, 0), math.clamp(speed * 0.85, 40, 180))
	end)
end

ExpBtn.MouseButton1Click:Connect(function()
	State.ExplosionWatch = not State.ExplosionWatch
	ExpBtn.Text = State.ExplosionWatch and "Explosion Ragdoll: ON" or "Explosion Ragdoll: OFF"
	ExpBtn.BackgroundColor3 = State.ExplosionWatch and Color3.fromRGB(30, 90, 50) or Color3.fromRGB(60, 40, 40)
end)
FallBtn.MouseButton1Click:Connect(function()
	State.FallWatch = not State.FallWatch
	FallBtn.Text = State.FallWatch and "Fall Ragdoll: ON" or "Fall Ragdoll: OFF"
	FallBtn.BackgroundColor3 = State.FallWatch and Color3.fromRGB(30, 90, 50) or Color3.fromRGB(60, 40, 40)
end)
FireBtn.MouseButton1Click:Connect(function()
	State.FireWatch = not State.FireWatch
	FireBtn.Text = State.FireWatch and "Fire Ragdoll: ON" or "Fire Ragdoll: OFF"
	FireBtn.BackgroundColor3 = State.FireWatch and Color3.fromRGB(30, 90, 50) or Color3.fromRGB(60, 40, 40)
end)
TouchBtn.MouseButton1Click:Connect(function()
	State.TouchFling = not State.TouchFling
	TouchBtn.Text = State.TouchFling and "Touch Fling: ON" or "Touch Fling: OFF"
	TouchBtn.BackgroundColor3 = State.TouchFling and Color3.fromRGB(30, 90, 50) or Color3.fromRGB(60, 40, 40)
end)

RagdollBtn.MouseButton1Click:Connect(function()
	if State.Ragdolled then disableRagdoll() else enableRagdoll(false) end
end)
PushBtn.MouseButton1Click:Connect(pushForward)
SlamBtn.MouseButton1Click:Connect(slam)
RecoverBtn.MouseButton1Click:Connect(disableRagdoll)

UserInputService.InputBegan:Connect(function(input, gp)
	if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
	if State.WaitingBind then
		if input.KeyCode == Enum.KeyCode.Escape then
			State.WaitingBind = nil
			BindToggle.BackgroundColor3 = Color3.fromRGB(40, 45, 60)
			BindPush.BackgroundColor3 = Color3.fromRGB(40, 45, 60)
			BindRecover.BackgroundColor3 = Color3.fromRGB(40, 45, 60)
			refreshBindLabels()
			return
		end
		if input.KeyCode ~= Enum.KeyCode.Unknown then
			Binds[State.WaitingBind] = input.KeyCode
			State.WaitingBind = nil
			BindToggle.BackgroundColor3 = Color3.fromRGB(40, 45, 60)
			BindPush.BackgroundColor3 = Color3.fromRGB(40, 45, 60)
			BindRecover.BackgroundColor3 = Color3.fromRGB(40, 45, 60)
			refreshBindLabels()
		end
		return
	end
	if gp or not State.Binds then return end
	if input.KeyCode == Binds.Toggle then
		if State.Ragdolled then disableRagdoll() else enableRagdoll(false) end
	elseif input.KeyCode == Binds.Push then pushForward()
	elseif input.KeyCode == Binds.Recover then disableRagdoll() end
end)

local function onCharacter(c)
	State.Ragdolled = false
	State.Built = false
	State.DeathFirm = false
	if stateConn then stateConn:Disconnect() stateConn = nil end
	if settleConn then settleConn:Disconnect() settleConn = nil end
	clearBuild(c)
	restoreCamera()
	RagdollBtn.Text = "Ragdoll"
	RagdollBtn.BackgroundColor3 = Color3.fromRGB(90, 40, 50)
	refreshBindLabels()
	task.defer(function()
		local h = c:WaitForChild("Humanoid", 5)
		if h then
			detectR15(h)
			h.BreakJointsOnDeath = false
			task.wait(0.5)
			h.BreakJointsOnDeath = false
			local n = buildRig(c, h)
			Status.Text = "joints: " .. n .. (State.IsR15 and " R15 soft" or " R6")
			h.Died:Connect(function()
				h.BreakJointsOnDeath = false
				enableRagdoll(true)
			end)
		end
		hookTouch(c)
	end)
end

if LocalPlayer.Character then onCharacter(LocalPlayer.Character) end
LocalPlayer.CharacterAdded:Connect(onCharacter)

print("[Ragdoll Hub] R15 soft = R6 feel")
    	Fluent:Notify({
            Title = "Loaded!",
            Content = "Realistic ragdoll loaded",
            Duration = 3 -- Время в секундах, сколько висит сообщение
        })
    end
})
Tabs.Main:AddButton({
    Title = "fart",
    Description = "lol",
    Callback = function()
    	-- Fart System Deluxe + Uber + Singularity
-- language: Luau

local Players = game:GetService("Players")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local player = Players.LocalPlayer

local old = player.PlayerGui:FindFirstChild("FartSystem")
if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "FartSystem"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local Main = Instance.new("Frame")
Main.Size = UDim2.fromOffset(270, 470)
Main.Position = UDim2.new(0.5, -135, 0.42, 0)
Main.BackgroundColor3 = Color3.fromRGB(22, 22, 26)
Main.BorderSizePixel = 0
Main.Active = true
Main.Draggable = true
Main.Parent = gui
Instance.new("UICorner", Main).CornerRadius = UDim.new(0, 12)

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, 0, 0, 32)
Title.BackgroundColor3 = Color3.fromRGB(35, 30, 40)
Title.Text = "  Fart System Deluxe"
Title.TextColor3 = Color3.fromRGB(220, 220, 230)
Title.Font = Enum.Font.GothamBold
Title.TextSize = 14
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = Main
Instance.new("UICorner", Title).CornerRadius = UDim.new(0, 12)

local function btn(y, text, color)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, -20, 0, 34)
	b.Position = UDim2.new(0, 10, 0, y)
	b.BackgroundColor3 = color
	b.Text = text
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 12
	b.Parent = Main
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
	return b
end

local HoldBtn = btn(40, "HOLD TO FART 😔", Color3.fromRGB(50, 50, 55))
local QuickBtn = btn(80, "Quick Fart", Color3.fromRGB(45, 70, 50))
local TurboBtn = btn(120, "Turbo Fart 💨", Color3.fromRGB(40, 60, 90))
local ToxicBtn = btn(160, "Toxic Cloud ☢️", Color3.fromRGB(50, 80, 40))
local MachineBtn = btn(200, "Fart Machine: OFF", Color3.fromRGB(60, 40, 40))
local SlideBtn = btn(240, "Slippery: OFF", Color3.fromRGB(40, 50, 70))
local UberBtn = btn(280, "Uber пук 🚀💥", Color3.fromRGB(120, 40, 90))
local PanicBtn = btn(320, "PANIC FART 💀", Color3.fromRGB(90, 30, 30))
local SingBtn = btn(360, "Singularity 🌀", Color3.fromRGB(30, 20, 60))
local OrbitBtn = btn(400, "Orbit Fart 🪐", Color3.fromRGB(40, 50, 90))

local Info = Instance.new("TextLabel")
Info.Size = UDim2.new(1, -20, 0, 24)
Info.Position = UDim2.new(0, 10, 0, 438)
Info.BackgroundTransparency = 1
Info.Text = "Singularity = фора + затяжка + взрыв"
Info.TextColor3 = Color3.fromRGB(140, 140, 170)
Info.Font = Enum.Font.Gotham
Info.TextSize = 11
Info.Parent = Main

local normalSounds = {
	"rbxassetid://118343071440179",
	"rbxassetid://114725588473404",
	"rbxassetid://121432835554949",
}
local boomSound = "rbxassetid://130894250173559"

local pressure, holding = 0, false
local machineOn, slipperyOn = false, false

local function getCharacter()
	local c = player.Character or player.CharacterAdded:Wait()
	return c, c:WaitForChild("Humanoid"), c:WaitForChild("HumanoidRootPart")
end

local function gas(root, amount, color)
	color = color or Color3.fromRGB(75, 230, 45)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(color)
	e.Lifetime = NumberRange.new(0.4, 1.2)
	e.Speed = NumberRange.new(2, 9)
	e.SpreadAngle = Vector2.new(40, 40)
	e.Rate = 100
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, amount),
		NumberSequenceKeypoint.new(0.5, amount * 1.7),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.12),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Parent = root
	Debris:AddItem(e, 1.4)
end

local function playSound(root, id, vol)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = vol or 1
	s.Parent = root
	s:Play()
	Debris:AddItem(s, 5)
	return s
end

local function boost(root, forward, up)
	root.AssemblyLinearVelocity = root.CFrame.LookVector * forward + Vector3.new(0, up, 0)
end

local function sit(hum, t)
	hum.Sit = true
	task.delay(t or 1.5, function()
		if hum and hum.Parent then hum.Sit = false end
	end)
end

-- HOLD
local function releaseHold()
	local _, hum, root = getCharacter()
	if pressure >= 100 then
		playSound(root, boomSound, 1)
		gas(root, 7, Color3.fromRGB(100, 255, 60))
		local ex = Instance.new("Explosion")
		ex.Position = root.Position
		ex.BlastRadius = 0
		ex.BlastPressure = 0
		ex.DestroyJointRadiusPercent = 0
		ex.Parent = workspace
		sit(hum, 2.5)
		boost(root, 230, 70)
	else
		playSound(root, normalSounds[math.random(1, #normalSounds)])
		gas(root, math.max(1, pressure / 30))
		sit(hum, 1.4)
		boost(root, 25 + pressure * 1.8, 12)
	end
	pressure = 0
	HoldBtn.Text = "HOLD TO FART 😔"
end

HoldBtn.MouseButton1Down:Connect(function()
	if holding then return end
	holding = true
	while holding and pressure < 100 do
		pressure += 1
		HoldBtn.Text = "PRESSURE " .. pressure .. "%"
		if pressure % 5 == 0 then
			local _, _, root = getCharacter()
			gas(root, 0.6 + pressure / 160)
		end
		task.wait(0.035)
	end
	if pressure >= 100 then HoldBtn.Text = "MAX PRESSURE 💀" end
end)
HoldBtn.MouseButton1Up:Connect(function()
	if not holding then return end
	holding = false
	releaseHold()
end)

QuickBtn.MouseButton1Click:Connect(function()
	local _, hum, root = getCharacter()
	playSound(root, normalSounds[math.random(1, #normalSounds)], 0.9)
	gas(root, 1.2)
	sit(hum, 0.8)
	boost(root, 35, 8)
end)

TurboBtn.MouseButton1Click:Connect(function()
	local _, hum, root = getCharacter()
	sit(hum, 2)
	task.spawn(function()
		for i = 1, 5 do
			if not root.Parent then break end
			playSound(root, normalSounds[math.random(1, #normalSounds)], 0.7)
			gas(root, 1.5, Color3.fromRGB(120, 255, 180))
			boost(root, 40 + i * 15, 10 + i * 3)
			task.wait(0.28)
		end
	end)
end)

ToxicBtn.MouseButton1Click:Connect(function()
	local _, _, root = getCharacter()
	playSound(root, normalSounds[math.random(1, #normalSounds)])
	for i = 1, 4 do
		gas(root, 3 + i, Color3.fromRGB(80, 200, 40))
		task.wait(0.12)
	end
end)

MachineBtn.MouseButton1Click:Connect(function()
	machineOn = not machineOn
	MachineBtn.Text = machineOn and "Fart Machine: ON 🟢" or "Fart Machine: OFF"
	MachineBtn.BackgroundColor3 = machineOn and Color3.fromRGB(30, 80, 40) or Color3.fromRGB(60, 40, 40)
	if machineOn then
		task.spawn(function()
			while machineOn do
				local ok, _, root = pcall(getCharacter)
				if ok and root then
					playSound(root, normalSounds[math.random(1, #normalSounds)], 0.5)
					gas(root, 1.1)
					boost(root, 18, 6)
				end
				task.wait(1.4 + math.random() * 0.8)
			end
		end)
	end
end)

SlideBtn.MouseButton1Click:Connect(function()
	slipperyOn = not slipperyOn
	SlideBtn.Text = slipperyOn and "Slippery: ON 🧊" or "Slippery: OFF"
	SlideBtn.BackgroundColor3 = slipperyOn and Color3.fromRGB(30, 70, 100) or Color3.fromRGB(40, 50, 70)
	if slipperyOn then
		task.spawn(function()
			while slipperyOn do
				local ok, _, root = pcall(getCharacter)
				if ok and root then
					root.AssemblyLinearVelocity += root.CFrame.RightVector * ((math.random() - 0.5) * 40)
						+ Vector3.new(0, 2, 0)
				end
				task.wait(0.5)
			end
		end)
	end
end)

-- Uber пук
UberBtn.MouseButton1Click:Connect(function()
	local char, hum, root = getCharacter()
	playSound(root, boomSound, 1)
	gas(root, 8, Color3.fromRGB(180, 255, 80))
	local dir = root.CFrame.LookVector
	root.AssemblyLinearVelocity = dir * 4200 + Vector3.new(0, 120, 0)
	sit(hum, 4)

	local hit, start = false, tick()
	local conn
	conn = RunService.Heartbeat:Connect(function()
		if hit or not root.Parent or tick() - start > 3 then
			if conn then conn:Disconnect() end
			return
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { char }
		local vel = root.AssemblyLinearVelocity
		if vel.Magnitude < 40 then return end
		local ray = workspace:Raycast(root.Position, vel.Unit * 18, params)
		if ray then
			hit = true
			conn:Disconnect()
			local ex = Instance.new("Explosion")
			ex.Position = ray.Position
			ex.BlastRadius = 0
			ex.BlastPressure = 0
			ex.DestroyJointRadiusPercent = 0
			ex.Parent = workspace
			playSound(root, boomSound, 1)
			for _ = 1, 5 do
				gas(root, 6, Color3.fromRGB(255, 200, 50))
			end
			root.AssemblyLinearVelocity = ray.Normal * 90 + Vector3.new(0, 55, 0)
			hum.PlatformStand = true
			task.delay(2.2, function()
				if hum and hum.Parent then
					hum.PlatformStand = false
					hum.Sit = false
				end
			end)
		end
	end)
end)

PanicBtn.MouseButton1Click:Connect(function()
	local _, hum, root = getCharacter()
	playSound(root, boomSound, 1)
	for i = 1, 6 do gas(root, 4, Color3.fromRGB(60 + i * 20, 255, 40)) end
	local ex = Instance.new("Explosion")
	ex.Position = root.Position
	ex.BlastRadius = 0
	ex.BlastPressure = 0
	ex.DestroyJointRadiusPercent = 0
	ex.Parent = workspace
	sit(hum, 3)
	boost(root, 280, 90)
end)

-- ===== Singularity (интересно) =====
SingBtn.MouseButton1Click:Connect(function()
	local char, hum, root = getCharacter()
	local cam = workspace.CurrentCamera
	if not cam then return end

	playSound(root, boomSound, 0.7)
	Info.Text = "Singularity заряд..."

	-- визуал
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Contrast = 0.2
	cc.Saturation = -0.4
	cc.TintColor = Color3.fromRGB(180, 120, 255)
	cc.Parent = Lighting
	local blur = Instance.new("BlurEffect")
	blur.Size = 0
	blur.Parent = Lighting

	local oldFOV = cam.FieldOfView
	hum.PlatformStand = true

	-- фаза 1: затяжка внутрь (спираль)
	local t0 = tick()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = tick() - t0
		if t > 1.6 then
			conn:Disconnect()
			return
		end
		local spin = CFrame.Angles(0, t * 8, 0)
		local pull = root.Position + spin.LookVector * 2
		root.AssemblyLinearVelocity = (root.Position - cam.CFrame.Position).Unit * -8
			+ Vector3.new(0, math.sin(t * 12) * 6, 0)
		cam.FieldOfView = oldFOV - t * 25
		blur.Size = t * 12
		gas(root, 1.2, Color3.fromRGB(120, 80, 255))
		gas(root, 0.8, Color3.fromRGB(40, 0, 80))
	end)

	task.wait(1.65)

	-- фаза 2: взрыв наружу
	Info.Text = "SINGULARITY COLLAPSE"
	playSound(root, boomSound, 1)
	cam.FieldOfView = 120
	for i = 1, 8 do
		gas(root, 7, Color3.fromRGB(200, 100, 255))
		gas(root, 5, Color3.fromRGB(255, 255, 255))
	end
	local ex = Instance.new("Explosion")
	ex.Position = root.Position
	ex.BlastRadius = 0
	ex.BlastPressure = 0
	ex.DestroyJointRadiusPercent = 0
	ex.Parent = workspace

	root.AssemblyLinearVelocity = root.CFrame.LookVector * 200 + Vector3.new(0, 100, 0)

	TweenService:Create(cam, TweenInfo.new(0.8), { FieldOfView = oldFOV }):Play()
	TweenService:Create(blur, TweenInfo.new(0.8), { Size = 0 }):Play()
	task.delay(0.9, function()
		cc:Destroy()
		blur:Destroy()
		if hum and hum.Parent then
			hum.PlatformStand = false
		end
		Info.Text = "Singularity = фора + затяжка + взрыв"
	end)
end)

-- ===== Orbit Fart =====
OrbitBtn.MouseButton1Click:Connect(function()
	local _, hum, root = getCharacter()
	playSound(root, normalSounds[math.random(1, #normalSounds)])
	sit(hum, 3.5)
	local center = root.Position
	local t0 = tick()
	local conn
	conn = RunService.Heartbeat:Connect(function()
		local t = tick() - t0
		if t > 3 or not root.Parent then
			conn:Disconnect()
			return
		end
		local angle = t * 6
		local radius = 12 + t * 3
		local target = center + Vector3.new(math.cos(angle) * radius, 4 + math.sin(t * 3) * 2, math.sin(angle) * radius)
		root.AssemblyLinearVelocity = (target - root.Position) * 8
		if t % 0.3 < 0.05 then
			gas(root, 1.5, Color3.fromRGB(100, 200, 255))
		end
	end)
end)

print("[Fart Deluxe] Uber + Singularity + Orbit")
        Fluent:Notify({
            Title = "Loaded!",
            Content = "fart loaded",
            Duration = 3 -- Время в секундах, сколько висит сообщение
        })
    end
})
Tabs.Main:AddButton({
    Title = "Ultimate Fling Gui",
    Description = "cool",
    Callback = function()
    	loadstring(game:HttpGet("https://raw.githubusercontent.com/K1LAS1K/Ultimate-Fling-GUI/main/flingscript.lua"))()
	        Fluent:Notify({
            Title = "Loaded!",
            Content = "Ultimate Fling Gui loaded",
            Duration = 3 -- Время в секундах, сколько висит сообщение
        })
    end
})

Tabs.Main:AddButton({
    Title = "All In One V3",
    Description = "optimized esp",
    Callback = function()
    	-- Minimal Utilities v4.5 (Full + WallClimb deprecated ray + no tracers)
-- language: Luau, target: Roblox Executor

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")
local StarterGui = game:GetService("StarterGui")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local TeleportService = game:GetService("TeleportService")
local VirtualUser = game:GetService("VirtualUser")
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera
local Mouse = LocalPlayer:GetMouse()

-- ===================== STATE =====================
local PlayerESP_Enabled = false
local NpcESP_Enabled = false
local Fly_Enabled = false
local CameraLockEnabled = false
local ResetEnabled_State = false
local WallClimb_Enabled = false
local Noclip_Enabled = false
local Spin_Enabled = false
local InfiniteJump_Enabled = false
local ClickTP_Enabled = false
local AntiAFK_Enabled = false
local AntiFling_Enabled = false
local AntiFlingV2_Enabled = false

-- ESP npc cache (global for toggles)
NpcCache = {}
NpcCacheBuilt = false
local GodMode_Enabled = false
local XRay_Enabled = false
local Freecam_Enabled = false
local TeamCheck_Enabled = true

local Show_HPBar = true
local Show_Text = true
local Show_Highlight = true
local Show_Distance = true

local Aimbot_Players = false
local Aimbot_Npc = false
local Aimbot_Key = Enum.UserInputType.MouseButton2
local Aimbot_Smoothness = 0.18
local Aimbot_FOV = 180

local Fly_Speed = 50
local WalkSpeed_Value = 16
local JumpPower_Value = 50
local Spin_Speed = inf
local FOV_Value = 70

local IsQPressed, IsEPressed = false, false
local DeathTimes = {}
local SavedWaypoint = nil
local SaveKey = Enum.KeyCode.B
local TeleportKey = Enum.KeyCode.C
local BindingState = nil
local ObjESP_Enabled = false
local ObjPickMode = false
local ActiveObjHighlight = nil
local TargetObjectName = ""
local CustomClimbAnimationId = "rbxassetid://180436334"
local isClimbing = false
local activeClimbTrack = nil
local OriginalMaterials = {}
local FreecamPart = nil
local MouseOverMenu = false

-- ===================== UTILS =====================
local function AddClickSound(button)
	if not button:IsA("TextButton") and not button:IsA("ImageButton") then return end
	local sound = Instance.new("Sound")
	sound.Name = "ClickSound"
	sound.SoundId = "rbxassetid://88442833509532"
	sound.Volume = 0.7
	sound.Parent = button
	button.MouseButton1Click:Connect(function() sound:Play() end)
	local originalSize = button.Size
	local hoverSize = UDim2.new(originalSize.X.Scale, originalSize.X.Offset + 5, originalSize.Y.Scale, originalSize.Y.Offset + 2)
	local tweenInfo = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	button.MouseEnter:Connect(function()
		TweenService:Create(button, tweenInfo, {Size = hoverSize}):Play()
	end)
	button.MouseLeave:Connect(function()
		TweenService:Create(button, tweenInfo, {Size = originalSize}):Play()
	end)
end

local function MakeResizable(frame, minSize)
	minSize = minSize or Vector2.new(180, 150)
	local resizing = false
	local resizeButton = Instance.new("TextButton")
	resizeButton.Size = UDim2.new(0, 16, 0, 16)
	resizeButton.Position = UDim2.new(1, -16, 1, -16)
	resizeButton.BackgroundTransparency = 1
	resizeButton.Text = "◢"
	resizeButton.TextColor3 = Color3.fromRGB(120, 120, 140)
	resizeButton.TextSize = 12
	resizeButton.ZIndex = 10
	resizeButton.Parent = frame
	resizeButton.MouseButton1Down:Connect(function() resizing = true end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then resizing = false end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if resizing and input.UserInputType == Enum.UserInputType.MouseMovement then
			local mousePos = UserInputService:GetMouseLocation()
			local newWidth = math.clamp(mousePos.X - frame.AbsolutePosition.X, minSize.X, 900)
			local newHeight = math.clamp(mousePos.Y - frame.AbsolutePosition.Y, minSize.Y, 900)
			frame.Size = UDim2.new(0, newWidth, 0, newHeight)
		end
	end)
end

local function ShowNotification(title, msg)
	pcall(function()
		StarterGui:SetCore("SendNotification", {Title = title, Text = msg, Duration = 3})
	end)
end

-- ===================== GUI CLEANUP =====================
local parentGui
local okGui = pcall(function()
	for _, name in ipairs({
		"MinimalUtilsGui","AnimManagerGui","ObjManagerGui","SpinManagerGui",
		"LightingManagerGui","OtherManagerGui","MusicManagerGui","TeleportsManagerGui",
		"MovementManagerGui","CombatManagerGui"
	}) do
		if CoreGui:FindFirstChild(name) then CoreGui[name]:Destroy() end
	end
	parentGui = CoreGui
end)
if not okGui or not parentGui then
	parentGui = LocalPlayer:WaitForChild("PlayerGui")
	for _, name in ipairs({
		"MinimalUtilsGui","AnimManagerGui","ObjManagerGui","SpinManagerGui",
		"LightingManagerGui","OtherManagerGui","MusicManagerGui","TeleportsManagerGui",
		"MovementManagerGui","CombatManagerGui"
	}) do
		if parentGui:FindFirstChild(name) then parentGui[name]:Destroy() end
	end
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "MinimalUtilsGui"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = parentGui

-- ===================== MAIN FRAME =====================
local MainFrame = Instance.new("Frame")
MainFrame.Size = UDim2.new(0, 255, 0, 520)
MainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
MainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
MainFrame.BackgroundColor3 = Color3.fromRGB(16, 16, 20)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Draggable = true
MainFrame.Parent = ScreenGui
MainFrame.MouseEnter:Connect(function() MouseOverMenu = true end)
MainFrame.MouseLeave:Connect(function() MouseOverMenu = false end)
MakeResizable(MainFrame, Vector2.new(220, 300))

Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 8)
local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Color3.fromRGB(50, 50, 65)
MainStroke.Thickness = 1.5
MainStroke.Parent = MainFrame

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -60, 0, 34)
Title.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
Title.BorderSizePixel = 0
Title.Text = "  Minimal Utils v4.5"
Title.TextColor3 = Color3.fromRGB(240, 240, 255)
Title.Font = Enum.Font.GothamBold
Title.TextSize = 13
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = MainFrame
Instance.new("UICorner", Title).CornerRadius = UDim.new(0, 8)

local MinBtn = Instance.new("TextButton")
MinBtn.Size = UDim2.new(0, 28, 0, 28)
MinBtn.Position = UDim2.new(1, -58, 0, 3)
MinBtn.BackgroundColor3 = Color3.fromRGB(40, 40, 55)
MinBtn.Text = "—"
MinBtn.TextColor3 = Color3.new(1,1,1)
MinBtn.Font = Enum.Font.GothamBold
MinBtn.TextSize = 14
MinBtn.Parent = MainFrame
Instance.new("UICorner", MinBtn).CornerRadius = UDim.new(0, 6)
AddClickSound(MinBtn)

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 28, 0, 28)
CloseBtn.Position = UDim2.new(1, -28, 0, 3)
CloseBtn.BackgroundColor3 = Color3.fromRGB(140, 30, 30)
CloseBtn.Text = "X"
CloseBtn.TextColor3 = Color3.new(1,1,1)
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.TextSize = 13
CloseBtn.Parent = MainFrame
Instance.new("UICorner", CloseBtn).CornerRadius = UDim.new(0, 6)
AddClickSound(CloseBtn)

local minimized = false
MinBtn.MouseButton1Click:Connect(function()
	minimized = not minimized
	MainFrame.Size = minimized and UDim2.new(0, 255, 0, 38) or UDim2.new(0, 255, 0, 520)
end)
CloseBtn.MouseButton1Click:Connect(function()
	ScreenGui.Enabled = false
	for _, g in ipairs(parentGui:GetChildren()) do
		if g.Name:match("ManagerGui$") then g.Enabled = false end
	end
end)

local ScrollingFrame = Instance.new("ScrollingFrame")
ScrollingFrame.Size = UDim2.new(1, 0, 1, -34)
ScrollingFrame.Position = UDim2.new(0, 0, 0, 34)
ScrollingFrame.BackgroundTransparency = 1
ScrollingFrame.CanvasSize = UDim2.new(0, 0, 0, 1450)
ScrollingFrame.ScrollBarThickness = 4
ScrollingFrame.ScrollBarImageColor3 = Color3.fromRGB(80, 80, 110)
ScrollingFrame.Parent = MainFrame

local function CreateToggle(text, pos, default, callback)
	local button = Instance.new("TextButton")
	button.Size = UDim2.new(0.9, 0, 0, 30)
	button.Position = pos
	button.BackgroundColor3 = default and Color3.fromRGB(18, 105, 48) or Color3.fromRGB(105, 22, 22)
	button.Text = text .. (default and ": Вкл" or ": Выкл")
	button.TextColor3 = Color3.fromRGB(240, 240, 240)
	button.Font = Enum.Font.GothamSemibold
	button.TextSize = 11
	button.AutoButtonColor = false
	button.Parent = ScrollingFrame
	Instance.new("UICorner", button).CornerRadius = UDim.new(0, 6)
	AddClickSound(button)
	local state = default
	button.MouseButton1Click:Connect(function()
		state = not state
		button.Text = text .. (state and ": Вкл" or ": Выкл")
		button.BackgroundColor3 = state and Color3.fromRGB(18, 105, 48) or Color3.fromRGB(105, 22, 22)
		callback(state)
	end)
	return button
end

local function CreateButton(text, pos, callback, color)
	local button = Instance.new("TextButton")
	button.Size = UDim2.new(0.9, 0, 0, 30)
	button.Position = pos
	button.BackgroundColor3 = color or Color3.fromRGB(32, 32, 42)
	button.Text = text
	button.TextColor3 = Color3.fromRGB(240, 240, 240)
	button.Font = Enum.Font.GothamBold
	button.TextSize = 11
	button.AutoButtonColor = false
	button.Parent = ScrollingFrame
	Instance.new("UICorner", button).CornerRadius = UDim.new(0, 6)
	AddClickSound(button)
	button.MouseButton1Click:Connect(callback)
	return button
end

local function CreateSliderBox(labelText, posY, defaultVal, minV, maxV, onChange)
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(0.9, 0, 0, 16)
	label.Position = UDim2.new(0.05, 0, 0, posY)
	label.BackgroundTransparency = 1
	label.Text = labelText
	label.TextColor3 = Color3.fromRGB(190, 190, 210)
	label.Font = Enum.Font.Gotham
	label.TextSize = 11
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = ScrollingFrame
	local box = Instance.new("TextBox")
	box.Size = UDim2.new(0.9, 0, 0, 26)
	box.Position = UDim2.new(0.05, 0, 0, posY + 16)
	box.BackgroundColor3 = Color3.fromRGB(28, 28, 38)
	box.TextColor3 = Color3.new(1,1,1)
	box.Text = tostring(defaultVal)
	box.Font = Enum.Font.Gotham
	box.TextSize = 12
	box.Parent = ScrollingFrame
	Instance.new("UICorner", box).CornerRadius = UDim.new(0, 5)
	box.FocusLost:Connect(function()
		local v = tonumber(box.Text)
		if v then
			v = math.clamp(v, minV, maxV)
			box.Text = tostring(v)
			onChange(v)
		else
			box.Text = tostring(defaultVal)
		end
	end)
	return box
end

local y = 12

-- ESP / AIM
CreateToggle("ESP Игроки", UDim2.new(0.05,0,0,y), false, function(v)
	PlayerESP_Enabled = v
	pcall(UpdatePlayerESPState)
end); y = y + 36
CreateToggle("ESP NPC", UDim2.new(0.05,0,0,y), false, function(v)
	NpcESP_Enabled = v
	if v then
		NpcCacheBuilt = false
		pcall(function() NpcCacheRebuild() end)
	else
		pcall(function() UpdateNpcESPState() end)
	end
	pcall(function() UpdateNpcESPState() end)
end); y = y + 36
CreateToggle("Аимбот Игроки [ПКМ]", UDim2.new(0.05,0,0,y), false, function(v) Aimbot_Players = v end); y = y + 36
CreateToggle("Аимбот NPC [ПКМ]", UDim2.new(0.05,0,0,y), false, function(v) Aimbot_Npc = v end); y = y + 36
CreateToggle("Team Check (ESP/Aim)", UDim2.new(0.05,0,0,y), true, function(v) TeamCheck_Enabled = v end); y = y + 36
CreateToggle("HP Bar", UDim2.new(0.05,0,0,y), true, function(v) Show_HPBar = v end); y = y + 36
CreateToggle("Текст ESP", UDim2.new(0.05,0,0,y), true, function(v) Show_Text = v end); y = y + 36
CreateToggle("Подсветка", UDim2.new(0.05,0,0,y), true, function(v) Show_Highlight = v end); y = y + 36
CreateToggle("Дистанция в ESP", UDim2.new(0.05,0,0,y), true, function(v) Show_Distance = v end); y = y + 36

CreateSliderBox("Aimbot Smooth (0.05-1)", y, Aimbot_Smoothness, 0.05, 1, function(v) Aimbot_Smoothness = v end); y = y + 48
CreateSliderBox("Aimbot FOV px", y, Aimbot_FOV, 40, 600, function(v) Aimbot_FOV = v end); y = y + 48

-- MOVEMENT
CreateToggle("Полёт (Q/E вверх/вниз)", UDim2.new(0.05,0,0,y), false, function(v) Fly_Enabled = v end); y = y + 36
CreateToggle("Ноуклип", UDim2.new(0.05,0,0,y), false, function(v) Noclip_Enabled = v end); y = y + 36
CreateToggle("Стенолаз", UDim2.new(0.05,0,0,y), false, function(v) WallClimb_Enabled = v end); y = y + 36
CreateToggle("Бесконечный прыжок", UDim2.new(0.05,0,0,y), false, function(v) InfiniteJump_Enabled = v end); y = y + 36
CreateToggle("Click TP (ЛКМ)", UDim2.new(0.05,0,0,y), false, function(v) ClickTP_Enabled = v end); y = y + 36
CreateToggle("Спин", UDim2.new(0.05,0,0,y), false, function(v) Spin_Enabled = v end); y = y + 36

CreateSliderBox("Скорость полёта", y, Fly_Speed, 10, 300, function(v) Fly_Speed = v end); y = y + 48
CreateSliderBox("WalkSpeed", y, WalkSpeed_Value, 1, 200, function(v)
	WalkSpeed_Value = v
	local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
	if hum then hum.WalkSpeed = v end
end); y = y + 48
CreateSliderBox("JumpPower", y, JumpPower_Value, 1, 200, function(v)
	JumpPower_Value = v
	local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		pcall(function() hum.JumpPower = v end)
		pcall(function() hum.JumpHeight = v / 2.5 end)
	end
end); y = y + 48
CreateSliderBox("Скорость спина", y, Spin_Speed, 1, 100, function(v) Spin_Speed = v end); y = y + 48

-- OTHER TOGGLES
CreateToggle("GodMode (локальный)", UDim2.new(0.05,0,0,y), false, function(v) GodMode_Enabled = v end); y = y + 36
CreateToggle("Anti-AFK", UDim2.new(0.05,0,0,y), false, function(v) AntiAFK_Enabled = v end); y = y + 36
CreateToggle("XRay (прозрачные стены)", UDim2.new(0.05,0,0,y), false, function(v)
	XRay_Enabled = v
	ApplyXRay(v)
end); y = y + 36
CreateToggle("Freecam (F)", UDim2.new(0.05,0,0,y), false, function(v)
	Freecam_Enabled = v
	ToggleFreecam(v)
end); y = y + 36
CreateToggle("Камера-лок [X]", UDim2.new(0.05,0,0,y), false, function(v)
	CameraLockEnabled = v
	if not v then
		Camera.CameraType = Enum.CameraType.Custom
		if LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid") then
			Camera.CameraSubject = LocalPlayer.Character.Humanoid
		end
	end
end); y = y + 36
CreateToggle("Ресет кнопка + R", UDim2.new(0.05,0,0,y), false, function(v) ResetEnabled_State = v end); y = y + 36

CreateSliderBox("FOV камеры", y, FOV_Value, 30, 120, function(v)
	FOV_Value = v
	Camera.FieldOfView = v
end); y = y + 48

-- BUTTONS
CreateButton("Сесть / Встать", UDim2.new(0.05,0,0,y), function()
	local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		if hum.Sit then
			hum.Sit = false
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		else
			hum.Sit = true
		end
	end
end); y = y + 36

CreateButton("Сохранить точку (B)", UDim2.new(0.05,0,0,y), function()
	local root = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	if root then SavedWaypoint = root.CFrame; ShowNotification("Waypoint", "Точка сохранена") end
end); y = y + 36

CreateButton("ТП к точке (C)", UDim2.new(0.05,0,0,y), function()
	local root = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	if root and SavedWaypoint then root.CFrame = SavedWaypoint end
end); y = y + 36

local SaveKeyButton = CreateButton("Клавиша Save: " .. SaveKey.Name, UDim2.new(0.05,0,0,y), function() BindingState = "Save" end)
SaveKeyButton.Name = "SaveKeyButton"; y = y + 36
local TPKeyButton = CreateButton("Клавиша TP: " .. TeleportKey.Name, UDim2.new(0.05,0,0,y), function() BindingState = "Teleport" end)
TPKeyButton.Name = "TPKeyButton"; y = y + 36

CreateButton("Копировать Position", UDim2.new(0.05,0,0,y), function()
	local root = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	if root then
		local p = root.Position
		local str = string.format("%.1f, %.1f, %.1f", p.X, p.Y, p.Z)
		pcall(function() setclipboard(str) end)
		ShowNotification("Copied", str)
	end
end); y = y + 36

CreateButton("Rejoin / Server Hop", UDim2.new(0.05,0,0,y), function()
	pcall(function()
		TeleportService:Teleport(game.PlaceId, LocalPlayer)
	end)
end, Color3.fromRGB(80, 40, 20)); y = y + 36

CreateButton("Открыть Анимации", UDim2.new(0.05,0,0,y), function()
	local g = parentGui:FindFirstChild("AnimManagerGui")
	if not g then
		ShowNotification("Аним", "GUI не создан")
		return
	end
	g.DisplayOrder = 120
	g.Enabled = not g.Enabled
	if g.Enabled then
		local fr = g:FindFirstChild("Main")
		if fr then
			fr.Visible = true
			fr.Position = UDim2.new(0.5, 120, 0.5, 0)
		end
		ShowNotification("Аним", "Меню открыто")
	end
end); y = y + 36
CreateButton("Менеджер объектов", UDim2.new(0.05,0,0,y), function()
	local g = parentGui:FindFirstChild("ObjManagerGui")
	if g then g.Enabled = not g.Enabled end
end); y = y + 36
CreateButton("Телепорты к игрокам", UDim2.new(0.05,0,0,y), function()
	local g = parentGui:FindFirstChild("TeleportsManagerGui")
	if g then g.Enabled = not g.Enabled end
end); y = y + 36
CreateButton("Музыкальный плеер", UDim2.new(0.05,0,0,y), function()
	local g = parentGui:FindFirstChild("MusicManagerGui")
	if g then g.Enabled = not g.Enabled end
end); y = y + 36
CreateButton("Свет / Графика", UDim2.new(0.05,0,0,y), function()
	local g = parentGui:FindFirstChild("LightingManagerGui")
	if g then g.Enabled = not g.Enabled end
end); y = y + 36
CreateButton("Другое", UDim2.new(0.05,0,0,y), function()
	local g = parentGui:FindFirstChild("OtherManagerGui")
	if g then g.Enabled = not g.Enabled end
end); y = y + 36

ScrollingFrame.CanvasSize = UDim2.new(0, 0, 0, y + 20)

-- ===================== XRAY =====================
function ApplyXRay(enable)
	if enable then
		for _, obj in ipairs(workspace:GetDescendants()) do
			if obj:IsA("BasePart") and not obj:IsDescendantOf(LocalPlayer.Character or workspace) then
				if obj.Transparency < 0.8 and obj.CanCollide then
					OriginalMaterials[obj] = {trans = obj.Transparency, mat = obj.Material}
					obj.Transparency = 0.65
					obj.Material = Enum.Material.ForceField
				end
			end
		end
	else
		for part, data in pairs(OriginalMaterials) do
			if part and part.Parent then
				part.Transparency = data.trans
				part.Material = data.mat
			end
		end
		OriginalMaterials = {}
	end
end

-- ===================== FREECAM =====================
function ToggleFreecam(on)
	if on then
		if FreecamPart then FreecamPart:Destroy() end
		FreecamPart = Instance.new("Part")
		FreecamPart.Size = Vector3.new(1,1,1)
		FreecamPart.Transparency = 1
		FreecamPart.Anchored = true
		FreecamPart.CanCollide = false
		FreecamPart.CFrame = Camera.CFrame
		FreecamPart.Parent = workspace
		Camera.CameraType = Enum.CameraType.Scriptable
		Camera.CameraSubject = FreecamPart
	else
		if FreecamPart then FreecamPart:Destroy(); FreecamPart = nil end
		Camera.CameraType = Enum.CameraType.Custom
		if LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid") then
			Camera.CameraSubject = LocalPlayer.Character.Humanoid
		end
	end
end

-- ===================== TELEPORTS GUI =====================
local TeleportsScreenGui = Instance.new("ScreenGui")
TeleportsScreenGui.Name = "TeleportsManagerGui"
TeleportsScreenGui.Parent = parentGui
TeleportsScreenGui.ResetOnSpawn = false
TeleportsScreenGui.Enabled = false

local TeleportsMainFrame = Instance.new("Frame")
TeleportsMainFrame.Size = UDim2.new(0, 270, 0, 380)
TeleportsMainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
TeleportsMainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
TeleportsMainFrame.BackgroundColor3 = Color3.fromRGB(16, 16, 20)
TeleportsMainFrame.BorderSizePixel = 0
TeleportsMainFrame.Active = true
TeleportsMainFrame.Draggable = true
TeleportsMainFrame.Parent = TeleportsScreenGui
MakeResizable(TeleportsMainFrame, Vector2.new(200, 200))
Instance.new("UICorner", TeleportsMainFrame).CornerRadius = UDim.new(0, 8)
Instance.new("UIStroke", TeleportsMainFrame).Color = Color3.fromRGB(50, 50, 65)

local TeleportsTitle = Instance.new("TextLabel")
TeleportsTitle.Size = UDim2.new(1, 0, 0, 34)
TeleportsTitle.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
TeleportsTitle.Text = "  Телепорты к игрокам"
TeleportsTitle.TextColor3 = Color3.fromRGB(240, 240, 255)
TeleportsTitle.Font = Enum.Font.GothamBold
TeleportsTitle.TextSize = 13
TeleportsTitle.TextXAlignment = Enum.TextXAlignment.Left
TeleportsTitle.Parent = TeleportsMainFrame
Instance.new("UICorner", TeleportsTitle).CornerRadius = UDim.new(0, 8)

local PlayersScrollingFrame = Instance.new("ScrollingFrame")
PlayersScrollingFrame.Size = UDim2.new(0.92, 0, 1, -48)
PlayersScrollingFrame.Position = UDim2.new(0.04, 0, 0, 42)
PlayersScrollingFrame.BackgroundTransparency = 1
PlayersScrollingFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
PlayersScrollingFrame.ScrollBarThickness = 4
PlayersScrollingFrame.Parent = TeleportsMainFrame

local function RefreshPlayerList()
	for _, c in ipairs(PlayersScrollingFrame:GetChildren()) do
		if c:IsA("TextButton") then c:Destroy() end
	end
	local posY, total = 0, 0
	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LocalPlayer then
			local pButton = Instance.new("TextButton")
			pButton.Size = UDim2.new(1, 0, 0, 34)
			pButton.Position = UDim2.new(0, 0, 0, posY)
			pButton.BackgroundColor3 = Color3.fromRGB(28, 28, 38)
			pButton.Text = ""
			pButton.AutoButtonColor = false
			pButton.Parent = PlayersScrollingFrame
			Instance.new("UICorner", pButton).CornerRadius = UDim.new(0, 6)
			AddClickSound(pButton)

			local avatarImg = Instance.new("ImageLabel")
			avatarImg.Size = UDim2.new(0, 26, 0, 26)
			avatarImg.Position = UDim2.new(0, 4, 0.5, -13)
			avatarImg.BackgroundTransparency = 1
			pcall(function()
				avatarImg.Image = Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
			end)
			avatarImg.Parent = pButton
			Instance.new("UICorner", avatarImg).CornerRadius = UDim.new(1, 0)

			local nameLabel = Instance.new("TextLabel")
			nameLabel.Size = UDim2.new(1, -36, 1, 0)
			nameLabel.Position = UDim2.new(0, 36, 0, 0)
			nameLabel.BackgroundTransparency = 1
			nameLabel.Text = string.format(" %s (@%s)", player.DisplayName, player.Name)
			nameLabel.TextColor3 = Color3.fromRGB(235, 235, 245)
			nameLabel.Font = Enum.Font.GothamSemibold
			nameLabel.TextSize = 11
			nameLabel.TextXAlignment = Enum.TextXAlignment.Left
			nameLabel.Parent = pButton

			pButton.MouseButton1Click:Connect(function()
				local char = LocalPlayer.Character
				local targetChar = player.Character
				if char and char:FindFirstChild("HumanoidRootPart") and targetChar and targetChar:FindFirstChild("HumanoidRootPart") then
					char.HumanoidRootPart.CFrame = targetChar.HumanoidRootPart.CFrame + Vector3.new(0, 3, 0)
					ShowNotification("Телепорт", "→ " .. player.DisplayName)
				else
					ShowNotification("Ошибка", "Игрок недоступен")
				end
			end)
			posY = posY + 38
			total = total + 38
		end
	end
	PlayersScrollingFrame.CanvasSize = UDim2.new(0, 0, 0, total)
end
Players.PlayerAdded:Connect(RefreshPlayerList)
Players.PlayerRemoving:Connect(RefreshPlayerList)
task.spawn(RefreshPlayerList)

-- ===================== MUSIC =====================
local MusicScreenGui = Instance.new("ScreenGui")
MusicScreenGui.Name = "MusicManagerGui"
MusicScreenGui.Parent = parentGui
MusicScreenGui.ResetOnSpawn = false
MusicScreenGui.Enabled = false

local MusicMainFrame = Instance.new("Frame")
MusicMainFrame.Size = UDim2.new(0, 270, 0, 360)
MusicMainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
MusicMainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
MusicMainFrame.BackgroundColor3 = Color3.fromRGB(16, 16, 20)
MusicMainFrame.BorderSizePixel = 0
MusicMainFrame.Active = true
MusicMainFrame.Draggable = true
MusicMainFrame.Parent = MusicScreenGui
MakeResizable(MusicMainFrame, Vector2.new(220, 280))
Instance.new("UICorner", MusicMainFrame).CornerRadius = UDim.new(0, 8)

local MusicTitle = Instance.new("TextLabel")
MusicTitle.Size = UDim2.new(1, 0, 0, 34)
MusicTitle.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
MusicTitle.Text = "  Музыкальный Плеер"
MusicTitle.TextColor3 = Color3.fromRGB(240, 240, 255)
MusicTitle.Font = Enum.Font.GothamBold
MusicTitle.TextSize = 13
MusicTitle.TextXAlignment = Enum.TextXAlignment.Left
MusicTitle.Parent = MusicMainFrame
Instance.new("UICorner", MusicTitle).CornerRadius = UDim.new(0, 8)

local MusicIdBox = Instance.new("TextBox")
MusicIdBox.Size = UDim2.new(0.9, 0, 0, 30)
MusicIdBox.Position = UDim2.new(0.05, 0, 0, 44)
MusicIdBox.BackgroundColor3 = Color3.fromRGB(28, 28, 38)
MusicIdBox.TextColor3 = Color3.new(1,1,1)
MusicIdBox.PlaceholderText = "ID аудио (только цифры)"
MusicIdBox.PlaceholderColor3 = Color3.fromRGB(110, 110, 130)
MusicIdBox.Text = ""
MusicIdBox.Font = Enum.Font.Gotham
MusicIdBox.TextSize = 12
MusicIdBox.Parent = MusicMainFrame
Instance.new("UICorner", MusicIdBox).CornerRadius = UDim.new(0, 6)

local TimelineBar = Instance.new("TextButton")
TimelineBar.Size = UDim2.new(0.9, 0, 0, 12)
TimelineBar.Position = UDim2.new(0.05, 0, 0, 82)
TimelineBar.BackgroundColor3 = Color3.fromRGB(28, 28, 38)
TimelineBar.Text = ""
TimelineBar.AutoButtonColor = false
TimelineBar.Parent = MusicMainFrame
Instance.new("UICorner", TimelineBar).CornerRadius = UDim.new(0, 4)
AddClickSound(TimelineBar)

local TimelineFill = Instance.new("Frame")
TimelineFill.Size = UDim2.new(0, 0, 1, 0)
TimelineFill.BackgroundColor3 = Color3.fromRGB(0, 140, 255)
TimelineFill.BorderSizePixel = 0
TimelineFill.Parent = TimelineBar
Instance.new("UICorner", TimelineFill).CornerRadius = UDim.new(0, 4)

local TimeLabel = Instance.new("TextLabel")
TimeLabel.Size = UDim2.new(0.9, 0, 0, 15)
TimeLabel.Position = UDim2.new(0.05, 0, 0, 98)
TimeLabel.BackgroundTransparency = 1
TimeLabel.Text = "00:00 / 00:00"
TimeLabel.TextColor3 = Color3.fromRGB(170, 170, 190)
TimeLabel.Font = Enum.Font.Gotham
TimeLabel.TextSize = 11
TimeLabel.TextXAlignment = Enum.TextXAlignment.Center
TimeLabel.Parent = MusicMainFrame

local function makeMusicBtn(text, pos, color)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0.43, 0, 0, 30)
	b.Position = pos
	b.BackgroundColor3 = color
	b.Text = text
	b.TextColor3 = Color3.new(1,1,1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 12
	b.AutoButtonColor = false
	b.Parent = MusicMainFrame
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
	AddClickSound(b)
	return b
end

local PlayMusicBtn = makeMusicBtn("Включить", UDim2.new(0.05,0,0,120), Color3.fromRGB(18,105,48))
local PauseMusicBtn = makeMusicBtn("Пауза", UDim2.new(0.52,0,0,120), Color3.fromRGB(120,85,10))

local LoopToggleBtn = Instance.new("TextButton")
LoopToggleBtn.Size = UDim2.new(0.9, 0, 0, 30)
LoopToggleBtn.Position = UDim2.new(0.05, 0, 0, 158)
LoopToggleBtn.BackgroundColor3 = Color3.fromRGB(18,105,48)
LoopToggleBtn.Text = "Повтор: Вкл"
LoopToggleBtn.TextColor3 = Color3.new(1,1,1)
LoopToggleBtn.Font = Enum.Font.GothamBold
LoopToggleBtn.TextSize = 12
LoopToggleBtn.Parent = MusicMainFrame
Instance.new("UICorner", LoopToggleBtn).CornerRadius = UDim.new(0, 6)
AddClickSound(LoopToggleBtn)

local VolumeBox = Instance.new("TextBox")
VolumeBox.Size = UDim2.new(0.9, 0, 0, 26)
VolumeBox.Position = UDim2.new(0.05, 0, 0, 210)
VolumeBox.BackgroundColor3 = Color3.fromRGB(28,28,38)
VolumeBox.TextColor3 = Color3.new(1,1,1)
VolumeBox.Text = "0.5"
VolumeBox.Font = Enum.Font.Gotham
VolumeBox.TextSize = 12
VolumeBox.Parent = MusicMainFrame
Instance.new("UICorner", VolumeBox).CornerRadius = UDim.new(0, 5)

local SpeedBox = Instance.new("TextBox")
SpeedBox.Size = UDim2.new(0.9, 0, 0, 26)
SpeedBox.Position = UDim2.new(0.05, 0, 0, 255)
SpeedBox.BackgroundColor3 = Color3.fromRGB(28,28,38)
SpeedBox.TextColor3 = Color3.new(1,1,1)
SpeedBox.Text = "1"
SpeedBox.Font = Enum.Font.Gotham
SpeedBox.TextSize = 12
SpeedBox.Parent = MusicMainFrame
Instance.new("UICorner", SpeedBox).CornerRadius = UDim.new(0, 5)

local volLbl = Instance.new("TextLabel")
volLbl.Size = UDim2.new(0.9,0,0,14)
volLbl.Position = UDim2.new(0.05,0,0,196)
volLbl.BackgroundTransparency = 1
volLbl.Text = "Громкость 0-5"
volLbl.TextColor3 = Color3.fromRGB(180,180,200)
volLbl.Font = Enum.Font.Gotham
volLbl.TextSize = 10
volLbl.TextXAlignment = Enum.TextXAlignment.Left
volLbl.Parent = MusicMainFrame

local spdLbl = Instance.new("TextLabel")
spdLbl.Size = UDim2.new(0.9,0,0,14)
spdLbl.Position = UDim2.new(0.05,0,0,241)
spdLbl.BackgroundTransparency = 1
spdLbl.Text = "Скорость 0.1-3"
spdLbl.TextColor3 = Color3.fromRGB(180,180,200)
spdLbl.Font = Enum.Font.Gotham
spdLbl.TextSize = 10
spdLbl.TextXAlignment = Enum.TextXAlignment.Left
spdLbl.Parent = MusicMainFrame

local StopMusicBtn = Instance.new("TextButton")
StopMusicBtn.Size = UDim2.new(0.9, 0, 0, 30)
StopMusicBtn.Position = UDim2.new(0.05, 0, 0, 295)
StopMusicBtn.BackgroundColor3 = Color3.fromRGB(105,22,22)
StopMusicBtn.Text = "Стоп"
StopMusicBtn.TextColor3 = Color3.new(1,1,1)
StopMusicBtn.Font = Enum.Font.GothamBold
StopMusicBtn.TextSize = 12
StopMusicBtn.Parent = MusicMainFrame
Instance.new("UICorner", StopMusicBtn).CornerRadius = UDim.new(0, 6)
AddClickSound(StopMusicBtn)

local BackgroundSound = Instance.new("Sound")
BackgroundSound.Name = "CustomBackgroundMusic"
BackgroundSound.Looped = true
BackgroundSound.Volume = 0.5
BackgroundSound.PlaybackSpeed = 1
BackgroundSound.Parent = SoundService

local function FormatTime(sec)
	if not sec or sec ~= sec or sec == math.huge then return "00:00" end
	return string.format("%02d:%02d", math.floor(sec/60), math.floor(sec%60))
end

local isPaused = false
PlayMusicBtn.MouseButton1Click:Connect(function()
	local rawId = MusicIdBox.Text:match("%d+")
	if rawId then
		BackgroundSound.SoundId = "rbxassetid://" .. rawId
		BackgroundSound.TimePosition = 0
		BackgroundSound:Play()
		isPaused = false
		PauseMusicBtn.Text = "Пауза"
	end
end)
PauseMusicBtn.MouseButton1Click:Connect(function()
	if BackgroundSound.IsPlaying then
		BackgroundSound:Pause()
		isPaused = true
		PauseMusicBtn.Text = "Продолжить"
	elseif isPaused then
		BackgroundSound:Resume()
		isPaused = false
		PauseMusicBtn.Text = "Пауза"
	end
end)
StopMusicBtn.MouseButton1Click:Connect(function()
	BackgroundSound:Stop()
	BackgroundSound.TimePosition = 0
	isPaused = false
	PauseMusicBtn.Text = "Пауза"
end)
LoopToggleBtn.MouseButton1Click:Connect(function()
	BackgroundSound.Looped = not BackgroundSound.Looped
	LoopToggleBtn.Text = BackgroundSound.Looped and "Повтор: Вкл" or "Повтор: Выкл"
	LoopToggleBtn.BackgroundColor3 = BackgroundSound.Looped and Color3.fromRGB(18,105,48) or Color3.fromRGB(105,22,22)
end)
VolumeBox.FocusLost:Connect(function()
	local v = tonumber(VolumeBox.Text)
	if v then BackgroundSound.Volume = math.clamp(v, 0, 5) else VolumeBox.Text = tostring(BackgroundSound.Volume) end
end)
SpeedBox.FocusLost:Connect(function()
	local v = tonumber(SpeedBox.Text)
	if v then BackgroundSound.PlaybackSpeed = math.clamp(v, 0.1, 3) else SpeedBox.Text = tostring(BackgroundSound.PlaybackSpeed) end
end)
TimelineBar.MouseButton1Down:Connect(function()
	if BackgroundSound.TimeLength > 0 then
		local mx = UserInputService:GetMouseLocation()
		local rel = math.clamp(mx.X - TimelineBar.AbsolutePosition.X, 0, TimelineBar.AbsoluteSize.X)
		BackgroundSound.TimePosition = (rel / TimelineBar.AbsoluteSize.X) * BackgroundSound.TimeLength
	end
end)
RunService.RenderStepped:Connect(function()
	if MusicScreenGui.Enabled and BackgroundSound.SoundId ~= "" then
		local cur, len = BackgroundSound.TimePosition, BackgroundSound.TimeLength
		if len > 0 then
			TimelineFill.Size = UDim2.new(math.clamp(cur/len, 0, 1), 0, 1, 0)
			TimeLabel.Text = FormatTime(cur) .. " / " .. FormatTime(len)
		end
	end
end)

-- ===================== OTHER =====================
local OtherScreenGui = Instance.new("ScreenGui")
OtherScreenGui.Name = "OtherManagerGui"
OtherScreenGui.Parent = parentGui
OtherScreenGui.ResetOnSpawn = false
OtherScreenGui.Enabled = false
OtherScreenGui.DisplayOrder = 110
local OtherMainFrame = Instance.new("Frame")
OtherMainFrame.Size = UDim2.new(0, 250, 0, 250)
OtherMainFrame.AnchorPoint = Vector2.new(0.5,0.5)
OtherMainFrame.Position = UDim2.new(0.5,-140,0.5,0)
OtherMainFrame.BackgroundColor3 = Color3.fromRGB(16,16,20)
OtherMainFrame.Active = true
OtherMainFrame.Draggable = true
OtherMainFrame.Parent = OtherScreenGui
Instance.new("UICorner", OtherMainFrame).CornerRadius = UDim.new(0,8)
MakeResizable(OtherMainFrame)
local OtherTitle = Instance.new("TextLabel")
OtherTitle.Size = UDim2.new(1,0,0,34)
OtherTitle.BackgroundColor3 = Color3.fromRGB(22,22,28)
OtherTitle.Text = "  Другое"
OtherTitle.TextColor3 = Color3.new(1,1,1)
OtherTitle.Font = Enum.Font.GothamBold
OtherTitle.TextSize = 13
OtherTitle.TextXAlignment = Enum.TextXAlignment.Left
OtherTitle.Parent = OtherMainFrame
Instance.new("UICorner", OtherTitle).CornerRadius = UDim.new(0,8)

local NoclipToggleBtn = Instance.new("TextButton")
NoclipToggleBtn.Size = UDim2.new(0.9,0,0,30)
NoclipToggleBtn.Position = UDim2.new(0.05,0,0,48)
NoclipToggleBtn.BackgroundColor3 = Color3.fromRGB(105,22,22)
NoclipToggleBtn.Text = "Ноуклип: Выкл"
NoclipToggleBtn.TextColor3 = Color3.new(1,1,1)
NoclipToggleBtn.Font = Enum.Font.GothamBold
NoclipToggleBtn.TextSize = 12
NoclipToggleBtn.Parent = OtherMainFrame
Instance.new("UICorner", NoclipToggleBtn).CornerRadius = UDim.new(0,6)
AddClickSound(NoclipToggleBtn)
NoclipToggleBtn.MouseButton1Click:Connect(function()
	Noclip_Enabled = not Noclip_Enabled
	NoclipToggleBtn.Text = "Ноуклип: " .. (Noclip_Enabled and "Вкл" or "Выкл")
	NoclipToggleBtn.BackgroundColor3 = Noclip_Enabled and Color3.fromRGB(18,105,48) or Color3.fromRGB(105,22,22)
end)

local AntiFlingBtn = Instance.new("TextButton")
AntiFlingBtn.Size = UDim2.new(0.9,0,0,30)
AntiFlingBtn.Position = UDim2.new(0.05,0,0,88)
AntiFlingBtn.BackgroundColor3 = Color3.fromRGB(105,22,22)
AntiFlingBtn.Text = "Антифлинг: Выкл"
AntiFlingBtn.TextColor3 = Color3.new(1,1,1)
AntiFlingBtn.Font = Enum.Font.GothamBold
AntiFlingBtn.TextSize = 12
AntiFlingBtn.Parent = OtherMainFrame
Instance.new("UICorner", AntiFlingBtn).CornerRadius = UDim.new(0,6)
AddClickSound(AntiFlingBtn)
AntiFlingBtn.MouseButton1Click:Connect(function()
	AntiFling_Enabled = not AntiFling_Enabled
	if AntiFling_Enabled then
		-- only one at a time
		if AntiFlingV2_Enabled then
			AntiFlingV2_Enabled = false
			pcall(StopAntiFlingV2)
			AntiFlingV2Btn.Text = "Антифлинг версия 2: Выкл"
			AntiFlingV2Btn.BackgroundColor3 = Color3.fromRGB(105,22,22)
		end
	end
	AntiFlingBtn.Text = "Антифлинг: " .. (AntiFling_Enabled and "Вкл" or "Выкл")
	AntiFlingBtn.BackgroundColor3 = AntiFling_Enabled and Color3.fromRGB(18,105,48) or Color3.fromRGB(105,22,22)
	ShowNotification("AntiFling", AntiFling_Enabled and "Включён" or "Выключен")
end)

local AntiFlingV2Btn = Instance.new("TextButton")
AntiFlingV2Btn.Size = UDim2.new(0.9,0,0,30)
AntiFlingV2Btn.Position = UDim2.new(0.05,0,0,128)
AntiFlingV2Btn.BackgroundColor3 = Color3.fromRGB(105,22,22)
AntiFlingV2Btn.Text = "Антифлинг версия 2: Выкл"
AntiFlingV2Btn.TextColor3 = Color3.new(1,1,1)
AntiFlingV2Btn.Font = Enum.Font.GothamBold
AntiFlingV2Btn.TextSize = 11
AntiFlingV2Btn.Parent = OtherMainFrame
Instance.new("UICorner", AntiFlingV2Btn).CornerRadius = UDim.new(0,6)
AddClickSound(AntiFlingV2Btn)
AntiFlingV2Btn.MouseButton1Click:Connect(function()
	AntiFlingV2_Enabled = not AntiFlingV2_Enabled
	if AntiFlingV2_Enabled then
		-- only one at a time: turn off v1
		AntiFling_Enabled = false
		AntiFlingBtn.Text = "Антифлинг: Выкл"
		AntiFlingBtn.BackgroundColor3 = Color3.fromRGB(105,22,22)
		StartAntiFlingV2()
	else
		StopAntiFlingV2()
	end
	AntiFlingV2Btn.Text = "Антифлинг версия 2: " .. (AntiFlingV2_Enabled and "Вкл" or "Выкл")
	AntiFlingV2Btn.BackgroundColor3 = AntiFlingV2_Enabled and Color3.fromRGB(18,105,48) or Color3.fromRGB(105,22,22)
	ShowNotification("AntiFling v2", AntiFlingV2_Enabled and "Включён" or "Выключен")
end)

local RejoinBtn = Instance.new("TextButton")
RejoinBtn.Size = UDim2.new(0.9,0,0,30)
RejoinBtn.Position = UDim2.new(0.05,0,0,168)
RejoinBtn.BackgroundColor3 = Color3.fromRGB(90,40,20)
RejoinBtn.Text = "Rejoin сервер"
RejoinBtn.TextColor3 = Color3.new(1,1,1)
RejoinBtn.Font = Enum.Font.GothamBold
RejoinBtn.TextSize = 12
RejoinBtn.Parent = OtherMainFrame
Instance.new("UICorner", RejoinBtn).CornerRadius = UDim.new(0,6)
AddClickSound(RejoinBtn)
RejoinBtn.MouseButton1Click:Connect(function()
	pcall(function() TeleportService:Teleport(game.PlaceId, LocalPlayer) end)
end)

-- ===================== LIGHTING =====================
local LightingScreenGui = Instance.new("ScreenGui")
LightingScreenGui.Name = "LightingManagerGui"
LightingScreenGui.Parent = parentGui
LightingScreenGui.ResetOnSpawn = false
LightingScreenGui.Enabled = false
local LightingMainFrame = Instance.new("Frame")
LightingMainFrame.Size = UDim2.new(0, 250, 0, 300)
LightingMainFrame.AnchorPoint = Vector2.new(0.5,0.5)
LightingMainFrame.Position = UDim2.new(0.5,0,0.5,0)
LightingMainFrame.BackgroundColor3 = Color3.fromRGB(16,16,20)
LightingMainFrame.Active = true
LightingMainFrame.Draggable = true
LightingMainFrame.Parent = LightingScreenGui
Instance.new("UICorner", LightingMainFrame).CornerRadius = UDim.new(0,8)
MakeResizable(LightingMainFrame)
local LightingTitle = Instance.new("TextLabel")
LightingTitle.Size = UDim2.new(1,0,0,34)
LightingTitle.BackgroundColor3 = Color3.fromRGB(22,22,28)
LightingTitle.Text = "  Свет и Графика"
LightingTitle.TextColor3 = Color3.new(1,1,1)
LightingTitle.Font = Enum.Font.GothamBold
LightingTitle.TextSize = 13
LightingTitle.TextXAlignment = Enum.TextXAlignment.Left
LightingTitle.Parent = LightingMainFrame
Instance.new("UICorner", LightingTitle).CornerRadius = UDim.new(0,8)

local function lightBtn(text, yPos, col, fn)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0.9,0,0,28)
	b.Position = UDim2.new(0.05,0,0,yPos)
	b.BackgroundColor3 = col
	b.Text = text
	b.TextColor3 = Color3.new(1,1,1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 11
	b.Parent = LightingMainFrame
	Instance.new("UICorner", b).CornerRadius = UDim.new(0,6)
	AddClickSound(b)
	b.MouseButton1Click:Connect(fn)
	return b
end
lightBtn("Soft Light", 48, Color3.fromRGB(18,105,48), function()
	pcall(function()
		Lighting.Brightness = 2; Lighting.ClockTime = 14
		Lighting.OutdoorAmbient = Color3.fromRGB(120,120,120)
		Lighting.Ambient = Color3.fromRGB(100,100,100)
		Lighting.GlobalShadows = true
	end)
end)
lightBtn("Realistic", 82, Color3.fromRGB(35,35,45), function()
	pcall(function()
		Lighting.Brightness = 1.5; Lighting.ClockTime = 12
		Lighting.OutdoorAmbient = Color3.fromRGB(50,50,50)
		Lighting.Ambient = Color3.fromRGB(40,40,40)
		Lighting.GlobalShadows = true
	end)
end)
lightBtn("Future Tech", 116, Color3.fromRGB(0,110,170), function()
	pcall(function() Lighting.Technology = Enum.Technology.Future end)
end)
lightBtn("ShadowMap", 150, Color3.fromRGB(35,35,45), function()
	pcall(function() Lighting.Technology = Enum.Technology.ShadowMap end)
end)
lightBtn("Compatibility", 184, Color3.fromRGB(35,35,45), function()
	pcall(function() Lighting.Technology = Enum.Technology.Compatibility end)
end)
local FullBrightActive = false
local fbBtn = lightBtn("FullBright: Выкл", 218, Color3.fromRGB(105,22,22), function()
	FullBrightActive = not FullBrightActive
	fbBtn.Text = "FullBright: " .. (FullBrightActive and "Вкл" or "Выкл")
	fbBtn.BackgroundColor3 = FullBrightActive and Color3.fromRGB(18,105,48) or Color3.fromRGB(105,22,22)
	pcall(function()
		if FullBrightActive then
			Lighting.Brightness = 3; Lighting.ClockTime = 12
			Lighting.OutdoorAmbient = Color3.fromRGB(255,255,255)
			Lighting.Ambient = Color3.fromRGB(255,255,255)
			Lighting.GlobalShadows = false
		else
			Lighting.Brightness = 2; Lighting.GlobalShadows = true
		end
	end)
end)

-- ===================== SPIN =====================
local SpinScreenGui = Instance.new("ScreenGui")
SpinScreenGui.Name = "SpinManagerGui"
SpinScreenGui.Parent = parentGui
SpinScreenGui.ResetOnSpawn = false
SpinScreenGui.Enabled = false
local SpinMainFrame = Instance.new("Frame")
SpinMainFrame.Size = UDim2.new(0, 240, 0, 150)
SpinMainFrame.AnchorPoint = Vector2.new(0.5,0.5)
SpinMainFrame.Position = UDim2.new(0.5,0,0.5,0)
SpinMainFrame.BackgroundColor3 = Color3.fromRGB(16,16,20)
SpinMainFrame.Active = true
SpinMainFrame.Draggable = true
SpinMainFrame.Parent = SpinScreenGui
Instance.new("UICorner", SpinMainFrame).CornerRadius = UDim.new(0,8)
local SpinTitle = Instance.new("TextLabel")
SpinTitle.Size = UDim2.new(1,0,0,34)
SpinTitle.BackgroundColor3 = Color3.fromRGB(22,22,28)
SpinTitle.Text = "  Спин"
SpinTitle.TextColor3 = Color3.new(1,1,1)
SpinTitle.Font = Enum.Font.GothamBold
SpinTitle.TextSize = 13
SpinTitle.TextXAlignment = Enum.TextXAlignment.Left
SpinTitle.Parent = SpinMainFrame
Instance.new("UICorner", SpinTitle).CornerRadius = UDim.new(0,8)
local SpinToggleBtn = Instance.new("TextButton")
SpinToggleBtn.Size = UDim2.new(0.9,0,0,30)
SpinToggleBtn.Position = UDim2.new(0.05,0,0,48)
SpinToggleBtn.BackgroundColor3 = Color3.fromRGB(105,22,22)
SpinToggleBtn.Text = "Спин: Выкл"
SpinToggleBtn.TextColor3 = Color3.new(1,1,1)
SpinToggleBtn.Font = Enum.Font.GothamBold
SpinToggleBtn.TextSize = 12
SpinToggleBtn.Parent = SpinMainFrame
Instance.new("UICorner", SpinToggleBtn).CornerRadius = UDim.new(0,6)
AddClickSound(SpinToggleBtn)
SpinToggleBtn.MouseButton1Click:Connect(function()
	Spin_Enabled = not Spin_Enabled
	SpinToggleBtn.Text = "Спин: " .. (Spin_Enabled and "Вкл" or "Выкл")
	SpinToggleBtn.BackgroundColor3 = Spin_Enabled and Color3.fromRGB(18,105,48) or Color3.fromRGB(105,22,22)
end)
local SpinSpeedBox = Instance.new("TextBox")
SpinSpeedBox.Size = UDim2.new(0.9,0,0,28)
SpinSpeedBox.Position = UDim2.new(0.05,0,0,90)
SpinSpeedBox.BackgroundColor3 = Color3.fromRGB(28,28,38)
SpinSpeedBox.TextColor3 = Color3.new(1,1,1)
SpinSpeedBox.Text = tostring(Spin_Speed)
SpinSpeedBox.Font = Enum.Font.Gotham
SpinSpeedBox.TextSize = 12
SpinSpeedBox.Parent = SpinMainFrame
Instance.new("UICorner", SpinSpeedBox).CornerRadius = UDim.new(0,5)
SpinSpeedBox.FocusLost:Connect(function()
	local v = tonumber(SpinSpeedBox.Text)
	if v then Spin_Speed = v else SpinSpeedBox.Text = tostring(Spin_Speed) end
end)

-- ===================== ANIM MANAGER =====================
local AnimScreenGui = Instance.new("ScreenGui")
AnimScreenGui.Name = "AnimManagerGui"
AnimScreenGui.ResetOnSpawn = false
AnimScreenGui.Enabled = false
AnimScreenGui.DisplayOrder = 120
AnimScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
AnimScreenGui.Parent = parentGui

local AnimMainFrame = Instance.new("Frame")
AnimMainFrame.Name = "Main"
AnimMainFrame.Size = UDim2.new(0, 280, 0, 420)
AnimMainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
AnimMainFrame.Position = UDim2.new(0.5, 120, 0.5, 0)
AnimMainFrame.BackgroundColor3 = Color3.fromRGB(16, 16, 20)
AnimMainFrame.BorderSizePixel = 0
AnimMainFrame.Active = true
AnimMainFrame.Draggable = true
AnimMainFrame.Parent = AnimScreenGui
Instance.new("UICorner", AnimMainFrame).CornerRadius = UDim.new(0, 8)
local animStroke = Instance.new("UIStroke")
animStroke.Color = Color3.fromRGB(60, 60, 80)
animStroke.Parent = AnimMainFrame
MakeResizable(AnimMainFrame, Vector2.new(220, 280))

local AnimTitle = Instance.new("TextLabel")
AnimTitle.Size = UDim2.new(1, -40, 0, 34)
AnimTitle.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
AnimTitle.BorderSizePixel = 0
AnimTitle.Text = "  Анимации"
AnimTitle.TextColor3 = Color3.new(1, 1, 1)
AnimTitle.Font = Enum.Font.GothamBold
AnimTitle.TextSize = 13
AnimTitle.TextXAlignment = Enum.TextXAlignment.Left
AnimTitle.Parent = AnimMainFrame
Instance.new("UICorner", AnimTitle).CornerRadius = UDim.new(0, 8)

local AnimClose = Instance.new("TextButton")
AnimClose.Size = UDim2.new(0, 28, 0, 28)
AnimClose.Position = UDim2.new(1, -30, 0, 3)
AnimClose.BackgroundColor3 = Color3.fromRGB(140, 30, 30)
AnimClose.Text = "X"
AnimClose.TextColor3 = Color3.new(1, 1, 1)
AnimClose.Font = Enum.Font.GothamBold
AnimClose.TextSize = 13
AnimClose.Parent = AnimMainFrame
Instance.new("UICorner", AnimClose).CornerRadius = UDim.new(0, 6)
AddClickSound(AnimClose)
AnimClose.MouseButton1Click:Connect(function()
	AnimScreenGui.Enabled = false
end)

local AnimIdBox = Instance.new("TextBox")
AnimIdBox.Size = UDim2.new(0.9, 0, 0, 30)
AnimIdBox.Position = UDim2.new(0.05, 0, 0, 44)
AnimIdBox.BackgroundColor3 = Color3.fromRGB(28, 28, 38)
AnimIdBox.TextColor3 = Color3.new(1, 1, 1)
AnimIdBox.PlaceholderText = "AnimationId (число или rbxassetid://)"
AnimIdBox.Text = "507770239"
AnimIdBox.Font = Enum.Font.Gotham
AnimIdBox.TextSize = 12
AnimIdBox.ClearTextOnFocus = false
AnimIdBox.Parent = AnimMainFrame
Instance.new("UICorner", AnimIdBox).CornerRadius = UDim.new(0, 6)

local currentAnimTrack = nil

local function resolveAnimId(raw)
	raw = tostring(raw or ""):gsub("%s", "")
	if raw == "" then return nil end
	if raw:match("^%d+$") then return "rbxassetid://" .. raw end
	if raw:find("rbxassetid://") then return raw end
	return "rbxassetid://" .. raw
end

local function stopAnim()
	if currentAnimTrack then
		pcall(function() currentAnimTrack:Stop(0.1) end)
		currentAnimTrack = nil
	end
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if animator then
		for _, t in ipairs(animator:GetPlayingAnimationTracks()) do
			pcall(function() t:Stop(0.05) end)
		end
	end
end

local function playAnim(idStr)
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then
		ShowNotification("Аним", "Нет персонажа")
		return
	end
	local animator = hum:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = hum
	end
	local id = resolveAnimId(idStr)
	if not id then return end
	stopAnim()
	local anim = Instance.new("Animation")
	anim.AnimationId = id
	local ok, track = pcall(function()
		return animator:LoadAnimation(anim)
	end)
	if not ok or not track then
		ShowNotification("Аним", "Не загрузилась (id/R6-R15)")
		return
	end
	track.Looped = true
	track.Priority = Enum.AnimationPriority.Action
	pcall(function() track:Play(0.1) end)
	currentAnimTrack = track
	ShowNotification("Аним", "Play")
end

local PlayAnimBtn = Instance.new("TextButton")
PlayAnimBtn.Size = UDim2.new(0.43, 0, 0, 30)
PlayAnimBtn.Position = UDim2.new(0.05, 0, 0, 82)
PlayAnimBtn.BackgroundColor3 = Color3.fromRGB(18, 105, 48)
PlayAnimBtn.Text = "Play"
PlayAnimBtn.TextColor3 = Color3.new(1, 1, 1)
PlayAnimBtn.Font = Enum.Font.GothamBold
PlayAnimBtn.TextSize = 12
PlayAnimBtn.Parent = AnimMainFrame
Instance.new("UICorner", PlayAnimBtn).CornerRadius = UDim.new(0, 6)
AddClickSound(PlayAnimBtn)
PlayAnimBtn.MouseButton1Click:Connect(function()
	playAnim(AnimIdBox.Text)
end)

local StopAnimBtn = Instance.new("TextButton")
StopAnimBtn.Size = UDim2.new(0.43, 0, 0, 30)
StopAnimBtn.Position = UDim2.new(0.52, 0, 0, 82)
StopAnimBtn.BackgroundColor3 = Color3.fromRGB(140, 40, 40)
StopAnimBtn.Text = "Stop"
StopAnimBtn.TextColor3 = Color3.new(1, 1, 1)
StopAnimBtn.Font = Enum.Font.GothamBold
StopAnimBtn.TextSize = 12
StopAnimBtn.Parent = AnimMainFrame
Instance.new("UICorner", StopAnimBtn).CornerRadius = UDim.new(0, 6)
AddClickSound(StopAnimBtn)
StopAnimBtn.MouseButton1Click:Connect(stopAnim)

local AnimListLabel = Instance.new("TextLabel")
AnimListLabel.Size = UDim2.new(0.9, 0, 0, 18)
AnimListLabel.Position = UDim2.new(0.05, 0, 0, 118)
AnimListLabel.BackgroundTransparency = 1
AnimListLabel.Text = "Пресеты (клик = play):"
AnimListLabel.TextColor3 = Color3.fromRGB(180, 180, 200)
AnimListLabel.Font = Enum.Font.Gotham
AnimListLabel.TextSize = 11
AnimListLabel.TextXAlignment = Enum.TextXAlignment.Left
AnimListLabel.Parent = AnimMainFrame

local AnimScroll = Instance.new("ScrollingFrame")
AnimScroll.Size = UDim2.new(0.9, 0, 0, 260)
AnimScroll.Position = UDim2.new(0.05, 0, 0, 140)
AnimScroll.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
AnimScroll.BorderSizePixel = 0
AnimScroll.ScrollBarThickness = 4
AnimScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
AnimScroll.Parent = AnimMainFrame
Instance.new("UICorner", AnimScroll).CornerRadius = UDim.new(0, 6)
local animLay = Instance.new("UIListLayout")
animLay.Padding = UDim.new(0, 4)
animLay.Parent = AnimScroll

local PRESET_ANIMS = {
	{ "Dance 1", "507771019" },
	{ "Dance 2", "507776043" },
	{ "Dance 3", "507777268" },
	{ "Wave", "507770239" },
	{ "Laugh", "507770818" },
	{ "Point", "507770453" },
	{ "Cheer", "507770677" },
	{ "Climb", "180436334" },
	{ "Fall", "180436148" },
	{ "Sit", "2506281703" },
	{ "Tool Slash", "522635514" },
	{ "Idle", "180435571" },
	{ "Run", "180426354" },
	{ "Jump", "125750702" },
	{ "Swim", "2515345161" },
}

for _, data in ipairs(PRESET_ANIMS) do
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, -6, 0, 26)
	b.BackgroundColor3 = Color3.fromRGB(32, 32, 42)
	b.Text = data[1] .. "  ·  " .. data[2]
	b.TextColor3 = Color3.fromRGB(230, 230, 240)
	b.Font = Enum.Font.Gotham
	b.TextSize = 11
	b.Parent = AnimScroll
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 5)
	AddClickSound(b)
	b.MouseButton1Click:Connect(function()
		AnimIdBox.Text = data[2]
		playAnim(data[2])
	end)
end
AnimScroll.CanvasSize = UDim2.new(0, 0, 0, #PRESET_ANIMS * 30)

LocalPlayer.CharacterAdded:Connect(function()
	currentAnimTrack = nil
end)

-- ===================== OBJ MANAGER =====================
local ObjScreenGui = Instance.new("ScreenGui")
ObjScreenGui.Name = "ObjManagerGui"
ObjScreenGui.Parent = parentGui
ObjScreenGui.ResetOnSpawn = false
ObjScreenGui.Enabled = false
local ObjMainFrame = Instance.new("Frame")
ObjMainFrame.Size = UDim2.new(0, 250, 0, 280)
ObjMainFrame.AnchorPoint = Vector2.new(0.5,0.5)
ObjMainFrame.Position = UDim2.new(0.5,0,0.5,0)
ObjMainFrame.BackgroundColor3 = Color3.fromRGB(16,16,20)
ObjMainFrame.Active = true
ObjMainFrame.Draggable = true
ObjMainFrame.Parent = ObjScreenGui
Instance.new("UICorner", ObjMainFrame).CornerRadius = UDim.new(0,8)
MakeResizable(ObjMainFrame)
local ObjTitle = Instance.new("TextLabel")
ObjTitle.Size = UDim2.new(1,0,0,34)
ObjTitle.BackgroundColor3 = Color3.fromRGB(22,22,28)
ObjTitle.Text = "  Объекты"
ObjTitle.TextColor3 = Color3.new(1,1,1)
ObjTitle.Font = Enum.Font.GothamBold
ObjTitle.TextSize = 13
ObjTitle.TextXAlignment = Enum.TextXAlignment.Left
ObjTitle.Parent = ObjMainFrame
Instance.new("UICorner", ObjTitle).CornerRadius = UDim.new(0,8)
local ObjInputBox = Instance.new("TextBox")
ObjInputBox.Size = UDim2.new(0.9,0,0,30)
ObjInputBox.Position = UDim2.new(0.05,0,0,44)
ObjInputBox.BackgroundColor3 = Color3.fromRGB(28,28,38)
ObjInputBox.TextColor3 = Color3.new(1,1,1)
ObjInputBox.PlaceholderText = "Имя объекта"
ObjInputBox.Text = ""
ObjInputBox.Font = Enum.Font.Gotham
ObjInputBox.TextSize = 12
ObjInputBox.Parent = ObjMainFrame
Instance.new("UICorner", ObjInputBox).CornerRadius = UDim.new(0,6)

local function FindObjectInWorkspace(name)
	if name == "" then return nil end
	return workspace:FindFirstChild(name, true)
end
local function UpdateObjHighlight()
	if ActiveObjHighlight then ActiveObjHighlight:Destroy(); ActiveObjHighlight = nil end
	if not ObjESP_Enabled then return end
	local obj = FindObjectInWorkspace(ObjInputBox.Text)
	if obj then
		ActiveObjHighlight = Instance.new("Highlight")
		ActiveObjHighlight.FillColor = Color3.fromRGB(0,255,255)
		ActiveObjHighlight.FillTransparency = 0.5
		ActiveObjHighlight.OutlineColor = Color3.new(1,1,1)
		ActiveObjHighlight.Parent = obj
	end
end

local TPObjButton = Instance.new("TextButton")
TPObjButton.Size = UDim2.new(0.9,0,0,30)
TPObjButton.Position = UDim2.new(0.05,0,0,82)
TPObjButton.BackgroundColor3 = Color3.fromRGB(0,95,140)
TPObjButton.Text = "ТП к объекту"
TPObjButton.TextColor3 = Color3.new(1,1,1)
TPObjButton.Font = Enum.Font.GothamBold
TPObjButton.TextSize = 12
TPObjButton.Parent = ObjMainFrame
Instance.new("UICorner", TPObjButton).CornerRadius = UDim.new(0,6)
AddClickSound(TPObjButton)
TPObjButton.MouseButton1Click:Connect(function()
	local obj = FindObjectInWorkspace(ObjInputBox.Text)
	local root = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	if not obj or not root then ShowNotification("Ошибка", "Не найдено"); return end
	local part = obj:IsA("BasePart") and obj or (obj.PrimaryPart or obj:FindFirstChildOfClass("BasePart"))
	if part then root.CFrame = part.CFrame + Vector3.new(0,3,0) end
end)

local ESPObjToggle = Instance.new("TextButton")
ESPObjToggle.Size = UDim2.new(0.9,0,0,30)
ESPObjToggle.Position = UDim2.new(0.05,0,0,118)
ESPObjToggle.BackgroundColor3 = Color3.fromRGB(105,22,22)
ESPObjToggle.Text = "ESP Объекта: Выкл"
ESPObjToggle.TextColor3 = Color3.new(1,1,1)
ESPObjToggle.Font = Enum.Font.GothamBold
ESPObjToggle.TextSize = 12
ESPObjToggle.Parent = ObjMainFrame
Instance.new("UICorner", ESPObjToggle).CornerRadius = UDim.new(0,6)
AddClickSound(ESPObjToggle)
ESPObjToggle.MouseButton1Click:Connect(function()
	ObjESP_Enabled = not ObjESP_Enabled
	ESPObjToggle.Text = "ESP Объекта: " .. (ObjESP_Enabled and "Вкл" or "Выкл")
	ESPObjToggle.BackgroundColor3 = ObjESP_Enabled and Color3.fromRGB(18,105,48) or Color3.fromRGB(105,22,22)
	UpdateObjHighlight()
end)

local PickModeToggle = Instance.new("TextButton")
PickModeToggle.Size = UDim2.new(0.9,0,0,30)
PickModeToggle.Position = UDim2.new(0.05,0,0,154)
PickModeToggle.BackgroundColor3 = Color3.fromRGB(105,22,22)
PickModeToggle.Text = "Pick Mode: Выкл"
PickModeToggle.TextColor3 = Color3.new(1,1,1)
PickModeToggle.Font = Enum.Font.GothamBold
PickModeToggle.TextSize = 12
PickModeToggle.Parent = ObjMainFrame
Instance.new("UICorner", PickModeToggle).CornerRadius = UDim.new(0,6)
AddClickSound(PickModeToggle)
PickModeToggle.MouseButton1Click:Connect(function()
	ObjPickMode = not ObjPickMode
	PickModeToggle.Text = "Pick Mode: " .. (ObjPickMode and "Вкл" or "Выкл")
	PickModeToggle.BackgroundColor3 = ObjPickMode and Color3.fromRGB(18,105,48) or Color3.fromRGB(105,22,22)
end)

local DexPlusButton = Instance.new("TextButton")
DexPlusButton.Size = UDim2.new(0.9,0,0,30)
DexPlusButton.Position = UDim2.new(0.05,0,0,190)
DexPlusButton.BackgroundColor3 = Color3.fromRGB(85,30,130)
DexPlusButton.Text = "Dex++"
DexPlusButton.TextColor3 = Color3.new(1,1,1)
DexPlusButton.Font = Enum.Font.GothamBold
DexPlusButton.TextSize = 12
DexPlusButton.Parent = ObjMainFrame
Instance.new("UICorner", DexPlusButton).CornerRadius = UDim.new(0,6)
AddClickSound(DexPlusButton)
DexPlusButton.MouseButton1Click:Connect(function()
	pcall(function()
		loadstring(game:HttpGet("https://github.com/AZYsGithub/DexPlusPlus/releases/latest/download/out.lua"))()
	end)
end)

Mouse.Button1Down:Connect(function()
	if MouseOverMenu then return end
	if ObjPickMode and Mouse.Target then
		ObjInputBox.Text = Mouse.Target.Name
		ShowNotification("Выбрано", Mouse.Target.Name)
		if ObjESP_Enabled then UpdateObjHighlight() end
	end
	if ClickTP_Enabled and Mouse.Target then
		local root = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
		if root then
			local hit = Mouse.Hit
			root.CFrame = CFrame.new(hit.Position + Vector3.new(0, 3, 0))
		end
	end
end)

-- ===================== INPUT =====================
UserInputService.InputBegan:Connect(function(input, processed)
	if BindingState and input.UserInputType == Enum.UserInputType.Keyboard then
		if BindingState == "Save" then
			SaveKey = input.KeyCode
			SaveKeyButton.Text = "Клавиша Save: " .. SaveKey.Name
		elseif BindingState == "Teleport" then
			TeleportKey = input.KeyCode
			TPKeyButton.Text = "Клавиша TP: " .. TeleportKey.Name
		end
		BindingState = nil
		return
	end
	if processed then return end
	if input.KeyCode == SaveKey then
		local root = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
		if root then SavedWaypoint = root.CFrame end
	elseif input.KeyCode == TeleportKey then
		local root = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
		if root and SavedWaypoint then root.CFrame = SavedWaypoint end
	elseif input.KeyCode == Enum.KeyCode.E then IsEPressed = true
	elseif input.KeyCode == Enum.KeyCode.Q then IsQPressed = true
	elseif input.KeyCode == Enum.KeyCode.R and ResetEnabled_State then
		local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
		if hum then hum:TakeDamage(hum.MaxHealth + 9999) end
	elseif input.KeyCode == Enum.KeyCode.X and CameraLockEnabled and not MouseOverMenu then
		if Mouse.Target then
			local model = Mouse.Target:FindFirstAncestorOfClass("Model") or Mouse.Target.Parent
			local hum = model and model:FindFirstChildOfClass("Humanoid")
			if hum then Camera.CameraSubject = hum end
		end
	elseif input.KeyCode == Enum.KeyCode.Space and InfiniteJump_Enabled then
		local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
		if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.E then IsEPressed = false
	elseif input.KeyCode == Enum.KeyCode.Q then IsQPressed = false end
end)

task.spawn(function()
	while true do
		task.wait(0.6)
		if ResetEnabled_State then
			pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.ResetButton, true) end)
		end
	end
end)

task.spawn(function()
	while true do
		task.wait(60)
		if AntiAFK_Enabled then
			pcall(function()
				VirtualUser:CaptureController()
				VirtualUser:ClickButton2(Vector2.new())
			end)
		end
	end
end)

-- ===================== ANTI-FLING V2 (exact user logic, no chat, no extra UI) =====================
-- Logic matches provided script: others CanCollide=false + secure fast parts in radius
local AF2_connections = {}
local AF2_playerConns = {}
local AF2_DetectionRadius = 25
local AF2_MaxSafeVelocity = 80

local function AF2_disconnectAll()
	for _, c in ipairs(AF2_connections) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(AF2_connections)
	for plr, c in pairs(AF2_playerConns) do
		pcall(function() c:Disconnect() end)
		AF2_playerConns[plr] = nil
	end
end

local function AF2_setupCharacterCollision(character)
	if not character then return end
	local function disableCollide(part)
		if AntiFlingV2_Enabled and part:IsA("BasePart") then
			part.CanCollide = false
		end
	end
	for _, part in ipairs(character:GetChildren()) do
		disableCollide(part)
	end
	local childAddedConn = character.ChildAdded:Connect(disableCollide)
	local steppedConn = RunService.Stepped:Connect(function()
		if AntiFlingV2_Enabled and character:IsDescendantOf(workspace) then
			for _, part in ipairs(character:GetChildren()) do
				if part:IsA("BasePart") and part.CanCollide then
					part.CanCollide = false
				end
			end
		end
	end)
	character.Destroying:Connect(function()
		pcall(function() childAddedConn:Disconnect() end)
		pcall(function() steppedConn:Disconnect() end)
	end)
	AF2_connections[#AF2_connections + 1] = childAddedConn
	AF2_connections[#AF2_connections + 1] = steppedConn
end

local function AF2_trackPlayer(player)
	if player == LocalPlayer then return end
	local charAddedConn = player.CharacterAdded:Connect(AF2_setupCharacterCollision)
	AF2_playerConns[player] = charAddedConn
	if player.Character then
		AF2_setupCharacterCollision(player.Character)
	end
end

local function AF2_untrackPlayer(player)
	if AF2_playerConns[player] then
		pcall(function() AF2_playerConns[player]:Disconnect() end)
		AF2_playerConns[player] = nil
	end
end

local function AF2_SecurePart(part, hrpPosition, myChar)
	if not part:IsA("BasePart") or part.Anchored or part:IsDescendantOf(myChar) then
		return
	end
	local distance = (part.Position - hrpPosition).Magnitude
	if distance <= AF2_DetectionRadius then
		local vel = part.AssemblyLinearVelocity.Magnitude
		local rotVel = part.AssemblyAngularVelocity.Magnitude
		if vel > AF2_MaxSafeVelocity or rotVel > AF2_MaxSafeVelocity then
			part.CanCollide = false
			part.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
			part.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
			pcall(function()
				part.CFrame = part.CFrame + Vector3.new(0, 500, 0)
			end)
		end
	end
end

function StopAntiFlingV2()
	AF2_disconnectAll()
end

function StartAntiFlingV2()
	StopAntiFlingV2()
	for _, player in ipairs(Players:GetPlayers()) do
		AF2_trackPlayer(player)
	end
	AF2_connections[#AF2_connections + 1] = Players.PlayerAdded:Connect(AF2_trackPlayer)
	AF2_connections[#AF2_connections + 1] = Players.PlayerRemoving:Connect(AF2_untrackPlayer)
	AF2_connections[#AF2_connections + 1] = RunService.Heartbeat:Connect(function()
		if not AntiFlingV2_Enabled then return end
		local myChar = LocalPlayer.Character
		if not myChar then return end
		local hrp = myChar:FindFirstChild("HumanoidRootPart")
		if not hrp then return end
		local hrpPos = hrp.Position
		for _, item in ipairs(workspace:GetChildren()) do
			if item:IsA("BasePart") then
				AF2_SecurePart(item, hrpPos, myChar)
			elseif item:IsA("Model") and not Players:GetPlayerFromCharacter(item) then
				for _, part in ipairs(item:GetDescendants()) do
					if part:IsA("BasePart") then
						AF2_SecurePart(part, hrpPos, myChar)
					end
				end
			end
		end
	end)
end

-- ===================== ESP =====================
local function SetupESPBillboard(rootPart)
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.new(0, 210, 0, 48)
	billboard.AlwaysOnTop = true
	billboard.ExtentsOffset = Vector3.new(0, 3.2, 0)
	billboard.Parent = rootPart
	local textLabel = Instance.new("TextLabel")
	textLabel.Name = "TagText"
	textLabel.Size = UDim2.new(1, 0, 0, 24)
	textLabel.BackgroundTransparency = 1
	textLabel.Font = Enum.Font.GothamBold
	textLabel.TextSize = 11
	textLabel.Parent = billboard
	local barBg = Instance.new("Frame")
	barBg.Name = "HPBarBackground"
	barBg.Size = UDim2.new(0.85, 0, 0, 4)
	barBg.Position = UDim2.new(0.075, 0, 0, 26)
	barBg.BackgroundColor3 = Color3.fromRGB(20,20,20)
	barBg.BorderSizePixel = 0
	barBg.Parent = billboard
	Instance.new("UICorner", barBg).CornerRadius = UDim.new(1,0)
	local barFill = Instance.new("Frame")
	barFill.Name = "HPBarFill"
	barFill.Size = UDim2.new(1,0,1,0)
	barFill.BackgroundColor3 = Color3.fromRGB(0,255,0)
	barFill.BorderSizePixel = 0
	barFill.Parent = barBg
	Instance.new("UICorner", barFill).CornerRadius = UDim.new(1,0)
	return billboard
end

local function ClearPlayerESP(character)
	DeathTimes[character] = nil
	if character:FindFirstChild("PlayerESP_Highlight") then character.PlayerESP_Highlight:Destroy() end
	local root = character:FindFirstChild("HumanoidRootPart") or character:FindFirstChildOfClass("BasePart")
	if root and root:FindFirstChild("PlayerESP_Tag") then root.PlayerESP_Tag:Destroy() end
end

local function sameTeam(player)
	if not TeamCheck_Enabled then return false end
	if not LocalPlayer.Team or not player.Team then return false end
	return LocalPlayer.Team == player.Team
end

local function ApplyPlayerESP(player)
	if player == LocalPlayer or not player.Character then return end
	if sameTeam(player) then ClearPlayerESP(player.Character); return end
	local character = player.Character
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then return end
	local rootPart = character:FindFirstChild("HumanoidRootPart") or character:FindFirstChildOfClass("BasePart")
	if not rootPart then return end
	local isAlive = humanoid.Health > 0
	if not isAlive then
		if not DeathTimes[character] then DeathTimes[character] = tick() end
	else
		DeathTimes[character] = nil
	end
	local highlight = character:FindFirstChild("PlayerESP_Highlight")
	if not highlight and PlayerESP_Enabled and Show_Highlight then
		highlight = Instance.new("Highlight")
		highlight.Name = "PlayerESP_Highlight"
		highlight.OutlineColor = Color3.new(1,1,1)
		highlight.Parent = character
	elseif highlight and (not PlayerESP_Enabled or not Show_Highlight) then
		highlight:Destroy(); highlight = nil
	end
	local billboard = rootPart:FindFirstChild("PlayerESP_Tag")
	if not billboard and PlayerESP_Enabled then
		billboard = SetupESPBillboard(rootPart)
		billboard.Name = "PlayerESP_Tag"
	end
	if not PlayerESP_Enabled then ClearPlayerESP(character); return end
	local health = math.clamp(humanoid.Health, 0, humanoid.MaxHealth)
	local maxHealth = math.max(humanoid.MaxHealth, 1)
	local hpPercent = health / maxHealth
	local themeColor = Color3.fromRGB(255 * (1 - hpPercent), 255 * hpPercent, 0)
	if not isAlive then themeColor = Color3.fromRGB(255,0,0) end
	local dist = 0
	if LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") then
		dist = (LocalPlayer.Character.HumanoidRootPart.Position - rootPart.Position).Magnitude
	end
	if highlight then
		highlight.FillColor = themeColor
		highlight.FillTransparency = 0.55
	end
	if billboard then
		local tLabel = billboard:FindFirstChild("TagText")
		if tLabel then
			tLabel.Visible = Show_Text
			if Show_Text then
				tLabel.TextColor3 = themeColor
				local distStr = Show_Distance and string.format(" | %.0fm", dist) or ""
				tLabel.Text = string.format("[P] %s (@%s) %d/%d%s", player.DisplayName, player.Name, math.floor(health), math.floor(maxHealth), distStr)
			end
		end
		local barBg = billboard:FindFirstChild("HPBarBackground")
		if barBg then
			local hide = (not Show_HPBar) or (not isAlive and DeathTimes[character] and tick() - DeathTimes[character] > 3)
			barBg.Visible = not hide
			if not hide then
				local barFill = barBg:FindFirstChild("HPBarFill")
				if barFill then
					barFill.Size = UDim2.new(hpPercent, 0, 1, 0)
					barFill.BackgroundColor3 = themeColor
				end
			end
		end
	end
end


local function ClearNpcESP(model)
	DeathTimes[model] = nil
	if model:FindFirstChild("NpcESP_Highlight") then model.NpcESP_Highlight:Destroy() end
	local root = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChildOfClass("BasePart")
	if root and root:FindFirstChild("NpcESP_Tag") then root.NpcESP_Tag:Destroy() end
end

local function ApplyNpcESP(model)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid or Players:GetPlayerFromCharacter(model) then ClearNpcESP(model); return end
	local rootPart = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChildOfClass("BasePart")
	if not rootPart then return end
	local isAlive = humanoid.Health > 0
	if not isAlive then
		if not DeathTimes[model] then DeathTimes[model] = tick() end
	else DeathTimes[model] = nil end
	local highlight = model:FindFirstChild("NpcESP_Highlight")
	if not highlight and NpcESP_Enabled and Show_Highlight then
		highlight = Instance.new("Highlight")
		highlight.Name = "NpcESP_Highlight"
		highlight.OutlineColor = Color3.new(1,1,1)
		highlight.Parent = model
	elseif highlight and (not NpcESP_Enabled or not Show_Highlight) then
		highlight:Destroy(); highlight = nil
	end
	local billboard = rootPart:FindFirstChild("NpcESP_Tag")
	if not billboard and NpcESP_Enabled then
		billboard = SetupESPBillboard(rootPart)
		billboard.Name = "NpcESP_Tag"
	end
	if not NpcESP_Enabled then ClearNpcESP(model); return end
	local health = math.clamp(humanoid.Health, 0, humanoid.MaxHealth)
	local maxHealth = math.max(humanoid.MaxHealth, 1)
	local hpPercent = health / maxHealth
	local themeColor = Color3.fromRGB(255*(1-hpPercent), 255*hpPercent, 0)
	if not isAlive then themeColor = Color3.fromRGB(255,0,0) end
	if highlight then highlight.FillColor = themeColor; highlight.FillTransparency = 0.55 end
	if billboard then
		local tLabel = billboard:FindFirstChild("TagText")
		if tLabel then
			tLabel.Visible = Show_Text
			if Show_Text then
				tLabel.TextColor3 = themeColor
				tLabel.Text = string.format("%s | %d/%d", model.Name, math.floor(health), math.floor(maxHealth))
			end
		end
		local barBg = billboard:FindFirstChild("HPBarBackground")
		if barBg then
			local hide = (not Show_HPBar) or (not isAlive and DeathTimes[model] and tick()-DeathTimes[model] > 3)
			barBg.Visible = not hide
			if not hide then
				local barFill = barBg:FindFirstChild("HPBarFill")
				if barFill then barFill.Size = UDim2.new(hpPercent,0,1,0); barFill.BackgroundColor3 = themeColor end
			end
		end
	end
end

-- NPC cache: auto add/remove (visuals untouched in Apply*)
function NpcCacheAdd(model)
	if not model or not model:IsA("Model") then return end
	if Players:GetPlayerFromCharacter(model) then return end
	if model:FindFirstChildOfClass("Humanoid") then
		NpcCache[model] = true
		if NpcESP_Enabled then
			pcall(ApplyNpcESP, model)
		end
	end
end

function NpcCacheRemove(model)
	if not model then return end
	if NpcCache[model] then
		NpcCache[model] = nil
		pcall(ClearNpcESP, model)
	end
end

function NpcCacheRebuild()
	-- clear visuals for removed
	for model in pairs(NpcCache) do
		if typeof(model) == "Instance" then
			pcall(ClearNpcESP, model)
		end
	end
	table.clear(NpcCache)
	for _, desc in ipairs(workspace:GetDescendants()) do
		if desc:IsA("Humanoid") then
			local model = desc.Parent
			if model and model:IsA("Model") and not Players:GetPlayerFromCharacter(model) then
				NpcCache[model] = true
			end
		end
	end
	NpcCacheBuilt = true
	if NpcESP_Enabled then
		for model in pairs(NpcCache) do
			if typeof(model) == "Instance" and model.Parent then
				pcall(ApplyNpcESP, model)
			end
		end
	end
end

NpcCacheHooksReady = false
function NpcCacheEnsureHooks()
	if NpcCacheHooksReady then return end
	NpcCacheHooksReady = true
	workspace.DescendantAdded:Connect(function(desc)
		if desc:IsA("Humanoid") then
			task.defer(function()
				local model = desc.Parent
				if model and model:IsA("Model") then
					NpcCacheAdd(model)
				end
			end)
		end
	end)
	workspace.DescendantRemoving:Connect(function(desc)
		if desc:IsA("Humanoid") then
			local model = desc.Parent
			if model then NpcCacheRemove(model) end
		elseif desc:IsA("Model") then
			NpcCacheRemove(desc)
		end
	end)
end

function UpdateNpcESPState()
	NpcCacheEnsureHooks()
	if not NpcESP_Enabled then
		for model in pairs(NpcCache) do
			if typeof(model) == "Instance" then
				pcall(ClearNpcESP, model)
			else
				NpcCache[model] = nil
			end
		end
		return
	end
	if not NpcCacheBuilt then
		NpcCacheRebuild()
		return
	end
	for model in pairs(NpcCache) do
		if typeof(model) ~= "Instance" or not model.Parent then
			NpcCache[model] = nil
		else
			pcall(ApplyNpcESP, model)
		end
	end
end

-- Players: auto add/remove ESP on join/leave/respawn (visuals same ApplyPlayerESP)
PlayerESPHooksReady = false
function PlayerESPEnsureHooks()
	if PlayerESPHooksReady then return end
	PlayerESPHooksReady = true
	local function hookPlayer(plr)
		if plr == LocalPlayer then return end
		plr.CharacterAdded:Connect(function(char)
			if not PlayerESP_Enabled then return end
			task.defer(function()
				task.wait(0.3)
				if PlayerESP_Enabled and plr.Character == char then
					pcall(ApplyPlayerESP, plr)
				end
			end)
		end)
		plr.CharacterRemoving:Connect(function(char)
			pcall(ClearPlayerESP, char)
		end)
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		hookPlayer(plr)
	end
	Players.PlayerAdded:Connect(function(plr)
		hookPlayer(plr)
		if PlayerESP_Enabled then
			task.defer(function()
				task.wait(0.5)
				if plr.Character then pcall(ApplyPlayerESP, plr) end
			end)
		end
	end)
	Players.PlayerRemoving:Connect(function(plr)
		if plr.Character then pcall(ClearPlayerESP, plr.Character) end
	end)
end

function UpdatePlayerESPState()
	PlayerESPEnsureHooks()
	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LocalPlayer and player.Character then
			if PlayerESP_Enabled then
				pcall(ApplyPlayerESP, player)
			else
				pcall(ClearPlayerESP, player.Character)
			end
		end
	end
	if not PlayerESP_Enabled then
		for _, player in ipairs(Players:GetPlayers()) do
			if player ~= LocalPlayer and player.Character then
				pcall(ClearPlayerESP, player.Character)
			end
		end
	end
end


local function GetClosestTarget()
	local closest, shortest = nil, Aimbot_FOV
	local mousePos = Vector2.new(Mouse.X, Mouse.Y)
	local function check(rootPart, humanoid)
		if not humanoid or humanoid.Health <= 0 or not rootPart then return end
		local screenPos, onScreen = Camera:WorldToViewportPoint(rootPart.Position)
		if onScreen then
			local dist = (Vector2.new(screenPos.X, screenPos.Y) - mousePos).Magnitude
			if dist < shortest then
				shortest = dist
				closest = rootPart
			end
		end
	end
	if Aimbot_Players then
		for _, player in ipairs(Players:GetPlayers()) do
			if player ~= LocalPlayer and player.Character and not sameTeam(player) then
				local hum = player.Character:FindFirstChildOfClass("Humanoid")
				local head = player.Character:FindFirstChild("Head") or player.Character:FindFirstChild("HumanoidRootPart")
				check(head, hum)
			end
		end
	end
	if Aimbot_Npc then
		if not NpcCacheBuilt then pcall(NpcCacheRebuild) end
		for model in pairs(NpcCache) do
			if typeof(model) == "Instance" and model.Parent then
				local hum = model:FindFirstChildOfClass("Humanoid")
				local head = model:FindFirstChild("Head") or model:FindFirstChild("HumanoidRootPart")
				check(head, hum)
			end
		end
	end
	return closest
end

task.spawn(function()
	local acc = 0
	pcall(PlayerESPEnsureHooks)
	while true do
		local dt = task.wait(0.2)
		acc += dt
		-- players: light update text/hp (same visuals)
		if PlayerESP_Enabled then
			pcall(PlayerESPEnsureHooks)
			for _, p in ipairs(Players:GetPlayers()) do
				if p ~= LocalPlayer and p.Character then
					pcall(ApplyPlayerESP, p)
				end
			end
		end
		-- npcs: only cached models; new ones arrive via DescendantAdded
		if NpcESP_Enabled then
			pcall(UpdateNpcESPState)
		end
		if ObjESP_Enabled then
			pcall(UpdateObjHighlight)
		end
		if GodMode_Enabled then
			local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health < hum.MaxHealth then
				hum.Health = hum.MaxHealth
			end
		end
		-- safety: if ESP on but cache empty for long, rebuild once
		if NpcESP_Enabled and acc > 8 then
			acc = 0
			local any = false
			for _ in pairs(NpcCache) do any = true break end
			if not any then
				pcall(NpcCacheRebuild)
			end
		end
	end
end)

local function onCharacter(char)
	task.wait(0.4)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = WalkSpeed_Value
		pcall(function() hum.JumpPower = JumpPower_Value end)
	end
end
if LocalPlayer.Character then onCharacter(LocalPlayer.Character) end
LocalPlayer.CharacterAdded:Connect(onCharacter)

-- ===================== MAIN RENDER LOOP =====================
RunService.RenderStepped:Connect(function(dt)
	-- AntiFling
	if AntiFling_Enabled then
		local char = LocalPlayer.Character
		if char then
			local keep = {
				ClassicFlyVelocity = true,
				ClassicFlyGyro = true,
				WallClimbVelocity = true,
				WallClimbGyro = true,
				CustomSpinAngularVelocity = true,
			}
			for _, v in ipairs(char:GetDescendants()) do
				if v:IsA("BodyVelocity") or v:IsA("BodyAngularVelocity")
					or v:IsA("LinearVelocity") or v:IsA("AngularVelocity")
					or v:IsA("BodyForce") or v:IsA("VectorForce") then
					if not keep[v.Name] then
						pcall(function() v:Destroy() end)
					end
				end
			end
			local root = char:FindFirstChild("HumanoidRootPart")
			if root then
				if root.AssemblyAngularVelocity.Magnitude > 60 then
					root.AssemblyAngularVelocity = Vector3.zero
				end
				local sp = root.AssemblyLinearVelocity.Magnitude
				if sp > 280 then
					root.AssemblyLinearVelocity = root.AssemblyLinearVelocity.Unit * 80
				end
			end
		end
	end

	-- Noclip
	if Noclip_Enabled then
		local char = LocalPlayer.Character
		if char then
			for _, part in ipairs(char:GetDescendants()) do
				if part:IsA("BasePart") then part.CanCollide = false end
			end
		end
	end

	-- Aimbot
	if (Aimbot_Players or Aimbot_Npc) and UserInputService:IsMouseButtonPressed(Aimbot_Key) then
		local target = GetClosestTarget()
		if target then
			Camera.CFrame = Camera.CFrame:Lerp(CFrame.new(Camera.CFrame.Position, target.Position), Aimbot_Smoothness)
		end
	end

	local character = LocalPlayer.Character
	if not character then return end
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not rootPart or not humanoid then return end

	-- Spin
	local spinAV = rootPart:FindFirstChild("CustomSpinAngularVelocity")
	if Spin_Enabled then
		if not spinAV then
			spinAV = Instance.new("BodyAngularVelocity")
			spinAV.Name = "CustomSpinAngularVelocity"
			spinAV.MaxTorque = Vector3.new(0, math.huge, 0)
			spinAV.P = 10000
			spinAV.Parent = rootPart
		end
		spinAV.AngularVelocity = Vector3.new(0, Spin_Speed, 0)
	else
		if spinAV then spinAV:Destroy() end
	end

	-- Wall Climb (DEPRECATED ray — stable on most executors)
	if WallClimb_Enabled then
		local rayOrigin = rootPart.Position
		local rayDirection = -rootPart.CFrame.ZVector * 2.0
		local hitPart, hitPos, hitNormal = workspace:FindPartOnRayWithIgnoreList(
			Ray.new(rayOrigin, rayDirection),
			{character}
		)

		if hitPart then
			if not isClimbing then
				isClimbing = true
				humanoid:ChangeState(Enum.HumanoidStateType.Climbing)

				local animateScript = character:FindFirstChild("Animate")
				if animateScript then animateScript.Disabled = true end

				local animator = humanoid:FindFirstChildOfClass("Animator")
				if animator then
					for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
						track:Stop(0)
					end
				end

				if CustomClimbAnimationId ~= "rbxassetid://0" then
					local anim = Instance.new("Animation")
					anim.AnimationId = CustomClimbAnimationId
					pcall(function()
						activeClimbTrack = animator:LoadAnimation(anim)
						activeClimbTrack.Looped = true
						activeClimbTrack:Play()
					end)
				end
			end

			local bv = rootPart:FindFirstChild("WallClimbVelocity")
			local bg = rootPart:FindFirstChild("WallClimbGyro")

			if not bv then
				bv = Instance.new("BodyVelocity")
				bv.Name = "WallClimbVelocity"
				bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
				bv.Velocity = Vector3.new(0, 0, 0)
				bv.Parent = rootPart

				bg = Instance.new("BodyGyro")
				bg.Name = "WallClimbGyro"
				bg.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
				bg.P = 30000
				bg.Parent = rootPart
			end

			if hitNormal then
				bg.CFrame = CFrame.lookAt(rootPart.Position, rootPart.Position - hitNormal)
			end

			local climbMove = Vector3.new(0, 0, 0)
			if UserInputService:IsKeyDown(Enum.KeyCode.W) or IsEPressed then climbMove = climbMove + Vector3.new(0, 1, 0) end
			if UserInputService:IsKeyDown(Enum.KeyCode.S) or IsQPressed then climbMove = climbMove - Vector3.new(0, 1, 0) end
			if UserInputService:IsKeyDown(Enum.KeyCode.D) then climbMove = climbMove + Camera.CFrame.RightVector * 0.7 end
			if UserInputService:IsKeyDown(Enum.KeyCode.A) then climbMove = climbMove - Camera.CFrame.RightVector * 0.7 end

			if climbMove.Magnitude > 0 then
				bv.Velocity = climbMove.Unit * 16
				if activeClimbTrack then
					activeClimbTrack:AdjustSpeed(1)
					if not activeClimbTrack.IsPlaying then activeClimbTrack:Play() end
				end
			else
				bv.Velocity = Vector3.new(0, 0, 0)
				if activeClimbTrack then activeClimbTrack:AdjustSpeed(0) end
			end
		else
			if isClimbing then
				isClimbing = false
				humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
				if activeClimbTrack then
					activeClimbTrack:Stop(0)
					activeClimbTrack = nil
				end
				local animateScript = character:FindFirstChild("Animate")
				if animateScript then animateScript.Disabled = false end
			end
			local bv = rootPart:FindFirstChild("WallClimbVelocity")
			local bg = rootPart:FindFirstChild("WallClimbGyro")
			if bv then bv:Destroy() end
			if bg then bg:Destroy() end
		end
	else
		if isClimbing then
			isClimbing = false
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
			if activeClimbTrack then
				activeClimbTrack:Stop(0)
				activeClimbTrack = nil
			end
			local animateScript = character:FindFirstChild("Animate")
			if animateScript then animateScript.Disabled = false end
		end
		local bv = rootPart:FindFirstChild("WallClimbVelocity")
		local bg = rootPart:FindFirstChild("WallClimbGyro")
		if bv then bv:Destroy() end
		if bg then bg:Destroy() end
	end

	-- Fly
	if Fly_Enabled then
		local bv = rootPart:FindFirstChild("ClassicFlyVelocity")
		local bg = rootPart:FindFirstChild("ClassicFlyGyro")
		if not bv then
			bv = Instance.new("BodyVelocity")
			bv.Name = "ClassicFlyVelocity"
			bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
			bv.Parent = rootPart
			bg = Instance.new("BodyGyro")
			bg.Name = "ClassicFlyGyro"
			bg.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
			bg.P = 20000
			bg.Parent = rootPart
		end
		bg.CFrame = Camera.CFrame
		local moveDir = Vector3.zero
		if UserInputService:IsKeyDown(Enum.KeyCode.W) then moveDir = moveDir + Camera.CFrame.LookVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.S) then moveDir = moveDir - Camera.CFrame.LookVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.D) then moveDir = moveDir + Camera.CFrame.RightVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.A) then moveDir = moveDir - Camera.CFrame.RightVector end
		if IsEPressed then moveDir = moveDir + Vector3.new(0,1,0) end
		if IsQPressed then moveDir = moveDir - Vector3.new(0,1,0) end
		bv.Velocity = moveDir.Magnitude > 0 and moveDir.Unit * Fly_Speed or Vector3.zero
	else
		local bv = rootPart:FindFirstChild("ClassicFlyVelocity")
		local bg = rootPart:FindFirstChild("ClassicFlyGyro")
		if bv then bv:Destroy() end
		if bg then bg:Destroy() end
	end

	-- Freecam movement
	if Freecam_Enabled and FreecamPart then
		local speed = 60 * dt
		local dir = Vector3.zero
		if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir = dir + Camera.CFrame.LookVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir = dir - Camera.CFrame.LookVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir = dir + Camera.CFrame.RightVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir = dir - Camera.CFrame.RightVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.E) then dir = dir + Vector3.new(0,1,0) end
		if UserInputService:IsKeyDown(Enum.KeyCode.Q) then dir = dir - Vector3.new(0,1,0) end
		if dir.Magnitude > 0 then
			FreecamPart.CFrame = FreecamPart.CFrame + dir.Unit * speed
			Camera.CFrame = FreecamPart.CFrame
		end
	end
end)

ShowNotification("Minimal Utils", "v4.5 loaded — ESP auto track")
   Fluent:Notify({
            Title = "Loaded!",
            Content = "All In One V3 loaded",
            Duration = 3 -- Время в секундах, сколько висит сообщение
        })
    end
})
