export type SQLValue = string | number | null;
export interface Result<T = Record<string, unknown>> {
  success: boolean;
  results: T[];
  meta?: { changes?: number; rows_read?: number; rows_written?: number };
}
export interface Statement {
  bind(...values: SQLValue[]): Statement;
  first<T = Record<string, unknown>>(): Promise<T | null>;
  all<T = Record<string, unknown>>(): Promise<Result<T>>;
  run(): Promise<Result>;
}
export interface Database {
  prepare(query: string): Statement;
  batch<T = Record<string, unknown>>(statements: Statement[]): Promise<Result<T>[]>;
}
export interface Env {
  DB: Database;
  TRIAL_MODE?: string;
  TEST_ADS?: string;
  TRIAL_INVITE?: string;
  /** AdMob 광고 단위의 숫자 ID. Android와 iOS를 쉼표로 나눈다. 비어 있으면 그 광고를 잠근다. */
  ADMOB_REST_UNITS?: string;
  ADMOB_BONUS_UNITS?: string;
  /** 로컬 시험에서만 쓰는 공개키 주소. */
  ADMOB_KEYS_URL?: string;
  /** Google 로그인 웹 클라이언트 ID. 비어 있으면 계정 연결을 잠근다. */
  GOOGLE_CLIENT_ID?: string;
  /** 로컬 시험에서만 쓰는 공개키 주소. */
  GOOGLE_KEYS_URL?: string;
  LOGIS_D1_METRICS?: string;
  ALLOWED_ORIGINS?: string;
}

// 신규 근무와 카탈로그에 적용하는 현재 버전. 진행 중인 근무는 rules.ts의 rulesFor(shift.rule_version)를 쓴다.
export const RULE = "trial-api-2026-12-27";
export const RANKS = ["물류 인턴 아조씨", "일당 털린 전설", "돋보기 낀 독사", "C구역 노련한 아조씨", "양띠 물류 고인물", "물류왕"];
export const THRESHOLDS = [0, 25, 100, 300, 900, 2500];
export const MAX_HP = 1_000_000;
export const WATER_HP = 300_000;

export class ApiError extends Error {
  constructor(public status: number, public code: string, message: string, public retryable = false) {
    super(message);
  }
}
export function reject(status: number, code: string, message: string, retryable = false): never {
  throw new ApiError(status, code, message, retryable);
}
export const stmt = (db: Database, sql: string, ...values: SQLValue[]) => db.prepare(sql).bind(...values);
export const first = <T>(db: Database, sql: string, ...values: SQLValue[]) => stmt(db, sql, ...values).first<T>();
export const all = async <T>(db: Database, sql: string, ...values: SQLValue[]) => (await stmt(db, sql, ...values).all<T>()).results;
export const now = () => new Date().toISOString();

export async function hash(value: string): Promise<string> {
  const data = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value));
  return Array.from(new Uint8Array(data), b => b.toString(16).padStart(2, "0")).join("");
}
export function stable(value: unknown): string {
  if (Array.isArray(value)) return "[" + value.map(stable).join(",") + "]";
  if (value !== null && typeof value === "object") {
    const obj = value as Record<string, unknown>;
    return "{" + Object.keys(obj).sort().map(k => JSON.stringify(k) + ":" + stable(obj[k])).join(",") + "}";
  }
  return JSON.stringify(value);
}
export function object(value: unknown): Record<string, unknown> {
  if (!value || typeof value !== "object" || Array.isArray(value)) reject(422, "INVALID_REQUEST", "객체가 필요합니다.");
  return value as Record<string, unknown>;
}
export function str(value: unknown, field: string, max = 128): string {
  if (typeof value !== "string" || !value.length || value.length > max) reject(422, "INVALID_REQUEST", field + " 값이 잘못되었습니다.");
  return value;
}
export function integer(value: unknown, field: string, min = 0, max = Number.MAX_SAFE_INTEGER): number {
  if (typeof value !== "number" || !Number.isSafeInteger(value) || value < min || value > max) reject(422, "INVALID_REQUEST", field + " 범위를 확인해 주세요.");
  return value;
}
export function idempotency(request: Request): string {
  const key = request.headers.get("Idempotency-Key") ?? "";
  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(key)) reject(400, "INVALID_KEY", "UUID Idempotency-Key가 필요합니다.");
  return key.toLowerCase();
}

export interface Player {
  employee_seq: number;
  player_id: string;
  employee_no: string | null;
  nickname: string | null;
  nickname_norm: string | null;
  level: number;
  health_u: number;
  balance_krw: number;
  photo_id: string;
  cumulative_delivered: number;
  completed_shifts: number;
  alcohol_pending: number;
  revision: number;
  owned_ids: string[];
  equipped_ids: string[];
}
type PlayerRow = Omit<Player, "owned_ids" | "equipped_ids"> & { owned: string; equipped: string };
const playerColumns = "p.*, (SELECT json_group_array(gear_id) FROM player_gear WHERE player_id=p.player_id) AS owned, (SELECT json_group_array(gear_id) FROM equipped_gear WHERE player_id=p.player_id) AS equipped";
function parsePlayer(row: PlayerRow): Player {
  const { owned, equipped, ...fields } = row;
  return { ...fields, owned_ids: JSON.parse(owned), equipped_ids: JSON.parse(equipped) };
}
export async function playerById(db: Database, id: string): Promise<Player> {
  const row = await first<PlayerRow>(db, "SELECT " + playerColumns + " FROM players p WHERE p.player_id=?", id);
  if (!row) reject(401, "AUTH_REQUIRED", "계정을 확인할 수 없습니다.");
  return parsePlayer(row);
}
export async function authenticate(db: Database, request: Request, optional = false): Promise<Player | null> {
  const header = request.headers.get("Authorization");
  if (!header && optional) return null;
  const token = header?.match(/^Bearer ([a-f0-9]{64})$/i)?.[1];
  if (!token) reject(401, "AUTH_REQUIRED", "로그인 토큰이 필요합니다.");
  const row = await first<PlayerRow>(db,
    "SELECT " + playerColumns + " FROM sessions s JOIN players p ON p.player_id=s.player_id WHERE s.token_hash=? AND s.revoked_at IS NULL AND s.expires_at>?",
    await hash(token), now());
  if (!row) reject(401, "AUTH_REQUIRED", "세션이 만료되었습니다.");
  return parsePlayer(row);
}
export function snapshot(player: Player) {
  return {
    id: player.player_id,
    employee_no: player.employee_no,
    registered: player.nickname !== null,
    name: player.nickname,
    level: player.level,
    rank: RANKS[player.level - 1],
    health_u: player.health_u,
    balance_krw: player.balance_krw,
    photo_id: player.photo_id,
    avatar_asset_id: player.photo_id === "1A" ? "profile.lv1" : "profile." + player.photo_id,
    equipped_ids: player.equipped_ids,
    owned_ids: player.owned_ids,
    cumulative_delivered: player.cumulative_delivered,
    completed_shifts: player.completed_shifts,
    alcohol_pending: Boolean(player.alcohol_pending),
    revision: player.revision
  };
}
export interface Operation {
  key: string;
  type: string;
  request_hash: string;
  status: string;
  result_json: string;
}
export const operation = (db: Database, id: string, key: string) =>
  first<Operation>(db, "SELECT key,type,request_hash,status,result_json FROM operations WHERE player_id=? AND key=?", id, key);

export interface Change {
  db: Database;
  player: Player;
  key: string;
  path: string;
  body: Record<string, unknown>;
  requestHash: string;
  time: string;
  measure: boolean;
}
export async function beginChange(db: Database, player: Player, request: Request, path: string, body: Record<string, unknown>, measure = false): Promise<Change> {
  return { db, player, key: idempotency(request), path, body, requestHash: await hash(path + "\n" + stable(body)), time: now(), measure };
}
export async function previous(change: Change): Promise<Record<string, unknown> | null> {
  const old = await operation(change.db, change.player.player_id, change.key);
  if (!old) return null;
  if (old.request_hash !== change.requestHash || old.type !== change.path) reject(409, "KEY_CONFLICT", "기존 요청 키의 내용이 다릅니다.");
  return JSON.parse(old.result_json);
}
export function checkRevision(change: Change, required = true) {
  if (change.body.revision === undefined && !required) return;
  if (integer(change.body.revision, "revision") !== change.player.revision) reject(409, "REVISION_CONFLICT", "사용자 상태를 다시 조회해 주세요.", true);
}
export function requireRegistered(player: Player) {
  if (player.nickname === null) reject(409, "REGISTRATION_REQUIRED", "이름을 등록해 주세요.");
}
export const nextPlayer = (p: Player, patch: Partial<Player> = {}): Player => ({ ...p, ...patch, revision: p.revision + 1 });
export async function commit(change: Change, next: Player, extra: Record<string, unknown>, writes: Statement[] = []) {
  const { db, player: old, key, path, requestHash, time } = change;
  const data = { ...extra, player: snapshot(next) };
  const receipt = stmt(db, "INSERT INTO operations(player_id,key,type,request_hash,expected_revision,status,result_json,created_at,completed_at) VALUES(?,?,?,?,?,'succeeded',?,?,?)", old.player_id, key, path, requestHash, old.revision, JSON.stringify(data), time, time);
  const update = stmt(db, "UPDATE players SET employee_no=?,nickname=?,nickname_norm=?,level=?,health_u=?,balance_krw=?,photo_id=?,cumulative_delivered=?,completed_shifts=?,alcohol_pending=?,revision=? WHERE player_id=? AND revision=?",
    next.employee_no, next.nickname, next.nickname_norm, next.level, next.health_u, next.balance_krw, next.photo_id, next.cumulative_delivered, next.completed_shifts, next.alcohol_pending, next.revision, old.player_id, old.revision);
  try {
    const result = await db.batch([receipt, update, ...writes]);
    if (!result.every(r => r.success)) reject(503, "TEMPORARY_UNAVAILABLE", "저장 결과를 다시 확인해 주세요.", true);
    if (change.measure) {
      const kind = path.replace(/\/shifts\/[^/]+\//, "/shifts/{id}/");
      console.log("D1_METRICS", JSON.stringify({ path: kind, rows_read: result.reduce((n,r)=>n+(r.meta?.rows_read??0),0), rows_written: result.reduce((n,r)=>n+(r.meta?.rows_written??0),0), statements: result.length }));
    }
    return data;
  } catch (error) {
    // On a lost response or a conflicting INSERT, a committed receipt is authoritative.
    const existed = await previous(change);
    if (existed) return existed;
    if (String(error).includes("nickname_norm")) reject(422, "DUPLICATE_NAME", "이미 사용 중인 이름입니다.");
    if (String(error).includes("identities.")) reject(409, "ACCOUNT_ALREADY_LINKED", "이미 연결된 계정입니다.");
    if (String(error).includes("REVISION_CONFLICT")) reject(409, "REVISION_CONFLICT", "사용자 상태를 다시 조회해 주세요.", true);
    if (String(error).includes("shifts.player_id")) reject(409, "SHIFT_LOCKED", "진행 중인 근무를 확인해 주세요.");
    throw error;
  }
}
export function wallet(change: Change, next: Player, type: string, delta: number): Statement {
  return stmt(change.db, "INSERT INTO wallet_ledger VALUES(?,?,?,?,?,?,?)",
    crypto.randomUUID(), next.player_id, change.key, type, delta, next.balance_krw, change.time);
}
export function health(change: Change, next: Player, type: string): Statement {
  return stmt(change.db, "INSERT INTO health_ledger VALUES(?,?,?,?,?,?,?,?)",
    crypto.randomUUID(), next.player_id, type, change.key, change.player.health_u, next.health_u - change.player.health_u, next.health_u, change.time);
}
export function kstDay(date = new Date()): string {
  return new Date(date.getTime() + 9 * 3600000).toISOString().slice(0, 10);
}
export function kstWeek(date = new Date()): string {
  const shifted = new Date(date.getTime() + 9 * 3600000);
  shifted.setUTCDate(shifted.getUTCDate() - (shifted.getUTCDay() + 6) % 7);
  return shifted.toISOString().slice(0, 10);
}
/** 시작한 지 24시간이 지난 근무와 5분 안에 시작하지 않은 준비는 열려 있지 않은 것으로 본다. */
export const SHIFT_TTL_MS = 24 * 3600000, PREPARED_TTL_MS = 300000;
export const ago = (ms: number) => new Date(Date.now() - ms).toISOString();
export function resetAt(day: string): string {
  return new Date(Date.parse(day + "T15:00:00Z")).toISOString();
}
