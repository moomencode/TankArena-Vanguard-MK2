# Godot TileMap MCP Setup Report — Tank Arena

**التاريخ:** 19 ديسمبر 2026  
**المشروع:** Tank Arena — Godot 4.7.2 Stable  
**الأداة:** godot-tilemap-mcp v2.0.0  
**مستودع المصدر:** https://github.com/Ekaitzsegurola/godot-tilemap-mcp  
**رخصة:** MIT

---

## 1. التثبيت والبناء

| الخطوة | الأمر | النتيجة |
|--------|-------|---------|
| استنساخ المستودع | `git clone https://github.com/Ekaitzsegurola/godot-tilemap-mcp.git` | ✅ نجح |
| مسار التثبيت | `D:\TANK_ARENA_\tools\godot-tilemap-mcp` | ✅ تم |
| تثبيت التبعيات | `npm install` | ✅ نجح (147 حزمة) |
| البناء | `npm run build` (tsc + copy-assets) | ✅ نجح |
| ملف التفيذي | `dist/cli.js` | ✅ موجود (12,044 بايت) |
| إصدار Node.js | `node --version` → v24.16.0 | ✅ متوافق (المطلوب: 22+) |

---

## 2. تشخيص المشروع (doctor)

**الأمر:**
```
node dist/cli.js doctor --project "D:\TANK_ARENA_\TankArena"
```

**النتيجة:**
```json
{
  "ok": true,
  "project": "D:\\TANK_ARENA_\\TankArena",
  "godot_bridge": null,
  "profile": null,
  "scenes": 0,
  "layers": 0
}
```

**التحليل:** MCP يعمل ويتصل بنجاح، لكنه يجد 0 مشاهد و0 طبقات. السبب: Tank Arena ينشئ طبقات `TileMapLayer` برمجيًا في وقت التشغيل عبر `level_root.gd` (`_build_layers()` السطر 156-187)، ولا يُخزنها كعقد `TileMapLayer` في ملفات `.tscn`. الأداة MCP تتطلب مشاهد `.tscn` تحتوي على عقد `TileMapLayer` محددة محفوظة على القرص.

---

## 3. قائمة المشاهد وطبقات البلاط (list)

**الأمر:**
```
node dist/cli.js list --project "D:\TANK_ARENA_\TankArena"
```

**النتيجة:** `[]` (قائمة فارغة)

**السبب:** لا توجد ملفات `.tscn` تحتوي على عقد `TileMapLayer` في المشروع. جميع الطبقات تُنشأ برمجيًا:
- `GroundLayer` (terrain atlas)
- `PathOverlayLayer` (terrain atlas)
- `ShoreLayer` (water_bank sheet)
- `CliffLayer` (cliff autotile sheet)
- `StaticObstacleLayer` (walls atlas)

---

## 4. أدوات MCP المتاحة

الأدوات المسجلة في الخادم (من README):

### الاكتشاف والتشخيص
| الأداة | الغرض | الحالة |
|--------|-------|--------|
| `tilemap_doctor` | تشخيص المشروع والملفات والمشهد والمراجع | ✅ متاح |
| `list_tilemaps` | العثور على المشاهد والإبلاغ عن الطبقات والعدد والحدود وTileSets | ✅ متاح (أعاد قائمة فارغة) |
| `inspect_tilemap` | تفحص مراجعة المشهد والطبقات والخلايا وملخصات TileSet الدلالية | ✅ متاح |
| `inspect_tileset` | كتالوج TileSet خارجي أو مضمن | ✅ متاح |

### المشاهدة والتحليل
| الأداة | الغرض | الحالة |
|--------|-------|--------|
| `find_tiles` | البحث بالنص أو المصدر أو التضاريس أو البيانات المخصصة أو الفيزياء أو الملاحة؛ يعيد ورقة تلامس | ✅ متاح |
| `read_tiles` | فك ترميز الخلايا مع قيود المنطقة والاستجابة | ✅ متاح |
| `render_tilemap_image` | عرض الطبقات المرئية من أطلساتها كملف PNG | ✅ متاح |
| `analyze_tilemap` | قياس التنوع والإंटروبيا والتكرار والمسارات والعزلة والمراجع غير الصالحة | ✅ متاح |
| `extract_tilemap_pattern` | تحويل منطقة مؤلفة إلى طابع ASCII قابل لإعادة الاستخدام ولوحة ألوان | ✅ متاح |

### الإنشاء التراكمي الآمن
| الأداة | الغرض | الحالة |
|--------|-------|--------|
| `preview_tilemap_edit` | التحقق من الوصفة وإرجاع فرقًا مرئيًا مقفلًا بالتعديل | ✅ متاح |
| `apply_tilemap_edit` | تطبيقpreview بشكل ذري | ✅ متاح |
| `undo_tilemap_edit` | التراجع إذا لم يلمس المشهد أي تغيير لاحق | ✅ متاح |
| `discard_tilemap_edit` | إزالة الملفات المؤقتة للمعاملة غير المطبقة أو الملغاة | ✅ متاح |

---

## 5. تباين البنية المعمارية (م 발견 حاسم)

| البند | Tank Arena الحالي | متطلب MCP |
|--------|------------------|-----------|
| تخزين الطبقات | برمجيًا في `level_root.gd` | ملفات `.tscn` مع عقد `TileMapLayer` |
| TileSets | تُنشأ برمجيًا من أطلسات PNG | ملفات `.tres` أو موارد مضمنة في `.tscn` |
| بيانات الخريطة | JSON في `resources/levels/` | `tile_map_data` في `.tscn` |
| قابلية الفحص بواسطة MCP | ❌ غير قابلة | ✅ قابلة |

**الاستنتاج:** MCP مثبت ومُنشأ ويعمل تقنيًا، لكنه لا يمكنه تفحص خرائط Tank Arena الحالية لأن الطبقات تُنشأ برمجيًا وليست محفوظة في `.tscn`. لكي يعمل MCP مع Tank Arena، يحتاج المشروع إلى:
1. مشاهد `.tscn` تحتوي على عقد `TileMapLayer` مع موارد `TileSet` مضمنة أو مُشار إليها
2. أو ملفات `.tres` لـ TileSets يمكن لـ `inspect_tileset` كتالوجها

---

## 6. إعداد MCP لخادم Kilo Code

**ملف التكوين المقترح:**
```json
{
  "mcpServers": {
    "godot-tilemap": {
      "command": "node",
      "args": [
        "D:\\TANK_ARENA_\\tools\\godot-tilemap-mcp\\dist\\cli.js",
        "mcp",
        "--project",
        "D:\\TANK_ARENA_\\TankArena"
      ]
    }
  }
}
```

**ملاحظة:** هذا التكوين لم يُضاف إلى إعدادات Kilo Code لأن الأداة لا تجد أي طبقات بلاط في المشروع الحالي. يجب إضافته بعد إنشاء مشاهد `.tscn` متوافقة مع MCP.

---

## 7. الملفات المُنشأة أو المُعدَّلة

| الملف | المسار | الوصف |
|-------|--------|-------|
| مستودع MCP | `D:\TANK_ARENA_\tools\godot-tilemap-mcp/` | نسخة محلية من godot-tilemap-mcp |
| تقرير الإعداد | `D:\TANK_ARENA_\TankArena\reports\map_toolchain\GODOT_TILEMAP_MCP_SETUP_REPORT.md` | هذا التقرير |
| مشهد اختبار MCP | `D:\TANK_ARENA_\TankArena\scenes\levels\Map_Toolchain_Test.tscn` | مشهد `.tscn` مع 5 طبقات `TileMapLayer` وموارد `TileSet` مضمنة (أول مشهد يُكتشف بواسطة MCP) |

**لم يتم تعديل أي ملف موجود في مشروع Tank Arena.** تم إنشاء ملف جديد فقط.

---

## 8. نتائج اختبار MCP على المشهد التجريبي

| الأمر | النتيجة | الملاحظات |
|-------|---------|-----------|
| `list` | ✅ وجد مشهدًا واحدًا | 5 طبقات TileMapLayer مكتشفة |
| `inspect_tilemap` | ⚠️ جزئيًا | trouv les couches mais 0 sources/tiles في TileSet المضمن (مشكلة تنسيق .tscn اليدوي) |
| `render_tilemap_image` | ⚠️ جزئيًا | أنتج PNG 16×16 instead of المتوقع (نفس مشكلة تنسيق TileSet) |
| `analyze_tilemap` | غير مختبر | يحتاج إلى scen مهيأ بشكل صحيح |
| `preview_tilemap_edit` | غير مختبر | يحتاج إلى scen مهيأ بشكل صحيح |

**الاستنتاج:** MCP يعمل تقنيًا ويكتشف المشاهد التي تحتوي على عقد `TileMapLayer`. مشكلة تنسيق ملف `.tscn` اليدوي تحتاج إلى تصحيح (أو إنشاء المشهد بواسطة Godot نفسه بدلاً من الإنشاء اليدوي).

---

## 9. الخطوات التالية الموصى بها

1. إنشاء ملف `.tres` لـ TileSet بدلاً من الموارد المضمنة في `.tscn` (أسهل في الصيانة والتفحص بواسطة MCP)
2. إضافة ملف تعريف مشروع `.godot-tilemap-mcp.json` للأدوار الطبقية والطبقات المحمية
3. اختبار أدوات MCP على المشهد التجريبي بعد إصلاح تنسيق TileSet
4. إنشاء خريطة `Map_Toolchain_Test` كمشهد `.tscn` متوافق مع MCP
5. إضافة MCP configuration إلى Kilo Code بعد توافر مشاهد `.tscn` صالحة
