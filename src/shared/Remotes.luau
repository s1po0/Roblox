--!strict
--[[
	Remotes.luau
	Shared RemoteEvent / RemoteFunction registry for Velvet Midnight Visual Novel.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "VelvetMidnightRemotes"

export type RemoteRegistry = {
	GetProfileFunc: RemoteFunction,
	SyncStateEvent: RemoteEvent,
	ClaimGiftFunc: RemoteFunction,
}

local cached: RemoteRegistry? = nil

local function ensureRemoteFunction(parent: Instance, name: string): RemoteFunction
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("RemoteFunction") then
		return existing
	end
	if RunService:IsServer() then
		local rf = Instance.new("RemoteFunction")
		rf.Name = name
		rf.Parent = parent
		return rf
	end
	return parent:WaitForChild(name, 15) :: RemoteFunction
end

local function ensureRemoteEvent(parent: Instance, name: string): RemoteEvent
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("RemoteEvent") then
		return existing
	end
	if RunService:IsServer() then
		local re = Instance.new("RemoteEvent")
		re.Name = name
		re.Parent = parent
		return re
	end
	return parent:WaitForChild(name, 15) :: RemoteEvent
end

local Remotes = {}

function Remotes.get(): RemoteRegistry
	if cached then
		return cached
	end
	local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if not folder then
		if RunService:IsServer() then
			local created = Instance.new("Folder")
			created.Name = FOLDER_NAME
			created.Parent = ReplicatedStorage
			folder = created
		else
			folder = ReplicatedStorage:WaitForChild(FOLDER_NAME, 15)
		end
	end
	assert(folder ~= nil, "VelvetMidnightRemotes folder missing")

	local reg: RemoteRegistry = {
		GetProfileFunc = ensureRemoteFunction(folder, "GetProfileFunc"),
		SyncStateEvent = ensureRemoteEvent(folder, "SyncStateEvent"),
		ClaimGiftFunc = ensureRemoteFunction(folder, "ClaimGiftFunc"),
	}
	cached = reg
	return reg
end

return Remotes
