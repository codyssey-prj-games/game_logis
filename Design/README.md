# 물류왕 — Design 에셋 가이드

기준: 2026-12-17 통합기획안 v2.2, 42페이지 및 2026-12-18 사용자 확정 지시. 이 폴더는 엔진용 이미지 원본 납품 경로입니다. 설명·번호·파일명은 **이 README 하나로 관리**하며, 하위 폴더에는 이미지 파일만 저장합니다.

## 폴더와 수량

|경로|PNG 수|설명|
|---|---:|---|
|`Intro/bg/`, `Intro/ui/`|22|인트로 배경6 + UI16|
|`Lobby/bg/`, `Lobby/ui/`|31|로비 배경4 + UI27|
|`IdCard/ui/`|28|사원증 UI|
|`Briefing/portraits/`|6|확정된 상사 A안 개별 초상화|
|`Pantry/snacks/`|50|S01–S50 간식 개별 이미지|
|합계|**137**|기존81 + 간식50 + 상사6|

## 적용 규칙

- 고정 문구 버튼은 텍스트가 포함된 PNG가 최종본입니다. 버튼 글자를 런타임에서 다시 얹으면 중복되므로 엔진에서 조정해야 합니다.
- X·? 등 심볼 버튼과 이름·점수·대사 등 동적 텍스트용 빈 패널은 별도 용도입니다.
- 공용 배경은 1920×2560, 간식과 상사는 512×512 RGBA 투명 PNG입니다. 장면·분류·기존 파일명을 유지합니다.
- 간식/상사는 기존 승인 원화 시트를 개별 분리하고 512 캔버스에 정규화한 이미지입니다. 신규 독립 원화50회 생성본이라는 뜻은 아닙니다.
- 개별 파일의 투명도·테두리·마스터와의 해시 일치를 검수했습니다. 실제 Godot 임포트·모바일 실행 검증은 별도입니다.
- 기존 `engine/assets` WebP와 엔진 코드는 이번 원본 정리 범위에 포함하지 않았습니다.
- 최신 PDF는 `../Plan/물류왕_화면기획_통합기획안.pdf`입니다. Plan HTML은 PDF 전체 내용 동기화가 남아 있습니다.

## 상사 A안 — 6종

공통: 512×512 RGBA, 투명 배경, 중앙 피벗 (0.5, 0.5). 아래 경로는 Design 루트 기준입니다.

|번호|직급|이름|파일 경로|
|---|---|---|---|
|B01|Lv.1|김반장|`Briefing/portraits/boss_lv1_kim.png`|
|B02|Lv.2|박주임|`Briefing/portraits/boss_lv2_park.png`|
|B03|Lv.3|최대리|`Briefing/portraits/boss_lv3_choi.png`|
|B04|Lv.4|정과장|`Briefing/portraits/boss_lv4_jung.png`|
|B05|Lv.5|오센터장|`Briefing/portraits/boss_lv5_oh.png`|
|B06|Lv.6|황회장|`Briefing/portraits/boss_lv6_hwang.png`|

## 간식 — 50종

공통: 512×512 RGBA, 투명 배경, 외곽24px 투명 여백, 중앙 피벗 (0.5, 0.5). 경로는 `Pantry/snacks/<파일명>`입니다. S01 ↔ snack-1처럼 번호를 대응합니다. S21–S50의 engine ID는 제안값이며 활성화·밸런스가 확정된 것이 아닙니다.

S01–S20은 기획서의 20상품, S21–S50은 추가 제안입니다. 가격·회복량은 기존 카탈로그의 시안용 수치로 개발/기획 최종 밸런스와 별도 검증해야 합니다. S18 안전모 푸딩은 수정본(revision 2)입니다.

|번호|이름|엔진 ID|파일명|시안 가격(원)|회복 상한(%p)|상태 / 메모|
|---|---|---|---|---:|---:|---|
|S01|물|`snack-1`|`icon_snack_s01_water.png`|0|별도 규칙/미정|기획서 상품 · 체력30%까지 채움|
|S02|믹스커피|`snack-2`|`icon_snack_s02_instant_coffee.png`|500|10|기획서 상품|
|S03|바나나우유|`snack-3`|`icon_snack_s03_banana_milk.png`|1500|30|기획서 상품|
|S04|초코바|`snack-4`|`icon_snack_s04_chocolate_bar.png`|1200|25|기획서 상품|
|S05|크림빵|`snack-5`|`icon_snack_s05_cream_bun.png`|1800|35|기획서 상품|
|S06|컵라면|`snack-6`|`icon_snack_s06_cup_noodles.png`|2000|40|기획서 상품|
|S07|닭가슴살|`snack-7`|`icon_snack_s07_chicken_breast.png`|2800|50|기획서 상품|
|S08|왕소시지|`snack-8`|`icon_snack_s08_king_sausage.png`|1500|30|기획서 상품|
|S09|프로틴바|`snack-9`|`icon_snack_s09_protein_bar.png`|2400|45|기획서 상품|
|S10|에너지드링크|`snack-10`|`icon_snack_s10_energy_drink.png`|2800|50|기획서 상품|
|S11|소주|`snack-11`|`icon_snack_s11_soju.png`|2500|70|기획서 상품 · 오분류 시 게임오버 위험 안내|
|S12|맥주|`snack-12`|`icon_snack_s12_beer.png`|2500|70|기획서 상품 · 오분류 시 게임오버 위험 안내|
|S13|오징어|`snack-13`|`icon_snack_s13_dried_squid.png`|1500|30|기획서 상품|
|S14|육포|`snack-14`|`icon_snack_s14_beef_jerky.png`|2000|40|기획서 상품|
|S15|매운 닭발|`snack-15`|`icon_snack_s15_spicy_chicken_feet.png`|3200|55|기획서 상품|
|S16|뽁뽁이 젤리|`snack-16`|`icon_snack_s16_bubble_wrap_jelly.png`|700|15|기획서 상품|
|S17|택배박스 케이크|`snack-17`|`icon_snack_s17_parcel_box_cake.png`|3900|60|기획서 상품|
|S18|안전모 푸딩|`snack-18`|`icon_snack_s18_safety_helmet_pudding.png`|1800|35|기획서 상품 · 안전모 수정본 r2|
|S19|왕주먹 주먹밥|`snack-19`|`icon_snack_s19_fist_rice_ball.png`|3200|55|기획서 상품|
|S20|김반장 분노맛 껌|`snack-20`|`icon_snack_s20_foreman_anger_gum.png`|1000|20|기획서 상품|
|S21|삼각김밥|`snack-21`|`icon_snack_s21_triangle_gimbap.png`|미정|별도 규칙/미정|추가 제안 / 미확정|
|S22|군고구마|`snack-22`|`icon_snack_s22_roasted_sweet_potato.png`|미정|별도 규칙/미정|추가 제안 / 미확정|
|S23|삶은 달걀|`snack-23`|`icon_snack_s23_boiled_egg.png`|미정|별도 규칙/미정|추가 제안 / 미확정|
|S24|감자칩|`snack-24`|`icon_snack_s24_potato_chips.png`|미정|별도 규칙/미정|추가 제안 / 미확정|
|S25|캐러멜 팝콘|`snack-25`|`icon_snack_s25_caramel_popcorn.png`|미정|별도 규칙/미정|추가 제안 / 미확정|
|S26|찹쌀떡|`snack-26`|`icon_snack_s26_mochi.png`|미정|별도 규칙/미정|추가 제안 / 미확정|
|S27|도넛|`snack-27`|`icon_snack_s27_donut.png`|미정|별도 규칙/미정|추가 제안 / 미확정|
|S28|딸기우유|`snack-28`|`icon_snack_s28_strawberry_milk.png`|미정|별도 규칙/미정|추가 제안 / 미확정|
|S29|요구르트|`snack-29`|`icon_snack_s29_yogurt_drink.png`|미정|별도 규칙/미정|추가 제안 / 미확정|
|S30|식혜|`snack-30`|`icon_snack_s30_sikhye.png`|미정|별도 규칙/미정|추가 제안 / 미확정|
|S31|모아이 초콜릿|`snack-31`|`icon_snack_s31_moai_chocolate.png`|미정|별도 규칙/미정|추가 제안 / 미확정|
|S32|고무닭 젤리|`snack-32`|`icon_snack_s32_rubber_chicken_jelly.png`|미정|별도 규칙/미정|추가 제안 / 미확정|
|S33|컨베이어 롤케이크|`snack-33`|`icon_snack_s33_conveyor_roll_cake.png`|미정|별도 규칙/미정|추가 제안 / 미확정|
|S34|송장 김스낵|`snack-34`|`icon_snack_s34_waybill_seaweed.png`|미정|별도 규칙/미정|추가 제안 / 미확정|
|S35|반품딱지 쿠키|`snack-35`|`icon_snack_s35_return_label_cookie.png`|미정|별도 규칙/미정|추가 제안 / 미확정|
|S36|안전화 마시멜로|`snack-36`|`icon_snack_s36_safety_boot_marshmallow.png`|미정|별도 규칙/미정|추가 제안 / 미확정|
|S37|목장갑 식빵|`snack-37`|`icon_snack_s37_work_glove_bread.png`|미정|별도 규칙/미정|추가 제안 / 미확정|
|S38|너트볼트 프레첼|`snack-38`|`icon_snack_s38_nut_bolt_pretzel.png`|미정|별도 규칙/미정|추가 제안 / 미확정|
|S39|파렛트 웨하스|`snack-39`|`icon_snack_s39_pallet_wafer.png`|미정|별도 규칙/미정|추가 제안 / 미확정|
|S40|지게차 붕어빵|`snack-40`|`icon_snack_s40_forklift_taiyaki.png`|미정|별도 규칙/미정|추가 제안 / 미확정|
|S41|월급봉투 초콜릿|`snack-41`|`icon_snack_s41_pay_envelope_chocolate.png`|미정|별도 규칙/미정|추가 제안 / 미확정|
|S42|잔업 에너지젤|`snack-42`|`icon_snack_s42_overtime_energy_gel.png`|미정|별도 규칙/미정|추가 제안 / 미확정|
|S43|철근 초코스틱|`snack-43`|`icon_snack_s43_rebar_choco_sticks.png`|미정|별도 규칙/미정|추가 제안 / 미확정|
|S44|소화기 딸기스무디|`snack-44`|`icon_snack_s44_extinguisher_strawberry_smoothie.png`|미정|별도 규칙/미정|추가 제안 / 미확정|
|S45|구름면 솜사탕|`snack-45`|`icon_snack_s45_cloud_noodle_cotton_candy.png`|미정|별도 규칙/미정|추가 제안 / 미확정|
|S46|야광피클 젤리|`snack-46`|`icon_snack_s46_glow_pickle_jelly.png`|미정|별도 규칙/미정|추가 제안 / 미확정|
|S47|뇌정지 푸딩|`snack-47`|`icon_snack_s47_brain_pudding.png`|미정|별도 규칙/미정|추가 제안 / 미확정|
|S48|UFO 마카롱|`snack-48`|`icon_snack_s48_ufo_macaron.png`|미정|별도 규칙/미정|추가 제안 / 미확정|
|S49|블랙홀 도넛|`snack-49`|`icon_snack_s49_black_hole_donut.png`|미정|별도 규칙/미정|추가 제안 / 미확정|
|S50|황금벽돌 카스텔라|`snack-50`|`icon_snack_s50_gold_brick_castella.png`|미정|별도 규칙/미정|추가 제안 / 미확정|

## 이번에 교체한 텍스트 포함 버튼 — 16 PNG

아래 항목은 각각 `_default.png`, `_pressed.png` 두 상태입니다. 경로는 Design 루트 기준입니다.

|경로/파일명 접두어|화면 문구|
|---|---|
|`Intro/ui/btn_confirm`|확인|
|`Intro/ui/btn_retry`|다시 시도|
|`IdCard/ui/btn_cancel`|취소|
|`IdCard/ui/btn_save`|확인|
|`Lobby/ui/btn_cta_charge`|체력 충전 필요!|
|`Lobby/ui/btn_cta_start`|형님 출격 ›|
|`Lobby/ui/btn_tag_locker`|라커룸 ›|
|`Lobby/ui/btn_tag_pantry`|탕비실 ›|

## 이번 인계 범위 외

제작 마스터의 Locker112·Briefing UI20·Ranking60·GrowthTree30·Pantry 배경/UI55는 이번 업로드에 포함하지 않습니다. 최신 확정 기획 및 승인 여부 대조 후 별도 변경 목록으로 관리합니다.

장면별 제작 세부사항은 실제 이미지와 최신 통합기획 PDF를 함께 확인합니다. 이 README는 에셋 존재/파일명/납품 상태를 설명하며 구현 완료를 의미하지 않습니다.
