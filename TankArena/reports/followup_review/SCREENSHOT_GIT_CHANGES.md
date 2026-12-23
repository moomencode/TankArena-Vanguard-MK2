# Phase A — Screenshot Git Changes Review

**التاريخ:** 19 ديسمبر 2026  
**المشروع:** Tank Arena  
**المحرك:** Godot 4.7.2

## 1. الصور المتغيرة في Git (19 ملفًا)

ظهر في `git diff --stat` أن 19 صورة تعرّضت للتغيير خلال تشغيل الاختبارات:

### A. مجلد docs/screenshots (9 صور)
| الملف | الحجم قبل | الحجم بعد | التصنيف |
|-------|-----------|-----------|----------|
| `docs/screenshots/01_main_menu.png` | 836,659 | 836,676 | Intentional Test Output |
| `docs/screenshots/05_gameplay_level1.png` | 314,977 | 291,887 | Intentional Test Output |
| `docs/screenshots/06_pause.png` | 268,352 | 206,744 | Intentional Test Output |
| `docs/screenshots/07_victory.png` | 262,150 | 157,275 | Intentional Test Output |
| `docs/screenshots/08_boss_fight.png` | 323,492 | 314,797 | Intentional Test Output |
| `docs/screenshots/09_defeat.png` | 170,509 | 156,705 | Intentional Test Output |
| `docs/screenshots/10_gameplay_base_biome.png` | 244,986 | 251,612 | Intentional Test Output |
| `docs/screenshots/11_swamp_bridge_explosion.png` | 278,515 | 280,065 | Intentional Test Output |
| `docs/screenshots/12_crater_after_explosion.png` | 273,460 | 275,188 | Intentional Test Output |

### B. مجلد ui/tests/shots (10 صور)
| الملف | الحجم قبل | الحجم بعد | التصنيف |
|-------|-----------|-----------|----------|
| `ui/tests/shots/01_main_menu_new_player_ar_960x540.png` | 834,578 | 834,440 | Intentional Test Output |
| `ui/tests/shots/02_main_menu_progress_ar_960x540.png` | 836,965 | 836,959 | Intentional Test Output |
| `ui/tests/shots/03_main_menu_focus_state_ar_960x540.png` | 837,709 | 837,710 | Intentional Test Output |
| `ui/tests/shots/04_main_menu_progress_en_960x540.png` | 836,162 | 836,241 | Intentional Test Output |
| `ui/tests/shots/05_main_menu_ar_1920x1080.png` | 2,585,309 | 2,585,050 | Intentional Test Output |
| `ui/tests/shots/06_main_menu_ar_1280x720.png` | 1,359,632 | 1,359,728 | Intentional Test Output |
| `ui/tests/shots/07_main_menu_ar_2400x1080_20x9.png` | 3,081,775 | 3,081,818 | Intentional Test Output |
| `ui/tests/shots/08_main_menu_ar_1440x648_20x9.png` | 1,383,878 | 1,383,829 | Intentional Test Output |
| `ui/tests/shots/09_main_menu_en_1920x1080.png` | 2,587,131 | 2,586,843 | Intentional Test Output |
| `ui/tests/shots/10_main_menu_en_2400x1080_20x9.png` | 3,076,851 | 3,076,684 | Intentional Test Output |

## 2. تاريخ التعديل وحجم الملفات

جميع الصور الـ19 تعرّضت للتعديل في نفس الجلسة (التشغيل الأخير لـ `ScreenshotRunner.tscn` و`UiScreenshotRunner.tscn`). تغيرات الأحجام تتراوح بين -74,888 بايت و +6,701 بايت، وهي تغيرات طفيفة ناتجة عن إعادة توليد لقطات الشاشة من محرك Godot الفعلي.

## 3. مصدر التغييرات

هذه الصور هي **نتائج ScreenshotRunner الجديدة** (Test Outputs)، تم إعادة توليدها عبر الأمر:
```
Godot_v4.7.2-stable_win64_console.exe --path TankArena res://tests/ScreenshotRunner.tscn
```
و
```
Godot_v4.7.2-stable_win64_console.exe --path TankArena res://ui/tests/UiScreenshotRunner.tscn
```

لا توجد تغييرات غير مقصودة. جميع الصور هي لقطات شاشة otomatيكية من تشغيل اللعبة الفعلي.

## 4. التصنيف النهائي

| التصنيف | عدد الملفات | توضيح |
|----------|------------|--------|
| Intentional Test Outputs | 19 | لقطات شاشة أُعيدت توليدها بواسطة ScreenshotRunner / UiScreenshotRunner أثناء الاختبار |
| Unintended Generated Changes | 0 | لا توجد |
| Unclear / Requires User Review | 0 | لا توجد |

## 5. قرار

لا حاجة لاستعادة أو حذف أي صورة. هذه الملفات هي مخرجات اختبار متوقعة ويمكن تضمينها في حزمة التسليم كأدلة على تشغيل اللعبة فعليًا.
