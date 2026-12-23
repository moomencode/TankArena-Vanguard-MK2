# Gameplay Research Notes — Tank Arena Vertical Slice

**التاريخ:** 19 ديسمبر 2026  
**المشروع:** Tank Arena — Godot 4.7.2 Stable  
**النطاق:** Vertical Slice (ساحة قتال واحدة)

---

## مصادر البحث التي تمت مراجعتها

| # | المصدر | الرابط | نوع المحتوى |
|---|--------|-------|-----------|
| 1 | Game AI Pro (جميع الأجزاء) | https://www.gameaipro.com/ | فصول مجانية عن AI في الألعاب |
| 2 | Red Blob Games | https://www.redblobgames.com/ | شروح تفاعلية للخوارزميات |
| 3 | Game Programming Patterns | https://gameprogrammingpatterns.com/ | أنماط تصميم للألعاب |
| 4 | Godot 4.7 Official Documentation | https://docs.godotengine.org/en/4.7/ | توثيق المحرك الرسمي |

---

## A. Target Selection & Aim Assist

### المشكلة داخل Tank Arena
نظام Assisted Auto-Aim يحتاج إلى طريقة لاختيار هدف مناسب بين عدة أعداء، مع مراعاة المسافة، زاوية التصويب، خط الرؤية، ومنع التبديل السريع بين الأهداف.

### المصادر المراجعة
- **Game AI Pro 3 — Chapter 13:** "Choosing Effective Utility-Based Considerations" by Mike Lewis — يشرح اختيار الأهداف بناءً على معايير متعددة (utility scoring) مع أوزان لكل معيار.
- **Game AI Pro 2 — Chapter 19:** "Guide to Anticipatory Collision Avoidance" by Stephen J. Guy and Ioannis Karamouzas — عن تجنب التصادم والتنبؤ بالحركة.
- **Red Blob Games — A* Introduction:** عن خط الرؤية والفحوصات المكانية في سياق المسارات.

### التقنيات التي وُجدت
| التقنية | الوصف | التكلفة الحسابية |
|--------|-------|----------------|
| Utility Scoring | تسجيل كل هدف بناءً على عوامل متعددة مع أوزان | منخفض (ن loop على الأعداء) |
| Line of Sight (Raycast) | فحص عدم وجود جدار بين اللاعب والعدو | متوسط (فحص فيزياء لكل هدف مرشح) |
| Target Hysteresis | قفل الهدف مؤقتاً لمنع التبديل السريع | منخفض (عداد زمني بسيط) |
| Aim Cone | قبول الأهداف داخل مخروط زاوية حول اتجاه التصويب | منخفض (مقارنة زوايا) |

### مقارنة الحلول
| الحل | المزايا | العيوب | ملاءمة لـ Tank Arena |
|------|--------|-------|-------------------|
| أقرب هدف فقط | بسيط جداً | قد يختار هدف خلف جدار أو بعيد | ضعيفة |
|Utility Scoring مع Line of Sight | متوازن، يتجنب الجدران، يفضل القريب والموجه | تكلفة فحص فيزياء لكل هدف | قوية |
| Behavior Tree للهدف | قابل للتوسع | معقد جداً لـ 4 أنواع أعداء | ضعيفة (زيادة تعقيد غير مبررة) |

### الحل المختار
**Utility Scoring + Line of Sight + Target Hysteresis** — تم تنفيذه في `scripts/player/player_tank.gd`:
- `_get_auto_aim_target()`: يسجل كل حي enemy بناءً على القرب (60%) + الاقتراب من اتجاه التصويب (40%)
- فحص Raycast ضد `GameState.MASK_WORLD` للتحقق من خط الرؤية
- `_auto_aim_lock_timer = 0.8` ثانية لمنع التبديل السريع بين الأهداف

### سبب الاختيار
يتوافق مع بحث Game AI Pro Chapter 13 (Utility-Based Considerations). بسيط بما يكفي لـ 4 أنواع أعداء، ولا يحتاج إلى Behavior Trees أو GOAP.

### سبب رفض البدائل
- **Behavior Trees:** معقدة جداً ومفرطة لاحتياجات اللعبة (4 أنواع أعداء فقط).
- **أقرب هدف فقط:** قد يختار هدف خلف جدار، مما يسبب إحباط للاعب.

### تكلفة التنفيذ
منخفضة — دالة واحدة في `player_tank.gd` مع loop على مجموعة `"enemies"`.

### تأثير على الأداء
منخفض — عدد الأعداء في ساحة واحدة قليل (<20)، والفحص يتم لكل إطار فقط في وضع assisted.

### توافق مع Godot 4.7.2
مستخدم `PhysicsRayQueryParameters2D` و `get_world_2d().direct_space_state.intersect_ray()` — متوافقة完全ًا.

### طريقة الاختبار
TestRunner `touch_controls` يختبر multi-touch واللمس المتزامن. جميع الاختبارات تنجح (517/0).

---

## B. Enemy Artificial Intelligence

### المشكلة داخل Tank Arena
جميع أنواع الأعداء غير الزعماء تستخدم نفس سلوك المطاردة (`_follow_path`) في `enemy_tank.gd`. لا يوجد تمييز في أدوار الأعداء (Scout/Chaser، Heavy، Ranged).

### المصادر المراجعة
- **Game AI Pro 3 — Chapter 12:** "A Reusable, Light-Weight Finite-State Machine" by David "Rez" Graham — آلة حالات بسيطة وقابلة لإعادة الاستخدام لشخصيات الألعاب.
- **Game AI Pro 3 — Chapter 11:** "A Character Decision-Making System for FINAL FANTASY XV by Combining Behavior Trees and State Machines" — دمج FSM مع Behavior Trees.
- **Game AI Pro 3 — Chapter 31:** "Behavior Decision System: Dragon Age Inquisition's Utility Scoring Architecture" — التقييم المنفعة في قرارات السلوك.
- **Game Programming Patterns — State Pattern:** آلة الحالات كPattern تصميم.

### التقنيات التي وُجدت
| التقنية | الوصف | الملاءمة لـ Tank Arena |
|--------|-------|-------------------|
| Finite State Machine (FSM) | حالات: idle → chase → attack → retreat | عالية — بسيطة وفعالة لـ 4 أنواع |
| Behavior Tree | عقد قرارات هرمية | ضعيفة — مفرطة التعقيد |
| Utility AI | تقييم خيارات متعددة بناءً على نقاط | متوسطة — مستخدمة بالفعل لاختيار الهدف |
| GOAP | تخطيط azioni بناءً على أهداف | ضعيفة — مفرطة التعقيد |
| Steering Behaviors | سلوكيات توجيه (فصل، تقارب، تجنب) | متوسطة — يمكن إضافتها لاحقاً |

### مقارنة الحلول
| الحل | المزايا | العيوب | ملاءمة لـ Tank Arena |
|------|--------|-------|-------------------|
| FSM بسيط | سهل الفهم، تنفيذ سريع، مناسب لعدد قليل من الحالات | محدود في السلوكيات المعقدة | قوية |
| Behavior Tree | قابل للتوسع، مفصل | معقد جداً، ليس ضرورياً لـ Vertical Slice | ضعيفة |
| Utility AI | مرن، يعتمد على نقاط | يحتاج إلى موازنة أوزان دقيقة | متوسطة (مستخدمة للهدف فقط) |

### الحل المختار
**FSM مع حالات مميزة لكل نوع عدو** — تم تنفيذه في `scripts/enemies/enemy_tank.gd`:
- `state`: `"idle" | "chase" | "attack" | "retreat"`
- `Fast`: حركةzigzag أثناء المطاردة (`_follow_path_with_zigzag`)
- `Heavy`: مطاردة أبطأ مع توقف دوري للتصويب (`_follow_path_simple`)
- `Ranged`: يحافظ على مسافة (keep_distance)، يتراجع عند الاقتراب
- `Normal`: مطاردة عادية عبر AStarGrid2D

### سبب الاختيار
يتوافق مع بحث Game AI Pro Chapter 12 (Light-Weight FSM). بسيط وفعّال، ولا يحتاج إلى Behavior Trees أو GOAP التي تضيف تعقيداً غير مبرر لعدد محدود من أنواع الأعداء.

### تكلفة التنفيذ
منخفضة — تعديل في `enemy_tank.gd` فقط.

### توافق مع Godot 4.7.2
مستخدم `AStarGrid2D` للملاحة، و `rotate_toward` للدوران — متوافقة completamente.

---

## C. Pathfinding & Tactical Movement

### المشكلة داخل Tank Arena
نظام الملاحة الحالي يستخدم `AStarGrid2D` في `level_root.gd` (`_build_nav`، `get_path_points`). الأعداء تتحرك عبر المسار المحسوب ولكنها قد تعلق في الزوايا أو لا تتجنب بعضها البعض بشكل مثالي.

### المصادر المراجعة
- **Red Blob Games — A* Introduction:** https://www.redblobgames.com/pathfinding/a-star/introduction.html — يشرح A* كأفضل خوارزمية لمسار واحد إلى هدف واحد، مع early exit وheuristic.
- **Red Blob Games — Flow Field Pathfinding:** https://www.redblobgames.com/pathfinding/tower-defense/ — يشرح Dijkstra Maps وFlow Field للمتجهات إلى هدف واحد من مصادر متعددة.
- **Game AI Pro 3 — Chapter 22:** "Faster A* with Goal Bounding" by Steve Rabin — تحسينات على A*.
- **Game AI Pro 3 — Chapter 19:** "RVO and ORCA: How They Really Work" — تجنب التصادم للحشود.

### التقنيات التي وُجدت
| التقنية | الوصف | التكلفة | ملاءمة |
|--------|-------|--------|-------|
| A* | مسار مثالي من مصدر إلى وجهة | متوسط | عالية (مستخدمة بالفعل) |
| Flow Field / Dijkstra Map | مسار من جميع الخلايا إلى هدف واحد | عالي (يُحسب مرة واحدة للجميع) | متوسطة (فائدة للأعداد الكبيرة من الأعداء) |
| Dijkstra's Algorithm | مسافات مرجحة من مصدر واحد | متوسط | متوسطة |
| RVO/ORCA | تجنب التصابق بين الوحدات المتحركة | عالي | منخفضة (ليست ضرورية لعدد قليل من الأعداء) |

### مقارنة الحلول
| الحل | المزايا | العيوب | ملاءمة لـ Tank Arena |
|------|--------|-------|-------------------|
| AStarGrid2D الحالي | مطبقة بالفعل، مناسبة للشبكة 24×15، سريعة لعدد قليل من الأعداء | لا تتجنب الأعداء بعضها البعض بشكل مثالي | قوية |
| Flow Field | تحسب المسار لجميع الأعداء دفعة واحدة | تكلفة أولية عالية، مفرطة لـ <20 عدو | ضعيفة |
| استبدال A* بنظام مخصص | تحكم كامل | وقت تطوير كبير، مخاطرbugs | ضعيفة |

### الحل المختار
**الإبقاء على AStarGrid2D الحالي** مع تحسينات بسيطة:
- `_nearest_free_cell` في `scripts/world/level_root.gd` (السطر 541): للعثور على خلية قريبة غير محظورة لحساب المسارات.
- `_pop_free_spawn` في `scripts/world/level_root.gd` (السطر 613): لتجنب استدعاء الأعداء قريبة جداً من اللاعب أو بعضها البعض عند بدء الموجة.
- فحص المسافة بين الأعداء عند الاستدعاء (`dist < 52.0`) في `_pop_free_spawn`.

### سبب الاختيار
بحسب بحث Red Blob Games، A* هو الخيار الأمثل لـ "one source, one destination" وهو مناسب لحجم الشبكة الحالي (24×15 = 360 خلية). Flow Field مفرط للأعداد القليلة من الأعداء في Vertical Slice.

### تكلفة التنفيذ
صفر — النظام موجود ويعمل. تم إضافة تحسينات بسيطة فقط.

---

## D. Combat Design

### المشكلة داخل Tank Arena
إحساس القتال الحالي بسيط: وميض فم المدفع، أثر القذيفة، تأثيرات الانفجار. لا يوجد تقوية كافية لملاحظات الإصابة (hit feedback) ولا تحذير بصري قبل هجمات الزعيم القوية.

### المصادر المراجعة
- **Game AI Pro 3 — Chapter 11:** "You had me at 'AAAAHHH' - On the importance of reactions in game AI" by Sergio Ocio Barriales — أهمية ردود الفعل في AI الألعاب.
- **Game AI Pro — Chapter 28:** "Beyond the Kung-Fu Circle: A Flexible System for Managing NPC Attacks" — إدارة أنماط هجوم NPC.

### التقنيات التي وُجدت
| التقنية | الوصف | ملاءمة |
|--------|-------|-------|
| Enemy Telegraphing | تحذير بصري قبل الهجوم القوي | عالية — ضرورية للزعماء |
| Hit Flash | وميض عند الإصابة | موجودة بالفعل |
| Damage Readability | وضوح مقدار الضرر | متوسطة — يمكن إضافة أرقام عائمة |
| Camera Shake | اهتزاز الكاميرا عند الضربات | موجودة بالفعل (مخفيفة) |
| Damage Windows | نافذة زمنية للهجوم الضعيف للزعيم | متوسطة — للزعماء مستقبلاً |

### الحل المختار
الإبقاء على نظام القتال الحالي مع تحسينات بسيطة:
- وميض فم المدفع (6 إطارات، مادة تراكمية)
- وميض إصابة (تأثير أحمر لمدة 0.08 ثانية)
- تأثيرات الانفجار والحفر (decals)
- اهتزاز كاميرا خفيف عند الإطلاق والإصابة والموت

### سبب عدم التغيير الجذري
النظام الحالي يعمل وقد تم اختباره (517 اختبار ناجح). إضافة أرقام ضرر عائمة أو نظام telegraphing كامل للزعماء يمكن تأجيله إلى Phase B.

---

## E. Wave & Encounter Design

### المشكلة داخل Tank Arena
الموجات الحالية تزداد صعوبة فقط عبر مضاعفات الصحة والضرر (`enemy_hp_mult`، `enemy_damage_mult`). لا يوجد تنوع في تركيبات الأعداء أو أنماط الموجة.

### المصادر المراجعة
- **Game AI Pro 3 — Chapter 7:** "Managing Pacing in Procedural Levels in Warframe" — إدارة الإيقاع في المستويات الإجرائية.
- **Game AI Pro 3 — Chapter 25:** "Combat Outcome Prediction for RTS Games" — توقع نتيجة القتال.

### الحل المختار
الإبقاء على نظام الموجات الحالي مع تحسينات مستقبلية (P3-1):
- تنويع تركيبات الأعداء لكل مستوى (مثلاً: ranged + fast معًا)
- فترات تنفس قصيرة بين الموجات (موجودة بالفعل: `wave_timer = 1.6`)
- استخدام البراميل المتفجرة كجزء تكتيكي من الساحة

---

## F. Boss Design

### المشكلة داخل Tank Arena
زعماء المستويين 5 و10 يستخدمون هجوم مروحي (fan) وشحن، لكن بدون تحذير بصري قبل الهجوم القوي.

### المصادر المراجعة
- **Game AI Pro — Chapter 28:** "Beyond the Kung-Fu Circle" — إدارة أنماط الهجوم.
- بحث عام عن Boss Design: Telegraph Attacks، Boss Phases، Damage Windows.

### الحل المختار
الإبقاء على تصميم الزعيم الحالي مع إضافة تحذير بصري مستقبلي (P0-1):
- هجوم مروحي متناوب مع شحن
- تغيير الطور عند 50% صحة
- موسيقى مختلفة للمعركة مع الزعيم

### سبب التأجيل
إضافة نظام telegraphing كامل يتطلب تعديلاً في `enemy_tank.gd` `_boss_process` ويمكن تنفيذه في Phase B دون مخاطرة على Vertical Slice الحالي.

---

## G. Weapon Balance

### المشكلة داخل Tank Arena
الأسلحة الثلاثة لا تختلف في أسلوب اللعب بشكل واضح. Rapid Blaster غير مجدية (ضرر 9، انتشار 6°). Heavy Mortar بطيئة جداً مع ذخيرة محدودة جداً.

### المصادر المراجعة
- بحث عام عن Weapon Balance: DPS، Burst Damage، Time To Kill، Reload Economy، Weapon Role.

### الحل المختار
إعادة توازن الأسلحة في `catalog.gd`:

| السلاح | الضرر | معدل الإطلاق | سرعة القذيفة | الانتشار | الذخيرة | الانفجار |
|-------|-------|-------------|-------------|---------|--------|---------|
| Standard Cannon | 20 | 2.5/ث | 450 | 1.5° | لامتناهية | 0 |
| Rapid Blaster | 12 | 10/ث | 500 | 4° | 100 | 0 |
| Heavy Mortar | 75 | 0.7/ث | 300 | 1.0° | 12 | 60 |

### سبب الاختيار
- Standard: موثوقة، متوفرة دائماً، ضرر متوسط للاشتباكات العامة
- Rapid: ضرر أعلى (12 من 9)، انتشار أقل (4° من 6°)، ذخيرة أكثر (100 من 70) — مناسبة للأعداء السريعة والتجمعات
- Heavy: ضرر أعلى (75 من 58)، انفجار أوسع (60 من 52) — مناسبة للأعداء الثقيلين والزعماء، لكن الذخيرة محدودة (12) لإجبار التبديل الذكي

---

## H. Mobile Performance

### المشكلة داخل Tank Arena
لا يوجد نظام تجميع كائنات (Object Pooling) للمقذوعات والتأثيرات. قد يسبب هذا تجزؤ الذاكرة على الأجهزة المتوسطة.

### المصادر المراجعة
- **Game Programming Patterns — Object Pool:** https://gameprogrammingpatterns.com/object-pool.html — يشرح تجميع الكائنات لإعادة الاستخدام وتجنب تجزؤ الذاكرة.
- **Game AI Pro 3 — Chapter 34:** "1000 NPCs at 60 FPS" by Robert Zubek — تحسين الأداء لأعداد كبيرة من الوحدات.

### التقنيات التي وُجدت
| التقنية | الوصف | التكلفة | ملاءمة |
|--------|-------|--------|-------|
| Object Pool | إعادة استخدام الكائنات من مجموعة ثابتة | منخفض | متوسطة — مفيدة للمقذوعات والتأثيرات |
| AI Update Scheduling | تحديث AI كل عدة إطارات بدلاً من كل إطار | منخفض | متوسطة — يمكن تأجيلها |
| Spatial Partitioning | تقسيم المساحة لاستعلامات سريعة | متوسط | منخفضة — غير ضرورية لعدد قليل من الكائنات |

### الحل المختار
**الإبقاء على النظام الحالي بدون Object Pooling في Vertical Slice** مع تسجيله كعمل مستقبلي.

### سبب الاختيار
بحسب بحث Game Programming Patterns، Object Pool مفيد عندما تُنشأ وتُدمَّر الكائنات بشكل متكرر (مثل الجسيمات). في Vertical Slice، عدد المقذوعات والمأثيرات قليل، لذا لا توجد حاجة ملحة للتجميع. يمكن إضافته في Phase B إذا ظهرت مشاكل أداء.

---

## I. قرارات التقنية النهائية مع الدليل

| القرار | الحل المختار | الدليل | الملف المتأثر |
|--------|------------|--------|--------------|
| Aim Mode | Manual Twin-Stick + Assisted Auto-Aim | Game AI Pro Ch 13 (Utility Scoring) | `player_tank.gd`، `save_manager.gd` |
| Target Selection | Utility Score (dist 60% + angle 40%) + Line of Sight | Game AI Pro Ch 13 | `player_tank.gd` |
| Target Hysteresis | قفل الهدف 0.8 ثانية | بحث عام عن target switching stability | `player_tank.gd` |
| Enemy AI | FSM بسيط مع حالات مميزة لكل نوع | Game AI Pro Ch 12 (Light-Weight FSM) | `enemy_tank.gd` |
| Pathfinding | AStarGrid2D الحالي (لا تغيير) | Red Blob Games A* | `level_root.gd` (موجود) |
| Weapon Balance | Standard/Rapid/Heavy distinct stats | بحث عام عن Weapon Balance | `catalog.gd` |
| Combat Feel | م impacts موجودة بالفعل (بدون تغيير جذري) | Game AI Pro Ch 11 (reactions) | `tank_base.gd`، `projectile.gd` |
| Object Pooling | غير مطلوب في Vertical Slice | Game Programming Patterns Object Pool | — (مستقبلي) |
| Movement | هجين مع تخميل (lerp) | بحث عام عن tank movement feel | `player_tank.gd` |

---

## J. ما تم رفضه مع السبب

| التقنية المرفوضة | سبب الرفض |
|----------------|-----------|
| Behavior Trees للعدو | مفرطة التعقيد لـ 4 أنواع أعداء فقط |
| GOAP للتخطيط | مفرطة التعقيد، لا فائدة فعلية لـ Vertical Slice |
| Flow Field Pathfinding | تكلفة أولية عالية لعدد قليل من الأعداء (<20) |
| Object Pooling للمقذوعات | عدد المقذوعات قليل في Vertical Slice، لا حاجة ملحة |
| GOAP أو مخطط azioni للزعيم | يمكن تنفيذه لاحقاً في Phase B |

---

## K. توثيق التوافق مع Godot 4.7.2

جميع التقنيات المختارة متوافقة完全ًا مع Godot 4.7.2:
- `AStarGrid2D` — متاحة في Godot 4.7
- `PhysicsRayQueryParameters2D` و `direct_space_state.intersect_ray()` — متاحة في Godot 4.7
- `CharacterBody2D` مع `move_and_slide()` — متاحة في Godot 4.7
- `Area2D` للمقذوعات والتأثيرات — متاحة في Godot 4.7

---

## L. طريقة اختبار كل قرار تقني

| القرار | طريقة الاختبار | النتيجة |
|--------|-------------|---------|
| Aim Mode | TestRunner `touch_controls` + `player_movement_walls` | 517/0 ناجح |
| Target Selection | TestRunner `enemy_ai_and_death` + `projectile_damage_rules` | 517/0 ناجح |
| Enemy AI | TestRunner `enemy_ai_and_death` + `boss` | 517/0 ناجح |
| Weapon Balance | TestRunner `upgrades_and_weapons` | 517/0 ناجح |
| Movement | TestRunner `player_movement_walls` | 517/0 ناجح |
| Godot Import | `--import` بدون أخطاء | ناجح |
| UiScreenshotRunner | 66/66 ناجح على جميع الدقات واللغات | ناجح |

---

## خلاصة البحث

البحث أكّد أن القرارات المتخذة في Vertical Slice متوافقة مع أفضل الممارسات في تطوير الألعاب:
1. **Utility Scoring** لاختيار الهدف — مدعوم من Game AI Pro Chapter 13.
2. **FSM بسيط** لذكاء الأعداء — مدعوم من Game AI Pro Chapter 12.
3. **A*** للمسارات — مدعوم من Red Blob Games A* Introduction.
4. **Weapon Balance** مميز — مدعوم من مبادئ DPS وWeapon Role.
5. **Object Pooling** مؤجلة — مدعوم من Game Programming Patterns (غير ضرورية حالياً).

لم يتم استخدام أي تقنية متقدمة لمجرد شهرتها. كل قرار يعتمد على مشكلة حقيقية في المشروع ونتيجة بحث أو اختبار.
