"""Offline release checks. No external processes, credentials or GitHub writes."""
import hashlib
import io
import json
import os
from pathlib import Path
import runpy
import shutil
import subprocess
import sys
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from unittest.mock import patch
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
HEAD = "a" * 40
BEFORE = "b" * 40
FIELDS = "publication/modio-fields.json"


class ReleaseTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        for name in ("scripts/github_release.py", "scripts/package.py", FIELDS,
                     "publication/github-release.md", "mod.json"):
            (self.root / name).parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / name, self.root / name)
        self.fields = json.loads((self.root / FIELDS).read_text(encoding="utf-8"))
        self.tag = "v" + self.fields["version"]
        self.dist = self.root / "dist"
        self.dist.mkdir()
        self.archive = self.dist / self.fields["primaryFile"]
        self.sums = self.dist / "SHA256SUMS.txt"
        with ZipFile(self.archive, "w") as archive:
            archive.write(self.root / "mod.json", self.fields["modId"] + "/mod.json")
        self.before = dict(self.fields)
        self.tag_sha = None
        self.releases = []
        self.calls = []
        self.corrupt = None
        self.fail_api = False
        self.draft_target = HEAD
        self.event = {"GITHUB_SHA": HEAD, "GITHUB_REF": "refs/heads/main",
                      "GITHUB_EVENT_NAME": "workflow_dispatch", "GITHUB_REPOSITORY": "MrNickert/ultimate-light-rail",
                      "GITHUB_OUTPUT": str(self.root / "output"), "GH_TOKEN": "fake-secret"}

    def remote(self, args, **kwargs):
        args = list(map(str, args))
        self.calls.append(args)
        self.assertNotIn("fake-secret", " ".join(args))
        status, response = 0, ""
        if args == ["git", "show", BEFORE + ":" + FIELDS]:
            response = json.dumps(self.before)
        elif args == ["git", "rev-parse", "HEAD"]:
            response = HEAD
        elif args == ["git", "rev-parse", "--verify", "--quiet", "refs/tags/" + self.tag + "^{commit}"]:
            status, response = (0, self.tag_sha) if self.tag_sha else (1, "")
        elif args[:2] == ["gh", "api"]:
            self.assertEqual(set(args[2:]), {"repos/{owner}/{repo}/releases", "--paginate", "--slurp"})
            if self.fail_api:
                raise subprocess.CalledProcessError(1, args)
            response = json.dumps([[], self.releases])
        elif args[:3] == ["gh", "release", "create"]:
            self.assertEqual(args[3], self.tag)
            self.assertIn("--draft", args)
            self.assertEqual(args[args.index("--target") + 1], HEAD)
            self.assertEqual(Path(args[args.index("--notes-file") + 1]).resolve(),
                             self.root / "publication/github-release.md")
            assets = [Path(arg).resolve() for arg in args if arg.endswith((".zip", ".txt"))]
            self.assertCountEqual(assets, [self.archive, self.sums])
            self.releases.append({"tag_name": self.tag, "draft": True, "target_commitish": self.draft_target,
                                  "assets": [{"name": p.name, "state": "uploaded", "size": p.stat().st_size}
                                             for p in assets]})
        elif args[:4] == ["gh", "release", "view", self.tag]:
            release = self.releases[-1]
            response = json.dumps({"tagName": release["tag_name"], "targetCommitish": release["target_commitish"],
                                   "isDraft": release["draft"], "assets": release["assets"]})
        elif args[:4] == ["gh", "release", "download", self.tag]:
            directory = Path(args[args.index("--dir") + 1])
            for file in (self.archive, self.sums):
                (directory / file.name).write_bytes(b"bad" if file == self.corrupt else file.read_bytes())
        elif args[:4] == ["gh", "release", "edit", self.tag]:
            self.assertIn("--draft=false", args)
            self.assertIn("--latest", args)
            self.releases[-1]["draft"] = False
            self.tag_sha = HEAD
        else:
            self.fail(f"Unexpected command: {args}")
        if status and kwargs.get("check"):
            raise subprocess.CalledProcessError(status, args)
        return subprocess.CompletedProcess(args, status, response, "")

    def cli(self, *args, ok=True):
        script = str(self.root / "scripts/github_release.py")
        previous = Path.cwd()
        output = io.StringIO()
        status = 0
        try:
            os.chdir(self.root)
            with patch.dict(os.environ, self.event, clear=True), patch.object(sys, "argv", [script, *args]), \
                    patch("subprocess.run", self.remote), patch("subprocess.Popen", side_effect=AssertionError("offline")), \
                    redirect_stdout(output), redirect_stderr(output):
                try:
                    runpy.run_path(script, run_name="__main__")
                except SystemExit as error:
                    status = error.code or 0
        finally:
            os.chdir(previous)
        self.assertNotIn("fake-secret", output.getvalue())
        self.assertEqual(status == 0, ok, (status, output.getvalue(), self.calls))

    def writes(self):
        return [call[2] for call in self.calls if call[:2] == ["gh", "release"] and call[2] in ("create", "edit")]

    def test_check_transition(self):
        for version, revision, eligible in [
                (self.fields["version"], self.fields["revision"], False),
                ("1.99.99", self.fields["revision"] - 1, True)]:
            self.before.update(version=version, revision=revision)
            self.cli("check", "--before", BEFORE)
            self.assertEqual((self.root / "output").read_text().splitlines()[-1], f"eligible={str(eligible).lower()}")
        self.before.update(version="1.99.99", revision=self.fields["revision"])
        self.cli("check", "--before", BEFORE, ok=False)
        self.before.update(version="999.0.0")
        self.cli("check", "--before", BEFORE, ok=False)
        self.cli("check", "--before", "HEAD; false", ok=False)
        self.assertFalse(self.writes())

    def test_bad_metadata(self):
        for key, value in (("primaryFile", "../other.zip"), ("revision", 0), ("modId", "other"),
                           ("version", "1.1.1-beta"), ("version", "1.01.1")):
            (self.root / FIELDS).write_text(json.dumps({**self.fields, key: value}))
            self.cli("check", ok=False)
        (self.root / FIELDS).write_text(json.dumps(self.fields))
        (self.root / "publication/github-release.md").write_text("# Outdated version")
        self.cli("check", ok=False)
        self.assertFalse(self.calls)

    def test_main_publishes_once(self):
        self.cli("check")
        self.assertEqual((self.root / "output").read_text().strip(), "eligible=true")
        digest = hashlib.sha256(self.archive.read_bytes()).hexdigest()
        self.assertEqual(self.sums.read_bytes(), f"{digest}  {self.archive.name}\n".encode())
        self.cli("publish")
        self.assertEqual(self.writes(), ["create", "edit"])
        self.assertFalse(self.releases[0]["draft"])
        self.event["GITHUB_EVENT_NAME"] = "push"
        self.cli("publish")
        self.assertEqual(self.writes(), ["create", "edit"])
        self.releases[0]["assets"].pop()
        self.cli("publish", ok=False)
        self.assertEqual(self.writes(), ["create", "edit"])

    def test_forbidden_contexts(self):
        self.cli("check")
        for event, ref, sha in [("pull_request", "main", HEAD), ("pull_request_target", "main", HEAD),
                                ("push", "feature", HEAD), ("workflow_dispatch", "other", HEAD),
                                ("push", "main", BEFORE)]:
            self.event.update(GITHUB_EVENT_NAME=event, GITHUB_REF="refs/heads/" + ref, GITHUB_SHA=sha)
            self.cli("publish", ok=False)
        self.assertFalse(any(c[0] == "gh" for c in self.calls))

    def test_conflicts(self):
        self.cli("check")
        self.tag_sha = HEAD
        self.cli("publish", ok=False)
        self.releases.append({"tag_name": self.tag, "draft": True})
        self.cli("publish", ok=False)
        self.releases[0]["draft"] = False
        self.tag_sha = BEFORE
        self.cli("publish", ok=False)
        self.assertFalse(self.writes())

    def test_local_checksum(self):
        self.cli("check")
        self.archive.write_bytes(b"modified")
        self.cli("publish", ok=False)
        self.assertFalse(self.calls)

    def test_api_unavailable(self):
        self.cli("check")
        self.fail_api = True
        with self.assertRaises(subprocess.CalledProcessError):
            self.cli("publish")
        self.assertFalse(self.writes())

    def test_draft_target_mismatch(self):
        self.cli("check")
        self.draft_target = BEFORE
        self.cli("publish", ok=False)
        self.assertEqual(self.writes(), ["create"])
        self.assertTrue(self.releases[0]["draft"])

    def test_mismatched_downloads(self):
        self.event["GITHUB_EVENT_NAME"] = "push"
        self.cli("check")
        for file in (self.archive, self.sums):
            self.corrupt = file
            self.releases.clear()
            self.calls.clear()
            self.cli("publish", ok=False)
            self.assertEqual(self.writes(), ["create"])
            self.assertTrue(self.releases[0]["draft"])


if __name__ == "__main__":
    unittest.main()
