import { reject } from "./db";

/**
 * 근무 판정에 쓰는 버전별 규칙.
 * 배포된 버전의 값은 수정하지 않는다. 수치가 바뀌면 새 버전을 추가하고 db.ts의 RULE을 옮긴다.
 * 진행 중인 근무는 shifts.rule_version에 저장된 버전으로 끝까지 판정한다.
 */
export interface RuleSet {
  stamina: { sorting_base_u:number; sorting_item_u:number; outbound_u:number; mistake_u:number };
  outbound: { first_junction_ms:number; interval_choices_ms:number[]; align_first_switch:boolean };
  /**
   * 사람이 낼 수 없는 분류 속도의 하한. 앞선 놓기 뒤 손이 돌아오는 시간과 물건 하나를 지나는 시간이다.
   * 빠른 정상 플레이를 막지 않도록 낮게 잡는다. null이면 검사하지 않는다.
   */
  drop_timing: { return_ms:number; per_item_ms:number } | null;
  /** null이면 그 버전에서는 통합 근무를 시작할 수 없다. */
  integrated: { sorting:number; outbound:number; time_ms:number } | null;
  wage: { base_krw:number; first_goal_krw:number; goal_krw:number; overtime_krw:number; bundle_krw:number; streak_krw:number; golden_krw:number; penalty_krw:number };
}
const wage = { base_krw:1000, first_goal_krw:5000, goal_krw:20000, overtime_krw:1500, bundle_krw:1000, streak_krw:1000, golden_krw:3000, penalty_krw:2000 };
const RULE_SETS: Record<string, RuleSet> = {
  // Plan v2.8 시험값
  "trial-api-2026-12-22": {
    stamina: { sorting_base_u:2000, sorting_item_u:500, outbound_u:2500, mistake_u:5000 },
    outbound: { first_junction_ms:750, interval_choices_ms:[850,700,1050,600], align_first_switch:false },
    drop_timing: null,
    integrated: null,
    wage
  },
  // Plan v2.11 시험값 (p15 상자 간격, p45 체력, p46 급여)
  "trial-api-2026-12-24": {
    stamina: { sorting_base_u:2000, sorting_item_u:500, outbound_u:3500, mistake_u:5000 },
    outbound: { first_junction_ms:750, interval_choices_ms:[1350], align_first_switch:false },
    drop_timing: null,
    integrated: null,
    wage
  },
  // Plan v2.11 통합 근무 (p25·27·41·43: 분류 20개씩 2회 + 별도 출고 40개), 첫 송장에 맞춘 스위치 (p16·27)
  "trial-api-2026-12-24-2": {
    stamina: { sorting_base_u:2000, sorting_item_u:500, outbound_u:3500, mistake_u:5000 },
    outbound: { first_junction_ms:750, interval_choices_ms:[1350], align_first_switch:true },
    drop_timing: null,
    integrated: { sorting:40, outbound:40, time_ms:120_000 },
    wage
  },
  // 수치는 바로 앞 버전과 같고 분류 속도 하한만 추가 (L15)
  "trial-api-2026-12-24-3": {
    stamina: { sorting_base_u:2000, sorting_item_u:500, outbound_u:3500, mistake_u:5000 },
    outbound: { first_junction_ms:750, interval_choices_ms:[1350], align_first_switch:true },
    drop_timing: { return_ms:100, per_item_ms:30 },
    integrated: { sorting:40, outbound:40, time_ms:120_000 },
    wage
  }
};
export function rulesFor(version:string):RuleSet {
  if(!Object.hasOwn(RULE_SETS,version)) reject(409,"RULE_UNSUPPORTED","이 근무의 규칙 버전을 처리할 수 없습니다.");
  return RULE_SETS[version];
}
/** 무료 물: 성공한 순서대로 회복하며 하루 횟수는 배열 길이와 같다. Plan v2.11 p49. */
export const WATER_STEPS_U = [100_000, 40_000, 16_000];
