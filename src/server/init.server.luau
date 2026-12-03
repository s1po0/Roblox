--!strict
-- Authoritative Server Bootstrap for Solaris Surge: Lava & Chaos Survival.
-- Note: Workspace.FallenPartsDestroyHeight has PluginOrOpenCloud write capability in Roblox Engine,
-- so it is serialized in default.project.json and NEVER written from a runtime Script.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

-- Safely apply runtime-writable movement & orientation defaults
pcall(function()
	workspace.Gravity = 196.2
end)
pcall(function()
	StarterPlayer.CharacterUseJumpPower = true
	StarterPlayer.CharacterJumpPower = 52
	StarterPlayer.CharacterWalkSpeed = 16
	StarterPlayer.CameraMaxZoomDistance = 60
	StarterPlayer.CameraMinZoomDistance = 0.5
end)
pcall(function()
	StarterGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
end)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))

-- 1. Create network channels FIRST before any service or client connects
Remotes.get()

local function safeInit(label: string, fn: () -> ())
	local ok, err = xpcall(fn, function(e)
		return `{e}\n{debug.traceback()}`
	end)
	if not ok then
		warn(`[SolarisSurge] {label} init error: {err}`)
	end
end

local LightingSetup = require(script:WaitForChild("LightingSetup"))
local DataService = require(script:WaitForChild("DataService"))
local LobbyBuilderService = require(script:WaitForChild("LobbyBuilderService"))
local ShopAndCosmeticsService = require(script:WaitForChild("ShopAndCosmeticsService"))
local ChaosService = require(script:WaitForChild("ChaosService"))
local BotDirectorService = require(script:WaitForChild("BotDirectorService"))
local RoundManagerService = require(script:WaitForChild("RoundManagerService"))

-- 2. Build Lighting & Sky Lobby immediately so spawns and visuals are live on tick 0
safeInit("LightingSetup", LightingSetup.init)
safeInit("LobbyBuilderService", LobbyBuilderService.init)
safeInit("DataService", DataService.init)
safeInit("ShopAndCosmeticsService", ShopAndCosmeticsService.init)
safeInit("ChaosService", ChaosService.init)
safeInit("BotDirectorService", BotDirectorService.init)
safeInit("RoundManagerService", RoundManagerService.init)

-- 3. Ensure any player whose character loaded on the very first server tick stands safely on the Sky Plaza
local function rescueCharacterToLobbyIfVoid(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = character:FindFirstChildOfClass("Humanoid")
	if root and hum and hum.Health > 0 then
		-- If character spawned near origin void (0, 0, 0) while no arena exists or fell below -25, rescue to Sky Lobby
		local arenaExists = workspace:FindFirstChild("SolarisActiveArena") ~= nil
		if root.Position.Y < -25 or (not arenaExists and root.Position.Y < 80 and root.Position.Z > -140) then
			ShopAndCosmeticsService.teleportCharacterSafely(character, LobbyBuilderService.getRandomSpawnCFrame())
		end
	end
end

for _, plr in ipairs(Players:GetPlayers()) do
	if plr.Character then
		rescueCharacterToLobbyIfVoid(plr.Character)
	end
	plr.CharacterAdded:Connect(function(char)
		task.defer(function()
			char:WaitForChild("HumanoidRootPart", 5)
			rescueCharacterToLobbyIfVoid(char)
		end)
	end)
end

Players.PlayerAdded:Connect(function(plr)
	plr.CharacterAdded:Connect(function(char)
		task.defer(function()
			char:WaitForChild("HumanoidRootPart", 5)
			rescueCharacterToLobbyIfVoid(char)
		end)
	end)
end)

-- Continuous void-safety net every 0.35s so nobody ever falls into empty sky
local rescueAccum = 0
RunService.Heartbeat:Connect(function(dt)
	rescueAccum += dt
	if rescueAccum < 0.35 then
		return
	end
	rescueAccum = 0
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character then
			rescueCharacterToLobbyIfVoid(plr.Character)
		end
	end
end)

print("[SolarisSurge] Server initialized — Sky Lobby, VFX Remotes, Smart Agents & Round Loop online.")
