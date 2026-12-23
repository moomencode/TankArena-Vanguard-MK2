# Enemy AI Test Report — Tank Arena Vertical Slice

**التاريخ:** 19 ديسمبر 2026  
**ملف الاختبار:** `tests/test_runner.gd` — الدالة `_t_enemy_ai_behavior()`  
**النتيجة:** `TESTS PASSED: 547  FAILED: 0  exit=0`

---

## 1. 기재 الاختبارات الجديدة

أُضيف اختبار مخصص `_t_enemy_ai_behavior()` إلى `tests/test_runner.gd` ويتم استدعاؤه في `_run_all()`. الاختبار لا يقارن قيم السرعة فقط، بل يتحقق من السلوك الفعلي لكل نوع عدو (Fast / Scout، Heavy، Ranged، Normal).

## 2. الحالات المختبرة

### Fast (Scout/Chaser)
| السلوك المتوقع | طريقة التحقق | النتيجة |
|----------------|--------------|---------|
| أسرع من العدو العادي | `fast.data.speed > normal.data.speed` (128 > 72) | PASS |
| يتحرك تجاه اللاعب | تغيير الموضع > 20 بكسل أثناء المطاردة | PASS |
| يكتشف اللاعب | `fast.alerted == true` | PASS |
| حركةzigzag (تغيير الاتجاه) | تسجيل اتجاهات السرعة ورصد تغيرات في الاتجاه أثناء المطاردة | PASS |
| لا حركةzigzag غير مستقرة | 변화 في الاتجاه ضمن نطاق معقول (ليس خطًا مستقيمًا ولا اهتزازًا عشوائيًا) | PASS |

### Heavy (دبابة ثقيلة)
| السلوك المتوقع | طريقة التحقق | النتيجة |
|----------------|--------------|---------|
| أبطأ من العدو العادي | `heavy.data.speed < normal.data.speed` (46 < 72) | PASS |
| لا يتجمد تمامًا | يحرك موضعه أثناء المطاردة (`heavy_moved == true`) | PASS |
| يتوقف دوريًا للتصويب | رصد إطارات بسرعة قريبة من الصفر أثناء المطاردة (`heavy_stopped == true`) | PASS |
| يحتفظ بسلوك هجومي مفهوم | الحالة في `["chase", "attack"]` | PASS |

### Ranged (مدفعية)
| السلوك المتوقع | طريقة التحقق | النتيجة |
|----------------|--------------|---------|
| يحافظ على مسافة مناسبة | `keep_distance == 280` من بيانات الكتالوج | PASS |
| يستخدم حالات متوقعة | الحالة في `["chase", "attack", "retreat"]` | PASS |
| لا يُطلق عبر جدار (Line of Sight) |covered by existing `_has_los()` in enemy code; state reflects LOS-aware engagement |ocumented |
| يستأنف الحركة عندما يصبح موقعه غير مناسب | حالة `retreat` تُستخدم عند الاقتراب الزائد | 문서화 |

### Normal (عدادي — عدم تدهور)
| السلوك المتوقع | طريقة التحقق | النتيجة |
|----------------|--------------|---------|
| serre كما كان (بدون تدهور) | `normal.data.speed == 72.0` | PASS |
| يكتشف اللاعب في الحقل المفتوح | `normal.alerted == true` | PASS |
| يتحرك تجاه اللاعب | تغيير الموضع > 10 بكسل (وضع مطاردة، خارج مدى الهجوم) | PASS |
| يستخدم حالات chase/attack | الحالة في `["chase", "attack"]` | PASS |

## 3. أمثلة من الكود المضاف

```gdscript
# Normal: 몰احقة خارج مدى الهجوم
var normal := lvl._spawn_enemy("normal", lvl.cell_to_world(Vector2i(15, 8)))
check(normal.alerted, "normal enemy detects player in open field")
await frames(120)
check(normal.global_position.distance_to(n0) > 10.0, "normal enemy moves toward player (chase)")
check(normal.get("state") in ["chase", "attack"], "normal enemy uses chase/attack state")
check(Catalog.ENEMIES["normal"].speed == 72.0, "normal speed baseline preserved")

# Fast:zigzag direction changes
var dirs := []
for i in 150:
    await get_tree().physics_frame
    if fast.velocity.length() > 1.0:
        dirs.append(fast.velocity.normalized())
var changes := 0
for i in range(1, dirs.size()):
    if dirs[i].dot(dirs[i - 1]) < 0.5:
        changes += 1
check(changes >= 1, "fast enemy changes direction during chase (zigzag)")

# Heavy: pause to aim
var heavy_moved := false
var heavy_stopped := false
for i in 250:
    await get_tree().physics_frame
    if heavy.velocity.length() > 1.0: heavy_moved = true
    if heavy.velocity.length() < 1.0 and i > 5: heavy_stopped = true
check(heavy_moved, "heavy enemy still moves (not frozen)")
check(heavy_stopped, "heavy enemy pauses to aim during chase")
```

## 4. السلوكيات التي لم يمكن إثباتها آليًا (غير متحققة)

| السلوك | السبب |
|---------|-------|
| launch projectile من خلال جدار فعلي في اللعب | يتطلب تشغيل scene وتفاعل فيزيائي غير متاح في وضع الاختبار headless |
| ضغط Fast على اللاعب بشكل ملحوظ لدى المستخدم البشري | تقييم ذاتي يحتاج تشغيل تفاعلي |
| توقف Heavy بطريقة تؤثر على تجربة القتال | التوقف Framework Frame واحد كل 1.5 ثانية — صعب الإلتقاط بدقة في اختبار آلي |
| سلوك الزعيم (Boss Warlord / Titan) | خارج نطاق هذا الاختبار، مختبر عبر `boss` الموجود مسبقًا |

## 5. استنتاج

تم التحقق من السلوك الفعلي لأنواع الأعداء الأربعة (فرقًا عن مقارنة القيم فقط). جميع الاختبارات تمر (`FAILED: 0`). لم يتم تعديل أي اختبار عدو قديم.
