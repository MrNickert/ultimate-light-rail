"""Check a packaged ULR version or publish it from the trusted main workflow."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
FIELDS = "publication/modio-fields.json"
NOTES = "publication/github-release.md"
SUMS = "dist/SHA256SUMS.txt"


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def run(*args):
    return subprocess.check_output(args, cwd=ROOT, encoding="utf-8").strip()


def version(fields):
    value = fields["version"]
    require(isinstance(value, str) and re.fullmatch(r"(?:0|[1-9][0-9]*)(?:\.(?:0|[1-9][0-9]*)){2}", value),
            "Expected a stable X.Y.Z release version.")
    require(type(fields["revision"]) is int and fields["revision"] > 0, "Invalid revision.")
    return tuple(map(int, value.split(".")))


def metadata(before):
    fields = json.loads((ROOT / FIELDS).read_text(encoding="utf-8"))
    mod = json.loads((ROOT / "mod.json").read_text(encoding="utf-8"))
    current = version(fields)
    require(fields["modId"] == mod["modId"] == "mrnickert_ultimate_metro", "Wrong ULR mod ID.")
    require(type(mod["revision"]) is int and fields["revision"] == mod["revision"], "Revision mismatch.")
    v = fields["version"]
    title = f"Ultimate Light Rail {v} · revision {mod['revision']}"
    notes = (ROOT / NOTES).read_text(encoding="utf-8")
    require(notes.partition("\n")[0] == "# " + title, "Release notes heading does not match the manifest.")
    name = f"ultimate-light-rail-{v}.zip"
    require(fields["primaryFile"] == name, "Expected the Core archive filename.")
    eligible = True
    if before is not None:
        require(re.fullmatch("[0-9a-f]{40}", before), "Invalid comparison commit.")
        previous = json.loads(run("git", "show", f"{before}:{FIELDS}"))
        prior = version(previous)
        require(current >= prior, "Version rollback.")
        eligible = current > prior
        if eligible:
            require(fields["revision"] > previous["revision"], "A new version requires a higher revision.")
    return "v" + v, title, "dist/" + name, eligible


def publish(tag, title, archive):
    sha = os.environ.get("GITHUB_SHA", "")
    require(os.environ.get("GITHUB_EVENT_NAME") in ("push", "workflow_dispatch")
            and os.environ.get("GITHUB_REF") == "refs/heads/main", "Only main can publish.")
    require(re.fullmatch("[0-9a-f]{40}", sha) and run("git", "rev-parse", "HEAD") == sha,
            "The checkout must match the event SHA.")
    files = [archive, SUMS]
    names = {Path(file).name for file in files}
    # Full checkout includes tags. Check releases separately: an unpublished
    # draft may exist without a tag, and a failed API call must stop publication.
    pages = json.loads(run("gh", "api", "repos/{owner}/{repo}/releases", "--paginate", "--slurp"))
    existing = [r for page in pages for r in page if r["tag_name"] == tag]
    ref = subprocess.run(["git", "rev-parse", "--verify", "--quiet", f"refs/tags/{tag}^{{commit}}"],
                         cwd=ROOT, capture_output=True, text=True)
    require(ref.returncode in (0, 1), "Could not check the release tag.")
    if existing:
        require(len(existing) == 1 and not existing[0]["draft"], "Review the existing draft before retrying.")
        require(ref.stdout.strip() == sha, "Release tag points to another commit.")
        # Rebuilding can change ZIP timestamps. Never replace published bytes.
        assets = existing[0]["assets"]
        require(len(assets) == 2 and {a["name"] for a in assets if a["state"] == "uploaded"} == names,
                "Existing release assets need manual review.")
        print(f"{tag} already published for this commit.")
        return
    require(ref.returncode == 1, "An existing tag has no release. Inspect it before publishing.")
    run("gh", "release", "create", tag, "--draft", "--target", sha, "--title", title,
        "--notes-file", NOTES, *files)
    draft = json.loads(run("gh", "release", "view", tag, "--json", "tagName,targetCommitish,isDraft,assets"))
    require(draft["isDraft"] and draft["tagName"] == tag and draft["targetCommitish"] == sha,
            "Unexpected draft or target.")
    require(len(draft["assets"]) == 2 and {a["name"] for a in draft["assets"]} == names,
            "Unexpected draft asset set.")
    with tempfile.TemporaryDirectory() as temp:
        run("gh", "release", "download", tag, "--dir", temp)
        for file in files:
            require((Path(temp) / Path(file).name).read_bytes() == (ROOT / file).read_bytes(),
                    "Draft bytes differ from the build. Inspect the unpublished draft.")
    run("gh", "release", "edit", tag, "--draft=false", "--latest")
    print(f"Published {tag} at {sha}.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("check").add_argument("--before")
    commands.add_parser("publish")
    args = parser.parse_args()
    tag, title, archive, eligible = metadata(getattr(args, "before", None))
    digest = hashlib.sha256((ROOT / archive).read_bytes()).hexdigest()
    checksum = f"{digest}  {Path(archive).name}\n".encode("ascii")
    if args.command == "check":
        (ROOT / SUMS).write_bytes(checksum)
        print(f"{tag}: eligible={str(eligible).lower()}")
        if os.environ.get("GITHUB_OUTPUT"):
            with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as output:
                print("eligible=" + str(eligible).lower(), file=output)
    else:
        require((ROOT / SUMS).read_bytes() == checksum, "Checksum does not match the Core archive.")
        publish(tag, title, archive)


if __name__ == "__main__":
    main()
