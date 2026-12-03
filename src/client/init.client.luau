--!strict
-- Fault-isolated Client Bootstrap for Solaris Surge: Lava & Chaos Survival.

local CameraAndJuiceController = require(script:WaitForChild("CameraAndJuiceController"))
local HUDController = require(script:WaitForChild("HUDController"))
local MovementAbilityController = require(script:WaitForChild("MovementAbilityController"))
local VFXController = require(script:WaitForChild("VFXController"))

local function launchController(name: string, fn: () -> ())
	task.spawn(function()
		local ok, err = xpcall(fn, function(e)
			return `{e}\n{debug.traceback()}`
		end)
		if not ok then
			warn(`[SolarisSurgeClient] {name} error: {err}`)
		end
	end)
end

launchController("CameraAndJuiceController", CameraAndJuiceController.init)
launchController("HUDController", HUDController.init)
launchController("MovementAbilityController", MovementAbilityController.init)
launchController("VFXController", VFXController.init)

print("[SolarisSurge] Client initialized — HUD, VFX, Camera Shake & Movement Gears online.")
