"""后端回归测试：路径边界、编辑截断、Git diff、备份往返与 Key 轮换。"""
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

TMP = Path(tempfile.mkdtemp(prefix="aicode-test-"))
os.environ["AICODE_DATA"] = str(TMP / "data")

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "server"))

import backup  # noqa: E402
import checkpoints  # noqa: E402
import fsops  # noqa: E402
import gitops  # noqa: E402
import providers  # noqa: E402
import store  # noqa: E402
import tools  # noqa: E402


def tearDownModule():
    shutil.rmtree(TMP, ignore_errors=True)


class FsopsTests(unittest.TestCase):
    def setUp(self):
        self.ws = TMP / "ws"
        self.ws.mkdir(exist_ok=True)

    def test_resolve_rejects_escape(self):
        with self.assertRaises(fsops.FsError):
            fsops.resolve(str(self.ws), "../outside.txt")

    def test_edit_file_refuses_truncated_file(self):
        big = self.ws / "big.txt"
        big.write_text("a" * 2_100_000, "utf-8")
        ctx = tools.ToolContext(str(self.ws), {"id": "s-edit"}, "cp-edit",
                                lambda ev: None, None, None)
        out = tools.execute(ctx, "edit_file", {"path": "big.txt", "old_string": "a", "new_string": "b"})
        self.assertTrue(out.startswith("错误"), out)
        self.assertEqual(big.stat().st_size, 2_100_000)


class GitTests(unittest.TestCase):
    def test_show_commit_diff(self):
        repo = TMP / "repo"
        repo.mkdir(exist_ok=True)
        readme = repo / "a.txt"
        readme.write_text("hello\n", "utf-8")
        self.assertEqual(gitops.run_git(str(repo), ["init"])["code"], 0)
        gitops.run_git(str(repo), ["add", "-A"])
        ident = {"name": "t", "email": "t@example.com"}
        self.assertEqual(gitops.run_git(str(repo), ["commit", "-m", "init"], identity=ident)["code"], 0)
        head = gitops.run_git(str(repo), ["rev-parse", "HEAD"])["out"].strip()
        r = gitops.diff(str(repo), commit=head)
        self.assertEqual(r["code"], 0, r["err"])
        self.assertIn("hello", r["diff"])


class BackupTests(unittest.TestCase):
    def test_roundtrip_restores_workspace(self):
        ws = TMP / "proj"
        ws.mkdir(exist_ok=True)
        (ws / "hello.txt").write_text("hi\n", "utf-8")
        session = store.new_session(title="backup", workspace=str(ws))
        cfg = {"workspace": str(ws), "providers": [], "mcpServers": {}}
        archive = TMP / "backup.tar.gz"
        backup.export_targz(cfg, archive)
        self.assertTrue(archive.is_file())

        restore = TMP / "restored"
        stats = backup.import_targz(archive, {"providers": [], "mcpServers": {}},
                                    workspace_root=restore)
        self.assertEqual(stats["sessions"], 1)
        self.assertGreaterEqual(stats["workspaceFiles"], 1)
        self.assertEqual((restore / "proj" / "hello.txt").read_text("utf-8"), "hi\n")
        self.assertEqual(Path(store.load_session(session["id"])["workspace"]).resolve(),
                         (restore / "proj").resolve())


class StoreTests(unittest.TestCase):
    def test_delete_session_removes_checkpoints(self):
        s = store.new_session(title="del")
        d = store.CHECKPOINTS / s["id"] / "cp1"
        d.mkdir(parents=True)
        store.delete_session(s["id"])
        self.assertFalse((store.SESSIONS / (s["id"] + ".json")).exists())
        self.assertFalse(d.exists())


class ProviderTests(unittest.TestCase):
    def test_round_robin_rotation(self):
        prov = {"id": "rot-test", "name": "T", "keys": ["k1", "k2"]}
        got = [providers.pick_key(prov, "round_robin") for _ in range(3)]
        self.assertEqual(got, ["k1", "k2", "k1"])


if __name__ == "__main__":
    unittest.main()
