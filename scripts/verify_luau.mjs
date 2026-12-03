#!/usr/bin/env node
/**
 * Compiles every .luau script in src/ using the real Luau VM (@luau-rs/luau)
 * and runs deterministic unit tests on PureVNLogic.luau + StoryCatalog.luau graph integrity.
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

  // 1. Unit tests on PureVNLogic.luau
  const pureLogicSource = fs.readFileSync(
    path.join(rootDir, "src/shared/PureVNLogic.luau"),
    "utf8"
  );
  const pureTestChunk =
    pureLogicSource.replace(/return\s+PureVNLogic\s*$/, "") +
    `
assert(PureVNLogic.clampStat(-20) == 0, "clampStat min failed")
assert(PureVNLogic.clampStat(140) == 100, "clampStat max failed")

local bpmCalm = PureVNLogic.computeHeartBPM(30, 18, 18, false)
local bpmHot = PureVNLogic.computeHeartBPM(90, 88, 70, true)
assert(bpmHot > bpmCalm and bpmHot >= 120, "High tension BPM should exceed 120")

local ok1, d1, p1, a1 = PureVNLogic.applyChoice(180, 25, 20, 20, 28, 16)
assert(ok1 == true and d1 == 155 and p1 == 48 and a1 == 36, "VIP choice deduction & stat gain failed")

local okFail = PureVNLogic.applyChoice(10, 25, 20, 20, 28, 16)
assert(okFail == false, "Insufficient diamonds should return false")

assert(PureVNLogic.resolveEndingTier(78, 60) == "PassionateFlame", "High passion should unlock PassionateFlame")
assert(PureVNLogic.resolveEndingTier(45, 35) == "MidnightSecret", "Medium passion should unlock MidnightSecret")
assert(PureVNLogic.resolveEndingTier(15, 20) == "StarlightPromise", "Gentle stats should unlock StarlightPromise")

local can1 = PureVNLogic.canClaimLoveGift(0, 5000)
local can2 = PureVNLogic.canClaimLoveGift(5000, 5050)
local can3 = PureVNLogic.canClaimLoveGift(5000, 5200)
assert(can1 == true and can2 == false and can3 == true, "Love gift cooldown check failed")

local prof = PureVNLogic.sanitizeProfile({ Diamonds = -50, Language = "KU", ActiveRouteId = "layla" })
assert(prof.Diamonds == 0 and prof.ActiveRouteId == "layla" and prof.Routes.aria ~= nil, "Profile sanitizer failed")

return "PURE_VN_LOGIC_OK"
`;
  const res1 = vm.execute(pureTestChunk);
  console.log(`[verify_luau] PureVNLogic unit tests:`, res1);

  // 2. Story graph integrity check on StoryCatalog.luau (mock Color3 for pure Luau VM)
  const storySource = fs.readFileSync(
    path.join(rootDir, "src/shared/StoryCatalog.luau"),
    "utf8"
  );
  const storyTestChunk =
    `
local Color3 = {
	fromRGB = function(r, g, b) return { R = r, G = g, B = b } end,
	new = function(r, g, b) return { R = r, G = g, B = b } end,
}
` +
    storySource.replace(/return\s+StoryCatalog\s*$/, "") +
    `
assert(#StoryCatalog.RoutesOrder == 4, "Expected 4 complete romance routes")
local totalNodes = 0
local totalChoices = 0
for _, route in ipairs(StoryCatalog.RoutesOrder) do
	assert(route.Nodes[route.StartNodeId] ~= nil, "Missing StartNodeId for " .. route.Id)
	assert(route.Endings.PassionateFlame ~= nil and route.Endings.MidnightSecret ~= nil and route.Endings.StarlightPromise ~= nil, "Missing endings for " .. route.Id)
	for nodeId, node in pairs(route.Nodes) do
		totalNodes += 1
		assert(#node.NarrationKU > 10 and #node.SpeakerLineKU > 10, "Empty Kurdish text in " .. nodeId)
		assert(#node.NarrationEN > 10 and #node.SpeakerLineEN > 10, "Empty English text in " .. nodeId)
		if node.Choices then
			for _, c in ipairs(node.Choices) do
				totalChoices += 1
				assert(route.Nodes[c.NextNodeId] ~= nil, "Broken choice NextNodeId " .. tostring(c.NextNodeId) .. " in " .. nodeId)
			end
		elseif not node.IsClimaxEndingTrigger then
			assert(node.NextNodeId ~= nil and route.Nodes[node.NextNodeId] ~= nil, "Dead-end node " .. nodeId)
		end
	end
end
local formatted = StoryCatalog.formatText("سڵاو {player}!", "ئارام")
assert(formatted == "سڵاو ئارام!", "formatText failed")
return string.format("STORY_GRAPH_OK (%d routes, %d nodes, %d choices)", #StoryCatalog.RoutesOrder, totalNodes, totalChoices)
`;
  const res2 = vm.execute(storyTestChunk);
  console.log(`[verify_luau] StoryCatalog graph verification:`, res2);
}

main().catch((err) => {
  console.error("[verify_luau] Fatal error:", err);
  process.exit(1);
});
