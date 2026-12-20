"""Build only reviewed Design slots. Run with the existing Pillow installation."""
from hashlib import sha256
from io import BytesIO
import json
import math
from pathlib import Path
import subprocess
from PIL import Image, ImageChops, ImageStat, features

ENGINE = Path(__file__).resolve().parents[1]
SOURCE = ENGINE.parent / "Design"
CATALOG = ENGINE / "data/asset_catalog.json"
TABLE = ENGINE / "docs/ASSET_MANIFEST.md"
SLOTS = {}


def slot(scene, stem, key, target, size, use="적용", folder="ui"):
    rel = f"{scene}/{folder}/{stem}.png"
    SLOTS[rel] = (key, scene + "/" + target, size, use)


def ui(scene, prefix, lines):
    for line in lines.strip().splitlines():
        stem, key, target, size, *status = line.split()
        for state in (["default", "pressed"] if stem.startswith("btn_") else [""]):
            suffix = "_" + state if state else ""
            name = prefix + "." + key if "." not in key else key
            slot(scene, stem + suffix, name + suffix, target, size, status[0] if status else "적용")


for i, name in enumerate(["confident", "presbyopia", "conveyor_chaos", "wet_box",
                          "broken_cart", "pantry_break"], 1):
    slot("Intro", f"bg_intro_{i:02}_{name}", f"title.cut{i:02}", "Art", "cover", "랜덤", "bg")
ui("Intro", "title", """
logo_mullyuwang logo Logo 389×194
obj_sound_on sound_on Sound 62×62
obj_sound_off sound_off Sound 62×62
ui_scrim_bottom_black scrim Art 폭전체
ui_loading_track track Progress 518×14
ui_loading_fill fill Progress 518×14
ui_slow_pill slow Delay 620×52
ui_dimmed_backdrop dim Modal/Dim 전체
ui_error_modal_panel error Modal/Card 630×420
icon_error_alert alert Modal/Alert 82×82
btn_retry retry Modal/Confirm 460×97
ui_name_modal_panel name Modal/Card 632×419
ui_name_input_field field Modal/Input 500×78
btn_confirm confirm Modal/Confirm 460×97
""")
for i, name in enumerate(["00_default_backview", "01_p01_squatting", "02_p02_triumph", "03_p03_humming"]):
    slot("Lobby", "bg_lobby_" + name, f"lobby.p0{i}" if i else "lobby.room",
         "Art", "cover", "적용", "bg")
ui("Lobby", "lobby", """
ui_badge_mini_panel badge Badge 336×244
avatar_lv1_default profile.lv1 Photo 82×82
ui_avatar_circle_frame ring Photo 82×82
ui_rank_pill_bg rank Rank 182×35
ui_hp_track track Battery 216×25
ui_hp_fill_normal normal Battery 216×25
ui_hp_fill_warning warning Battery 216×25
ui_hp_fill_critical critical Battery 216×25
icon_currency_won won Coin 31×31
obj_sound_on sound_on Sound 62×62
obj_sound_off sound_off Sound 62×62
obj_ranking_trophy trophy Ranking 62×62
obj_settings_gear gear Settings 62×62
btn_tag_locker locker Locker 202×104
btn_tag_pantry pantry Pantry 202×104
icon_tag_locker locker_symbol Locker — 심볼포함
icon_tag_pantry pantry_symbol Pantry — 심볼포함
btn_cta_start start Depart 486×113
btn_cta_charge charge Depart 486×113
ui_entry_speech_bubble bubble Bubble 468×112
ui_dimmed_backdrop dim Modal/Dim 전체
ui_settings_modal_panel settings_panel Modal/Card 604×574
ui_settings_row_panel settings_row Modal/SettingsBox 524×78
btn_settings_close settings_close Modal/Close 72×72
btn_settings_link settings_link Modal/Link 115×52 후속연동
""")
slot("Lobby", "btn_toggle_on", "lobby.toggle_on", "Modal/SettingsBox", "128×55")
slot("Lobby", "btn_toggle_off", "lobby.toggle_off", "Modal/SettingsBox", "128×55")
for lv in range(1, 7):
    for idx, var in enumerate(("A", "B", "C"), 1):
        slot("IdCard", f"profile_lv{lv}_{idx:02d}", f"profile.{lv}{var}", "Photo·Picker", "144×144", "적용", "profiles")
ui("IdCard", "badge", """
ui_idcard_popup_panel panel Card 688×554
ui_idcard_card_only card Card — 일체형선택
obj_lanyard_strap_clip strap Card — 일체형선택
obj_pencil_edit pencil Edit/Pencil 48×48
btn_close_x close Close·Option0·Modal/Close 68×71
avatar_lv1_default avatar Photo 144×144
ui_idcard_avatar_frame ring Photo 144×147
ui_empno_pill_bg empno Employee 160×29
ui_idcard_rank_pill_bg rank Rank 235×36
btn_idcard_help help Help 48×51
ui_rank_guide_tooltip_panel guide Options/Card 532×256
ui_qr_card_frame qr_frame Qr 132×136
icon_qr_magnifier magnifier Qr 44×47
img_qr_placeholder qr Qr·Options/Card/Icon 106·406 샘플
ui_qr_enlarged_modal_panel zoom Options/Card 580×601
ui_idcard_hp_track track Battery 506×32
ui_idcard_hp_fill_normal normal Battery 506×32
ui_idcard_hp_fill_warning warning Battery 506×32
ui_idcard_hp_fill_critical critical Battery 506×32
ui_rename_modal_panel rename Modal/Card 632×432
ui_rename_input_field field Modal/Input 500×78
btn_cancel cancel Modal/Cancel 226×91
btn_save save Modal/Confirm 226×91
btn_apply apply Options/Card/Apply 226×91
btn_photo_picker photo_picker Photo 46×46
ui_profile_picker_modal_panel picker_panel Options/Card 630×764
ui_profile_lv_divider_pill lv_pill Options/Card 196×40
ui_profile_slot_default slot_default Options/Card 136×136
ui_profile_slot_selected slot_selected Options/Card 136×136
ui_profile_slot_locked slot_locked Options/Card — 해금전미표시
ui_dimmed_backdrop dim Backdrop·Modal/Dim 전체
""")
slot("Locker", "bg_locker_interior", "locker.bg", "Backdrop", "cover", "적용", "bg")
for icon_path in sorted((SOURCE / "Locker/icons").glob("icon_gear_*.png")):
    stem = icon_path.stem
    gear_id = stem.split("_")[2]
    slot("Locker", stem, f"gear.{gear_id}", "Grid/Card", "140×140", "적용", "icons")
ui("Locker", "locker", """
btn_back back Back 64×68
btn_detail_close detail_close Options/Card 220×67
btn_equip equip Options/Card 220×68
btn_unequip unequip Options/Card 220×68
btn_info info Card/Info 56×56
btn_info_equipped info_equipped Card/Info 56×56
btn_purchase_cancel purchase_cancel Options/Card 220×68
btn_purchase_confirm purchase_confirm Options/Card 220×68
btn_replace_cancel replace_cancel ReplaceBanner 98×42
btn_toast_retry toast_retry Toast 108×52
icon_check_equipped check_equipped Card 48×48
icon_check_replace check_replace Card 48×48
ui_badge_basic_pill basic_pill Card 72×34
ui_badge_unowned_lock unowned_lock Card 44×44
ui_balance_pill balance_pill Header 175×46
ui_card_gear_default card_default Grid/Card 324×282
ui_card_gear_equipped card_equipped Grid/Card 324×282
ui_card_gear_pressed card_pressed Grid/Card 324×282
ui_card_gear_replace_target card_replace Grid/Card 324×282
ui_card_gear_unowned_default card_unowned Grid/Card 324×282
ui_card_gear_unowned_pressed card_unowned_pressed Grid/Card 324×282
ui_detail_category_pill detail_cat Options/Card 140×44
ui_detail_modal_panel detail_panel Options/Card 560×476
ui_dimmed_backdrop dim Options 전체
ui_effect_tag_default effect_tag Grid/Card 170×38
ui_effect_tag_equipped effect_tag_equipped Grid/Card 170×38
ui_effects_strip_panel effects_strip Summary 664×79
ui_empty_state_panel empty_panel Grid 580×228
ui_level_pill_bg level_pill Level 112×56
ui_price_tag_affordable price_ok Grid/Card 170×40
ui_price_tag_shortage price_low Grid/Card 170×40
ui_purchase_modal_panel purchase_panel Options/Card 580×492
ui_replace_banner_panel replace_banner ReplaceBanner 664×52
ui_replace_tag_pill replace_pill Grid/Card 100×32
ui_scrim_top_locker scrim_top Scrim 폭전체
ui_tab_count_bubble tab_bubble Tabs 44×46
ui_toast_fail_panel toast_panel Toast 620×80
""")
slot("Locker", "btn_purchase_confirm_disabled", "locker.purchase_confirm_disabled", "Options/Card", "220×68")
slot("Locker", "btn_basic_equipped_disabled", "locker.basic_equipped_disabled", "Options/Card", "220×68")
for tab_key in ("hat", "face", "glove", "shoe", "tool"):
    slot("Locker", f"btn_tab_{tab_key}_active", f"locker.tab_{tab_key}_active", "Tabs", "126×66")
    slot("Locker", f"btn_tab_{tab_key}_default", f"locker.tab_{tab_key}_default", "Tabs", "126×63")
for generic_tab in ("active", "default", "pressed"):
    slot("Locker", f"btn_tab_{generic_tab}", f"locker.tab_{generic_tab}", "Tabs", "126×63", "공용백업")
for lv, boss_stem in enumerate(("kim", "park", "choi", "jung", "oh", "hwang"), 1):
    slot("Briefing", f"boss_lv{lv}_{boss_stem}", f"brief.boss_lv{lv}", "Manager", "130×130",
         "적용" if lv == 1 else "대기", "portraits")
ui("Briefing", "brief", """
btn_back_lobby back_lobby FailBox 240×79
btn_close_x close Close 68×72
btn_retry retry FailBox 240×79
btn_work_start start Start 460×106
ui_boss_portrait_frame portrait_frame Manager 134×134
ui_boss_speech_bubble speech_bubble Speech 416×140
ui_briefing_clipboard_panel clipboard Card 668×680
ui_countdown_badge_1 cd1 Countdown 180×180
ui_countdown_badge_2 cd2 Countdown 180×180
ui_countdown_badge_3 cd3 Countdown 180×180
ui_countdown_go cd_go Countdown 336×156
ui_dimmed_backdrop dim Backdrop 전체
ui_error_modal_panel error_panel Options/Card 560×362
ui_postit_goal_card postit_goal GoalBox 264×214
ui_postit_time_card postit_time TimeBox 264×214
""")
slot("Briefing", "btn_work_start_disabled", "brief.start_disabled", "Start", "460×106")
slot("Pantry", "bg_pantry_red_vending_3x4", "pantry.bg", "Backdrop", "cover", "적용", "bg")
for snack_path in sorted((SOURCE / "Pantry/snacks").glob("icon_snack_*.png")):
    stem = snack_path.stem
    sid = stem.split("_")[2]
    num = int(sid[1:])
    slot("Pantry", stem, f"snack.{sid}", "Stock/Products", "124×124",
         "적용" if num <= 20 else "대기", "snacks")
ui("Pantry", "pantry", """
btn_alcohol_buy alcohol_buy Options/Card 220×68
btn_alcohol_cancel alcohol_cancel Options/Card 220×68
btn_back back Back 64×65
btn_buy_alcohol buy_alcohol Card 256×51
btn_buy_price buy_price Card 256×51
btn_check_purchase check_purchase Options/Card 260×58
btn_modal_close modal_close Options/Card 230×63
btn_rest_ad_bar rest_bar Rest 640×62
btn_rest_ad_chip rest_chip Rest 130×48
btn_rest_long rest_long Options/Card 450×72
btn_rest_short rest_short Options/Card 450×72
icon_currency_won won Hud 32×32
ui_alcohol_modal_panel alcohol_panel Options/Card 560×475
ui_badge_alcohol_warn badge_alcohol Card 98×28
ui_badge_comedy badge_comedy Card 74×28
ui_badge_free_water badge_water Card 102×28
ui_dimmed_backdrop_full dim Options 전체
ui_dispenser_chute_overlay chute Outlet 640×105
ui_hp_fill_critical critical Battery 200×24
ui_hp_fill_normal normal Battery 200×24
ui_hp_fill_warning warning Battery 200×24
ui_hp_track track Battery 200×24
ui_marquee_sign_panel sign Sign 664×78
ui_pantry_hud_strip hud Hud 664×62
ui_rest_ad_modal_panel rest_panel Options/Card 560×444
ui_shelf_divider_bar shelf Stock 630×18
ui_snack_card_alcohol card_alcohol Card 304×238
ui_snack_card_alcohol_pressed card_alcohol_pressed Card 304×238
ui_snack_card_default card_default Card 304×238
ui_snack_card_disabled card_disabled Card 304×238
ui_snack_card_pressed card_pressed Card 304×238
""")
slot("Pantry", "btn_buy_price_disabled", "pantry.buy_price_disabled", "Card", "256×51")
slot("Pantry", "btn_rest_ad_bar_disabled", "pantry.rest_bar_disabled", "Rest", "640×62")
slot("Pantry", "btn_rest_ad_chip_disabled", "pantry.rest_chip_disabled", "Rest", "130×48")
slot("Ranking", "bg_ranking_festive_3x4", "ranking.bg", "BgArt", "cover", "적용", "bg")
for fx_path in sorted((SOURCE / "Ranking/fx").glob("fx_*.png")):
    stem = fx_path.stem
    slot("Ranking", stem, f"ranking.{stem}", "Fx", "장식", "적용", "fx")
ui("Ranking", "ranking", """
btn_back back Back 58×59
btn_challenge challenge Challenge 670×92
btn_challenge_low_hp challenge_low_hp Challenge 670×92
btn_go_pantry go_pantry Options/Card 230×66
btn_growth_crown growth_crown Growth 58×59
btn_modal_close modal_close Options/Card 230×66
btn_retry retry ErrorBanner 130×44
icon_podium_crown_1st crown_1st Podium 84×84
icon_podium_medal_2nd medal_2nd Podium 72×72
icon_podium_medal_3rd medal_3rd Podium 72×72
ui_alltime_only_bar alltime_only PeriodBar 670×59
ui_caption_pill caption_pill CaptionPill 600×36
ui_cat_tabs_track cat_tabs_track CatTrack 670×52
ui_dimmed_backdrop dim Options 전체
ui_low_hp_modal_panel low_hp_panel Options/Card 560×340
ui_my_rank_pinned_bar my_rank_bar Strip 670×74
ui_podium_card_1st podium_card_1st Podium 212×152
ui_podium_card_2nd podium_card_2nd Podium 212×148
ui_podium_card_3rd podium_card_3rd Podium 212×148
ui_podium_pedestal_1st podium_pedestal_1st Podium 212×118
ui_podium_pedestal_2nd podium_pedestal_2nd Podium 212×94
ui_podium_pedestal_3rd podium_pedestal_3rd Podium 212×80
ui_rank_list_panel list_panel Table 670×340
ui_rank_row_default row_default List/Row 628×66
ui_rank_row_me row_me List/Row 628×66
ui_ranking_header_marquee header_marquee Header 670×78
ui_status_banner_error status_error ErrorBanner 670×56
ui_tabs_track tabs_track PeriodBar 670×59
""")
for cat_slug in ("logis", "speed", "stamina", "buyer", "pay"):
    slot("Ranking", f"btn_cat_{cat_slug}_active", f"ranking.cat_{cat_slug}_active", "CatTabs", "128×43")
    slot("Ranking", f"btn_cat_{cat_slug}_default", f"ranking.cat_{cat_slug}_default", "CatTabs", "128×43")
for tab_slug in ("week", "all"):
    slot("Ranking", f"btn_tab_{tab_slug}_active", f"ranking.tab_{tab_slug}_active", "PeriodBar", "325×49")
    slot("Ranking", f"btn_tab_{tab_slug}_default", f"ranking.tab_{tab_slug}_default", "PeriodBar", "325×49")
slot("GrowthTree", "bg_growth_route_3x4", "growth.bg", "BgArt", "cover", "적용", "bg")
for icon_path in sorted((SOURCE / "GrowthTree/icons").glob("icon_*.png")):
    stem = icon_path.stem
    slot("GrowthTree", stem, f"growth.{stem}", "Icons", "64×64", "보조", "icons")
ui("GrowthTree", "growth", """
btn_back back Back 58×59
ui_condition_box condition_box Detail 610×63 보조
ui_detail_sheet_panel detail_sheet Detail 670×260 보조
ui_effect_summary_panel effect_summary Summary 670×112 보조
ui_goal_detail_bar goal_detail_bar GoalDetail 670×92
ui_growth_header_bar header_bar Header 670×74
ui_hub_czone hub_czone RouteMap 104×104
ui_node_active_accuracy node_active_accuracy RouteMap 68×68
ui_node_active_income node_active_income RouteMap 68×68
ui_node_active_speed node_active_speed RouteMap 68×68
ui_node_active_stamina node_active_stamina RouteMap 68×68
ui_node_done_accuracy node_done_accuracy RouteMap 68×68
ui_node_done_income node_done_income RouteMap 68×68
ui_node_done_speed node_done_speed RouteMap 68×68
ui_node_done_stamina node_done_stamina RouteMap 68×68
ui_node_locked_v14 node_locked_v14 RouteMap 68×68
ui_node_selected_ring_v14 node_selected_ring_v14 RouteMap 84×84
ui_promotion_status_bar promotion_status_bar Promotion 670×92
ui_route_line_done route_line_done RouteMap 120×20 보조
ui_route_line_locked route_line_locked RouteMap 120×20 보조
ui_stat_chip_accuracy chip_accuracy StatBar 155×66
ui_stat_chip_income chip_income StatBar 155×66
ui_stat_chip_speed chip_speed StatBar 155×66
ui_stat_chip_stamina chip_stamina StatBar 155×66
ui_station_label_pill_current label_pill_current RouteMap 155×34 보조
ui_station_label_pill_done label_pill_done RouteMap 155×34 보조
ui_station_label_pill_locked label_pill_locked RouteMap 155×34 보조
ui_station_lv_badge_current lv_badge_current RouteMap 80×32 보조
ui_station_lv_badge_done lv_badge_done RouteMap 80×32 보조
ui_station_lv_badge_locked lv_badge_locked RouteMap 80×32 보조
ui_station_node_current station_node_current RouteMap 104×104 보조
ui_station_node_future station_node_future RouteMap 82×82 보조
ui_station_node_past station_node_past RouteMap 82×82 보조
ui_station_node_selected_ring station_selected_ring RouteMap 112×112 보조
ui_status_pill_achieved status_achieved Detail 110×37 보조
ui_status_pill_current status_current Detail 110×37 보조
ui_status_pill_locked status_locked Detail 110×37 보조
ui_unlock_profile_chip unlock_profile Detail 295×57 보조
ui_unlock_slot_chip unlock_slot Detail 295×57 보조
""")


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ENGINE.parent, text=True).strip()


def encode(image, quality=None):
    data = BytesIO()
    image.save(data, "WEBP", lossless=quality is None, quality=quality or 100, method=5, exact=True)
    raw = data.getvalue()
    with Image.open(BytesIO(raw)) as result:
        if result.size != image.size or (result.mode != image.mode and
                not (image.mode == "RGBA" and result.mode == "RGB" and image.getextrema()[3] == (255, 255))):
            raise ValueError("mode or dimensions changed")
        diff = ImageChops.difference(image, result.convert(image.mode))
        if quality is None:
            if any(high for low, high in diff.getextrema()):
                raise ValueError("RGBA mismatch")
            return raw, None
        mse = sum(ImageStat.Stat(diff).sum2) / (image.width * image.height * 3)
        return raw, round(10 * math.log10(255**2 / max(mse, 1e-10)), 2)


def save(path, data):
    if not path.exists() or path.read_bytes() != data:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)


def digest(path):
    return sha256(path.read_bytes()).hexdigest()


def build():
    scenes = {p.split("/", 1)[0] for p in SLOTS}
    paths = {p.relative_to(SOURCE).as_posix() for p in SOURCE.rglob("*")
             if p.is_file() and p.relative_to(SOURCE).parts[0] in scenes}
    expected = set(SLOTS)
    if paths != expected or git("status", "--porcelain", "--", "Design") or any(
            p.is_symlink() for p in SOURCE.rglob("*")):
        raise SystemExit(f"Review changed Design tree first: {paths ^ expected}")
    commit = git("rev-parse", "origin/main")
    if git("branch", "--show-current") != "main":
        raise SystemExit("Review main revision before conversion")
    previous = json.loads(CATALOG.read_text(encoding="utf-8"))
    old = {a["asset_id"]: a for a in previous["assets"]}
    ids = {row[0] for row in SLOTS.values()}
    if (len({p.casefold() for p in SLOTS}) != len(SLOTS) or len(ids) != len(SLOTS)
            or old.keys() - ids - {"lobby.hero", "lobby.help_default", "lobby.help_pressed"}):
        raise SystemExit("Review ID collision or removed slots")
    items, rows, outputs = [], [], {}
    for rel, (key, target, size, status) in SLOTS.items():
        src = SOURCE / rel
        dest = ENGINE / "assets" / Path(rel).with_suffix(".webp")
        if dest.resolve() != dest or src.resolve() != src:
            raise ValueError(rel)
        uri = "res://" + dest.relative_to(ENGINE).as_posix()
        prev = old.get(key, {})
        if prev.get("local_path") not in (None, uri) or (prev and prev.get("sha256") and dest.exists() and digest(dest) != prev.get("sha256")):
            raise SystemExit(f"Review changed output {rel}")
        bg = "/bg/" in rel
        setting = ("q90" if bg else "lossless-exact") + "-m5-libwebp" + features.version("webp")
        source_hash = digest(src)
        if (prev.get("source_sha256") == source_hash and prev.get("compression") == setting
                and dest.is_file()):
            item = prev
        else:
            with Image.open(src) as image:
                if (bg and (image.mode != "RGB" or image.size != (1920, 2560))) or (not bg and image.mode != "RGBA"):
                    raise ValueError(rel)
                result, quality = encode(image, 90 if bg else None)
                item = dict(asset_id=key, local_path=uri, source=rel, commit=commit,
                            source_sha256=source_hash, sha256=sha256(result).hexdigest(),
                            compression=setting, pixel_size=image.size, alpha=not bg,
                            bytes_in=src.stat().st_size, bytes_out=len(result))
                with Image.open(BytesIO(result)) as webp:
                    item["alpha_out"] = webp.mode == "RGBA"
                if bg:
                    alt, score = encode(image, 82)
                    item.update(psnr=quality, q82_bytes=len(alt), q82_psnr=score)
                if dest.exists() and not prev.get("sha256") and digest(dest) != item["sha256"]:
                    raise SystemExit(f"Unmanaged file {dest}")
                outputs[dest] = result
        if key.endswith(".dim"):
            with Image.open(src) as image:
                if any(lo != hi for lo, hi in image.getextrema()):
                    raise ValueError(f"Nonuniform dim requires texture: {rel}")
                item["rgba"] = bytes(image.getpixel((0, 0))).hex()
        items.append(item)
        w, h = item["pixel_size"]
        comparison = f'{item["q82_bytes"]} B · {item["q82_psnr"]}→{item["psnr"]} dB' if bg else "RGBA 일치"
        rows.append(f'|{key}|{rel}|{uri}|{target}|{status}|{w}×{h} {"RGB" if bg else "RGBA" if item["alpha_out"] else "RGBA→RGB"}|{size}|'
                    f'{item["bytes_in"]}→{item["bytes_out"]}|{setting}|{comparison}|{item["commit"]}|'
                    f'{source_hash}|{item["sha256"]}|')
    for dest, result in outputs.items():
        save(dest, result)
    converted = len(outputs)
    items.append(old["lobby.hero"])
    data = dict(catalog_version="4-G.1", assets=items)
    save(CATALOG, (json.dumps(data, indent=2) + "\n").encode())
    header = TABLE.read_text(encoding="utf-8").split("<!-- slots -->")[0].rstrip()
    table = """

<!-- slots -->
|ID|Design 경로|WebP|장면/노드|용도|입출력 px|표시 기준|PNG→WebP B|설정|q82 B · PSNR 82→90 또는 UI 검증|변환 커밋|원본 SHA256|출력 SHA256|
|---|---|---|---|---|---|---|---|---|---|---|---|---|
"""
    save(TABLE, (header + table + "\n".join(rows) + "\n").encode())
    print(f"Converted {converted}, unchanged {len(rows)-converted}")
    for part in ("Intro", "Lobby", "IdCard", "Locker", "Briefing", "Pantry", "Ranking", "GrowthTree", ""):
        batch = [a for a in items if a.get("source", "").startswith(part) and a["local_path"]]
        print(part or "all", len(batch), *(sum(a.get(k, 0) for a in batch)
                                          for k in ["bytes_in", "bytes_out", "q82_bytes"]))


if __name__ == "__main__":
    build()
