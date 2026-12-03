--!strict
-- Centralized typed network channels + per-player sliding-window rate limiter.
-- Presentation bursts travel over UnreliableRemoteEvent (VFXEvent) so gameplay traffic never stalls.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = {}

local FOLDER_NAME = "SolarisRemotes"

export type RemoteNames = {
	VFXEvent: UnreliableRemoteEvent,
	RoundStateEvent: RemoteEvent,
	PlayerDataEvent: RemoteEvent,
	ShopActionFunction: RemoteFunction,
	VoteMapEvent: RemoteEvent,
	JoinRoundEvent: RemoteEvent,
	AbilityTriggerEvent: RemoteEvent,
	ToastNotifyEvent: RemoteEvent,
	BotChatBubbleEvent: RemoteEvent,
	LanguageEvent: RemoteEvent,
	HoneypotAdminEvent: RemoteEvent, -- Security trap per roblox-security: never fired by legit client!
}

local cached: RemoteNames? = nil

local function getOrCreate<T>(parent: Instance, className: string, name: string): any
	local existing = parent:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return existing
	end
	if RunService:IsServer() then
		if existing then
			existing:Destroy()
		end
		local created = Instance.new(className)
		created.Name = name
		created.Parent = parent
		return created
	else
		return parent:WaitForChild(name)
	end
end

function Remotes.get(): RemoteNames
	if cached then
		return cached
	end

	local folder: Instance
	if RunService:IsServer() then
		local found = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if not found then
			found = Instance.new("Folder")
			found.Name = FOLDER_NAME
			found.Parent = ReplicatedStorage
		end
		folder = found
	else
		folder = ReplicatedStorage:WaitForChild(FOLDER_NAME)
	end

	local bundle: RemoteNames = {
		VFXEvent = getOrCreate(folder, "UnreliableRemoteEvent", "VFXEvent"),
		RoundStateEvent = getOrCreate(folder, "RemoteEvent", "RoundStateEvent"),
		PlayerDataEvent = getOrCreate(folder, "RemoteEvent", "PlayerDataEvent"),
		ShopActionFunction = getOrCreate(folder, "RemoteFunction", "ShopActionFunction"),
		VoteMapEvent = getOrCreate(folder, "RemoteEvent", "VoteMapEvent"),
		JoinRoundEvent = getOrCreate(folder, "RemoteEvent", "JoinRoundEvent"),
		AbilityTriggerEvent = getOrCreate(folder, "RemoteEvent", "AbilityTriggerEvent"),
		ToastNotifyEvent = getOrCreate(folder, "RemoteEvent", "ToastNotifyEvent"),
		BotChatBubbleEvent = getOrCreate(folder, "RemoteEvent", "BotChatBubbleEvent"),
		LanguageEvent = getOrCreate(folder, "RemoteEvent", "LanguageEvent"),
		HoneypotAdminEvent = getOrCreate(folder, "RemoteEvent", "HoneypotAdminEvent"),
	}

	cached = bundle
	return bundle
end

-- Per-player server rate limiter helper
local buckets: { [string]: { Count: number, ResetAt: number } } = {}

function Remotes.allowAction(userId: number, actionKey: string, maxCalls: number, windowSec: number): boolean
	local key = `{userId}:{actionKey}`
	local now = os.clock()
	local entry = buckets[key]
	if not entry or now >= entry.ResetAt then
		buckets[key] = {
			Count = 1,
			ResetAt = now + windowSec,
		}
		return true
	end
	if entry.Count >= maxCalls then
		return false
	end
	entry.Count += 1
	return true
end

function Remotes.clearPlayerBuckets(userId: number)
	local prefix = `{userId}:`
	for k in pairs(buckets) do
		if string.sub(k, 1, #prefix) == prefix then
			buckets[k] = nil
		end
	end
end

return Remotes
