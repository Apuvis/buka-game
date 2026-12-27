class_name Loc
extends RefCounted


static func is_en() -> bool:
	return GlobalState.language == "en"


static func t(tr_text: String, en_text: String) -> String:
	return en_text if is_en() else tr_text


static func stage_name(level_num: int) -> String:
	match clampi(level_num, 1, 5):
		1:
			return t("Yanmış Oba", "Scorched Camp")
		2:
			return t("Lanetli Bozkır Etekleri", "Cursed Steppe Foothills")
		3:
			return t("Lanetli Mezarlık", "Cursed Graveyard")
		4:
			return t("Karlı Dağ ve Mağara", "Snowy Mountain & Cavern")
		5:
			return t("Tamag — Yeraltı Dünyası", "Tamag — The Underworld")
		_:
			return t("Bölüm %d", "Stage %d") % level_num


static func stage_short_name(level_num: int) -> String:
	match clampi(level_num, 1, 5):
		1:
			return t("Yanmış Oba", "Scorched Camp")
		2:
			return t("Lanetli Bozkır", "Cursed Steppe")
		3:
			return t("Lanetli Mezarlık", "Cursed Graveyard")
		4:
			return t("Karlı Dağ", "Snowy Mountain")
		5:
			return "Tamag"
		_:
			return t("Bölüm %d", "Stage %d") % level_num


static func stage_subtitle(level_num: int) -> String:
	match clampi(level_num, 1, 5):
		1:
			return t("Hüma'nın Kutsaması • Mavi OD", "Huma's Blessing • Blue OD")
		2:
			return t("Boss: Albastı • Bozkır Rüzgarı", "Boss: Albasti • Steppe Wind")
		3:
			return t("Boss: Gulyabani", "Boss: Gulyabani")
		4:
			return t("Boss: Tepegöz", "Boss: Tepegoz")
		5:
			return t("Final Boss: Erlik Han", "Final Boss: Erlik Khan")
		_:
			return ""


static func boss_display_name(raw_name: String) -> String:
	if not is_en():
		return raw_name
	match raw_name:
		"Albastı":
			return "Albasti"
		"Gulyabani":
			return "Gulyabani"
		"Tepegöz":
			return "Tepegoz"
		"Erlik Han":
			return "Erlik Khan"
		_:
			return raw_name
