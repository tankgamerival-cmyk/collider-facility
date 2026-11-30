-- FacilityMeshController | imported ColliderFacility control prototype.
-- Server owns state, prompts, the lid tween, and every animated Model:PivotTo.
-- This deliberately does not create pickups or run the legacy blood-bag system.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ROOT_NAME = "ColliderFacility"
local root = Workspace:WaitForChild(ROOT_NAME, 30)
if not root or not root:IsA("Model") then
	warn(("FacilityMeshController: Workspace.%s must be a Model; controller stopped."):format(ROOT_NAME))
	return
end
if root:GetAttribute("FacilityMeshControllerBound") == true then
	warn("FacilityMeshController: another controller already bound to ColliderFacility; leaving it alone.")
	return
end
root:SetAttribute("FacilityMeshControllerBound", true)

local function finiteNumber(value, fallback)
	if typeof(value) == "number" and value == value and math.abs(value) < math.huge then
		return value
	end
	return fallback
end

local function getVectorAttribute(instance, name)
	local value = instance:GetAttribute(name)
	if typeof(value) == "Vector3" then
		return value
	end
	return nil
end

local function findUniqueModel(name, within)
	local matches = {}
	for _, item in ipairs(within:GetDescendants()) do
		if item:IsA("Model") and item.Name == name then
			table.insert(matches, item)
		end
	end
	if #matches > 1 then
		warn(("FacilityMeshController: found %d Models named %s; that target will not animate."):format(#matches, name))
		return nil
	end
	return matches[1]
end

local function findNamedPart(model, requestedName, candidateNames)
	local names = {}
	if type(requestedName) == "string" and requestedName ~= "" then
		table.insert(names, requestedName)
	end
	for _, candidate in ipairs(candidateNames) do
		if candidate ~= requestedName then
			table.insert(names, candidate)
		end
	end
	for _, name in ipairs(names) do
		local found = nil
		local count = 0
		for _, item in ipairs(model:GetDescendants()) do
			if item:IsA("BasePart") and item.Name == name then
				found = item
				count += 1
			end
		end
		if count == 1 then
			return found
		elseif count > 1 then
			warn(("FacilityMeshController: %s has %d pivot parts named %s; using its Model pivot instead."):format(model:GetFullName(), count, name))
			return nil
		end
	end
	return nil
end

local AXIS_VECTOR = {
	X = Vector3.new(1, 0, 0),
	Y = Vector3.new(0, 1, 0),
	Z = Vector3.new(0, 0, 1),
}

local PIVOT_NAMES = {
	RingRotor = {"RingPivot", "MotionPivot"},
	GrinderRotor = {"GrinderPivot", "MotionPivot"},
	GrinderRotorA = {"GrinderPivotA", "LeftGrinderPivot", "MotionPivot"},
	GrinderRotorB = {"GrinderPivotB", "RightGrinderPivot", "MotionPivot"},
	LeftMotorRotor = {"LeftMotorPivot", "MotorPivot", "MotionPivot"},
	RightMotorRotor = {"RightMotorPivot", "MotorPivot", "MotionPivot"},
	GrinderLid = {"LidHingePivot", "HingePivot", "MotionPivot"},
}

local DEFAULT_AXES = {
	RingRotor = "Y",
	GrinderRotor = "Y",
	GrinderRotorA = "Z",
	GrinderRotorB = "Z",
	LeftMotorRotor = "X",
	RightMotorRotor = "X",
	GrinderLid = "X",
}

local function prepareAnimatedModel(model)
	local partCount = 0
	local preserveCollision = model:GetAttribute("EnableAnimatedCollisions") == true
	for _, item in ipairs(model:GetDescendants()) do
		if item:IsA("BasePart") then
			partCount += 1
			item.Anchored = true
			item.CanTouch = false
			item.CanQuery = false
			if not preserveCollision then
				item.CanCollide = false
			end
		end
	end
	if partCount == 0 then
		warn(("FacilityMeshController: %s contains no BaseParts; skipping it."):format(model:GetFullName()))
		return nil
	end

	local baseModelPivot = model:GetPivot()
	local pivotPart = findNamedPart(model, model:GetAttribute("PivotPartName"), PIVOT_NAMES[model.Name] or {"MotionPivot"})
	local pivotFrame
	local explicitPivot = model:GetAttribute("PivotCFrame")
	local explicitPosition = getVectorAttribute(model, "PivotPosition")
	if typeof(explicitPivot) == "CFrame" then
		pivotFrame = explicitPivot
	elseif explicitPosition then
		pivotFrame = CFrame.new(explicitPosition) * baseModelPivot.Rotation
	elseif pivotPart then
		pivotFrame = pivotPart.CFrame
	else
		pivotFrame = baseModelPivot
		warn(("FacilityMeshController: %s has no named pivot; falling back to its imported Model pivot. Add a correctly placed pivot for accurate motion."):format(model:GetFullName()))
	end

	local axisName = model:GetAttribute("MotionAxis")
	if type(axisName) ~= "string" or not AXIS_VECTOR[axisName] then
		axisName = DEFAULT_AXES[model.Name] or "Y"
	end
	local axisLocal = AXIS_VECTOR[axisName]
	local sign = finiteNumber(model:GetAttribute("MotionSign"), 1) < 0 and -1 or 1
	local state = {
		model = model,
		basePivot = baseModelPivot,
		pivotFrame = pivotFrame,
		pivotToModel = pivotFrame:ToObjectSpace(baseModelPivot),
		axisLocal = axisLocal,
		sign = sign,
		angle = 0,
		rpm = 0,
		kind = model.Name,
	}
	return state
end

local function setModelAngle(state, angle)
	if not state.model.Parent then
		return
	end
	local rotation = CFrame.fromAxisAngle(state.axisLocal, angle * state.sign)
	local targetPivot = state.pivotFrame * rotation * state.pivotToModel
	state.model:PivotTo(targetPivot)
end

local rotorStates = {}
local function addRotor(name)
	local model = findUniqueModel(name, root)
	if model then
		local state = prepareAnimatedModel(model)
		if state then
			state.kind = name
			table.insert(rotorStates, state)
		end
	end
end

addRotor("RingRotor")

-- V4 source geometry has two separate grinder shafts. If present, animate those
-- independently; otherwise use the single conventional GrinderRotor model.
local grinderContainer = findUniqueModel("GrinderRotor", root)
local grinderStates = {}
if grinderContainer then
	local shaftA = findUniqueModel("GrinderRotorA", grinderContainer)
	local shaftB = findUniqueModel("GrinderRotorB", grinderContainer)
	if shaftA or shaftB then
		-- Do not iterate {shaftA, shaftB}: ipairs stops at the first nil, so a
		-- missing A shaft would silently prevent an existing B shaft from binding.
		local shafts = {}
		if shaftA then table.insert(shafts, shaftA) end
		if shaftB then table.insert(shafts, shaftB) end
		for _, model in ipairs(shafts) do
			local state = prepareAnimatedModel(model)
			if state then
				state.kind = model.Name
				table.insert(rotorStates, state)
				table.insert(grinderStates, state)
			end
		end
	else
		local state = prepareAnimatedModel(grinderContainer)
		if state then
			state.kind = "GrinderRotor"
			table.insert(rotorStates, state)
			table.insert(grinderStates, state)
		end
	end
elseif findUniqueModel("GrinderRotorA", root) or findUniqueModel("GrinderRotorB", root) then
	warn("FacilityMeshController: GrinderRotorA/B must be nested inside a unique GrinderRotor container Model.")
end

addRotor("LeftMotorRotor")
addRotor("RightMotorRotor")

local lidModel = findUniqueModel("GrinderLid", root)
local lidState = lidModel and prepareAnimatedModel(lidModel) or nil
if lidState then
	lidState.kind = "GrinderLid"
end

local runtimeFolder = Instance.new("Folder")
runtimeFolder.Name = "FacilityMeshControllerRuntime"
runtimeFolder.Parent = root

local function makePromptAnchor(name, position, promptName, actionText, objectText, holdDuration)
	local anchor = Instance.new("Part")
	anchor.Name = name
	anchor.Size = Vector3.new(0.5, 0.5, 0.5)
	anchor.CFrame = CFrame.new(position)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.CanQuery = false
	anchor.Parent = runtimeFolder
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = promptName
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.MaxActivationDistance = 12
	prompt.HoldDuration = holdDuration or 0.45
	prompt.RequiresLineOfSight = false
	prompt.Parent = anchor
	return anchor, prompt
end

local controlPosition = getVectorAttribute(root, "ControlStationPosition") or (root:GetPivot().Position + Vector3.new(0, 3, 0))
local colliderAnchor, colliderPrompt = makePromptAnchor("ColliderControlPromptAnchor", controlPosition, "ColliderControl", "Start collider", "Accelerator controls", 0.55)
local grinderPosition = getVectorAttribute(root, "GrinderControlPosition") or (controlPosition + Vector3.new(4, 0, 0))
local grinderAnchor, grinderPrompt
if #grinderStates > 0 then
	grinderAnchor, grinderPrompt = makePromptAnchor("GrinderControlPromptAnchor", grinderPosition, "GrinderControl", "Start grinder", "Grinder controls", 0.55)
end

local lidAnchor, lidPrompt
local lidTweenValue, lidTween, lidTweenToken
local lidTargetOpen = false
local lidAngle = 0
if lidState then
	local lidPosition = getVectorAttribute(root, "LidControlPosition") or (lidState.pivotFrame.Position + Vector3.new(0, 2, 0))
	lidAnchor, lidPrompt = makePromptAnchor("LidControlPromptAnchor", lidPosition, "GrinderLidControl", "Open lid", "Grinder lid", 0.45)
	lidTweenValue = Instance.new("NumberValue")
	lidTweenValue.Name = "LidTweenValue"
	lidTweenValue.Value = 0
	lidTweenValue.Changed:Connect(function(value)
		lidAngle = value
		setModelAngle(lidState, value)
	end)
else
	warn("FacilityMeshController: GrinderLid Model not found; no lid prompt will be created. Grinder start is safety-locked unless AllowGrinderWithoutLid=true on ColliderFacility.")
end

local function isValidPromptPlayer(player, anchor, maxDistance)
	if not player or not player:IsDescendantOf(Players) then
		return false
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	return humanoid ~= nil and humanoid.Health > 0 and hrp ~= nil and hrp:IsA("BasePart")
		and (hrp.Position - anchor.Position).Magnitude <= maxDistance
end

local function refreshPromptText()
	local running = root:GetAttribute("Running") == true
	local needsCharge = root:GetAttribute("RequireFullPower") == true
		and finiteNumber(root:GetAttribute("Power"), 0) < 100
	colliderPrompt.ActionText = running and "Stop collider" or (needsCharge and "Charge to 100%" or "Start collider")
	if grinderPrompt then
		if #grinderStates == 0 then
			grinderPrompt.ActionText = "No grinder rotor"
		elseif not lidState and root:GetAttribute("AllowGrinderWithoutLid") ~= true then
			grinderPrompt.ActionText = "Add GrinderLid model"
		elseif root:GetAttribute("Grinding") == true then
			grinderPrompt.ActionText = "Stop grinder"
		else
			grinderPrompt.ActionText = "Start grinder"
		end
	end
	if lidPrompt then
		if root:GetAttribute("LidMoving") == true then
			lidPrompt.ActionText = lidTargetOpen and "Opening lid..." or "Closing lid..."
		else
			lidPrompt.ActionText = lidTargetOpen and "Close lid" or "Open lid"
		end
	end
end

root:GetAttributeChangedSignal("Power"):Connect(refreshPromptText)
root:GetAttributeChangedSignal("RequireFullPower"):Connect(refreshPromptText)

-- Fail safe on server startup: imported meshes always start stopped and closed.
root:SetAttribute("Running", false)
root:SetAttribute("Grinding", false)
root:SetAttribute("LidOpen", false)
root:SetAttribute("LidMoving", false)
root:SetAttribute("RPM", 0)
if root:GetAttribute("MaxRPM") == nil then root:SetAttribute("MaxRPM", 99999) end
if root:GetAttribute("RPMRampSeconds") == nil then root:SetAttribute("RPMRampSeconds", 45) end

colliderPrompt.Triggered:Connect(function(player)
	if not isValidPromptPlayer(player, colliderAnchor, 16) then return end
	local running = root:GetAttribute("Running") == true
	if not running and root:GetAttribute("RequireFullPower") == true
		and finiteNumber(root:GetAttribute("Power"), 0) < 100 then
		refreshPromptText()
		return
	end
	root:SetAttribute("Running", not running)
	refreshPromptText()
end)

if grinderPrompt then
	grinderPrompt.Triggered:Connect(function(player)
		if not isValidPromptPlayer(player, grinderAnchor, 16) then return end
		if #grinderStates == 0 then return end
		if not lidState and root:GetAttribute("AllowGrinderWithoutLid") ~= true then
			refreshPromptText()
			return
		end
		if root:GetAttribute("LidMoving") == true or lidTargetOpen then return end
		root:SetAttribute("Grinding", root:GetAttribute("Grinding") ~= true)
		refreshPromptText()
	end)
end

local function tweenLid(open)
	if not lidState or not lidTweenValue then return end
	lidTargetOpen = open
	lidTweenToken = (lidTweenToken or 0) + 1
	local token = lidTweenToken
	if lidTween then
		lidTween:Cancel()
		lidTween = nil
	end
	if open and root:GetAttribute("Grinding") == true then
		lidTargetOpen = false
		refreshPromptText()
		return
	end
	local angleDegrees = finiteNumber(lidModel:GetAttribute("OpenAngleDegrees"), -96)
	angleDegrees = math.clamp(angleDegrees, -120, 120)
	local targetAngle = open and math.rad(angleDegrees) or 0
	local duration = math.clamp(finiteNumber(lidModel:GetAttribute("LidTweenSeconds"), 1.4), 0.25, 5)
	root:SetAttribute("LidMoving", true)
	refreshPromptText()
	local tweenInfo = TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	lidTween = TweenService:Create(lidTweenValue, tweenInfo, {Value = targetAngle})
	lidTween.Completed:Connect(function(playbackState)
		if token ~= lidTweenToken or playbackState ~= Enum.PlaybackState.Completed then return end
		lidTween = nil
		lidTargetOpen = open
		root:SetAttribute("LidOpen", open)
		root:SetAttribute("LidMoving", false)
		refreshPromptText()
	end)
	lidTween:Play()
end

if lidPrompt then
	lidPrompt.Triggered:Connect(function(player)
		if not isValidPromptPlayer(player, lidAnchor, 16) then return end
		if not lidTargetOpen and root:GetAttribute("Grinding") == true then return end
		tweenLid(not lidTargetOpen)
	end)
end

local VISUAL_RPM_DEFAULTS = {
	RingRotor = 2.5,
	GrinderRotor = 16,
	GrinderRotorA = 16,
	GrinderRotorB = 16,
	LeftMotorRotor = 45,
	RightMotorRotor = 45,
}
local function getTargetRPM(state)
	local specificName = state.kind .. "VisualRPM"
	local value = state.model:GetAttribute("VisualRPM")
	if value == nil then value = root:GetAttribute(specificName) end
	local fallback = VISUAL_RPM_DEFAULTS[state.kind] or 12
	return math.clamp(finiteNumber(value, fallback), 0, 120)
end

local machineRPM = 0
local attrClock = 0
local heartbeatConnection
heartbeatConnection = RunService.Heartbeat:Connect(function(dt)
	if not root.Parent then
		if heartbeatConnection then heartbeatConnection:Disconnect() end
		return
	end
	dt = math.clamp(dt, 0, 0.1)
	local colliderRunning = root:GetAttribute("Running") == true
	local grinderRunning = root:GetAttribute("Grinding") == true and root:GetAttribute("LidMoving") ~= true and not lidTargetOpen
	local maxRPM = math.clamp(finiteNumber(root:GetAttribute("MaxRPM"), 99999), 0, 99999)
	local rampSeconds = math.clamp(finiteNumber(root:GetAttribute("RPMRampSeconds"), 45), 1, 600)
	local rpmStep = maxRPM / rampSeconds * dt
	if colliderRunning then
		machineRPM = math.min(maxRPM, machineRPM + rpmStep)
	else
		machineRPM = math.max(0, machineRPM - rpmStep)
	end

	for _, state in ipairs(rotorStates) do
		local active = (state.kind == "GrinderRotor" or state.kind == "GrinderRotorA" or state.kind == "GrinderRotorB") and grinderRunning or (state.kind ~= "GrinderRotor" and state.kind ~= "GrinderRotorA" and state.kind ~= "GrinderRotorB" and colliderRunning)
		local targetRPM = active and getTargetRPM(state) or 0
		local ramp = active and 18 or 26
		state.rpm += math.clamp(targetRPM - state.rpm, -ramp * dt, ramp * dt)
		state.angle = (state.angle + state.rpm * (2 * math.pi / 60) * dt) % (2 * math.pi)
		-- Do not issue a networked PivotTo every frame while a rotor is stopped.
		if state.rpm > 0.001 or targetRPM > 0 then
			setModelAngle(state, state.angle)
		end
	end

	attrClock += dt
	if attrClock >= 0.2 then
		attrClock = 0
		root:SetAttribute("RPM", math.floor(machineRPM + 0.5))
	end
end)

refreshPromptText()
print("FacilityMeshController bound to Workspace.ColliderFacility; server controls and motion are active.")
