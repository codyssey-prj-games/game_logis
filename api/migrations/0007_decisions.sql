-- 2026-12-27 결정(doc_for_ai/DECISIONS.md): 새 규칙 버전, 간식 가격 5배, 미정 장비 28종의 가격·효과·해금 직급, 비상 급수.
INSERT INTO rule_versions VALUES ('trial-api-2026-12-27','trial','{"initial_health_u":750000,"initial_balance_krw":1200,"first_target":20,"first_duration_ms":30000,"second_target":15,"second_duration_ms":30000,"integrated_enabled":true,"outbound_routes":["dock_01","dock_02"],"initial_gear":["G00"],"promotion_thresholds":[0,25,100,300,900,2500],"top_challenge":{"delivered":110,"max_misses":5},"plan_version":"2.11","outbound_interval_ms":1350,"outbound_min_gap_ms":500,"rush_every":10,"rush_gaps_ms":[720,720,720,1850],"outbound_cost_u":3500,"water_steps_u":[100000,40000,16000],"integrated_sorting":40,"integrated_outbound":40,"integrated_duration_ms":120000,"integrated_golden":3,"level_boards":[[5,5,5,5],[8,4,4,4],[9,4,4,3],[10,4,3,3],[10,4,3,3],[12,3,3,2]],"drop_return_ms":100,"drop_per_item_ms":30,"suspect_first40_ms":10000}','2026-12-27T00:00:00Z');
INSERT INTO gear_catalog(rule_version,gear_id,category,name,price_krw,effect_type,effect_value,asset_id,enabled,unlock_level)
SELECT 'trial-api-2026-12-27',gear_id,category,name,price_krw,effect_type,effect_value,asset_id,enabled,unlock_level
FROM gear_catalog WHERE rule_version='trial-api-2026-12-24-3';
WITH decided(id,price,effect,level) AS (VALUES
  ('F00',30000,3000,4),
  ('F06',13000,2000,3),
  ('F07',67000,4000,4),
  ('F08',135000,5000,5),
  ('F09',239000,6000,NULL),
  ('G06',4000,2,NULL),
  ('G07',179000,11,NULL),
  ('H00',7000,1000,2),
  ('H06',30000,3000,3),
  ('H07',135000,5000,5),
  ('H08',490000,8000,6),
  ('H09',230000,6000,NULL),
  ('S00',15000,3,NULL),
  ('S06',55000,7,3),
  ('S07',285000,13,NULL),
  ('T00',19000,1,2),
  ('T06',20000,1,2),
  ('T07',72000,2,4),
  ('T08',70000,2,4),
  ('T09',88000,2,NULL),
  ('T10',399000,4,NULL),
  ('T11',25000,1,NULL),
  ('T12',195000,3,NULL),
  ('T14',175000,3,4),
  ('T15',199000,3,NULL),
  ('T16',650000,5,5),
  ('T17',370000,4,5),
  ('T18',890000,6,NULL)
)
UPDATE gear_catalog SET price_krw=decided.price,effect_value=decided.effect,unlock_level=decided.level,enabled=1
FROM decided WHERE rule_version='trial-api-2026-12-27' AND gear_id=decided.id;
INSERT INTO snack_catalog(rule_version,product_id,name,category,price_krw,recovery_hp_u,water,alcohol,asset_id,enabled)
SELECT 'trial-api-2026-12-27',product_id,name,category,price_krw*5,recovery_hp_u,water,alcohol,asset_id,enabled
FROM snack_catalog WHERE rule_version='trial-api-2026-12-24-3';
CREATE TABLE emergency_water (
  player_id TEXT NOT NULL REFERENCES players(player_id),
  day_kst TEXT NOT NULL,
  used_at TEXT NOT NULL,
  PRIMARY KEY(player_id,day_kst)
);
-- Google 계정 하나는 게임 계정 하나에만, 게임 계정 하나는 제공자마다 하나씩만 연결한다.
CREATE UNIQUE INDEX identities_one_per_provider ON identities(player_id,provider);
UPDATE app_config SET value_json='"trial-api-2026-12-27"',revision=revision+1 WHERE key='active_rule_version';
UPDATE app_config SET value_json='"4-G.3"',revision=revision+1 WHERE key='catalog_version';
