class_name RecipeBook
extends RefCounted
## The 12 PC방 menus: identification of a finished dish, quality judgement, and the guide
## steps each order generates. Everything here is data so new menus are one entry.

const MENUS := {
	"egg_ramen": {"name": "계란라면", "price": 4000, "model": "dish_egg_ramen", "vessel": "bowl"},
	"jjapaghetti": {"name": "짜파게티", "price": 4500, "model": "dish_jjapaghetti", "vessel": "bowl"},
	"buldak": {"name": "치즈 불닭볶음면", "price": 5000, "model": "dish_buldak", "vessel": "bowl"},
	"kimchi_rice": {"name": "김치볶음밥", "price": 6000, "model": "dish_kimchi_rice", "vessel": "plate"},
	"spam_mayo": {"name": "스팸마요덮밥", "price": 6500, "model": "dish_spam_mayo", "vessel": "bowl"},
	"tteokbokki": {"name": "떡볶이", "price": 5000, "model": "dish_tteokbokki", "vessel": "plate"},
	"fries_nugget": {"name": "감자튀김·너겟", "price": 4500, "model": "dish_fries_nugget", "vessel": "plate"},
	"hotdog": {"name": "핫도그", "price": 3000, "model": "dish_hotdog", "vessel": "plate"},
	"americano": {"name": "아이스 아메리카노", "price": 2500, "model": "drink_americano", "vessel": "cup"},
	"icetea": {"name": "복숭아 아이스티", "price": 2500, "model": "drink_icetea", "vessel": "cup"},
	"soda": {"name": "탄산음료", "price": 2000, "model": "", "vessel": "can"},
	"ramen_set": {"name": "라면 정식", "price": 5500, "model": "", "vessel": "set", "items": ["egg_ramen", "rice_bowl", "kimchi_side"]},
	"rice_bowl": {"name": "공깃밥", "price": 0, "model": "", "vessel": "bowl"},
	"kimchi_side": {"name": "김치", "price": 0, "model": "", "vessel": "plate"},
}

## extra topping id → what the customer says when it is missing
const TOPPING_NAMES := {"cheese": "치즈", "green_onion": "대파", "dumpling": "만두", "egg": "계란"}

## customer lines (기획서: 조리 실패 시스템)
const LINES := {
	"ok": ["오, 이거지.", "감사합니다~", "여기 라면 진짜 맛있어요.", "딱 좋네요."],
	"missing": "저 %s 추가했는데요?",
	"wrong_menu": "이거 제 거 아닌데요?",
	"over": "이거 탄 거 아니에요?",
	"over_noodle": "면이 다 불었잖아요.",
	"raw": "이거 그냥 생면인데요?",
	"raw_other": "이거 덜 익었는데요?",
	"wrong_seat": "저 주문 안 했는데요?",
	"yolk": "아… 계란 터뜨리지 말라니까요.",
	"watery": "국물을 왜 안 버렸어요?",
	"no_tray": "쟁반에 담아 주세요.",
	"incomplete": "다 안 나왔는데요?",
}


## Decide what a vessel's contents are. `v` is a Vessel.
## Returns {menu, problems: Array[String], toppings: Array[String]}; menu "" = unknown mess.
static func identify(v) -> Dictionary:
	var ids: Array = v.content_ids()
	var has := func(x): return x in ids
	var menu := ""
	var problems: Array = []
	var cook_items: Array = []
	match v.vtype:
		"bowl", "plate":
			if has.call("noodle_ramen"):
				menu = "egg_ramen"
				cook_items = ["noodle_ramen", "egg"]
				if not has.call("soup"):
					problems.append("missing:soup")
				if not has.call("egg"):
					problems.append("missing:egg")
				if not v.broth:
					problems.append("watery")
			elif has.call("noodle_jjapa"):
				menu = "jjapaghetti"
				cook_items = ["noodle_jjapa"]
				if not has.call("jjapa_sauce"):
					problems.append("missing:jjapa_sauce" if QUICK else "wrong")
				if v.broth:
					problems.append("watery")
			elif has.call("noodle_buldak"):
				menu = "buldak"
				cook_items = ["noodle_buldak"]
				if not has.call("buldak_sauce"):
					problems.append("missing:buldak_sauce" if QUICK else "wrong")
				if v.broth:
					problems.append("watery")
			elif has.call("tteok"):
				menu = "tteokbokki"
				cook_items = ["tteok", "fishcake"]
				if not has.call("tteok_sauce"):
					problems.append("wrong")
				if not has.call("fishcake"):
					problems.append("missing:fishcake")
			elif has.call("spam_slice") and has.call("rice"):
				menu = "spam_mayo"
				cook_items = ["spam_slice", "rice"]
				if not has.call("mayo"):
					problems.append("missing:mayo")
			elif has.call("kimchi") and has.call("rice"):
				menu = "kimchi_rice"
				cook_items = ["kimchi"]
				if not has.call("egg"):
					problems.append("missing:egg")
				if v.fry_stirs < 3:
					problems.append("raw")
				if not v.oil:
					problems.append("over")
			elif has.call("fries") or has.call("nugget"):
				menu = "fries_nugget"
				cook_items = ["fries", "nugget"]
				if not (has.call("fries") and has.call("nugget")):
					problems.append("missing:" + ("nugget" if has.call("fries") else "fries"))
			elif has.call("hotdog"):
				menu = "hotdog"
				cook_items = ["hotdog"]
				if not has.call("ketchup") and not QUICK:     # 간단 버전: 케첩은 이미 뿌려져 나온다
					problems.append("missing:ketchup")
			elif ids == ["rice"]:
				menu = "rice_bowl"
				cook_items = ["rice"]
			elif ids == ["kimchi"]:
				menu = "kimchi_side"
		"cup":
			if v.liquid == "coffee":
				menu = "americano"
				if not v.ice:
					problems.append("wrong")   # hot coffee is not 아이스 아메리카노
			elif has.call("icetea_powder"):
				menu = "icetea"
				if not v.ice:
					problems.append("wrong")
				if v.liquid != "water":
					problems.append("raw_other")
				elif v.stirs < 1 and not QUICK:     # 간단 버전: 물을 부으면 끝 (젓기 생략)
					problems.append("raw_other")
		"can":
			menu = "soda"
	for c in cook_items:
		if has.call(c):
			var st := FoodDB.state_of(c, v.cook_seconds(c))
			if st == "raw":
				problems.append("raw_noodle" if String(c).begins_with("noodle") else "raw")
			elif st == "over":
				problems.append("over_noodle" if String(c).begins_with("noodle") else "over")
	if menu == "egg_ramen" and v.yolk_broken:
		problems.append("yolk")
	var toppings: Array = []
	for t in ["cheese", "green_onion", "dumpling", "egg"]:
		if has.call(t):
			toppings.append(t)
	return {"menu": menu, "problems": problems, "toppings": toppings}


## Judge one served dish against what was ordered. Returns [ok, line_key, extra]
## 간단 버전: 맞는 메뉴인데 아쉬울 때 손님이 하는 말 (받기는 한다)
const MEH := {
	"over": "…좀 탔네요. 그냥 먹을게요.",
	"over_noodle": "면이 좀 불었네요. 뭐, 괜찮아요.",
	"raw": "면이 좀 덜 익었는데… 그냥 먹을게요.",
	"raw_other": "좀 덜 익은 것 같은데, 괜찮아요.",
	"watery": "국물이 좀 싱겁네요. 괜찮아요.",
	"missing": "뭐가 좀 빠진 것 같은데… 그냥 먹을게요.",
	"yolk": "계란 터졌네요. 뭐, 괜찮아요.",
}


static func judge(dish: Dictionary, menu: String, extras: Array, request: String) -> Array:
	if dish.get("menu", "") != menu:
		return [false, "wrong_menu", ""]
	for e in extras:
		if not e in dish.get("toppings", []):
			return [false, "missing", TOPPING_NAMES.get(e, e)]
	var probs: Array = dish.get("problems", [])
	for p in probs:
		if String(p).begins_with("missing:"):
			var what: String = String(p).trim_prefix("missing:")
			if what in ["egg", "soup", "mayo", "ketchup"] and menu in ["egg_ramen", "kimchi_rice", "spam_mayo", "hotdog"]:
				return [false, "missing", FoodDB.name_of(what)]
			return [false, "missing", FoodDB.name_of(what)]
	if "wrong" in probs:
		return [false, "wrong_menu", ""]
	if "watery" in probs:
		return [false, "watery", ""]
	if "raw_noodle" in probs:
		return [false, "raw", ""]
	if "raw" in probs or "raw_other" in probs:
		return [false, "raw_other", ""]
	if "over_noodle" in probs:
		return [false, "over_noodle", ""]
	if "over" in probs:
		return [false, "over", ""]
	if request == "no_break" and "yolk" in probs:
		return [false, "yolk", ""]
	return [true, "ok", ""]


static func line(key: String, extra := "") -> String:
	var l = LINES.get(key, "…")
	if l is Array:
		return l[randi() % l.size()]
	return String(l) % extra if "%s" in String(l) else String(l)


## v0.12 simple cooking: the ramen cooker does the water and the heat, food is carried to the
## seat by hand (no tray, no "back to the counter"). Old step lists stay for QUICK = false.
static var QUICK := true
## 간단 버전에서 짧은 안내로 만드는 메뉴 (v0.13.13: 불닭·감자튀김·아이스티 추가)
const QUICK_MENUS := ["egg_ramen", "hotdog", "soda", "americano", "jjapaghetti", "buldak", "fries_nugget", "icetea"]


## Guide steps for one order (seat number, menu, extra toppings).
static func steps_for(menu: String, seat: int, extras: Array) -> Array:
	if QUICK and menu in QUICK_MENUS:
		return quick_steps(menu, seat, extras)
	var s: Array = [{"id": "accept", "text": "관리 PC에서 주문을 접수하세요.", "target": "counter_pc"}]
	var extra_steps: Array = []
	for e in extras:
		extra_steps.append({"id": "extra_" + e, "text": "%s을(를) 추가하세요." % TOPPING_NAMES.get(e, e), "target": "fridge", "complete_on": "add:" + e})
	match menu:
		"egg_ramen":
			s += [_st("pot", "냄비 보관대에서 냄비를 집으세요.", "pot_storage", "pickup:ramen_pot"),
				_st("water", "싱크대에서 물을 받으세요.", "sink", "fill:pot"),
				_st("noodle", "선반에서 라면을 넣으세요.", "ramen_shelf", "add:noodle_ramen"),
				_st("soup", "스프를 넣으세요.", "soup", "add:soup"),
				_st("egg", "계란 보관함에서 계란을 넣으세요.", "egg_tray", "add:egg"),
				_st("heat", "인덕션에 올려 끓이세요. (익을 때까지)", "induction", "cooked:noodle_ramen")]
			s += extra_steps
			s += [_st("bowl", "그릇에 담으세요.", "bowl_shelf", "dish:egg_ramen")]
		"jjapaghetti", "buldak":
			var sauce := "jjapa_sauce" if menu == "jjapaghetti" else "buldak_sauce"
			var noodle := "noodle_jjapa" if menu == "jjapaghetti" else "noodle_buldak"
			s += [_st("pot", "냄비 보관대에서 냄비를 집으세요.", "pot_storage", "pickup:ramen_pot"),
				_st("water", "싱크대에서 물을 받으세요.", "sink", "fill:pot"),
				_st("noodle", "선반에서 면을 넣으세요.", "noodle_shelf", "add:" + noodle),
				_st("heat", "인덕션에서 면을 삶으세요.", "induction", "cooked:" + noodle),
				_st("drain", "싱크대에서 물을 버리세요.", "sink", "drain:pot"),
				_st("sauce", "소스를 넣으세요.", "sauce_shelf", "add:" + sauce),
				_st("stir", "냄비를 저으세요. (E)", "induction", "stir:pot")]
			if menu == "buldak":
				s += [_st("cheese", "치즈를 올리세요.", "fridge", "add:cheese")]
			s += extra_steps.filter(func(x): return x["id"] != "extra_cheese" or menu != "buldak")
			s += [_st("bowl", "그릇에 담으세요.", "bowl_shelf", "dish:" + menu)]
		"kimchi_rice":
			s += [_st("pan", "프라이팬을 집으세요.", "pan", "pickup:frying_pan"),
				_st("stove", "프라이팬을 인덕션에 올리세요.", "induction", "heat:pan"),
				_st("oil", "인덕션 옆 노란 식용유를 들고 팬에 두르세요. (E)", "cooking_oil", "oil:pan"),
				_st("kimchi", "냉장고에서 김치를 넣으세요.", "fridge", "add:kimchi"),
				_st("rice", "밥을 넣으세요.", "fridge", "add:rice"),
				_st("fry", "팬이 달궈지면 E로 세 번 이상 볶으세요.", "induction", "fried:pan"),
				_st("egg", "계란을 올리세요.", "egg_tray", "add:egg")]
			s += extra_steps
			s += [_st("plate", "김치·밥이 익으면 접시에 담으세요.", "plate_shelf", "dish:kimchi_rice")]
		"spam_mayo":
			s += [_st("rice", "냉장고에서 즉석밥을 꺼내세요.", "fridge", "pickup:rice"),
				_st("micro", "전자레인지에 데우세요.", "microwave", "heated:rice"),
				_st("bowl_rice", "그릇에 밥을 담으세요.", "bowl_shelf", "add:rice"),
				_st("pan", "프라이팬을 인덕션에 올리세요.", "pan", "heat:pan"),
				_st("spam", "스팸을 구우세요.", "fridge", "cooked:spam_slice"),
				_st("egg", "계란을 넣으세요.", "egg_tray", "add:egg"),
				_st("pour", "팬의 스팸·계란을 밥 위에 올리세요.", "bowl_shelf", "pour:pan"),
				_st("mayo", "마요를 뿌리세요.", "sauce_shelf", "dish:spam_mayo")]
		"tteokbokki":
			s += [_st("pot", "냄비 보관대에서 냄비를 집으세요.", "pot_storage", "pickup:ramen_pot"),
				_st("water", "싱크대에서 물을 받으세요.", "sink", "fill:pot"),
				_st("tteok", "떡을 넣으세요.", "fridge", "add:tteok"),
				_st("fishcake", "어묵을 넣으세요.", "fridge", "add:fishcake"),
				_st("sauce", "떡볶이소스를 넣으세요.", "sauce_shelf", "add:tteok_sauce"),
				_st("heat", "인덕션에서 끓이세요.", "induction", "cooked:tteok"),
				_st("plate", "접시에 담으세요.", "plate_shelf", "dish:tteokbokki")]
		"fries_nugget":
			s += [_st("fries", "냉동고에서 감자튀김을 꺼내 튀김기에 넣으세요.", "freezer", "fry:fries"),
				_st("nugget", "너겟도 튀김기에 넣으세요.", "freezer", "fry:nugget"),
				_st("fry", "노릇하게 튀기세요.", "fryer", "cooked:fries"),
				_st("plate", "접시를 들고 튀김기에서 건지세요.", "plate_shelf", "dish:fries_nugget")]
		"hotdog":
			s += [_st("frozen", "냉동고에서 핫도그를 꺼내세요.", "freezer", "pickup:hotdog_frozen"),
				_st("micro", "전자레인지에 데우세요.", "microwave", "heated:hotdog"),
				_st("plate", "접시에 올리세요.", "plate_shelf", "add:hotdog"),
				_st("ketchup", "케첩을 뿌리세요.", "sauce_shelf", "dish:hotdog")]
		"americano":
			s += [_st("cup", "컵을 집으세요.", "cup_stack", "pickup:plastic_cup"),
				_st("ice", "제빙기에서 얼음을 담으세요.", "ice_maker", "ice:cup"),
				_st("coffee", "커피머신에서 추출하세요.", "coffee_machine", "dish:americano")]
		"icetea":
			s += [_st("cup", "컵을 집으세요.", "cup_stack", "pickup:plastic_cup"),
				_st("ice", "제빙기에서 얼음을 담으세요.", "ice_maker", "ice:cup"),
				_st("powder", "아이스티 분말을 넣으세요.", "noodle_shelf", "add:icetea_powder"),
				_st("water", "싱크대에서 물을 부으세요.", "sink", "fill:cup"),
				_st("stir", "저으세요. (E)", "cup_stack", "dish:icetea")]
		"soda":
			s += [_st("can", "음료 냉장고에서 콜라를 꺼내세요.", "drink_fridge", "pickup:soda_can")]
		"ramen_set":
			s += steps_for("egg_ramen", seat, extras).slice(1, -3)
			s += [_st("rice_bowl", "공깃밥(즉석밥 데우기)을 그릇에 담으세요.", "microwave", "dish:rice_bowl"),
				_st("kimchi_side", "김치를 접시에 담으세요.", "fridge", "dish:kimchi_side")]
	s += [_st("tray", "쟁반에 담으세요.", "tray", "tray:" + menu),
		{"id": "deliver", "text": "%02d번 좌석으로 배달하세요." % seat, "target": "seat_%02d" % seat, "kind": "destination", "complete_on": "deliver:%d" % seat},
		{"id": "return", "text": "카운터로 돌아가세요.", "target": "counter", "kind": "destination", "complete_on": "reach", "reach_radius": 1.3}]
	return s


static func quick_steps(menu: String, seat: int, extras: Array) -> Array:
	var s: Array = [{"id": "accept", "text": "관리 PC에서 주문을 접수하세요.", "target": "counter_pc"}]
	match menu:
		"egg_ramen":
			s += [_st("pack", "선반에서 라면 봉지를 집으세요.", "ramen_shelf", "pickup:ramen_pack"),
				_st("cooker", "라면 조리기에 넣으세요. (물·불은 자동)", "ramen_cooker", "add:noodle_ramen"),
				_st("egg", "계란 보관함에서 계란을 꺼내 조리기 냄비에 넣으세요.", "egg_tray", "add:egg"),
				_st("wait", "면이 익을 때까지 기다리세요.", "ramen_cooker", "cooked:noodle_ramen"),
				_st("bowl", "그릇을 집으세요.", "bowl_shelf", "pickup:ramen_bowl"),
				_st("serve", "조리기 냄비의 라면을 그릇에 담으세요.", "ramen_cooker", "dish:egg_ramen")]
		"hotdog":
			s += [_st("frozen", "냉동고에서 핫도그를 꺼내세요.", "freezer", "pickup:hotdog_frozen"),
				_st("micro", "전자레인지에 데우세요.", "microwave", "heated:hotdog"),
				_st("plate", "접시에 올리세요. (케첩은 이미 뿌려져 있어요)", "plate_shelf", "dish:hotdog")]
		"jjapaghetti":
			s += [_st("pack", "선반에서 짜파게티 봉지를 집으세요.", "noodle_shelf", "pickup:jjapa_pack"),
				_st("cooker", "라면 조리기에 넣으세요. (물·불은 자동)", "ramen_cooker", "add:noodle_jjapa"),
				_st("wait", "면이 익을 때까지 기다리세요.", "ramen_cooker", "cooked:noodle_jjapa"),
				_st("bowl", "그릇을 집으세요.", "bowl_shelf", "pickup:ramen_bowl"),
				_st("serve", "조리기의 면을 그릇에 담으세요. (물은 알아서 빠져요)", "ramen_cooker", "pour:pot"),
				_st("sauce", "그릇을 든 채 소스 선반의 짜장 스프에 E. (스프를 들고 그릇에 E도 돼요)", "sauce_shelf", "add:jjapa_sauce")]
		"buldak":
			s += [_st("pack", "선반에서 불꽃볶음면 봉지를 집으세요.", "noodle_shelf", "pickup:buldak_pack"),
				_st("cooker", "라면 조리기에 넣으세요. (물·불은 자동)", "ramen_cooker", "add:noodle_buldak"),
				_st("wait", "면이 익을 때까지 기다리세요.", "ramen_cooker", "cooked:noodle_buldak"),
				_st("bowl", "그릇을 집으세요.", "bowl_shelf", "pickup:ramen_bowl"),
				_st("serve", "조리기의 면을 그릇에 담으세요. (물은 알아서 빠져요)", "ramen_cooker", "pour:pot"),
				_st("sauce", "그릇을 든 채 소스 선반 아래칸의 빨간 불꽃소스에 E.", "sauce_shelf", "add:buldak_sauce")]
		"fries_nugget":
			s += [_st("fries", "냉동고에서 감자튀김을 꺼내 튀김기에 넣으세요.", "freezer", "fry:fries"),
				_st("nugget", "너겟도 꺼내 튀김기에 넣으세요.", "freezer", "fry:nugget"),
				_st("fry", "노릇해질 때까지 기다리세요.", "fryer", "cooked:fries"),
				_st("plate", "접시를 들고 튀김기에 E로 건지세요.", "plate_shelf", "dish:fries_nugget")]
		"icetea":
			s += [_st("cup", "컵을 집으세요.", "cup_stack", "pickup:plastic_cup"),
				_st("ice", "제빙기에서 얼음을 담으세요.", "ice_maker", "ice:cup"),
				_st("powder", "컵을 든 채 선반의 아이스티 분말에 E.", "noodle_shelf", "add:icetea_powder"),
				_st("water", "싱크대에서 물을 부으세요.", "sink", "fill:cup")]
		"americano":
			s += [_st("cup", "컵을 집으세요.", "cup_stack", "pickup:plastic_cup"),
				_st("ice", "제빙기에서 얼음을 담으세요.", "ice_maker", "ice:cup"),
				_st("coffee", "커피머신에서 추출하세요.", "coffee_machine", "dish:americano")]
		"soda":
			s += [_st("can", "음료 냉장고에서 콜라를 꺼내세요.", "drink_fridge", "pickup:soda_can")]
	s += [{"id": "deliver", "text": "음식을 들고 %02d번 책상에 내려놓으세요. (E)" % seat, "target": "seat_%02d" % seat, "kind": "destination", "complete_on": "deliver:%d" % seat}]
	return s


static func _st(id: String, text: String, target: String, trig: String) -> Dictionary:
	return {"id": id, "text": text, "target": target, "complete_on": trig}
