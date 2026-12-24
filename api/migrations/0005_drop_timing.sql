-- 분류 속도 하한을 추가한 규칙 버전. 카탈로그 수치는 trial-api-2026-12-24-2와 같다.
INSERT INTO rule_versions VALUES ('trial-api-2026-12-24-3','trial','{"initial_health_u":750000,"initial_balance_krw":1200,"first_target":20,"first_duration_ms":30000,"second_target":20,"second_duration_ms":30000,"integrated_enabled":true,"outbound_routes":["dock_01","dock_02"],"initial_gear":["G00"],"promotion_thresholds":[0,25,100,250,500,1000],"plan_version":"2.11","outbound_interval_ms":1350,"outbound_cost_u":3500,"water_steps_u":[100000,40000,16000],"integrated_sorting":40,"integrated_outbound":40,"integrated_duration_ms":120000,"drop_return_ms":100,"drop_per_item_ms":30}','2026-12-24T13:00:00Z');
INSERT INTO gear_catalog(rule_version,gear_id,category,name,price_krw,effect_type,effect_value,asset_id,enabled,unlock_level)
SELECT 'trial-api-2026-12-24-3',gear_id,category,name,price_krw,effect_type,effect_value,asset_id,enabled,unlock_level
FROM gear_catalog WHERE rule_version='trial-api-2026-12-24-2';
INSERT INTO snack_catalog(rule_version,product_id,name,category,price_krw,recovery_hp_u,water,alcohol,asset_id,enabled)
SELECT 'trial-api-2026-12-24-3',product_id,name,category,price_krw,recovery_hp_u,water,alcohol,asset_id,enabled
FROM snack_catalog WHERE rule_version='trial-api-2026-12-24-2';
UPDATE app_config SET value_json='"trial-api-2026-12-24-3"',revision=revision+1 WHERE key='active_rule_version';
