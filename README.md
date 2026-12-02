# Solaris Surge: Lava & Chaos Tower Survival 🌋⚡

**یارێکی فەرمی و ١٠٠٪ خۆڕایی لەسەر Roblox (`Roblox.com`) — بە سیستەمی بڵاوکردنەوەی خۆکار (بێ پێویستبوون بە Roblox Studio!)**

---

## کورتەی یارییەکە (Kurdish Overview)

**Solaris Surge** یارییەکی خێرا و سەرنجڕاکێشی ڕزگاربوونە (Survival & Chaos Obby) کە هەموو خولێکی **٦٠ بۆ ٩٠ چرکەیە** و بە شێوەیەک دروستکراوە کە یاریزانان بەردەوام حەز بە دووبارەکردنەوەی بکەن:

- **٤ مەپ و شێوازی یاری جیاواز**:
  1. **Cyber Neon Spire** — تاوەری نیۆنی سایبەر بە سەکۆی جووڵاو و بازدانی کارەبایی.
  2. **Ancient Volcano Temple** — پەرستگای گڕکانی دێرین بە لەیزەری سووڕاوە و بەردی ئاگرین.
  3. **Skyblock Crystal Citadel** — قەڵای کریستاڵی ئاسمانی بە ڕێڕەوی تەسک و بازدانی بەرز.
  4. **Hyper Color-Block Royale** *(هەر ٣ خول جارێک)* — یاریی ڕەنگە خێراکان کە تەنها ڕەنگە ڕاستەکە دەمێنێتەوە!
- **٥ ڕووداوی ئاژاوەی دینامیکی (Chaos Events)**: بارانی نەیزەک (`Meteor Shower`)، مانگی کەم-کێشکردن (`Low Gravity Moon`)، شەپۆلی تسونامی (`Tsunami Surge`)، فیڤەری دوو هێندە کۆین (`2x Coins Fever`)، و تەقینەوەی خۆرەکی (`Solar Eruption`).
- **ڕۆبۆتی زیرەکی هاوشێوەی مرۆڤ (Human-Like Smart Agents)**: کاتێک سێرڤەر چۆڵ بێت یان ژمارەی یاریزان کەم بێت، تا **٨ یاریزانی زیرەک** بە جلوبەرگ و ناوی ڕاستەقینەی Roblox، دەنگدان لەسەر مەپ، مەشقکردن لە لۆبی، خۆلادان لە نەیزەک و پەیامی سروشتی بەشداری دەکەن، و کاتێک یاریزانی ڕاستەقینە زیاد دەکات بە نەرمی دەردەچن.
- **ئیفێکتی بینراوی سەرسوڕهێنەر (AAA VFX & Camera Juice)**: تەقینەوەی چەند-چین بە کۆنتراستی تاریک و درەوشانەوەی بڵووم (`BloomEffect`)، شەپۆلی شۆک، پارچە بەردی فیزیکی، لەرزینی کامێرای بێ-لادان (`BindToRenderStep` Perlin Shake)، و دەنگی سێ-ڕەهەندی (`3D Spatial Audio`).
- **پێشکەوتن و فرۆشگا و دوو زمان (`کوردی` / `EN`)**: ئامێرەکانی بازدانی دووەم (`Solar Jet Boots`)، باڵۆنی هێواش-کەوتن (`Starlight Glider`)، پاڵنەری شەپۆلی (`Impulse Shock Core`)، ئۆرا و تڕەیڵ (`Trails`)، یاوەری سێ-ڕەهەندی (`3D Orbiting Pets`)، خولاندنی بەخت (`Spin Wheel`)، و پاداشتی ٧ ڕۆژە.

---

## Architecture & Project Layout (English)

```text
default.project.json                  # Rojo 7.7 DataModel project configuration
src/
  ReplicatedFirst/
    BootLoading.client.luau           # Custom neon boot screen & VFX texture preloader
  shared/
    PureLogic.luau                    # Strict pure math, XP/Rank curves, streaks, economy & Bot AI decisions
    VFXCatalog.luau                   # Verified public rbxassetid flipbooks, textures, sounds & palettes
    Remotes.luau                      # Typed RemoteEvent / UnreliableRemoteEvent / RemoteFunction + rate limiter
    GameConfig.luau                   # Maps, Chaos modifiers, Shop items, Agent personas & KU/EN strings
  server/
    init.server.luau                  # Ordered authoritative server bootstrap
    LightingSetup.luau                # Skybox, Atmosphere, HDR Bloom & per-Chaos lighting moods
    DataService.luau                  # DataStoreService profiles, OrderedDataStore Wins & BindToClose flush
    LobbyBuilderService.luau          # Sky Lobby Island, 3 physical Vote Pads, Top Survivors wall & Mini-Obby
    MapGeneratorService.luau          # Procedural 24-stage spiral towers + 6x6 Color-Block Royale grid
    ChaosService.luau                 # BulkMoveTo rising plasma sea, telegraphed meteors & tsunami surges
    ShopAndCosmeticsService.luau      # Gear tools/abilities, Trails (:Clear() safe teleports) & 60Hz 3D Pets
    BotDirectorService.luau           # Human-like smart agent population scaler & tower/tile navigation
    RoundManagerService.luau          # Endless Intermission -> MapVote -> Countdown -> Active -> Celebration loop
  client/
    init.client.luau                  # Client controller bootstrap
    CameraAndJuiceController.luau     # RenderPriority-bracketed zero-drift camera shake, FOV punch & Spectate
    SoundController.luau              # 2D UI & 3D spatial Terrain-attachment audio
    VFXController.luau                # Multi-layer particle bursts, expanding shockwaves & overhead speech bubbles
    MovementAbilityController.luau    # Double-jump, glider feather-fall & mobile/PC/console Impulse Wave
    HUDController.luau                # CoreUISafeInsets bilingual (KU/EN) HUD, Shop, Spin Wheel & Daily Streak
scripts/
  verify_luau.mjs                     # Compiles all 20 .luau scripts via @luau-rs/luau + runs PureLogic unit tests
  build_rbxlx.py                      # Zero-dependency standalone XML place builder & validator
  publish_open_cloud.py               # Zero-Studio Open Cloud API key introspection, place discovery & live publisher
.github/workflows/
  roblox-ci-publish.yml               # Automated CI verification, Rojo v7.7.1 build & live Roblox Open Cloud deploy
```

## Zero-Studio Automated Publishing

Every push to `main` (or `workflow_dispatch`) triggers `.github/workflows/roblox-ci-publish.yml`:
1. Compiles all 20 `--!strict` Luau scripts and runs the `PureLogic` unit test suite in WebAssembly.
2. Builds `SolarisSurge.rbxl` with official `rojo@7.7.1`.
3. Uses `secrets.ROBLOX_API_KEY` (`universe-places:write`) to introspect the owner account, auto-discover the target Universe & Root Place ID, and publish live to `https://www.roblox.com/games/<placeId>`.
