# Gemini Report — Task 1: Economy, Progression & Missions Backend

## القسم الأول: ملخص للمالك (بالسعودي)

تم بحمد الله تجهيز نظام **الاقتصاد، التقدّم (اللفل والـ XP)، المتجر، والمهام** بالكامل من جهة السيرفر على برانش `gemini/economy` بدون أي تعديل على ملفات الواجهة أو الموديلات أو صرف أي رصيد.

### وش تم بناؤه؟
1. **إعدادات الاقتصاد والأبطال (`src/shared/Economy.luau`)**:
   - الأبطال المجانيين بالبداية (واحد لكل دور): **طويق (دفاع)**، **رعد (هجوم)**، **سراج (دعم)**.
   - باقي الـ 9 أبطال موزعين على فئتين: **3,000 عملة** (متوسط) و**6,000 عملة** (مرتفع).
   - مكافآت اللعب: العملات، XP الحساب (حتى لفل 100)، وXP البطل (حتى لفل 50)، مع مكافأة كل لفل + بونص جواهر كل 5 لفلات.
   - مكافآت التدريب محدودة بحد يومي (10 مرات في اليوم، مجموعها 150 عملة) عشان ما تصير استغلال فارم.
   - مهام يومية (3 مهام) ومهام أسبوعية (3 مهام) تتجدد الساعة **12:00 منتصف الليل بتوقيت الرياض (UTC+3)**، مع تبديل مجاني واحد باليوم.
   - حزم الروبوكس (3 حزم عملات + 3 حزم جواهر) محطوطة بـ ID مؤقت `0` لين تنشئها في Roblox لاحقاً.
2. **حفظ البيانات (`DataService.luau`)**:
   - يحفظ ملف اللاعب في `DataStoreService` مع **قفل الجلسة (Session Lock)** عشان لو دخل اللاعب من سيرفرين ما تتعارض بياناته، ويسحب القفل لو تعلّق بعد 3 دقائق، ويحفظ تلقائياً كل دقيقتين وعند الخروج أو إغلاق السيرفر.
   - لو فتحت اللعبة في Studio بدون تفعيل API Access، يشتغل تلقائياً بحفظ مؤقت بالذاكرة مع تحذير واحد واضح في Output.
3. **المتجر والروبوكس (`EconomyService.luau`)**:
   - شراء الأبطال من السيرفر بشكل آمن (يتأكد من السعر ومن أن البطل مو مملوك قبل الخصم).
   - معالجة مشتريات الروبوكس (`ProcessReceipt`) بشكل **Idempotent**: يحفظ الفاتورة في DataStore قبل ما يعتمد الشراء، ومستحيل يعطي الحزمة مرتين لنفس `PurchaseId`.
4. **نظام اللفل والمهام (`ProgressionService.luau` و `MissionService.luau`)**:
   - يربط أحداث اللعب (القتلات، المساعدات، الهيل، وقت النقطة، الفوز/الخسارة، والتدريب) بالـ XP والمهام ويرسل تحديثات اللاعب فوراً للواجهة (ومطابق تماماً لـ `HeroSelectUI.luau` اللي سويته).

### أسعار الأبطال المقترحة (بانتظار موافقتك)
| البطل | الدور | السعر المقترح | السبب باختصار |
|---|---|---|---|
| **طويق** | دفاع | **مجاني (0)** | تانك أساسي مباشر (درع ورمح) مناسب للمبتدئين |
| **رعد** | هجوم | **مجاني (0)** | دمج مباشر (رشاش وصاروخ) سهل التعلم |
| **سراج** | دعم | **مجاني (0)** | هيلر واضح بشعاع شفاء وفانوس وألتميت حماية |
| **صارم** | دفاع | **3,000** | يبدّل بين وضع السيف والدرع ويحتاج فهم التبديل |
| **صخر** | دفاع | **3,000** | تحكم بالمساحة (جدار صخري وتفجير) وأسلوب مشاجرة |
| **ذيب** | هجوم | **3,000** | قناص يعتمد على التصويب والفخ |
| **غيث** | دعم | **3,000** | هيلر مناطق وسحابة وتنظيف حالات |
| **نجمة** | دعم | **3,000** | تعتمد على تحريك الكرة بين الحلفاء والانتقال لها |
| **ضرغام** | دفاع | **6,000** | تانك انقضاض عالي التأثير وقبة حماية وغضب عملاق |
| **برق** | هجوم | **6,000** | سفاح سريع بمهارة عالية (صد مثالي وتصفير داشات) |
| **حصّاد** | هجوم | **6,000** | يعتمد على السحب بالمنجل وسرقة الصحة والـ Reset |
| **ريم** | دعم | **6,000** | قدرات تكتيكية عالية (منع الموت + إرجاع الفريق بالألتميت) |

### أسئلة مفتوحة لك قبل تفعيل المتجر:
1. هل توافق على توزيع أسعار الأبطال (3,000 / 6,000) في الجدول فوق أو تبي تعدّل مكان أي بطل؟
2. متى ما جهزت الـ Developer Product IDs في Roblox لحزم العملات (1500 / 4000 / 10000) والجواهر (100 / 350 / 900) نبدل الأصفار في `src/shared/Economy.luau`.
3. هل أرقام الجواهر كل 5 لفلات (25 للحساب، 15 للبطل) ومكافآت المهام تناسبك؟

---

## Section 2: Technical Handoff for Claude

### Progress Log
- **Sub-step 1 (`eddd707`):** Created `src/shared/Economy.luau`, `src/shared/EconomyRemotes.luau`, `src/server/EconomyLogic.luau`.
- **Sub-step 2 (`04b9b20`):** Created `src/server/DataService.luau`, `src/server/EconomyService.luau`, `src/server/MissionService.luau`, `src/server/ProgressionService.luau`.
- **Sub-step 3 (final):** Created `tests/Economy.spec.luau` and completed this report.

### Files Created (zero existing files modified)
- `src/shared/Economy.luau` — pure config & formulas (hero tiers/prices, rewards, XP curves, Riyadh UTC+3 day/week math, mission pools, dev product placeholders).
- `src/shared/EconomyRemotes.luau` — creates `ReplicatedStorage.KafuEconomyRemotes` (isolated from `Remotes.luau`).
- `src/server/EconomyLogic.luau` — pure business logic (profile migration, session lock acquire/save, purchases, idempotent receipts, XP/missions/training cap). Dual-environment require (`if game then ... else require("../shared/Economy")`) so Lune runs it directly.
- `src/server/DataService.luau` — `DataStoreService:GetDataStore("KafuPlayerData_v1")`, per-player `UpdateAsync` queue mutex, session locking (`LOCK_TIMEOUT = 180s`, `AUTOSAVE_INTERVAL = 120s`, `BindToClose`), retries/backoff, Studio API-disabled in-memory fallback with single `warn`.
- `src/server/EconomyService.luau` — `BuyHero` & `GetShopCatalog` remotes + `MarketplaceService.ProcessReceipt` (persists via `DataService.saveNow(player, false)` *before* returning `PurchaseGranted`, rolls back in-memory state and returns `NotProcessedYet` on save failure).
- `src/server/MissionService.luau` — `GetMissions`, `ClaimMission`, `RerollMission` + `MissionsUpdated` & `RewardNotice` pushes; refreshes on Riyadh 00:00 UTC+3.
- `src/server/ProgressionService.luau` — public hooks + fractional accumulators for heal & objective time.
- `tests/Economy.spec.luau` — Lune test suite covering all curves, purchases, receipt idempotency + rollback, Riyadh resets, mission lifecycle, session locks, migrations, and training cap.

### Client Contract (for MainMenu, Shop, Missions, HeroSelectUI)

#### 1. Player Attributes (replicated automatically on load & every change)
- `Coins`: `number` (integer >= 0)
- `Gems`: `number` (integer >= 0)
- `AccountLevel`: `number` (1..100)
- `AccountXP`: `number` (0..AccountXPMax-1)
- `AccountXPMax`: `number`
- Per heroId in `Economy.HeroOrder` (`Tuwaiq`, `Sarim`, `Dirgham`, `Sakhr`, `Hassad`, `Barq`, `Raad`, `Theeb`, `Siraj`, `Najma`, `Ghaith`, `Reem`):
  - `HeroLevel_<HeroId>`: `number` (1..50)
  - `HeroXP_<HeroId>`: `number`
  - `HeroXPMax_<HeroId>`: `number`
  - `HeroOwned_<HeroId>`: `boolean` (`true` for free starters `Tuwaiq`, `Raad`, `Siraj` and unlocked heroes)

*(Already aligned with `src/client/HeroSelectUI.luau` attributes.)*

#### 2. Remotes (`ReplicatedStorage/Shared/EconomyRemotes`)
- **RemoteFunctions** (`EconomyRemotes.getFunction(name)`):
  - `"GetShopCatalog":InvokeServer()` -> `{ heroes = { { id, tier, price, owned }, ... }, devProducts = { { id, productId, placeholder, currency, amount, arabic, robuxHint }, ... } }`
  - `"BuyHero":InvokeServer(heroId: string)` -> `{ ok: boolean, reason: string, arabic: string, price: number, coins: number }`
  - `"GetMissions":InvokeServer()` -> `MissionSnapshot` (or `nil` while profile loads)
  - `"ClaimMission":InvokeServer(slotType: "daily" | "weekly", index: number)` -> `{ ok, reason, arabic, rewards?, snapshot? }`
  - `"RerollMission":InvokeServer(index: number)` -> `{ ok, reason, arabic, mission?, snapshot? }`
- **RemoteEvents** (`EconomyRemotes.getEvent(name)`):
  - `"MissionsUpdated".OnClientEvent(snapshot)` — payload `MissionSnapshot`:
    ```luau
    {
        dayId: number,
        weekId: number,
        rerollsLeft: number,
        nextDailyReset: number,   -- unix seconds (UTC+3 midnight)
        nextWeeklyReset: number,  -- unix seconds (Sunday 00:00 UTC+3)
        daily: { { index, slotType, id, arabic, event, progress, target, completed, claimed, coins, gems, accountXp }, ... },
        weekly: { ... },
    }
    ```
  - `"RewardNotice".OnClientEvent(payload)` — `{ kind: "HeroPurchased" | "RobuxPurchase" | "MissionCompleted" | "MissionClaimed" | "AccountLevelUp" | "HeroLevelUp" | "MatchReward" | "TrainingReward", arabic: string, coins?, gems?, accountXp?, heroId?, heroXp?, newLevel? }`

### Exact Wiring Lines for Merge (`src/server/init.server.luau`)

Add requires at top alongside existing services:
```luau
local DataService = require(script.DataService)
local EconomyService = require(script.EconomyService)
local MissionService = require(script.MissionService)
local ProgressionService = require(script.ProgressionService)
```

Start before `HeroService.start()` / `MatchService.start(mapInfo)`:
```luau
DataService.start()
EconomyService.start()
MissionService.start()
ProgressionService.start()
```

### Recommended Hook Calls in Gameplay Services (on/after merge)
1. **`CombatService.luau`** (real player kills & non-self heals):
   - In `handleKill` (or via `CombatService.onKill` when `Players:GetPlayerFromCharacter(victim) ~= nil` and `attacker ~= victimPlayer`):
     `ProgressionService.onKill(attacker)`
   - In `CombatService.heal` inside `if healer and not info.noCredit then`:
     `ProgressionService.onHeal(healer, healed)`
2. **`MatchService.luau`**:
   - In `endMatch(winner)` for each player in `PlayerState.all()` with `state.player.Parent and state.hero`:
     `local team = CombatService.teamOfPlayer(state.player)`
     `ProgressionService.onMatchEnd(state.player, winner ~= nil and team == winner, state.heroId)`
   - When ticking objective capture in `"Playing"` phase for players standing on the point:
     `ProgressionService.onObjectiveTime(player, dt)`
3. **`TrainingService.luau`**:
   - On completing an aim drill / healing a training dummy / killing a training dummy:
     `ProgressionService.onTrainingActivity(player)` (automatically capped at 10/day UTC+3).
4. **`HeroService.luau`** (optional when shop UI is ready to lock heroes):
   - In `onPickHero(player, heroId)`, once the shop goes live:
     ```luau
     if not EconomyService.ownsHero(player, heroId) then
         Notify:FireClient(player, "افتح هذا البطل من المتجر أولاً")
         return
     end
     ```

### Verification Note
- `lune`, `selene`, and `stylua` are not installed on this machine's PATH/rokit directories, so `lune run tests/Economy.spec.luau`, `selene src`, and `stylua --check src` could not be executed locally.
- Please run on merge:
  - `lune run tests/Economy.spec.luau`
  - `selene src`
  - `stylua --check src`
- Verified via Python static checks: Unix LF endings, tab indentation, balanced Luau block/paren syntax, zero `]]>` XML hazards, and clean `git status` restricted strictly to the new backend/test/report files on `gemini/economy`.
