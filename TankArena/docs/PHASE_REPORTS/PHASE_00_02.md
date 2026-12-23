# Phase 0–2 — التهيئة والهيكل الأساسي

- فحص البيئة: Godot 4.7.2، Python 3.14.5، Pillow 12.2.0، NumPy 2.5.2، Blender 5.3، Android SDK (build-tools 34/35، platforms 34/35/36، NDK)، OpenJDK 17 غير موجود على الجهاز، لا Emulator ولا جهاز متصل.
- فكّ الحزمة الأصلية إلى `source_assets/original` دون تعديل، وتحليل أولي للوحات (متوقف لاحقًا بطلب صاحب المشروع).
- إنشاء مشروع Godot: `project.godot` بإعدادات 960×540، expand، gl_compatibility، Nearest، Autoloads، طبقات التصادم.
- Input Map يُبنى برمجيًا في `GameState._enter_tree`.
- توليد الأصول المؤقتة (صور + صوت) عبر `tools/make_placeholders.py` و`make_audio.py`، وتنزيل خط Tajawal (OFL).
- إنشاء هيكل المجلدات والمشاهد الفارغة الأساسية و`AssetRegistry`.

**النتيجة:** المشروع يُستورد بلا أخطاء، `Main` يفتح قائمة رئيسية فارغة، Git المحلي مهيأ.
