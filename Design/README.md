# 물류왕 — Design 에셋 가이드

기준: 2026-12-28 통합기획안 v2.11 + `DESIGN_FEEDBACK.md` + `DECISIONS.md` (전 화면 `#1`~`#6` · 공용 일시정지 포함) 및 2026-12-28 사용자 확정 지시. 이 폴더는 엔진용 이미지 원본 납품 경로입니다. 설명·번호·파일명은 **이 README 하나로 관리**하며, 하위 폴더에는 이미지 파일만 저장합니다.

## 폴더와 수량

|경로|PNG 수|설명|
|---|---:|---|
|`Intro/bg/`, `Intro/ui/`|22|인트로 배경6 + UI16 (고정 텍스트 버튼 완성체 반영)|
|`Lobby/bg/`, `Lobby/ui/`|37|로비 배경4 + UI33 (고정 텍스트 버튼 + **v2.4 설정 팝업 UI 8종 추가**, 미사용 `?` 2종 정리)|
|`IdCard/profiles/`, `IdCard/ui/`|55|**레벨별 원형 프로필 18종(`Lv.1~6 × 3종`, 512×512 RGBA)** + 사원증 UI 37종(**`증명사진 고르기` 팝업 UI 9종 추가**)|
|`Locker/bg/`, `Locker/icons/`, `Locker/ui/`|117|라커 배경1 + 장비 54종(`T12·T14·T15·T16·T18` 마감) + UI 62종(5부위 완성 탭 + 미보유 구매 UI 12종 + **상세 팝업 `착용하기·해제하기·기본 착용 중` 버튼 5종 추가**)|
|`Briefing/portraits/`, `Briefing/ui/`|26|확정 상사 A안 6종 + B안 현장 클립보드 UI 20종|
|`Pantry/bg/`, `Pantry/snacks/`, `Pantry/ui/`|100|B안 빨간 주유소 자판기 배경1(`1920×2560`) + S01–S50 간식 50종 + `#2-4` 자판기·술경고·휴식AD·**4필터 탭 칩**·**v2.10 무료 물 빈 배지(`ui_badge_free_water`)** UI 49종 *(시안 6 음주 경고 2종 포함 · 삭제된 구 `#2-5` 팝업·토스트 9종 제거 완료)*|
|`Ranking/bg/`, `Ranking/fx/`, `Ranking/ui/`|60|C안 축제 전광판 배경1 + 축하 FX 10종 + UI 49종(v2.4 5카테고리 완성 탭 `물류왕·분류왕·체력왕·구매왕·정산왕`·`역대 수집 기록`·우상단 왕관 14종 포함)|
|`GrowthTree/bg/`, `GrowthTree/icons/`, `GrowthTree/ui/`|47|`#3 물류대통` 배경1 + 유잭맨 화풍 심볼 6종(`512×512`) + UI 40종(기존 v1.3 23종 + **최신 `GROWTH-03 v1.4` C구역 4갈래 노선도 UI 17종 추가**)|
|`Outbound/bg/`, `Outbound/belt/`, `Outbound/boxes/`, `Outbound/trucks/`, `Outbound/fx/`, `Outbound/ui/`|60|**`#4~#4-6 물류왕 · 출고` 옵션 1 리뉴얼 + v2.10 안 2-B · 하이-탑뷰 배경**: **손그림 하이-탑뷰 창고 배경1(`1920×2560`, 수직 2주차선)** + 메인벨트·옵션1 곡선분기레일·분리스위치 9종 + **송장 세로 확장 0° 직교 상자 4종·테두리 없는 순수 도형 4종(`icon_box_shape_01~04`)·판정 2종 (10)** + **빈 탑뷰 오픈 트럭 2종**·낙하화살표·도크필·FX 13종 + 물량 폭주 경고 비네트 FX 1종 + HUD·피드백·코칭·폭주/출고잔업 리본·**가속 인디케이터(`ui_boost_indicator_x2`)·도크 원형 도형 4종(`icon_dock_shape_01~04`)** UI 26종|
|`Sorting/bg/`, `Sorting/items/`, `Sorting/trucks/`, `Sorting/fx/`, `Sorting/ui/`|52|**`#5~#5-5 분류왕 · 적재` AFTER 리뉴얼 + 하이-탑뷰 배경**: **손그림 하이-탑뷰 창고 배경1(`1920×2560`, `#4` 동일 화풍 · 수직 평행 4주차선)** + **9-슬라이스 원목 작업대**·우드 셀·바닥 스텐실 4종 + 승인 A+B 병맛 탑뷰 물품 12종·황금프레임(13) + **빈 탑뷰 오픈 트럭 4종**·카테고리 배지 4종·카운트필·연기·`#5-5` 0° 김반장 전환트럭+회전바퀴(14) + 황금궤적·초록체크·별빛·가이드·도장 FX 10종 + HUD·진행바·리본·하단바 UI 10종|
|`Pause/bg/`, `Pause/ui/`|11|**인게임 공용 `일시정지 & 근무 포기 확인` (`PDF v2.10 55~56쪽`)**: 철제 창고 셔터 작업장 가림막 배경1(`1920×2560`) + **2줄 현황 확대 일시정지 모달·최대 3줄 경고 확대 포기 모달**·4종 버튼 10종 *(재개 3·2·1은 `Briefing/ui/` 재사용)*|
|`Result/bg/`, `Result/ui/`, `Result/fx/`|28|**`#6 근무 결과 · 일당 급여 명세서` (`PDF v2.11 57~58쪽` + 12/28 최종 보완)**: 퇴근 데스크 배경1(`1920×2560`) + 스크롤 대응 급여봉투·영수증·**3종 빈 리본(`clear` 빈 골드 통일)**·**돌출 수정 사유 필**·도장·배지·4종 버튼·정산 지연 모달·**`다시 확인` 버튼 3종(`#0` 공용)**·**AdMob 결과 보너스 광고 버튼 3종** 24종 + 전용 금빛 축하 FX 3종|
|합계|**615**|전체 12개 장면 폴더(`#1`~`#6` + 공용 `Pause`) **100% 납품 완료** · 대시보드 추가·수정 요청 4/4 완료 · 하위 `.md` 0개|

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

## 신규 납품 완료 에셋 명세 — 277 PNG (`v2.2 · 2026-12-18`)

아래 5개 장면 에셋은 `물류왕_화면기획_통합기획안.pdf` v2.2 (2026-12-17) 기준으로 제작 및 시각 QA 검수를 마치고 본 저장소 `Design/`에 통합 반영했습니다. (장면 하위 폴더 `.md` 문서 **0개** 유지)

### 1. `GrowthTree/` — `#3 물류대통` (`GROWTH-03 v1.3` + **`v1.4` 4갈래 노선도** · 47 PNG)
- `bg/bg_growth_route_3x4.png` (`1920×2560` RGB): 크림 물류 노선도 격자 배경
- `icons/` (6종 · `512×512` RGBA · 유잭맨 화풍 핸드잉크 일러스트): `icon_stat_stamina`, `icon_stat_time`, `icon_stat_capacity`, `icon_node_check`, `icon_node_lock`, `icon_rank_crown`
- `ui/` 기존 v1.3 (23종 · RGBA): `ui_growth_header_bar`(`물류대통`), `btn_back_{default,pressed}`, `ui_effect_summary_panel`, `ui_route_line_{done,locked}`, `ui_station_node_{past,current,future,selected_ring}`, `ui_station_lv_badge_{done,current,locked}`, `ui_station_label_pill_{done,current,locked}`, `ui_detail_sheet_panel`, `ui_status_pill_{achieved,current,locked}`, `ui_condition_box`, `ui_unlock_slot_chip`, `ui_unlock_profile_chip`
- `ui/` **v1.4 4갈래 노선도 신규 추가 (17종 · 4x 슈퍼샘플링 · 광택 돌출 0%)**: `ui_hub_czone`(`C구역` `208×208`), `ui_stat_chip_{stamina,income,speed,accuracy}`(`310×132`), `ui_node_done_{stamina,income,speed,accuracy}`(`136×136`), `ui_node_active_{stamina,income,speed,accuracy}`(`136×136`), `ui_node_locked_v14`(`136×136`), `ui_node_selected_ring_v14`(`168×168`), `ui_goal_detail_bar`(`1340×184`), `ui_promotion_status_bar`(`1340×184`)

### 2. `Ranking/` — `#2-5 랭킹` (`RANK-02-5 v2.1` · 60 PNG)
- `bg/bg_ranking_festive_3x4.png` (`1920×2560` RGB): C안 축제 전광판 배경
- `fx/` (10종 · RGBA): `fx_sunburst_rays_gold`, `fx_firework_{gold,mint,coral}`, `fx_sparkle_star_{gold,white}`, `fx_confetti_{gold,coral,mint,sky}`
- `ui/` (49종 · RGBA): 헤더 마퀴(`✦ 랭킹 ✦`), `btn_back_{default,pressed}`, **우상단 왕관 `btn_growth_crown_{default,pressed}`**, **5카테고리 탭 트랙 + 10종 완성 탭(`물류왕·분류왕·체력왕·구매왕·정산왕` — `btn_cat_speed_*`=`분류왕`, `btn_cat_pay_*`=`정산왕`)**, **`ui_alltime_only_bar`(`역대 수집 기록`)**, 주간/역대 탭, 1·2·3위 카드·단상·왕관/메달, 순위 리스트/내 순위 고정 바, `형님, 한 판 더!` CTA(일반/저체력), 오류 배너/재시도, 저체력 모달/딤드

### 3. `Pantry/` — `#2-4 탕비실 · 자판기` (`PANTRY-02-4 v1.5` · bg 1 + ui 49 + snacks 50 = 100 PNG)
- `bg/bg_pantry_red_vending_3x4.png` (`1920×2560` RGB): B안 빈티지 레드 주유소 자판기 본체 (무문구 간판·빈 진열창·무문구 배출구)
- `ui/` `#2-4 자판기` (32종): `btn_back_{default,pressed}`, `ui_marquee_sign_panel`(빈 베이스 · `아조씨 주유소` 런타임), `ui_pantry_hud_strip`, `ui_hp_{track,fill_normal,fill_warning,fill_critical}`, `icon_currency_won`, `ui_shelf_divider_bar`, `ui_snack_card_{default,pressed,disabled,alcohol,alcohol_pressed}`, `ui_badge_{alcohol_warn,free_water,comedy}`, `btn_buy_price_{default,pressed,disabled}`, `btn_buy_alcohol_{default,pressed}`(`위험 안내 보기`), `ui_dispenser_chute_overlay`(무문구 배출구), `btn_rest_ad_bar_{default,pressed,disabled}`, `btn_rest_ad_chip_{default,pressed,disabled}`(`휴식 AD`), **4필터 탭 빈 칩 2종 `ui_filter_chip_{default,active}`(`260×96` · `전체·일반·병맛·술` 런타임 텍스트용)**
- `ui/` `#2-4` 팝업·거래복구·**시안 6 음주 경고** (17종): `ui_dimmed_backdrop_full`, `ui_alcohol_modal_panel`(`술 구매 전 안내`), `btn_alcohol_buy_{default,pressed}`(`그래도 구매`), `btn_alcohol_cancel_{default,pressed}`(`취소`), `ui_rest_ad_modal_panel`(`휴식 (광고 보상)`), `btn_rest_short_{default,pressed}`(`+10%`), `btn_rest_long_{default,pressed}`(`+30%`), `btn_modal_close_{default,pressed}`(`닫기`), `btn_check_purchase_{default,pressed}`(`구매 결과 확인`), **`icon_alcohol_19`**(`256×256` RGBA · 빨간 원형 `19` 단독 아이콘 · 4x SSAA), **`ui_alcohol_warning_banner`**(`760×196` RGBA · 시안 6 확정본 `음주 근무 주의! / 술 마시고 오분류하면 즉시 퇴근!`)
- *(v2.4 삭제 반영: 구 `#2-5` 간식 보충 완료 팝업 8종 및 토스트 패널 1종 제거 완료 · 회복 안내 토스트는 엔진 자체 UI 사용)*

### 4. `Locker/` — `#2-2 락커룸` (`ITEM-02-2 v1.5` · 117 PNG)
- `bg/bg_locker_interior.png` (`1920×2560` RGB): 열린 청록 라커 내부 배경
- `icons/` (54종 · `512×512` RGBA): 장갑 8 + 모자 10 + 얼굴 10 + 신발 8 + 도구 18(`T12` 마트 미니카트 · `T14` 4단 은색 철가방 · `T15` 문어발 집게봉 · `T16` 부적 핸드파렛트 · `T18` 파란 2륜 리어카 포함)
- `ui/` (62종 · RGBA): 안 1 상단 딤드·효과바·5부위 완성 탭(`모자·얼굴·장갑·신발·도구`)·장비 카드/배지/상세 팝오버 + **4x HD `btn_info_*`/`icon_check_*`** + **v2.2 미보유 구매 UI 12종** + **v1.5 상세 팝업 액션 버튼 5종(`440×136` · 광택 돌출 0%)**: `btn_equip_{default,pressed}`(`착용하기`), `btn_unequip_{default,pressed}`(`해제하기`), `btn_basic_equipped_disabled`(`기본 착용 중`)

### 5. `Briefing/ui/` — `#2-3 근무 브리핑` (`BRIEF-02-3 v1.4` · 20 PNG + 기존 `portraits/` 6 PNG = 26 PNG)
- `ui/` (20종 · RGBA): `ui_dimmed_backdrop`, `ui_briefing_clipboard_panel`(`오늘의 근무 브리핑`), `ui_boss_portrait_frame`, `ui_boss_speech_bubble`, `ui_postit_{goal,time}_card`(유잭맨 화풍 박스·스톱워치 적용), `btn_work_start_{default,pressed,disabled}`(`작업 시작!`), `btn_close_x_{default,pressed}`, `ui_countdown_badge_{3,2,1}`, `ui_countdown_go`(`드르륵!`), `ui_error_modal_panel`, `btn_retry_{default,pressed}`, `btn_back_lobby_{default,pressed}`

### 6. `IdCard/profiles/` & `IdCard/ui/` — `#2-1 사원증` 보완 (`BADGE-02-1 v1.8` · +27 PNG = 55 PNG)
- `profiles/` (**18종 · `512×512` RGBA 순수 원형 · 네모 그림자 없음**): `profile_lv1_{01..03}` ~ `profile_lv6_{01..03}` (`Lv.1 물류 인턴 아조씨` ~ `Lv.6 물류왕` 각 3종)
- `ui/` `증명사진 고르기` 팝업 UI (**9종**): `btn_photo_picker_{default,pressed}`(사진 우하단 돋보기), `ui_profile_picker_modal_panel`(`증명사진 고르기`), `ui_profile_slot_{default,selected,locked}`, `ui_profile_lv_divider_pill`, `btn_apply_{default,pressed}`(`적용`)

### 7. `Lobby/ui/` — `#2 메인로비` `설정` 팝업 보완 (`LOBBY-02 v1.9 · DEV-03` · +8 / -2 = 37 PNG)
- `ui/` `설정` 팝업 UI (**8종**): `ui_settings_modal_panel`(`설정` · 저장 버튼 없음), `btn_settings_close_{default,pressed}`(4x HD `[✕]`), `ui_settings_row_panel`, `btn_toggle_{on,off}`(4x HD `ON`/`OFF` 토글), `btn_settings_link_{default,pressed}`(`보기 ›`)
- *(DEV-05 반영: 로비 미니 사원증 미사용 `?` 버튼 `btn_rank_help_{default,pressed}` 2종 제거 완료)*

### 8. `Outbound/` — `#4~#4-6 물류왕 · 출고` (`OUTBOUND-04 · 옵션 1 + 안 2-B · 하이-탑뷰 배경` · 60 PNG · 2026-12-23)
- `bg/` (**1종** · `1920×2560` RGB): `bg_outbound_warehouse_v2_3x4.png` (**손그림 코믹 하이-탑뷰 리뉴얼** — 스포트라이트 2등·우드 데크·양측 선반·노랑-검정 경고선·**트럭 중심 `22.6% · 77.4%` 수직 평행 노란 주차선 2베이**)
- `belt/` (**9종** · RGBA): `belt_main_frame`(`520×1360` · 중앙 투명 프레임 — **반드시 아래에 `belt_roller_tile`(`384×256`) 수직 타일 스크롤 배치** + 상단 `belt_entry_gate`(`540×120`)), **옵션 1 곡선 발광 분기 레일 4종** `belt_fork_rail_{left,right}_{active,inactive}`(`600×560` · 좌우 대칭), **독립 분리 스위치 2종** `ui_switch_hub_base`(`320×320`) + `ui_switch_arrow`(`220×220` · 기본 방향 우측 `→`, Godot `rotation_degrees` 좌분기 `145°` / 우분기 `35°`)
- `boxes/` (**10종** · RGBA): **안 2-B 송장 세로 확장 0° 직교 빈 박스 4종** `box_parcel_{default,hint_metro,hint_other,gold}`(`512×512` · 바코드/하단음각 제거 · 세로 확장 흰 송장), **박스 전용 테두리 없는 순수 도형 4종** `icon_box_shape_01~04`(`160×160` · 4x SSAA · 파랑 `●` / 청록 `▲` / 주황 `■` / 황금 `★` — **`512²` 박스 합성 권장 중심 `(256, 326)` [`0.500, 0.637`], 크기 `186×186`**), `badge_box_{check,wrong}`(2종 · `256×256`)
- `trucks/` (**13종** · RGBA): **빈 탑뷰 오픈 트럭 2종** `truck_outbound_empty_metro`(수도권 블루 · `480×760`) & `truck_outbound_empty_other`(그 외 국내 오렌지 · `480×760`), 박스 낙하 발광 화살표 2종 `fx_drop_arrow_{metro,other}`(`192×220`), 하단 콤팩트 라벨·게이지 빈 필 `ui_outbound_dock_pill`(`460×136`), 배기 연기 `fx_truck_exhaust_puff`(`256×256`), 기존 유지 7종 `ui_truck_load_{track,fill,fill_full}`(`540×72`), `ui_truck_depart_bubble`(`320×160`), `fx_truck_full_spark`(`384×256`), `fx_truck_depart_speedlines`(`384×256`), `icon_truck_selected_check`(`192×192`)
  - **엔진 동적 적재 `bed_rect` 규격 (2대 0px 오차 일치)**: `Rect2(119, 70, 242, 391)` (`X 24.8%~75.2%, Y 9.2%~60.7%`) — 적재 단계별 트럭 스프라이트 없이 빈 트럭 짐칸에 0° 박스를 직접 쌓고, 만차 시 `position.y` 하향 + 배기 연기 출발 연출
  - *(구 3/4 측면 트럭 6종 `truck_{metro,other}_{empty,loading,full}` 및 구 대형 사각 도크 카드 2종 `ui_truck_dock_{active,inactive}` 삭제 정리 완료)*
- `fx/` (**1종** · RGBA): `#4-4` 물량 폭주 풀스크린 붉은 경고 비네트 `fx_rush_warning_vignette`(`960×1280` · 중앙 100% 투명 · 펄스 알파 연출용)
- `ui/` (**26종** · RGBA · 4x SSAA · 광택 돌출 0%): `ui_hud_top_panel`(`1760×380`), `ui_hud_goal_card`(`560×176`), `ui_hud_timer_card_{normal,urgent}`(2종 · `560×176`), `btn_sound_{on,off}_{default,pressed}`(4종 · `176×176`), `btn_pause_{default,pressed}`(2종 · `176×176`), `ui_ingame_hp_{track,fill_normal,fill_warning,fill_critical}`(4종 · `1120×68`), `ui_feedback_{ok,wrong}_panel`(2종 · `360×220`), `ui_boss_coach_frame`(`300×340` · 기존 `Briefing/portraits/boss_lv1_kim.png` 재사용), `ui_boss_coach_bubble`(`340×200`), `ui_guide_tap_banner`(`1160×160` · `시작 후 탭하면 좌우가 바뀌어요`), `#4-4` 물량 폭주 경고 리본 `ui_event_banner_rush`(`1080×200` · 빈 프레임), `#4-6` 출고 잔업 리본 `ui_event_banner_outbound_overtime`(`1080×200` · 빈 프레임), **v2.10 신규 5종: 우측 가속 인디케이터 `ui_boost_indicator_x2`(`256×256` · `⚡ x2 가속`) · 도크 고대비 도형 4종 `icon_dock_shape_01~04`(`160×160` · 파랑 `●` / 청록 `▲` / 주황 `■` / 황금 `★`)**
- *(재사용 공용 에셋: 카운트다운 `3·2·1`은 `Briefing/ui/ui_countdown_badge_{3,2,1}.png`, 김반장 초상화는 `Briefing/portraits/boss_lv1_kim.png`, 음주 경고는 `Pantry/ui/icon_alcohol_19.png` 및 `ui_alcohol_warning_banner.png` 공용 사용)*

### 9. 엔진 검수 피드백 반영 수정 — 17 PNG 교체 (`engine/docs/DESIGN_FEEDBACK.md` · 2026-12-20)
- **이름 입력창 2종 (`Intro/ui/ui_name_input_field.png`, `IdCard/ui/ui_rename_input_field.png` · `806×126`):** 상단 내부 베이지 그림자를 둥근 내부 마스크 안쪽에만 클리핑하여 좌·우상단 모서리 외곽선 끊김 제거 (4x SSAA).
- **락커룸 모달 하단 버튼 6종 12 PNG (`Locker/ui/btn_{detail_close,purchase_cancel,purchase_confirm,equip,unequip,basic_equipped}_*.png`):** 전체 캔버스 `440×136`, 실버튼 `434×135`(`pressed` `434×129`), 동일 여백·테두리·하단 3D 입체감 단일 마스터 규격 통일 및 `btn_detail_close_{default,pressed}` 색상을 노랑에서 중립 크림색으로 변경.
- **랭킹 불꽃놀이 FX 3종 (`Ranking/fx/fx_firework_{gold,coral,mint}.png` · `320×320`):** 원형 반투명 배경 100% 제거, 불꽃 선·별빛·스파크만 순수 투명 배경(RGBA)으로 4x SSAA 재생성.

### 10. `Sorting/` — `#5~#5-5 분류왕 · 적재` (`SORT-05 v2.8 · AFTER 리뉴얼 확정` · 52 PNG · 2026-12-21)
- `bg/` (**5종**): `bg_sorting_warehouse_v2_3x4.png`(`1920×2560` RGB · **손그림 코믹 하이-탑뷰 리뉴얼** · `#4`와 동일 화풍 · 스포트라이트 2등·좌우 선반/미니벨트·**수직 평행 노란 4주차 베이**), `bg_sorting_hidden_reveal.png`(`1024×1024` RGBA · `#5-4` 잔업 바닥 유잭맨 스텐실), **`ui_wood_table_frame_9slice.png`(`512×512` RGBA · 9-슬라이스 원목 작업대)**, `ui_wood_slot_empty.png`(`256×256` RGBA · 나무 음각 셀), `ui_wood_slot_selected.png`(`256×256` RGBA · 황금 선택 셀)
  - **9-슬라이스(`NinePatchRect`) `5×4`·`6×6`·`8×10` 넘침 방지 규격**: `patch_margin_{left,top,right,bottom} = 44px`, 내부 격자 여백 권장 `50px` (`cell = floor(min((table_w - 100) / cols, (table_h - 100) / rows))`) → 모든 격자 비율에서 안쪽 테두리 안쪽으로 완전 수납
  - **배경 4주차 베이 X 중심 좌표**: `14.2% · 38.1% · 62.0% · 85.8%` (각 베이 폭 `23.8%`)
- `items/` (**13종** · `512×512` RGBA · 승인 A+B 퓨전 탑뷰 1:1 정사각 통일): 과일 3종 `item_fruit_{apple,grapes,watermelon}`, 장난감 3종 `item_toy_{bear,duck,robot}`, 옷 3종 `item_cloth_{tshirt,jeans,dress}`, 공 3종 `item_ball_{soccer,basketball,tennis}`, 황금 물품 공용 테두리 `fx_item_gold_frame`
- `trucks/` (**14종** · RGBA): **빈 탑뷰 오픈 트럭 4종** `truck_sort_empty_{fruit,toy,clothes,ball}`(`384×640`), 원형 카테고리 심볼 배지 4종 `icon_cat_badge_{fruit,toy,clothes,ball}`(`192×192` · 100% 불투명 크림 메달리온 + 실물 A+B 아이콘), 하단 카운트 빈 필 `ui_truck_count_pill`(`280×96`), 배기 연기 `fx_truck_exhaust_puff`(`256×256`), 만차 배지 `ui_badge_truck_full_depart`(`440×240`), `#5-5` 0° 김반장 전환 트럭 `truck_handoff_kim`(`768×512`) + **분리 회전 바퀴 `truck_wheel_common`(`128×128`)** + 속도선 `fx_handoff_speedlines`(`512×320`)
  - **빈 트럭 4종 엔진 동적 적재 `bed_rect` 규격 (±1px 일치)**: `Rect2(90, 58, 204, 337)` (`X 23.4%~76.6%, Y 9.1%~61.7%`)
  - **`#5-5` 김반장 트럭(`768×512`) 회전 바퀴 중심 앵커**: 뒷바퀴 `(212, 407)` [`0.276, 0.795`], 앞바퀴 `(578, 407)` [`0.753, 0.795`]
- `fx/` (**10종** · RGBA): 황금 스와이프 궤적 `fx_swipe_trail_gold`(`512×128` · 좌우 심리스 타일 · Godot `Line2D` 텍스처), 플라잉 초록 체크 `fx_fly_check_green`(`192×192`), 황금 별빛 버스트 `fx_sparkle_burst_gold`(`256×256`), 첫 출근 손 가이드 `ui_guide_hand`(`256×256`), 점선 화살표 `ui_guide_dotted_arrow`(`512×128`), 드래그 노란 체크 `icon_drag_check_yellow`(`192×192`), 수량 버블 2종 `ui_drag_count_bubble_{normal,full}`(`260×160`), 잔업 스탬프 `fx_overtime_perfect`(`760×380`), 분류 완료 도장 `fx_sorting_complete_stamp`(`560×280`)
- `ui/` (**10종** · RGBA · 전부 빈 프레임): `ui_sort_hud_panel`(`1760×340`), `ui_sort_progress_{track,fill_normal,fill_overtime}`(`1560×64`), `ui_event_banner_{overtime,restock}`(`1080×200`), `ui_bottom_guide_bar_{default,bonus,error}`(`1760×156`), `ui_handoff_speech_bubble`(`760×360`)

### 11. `Pause/` — 인게임 공용 `일시정지 & 근무 포기 확인` (`PDF v2.10 55~56쪽` · 11 PNG · 2026-12-22 보완)
- `bg/` (**1종** · `1920×2560` RGB): `bg_pause_shutter_3x4.png` (철제 창고 셔터 작업장 가림막 · 하단 노랑-검정 경고 스트라이프 · `#4`/`#5` 공용)
- `ui/` (**10종** · RGBA): `ui_pause_modal_panel`(`1080×1260` · `일시정지` 클립보드 빈 프레임 · **v2.10 현황 박스 `87px→161px` 2줄 확대**), `btn_resume_{default,pressed}`(`720×168` · `이어하기`), `btn_giveup_{default,pressed}`(`720×152` · `근무 포기`), `ui_giveup_confirm_panel`(`1080×1180` · `근무를 포기할까요?` 빨간 경고 헤더 빈 프레임 · **v2.10 코랄 경고 칸 `213px→285px` 최대 3줄 확대**), `btn_keep_working_{default,pressed}`(`720×168` · `계속 근무`), `btn_confirm_giveup_{default,pressed}`(`620×152` · `포기하기`)
- *(재사용 공용: 이어하기 재개 `3·2·1` 카운트다운은 `Briefing/ui/ui_countdown_badge_{3,2,1}.png` 그대로 사용)*

### 12. `Result/` — `#6 근무 결과 · 일당 급여 명세서` (`PDF v2.11 57~58쪽` · 28 PNG · 2026-12-28 최종 보완)
- `bg/` (**1종** · `1920×2560` RGB): `bg_result_desk_3x4.png` (C구역 퇴근 노을 창고 사무실 책상 배경)
- `ui/` (**24종** · RGBA): `ui_result_envelope_receipt`(`1480×1560` · 크라프트 급여봉투 + 톱니 영수증 빈 프레임 · 본문 스크롤 대응 고정 점선 2줄 제거), `ui_result_ribbon_{clear,fail,danger}`(3종 · `1240×280` · **전부 빈 리본 통일 — `clear` 구 `"목표 달성!"` 제거해 엔진 폰트 일괄 적용**), `ui_result_reason_pill`(`520×110` · **상단 흰 광택 테두리 돌출 0px 수정**), `ui_result_stat_box`(`420×180`), `ui_result_total_box`(`1240×176`), `ui_stamp_settled`(`420×180` · `정산 완료!`), `ui_badge_new_record`(`220×96` · `NEW!`), `btn_play_again_{default,pressed}`(`1280×176` · `형님, 한 판 더!`), `btn_go_pantry_{default,pressed}`(`1280×176` · `탕비실 가기`), `btn_go_ranking_{default,pressed}`(`620×156` · `랭킹`), `btn_go_lobby_{default,pressed}`(`620×156` · `로비로`), `ui_settle_pending_modal`(`1080×680` · `급여 입금 확인 중...`), **신규 `btn_recheck_{default,pressed,disabled}`(3종 · `620×156` · `"다시 확인"` 골드 버튼 · `btn_go_lobby` 동일 캔버스/여백/곡률 · `#6` 정산 대기 및 `#0` 업데이트/점검 공용)**, **신규 `btn_result_ad_bonus_{default,pressed,disabled}`(3종 · `1280×124` · 좌측 `▶ AD` 배지 + 중앙 빈 에메랄드 바 · `btn_rest_ad_bar` 동일 규격 · AdMob 보너스 ₩10,000 런타임 문구 출력용)**
- `fx/` (**3종** · RGBA · B안 전용 금빛 이펙트): `fx_result_sparkle_gold`(`256×256` · 금빛 4각 반짝이 별), `fx_result_glow_orb`(`192×192` · 금빛 보케 빛알갱이), `fx_result_confetti_gold`(`192×192` · 곡선 메탈릭 금박 컨페티)

### 13. v2.10 반영 업데이트 요약 — 신규 5 PNG + 수정 4 PNG (총 9종 · 2026-12-22)
- **`Outbound/ui/` 신규 5종**: `ui_boost_indicator_x2.png`(`256×256` · 길게 누르기 가속 상태 표시), `icon_dock_shape_01~04.png`(각 `160×160` · 파랑 `●` / 청록 `▲` / 주황 `■` / 황금 `★` 고대비 도형 배지)
- **`Pause/ui/` 수정 2종**: `ui_pause_modal_panel.png`(현황 박스 `87→161px` 2줄 대응), `ui_giveup_confirm_panel.png`(코랄 경고 칸 `213→285px` 최대 3줄 대응)
- **`Result/ui/` 수정 1종**: `ui_result_envelope_receipt.png`(내부 고정 점선 2줄 제거 — 본문 `ScrollContainer` + 하단 입금액·3버튼 고정 대응)
- **`Pantry/ui/` 수정 1종**: `ui_badge_free_water.png`(`204×56` · 구 `"무료 · 30%"` 텍스트 제거, 런타임 `"무료 3/3" → "소진 0/3"` 출력용 빈 배지화)

### 14. 안 2-B 대형 순수 도형 박스 & `#4`·`#5` 손그림 하이-탑뷰 배경 통일 — 신규 4 PNG + 교체 6 PNG (총 10종 · 2026-12-23)
- **`Outbound/boxes/` 교체 4종 + 신규 4종 (안 2-B)**: `box_parcel_{default,gold,hint_metro,hint_other}.png`(`512×512` · 바코드/하단음각 제거 및 흰 송장 세로 확장), `icon_box_shape_01~04.png`(`160×160` RGBA · 원형 테두리 없는 순수 `● ▲ ■ ★` 4종 — 박스 중앙 `(256, 326)` 크기 `186×186` 합성 권장, 트럭 지붕은 기존 `Outbound/ui/icon_dock_shape_01~04.png` 유지)
- **`Outbound/bg/` & `Sorting/bg/` 교체 2종 (손그림 하이-탑뷰 통일)**: `Outbound/bg/bg_outbound_warehouse_v2_3x4.png`(`1920×2560` · 수직 평행 2주차 베이 `22.6% · 77.4%`), `Sorting/bg/bg_sorting_warehouse_v2_3x4.png`(`1920×2560` · 수직 평행 4주차 베이 `14.2% · 38.1% · 62.0% · 85.8%`)

### 15. `DESIGN_FEEDBACK.md` 필수 3건 & `#6` AdMob 보너스 버튼 마감 — 신규 6 PNG + 교체 2 PNG (총 8종 · 2026-12-28)
- **신규 3종 (`Result/ui/btn_recheck_{default,pressed,disabled}.png` · `620×156` RGBA)**: `"다시 확인"` 골드 버튼 (`btn_go_lobby_default/pressed`와 동일 캔버스·투명 여백·곡률·높이 일치 · `#6` 정산 대기 모달 및 `#0` 타이틀 업데이트/점검 모달 공용)
- **교체 1종 (`Result/ui/ui_result_reason_pill.png` · `520×110` RGBA)**: 상단 흰 광택 하이라이트를 진갈색 둥근 테두리 안쪽 마스크로 클리핑해 모서리 돌출 `0px` 완전 제거
- **교체 1종 (`Result/ui/ui_result_ribbon_clear.png` · `1240×280` RGBA)**: 구워져 있던 `"목표 달성!"` 문구를 제거한 빈 골드 리본 (`fail`/`danger`와 런타임 폰트 스타일 통일 · 외곽/꼬리 변경 `0px`)
- **신규 3종 (`Result/ui/btn_result_ad_bonus_{default,pressed,disabled}.png` · `1280×124` RGBA)**: `#6` 결과 화면 AdMob 보너스 광고(`+₩10,000` · 일 3회) 전용 에메랄드 바 (`btn_rest_ad_bar` 동일 규격 · 좌측 `▶ AD` 배지 포함 · 중앙/우측 빈 프레임으로 `630/720/960` 동적 텍스트 대응)

장면별 제작 세부사항은 실제 이미지와 최신 통합기획 PDF를 함께 확인합니다. 이 README는 에셋 존재/파일명/납품 상태를 설명하며 엔진 임포트 및 구현 완료를 의미하지 않습니다.
