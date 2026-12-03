--!strict
--[[
	SaveProfileService.luau
	Persists player Romance Visual Novel progress, Passion/Affection per character,
	Diamonds, Language, and Unlocked Romantic Endings via DataStoreService.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PureVNLogic = require(Shared:WaitForChild("PureVNLogic"))
local Remotes = require(Shared:WaitForChild("Remotes"))

type SaveProfile = PureVNLogic.SaveProfile

local SaveProfileService = {}

local profiles: { [Player]: SaveProfile } = {}
local store: DataStore? = nil

pcall(function()
	store = DataStoreService:GetDataStore("VelvetMidnight_Profile_v1")
end)

local function loadForPlayer(player: Player): SaveProfile
	local loaded: any = nil
	if store and player.UserId > 0 then
		local ok, data = pcall(function()
			return (store :: DataStore):GetAsync("u_" .. tostring(player.UserId))
		end)
		if ok then
			loaded = data
		end
	end
	local clean = PureVNLogic.sanitizeProfile(loaded)
	profiles[player] = clean
	return clean
end

local function saveForPlayer(player: Player)
	local prof = profiles[player]
	if not prof or not store or player.UserId <= 0 then
		return
	end
	pcall(function()
		(store :: DataStore):SetAsync("u_" .. tostring(player.UserId), prof)
	end)
end

function SaveProfileService.init()
	local remotes = Remotes.get()

	remotes.GetProfileFunc.OnServerInvoke = function(player: Player): SaveProfile
		local existing = profiles[player]
		if existing then
			return existing
		end
		return loadForPlayer(player)
	end

	remotes.SyncStateEvent.OnServerEvent:Connect(function(player: Player, incoming: any)
		local current = profiles[player] or loadForPlayer(player)
		if type(incoming) ~= "table" then
			return
		end
		-- Merge incoming progress cleanly while preventing negative/NaN tampering
		local merged = PureVNLogic.sanitizeProfile(incoming)
		-- Cap single-sync diamond jump to generous legitimate story rewards (+250 buffer)
		if merged.Diamonds > current.Diamonds + 250 then
			merged.Diamonds = current.Diamonds + 250
		end
		merged.LastGiftClaimTime = current.LastGiftClaimTime
		profiles[player] = merged
	end)

	remotes.ClaimGiftFunc.OnServerInvoke = function(player: Player)
		local current = profiles[player] or loadForPlayer(player)
		local now = os.time()
		local canClaim, waitSecs = PureVNLogic.canClaimLoveGift(current.LastGiftClaimTime, now)
		if canClaim then
			current.LastGiftClaimTime = now
			current.Diamonds += 75
			return {
				Success = true,
				Diamonds = current.Diamonds,
				Reward = 75,
				SecondsRemaining = 180,
			}
		end
		return {
			Success = false,
			Diamonds = current.Diamonds,
			Reward = 0,
			SecondsRemaining = waitSecs,
		}
	end

	for _, plr in ipairs(Players:GetPlayers()) do
		task.spawn(loadForPlayer, plr)
	end
	Players.PlayerAdded:Connect(function(plr)
		loadForPlayer(plr)
	end)
	Players.PlayerRemoving:Connect(function(plr)
		saveForPlayer(plr)
		profiles[plr] = nil
	end)

	game:BindToClose(function()
		for _, plr in ipairs(Players:GetPlayers()) do
			saveForPlayer(plr)
		end
	end)
end

return SaveProfileService
