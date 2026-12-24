-- Plan v2.11 시험값. 기존 버전의 행은 진행 중인 근무와 과거 결과를 위해 유지한다.
INSERT INTO rule_versions VALUES ('trial-api-2026-12-24','trial','{"initial_health_u":750000,"initial_balance_krw":1200,"first_target":20,"first_duration_ms":30000,"second_target":20,"second_duration_ms":30000,"integrated_enabled":false,"outbound_routes":["dock_01","dock_02"],"initial_gear":["G00"],"promotion_thresholds":[0,25,100,250,500,1000],"plan_version":"2.11","outbound_interval_ms":1350,"outbound_cost_u":3500,"water_steps_u":[100000,40000,16000]}','2026-12-24T00:00:00Z');
INSERT INTO gear_catalog(rule_version,gear_id,category,name,price_krw,effect_type,effect_value,asset_id,enabled,unlock_level)
SELECT 'trial-api-2026-12-24',gear_id,category,name,price_krw,effect_type,effect_value,asset_id,enabled,unlock_level
FROM gear_catalog WHERE rule_version='trial-api-2026-12-22';
-- 물(snack-1)의 회복량은 하루 순서에 따라 달라 서버 규칙(src/rules.ts)에서 계산한다.
INSERT INTO snack_catalog(rule_version,product_id,name,category,price_krw,recovery_hp_u,water,alcohol,asset_id,enabled)
SELECT 'trial-api-2026-12-24',product_id,name,category,price_krw,
  CASE product_id
    WHEN 'snack-2' THEN 50000
    WHEN 'snack-3' THEN 170000
    WHEN 'snack-4' THEN 130000
    WHEN 'snack-5' THEN 210000
    WHEN 'snack-6' THEN 240000
    WHEN 'snack-7' THEN 340000
    WHEN 'snack-8' THEN 170000
    WHEN 'snack-9' THEN 290000
    WHEN 'snack-10' THEN 340000
    WHEN 'snack-11' THEN 450000
    WHEN 'snack-12' THEN 450000
    WHEN 'snack-13' THEN 170000
    WHEN 'snack-14' THEN 240000
    WHEN 'snack-15' THEN 390000
    WHEN 'snack-16' THEN 70000
    WHEN 'snack-17' THEN 480000
    WHEN 'snack-18' THEN 210000
    WHEN 'snack-19' THEN 390000
    WHEN 'snack-20' THEN 110000
    ELSE 0 END,
  water,alcohol,asset_id,enabled
FROM snack_catalog WHERE rule_version='trial-api-2026-12-22';
CREATE TABLE water_daily_usage (
  player_id TEXT NOT NULL REFERENCES players(player_id),
  day_kst TEXT NOT NULL,
  used_count INTEGER NOT NULL CHECK(used_count BETWEEN 0 AND 3),
  PRIMARY KEY(player_id,day_kst)
);
UPDATE app_config SET value_json='"trial-api-2026-12-24"',revision=revision+1 WHERE key='active_rule_version';
UPDATE app_config SET value_json='"4-G.2"',revision=revision+1 WHERE key='catalog_version';
