# المعمارية — architecture.md

## 1. نظرة عامة

| البند | القيمة |
|---|---|
| المحرك | Godot 4.3 (GDScript 2.0)، بدون إضافات (addons) |
| المنصة المستهدفة | Android (هواتف متوسطة)، وضع أفقي `sensor_landscape` |
| المُصيّر | `gl_compatibility` (OpenGL ES 3 / WebGL2) |
| المشهد الرئيسي | `res://scenes/main_menu/main_menu.tscn` |
| الواجهة | 1280×720، `stretch mode = canvas_items`، `aspect = expand`، RTL عربي |
| الشبكة | `ENetMultiplayerPeer` عبر autoload `Net`، منفذ UDP 24680 |

المشروع مبني على مبدأ: **المشاهد رقيقة والسكربتات هي التي تبني العالم**. كل مشهد `.tscn` هو جذر + سكربت يبني أبناءه (بيئة، أضواء، هندسة، واجهة) في `_ready()`.

## 2. الـ Autoloads (بهذا الترتيب)

| الاسم | الملف | الدور |
|---|---|---|
| `Settings` | `systems/save/settings_manager.gd` | قراءة/كتابة `user://settings.cfg`: الصوت، حساسية اللمس، حجم الأزرار، FOV، جودة الرسوم (منخفضة/متوسطة/عالية)، جودة الظلال والمؤثرات، الدقة، الصعوبة (الافتراضي هاردكور = 2)، اسم اللاعب. يهيّئ خريطة أزرار لوحة المفاتيح (للتطوير فقط). |
| `Audio` | `systems/audio/audio_manager.gd` | توليد كل المؤثرات والموسيقى والأجواء برمجياً في GDScript (5 نطاقات: Master/Music/SFX/Ambience) بدون أي ملفات صوتية. |
| `GameState` | `systems/game_state/game_state.gd` | بيانات الغرفة: `players` (peer_id → name/slot/char)، الشخصيات الأربع (خالد/يوسف/سلمان/طارق)، `is_single_player`، `local_peer_id`، `game_active`، `ui_lock`، `session`. |
| `Net` | `systems/network/network_manager.gd` | استضافة/انضمام/مغادرة، لوبي الغرفة، إشعار الاكتمال (`ready_peers`)، تغيير المشاهد عبر المضيف. |
| `Campaign` | `systems/campaign/campaign_manager.gd` | الأيام السبعة، المؤقت (٦٠٠ ثانية لليوم ١–٦ و٩٠٠ لليوم ٧)، الاكتشافات الدائمة، الأعلام (flags)، الأهداف، الفشل/النصر، إعادة اليوم، الحفظ `user://campaign_save.json`. |

## 3. المشاهد والسكربتات

### المشاهد (scenes/)
- `main_menu/main_menu.tscn` — القائمة الرئيسية (ابدأ لاعب فردي / متابعة الحملة المحفوظة / إنشاء غرفة / الانضمام إلى غرفة / الإعدادات / دليل اللعبة / خروج).
- `lobby/lobby.tscn` — لوحة الغرفة (قائمة اللاعبين، بدء الحملة، مغادرة).
- `game/game.tscn` — مشهد اللعب الموحّد (يُستخدم للاعب الفردي والجماعي): `Prison`, `Courtyard`, `Harbor`, `Ocean`, `Lighthouse`, `Boat`, `Alarm`, `Events`, `Players` (+`MultiplayerSpawner`), `Guards` (+`MultiplayerSpawner`), `WorldItems`، `Touch/TouchControls`، `Transition`، `HUD`، `Results`.
- `players/player.tscn`, `guards/guard.tscn`, `boat/boat.tscn` — مشاهد اللاعبين والحراس والقارب.
- `prison/`, `courtyard/`, `harbor/`, `environment/` — جذور السكربتات التي تبني الهندسة برمجياً.

### اللعب (scripts/)
- `players/player.gd` — `CharacterBody3D` بمنظور الشخص الأول. الحركة **يحاكيها المالك محلياً** (Owner simulation) ثم تُزامَن عبر `MultiplayerSynchronizer` (`position`, `yaw_sync`, `head_pitch`, `pose_crouch`, `noise`, `running` + الحالة). حالات اللاعب: `ACTIVE`, `DOWNED` (مصاب ينتظر إنقاذاً)، `CAPTURED`, `SEATED` (في محطة قارب). قراءة اللمس من `TouchControls` (أو لوحة المفاتيح على الحاسوب).
- `guards/guard.gd` — حارس ذكاء اصطناعي يعمل على **المضيف**: دورية على مسار `WorldLayout.PATROLS`، رؤية مخروطية + مدى + ظلام/ضوء + حجب، سمع للضوضاء، حالات: PATROL / SUSPICIOUS / INVESTIGATE / CHASE / SEARCH / RETURN، إمساك اللاعب المصاب → DOWNED ثم CAPTURED بعد انتهاء مهلة الإنقاذ، حجب الممرات (`reset_guard`, `alert_nearby_sound`, `on_boat_arrived`).
- `vehicles/boat.gd` — القارب: الفيزياء المبسّطة على الماء (السرعة، التوجيه، الالتصاق بالرصيف، الصخور)، المحرك (وقود، حرارة، صحة)، الماء المتسرب، المتطلبات الأربعة (`req_chain`, `req_fuel`, `req_gear`, `req_key`)، محطات (`station_players` + `_inputs`)، الغرق، الوصول للمنارة، والتزامن عبر `MultiplayerSynchronizer`.
- `vehicles/boat_station.gd` و`boat_console.gd` — مناطق التفاعل لركوب المحطات والكونسول.
- `interactions/` — `door.gd` (أقفال: `none`, `access_card`, `iron_rod`, `alt_route`, `harbor_gate` + فتح/إغلاق + تزامن)، `item_pickup.gd`، `discovery_point.gd` (لوحات المعلومات)، `control_panel.gd` (لوحة فتح بوابة الميناء وقطع الكهرباء)، `player_zone.gd` (مناطق الفشل/النصر مثل حدّ البحر).
- `items/item_data.gd` + `item_visuals.gd` — تعريف العنصر (`ItemData` resource) ومجسماته المولَّدة.
- `environment/` — `world_layout.gd` (كل الإحداثيات: `CELL_SPAWNS`, `DOORS`, `DISCOVERY_POINTS`, `PATROLS`, `ROCKS`, `SEATS`, `BOAT_DOCK_POS`, `LIGHTHOUSE_POS`, `ROD_SPOTS`, `ACC_CARD_SPOT`, `STONE_SPOTS`, `PIER_*`)، `mesh_kit.gd` (أدوات بناء المجسمات والمواد)، `prison_builder.gd`, `courtyard_builder.gd`, `harbor_builder.gd`, `ocean.gd`, `lighthouse.gd`, `searchlight.gd`.

### الأنظمة (systems/)
- `inventory/item_database.gd` — تحميل العناصر السبعة من `resources/items/*.tres`، قواعد الحمل: **يد واحدة** (يد/حقيبة)، العناصر الثقيلة (قضيب حديدي، مقص، مجاديف) تُحمل في اليد، الصغيرة (بطاقة، وقود، مفتاح، حجر×٣) في الحقيبة (٣ خانات، الأحجار تتكدّس حتى ٣)، مواضع الظهور (`SPAWN_POINTS`)، `build_layout(seed)`، `validate_layout`، `can_carry`، `pickup_prompt`.
- `detection/alarm_system.gd` — الإنذار: مستويات، رفع الإنذار عند رؤية/إمساك لاعب، إشعار الحراس، مؤقتات التهدئة.
- `events/event_director.gd` — مدير الأحداث الديناميكية: ٨ أحداث (`power_outage`, `surprise_inspection`, `reinforcement`, `rain`, `fog`, `generator_test`, `harbor_patrol`, `storm_warning`) لكل منها `duration`, `min_day`, `max_day`, `weight`, `cooldown` ونسبة حدوث تصاعدية مع تقدم الأيام؛ يُدار على المضيف ويُبَثّ للعملاء.
- `campaign/campaign_manager.gd` — مراحل اليوم: `intro/transition → playing → ended`. يملك `time_left`، `time_scale`، الاكتشافات، الأعلام، نتائج اليوم، الحفظ (`user://campaign_save.json`)، والـ RPCs (`_client_begin_day`, `_client_sync`, `_client_results`, `_client_phase`, ...). يوم ٧ يفرض متطلب «المجاديف» مسبقاً إذا كان اللاعب يملك discovered `prep_oars`.
- `save/settings_manager.gd` — كما في الجدول أعلاه.
- `audio/audio_manager.gd` — تركيب الموجات (موسيقى: `planning`, `tension`, `escape`, `win`, `fail`؛ مؤثرات: خطوات، أبواب، قفل، إنذار، ضوضاء، حجر، ماء، محرك، إلخ؛ أجواء: ريح، بحر، مطر). تُنشأ نطاقات الصوت في وقت التشغيل وتُطبَّق مستويات الصوت من الإعدادات.

### الواجهة (ui/)
- `theme/ui_theme.gd` — ألوان، خط Cairo، مساعدات RTL، `arabic_digits`/`format_time` (أرقام عربية-هندية ٠١٢٣٤٥٦٧٨٩)، صنع الأزرار والبطاقات.
- `hud/hud.gd` — المؤقت، اليوم، الأهداف، المخزون، مؤشر الانتباه/الضوضاء، رسائل، حالة المصاب/الإنقاذ، شاشة القائمة (إيقاف/إعدادات/إعادة اليوم/خروج)، إشعارات الأحداث والاكتشافات، بطاقة نتائج اليوم.
- `touch/touch_controls.gd` — طبقة لمس واحدة (`Control`): عصا يسرى، سحب للنظر على اليمين، أزرار كبيرة (تفاعل، إسقاط/إنقاذ، استخدام، جري، قفز، انحناء، قائمة)، تُحسب مواقعها من حجم الشاشة و**safe area** ومعامل `button_scale`، وتدعم لمسات متعددة (تتبّع `touch_index` لكل إصبع). في وضع المحطة (`seated_mode`) تتبدل وظائف الأزرار (مغادرة المحطة، استخدام = عمل/منظار).
- `settings/settings_panel.gd` — لوحة الإعدادات (منزلقة/مفاتيح/قوائم)، تستجيب فوراً وتُحفظ.
- `lobby/lobby_panel.gd`، `main_menu/main_menu.gd`، `campaign/day_transition.gd` (انتقال اليوم)، `results/results_screen.gd` (نتائج النصر/الفشل: إعادة اليوم، حملة جديدة، القائمة الرئيسية).

## 4. تدفق اللعب (Flow)

```
MainMenu ──(لاعب فردي)──► Net.host_game(port, single=true) ─┐
   │──(إنشاء غرفة)──► Net.host_game(port, false) ──► Lobby ──┤
   │──(انضمام)──► Net.join_game(ip, port) ──► Lobby ────────┤
   └──────────────────────────────────────────────────────────▼
Campaign.begin_new_campaign() / begin_continue_campaign()
   │  يختار البذرة (seed) ويثبّت اللاعبين في الغرفة، Net.go_to_scene(game)
   ▼
Game._ready()  ── يبني العالم والبيئة، يظهر اللاعبين (Spawner) والحراس،
   │              العملاء يرسلون Net._client_game_ready()
   ▼
Campaign.notify_world_ready()  ── بعد اكتمال كل العملاء على المضيف ──► _enter_day(day, "new_day")
   │  day_transition (شاشة اليوم) ← day_started → Game._reset_world + _spawn_day_items
   ▼
playing: timer، حراس، أحداث، أهداف، تفاعلات … (RPCs على المضيف)
   │
   ├─ انتهاء الوقت (يوم ١–٦) → _advance_day → _enter_day(next_day) ──(progress يُحفظ)
   ├─ انتهاء الوقت (يوم ٧) / قبض على الجميع / غرق القارب → fail_day
   │        → results screen → request_restart_day → _enter_day(same_day, "restart_day")
   │           (المخزون يُستعاد للقطة بداية اليوم، الاكتشافات والأعلام الدائمة تبقى)
   └─ الوصول للمنارة يوم ٧ → win_campaign → results (win) → request_new_campaign / إلى القائمة
```

**إعادة اليوم (Day restart):** قبل بدء كل يوم يلتقط المضيف `day_start_inventory` (لقطة مخزون كل لاعب). عند `restart_day` تُستعاد هذه اللقطة، وتُصفَّر أعلام اليوم وأبواب اليوم وعناصره (تُعاد للظهور من جديد) وتُصفَّر حالة القارب، بينما تبقى الاكتشافات الدائمة (`patrol_knowledge`, `security_codes`, `alternate_route`, `prep_oars`) ومتطلبات القارب المكتسبة عبر `prep_oars`، ثم يُعاد المؤقت إلى ٦٠٠ أو ٩٠٠ ثانية.

**الحفظ:** `user://campaign_save.json` يُكتب على المضيف في نهاية كل يوم (اليوم، الاكتشافات، الأعلام الدائمة، المخزون، الملخص)؛ «متابعة الحملة المحفوظة» في القائمة الرئيسية تستأنف من بداية اليوم المحفوظ.

## 5. الأداء على الجوال

- **خيارات الجودة**: `graphics_quality` (٠ منخفضة، ١ متوسطة، ٢ عالية) يغيّر: كثافة الضباب، تشغيل ظلال القمر والمسافة القصوى للظلال (`shadow_quality`: ٠ معطّل/٤٠م، ١/٥٥م، ٢/٨٠م)، جودة المؤثرات (عدد/كثافة الجزيئات والحبيبات)، دقة تقديم/مقياس 3D عند الحاجة.
- **بلا SSAO/Glow**؛ `msaa_3d=0`؛ ظل اتجاهي واحد بحجم 2048 كحد أقصى وأطلس ظلال موضعية 1024؛ شبكة البحر منخفضة الكثافة مع إزاحة رأسية بسيطة في فيرتكس/عملية حسابية؛ الكشافات تتحرك وتُحدَّث قيمتها دون ظلال.
- **توفير الطاقة**: في القائمة/الإيقاف لا تُحسب فيزياء اللاعبين؛ القارب والحراس يتوقفون عند `Campaign.phase != "playing"`.
- **اللمس**: طبقة `TouchControls` تعيد الرسم فقط عند تغيّر حالة العصا/الأزرار، وقراءة الإدخال O(1).

## 6. الأصول

- `resources/items/*.tres`: ٧ `ItemData` (id, name, description, weight class, stack, mesh kind, icon colour...).
- `assets/fonts/Cairo.woff2.b64.1…4` + `OFL.txt`: الخط العربي الوحيد (OFL 1.1)، نسخة مختصرة (subset) بصيغة WOFF2 (١٩ كيلوبايت) مقسّمة إلى أربعة أجزاء base64؛ يجمعها `UITheme._resolve_font_path()` ويكتبها في `user://Cairo.woff2` عند أول استخدام. إن وُجد `assets/fonts/Cairo.woff2` مباشرة يُحمَّل بدل الأجزاء.
- كل شيء آخر (مجسمات، مواد، سماء، بحر، أضواء، أصوات) مولَّد في الكود — لا ملفات `.glb`/`.png`/`.ogg` خارجية.

## 7. قرارات تصميمية مهمة

1. **السلطة**: الحركة والشخصية = ملكية اللاعب (Synchronizer)، وكل ما يؤثر على اللعبة المشتركة (المخزون، الأبواب، العناصر، الحراس، القارب، الوقت، الأهداف، الأحداث) = سلطة المضيف عبر RPCs مُتحقَّق منها.
2. **العالم برمجي**: يسمح بتوليد الـ layout بشكل حتمي من البذرة (`ItemDatabase.build_layout(seed)` + `WorldLayout`) وتغيير مواضع العناصر بين الحملات مع بقاء البنية ثابتة.
3. **يوم ٧ = اختبار نهائي**: كل ما جُمع في الأيام ١–٦ (رموز البوابة، المخارج البديلة، جدول الدوريات، مخزن المعدات) يوفّر طرقاً أسرع يوم ٧ دون أن يكون شرطاً وحيداً للفوز.
