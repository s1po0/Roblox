--!strict
-- Handles client-responsive movement gear mechanics:
-- 1. Solar Jet Boots: Mid-air Double Jump (works seamlessly on PC Space, Gamepad ButtonA, & Mobile Jump!)
-- 2. Starlight Glider Balloon: Smooth feather-fall terminal velocity cap when descending in mid-air
-- 3. Impulse Shock Core: Bound via ContextActionService (KeyCode.E / ButtonX + Mobile Touch Button)

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))

local CameraAndJuiceController = require(script.Parent:WaitForChild("CameraAndJuiceController"))
local VFXController = require(script.Parent:WaitForChild("VFXController"))

local MovementAbilityController = {}

local localPlayer = Players.LocalPlayer
local canDoubleJump = false
local usedDoubleJump = false
local lastGroundedClock = 0
local lastImpulseClock = 0

local function getEquippedGearId(): string
	local char = localPlayer.Character
	if char then
		local attr = char:GetAttribute("SolarisGearId")
		if type(attr) == "string" then
			return attr
		end
	end
	local pAttr = localPlayer:GetAttribute("EquippedGear")
	return if type(pAttr) == "string" then pAttr else "gear_none"
end

local function triggerImpulseWave()
	if GuiService.SelectedObject ~= nil then
		return
	end
	if getEquippedGearId() ~= "gear_push_glove" then
		return
	end
	local now = os.clock()
	if now - lastImpulseClock < 5.0 then
		return
	end
	lastImpulseClock = now
	Remotes.get().AbilityTriggerEvent:FireServer("ImpulseWave")
	CameraAndJuiceController.punchFOV(-4.5, 0.06, 0.25)
end

local function bindCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not humanoid or not root then
		return
	end

	canDoubleJump = false
	usedDoubleJump = false

	humanoid.StateChanged:Connect(function(_old, new)
		if new == Enum.HumanoidStateType.Landed or new == Enum.HumanoidStateType.Running then
			canDoubleJump = false
			usedDoubleJump = false
			lastGroundedClock = os.clock()
		elseif new == Enum.HumanoidStateType.Freefall or new == Enum.HumanoidStateType.Jumping then
			task.delay(0.14, function()
				if not usedDoubleJump and humanoid.FloorMaterial == Enum.Material.Air then
					canDoubleJump = true
				end
			end)
		end
	end)
end

function MovementAbilityController.refreshContextButtons()
	ContextActionService:UnbindAction("SolarisImpulseWave")
	if getEquippedGearId() == "gear_push_glove" then
		ContextActionService:BindAction(
			"SolarisImpulseWave",
			function(_name, inputState)
				if inputState == Enum.UserInputState.Begin then
					triggerImpulseWave()
				end
				return Enum.ContextActionResult.Pass
			end,
			true, -- Creates mobile touch button automatically!
			Enum.KeyCode.E,
			Enum.KeyCode.ButtonX
		)
		ContextActionService:SetTitle("SolarisImpulseWave", "PUSH")
		ContextActionService:SetPosition("SolarisImpulseWave", UDim2.new(0.72, 0, 0.42, 0))
	end
end

function MovementAbilityController.init()
	if localPlayer.Character then
		task.spawn(bindCharacter, localPlayer.Character)
	end
	localPlayer.CharacterAdded:Connect(bindCharacter)

	localPlayer:GetAttributeChangedSignal("EquippedGear"):Connect(function()
		MovementAbilityController.refreshContextButtons()
	end)

	-- Double-Jump listener (fires identically on PC Space, Mobile Touch Jump, and Console ButtonA!)
	UserInputService.JumpRequest:Connect(function()
		if GuiService.SelectedObject ~= nil then
			return
		end
		if getEquippedGearId() ~= "gear_double_jump" then
			return
		end
		if not canDoubleJump or usedDoubleJump or (os.clock() - lastGroundedClock) < 0.16 then
			return
		end

		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not hum or not root or hum.Health <= 0 or hum.FloorMaterial ~= Enum.Material.Air then
			return
		end

		usedDoubleJump = true
		canDoubleJump = false
		local vel = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(vel.X, 58, vel.Z)
		hum:ChangeState(Enum.HumanoidStateType.Jumping)

		VFXController.playDoubleJumpBurst(root.CFrame * CFrame.new(0, -2.5, 0))
		CameraAndJuiceController.punchFOV(6.5, 0.08, 0.28)
		Remotes.get().AbilityTriggerEvent:FireServer("DoubleJumpFX")
	end)

	-- Glider Balloon gentle fall cap
	RunService.Heartbeat:Connect(function()
		if getEquippedGearId() ~= "gear_sky_balloon" then
			return
		end
		local char = localPlayer.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if root and hum and hum.FloorMaterial == Enum.Material.Air then
			local vel = root.AssemblyLinearVelocity
			if vel.Y < -23 then
				root.AssemblyLinearVelocity = Vector3.new(vel.X, -23, vel.Z)
			end
		end
	end)

	MovementAbilityController.refreshContextButtons()
end

return MovementAbilityController
