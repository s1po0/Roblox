--!strict
-- Client Bootstrap for Solaris Surge: Lava & Chaos Survival.

local CameraAndJuiceController = require(script:WaitForChild("CameraAndJuiceController"))
local VFXController = require(script:WaitForChild("VFXController"))
local MovementAbilityController = require(script:WaitForChild("MovementAbilityController"))
local HUDController = require(script:WaitForChild("HUDController"))

CameraAndJuiceController.init()
VFXController.init()
MovementAbilityController.init()
HUDController.init()

print("[SolarisSurge] Client initialized — VFX, Camera Shake, Movement Gears & HUD online.")
