"""Exercise status changes, both rendered formats, and repeatable generation."""
from pathlib import Path
import json
import subprocess
import tempfile
import unittest
from datetime import date

from update_project_status import START, END, BOT_SUBJECT, collect, update, documented_routes, declared_routes, schedule_state, schedule_summary


class ProjectStatusTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.git("init", "-q", "-b", "main")
        self.git("config", "user.name", "QA")
        self.git("config", "user.email", "qa@example.invalid")
        self.write("Plan/index.html", '<section id="screen-1"></section>')
        self.write("Design/Intro/bg/a.png", "fixture")
        self.write("engine/assets/Intro/bg/a.webp", "fixture")
        self.write("engine/scenes/title.tscn", "fixture")
        self.write("api/docs/README.md", '### 조회 GET 1개\n| 화면 | API | 설명 |\n| #1 | `/bootstrap` | 조회 |\n'
                   '### 변경 POST 1개\n| 화면 | API | 설명 |\n| #1 | `/players/register` | 등록 |')
        self.write("api/src/index.ts", '''
if(request.method==="GET"&&path==="/v1/bootstrap") return bootstrap();
if(request.method==="GET"){switch(path){}}
if(env.TRIAL_MODE!=="true") reject();
switch(path){case "/v1/players/register": return register();}
''')
        self.write("api/migrations/0001.sql", "CREATE TABLE players(id INTEGER);")
        self.write("doc_for_ai/progress.json", json.dumps({
            "summary": "요약", "schedule": [{"name": "단계", "owner": "기획", "plan_start": None, "plan_end": None, "start": None, "end": None}],
            "areas": [{"name": "기획", "bars": [{"metric": "기획 화면 규칙 기재", "label": "화면"}, {"label": "목록", "items": [["끝", True], ["남음", False]]}]},
                      {"name": "서버", "bars": [{"metric": "API 계약 경로 감지", "label": "API"}]}]}, ensure_ascii=False))
        for name in ("README.md", "dashboard.html"):
            self.write(name, "manual before\n" + START + "\nplaceholder\n" + END + "\nmanual after\n")
        self.commit("initial")

    def git(self, *args):
        return subprocess.check_output(["git", "-C", str(self.root), *args], text=True)

    def write(self, name, content):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content, encoding="utf-8")

    def commit(self, message):
        self.git("add", ".")
        self.git("commit", "-q", "-m", message)

    def test_counts_and_both_outputs(self):
        snapshot = update(self.root)
        self.assertEqual([m.fraction for m in snapshot.metrics], ["1/12", "1/12", "1/1", "1/12", "0/4", "2/2"])
        for name in ("README.md", "dashboard.html"):
            content = (self.root / name).read_text()
            self.assertIn("1/12", content)
            self.assertIn("2/2", content)
            self.assertIn("남음", content)
            self.assertIn("단계", content)
            self.assertIn(snapshot.source.sha[:7], content)
            self.assertIn("manual before", content)
            self.assertTrue(content.endswith("manual after\n"))
        update(self.root, check=True)

    def test_role_push_changes_progress_and_bot_commit_is_stable(self):
        update(self.root)
        self.commit(BOT_SUBJECT)
        update(self.root, check=True)
        self.write("Design/Outbound/box.png", "fixture")
        self.write("engine/scenes/outbound.tscn", "fixture")
        self.commit("test: add design and engine sources")
        snapshot = update(self.root)
        self.assertEqual([m.fraction for m in snapshot.metrics][1:5], ["2/12", "1/2", "2/12", "1/4"])
        self.assertEqual(snapshot.roles[1][2].subject, "test: add design and engine sources")
        for name in ("README.md", "dashboard.html"):
            self.assertIn("test: add design and engine sources", (self.root / name).read_text())
        self.commit(BOT_SUBJECT)
        update(self.root, check=True)

    def test_untracked_and_removed_assets(self):
        self.write("Design/Outbound/untracked.png", "fixture")
        self.assertEqual(collect(self.root).metrics[1].fraction, "1/12")
        (self.root / "engine/assets/Intro/bg/a.webp").unlink()
        self.commit("remove imported asset")
        self.assertEqual(collect(self.root).metrics[2].fraction, "0/2")
        self.assertEqual(collect(self.root).metrics[1].fraction, "2/12")

    def test_route_detection_current_architecture(self):
        docs = '### GET\n| a | `/shifts/{id}/result` | c |\n### POST\n| b | `/shifts/{id}/finish` | d |'
        code = r'''
const shiftMatch=path.match(/^\/v1\/shifts\/id(?:\/(finish|result))?$/);
if(request.method==="GET"){
  if(shiftMatch&&shiftMatch[2]==="result") return getResult();
}
if(env.TRIAL_MODE!=="true") reject();
if(shiftMatch){switch(action){case "finish": return finish();}}
'''
        actual, reliable = declared_routes(code)
        self.assertTrue(reliable)
        self.assertEqual(documented_routes(docs), actual)
        self.assertFalse(declared_routes("router.get('/v1/new')")[1])

    def test_schedule_compares_plan_with_actual(self):
        def row(**dates):
            return {"start": None, "end": None, "plan_start": None, "plan_end": None, **dates}
        today = date(2026, 12, 27)
        cases = (
            (row(start="2026-12-20", end="2026-12-23"), "done", "✓ 완료"),
            (row(end="2026-12-23", plan_end="2026-12-23"), "done", "✓ 계획대로 완료"),
            (row(end="2026-12-25", plan_end="2026-12-23"), "late", "✓ 2일 늦게 완료"),
            (row(start="2026-12-20", plan_end="2026-12-24"), "late", "! 3일 지연"),
            (row(plan_start="2026-12-26", plan_end="2026-12-30"), "late", "! 시작 1일 지연"),
            (row(start="2026-12-26", plan_end="2026-12-27"), "doing", "▶ 진행 중"),
            (row(end="2026-12-23", plan_end="2026-12-28"), "done", "✓ 5일 빨리 완료"),
            (row(plan_note="엔진 완료 후"), "todo", "○ 대기"),
            (row(), "todo", "○ 시작 전"),
        )
        for dates, kind, label in cases:
            self.assertEqual(schedule_state(dates, today), (kind, label))
        self.assertIn("날짜는 아직인 단계가 1개", schedule_summary([row(), row(plan_note="엔진 완료 후")], today))
        self.assertIn("정해야 할 단계가 1개", schedule_summary([row(), row(plan_note="엔진 완료 후")], today))
        self.assertIn("2단계 중 1단계를 마쳤고, 1단계가 늦었습니다", schedule_summary([cases[1][0], cases[3][0]], today))


if __name__ == "__main__":
    unittest.main()
