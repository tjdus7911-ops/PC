# 심야 PC방 (Night Shift: PC Bang)

1인칭 3D 심리 공포 · PC방 야간 알바 시뮬레이션 (Steam PC, 약 60분, 한국어/영어/일본어 자막 예정)

> 기획 · 서연 / 개발 · Claude (Blender bpy + Godot 4.3)

## 현재 상태 — Phase 6 완료

| 항목 | 결과 |
| --- | --- |
| 맵 | 18 × 16 m 지하 1층 + 골목·지하 계단, 천장 2.6 m. 출입구·카운터·주방·메인 홀 40석·흡연실·화장실·후면 복도(13.6 m)·창고·전기실·숨겨진 비상구 |
| 27번 좌석 | 기둥 + 높은 칸막이로 카운터 시야 차단 (카운터 눈높이 90개 광선 중 0개 통과, 빌드 시 자동 검사) |
| 3D 에셋 | 151종 (홀 29 · 카운터 15 · 주방 24 · 식재료/조리 상태 43 · 화장실·흡연실·창고·전기실·문 40) — 개별 glTF + 원본 .blend |
| 텍스처 | 절차적 PBR(albedo/roughness/normal) 40여 종 + 한글 간판·포스터·메뉴판·조리 매뉴얼·모니터 화면 |
| 게임 | Godot 4.3 프로젝트: 1인칭 이동(걷기/달리기/웅크리기·계단·턱 오르기), 상호작용(E), 손전등, **동적 행동 가이드 시스템**, 업무수첩(Tab), 설정(Esc), DAY 1 도입부 |
| 조명 | DAY 1부터 어두운 톤: 형광등 대부분 약하게, 일부는 꺼짐(홀 4·복도 2), 노후 형광등 색감, 낮은 노출·옅은 안개. `Level.apply_day(n)`으로 날마다 더 어두워짐 (DAY 5 = 35%) |
| 상호작용 (Phase 3) | 물건 75종 집기(좌클릭/E)·내려놓기(우클릭, 수평면만 — 허공·벽에는 거부해 분실 없음), 문 7개 열기/닫기(유리·나무·철 소리, 출입문 벨, 비상구는 잠김), 가이드 연동(냄비·업무수첩 등을 집으면 해당 단계 완료) |
| 오디오 (Phase 3) | AudioDirector: 버스 6개 + 방별 리버브(화장실·복도·계단·창고·전기실·주방), 변형 랜덤·연속 반복 금지·최소 간격, 위치 환경음 46개(냉장고·형광등·에어컨·환풍기·빗소리·차 소리·배전반), 벽시계 초침·물방울, 바닥 재질별 발걸음, 손님 수에 따른 웅성거림·타이핑, 대화 중 −6 dB, '정적' 스냅샷 — **현재 음원은 합성 임시음** |
| 조리·배달 (Phase 4) | 메뉴 12종(계란라면·짜파게티·불닭볶음면·떡볶이·김치볶음밥·스팸마요덮밥·감자튀김&너겟·핫도그·아이스 아메리카노·복숭아 아이스티·탄산음료·라면 세트)을 재료를 하나씩 집어 직접 조리. 냄비·프라이팬·그릇·접시·컵·쟁반이 내용물·물·얼음·기름·온도·젓기 상태를 가지며, 익은 정도에 따라 모델 교체(생면→익은 면, 생계란→익은 계란, 빈 컵→얼음 컵→음료, 빈 그릇→완성 요리). 싱크대·인덕션 2·라면조리기·튀김기·전자레인지·제빙기·커피머신·냉장/냉동고·음료냉장고·쓰레기통. 쟁반에 최대 3개 담아 좌석 배달 → 주문과 비교(메뉴·추가 토핑·덜 익음/불음/탐·요청사항·좌석·쟁반). 실패하면 손님 반응 후 쟁반에 남아 회수·폐기·재조리. 주문마다 가이드 단계 자동 생성, 끓는 소리·지글거림은 온도에 따라 커지고 불 끄면 멈춤. 다 쓴 재료는 2초 뒤 선반 보충 |
| 카운터 관리 프로그램 (Phase 5) | 관리 PC에서 여는 「세븐 PC방 관리 프로그램」: **좌석 현황**(홀 배치 그대로 40석 — 이용 중·10분 이하·호출·정리 필요·빈자리·점검중 색 구분, 닉네임·남은 시간, 좌석 상세에서 시간 추가 +1시간 1,200원·좌석 이동·로그아웃), **주문**(접수 대기 → [접수]하면 조리 업무 시작), **메시지**(좌석별 채팅, 답장 선택지), **요청**(처리 상태·경과 시간), **정산**(PC 이용료·음식 매출·처리 요청·늦은 답장). 게임 시계 22:00 시작(실제 1초 = 30초), 선불 시간이 줄고 10분 이하 알림, 0분이면 자동 로그아웃. 홀 모니터 화면도 상태에 맞춰 바뀜(게임 화면·로그인 화면·꺼짐). 프로그램 안에서도 가이드가 이어져 지금 눌러야 할 탭·버튼에 얇은 아이보리 테두리 |
| 고객 요청 (Phase 5) | 채팅으로 들어오는 요청 7종: 마우스·키보드·헤드셋 교체(여분 장비 → 좌석 장비에 사용하면 교체되고 고장 난 장비가 손에 들림 → 카운터 수거함), PC 멈춤(본체 전원 버튼 → 꺼졌다 켜짐), 시간 충전·좌석 이동(프로그램에서 처리), 화장실 휴지(창고 점보롤 → 휴지걸이). 손님이 나가면 자리에 컵라면 용기·캔·휴지·과자 봉지·다 먹은 그릇이 남고 **좌석 정리** 업무가 자동 생성(쟁반에 담기 → 쓰레기통 → 그릇은 싱크대 → 행주로 책상 닦기). 답장이 늦으면 손님이 다시 재촉하고 '늦은 답장'으로 기록. 모든 요청이 가이드 단계와 연결 |
| NPC (Phase 6) | Blender로 만든 사람 10명(김 사장 + 첫날 단골 7명 + 새벽에 들어오는 손님 2명): 공용 뼈대 20개, 거리 기반 스킨 가중치, 옷(후드·셔츠·롱패딩·플리스·가디건·조끼)·머리 모양·안경·마스크·모자·손으로 그린 얼굴, 1인당 약 2.5~2.8천 삼각형. 애니메이션 11종(서기·걷기·대화·결제·앉기/일어서기·앉아서 게임·먹기·손 들어 호출·끄덕임·기대 앉기). 홀 동선 그래프(계단→출입문→카운터→통로→좌석, 기둥에 막힌 길은 충돌 검사로 자동 제외)를 따라 걷고, 출입문은 지나갈 때 열리고 벨이 울린 뒤 닫힘 |
| 손님 행동 (Phase 6) | 단골 7명은 출근 시 자리에 앉아 게임 중(가끔 등을 기대거나 기침·의자 삐걱·마우스 클릭). 요청을 보내면 손을 들고, PC가 멈추면 등을 기대고 멈춘 화면을 봄. 배달하면 말풍선(텍스트) + 끄덕임 → 먹기, 실패면 한숨. 시간이 끝나면 일어나 출입문으로 나가고, 좌석 이동 시 새 자리로 걸어감. 새벽 손님은 계단을 내려와 카운터에서 기다리고, 말을 걸면 결제(시간당 1,200원) → 빈자리 3곳 중 안내(27번은 절대 안 줌) → 그 자리로 걸어가 앉음. 김 사장은 카운터에서 업무를 알려준 뒤 퇴근. 손님에게 말 걸기(E)로 인물별 대사(일부는 이야기 복선). 플레이어는 사람을 통과할 수 없음 |
| 검수 | 자동 테스트 214개 통과 (레벨·충돌·전 구역 보행·문·집기/놓기·가이드·조명·오디오·조리·배달·관리 프로그램·고객 요청·좌석 정리·DAY 1 흐름·NPC 에셋·동선·착석·입장/결제/퇴장·반응) |

렌더 이미지: `renders/` (조감도 `level_00_birdseye.png`, 공간별 1인칭 `level_01~13_*.png`, 에셋 카탈로그 `catalog_*.png`, 인물 `characters_lineup|faces|poses.png`, **실제 Godot 게임 화면** `godot_*.png` — `xvfb-run godot --path game --rendering-driver opengl3 res://tools/capture.tscn -- --no-quest`로 재촬영)

## 폴더 구조

```
blender/                 Blender 파이프라인 (bpy 스크립트가 원본)
  gen_textures.py        절차적 텍스처·간판 생성 → blender/build/textures (git 제외, 재생성 가능)
  assets/*.py            에셋 정의 (hall, counter, kitchen, food, rooms)
  build_assets.py        에셋 빌드 → source/assets_library.blend + game/assets/models/<분류>/*.gltf
  build_level.py         맵 조립 → source/pcbang_level.blend + game/assets/level/pcbang_level.gltf
  render_previews.py     조감도·1인칭 렌더 (Cycles)
  render_catalog.py      에셋 카탈로그 렌더
  characters.py · animations.py · build_characters.py   NPC 인물·뼈대·애니메이션 → game/assets/models/characters
  gen_char_textures.py   옷감·머리카락·피부·얼굴 텍스처
  render_characters.py   인물 라인업·얼굴·동작 렌더
  source/*.blend         원본 Blender 파일
game/                    Godot 4.3 프로젝트
  assets/level|models|textures|fonts
  scripts/guide          가이드 시스템 (GuideManager, GuideTask, GuidePointer)
  scripts/cooking        조리·배달 (CookingSystem, Vessel, Station, RecipeBook, OrderManager)
  scripts/counter        좌석·시계(SeatSystem), 고객 요청(RequestManager), 홀 업무(ServiceSystem, DeviceSpot)
  scripts/npc            NPC(애니메이션·말풍선·걷기), NavGraph(동선), NPCDirector(입장·착석·반응·퇴장), Roster(대사)
  scripts/ui             HUD, 관리 프로그램(CounterProgram)
  scripts/player|level|interaction|quests|core|audio
  tests/test_runner.tscn 자동 검수
  tools/capture.tscn     실제 게임 화면 캡처 (xvfb)
docs/                    설계 문서 (가이드 시스템, 사운드, 에셋·라이선스)
renders/                 검토용 렌더 이미지
```

## 실행

```bash
# 게임 (Godot 4.3 이상)
godot --path game

# 자동 테스트
godot --headless --fixed-fps 60 --path game res://tests/test_runner.tscn -- --no-quest

# 에셋·맵 재생성 (pip install bpy==5.3.0 numpy pillow scipy fonttools)
python3 blender/gen_textures.py
python3 blender/build_assets.py
python3 blender/build_level.py
python3 blender/gen_char_textures.py && python3 blender/build_characters.py
python3 tools/gen_asset_doc.py          # docs/ASSETS.md 표 갱신
python3 blender/render_previews.py        # --quick 로 저해상도
```

Blender 앱 없이 `bpy` 파이썬 모듈(Blender 5.3)로 실제 모델링·UV·재질·glTF 내보내기·Cycles 렌더를 수행합니다. 생성된 `.blend`는 Blender 4.2+/5.x에서 열 수 있습니다.

## 조작

WASD 이동 · 마우스 시점 · Shift 달리기 · Ctrl 웅크리기 · E 상호작용 · 좌클릭 집기 · 우클릭 내려놓기 · F 손전등 · Tab 업무수첩 · Esc 일시정지/설정 · 관리 PC에서 E → 관리 프로그램(마우스로 조작, Esc 닫기)

## 개발 단계

1. ✅ Blender 기반 전체 맵 블록아웃 및 이동 테스트
2. ✅ 공간별 3D 에셋 제작과 텍스처 적용 (1차 — 검토 후 디테일 보강)
3. ✅ 플레이어 이동·충돌·물건 상호작용 (+ 오디오 시스템 기반)
4. ✅ 음식 조리 및 배달 시스템
5. ✅ 카운터 관리 프로그램 및 고객 요청
6. ✅ NPC 모델링·애니메이션·대화
7. DAY 1 전체 플레이
8. DAY 2~5 스토리·공포 이벤트
9. 엔딩 분기·저장·다국어
10. 그래픽 최적화·전체 플레이 테스트

## 알려진 한계

- NPC는 아직 없음 (Phase 6). 좌석마다 앉기 위치 `SEAT_01~40` 마커만 배치.
- 조리 소리(끓는 물·지글거림·튀김기·전자레인지·커피·얼음·계란 깨기·젓기·따르기)도 임시 합성음.
- NPC는 동선 그래프를 따라 움직이며 서로 물리적으로 피하지는 않음(손님 수가 적어 겹칠 일이 드묾). 의자에 앉을 때 잠깐 의자를 통과함.
- 손가락·표정 애니메이션 없음(로우/미드폴리 + 어두운 조명 기준). 얼굴은 텍스처로 그림.
- NPC 비언어 소리(음?·기침·한숨·의자·마우스)도 임시 합성음.
- 카운터 모니터에 보이는 프로그램 화면(3D 텍스처)은 고정 이미지 — 실제 조작 화면은 관리 PC를 열면 나오는 2D 화면.
- 사운드는 시스템 완성, 음원은 `tools/gen_placeholder_sounds.py`로 만든 임시 합성음. 실제 녹음/라이선스 음원으로 같은 파일명(`id_1.wav`…)으로 교체하면 바로 적용됨.
- 카운터 서랍 열기는 아직 없음 — 여분 장비는 카운터 아래 선반에 놓여 있음.
