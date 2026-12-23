extends Node
## Tiny localization helper (Arabic default, English optional). Autoload "Loc".
## Keyboard/mouse hints and touch hints are kept as separate keys so touch mode
## never shows keyboard shortcuts (WASD / mouse / Esc).

signal language_changed

var lang: String = "ar"

const S: Dictionary = {
	# main menu
	"game_title": {"ar": "ساحة الدبابات", "en": "TANK ARENA"},
	"tagline": {"ar": "معركة دبابات من الأعلى", "en": "Top-down tank combat"},
	"play": {"ar": "ابدأ اللعب", "en": "Play"},
	"levels": {"ar": "المراحل", "en": "Levels"},
	"upgrades": {"ar": "التطويرات", "en": "Upgrades"},
	"settings": {"ar": "الإعدادات", "en": "Settings"},
	"quit": {"ar": "خروج", "en": "Quit"},
	"back": {"ar": "رجوع", "en": "Back"},
	"continue_level": {"ar": "متابعة المرحلة", "en": "Continue"},
	"coins": {"ar": "العملات", "en": "Coins"},
	"commander": {"ar": "القائد", "en": "Commander"},
	"campaign_level": {"ar": "مستوى الحملة", "en": "Campaign Level"},
	"current_level": {"ar": "المرحلة الحالية", "en": "Current Level"},
	"campaign_progress": {"ar": "تقدم الحملة", "en": "Campaign Progress"},
	"not_completed": {"ar": "غير مكتملة", "en": "Not completed"},
	"sound": {"ar": "الصوت", "en": "Sound"},
	# level select
	"level_select": {"ar": "اختر المرحلة", "en": "Select Level"},
	"level": {"ar": "مرحلة", "en": "Level"},
	"locked": {"ar": "مغلقة", "en": "Locked"},
	"level_1": {"ar": "الوادي الأخضر", "en": "Green Valley"},
	"level_2": {"ar": "دروب الغابة", "en": "Forest Trails"},
	"level_3": {"ar": "معبر المستنقع", "en": "Swamp Crossing"},
	"level_4": {"ar": "ساحة الأشجار", "en": "Timber Yard"},
	"level_5": {"ar": "عرين أمير الحرب", "en": "Warlord's Den"},
	"level_6": {"ar": "البوابة العسكرية", "en": "Military Gate"},
	"level_7": {"ar": "مستودع الذخيرة", "en": "Ammo Depot"},
	"level_8": {"ar": "ساحة الرادار", "en": "Radar Yard"},
	"level_9": {"ar": "القلعة الحديدية", "en": "Iron Fortress"},
	"level_10": {"ar": "قاعدة التايتن", "en": "Titan Base"},
	"boss_level": {"ar": "زعيم", "en": "BOSS"},
	# hud
	"objective": {"ar": "الهدف", "en": "Objective"},
	"objective_clear": {"ar": "اقضِ على كل الأعداء", "en": "Destroy all enemies"},
	"objective_boss": {"ar": "اهزم الزعيم", "en": "Defeat the boss"},
	"wave": {"ar": "الموجة", "en": "Wave"},
	"enemies": {"ar": "الأعداء", "en": "Enemies"},
	"kills": {"ar": "مدمَّر", "en": "Kills"},
	"ammo": {"ar": "الذخيرة", "en": "Ammo"},
	"infinite": {"ar": "∞", "en": "∞"},
	"hp": {"ar": "الصحة", "en": "HP"},
	"shield": {"ar": "الدرع", "en": "Shield"},
	# pause / results
	"paused": {"ar": "إيقاف مؤقت", "en": "Paused"},
	"resume": {"ar": "استئناف", "en": "Resume"},
	"restart": {"ar": "إعادة المرحلة", "en": "Restart"},
	"main_menu": {"ar": "القائمة الرئيسية", "en": "Main Menu"},
	"victory": {"ar": "انتصار!", "en": "VICTORY!"},
	"defeat": {"ar": "خسرت الدبابة", "en": "TANK DESTROYED"},
	"reward": {"ar": "المكافأة", "en": "Reward"},
	"next_level": {"ar": "المرحلة التالية", "en": "Next Level"},
	"retry": {"ar": "حاول مرة أخرى", "en": "Retry"},
	"stars": {"ar": "النجوم", "en": "Stars"},
	"level_complete": {"ar": "أكملت المرحلة", "en": "Level complete"},
	"campaign_complete": {"ar": "أكملت الحملة كلها!", "en": "Campaign complete!"},
	# results breakdown (all values come from SaveManager / result data)
	"time": {"ar": "الوقت", "en": "Time"},
	"seconds_unit": {"ar": "ث", "en": "s"},
	"enemies_destroyed": {"ar": "الأعداء المدمَّرون", "en": "Enemies destroyed"},
	"level_reward": {"ar": "مكافأة المرحلة", "en": "Level reward"},
	"collected_coins": {"ar": "العملات المجمّعة", "en": "Collected coins"},
	"coins_granted": {"ar": "الممنوح فعليًا", "en": "Coins granted"},
	"replay_status": {"ar": "حالة الإعادة", "en": "Replay status"},
	"first_clear_note": {"ar": "أول إكمال — مُنحت المكافأة", "en": "First clear — reward granted"},
	"replay_no_bonus": {"ar": "إعادة المرحلة — لا مكافأة إضافية", "en": "Replay — no bonus reward"},
	"rewards": {"ar": "المكافآت", "en": "Rewards"},
	"no_rewards": {"ar": "لا مكافآت", "en": "No rewards"},
	"defeat_hint": {"ar": "أعد المحاولة أو طوّر دبابتك من الورشة.", "en": "Try again, or upgrade your tank in the workshop."},
	# upgrades
	"upgrade_shop": {"ar": "ورشة التطوير", "en": "Upgrade Shop"},
	"weapons": {"ar": "الأسلحة", "en": "Weapons"},
	"buy": {"ar": "شراء", "en": "Buy"},
	"equip": {"ar": "تجهيز", "en": "Equip"},
	"equipped": {"ar": "مجهّز", "en": "Equipped"},
	"max_level": {"ar": "الحد الأقصى", "en": "MAX"},
	"not_enough": {"ar": "العملات غير كافية", "en": "Not enough coins"},
	"bought": {"ar": "تم الشراء", "en": "Purchased"},
	# settings
	"music": {"ar": "الموسيقى", "en": "Music"},
	"sfx": {"ar": "المؤثرات الصوتية", "en": "Sound Effects"},
	"shake": {"ar": "اهتزاز الكاميرا", "en": "Camera Shake"},
	"touch_controls": {"ar": "أزرار اللمس", "en": "Touch Controls"},
	"touch_auto": {"ar": "تلقائي", "en": "Auto"},
	"touch_always": {"ar": "دائمًا", "en": "Always"},
	"touch_off": {"ar": "إيقاف", "en": "Off"},
	"language": {"ar": "اللغة", "en": "Language"},
	"aim_mode": {"ar": "وضع التصويب", "en": "Aim Mode"},
	"aim_manual": {"ar": "ثنائي العصا", "en": "Manual Twin-Stick"},
	"aim_assisted": {"ar": "مساعدة تلقائية", "en": "Assisted Auto-Aim"},
	"on": {"ar": "تشغيل", "en": "On"},
	"off": {"ar": "إيقاف", "en": "Off"},
	# tutorial hints — keyboard / mouse (PC) set
	"hint_move": {"ar": "للحركة: WASD أو الأسهم", "en": "Move: WASD or arrow keys"},
	"hint_aim": {"ar": "للتصويب: الماوس", "en": "Aim: mouse"},
	"hint_fire": {"ar": "لإطلاق النار: الزر الأيسر أو المسافة", "en": "Fire: left click or Space"},
	"hint_crates": {"ar": "دمّر الصناديق والبراميل المتفجرة", "en": "Destroy crates and explosive barrels"},
	"hint_weapons": {"ar": "لتبديل السلاح: Q", "en": "Switch weapon: Q"},
	"hint_pause": {"ar": "للإيقاف المؤقت: Esc", "en": "Pause: Esc"},
	"hint_clear": {"ar": "اقضِ على كل الأعداء لإكمال المرحلة", "en": "Destroy all enemies to finish"},
	# tutorial hints — touch set (never mention keyboard keys or Esc)
	"hint_move_touch": {"ar": "للحركة: العصا اليسرى", "en": "Move: left stick"},
	"hint_aim_touch": {"ar": "للتصويب: العصا اليمنى", "en": "Aim: right stick"},
	"hint_fire_touch": {"ar": "لإطلاق النار: الزر الأحمر", "en": "Fire: red button"},
	"hint_crates_touch": {"ar": "دمّر الصناديق والبراميل المتفجرة", "en": "Destroy crates and explosive barrels"},
	"hint_weapons_touch": {"ar": "لتبديل السلاح: زر السلاح", "en": "Switch weapon: weapon button"},
	"hint_pause_touch": {"ar": "للإيقاف المؤقت: زر الإيقاف أعلى اليمين", "en": "Pause: top-right button"},
	"hint_clear_touch": {"ar": "اقضِ على كل الأعداء لإكمال المرحلة", "en": "Destroy all enemies to finish"},
	"hint_touch_controls": {"ar": "اليسرى: حركة • اليمنى: تصويب • الأحمر: إطلاق", "en": "Left: move • Right: aim • Red: fire"},
}


func _ready() -> void:
	# SaveManager loads before Loc (autoload order); apply saved language when available.
	var sm := get_node_or_null("/root/SaveManager")
	if sm != null and sm.has_method("get_setting"):
		lang = str(sm.get_setting("language", "ar"))


func t(key: String) -> String:
	if S.has(key):
		return S[key].get(lang, S[key].get("ar", key))
	return key


func has_key(key: String) -> bool:
	return S.has(key)


func set_language(new_lang: String) -> void:
	if new_lang != "ar" and new_lang != "en":
		new_lang = "ar"
	if new_lang == lang:
		return
	lang = new_lang
	language_changed.emit()
