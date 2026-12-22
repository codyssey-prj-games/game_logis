"""Exercise status changes, both rendered formats, and repeatable generation."""
from pathlib import Path
import subprocess
import tempfile
import unittest

from update_project_status import START, END, BOT_SUBJECT, collect, update, documented_routes, declared_routes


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


if __name__ == "__main__":
    unittest.main()
