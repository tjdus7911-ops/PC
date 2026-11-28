# 동적 행동 가이드 & 3D 월드 포인터

플레이어가 다음 행동을 몰라 막히지 않도록, **실제 업무 진행 상태와 연동되는 재사용 가능한 가이드 시스템**.
UI 이미지를 배치하는 방식이 아니라, 업무(GuideTask)의 현재 단계가 가리키는 3D 대상(GuideTarget)을 매 프레임 추적한다.

## 구성

| 파일 | 역할 |
| --- | --- |
| `scripts/guide/guide_task.gd` | 업무 1건 = 단계 배열. 단계 완료 조건, 진행도, 이미 한 단계 건너뛰기 |
| `scripts/guide/guide_manager.gd` (autoload) | 대상 레지스트리, 업무 목록·선택, 트리거 처리, 표시 정책, 방치 타이머 |
| `scripts/guide/guide_pointer.gd` | 포인터 그리기 (화살표/다이아몬드/거리/화면 가장자리 방향) |
| `scripts/interaction/interactable.gd` | 상호작용 대상: 외곽선, 이름, 조작 키 |
| `scripts/ui/hud.gd` | 좌측 상단 목표, 업무수첩(Tab)에서 업무 선택, 설정(Esc) |

## 데이터 흐름

```
Blender GT_<id> 마커 ──▶ Level 이 GuideManager.register_target(id, node)
움직이는 대상(냄비, NPC) ─▶ register_target(id, 그 노드)   ← 포인터가 노드 위치를 매 프레임 따라감
업무 생성 ─▶ GuideManager.add_task(GuideTask.make(...))
게임 행동 ─▶ GuideManager.notify("interact:sink" | "zone:kitchen" | "event:order_accepted")
                         + "reach" 는 매니저가 거리로 판정
HUD ◀── GuideManager.get_display()  (목표 문구, n/m, 대상, 포인터 표시 여부, 최소 모드)
```

## 주문 가이드 자동 생성 (Phase 4)

주문이 생기면 `OrderManager.create()`가 `RecipeBook.steps_for(메뉴, 좌석, 추가토핑)`으로 단계를 만들어 GuideTask로 등록한다. 단계는 실제 조리 이벤트로 완료된다 — `pickup:pot`, `fill:pot`, `add:egg`, `cooked:noodle`, `drain:pot`, `stir:pot`, `fried:pan`, `heated:hotdog`, `ice:cup`, `dish:<메뉴>`, `tray:<메뉴>`, `deliver:<좌석>`. 재료를 순서와 다르게 먼저 넣어도 그 단계는 다시 안내하지 않는다. 테스트로 확인한 12번 계란라면 포인터 순서: 관리 PC → 냄비 보관대 → 싱크대 → 라면 선반 → 스프 → 계란 → 인덕션 → 그릇 선반 → 쟁반 → 12번 좌석 → 카운터.

## 관리 프로그램 안의 가이드 (Phase 5)

관리 프로그램을 여는 동안 3D 포인터는 숨겨지고(`push_suppress("program")`), 대신 지금 단계에 필요한 **탭과 버튼에 얇은 아이보리 테두리**가 생긴다(깜빡임 없음). 표시 정책은 3D 포인터와 같다 — 튜토리얼·'항상 표시'면 바로, '필요할 때 표시'면 프로그램 안에서 20초 동안 진행이 없을 때, '끄기'면 표시하지 않음 (`GuideManager.hint_allowed()`).

| 단계 트리거 | 프로그램이 여는 탭 · 테두리 |
| --- | --- |
| `accept:<주문 id>` | 주문 탭 → 해당 주문의 [접수] |
| `reply:<요청 id>` | 메시지 탭 → 해당 좌석 대화 → 첫 번째 답장 |
| `topup:<좌석>` | 좌석 현황 → 해당 좌석 타일 → [시간 추가] |
| `move:<좌석>` | 좌석 현황 → 해당 좌석 타일 → [좌석 이동] |

고객 요청의 단계 트리거: `pickup:spare_mouse` → `swap:mouse:8` → `bin:mouse`, `reboot:19`, `zone:storage` → `pickup:toilet_roll` → `refill:toilet`, 좌석 정리는 `pickup:serving_tray` → `collect:15` → `dump:15` → (`wash:15`) → `pickup:cleaning_rag` → `cleaned:15`.

## 움직이는 대상 — 손님 (Phase 6)

새 손님이 카운터에 오면 '카운터 손님 응대' 업무가 생기고, 포인터는 그 손님(NPC의 말 걸기 영역)을 가리킨다. 대상이 사람이라 위치는 매 프레임 따라간다. 결제·자리 안내가 끝나면(`checkin:<id>`) 업무가 끝나고 대상 등록이 해제된다.

## 단계 정의 예 (계란라면, 수동 정의)

```gdscript
GuideTask.make("order_egg_ramen_12", "12번 좌석 · 계란라면을 조리하세요.", [
  {"id": "accept",  "text": "관리 PC에서 주문을 접수하세요.", "target": "counter_pc"},
  {"id": "kitchen", "text": "주방으로 가세요.", "target": "kitchen", "kind": "destination", "complete_on": "zone:kitchen"},
  {"id": "pot",     "text": "냄비 보관대에서 냄비를 집으세요.", "target": "pot_storage"},
  {"id": "water",   "text": "싱크대에서 물을 받으세요.", "target": "sink"},
  {"id": "noodle",  "text": "선반에서 라면을 가져오세요.", "target": "ramen_shelf"},
  {"id": "soup",    "text": "스프를 넣으세요.", "target": "soup"},
  {"id": "egg",     "text": "계란 보관함에서 계란을 넣으세요.", "target": "egg_tray"},
  {"id": "heat",    "text": "인덕션에서 끓이세요.", "target": "induction"},
  {"id": "tray",    "text": "완성된 라면을 쟁반에 담으세요.", "target": "tray"},
  {"id": "deliver", "text": "12번 좌석으로 배달하세요.", "target": "seat_12", "kind": "destination", "complete_on": "reach"},
  {"id": "return",  "text": "카운터로 돌아가세요.", "target": "counter", "kind": "destination", "complete_on": "reach"},
], "order")
```

`complete_on` 기본값은 `interact:<target>`. 완료 시 포인터가 즉시 다음 대상으로 이동.
순서를 벗어나 먼저 해 둔 단계(`complete_step`)는 그 차례가 와도 **다시 안내하지 않는다**.

## 표시 정책

| 상황 | 포인터 |
| --- | --- |
| 설정 "항상 표시" | 표시 |
| 설정 "필요할 때 표시" (기본) | 마지막 진행 후 `guide_idle_seconds`(20초) 동안 진행이 없으면 표시 |
| 설정 "끄기" | 숨김 (좌측 상단 목표 문구는 유지) |
| DAY 1 튜토리얼 (`set_tutorial(true)`) | 적극 표시 — 첫 주문 완료 후 자동 해제 |
| 여러 업무 | **선택한 업무**만 표시. 다른 업무는 "대기 중인 업무 n건"으로만 표시, Tab에서 전환 |
| NPC 대화·컷신·메뉴·업무수첩 | 숨김 (`push_suppress("dialogue" / "cutscene")`), 이 시간은 방치 시간에 포함 안 함 |
| 갑툭튀 직전 | `push_suppress("pre_scare")` 로 숨김. 공포 대상은 `hidden: true` 로 등록해 절대 미리 표시하지 않음 |
| 숨겨진 단서·히든 엔딩 아이템 | 대상에 `hidden_from_guide` → 기본 비표시 (창고 단서 4종은 GT 마커 자체가 없음) |
| 추격 (`set_chase(true)`) | 탈출 방향만 최소 표시 (거리·이름 없음), 방치 시간과 무관하게 즉시 |

## 포인터 디자인

- 아이보리(#F2EBD1) 작은 도형, 그림자만 살짝. 네온·거대 화살표·반복 점멸 없음 (0.3초 페이드 인/아웃만)
- 물건: 대상 바로 위 작은 하향 화살표
- 목적지(좌석·화장실·창고): 다이아몬드 + 남은 거리 `8m`
- 화면 밖: 화면 가장자리에 방향 꺾쇠 (뒤쪽 대상도 올바른 방향)
- 상호작용 거리(2.1 m)에서 조준 시: 대상 외곽선 + 이름(조준점 아래) + 우측 하단 `E 상호작용`

## 테스트로 보장되는 것 (`tests/test_runner.gd`)

포인터 순서(주문 접수→주방→냄비→싱크대→라면→스프→계란→인덕션→쟁반→12번 좌석→카운터), 완료 단계 재안내 금지,
진행률 표시, 항상/필요할 때/끄기, 방치 타이머·리셋, 튜토리얼, 대화·컷신·갑툭튀 직전 숨김, 숨김 대상 비표시,
추격 최소 모드, 다중 업무 선택·비선택 업무 진행, 움직이는 대상 추적, 화면 안/밖(가장자리) 계산.
