#!/usr/bin/env node
/**
 * Compiles every .luau script in src/ using the real Luau VM (@luau-rs/luau)
 * and runs deterministic unit tests against src/shared/PureLogic.luau.
 */
import fs from "node:fs";
import path from "node:path";
import { pathToFileURL } from "node:url";

const rootDir = process.cwd();
const luauPkgUrl = fs.existsSync(
  "/tmp/luau-validator/node_modules/@luau-rs/luau/dist/direct-api.js"
)
  ? pathToFileURL(
      "/tmp/luau-validator/node_modules/@luau-rs/luau/dist/direct-api.js"
    ).href
  : "@luau-rs/luau";

const { Lua } = await import(luauPkgUrl);

function walkLuauFiles(dir) {
  const results = [];
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      results.push(...walkLuauFiles(full));
    } else if (entry.isFile() && entry.name.endsWith(".luau")) {
      results.push(full);
    }
  }
  return results.sort();
}

async function main() {
  const vm = await Lua.create();
  vm.loadLibraries();

  const srcDir = path.join(rootDir, "src");
  const files = walkLuauFiles(srcDir);
  if (files.length === 0) {
    throw new Error("No .luau files found in src/");
  }

  console.log(`[verify_luau] Compiling ${files.length} Luau modules...`);
  let failures = 0;
  for (const file of files) {
    const rel = path.relative(rootDir, file);
    const source = fs.readFileSync(file, "utf8");
    try {
      const bytecode = vm.compile(source);
      if (!bytecode || bytecode.length === 0) {
        throw new Error("Empty bytecode output");
      }
      console.log(`  OK  ${rel} (${bytecode.length} bytes bytecode)`);
    } catch (err) {
      failures += 1;
      console.error(`  ERR ${rel}: ${err.message || err}`);
    }
  }

  if (failures > 0) {
    process.exit(1);
  }

  // Execute unit test suite on PureLogic.luau directly inside Luau VM
  const pureLogicSource = fs.readFileSync(
    path.join(rootDir, "src/shared/PureLogic.luau"),
    "utf8"
  );
  // Strip trailing `return PureLogic` so we can append assertions in the same chunk
  const testableChunk =
    pureLogicSource.replace(/return\s+PureLogic\s*$/, "") +
    `
-- Unit Tests for PureLogic
assert(math.abs(PureLogic.lerp(10, 20, 0.5) - 15) < 1e-6, "lerp failed")
assert(PureLogic.xpRequiredForLevel(1) == 100, "Lv1 XP should be 100")

local lv1, rem1, need1 = PureLogic.computeLevelFromTotalXP(0)
local rank1 = PureLogic.getRankForLevel(lv1)
assert(lv1 == 1 and rem1 == 0 and need1 == 100 and rank1.TitleEN == "Solar Rookie", "0 XP should be Level 1 Solar Rookie")

local lvHigh = PureLogic.computeLevelFromTotalXP(25000)
assert(lvHigh >= 12, "25k XP should reach high level")

local day1 = PureLogic.computeDailyStreakState(0, 100000, 0)
assert(day1.CanClaim == true and day1.NextStreak == 1, "First claim should be streak 1")

local sameDay = PureLogic.computeDailyStreakState(100000, 105000, 1)
assert(sameDay.CanClaim == false and sameDay.SecondsRemaining > 0, "Cooldown should block early claim")

local nextDay = PureLogic.computeDailyStreakState(100000, 100000 + 80000, 1)
assert(nextDay.CanClaim == true and nextDay.NextStreak == 2, "Next day should advance streak to 2")

local expired = PureLogic.computeDailyStreakState(100000, 100000 + 200000, 5)
assert(expired.CanClaim == true and expired.NextStreak == 1, "Expired window should reset streak to 1")

local pick = PureLogic.pickWeighted({
	{ Id = "a", Weight = 10 },
	{ Id = "b", Weight = 20 },
	{ Id = "c", Weight = 70 },
}, 0.15)
assert(pick == "b", "Weighted roll 0.15 of 100 should hit bucket b")

local reward = PureLogic.computeSurvivalReward(true, 100, 3, true, 1.5)
assert(reward.Coins >= 400 and reward.XP >= 180, "Survival reward calculation mismatch")

assert(PureLogic.computeTargetBotCount(1, 9, 8) == 8, "1 human should spawn 8 bots")
assert(PureLogic.computeTargetBotCount(9, 9, 8) == 0, "9 humans should spawn 0 bots")

local actionDodge = PureLogic.decideBotTowerAction({
	CurrentY = 30,
	LavaTopY = 10,
	DistToWaypointXZ = 8,
	HeightDelta = 4,
	RequiresJump = false,
	NearestMeteorDist = 9,
	SkillRating = 0.8,
	TimeAtCurrentStage = 0.5,
})
assert(actionDodge == "DodgeHazard", "Nearby meteor should trigger DodgeHazard")

local actionJump = PureLogic.decideBotTowerAction({
	CurrentY = 24,
	LavaTopY = 20,
	DistToWaypointXZ = 5,
	HeightDelta = 4,
	RequiresJump = true,
	NearestMeteorDist = -1,
	SkillRating = 0.5,
	TimeAtCurrentStage = 0.05,
})
assert(actionJump == "PrecisionJump", "Urgent lava should skip EdgePause and PrecisionJump")

local safeProfile = PureLogic.sanitizeSaveProfile({ Coins = -999, Wins = 4.9, Language = "KU" })
assert(safeProfile.Coins == 0 and safeProfile.Wins == 4 and safeProfile.Language == "KU", "Profile sanitizer failed")
assert(safeProfile.OwnedItems.gear_none == true, "Default owned items missing")

return "ALL_PURELOGIC_TESTS_PASSED"
`;

  const result = vm.execute(testableChunk);
  console.log(`[verify_luau] Runtime unit tests result:`, result);
}

main().catch((err) => {
  console.error("[verify_luau] Fatal error:", err);
  process.exit(1);
});
