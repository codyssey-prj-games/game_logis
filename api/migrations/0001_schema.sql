CREATE TABLE players (
  employee_seq INTEGER PRIMARY KEY AUTOINCREMENT,
  player_id TEXT NOT NULL UNIQUE,
  employee_no TEXT UNIQUE,
  nickname TEXT,
  nickname_norm TEXT UNIQUE,
  level INTEGER NOT NULL DEFAULT 1 CHECK(level BETWEEN 1 AND 6),
  health_u INTEGER NOT NULL CHECK(health_u BETWEEN 0 AND 1000000),
  balance_krw INTEGER NOT NULL CHECK(balance_krw >= 0),
  photo_id TEXT NOT NULL DEFAULT '1A',
  cumulative_delivered INTEGER NOT NULL DEFAULT 0 CHECK(cumulative_delivered >= 0),
  completed_shifts INTEGER NOT NULL DEFAULT 0 CHECK(completed_shifts >= 0),
  alcohol_pending INTEGER NOT NULL DEFAULT 0 CHECK(alcohol_pending IN (0,1)),
  revision INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL
);
CREATE TABLE identities (
  provider TEXT NOT NULL,
  subject_hash TEXT NOT NULL,
  player_id TEXT NOT NULL REFERENCES players(player_id),
  PRIMARY KEY(provider, subject_hash)
);
CREATE TABLE sessions (
  session_id TEXT PRIMARY KEY,
  token_hash TEXT NOT NULL UNIQUE,
  player_id TEXT NOT NULL REFERENCES players(player_id),
  expires_at TEXT NOT NULL,
  revoked_at TEXT
);
CREATE TABLE rule_versions (
  rule_version TEXT PRIMARY KEY,
  status TEXT NOT NULL CHECK(status IN ('trial','approved','retired')),
  config_json TEXT NOT NULL,
  published_at TEXT NOT NULL
);
CREATE TABLE gear_catalog (
  rule_version TEXT NOT NULL REFERENCES rule_versions(rule_version),
  gear_id TEXT NOT NULL,
  category TEXT NOT NULL,
  name TEXT NOT NULL,
  price_krw INTEGER CHECK(price_krw >= 0),
  effect_type TEXT NOT NULL,
  effect_value INTEGER CHECK(effect_value >= 0),
  asset_id TEXT NOT NULL,
  enabled INTEGER NOT NULL CHECK(enabled IN (0,1)),
  unlock_level INTEGER,
  PRIMARY KEY(rule_version, gear_id)
);
CREATE TABLE snack_catalog (
  rule_version TEXT NOT NULL REFERENCES rule_versions(rule_version),
  product_id TEXT NOT NULL,
  name TEXT NOT NULL,
  category TEXT NOT NULL,
  price_krw INTEGER NOT NULL CHECK(price_krw >= 0),
  recovery_hp_u INTEGER NOT NULL CHECK(recovery_hp_u >= 0),
  water INTEGER NOT NULL CHECK(water IN (0,1)),
  alcohol INTEGER NOT NULL CHECK(alcohol IN (0,1)),
  asset_id TEXT NOT NULL,
  enabled INTEGER NOT NULL CHECK(enabled IN (0,1)),
  PRIMARY KEY(rule_version, product_id)
);
CREATE TABLE photo_catalog (
  photo_id TEXT PRIMARY KEY,
  required_level INTEGER NOT NULL CHECK(required_level BETWEEN 1 AND 6),
  asset_id TEXT NOT NULL,
  enabled INTEGER NOT NULL DEFAULT 1 CHECK(enabled IN (0,1))
);
CREATE TABLE player_gear (
  player_id TEXT NOT NULL REFERENCES players(player_id),
  gear_id TEXT NOT NULL,
  acquired_source TEXT NOT NULL,
  acquired_at TEXT NOT NULL,
  acquisition_operation_id TEXT,
  PRIMARY KEY(player_id, gear_id)
);
CREATE TABLE equipped_gear (
  player_id TEXT NOT NULL,
  gear_id TEXT NOT NULL,
  equipped_at TEXT NOT NULL,
  PRIMARY KEY(player_id, gear_id),
  FOREIGN KEY(player_id, gear_id) REFERENCES player_gear(player_id, gear_id)
);
CREATE TABLE operations (
  player_id TEXT NOT NULL REFERENCES players(player_id),
  key TEXT NOT NULL,
  type TEXT NOT NULL,
  request_hash TEXT NOT NULL,
  expected_revision INTEGER NOT NULL,
  status TEXT NOT NULL CHECK(status IN ('succeeded','pending','failed')),
  result_json TEXT NOT NULL,
  created_at TEXT NOT NULL,
  completed_at TEXT,
  PRIMARY KEY(player_id,key)
);
-- Every state-changing request first inserts a receipt in the same D1 batch.
-- A stale pre-read must abort the entire batch, including the receipt.
CREATE TRIGGER operations_revision_guard BEFORE INSERT ON operations
WHEN (SELECT revision FROM players WHERE player_id=NEW.player_id) IS NOT NEW.expected_revision
BEGIN
  SELECT RAISE(ABORT,'REVISION_CONFLICT');
END;
CREATE TABLE wallet_ledger (
  entry_id TEXT PRIMARY KEY,
  player_id TEXT NOT NULL REFERENCES players(player_id),
  source_operation_id TEXT NOT NULL,
  source_type TEXT NOT NULL,
  delta_krw INTEGER NOT NULL,
  balance_after_krw INTEGER NOT NULL CHECK(balance_after_krw >= 0),
  created_at TEXT NOT NULL,
  UNIQUE(player_id,source_operation_id,source_type)
);
CREATE TABLE health_ledger (
  entry_id TEXT PRIMARY KEY,
  player_id TEXT NOT NULL REFERENCES players(player_id),
  source_type TEXT NOT NULL,
  source_id TEXT NOT NULL,
  before_u INTEGER NOT NULL,
  delta_u INTEGER NOT NULL,
  after_u INTEGER NOT NULL CHECK(after_u BETWEEN 0 AND 1000000),
  created_at TEXT NOT NULL,
  UNIQUE(player_id,source_type,source_id)
);
CREATE TABLE gear_purchases (
  purchase_id TEXT PRIMARY KEY,
  player_id TEXT NOT NULL REFERENCES players(player_id),
  gear_id TEXT NOT NULL,
  operation_id TEXT NOT NULL,
  price_krw INTEGER NOT NULL,
  purchased_at TEXT NOT NULL,
  refunded_at TEXT,
  UNIQUE(player_id,operation_id)
);
CREATE TABLE ad_claims (
  claim_id TEXT PRIMARY KEY,
  provider_event_id TEXT UNIQUE,
  player_id TEXT NOT NULL REFERENCES players(player_id),
  selected_gain_u INTEGER NOT NULL,
  status TEXT NOT NULL CHECK(status IN ('pending','verified','failed')),
  created_at TEXT NOT NULL,
  day_kst TEXT NOT NULL
);
CREATE TABLE ad_daily_usage (
  player_id TEXT NOT NULL REFERENCES players(player_id),
  day_kst TEXT NOT NULL,
  used_count INTEGER NOT NULL CHECK(used_count BETWEEN 0 AND 5),
  PRIMARY KEY(player_id,day_kst)
);
CREATE TABLE shifts (
  shift_id TEXT PRIMARY KEY,
  player_id TEXT NOT NULL REFERENCES players(player_id),
  mode TEXT NOT NULL,
  status TEXT NOT NULL CHECK(status IN ('prepared','active','settling','giving_up','cancelled','abandoned','settled')),
  rule_version TEXT NOT NULL REFERENCES rule_versions(rule_version),
  config_json TEXT NOT NULL,
  seed INTEGER NOT NULL,
  initial_hp_u INTEGER NOT NULL,
  alcohol_active INTEGER NOT NULL CHECK(alcohol_active IN (0,1)),
  prepared_at TEXT NOT NULL,
  started_at TEXT,
  ended_at TEXT,
  terminal_reason TEXT,
  accepted_seq INTEGER NOT NULL DEFAULT 0,
  checkpoint_json TEXT NOT NULL,
  checkpoint_revision INTEGER NOT NULL DEFAULT 0,
  last_ack_at TEXT
);
CREATE UNIQUE INDEX shifts_one_open ON shifts(player_id)
WHERE status IN ('prepared','active','settling','giving_up');
CREATE INDEX shifts_owner_time ON shifts(player_id,prepared_at);
-- One row per checked batch; seq is the batch's inclusive final sequence.
CREATE TABLE shift_events (
  shift_id TEXT NOT NULL REFERENCES shifts(shift_id),
  from_seq INTEGER NOT NULL,
  seq INTEGER NOT NULL,
  event_hash TEXT NOT NULL,
  type TEXT NOT NULL,
  elapsed_ms INTEGER NOT NULL,
  payload_json TEXT NOT NULL,
  created_at TEXT NOT NULL,
  PRIMARY KEY(shift_id,seq),
  CHECK(seq > from_seq)
);
CREATE TABLE shift_credits (
  shift_id TEXT NOT NULL REFERENCES shifts(shift_id),
  credit_id TEXT NOT NULL,
  stage TEXT NOT NULL,
  item_id TEXT NOT NULL,
  credited_at_seq INTEGER NOT NULL,
  credit_kind TEXT NOT NULL,
  PRIMARY KEY(shift_id,credit_id)
);
CREATE TABLE shift_results (
  result_id TEXT PRIMARY KEY,
  shift_id TEXT NOT NULL UNIQUE REFERENCES shifts(shift_id),
  player_id TEXT NOT NULL REFERENCES players(player_id),
  ended_at TEXT NOT NULL,
  rule_version TEXT NOT NULL,
  reason TEXT NOT NULL,
  goal_reached INTEGER NOT NULL,
  delivered INTEGER NOT NULL,
  sorting_count INTEGER NOT NULL,
  outbound_count INTEGER NOT NULL,
  base_count INTEGER NOT NULL,
  overtime_count INTEGER NOT NULL,
  misses INTEGER NOT NULL,
  max_bundle INTEGER NOT NULL,
  golden_count INTEGER NOT NULL,
  bundle_bonus_count INTEGER NOT NULL,
  streak_awards INTEGER NOT NULL,
  first40_ms INTEGER,
  first40_hp_u INTEGER,
  first40_misses INTEGER,
  health_before_u INTEGER NOT NULL,
  health_after_u INTEGER NOT NULL,
  hp_used_u INTEGER NOT NULL,
  wage_detail_json TEXT NOT NULL,
  total_krw INTEGER NOT NULL,
  ranking_status TEXT NOT NULL,
  result_json TEXT NOT NULL
);
CREATE INDEX results_owner_time ON shift_results(player_id,ended_at DESC);
CREATE TABLE ranking_best (
  category TEXT NOT NULL,
  period TEXT NOT NULL,
  period_key TEXT NOT NULL,
  player_id TEXT NOT NULL REFERENCES players(player_id),
  source_result_id TEXT REFERENCES shift_results(result_id),
  metric_value INTEGER NOT NULL,
  sort_metric INTEGER NOT NULL,
  misses INTEGER NOT NULL,
  achieved_at TEXT NOT NULL,
  PRIMARY KEY(category,period,period_key,player_id)
);
CREATE INDEX ranking_order ON ranking_best(category,period,period_key,sort_metric,misses,achieved_at,player_id);
CREATE TABLE ranking_jobs (
  result_id TEXT PRIMARY KEY REFERENCES shift_results(result_id),
  status TEXT NOT NULL,
  attempts INTEGER NOT NULL DEFAULT 0,
  last_error TEXT,
  next_retry_at TEXT
);
CREATE TABLE growth_progress (
  player_id TEXT NOT NULL REFERENCES players(player_id),
  goal_id TEXT NOT NULL,
  progress_value INTEGER NOT NULL,
  achieved_at TEXT,
  PRIMARY KEY(player_id,goal_id)
);
CREATE TABLE app_config (
  key TEXT PRIMARY KEY,
  value_json TEXT NOT NULL,
  revision INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX gear_purchase_owner ON gear_purchases(player_id,gear_id,refunded_at);
