#!/usr/bin/env node
/**
 * Compiles every .luau script in src/ using the real Luau VM (@luau-rs/luau)
 * and runs deterministic unit tests on:
 *  1) PureVNLogic.luau
 *  2) Complete 32-chapter multi-beat StoryCatalog graph (Prologue + 4 Routes)
 *  3) All 4 Korean Manhwa HD Portrait binary streams & ColorSequence invariants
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

local ok1, d1, p1, a1 = PureVNLogic.applyChoice(220, 25, 20, 20, 28, 16)
assert(ok1 == true and d1 == 195 and p1 == 48 and a1 == 36, "VIP choice deduction & stat gain failed")

local okFail = PureVNLogic.applyChoice(10, 25, 20, 20, 28, 16)
assert(okFail == false, "Insufficient diamonds should return false")

assert(PureVNLogic.resolveEndingTier(78, 60) == "PassionateFlame", "High passion should unlock PassionateFlame")
assert(PureVNLogic.resolveEndingTier(45, 35) == "MidnightSecret", "Medium passion should unlock MidnightSecret")
assert(PureVNLogic.resolveEndingTier(15, 20) == "StarlightPromise", "Gentle stats should unlock StarlightPromise")

local defProf = PureVNLogic.createDefaultProfile()
assert(defProf.ActiveRouteId == "prologue" and defProf.Diamonds == 220, "Default profile should start in prologue with 220 diamonds")
local prof = PureVNLogic.sanitizeProfile({ Diamonds = -50, Language = "KU", ActiveRouteId = "layla" })
assert(prof.Diamonds == 0 and prof.ActiveRouteId == "layla" and prof.Routes.prologue ~= nil, "Profile sanitizer failed")

return "PURE_VN_LOGIC_OK"
`;
  const res1 = vm.execute(pureTestChunk);
  console.log(`[verify_luau] PureVNLogic unit tests:`, res1);

  // 2. Full 32-chapter StoryCatalog graph verification (Prologue + 4 Routes)
  const modSources = {
    StoryTypes: fs.readFileSync(path.join(rootDir, "src/shared/StoryTypes.luau"), "utf8"),
    StoryPrologue: fs.readFileSync(path.join(rootDir, "src/shared/StoryPrologue.luau"), "utf8"),
    RoutesAriaLayla: fs.readFileSync(path.join(rootDir, "src/shared/RoutesAriaLayla.luau"), "utf8"),
    RoutesSelinDarian: fs.readFileSync(path.join(rootDir, "src/shared/RoutesSelinDarian.luau"), "utf8"),
    StoryCatalog: fs.readFileSync(path.join(rootDir, "src/shared/StoryCatalog.luau"), "utf8"),
  };

  function stripRequires(src) {
    return src.replace(
      /local\s+(\w+)\s*=\s*require\(script\.Parent:WaitForChild\("(\w+)"\)\)/g,
      "local $1 = __MODS.$2"
    );
  }

  const storyGraphChunk = `
local Color3 = {
	fromRGB = function(r, g, b) return { R = r, G = g, B = b } end,
	new = function(r, g, b) return { R = r, G = g, B = b } end,
}
local __MODS = {}
__MODS.StoryTypes = (function()
${stripRequires(modSources.StoryTypes)}
end)()
__MODS.StoryPrologue = (function()
${stripRequires(modSources.StoryPrologue)}
end)()
__MODS.RoutesAriaLayla = (function()
${stripRequires(modSources.RoutesAriaLayla)}
end)()
__MODS.RoutesSelinDarian = (function()
${stripRequires(modSources.RoutesSelinDarian)}
end)()
local StoryCatalog = (function()
${stripRequires(modSources.StoryCatalog)}
end)()

assert(StoryCatalog.PrologueRoute ~= nil, "Missing PrologueRoute")
assert(#StoryCatalog.RoutesOrder == 4, "Expected 4 character routes")

local allRoutes = { StoryCatalog.PrologueRoute }
for _, r in ipairs(StoryCatalog.RoutesOrder) do
	table.insert(allRoutes, r)
end

local totalNodes = 0
local totalBeats = 0
local totalChoices = 0

for _, route in ipairs(allRoutes) do
	assert(route.Nodes[route.StartNodeId] ~= nil, "Missing StartNodeId for " .. route.Id)
	assert(#route.ChapterOrder >= 4, "Route ChapterOrder too short for " .. route.Id)
	for _, chapId in ipairs(route.ChapterOrder) do
		assert(route.Nodes[chapId] ~= nil, "Missing ChapterOrder node " .. chapId .. " in " .. route.Id)
	end
	if not route.IsPrologue then
		assert(route.Endings ~= nil and route.Endings.PassionateFlame ~= nil and route.Endings.MidnightSecret ~= nil and route.Endings.StarlightPromise ~= nil, "Missing 3 endings for " .. route.Id)
	end
	for nodeId, node in pairs(route.Nodes) do
		totalNodes += 1
		assert(StoryCatalog.SetTitles[node.SetId] ~= nil, "Invalid SetId " .. tostring(node.SetId) .. " in " .. nodeId)
		assert(StoryCatalog.MoodLabels[node.Mood] ~= nil, "Invalid Mood " .. tostring(node.Mood) .. " in " .. nodeId)
		assert(node.Beats and #node.Beats >= 1, "Expected >=1 beat in " .. nodeId)
		for bIdx, beat in ipairs(node.Beats) do
			totalBeats += 1
			assert(#beat.NarrationKU > 8 and #beat.LineKU > 4, "Short/empty KU beat in " .. nodeId .. "#" .. bIdx)
			assert(#beat.NarrationEN > 8 and #beat.LineEN > 4, "Short/empty EN beat in " .. nodeId .. "#" .. bIdx)
		end
		if node.Choices then
			for _, c in ipairs(node.Choices) do
				totalChoices += 1
				assert(StoryCatalog.MoodLabels[c.ReactionMood] ~= nil, "Invalid ReactionMood in " .. nodeId)
				local destRoute = if c.NextRouteId then StoryCatalog.RoutesById[c.NextRouteId] else route
				assert(destRoute ~= nil, "Broken NextRouteId " .. tostring(c.NextRouteId) .. " in " .. nodeId)
				assert(destRoute.Nodes[c.NextNodeId] ~= nil, "Broken NextNodeId " .. tostring(c.NextNodeId) .. " in " .. nodeId)
			end
		elseif not node.IsClimaxEndingTrigger then
			assert(node.NextNodeId ~= nil and route.Nodes[node.NextNodeId] ~= nil, "Dead-end node " .. nodeId)
		end
	end
end

assert(totalNodes == 32, "Expected 32 total chapters, got " .. tostring(totalNodes))
return string.format("STORY_GRAPH_OK (%d routes+prologue, %d chapters, %d dialogue beats, %d spicy choices)", #allRoutes, totalNodes, totalBeats, totalChoices)
`;
  const res2 = vm.execute(storyGraphChunk);
  console.log(`[verify_luau] StoryCatalog graph verification:`, res2);

  // 3. Korean Manhwa Portrait Binary & ColorSequence Invariant Verification
  const portraitFiles = [
    "PortraitAria",
    "PortraitLayla",
    "PortraitSelin",
    "PortraitDarian",
  ];
  let totalPortraitStrips = 0;
  for (const pName of portraitFiles) {
    const pSrc = fs.readFileSync(
      path.join(rootDir, `src/shared/portraits/${pName}.luau`),
      "utf8"
    );
    const pCheckChunk = `
local b64 = (function()
${pSrc}
end)()

local B64_ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local lookup = {}
for i = 1, #B64_ALPHABET do
	lookup[string.byte(B64_ALPHABET, i)] = i - 1
end

local len = #b64
local bytes = table.create(math.floor(len * 3 / 4))
local outIdx = 0
local i = 1
while i <= len do
	local c1 = lookup[string.byte(b64, i)] or 0
	local c2 = lookup[string.byte(b64, i + 1)] or 0
	local b3 = string.byte(b64, i + 2)
	local b4 = string.byte(b64, i + 3)
	local c3 = if b3 and b3 ~= 61 then (lookup[b3] or 0) else 0
	local c4 = if b4 and b4 ~= 61 then (lookup[b4] or 0) else 0
	local triple = c1 * 262144 + c2 * 4096 + c3 * 64 + c4
	outIdx += 1; bytes[outIdx] = math.floor(triple / 65536) % 256
	if b3 and b3 ~= 61 then outIdx += 1; bytes[outIdx] = math.floor(triple / 256) % 256 end
	if b4 and b4 ~= 61 then outIdx += 1; bytes[outIdx] = triple % 256 end
	i += 4
end

local w, h = bytes[1], bytes[2]
local numStrips = bytes[3] * 256 + bytes[4]
assert(w == 196 and h == 254 and numStrips > 400, "Invalid header in ${pName}")
local pos = 5
for s = 1, numStrips do
	local sx, sy, sw, sh, nKp = bytes[pos], bytes[pos+1], bytes[pos+2], bytes[pos+3], bytes[pos+4]
	pos += 5
	assert(sx >= 0 and sx + sw <= w and sy >= 0 and sy + sh <= h, "Out-of-bounds strip in ${pName}")
	assert(nKp >= 1 and nKp <= 18, "Invalid nKp in ${pName}")
	local prevT = -1
	local denom = math.max(1, sw - 1)
	for k = 1, nKp do
		local idx = bytes[pos]
		pos += 4
		if nKp >= 3 then
			local t = if k == 1 then 0 elseif k == nKp then 1 else math.clamp(idx / denom, 0.0001 * k, 0.9999)
			assert(t > prevT and t >= 0 and t <= 1, "Non-monotonic ColorSequenceKeypoint in ${pName}")
			prevT = t
		end
	end
end
assert(pos - 1 == #bytes, "Trailing/missing bytes in ${pName}")
return numStrips
`;
    const stripsCount = vm.execute(pCheckChunk);
    totalPortraitStrips += Number(stripsCount);
  }
  console.log(
    `[verify_luau] All 4 Korean Manhwa HD Portraits verified (${totalPortraitStrips} total UIGradient strips, 0 keypoint errors)!`
  );
}

main().catch((err) => {
  console.error("[verify_luau] Fatal error:", err);
  process.exit(1);
});
