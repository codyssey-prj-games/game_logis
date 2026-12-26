-- AdMob 보상형 광고: 서버 검증 시각과 지급 시각을 나누고 근무 결과 보너스를 추가한다.
ALTER TABLE ad_claims ADD COLUMN kind TEXT NOT NULL DEFAULT 'rest' CHECK(kind IN ('rest','shift_bonus'));
ALTER TABLE ad_claims ADD COLUMN shift_id TEXT REFERENCES shifts(shift_id);
ALTER TABLE ad_claims ADD COLUMN reward_krw INTEGER NOT NULL DEFAULT 0 CHECK(reward_krw>=0);
ALTER TABLE ad_claims ADD COLUMN verified_at TEXT;
ALTER TABLE ad_claims ADD COLUMN claimed_at TEXT;
UPDATE ad_claims SET verified_at=created_at,claimed_at=created_at WHERE status='verified';
CREATE INDEX ad_claims_owner_day ON ad_claims(player_id,kind,day_kst);
-- 근무 하나에 보너스는 한 번만 지급한다.
CREATE UNIQUE INDEX ad_claims_one_bonus ON ad_claims(shift_id) WHERE claimed_at IS NOT NULL AND shift_id IS NOT NULL;
