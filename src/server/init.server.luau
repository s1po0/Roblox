--!strict
-- Authoritative Server Bootstrap for Solaris Surge: Lava & Chaos Survival.
-- Initializes Core World settings, Remotes, Lighting, Persistence, Sky Lobby, Cosmetics, Smart Agents & Round Loop.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

-- Authoritative world & character movement baselines
workspace.FallenPartsDestroyHeight = -350
workspace.Gravity = 196.2
StarterPlayer.CharacterUseJumpPower = true
StarterPlayer.CharacterJumpPower = 52
StarterPlayer.CharacterWalkSpeed = 16
StarterPlayer.CameraMaxZoomDistance = 60
StarterPlayer.CameraMinZoomDistance = 0.5
StarterGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
StarterGui.ResetPlayerGuiOnSpawn = false

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))

-- Ensure network channels exist before any service or client connects
Remotes.get()

local LightingSetup = require(script:WaitForChild("LightingSetup"))
local DataService = require(script:WaitForChild("DataService"))
local LobbyBuilderService = require(script:WaitForChild("LobbyBuilderService"))
local ShopAndCosmeticsService = require(script:WaitForChild("ShopAndCosmeticsService"))
local ChaosService = require(script:WaitForChild("ChaosService"))
local BotDirectorService = require(script:WaitForChild("BotDirectorService"))
local RoundManagerService = require(script:WaitForChild("RoundManagerService"))

LightingSetup.init()
DataService.init()
LobbyBuilderService.init()
ShopAndCosmeticsService.init()
ChaosService.init()
BotDirectorService.init()
RoundManagerService.init()

-- Safety catch: ensure any player whose character spawned on the very first server tick lands on the Sky Lobby
for _, plr in ipairs(Players:GetPlayers()) do
	if plr.Character then
		ShopAndCosmeticsService.teleportCharacterSafely(plr.Character, LobbyBuilderService.getRandomSpawnCFrame())
	end
end

print("[SolarisSurge] Server initialized — Arena, VFX Remotes, Smart Agents & Persistence ready.")
