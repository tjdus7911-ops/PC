class_name Endings
extends RefCounted
## The three endings (decided at the emergency door on DAY 5, see GameState.ending_for).
##   A  true_open : 문을 열다   — you knew (3+ clues and the 2016 recording) and opened the door
##   B  escape    : 출구        — you opened it without knowing; the shop hires again
##   C  stay      : 다음 알바   — you turned back; the boss comes in at 06:00

const ORDER := ["true_open", "escape", "stay"]
const DATA := {
	"true_open": {"letter": "A", "title": "문을 열다", "lines": [
		"철문이 열리자 차가운 새벽 공기가 들어왔다.",
		"앞치마를 두른 누군가가 당신 옆을 지나 문밖으로 걸어 나갔다. 돌아보지 않았다.",
		"06:00. 출입문 벨이 울렸지만 아무도 들어오지 않았다.",
		"일주일 뒤, 7년 전 화재가 재조사되었다. 사장은 비상구 불법 폐쇄 혐의로 입건되었다.",
		"세븐 PC방은 다시 문을 열지 않았다.",
	]},
	"escape": {"letter": "B", "title": "출구", "lines": [
		"문 너머는 좁은 비상계단이었다. 당신은 뒤를 돌아보지 않고 올라갔다.",
		"골목은 조용했다. 등 뒤에서 철문이 저절로 닫히는 소리가 났다.",
		"당신은 다시는 그 PC방에 가지 않았다.",
		"한 달 뒤, 세븐 PC방 입간판에 새 전단이 붙었다.",
		"「야간 아르바이트 구함 · 경력 무관 · 당일 근무 가능」",
	]},
	"stay": {"letter": "C", "title": "다음 알바", "lines": [
		"당신은 철문에서 손을 뗐다. 두드리는 소리가 멎었다.",
		"06:00. 출입문 벨이 울리고 김 사장이 들어왔다.",
		"「수고했어. …선반은 내가 다시 세워 둘게.」",
		"「내일도 10시까지 와.」",
		"DAY 6 · 12월 3일 수요일 · 밤 9시 55분",
	]},
}
const FED_27 := "27번 책상 위에는 깨끗이 비운 라면 그릇이 놓여 있었다."
const KEPT_CLUE := "가방 속에는 그날 창고에서 주운 것이 아직 들어 있다."


## Lines for `code`, with small variations from what you did during the week.
static func lines(code: String) -> Array:
	var out: Array = DATA[code]["lines"].duplicate()
	var fed := false
	for d in range(1, 6):
		if GameState.flag("fed_27_day%d" % d):
			fed = true
	if code == "true_open" and fed:
		out.insert(3, FED_27)
	if code == "escape" and GameState.clues_found() >= 1:
		out.append(KEPT_CLUE)
	if GameState.simple:
		out.append(rules_note(code))
	return out


## v0.13.11 간단 버전: 결말이 무엇으로 갈렸는지 마지막 줄에 알려 준다 (다시 할 때의 길잡이).
static func rules_note(code: String) -> String:
	var n := GameState.rules_broken()
	if code == "true_open":
		return Loc.t("— 이번 주에 어긴 수칙 {0}번. 당신은 수칙 너머를 봤다.").format([n])
	if code == "escape":
		return Loc.t("— 이번 주에 어긴 수칙 {0}번. 수칙을 3번 이상 어기고 철문을 열면, 다른 결말이 있다.").format([n])
	return Loc.t("— 철문을 열면, 다른 결말이 있다.")


static func heading(code: String) -> String:
	return "엔딩 %s · %s" % [DATA[code]["letter"], DATA[code]["title"]]
