class_name FoodDB
extends RefCounted
## Static food data: which prop is which ingredient, cook windows, names, visual models.

## pickable kind → ingredient id (consumed when added to a vessel)
const INGREDIENT_OF_KIND := {
	"ramen_pack": "noodle_ramen", "ramen_noodle": "noodle_ramen", "jjapa_pack": "noodle_jjapa",
	"buldak_pack": "noodle_buldak", "soup_packet": "soup", "jjapa_sauce": "jjapa_sauce",
	"buldak_sauce": "buldak_sauce", "tteok_sauce": "tteok_sauce", "egg": "egg", "cheese": "cheese",
	"green_onion": "green_onion", "dumpling": "dumpling", "kimchi": "kimchi", "rice": "rice",
	"spam_slice": "spam_slice", "tteok": "tteok", "fishcake": "fishcake", "fries_frozen": "fries",
	"nugget_frozen": "nugget", "hotdog_frozen": "hotdog", "sauce_mayo": "mayo", "ketchup": "ketchup",
}
## tools that add something but are not used up
const TOOL_ADDS := {"icetea_powder": "icetea_powder", "sauce_mayo": "mayo", "ketchup": "ketchup",
	"green_onion": "green_onion", "kimchi": "kimchi"}

## [min, max] seconds of active cooking for "익음". Below = 덜 익음, above = 너무 익음/불음/탐.
const COOK_WINDOW := {
	"noodle_ramen": [15.0, 35.0], "noodle_jjapa": [15.0, 35.0], "noodle_buldak": [15.0, 35.0],
	"egg": [5.0, 60.0], "tteok": [15.0, 40.0], "fishcake": [5.0, 60.0], "dumpling": [10.0, 45.0],
	"spam_slice": [6.0, 50.0], "fries": [12.0, 30.0], "nugget": [12.0, 30.0],
	"hotdog": [8.0, 25.0], "rice": [6.0, 20.0], "kimchi": [10.0, 75.0],   # pan dishes: time to fetch rice / egg / a plate
}

const NAMES := {
	"noodle_ramen": "라면 사리", "noodle_jjapa": "짜장면 사리", "noodle_buldak": "볶음면 사리", "soup": "라면 스프",
	"jjapa_sauce": "짜장소스", "buldak_sauce": "불꽃소스", "tteok_sauce": "떡볶이소스", "egg": "계란",
	"cheese": "치즈", "green_onion": "대파", "dumpling": "만두", "kimchi": "김치", "rice": "밥", "spam_slice": "스팸",
	"tteok": "떡", "fishcake": "어묵", "fries": "감자튀김", "nugget": "너겟", "hotdog": "핫도그", "mayo": "마요",
	"ketchup": "케첩", "icetea_powder": "아이스티 분말",
}

## content visuals while cooking (content-only models); [raw model, cooked model]
const CONTENT_MODEL := {
	"noodle_ramen": ["ingr_ramen_noodle", "state_noodle_cooked"], "noodle_jjapa": ["ingr_ramen_noodle", "state_noodle_cooked"],
	"noodle_buldak": ["ingr_ramen_noodle", "state_noodle_cooked"], "egg": ["ingr_egg", "state_egg_cooked"],
	"spam_slice": ["ingr_spam_slice", "ingr_spam_slice"], "tteok": ["ingr_tteok", "ingr_tteok"],
	"fishcake": ["ingr_fishcake", "ingr_fishcake"], "dumpling": ["ingr_dumpling", "ingr_dumpling"],
	"cheese": ["ingr_cheese", "ingr_cheese"],
}
## simple coloured heaps for ingredients whose prop includes a container
const CONTENT_COLOR := {
	"kimchi": Color(0.72, 0.16, 0.07), "rice": Color(0.93, 0.92, 0.88), "green_onion": Color(0.32, 0.62, 0.22),
	"fries": Color(0.88, 0.70, 0.32), "nugget": Color(0.80, 0.55, 0.25), "mayo": Color(0.97, 0.95, 0.85),
	"ketchup": Color(0.7, 0.06, 0.04), "jjapa_sauce": Color(0.16, 0.08, 0.04), "buldak_sauce": Color(0.75, 0.15, 0.05),
	"tteok_sauce": Color(0.72, 0.12, 0.04), "soup": Color(0.65, 0.2, 0.08), "hotdog": Color(0.85, 0.65, 0.3),
}

## spawnable items (sources): kind → [model, label, sound]
const SPAWN := {
	"egg": ["ingr_egg", "계란", "pickup"], "kimchi": ["ingr_kimchi", "김치", "pickup"],
	"spam_slice": ["ingr_spam_slice", "스팸 조각", "pickup"], "cheese": ["ingr_cheese", "슬라이스 치즈", "plastic_bag"],
	"green_onion": ["ingr_green_onion", "대파", "pickup"], "rice": ["ingr_rice", "즉석밥", "pickup"],
	"tteok": ["ingr_tteok", "떡볶이떡", "plastic_bag"], "fishcake": ["ingr_fishcake", "어묵", "plastic_bag"],
	"fries_frozen": ["ingr_fries_frozen", "냉동 감자튀김", "plastic_bag"], "nugget_frozen": ["ingr_nugget_frozen", "냉동 치킨너겟", "plastic_bag"],
	"hotdog_frozen": ["ingr_hotdog_frozen", "냉동 핫도그", "plastic_bag"], "dumpling": ["ingr_dumpling", "만두", "plastic_bag"],
	"soda_can": ["ingr_soda_can", "콜라", "pickup_metal"],
}


static func state_of(id: String, seconds: float) -> String:
	if not COOK_WINDOW.has(id):
		return "ok"
	var w: Array = COOK_WINDOW[id]
	if seconds < float(w[0]):
		return "raw"
	if seconds > float(w[1]):
		return "over"
	return "ok"


static func name_of(id: String) -> String:
	return NAMES.get(id, id)
