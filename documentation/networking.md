# الشبكة — networking.md

## 1. الأساسيات

| البند | القيمة |
|---|---|
| التقنية | `ENetMultiplayerPeer` (UDP) عبر `SceneMultiplayer` في Godot 4.3 |
| المنفذ | **24680/UDP** افتراضياً (`Net.DEFAULT_PORT`) |
| السعة | ٤ لاعبين بحد أقصى (المضيف + ٣ عملاء) |
| اللاعب الفردي | يعمل بلا شبكة: المضيف نفسه هو اللاعب الوحيد (`single_player=true`, منفذ محلي) |
| النمط | **مضيف-خادم (Listen Server)**: أحد الهواتف هو المضيف واللاعب الأول معاً |

## 2. التدفق

### إنشاء غرفة (المضيف)
`Net.host_game(port, single_player)`:
- ينشئ `ENetMultiplayerPeer.create_server(port, max_clients)` (٣ عملاء كحد أقصى في الجماعي).
- `GameState.players[1] = {name, slot: 0, char: 0, ready: true}`.
- عند اتصال عميل (`peer_connected`): يرفض إن كانت الغرفة ممتلئة أو فردية (`_rejected`)، وإلا يضيفه في أول مقعد شاغر ويبثّ اللوبي (`_sync_lobby`).
- كل عميل يرسل اسمه (`_register_name`) فيُحدَّث ويُبَثّ للجميع.

### الانضمام (العميل)
`Net.join_game(ip, port)` → `create_client` → `connected_to_server` → `state = CONNECTED` → `_register_name` → `_sync_lobby`.
إخفاقات الاتصال: `_on_connection_failed` (رسالة: فشل الاتصال…) و`_on_server_disconnected` (انقطاع الاتصال بالمضيف → عودة للقائمة الرئيسية).

### بدء الحملة
المضيف فقط (`Net.request_start_game` → `Campaign.begin_new_campaign`):
1. يثبّت `GameState.session` (البذرة، الخريطة) ويبني تخطيط العناصر.
2. `go_to_scene("res://scenes/game/game.tscn")` → `rpc("_load_scene")` لكل العملاء + `change_scene_to_file` محلياً.
3. كل عميل عند اكتمال `_ready` لمشهد اللعبة يرسل `Net._client_game_ready()` (RPC إلى ١).
4. المضيف يسجّل `ready_peers[id] = true`، وينتظر `all_peers_ready()` ثم `Campaign.notify_world_ready()` → `_enter_day(1, "new_day")`.

### انتقال اليوم / إعادة اليوم / النتيجة
كلها RPCs من نوع `authority` (أي من المضيف إلى العملاء) على `Campaign`:
- `_client_begin_day(snapshot, reset_type, title, subtitle, lines, duration)`: يُرسل **قبل** إشارة `day_started` المحلية على المضيف حتى تصل رسائل ظهور العناصر (`_sync_item_spawned`) بعد أن يكون العميل قد صفّر عالمه.
- `_client_sync(...)`: تحديث الحالة (اليوم، الوقت، الاكتشافات، الأعلام، المخزون).
- `_client_results(result)`: نتيجة اليوم (نصر/فشل/سبب/أهداف/مدة).
- `_client_phase(phase)` / `_client_flags` / `_client_objectives`.
- `_load_scene(path)`: تغيير مشهد يطلبه المضيف (مثل `return_to_menu`).

## 3. نموذج السلطة (Authority model)

### ما يحاكيه كل لاعب محلياً (Owner-simulated)
- `Player` لكل لاعب له `multiplayer_authority = peer_id`؛ الحركة (مشي/جري/انحناء/قفز) تُحسب في `_physics_process` على جهاز اللاعب فقط، وتُزامَن عبر `MultiplayerSynchronizer`:
  `position`, `yaw_sync`, `head_pitch`, `pose_crouch`, `noise`, `running` + الحالة المرئية.
- الكاميرا والدوران باللمس محليان تماماً.
- القارب: فيزياء القارب وموضعه على **المضيف**، بينما السائق يرسل مدخلات (تسريع/توجيه) بـ RPC غير موثوق (`_rpc_station_input`) بمعدل ١٠ مرات/ثانية.

### ما يملكه المضيف حصرياً (Server-authoritative)
| المجال | آلية التطبيق | RPC/دالة |
|---|---|---|
| المخزون (يد/حقيبة) | `_push_inventory(peer)` → `_client_inventory` | `_rpc_pickup`, `_rpc_drop`, `_rpc_transfer`, `_rpc_use_hand`, `_rpc_throw_stone` |
| العناصر في العالم | `_create_item_node` + `rpc("_sync_item_spawned")` | `server_pickup_item`, `server_drop`, `_client_remove_item` |
| الأبواب (فتح/قفل) | `Door._broadcast_state` → `_apply_state` | `_rpc_interact` → `_handle_interact` → `Door.handle_interact` |
| الحراس | ذكاء اصطناعي كامل على المضيف + `MultiplayerSpawner` لتوليدهم | `guard.gd` |
| القبض/الإصابة/الإنقاذ | `server_down_player`, `capture_player`, `_revive_hold` | `_rpc_revive`, `_client_revive_progress`, `_client_player_state` |
| القارب والمتطلبات والمحطات | `server_install_on_boat`, `server_enter_station`, `server_leave_station` | `_rpc_console`, `_rpc_enter_station`, `_rpc_leave_station`, `_rpc_station_input` |
| الوقت والأيام والأهداف والاكتشافات | `Campaign` | `_rpc_discover`, `_client_*` |
| الأحداث الديناميكية | `EventDirector` على المضيف (بذرة موحّدة) | `_client_event_started/_ended`, `apply_event` |
| الإنذار والكشافات | `AlarmSystem` + `Searchlight` (المضيف) | `_client_alarm`, `_client_power` |
| الملاحظات/الرسائل | `feedback(peer, text)` / `feedback_all` | `_client_feedback` |

**التحقق (validation) على المضيف:**
- `_handle_interact`: يتحقق من وجود اللاعب وحالته `ACTIVE`، ومن وجود المنطقة (المسار `NodePath` وصلاحيتها كـ `Interaction`)، ومن **المسافة** (الحد الأساسي ٤٫٤م + عرض الباب×٠٫٨ للأبواب، ٧٫٥ للكونسول، ٦٫٥ لمحطة القارب، ٣٫٤ لمنطقة اللاعب).
- الالتقاط: مسافة ≤ حد الالتقاط + قاعدة `can_carry` (يد واحدة/حقيبة ٣ خانات/الأحجار تتكدّس).
- الرمي/الاستخدام: وجود العنصر فعلاً في مخزون اللاعب.
- محطات القارب: القارب جاهز (`requirements_met`) وغير غارق/واصل، والمحطة غير مشغولة، والمسافة ≤ ٨م، والاعب `ACTIVE` أو ينتقل من محطة أخرى (فيُحرَّر مقعده القديم أولاً).
- القبض: من الحراس فقط وعبر دوال المضيف.

## 4. spawners ومزامنة الكيانات

- `Players` (`MultiplayerSpawner` + `_spawn_player(data)`): يظهر اللاعب عند بدء المشهد لكل من في `GameState.players`. مغادرة لاعب أثناء اللعب: المضيف يمسح بياناته ويحرّر مقعده في القارب ثم `queue_free()` لعقدته — وهذا يُزامَن تلقائياً كإزالة spawn على العملاء (`_on_peer_disconnected`).
- `Guards` (`MultiplayerSpawner` + `_spawn_guard(idx)`): ٤ حراس (ممر العنبر، الجنوب، الشمال، الميناء) تظهر عند بدء المشهد على الجميع؛ حركتهم تُحسب على المضيف وتُقرأ من `MultiplayerSynchronizer`.
- `Boat`: عقدة ثابتة في `game.tscn` بمزامن (موضع/دوران/ماء/وقود/حرارة/صحة/سرعة/محرك/غارق/واصل/المتطلبات/الميل).

## 5. كيف تلعبون على Wi‑Fi (خطوات عملية)

1. هواتفكم على شبكة Wi‑Fi واحدة (أو Hotspot من أحد الهواتف). تأكدوا من عدم تشغيل «عزل العملاء / AP Isolation» في الراوتر.
2. مضيف واحد: «إنشاء غرفة».
3. اعرفوا IP المضيف من: إعدادات الهاتف ← Wi‑Fi ← تفاصيل الشبكة (مثال `192.168.1.20`).
4. الباقون: «الانضمام إلى غرفة» → يكتبون IP → «اتصال». يظهر الجميع في اللوبي مع الشخصيات.
5. على المضيف اضغطوا «بدء الحملة».
6. إذا فشل الاتصال: تأكدوا أن المضيف داخل الغرفة، وأن الجميع على الشبكة نفسها، وأن الراوتر لا يحجب الاتصال بين الأجهزة (AP isolation)، وأن المنفذ 24680/UDP غير محجوب. اللعب محلي داخل الشبكة فقط ولا يحتاج إنترنت.
7. انقطاع عميل أثناء اللعب يزيل شخصيته ويكمل الباقون اللعبة.

> اللعبة لا تستخدم أي خادم إنترنت ولا حسابات. إذن Android المطلوب الوحيد: `INTERNET` (موجود في `export_presets.cfg`).

## 6. اختبار الشبكة

اختبار آلي حقيقي بـ **٤ عمليات Godot منفصلة** (مضيف + ٣ عملاء) على `127.0.0.1:24790`:

```bash
bash tests/run_net_test.sh 24790
```

النتيجة الفعلية: نجحت العمليات الأربع (المضيف ١٢/١٢ فحصاً، كل عميل ١٥/١٥). التفاصيل في [testing.md](testing.md).

## 7. حدود ما اختُبر

- اختُبر على **localhost في عمليات منفصلة** بنفس حزمة ENet نفسها، ولم يُختبر على ٤ هواتف حقيقية عبر Wi‑Fi فعلي (لا تتوفر أجهزة في بيئة التطوير).
- لم يُختبر: انقطاع Wi‑Fi فعلي أثناء اللعب، تبديل الشبكة، لعب ٤ لاعبين فيزيائيين في وقت واحد مع القارب يوم ٧ (المسار مُغطّى بفحوصات لاعب واحد على المضيف في `tests/test_runner.gd`).
- الأداء الفعلي (FPS، الحرارة، البطارية) لم يُقس على جهاز أندرويد حقيقي.
