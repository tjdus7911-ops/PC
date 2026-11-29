extends Node
## Localisation (autoload "Loc"). Korean is the source language: every Korean string in the
## game is its own key in i18n/catalog.json → {"en": …, "ja": …}.
##   fixed text  : registered as Godot Translation messages, so Labels / Buttons translate
##                 themselves (auto-translate) and switch live with the language
##   built text  : the UI chokepoints (HUD, program, bubbles, screens) pass it through Loc.t(),
##                 which also resolves strings assembled at runtime:
##   "12번 좌석으로 배달하세요."         → template "{0}번 좌석으로 배달하세요."  (numbers)
##   "08번 좌석의 마우스를 교체하세요."   → "{0}번 좌석의 {1}를 교체하세요." + term "마우스"
##   "16번 좌석 · 짜파게티 (+치즈)"       → split on " · ", each part resolved on its own
##   "고장 난 헤드셋"                     → known prefix fragment "고장 난 " + term
## Anything not found stays Korean (and is listed by the coverage test).

const LANGS := ["ko", "en", "ja"]
const NAMES := {"ko": "한국어", "en": "English", "ja": "日本語"}
const SEPARATORS := ["\n", "   ·   ", "  ·  ", " · ", " — ", ": "]

signal language_changed(lang: String)

var lang := "ko"
var catalog: Dictionary = {}           ## ko → {en, ja}
var _templates: Dictionary = {}        ## template with {n} → entry
var _terms: Array = []                 ## short entries, longest first (menu names, devices …)
var _prefixes: Array = []              ## keys ending in a space ("고장 난 ")
var _translations: Array = []
var _num := RegEx.new()
var _cache: Dictionary = {}


func _ready() -> void:
	_num.compile("\\d+")
	_load()
	for l in ["en", "ja"]:
		var t := Translation.new()
		t.locale = l
		for k in catalog:
			if not "{" in k and String(catalog[k].get(l, "")) != "":
				t.add_message(k, catalog[k][l])
		TranslationServer.add_translation(t)
		_translations.append(t)
	_add_font_fallback()
	set_language(Settings.subtitle_language if Settings.get("subtitle_language") in LANGS else "ko")


func _load() -> void:
	var f := FileAccess.open("res://i18n/catalog.json", FileAccess.READ)
	if f == null:
		return
	catalog = JSON.parse_string(f.get_as_text())
	for k in catalog:
		var has_digit := RegEx.create_from_string("\\d").search(k) != null
		if "{" in k or has_digit:
			var nk := _norm_key(k)
			if not _templates.has(nk[0]) or "{" in k:
				_templates[nk[0]] = [k, nk[1]]
		if "{" in k:
			pass
		elif k.length() <= 10 and not "\n" in k and not k.ends_with(" "):
			_terms.append(k)
		if k.ends_with(" ") and k.strip_edges() != "":
			_prefixes.append(k)
	_terms.sort_custom(func(a, b): return a.length() > b.length())


func _add_font_fallback() -> void:
	## Japanese kana / kanji live in a separate subset font, chained behind the Korean one
	var jp: FontFile = load("res://assets/fonts/NotoSansJP-Regular-subset.otf") if ResourceLoader.exists("res://assets/fonts/NotoSansJP-Regular-subset.otf") else null
	if jp == null:
		return
	var theme: Theme = load("res://ui/theme.tres")
	var base: Font = theme.default_font
	if base and not jp in base.fallbacks:
		base.fallbacks = base.fallbacks + [jp]
	var jpb: FontFile = load("res://assets/fonts/NotoSansJP-Bold-subset.otf") if ResourceLoader.exists("res://assets/fonts/NotoSansJP-Bold-subset.otf") else jp
	var bold: FontFile = load("res://assets/fonts/NotoSansKR-Bold-subset.otf")
	if bold and not jpb in bold.fallbacks:
		bold.fallbacks = bold.fallbacks + [jpb]


func set_language(l: String) -> void:
	lang = l if l in LANGS else "ko"
	_cache.clear()
	TranslationServer.set_locale(lang)
	if Settings.get("subtitle_language") != lang:
		Settings.set_value("subtitle_language", lang)
	language_changed.emit(lang)


## Translate for the current language (or `to`).
func t(s: String, to := "") -> String:
	var l := to if to != "" else lang
	if l == "ko" or s == "":
		return s
	var key := l + "|" + s
	if _cache.has(key):
		return _cache[key]
	var r := _resolve(s, l, 0)
	_cache[key] = r
	return r


func has_hangul(s: String) -> bool:
	for c in s:
		var u := c.unicode_at(0)
		if (u >= 0xAC00 and u <= 0xD7A3) or (u >= 0x3131 and u <= 0x318E):
			return true
	return false


func _resolve(s: String, l: String, depth: int) -> String:
	if not has_hangul(s) or depth > 4:
		return s
	# 1. exact
	if catalog.has(s):
		return catalog[s].get(l, s)
	var core := s.strip_edges()
	if core != s and catalog.has(core):
		return s.replace(core, catalog[core].get(l, core))
	# 2. numbers → {n}, then terms → {n}
	var r := _template(s, l)
	if r != "":
		return r
	# 3. composite: split on separators, resolve each part
	for sep in SEPARATORS:
		if sep in s:
			var parts := s.split(sep)
			var out: Array = []
			var ok := true
			for p in parts:
				var tp := _resolve(p, l, depth + 1)
				if has_hangul(tp):
					ok = false
				out.append(tp)
			if ok:
				return sep.join(out)
	# 4. a known prefix fragment + the rest
	for pre in _prefixes:
		if s.begins_with(pre):
			var rest := _resolve(s.substr(pre.length()), l, depth + 1)
			if not has_hangul(rest):
				return catalog[pre].get(l, pre) + rest
	# 5. a non-Korean lead-in ("E  ", "08\n", "▼ ") followed by Korean
	var first := -1
	for i in s.length():
		var u := s.unicode_at(i)
		if (u >= 0xAC00 and u <= 0xD7A3) or (u >= 0x3131 and u <= 0x318E):
			first = i
			break
	if first > 0:
		var tail := _resolve(s.substr(first), l, depth + 1)
		if not has_hangul(tail):
			return s.substr(0, first) + tail
	# 6. trailing " ×n" quantities
	var q := RegEx.create_from_string("^(.*\\S)(\\s*×\\d+)$").search(s)
	if q:
		var head := _resolve(q.get_string(1), l, depth + 1)
		if not has_hangul(head):
			return head + q.get_string(2)
	# 7. trailing " (n)" counters, "(+치즈)" style extras
	var m := RegEx.create_from_string("^(.*?)\\s*\\((\\+?)(.+)\\)$").search(s)
	if m:
		var a := _resolve(m.get_string(1), l, depth + 1)
		var b := _resolve(m.get_string(3), l, depth + 1)
		if not has_hangul(a) and not has_hangul(b):
			return "%s (%s%s)" % [a, m.get_string(2), b]
	return s


func _template(s: String, l: String) -> String:
	var args: Array = []
	var tpl := _tokenize_numbers(s, args)
	var hit := _lookup(tpl, args, l)
	if hit != "":
		return hit
	# replace one or two known terms (menu names, devices …) as well
	for term in _terms:
		if not term in tpl:
			continue
		var t2 := _with_term(tpl, term, args)
		hit = _lookup(t2[0], t2[1], l)
		if hit != "":
			return hit
		for term2 in _terms:
			if term2 == term or not term2 in t2[0]:
				continue
			var t3 := _with_term(t2[0], term2, t2[1])
			hit = _lookup(t3[0], t3[1], l)
			if hit != "":
				return hit
	return ""


## norm: every placeholder / number as {#}. Catalog keys are indexed the same way, remembering
## which {#} slots are real arguments ({n}) and which were literal digits in the source.
func _lookup(norm: String, args: Array, l: String) -> String:
	if not _templates.has(norm):
		return ""
	var e: Array = _templates[norm]
	var key: String = e[0]
	var slots: Array = e[1]
	if slots.size() != args.size():
		return ""
	var real: Dictionary = {}
	for i in slots.size():
		if slots[i] >= 0:
			real[slots[i]] = args[i]
	var out: String = catalog[key].get(l, key)
	for n in real:
		var a: String = real[n]
		if a.begins_with("\u0001"):
			a = catalog.get(a.substr(1), {}).get(l, a.substr(1))
			var at := out.find("{%d}" % n)
			# English: a common noun inside a sentence is lower-case ("Replace the mouse")
			if l == "en" and at > 0 and out[at - 1] == " " and a.length() > 1 and a[1] == a[1].to_lower() \
					and not out.substr(0, at).strip_edges().ends_with("·"):
				a = a[0].to_lower() + a.substr(1)
		out = out.replace("{%d}" % n, a)
	return out


static func _norm_key(k: String) -> Array:
	## "{0}번 좌석에 1시간" → ["{#}번 좌석에 {#}시간", [0, -1]]
	var re := RegEx.create_from_string("\\{(\\d+)\\}|\\d+")
	var out := ""
	var slots: Array = []
	var last := 0
	for m in re.search_all(k):
		out += k.substr(last, m.get_start() - last) + "{#}"
		slots.append(int(m.get_string(1)) if m.get_string(1) != "" else -1)
		last = m.get_end()
	return [out + k.substr(last), slots]


func _tokenize_numbers(s: String, args: Array) -> String:
	var out := ""
	var last := 0
	for m in _num.search_all(s):
		out += s.substr(last, m.get_start() - last) + "{#}"
		args.append(m.get_string())
		last = m.get_end()
	return out + s.substr(last)


## Replace the first occurrence of `term` with {#}, keeping argument order left to right.
func _with_term(tpl: String, term: String, args: Array) -> Array:
	var i := tpl.find(term)
	var before := tpl.substr(0, i)
	var new_args := args.duplicate()
	new_args.insert(before.count("{#}"), "\u0001" + term)
	return [before + "{#}" + tpl.substr(i + term.length()), new_args]


## Every source string that has no translation yet (tests / tooling).
func missing(l: String, sources: Array) -> Array:
	return sources.filter(func(s): return not catalog.has(s) or String(catalog[s].get(l, "")) == "")
