class_name Roster
extends RefCounted
## Who is who. Text-only lines (no voice acting); non-verbal sounds come from AudioDirector.
## A few lines quietly seed the story (전에 일하던 알바, 비어 있는 27번).

const PEOPLE := {
	"boss_kim": {"label": "김 사장", "talk": ["모르는 거 있으면 업무수첩 봐.", "주문 밀리면 쉬운 것부터 처리하고.", "27번은 건드리지 마. 고장이라니까."]},
	"cust_office": {"label": "롤하는직장인", "talk": ["(헤드셋을 한쪽만 벗는다) 네?", "내일 출근인데… 한 판만 더 하고 갈게요.", "아 네, 수고 많으세요."]},
	"cust_hoodie_f": {"label": "새벽감성", "talk": ["(이어폰을 빼며) 네?", "여기 새벽엔 조용해서 좋아요.", "아이스티 맛있었어요."]},
	"cust_puffer": {"label": "막차놓침", "talk": ["막차 놓쳤어요… 첫차까지만 있을게요.", "여기 의자 좀 삐걱거려요.", "네네."]},
	"cust_glasses": {"label": "dkdlel", "talk": ["아 잠깐만요, 지금 한타 중이라…", "(대답 없이 화면만 본다)", "넹."]},
	"cust_heavy": {"label": "치킨은사랑", "talk": ["여기 치킨은 안 팔아요?", "핫도그 하나 더 시킬까…", "수고하세요~"]},
	"cust_jacket": {"label": "광부123", "talk": ["…네.", "(고개만 끄덕인다)", "알바 새로 오셨어요? 전에 있던 분은 갑자기 안 나오던데."]},
	"cust_mask_f": {"label": "ㅇㅇ", "talk": ["(마스크를 고쳐 쓰며) 괜찮아요.", "…", "저기 27번 자리는 왜 맨날 비어 있어요?"]},
	"cust_late_m": {"label": "새벽 손님", "talk": ["(하품) 네…", "잠이 안 와서요.", "여기 몇 시까지 해요?"]},
	"cust_late_f": {"label": "롱패딩 손님", "talk": ["밖에 엄청 추워요.", "충전기 빌릴 수 있어요?", "네, 괜찮아요."]},
}
const WALKIN_ASK := ["자리 있어요? %d시간이요.", "%d시간 할게요. 현금이요.", "%d시간만 할게요."]
const PAY_LINES := ["여기요.", "네, 여기요.", "현금 여기 있어요."]
const SEAT_ANY := "아무 데나 편한 곳에 앉으세요."
const REQUEST_MOOD := {"reboot": "아 뭐야… 멈췄네.", "mouse": "(마우스를 툭툭 친다)", "keyboard": "(키보드를 두드려 본다)",
	"headset": "(헤드셋을 벗어 흔들어 본다)"}
