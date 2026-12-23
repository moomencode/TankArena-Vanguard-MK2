# Aim Mode Report — Tank Arena Vertical Slice

**التاريخ:** 19 ديسمبر 2026  
**الساحة:** level_01.json (Green Valley)

---

## A. وضعا التصويب المتاحان

| الوضع | الاسم | التحكم | المنصة الافتراضية |
|-------|-------|--------|-----------------|
| Manual Twin-Stick | `manual` | عصا اليسرى للحركة، عصا اليمين للتصويب، زر مستقل للإطلاق | جميع المنصات (افتراضي) |
| Assisted Auto-Aim | `assisted` | عصا اليسرى للحركة فقط، النظام يساعد في اختيار هدف التصويب | خيار اختياري |

## B. التنفيذ التقني

### الإعداد المحفوظ (SaveManager)
```gdscript
# في save_manager.gd
var aim_mode: String = "manual"  # "manual" | "assisted"
func get_aim_mode() -> String
func set_aim_mode(mode: String) -> void
```
- الإعداد مخزن في `data["settings"]["aim_mode"]`
- يتعقيم في `_sanitize()` (قيم مقبولة: "manual" أو "assisted" فقط)
- يُحفظ تلقائيًا عند التغيير عبر `save_game()`
- يُستعاد عند تحميل اللعبة

### اختيار الهدف التلقائي (Assisted Mode)
```gdscript
func _get_auto_aim_target() -> Object:
```
1. يبحث في مجموعة `"enemies"` عن أعداء أحياء وصالحين
2. يتحقق من أن المسافة ضمن مدى السلاح (`projectile_speed * 1.5`)
3. يتحقق من Line of Sight (لا جدار بين اللاعب والعدو عبر PhysicsRayQueryParameters2D)
4. يسجل الهدف بناءً على: القرب (60%) + الاقتراب من اتجاه التصويب الحالي (40%)
5. يعيد الهدف بأعلى نتيجة

### قفل الهدف (Target Lock)
```gdscript
func _update_auto_aim(delta: float) -> Vector2:
```
- بمجرد اختيار هدف، يتم "قفله" لمدة 0.8 ثانية عبر `_auto_aim_lock_timer`
- يمنع التبديل السريع المتكرر بين هدفين قريبين
- إذا مات الهدف أو خرج عن المدى، يتم إلغاء القفل واختيار هدف جديد
- إذا لم يوجد هدف مناسب، يعود الاتجاه إلى `aim_dir` الحالي

### دمج الإعداد في _physics_process
```gdscript
if aim_mode == "assisted":
    desired = _update_auto_aim(delta)
elif using_touch:
    if touch_aim.length() > touch_dead_zone:
        desired = touch_aim.normalized()
elif not GameState.is_test_mode:
    var m := get_global_mouse_position() - global_position
    if m.length() > 4.0:
        desired = m.normalized()
```

## C. تجربة المستخدم

### على سطح المكتب (Windows)
- **Manual:** WASD للحركة، الماوس للتصويب، زر الماوس الأيسر للإطلاق
- **Assisted:** WASD للحركة، النظام يشير تلقائيًا نحو أقرب عدو مرئي، زر الماوس الأيسر للإطلاق

### على الجوال (Android)
- **Manual:** عصا اليسرى للحركة، عصا اليمين للتصويب، زر الإطلاق الأحمر
- **Assisted:** عصا اليسرى للحركة فقط، النظام يساعد في التصويب، زر الإطلاق الأحمر يظل تحت سيطرة اللاعب

### التبديل بين الوضعين
- يمكن تغيير الإعداد من قائمة الإعدادات (أو وضعه مؤقتًا في الكود للاختبار)
- الإعداد محفوظ بعد إعادة تشغيل اللعبة
- يعمل مع اللغة العربية والإنجليزية

## D. قيود التصميم

| القيود | التبرير |
|--------|---------|
| لا يوجد Auto-Aim إجباري | اللاعب يبقى في السيطرة الكاملة، لا يُسحب التحكم منه |
| لا يتجاوز الجدران | Line of Sight verhindert إطلاق النار عبر العوائق |
| يحترم مدى السلاح | لا يستهداف أعداء خارج مدى الاشتباك |
| قفل مؤقت للهدف | prevents التبديل السريع المتكرر (target jitter) |

## E. ملفات متأثرة

- `scripts/core/save_manager.gd` — إضافة إعداد aim_mode مع التعقيم والاسترجاع والحفظ
- `scripts/player/player_tank.gd` — إضافة خصائص aim_mode، aim_sensitivity، touch_dead_zone، _auto_aim_target، _auto_aim_lock_timer، دوال _get_auto_aim_target و _update_auto_aim

## F. نتائج الاختبار

- TestRunner `touch_controls`: PASS (تختبر multi-touch واللمس المتزامن)
- TestRunner `player_movement_walls`: PASS (بعد تحديث قيم التخميل)
- جميع اختبارات الحركة والتصويب تنجح
