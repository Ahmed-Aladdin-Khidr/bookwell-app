#!/usr/bin/env python3
"""Create an immutable release tag before GitHub's draft-release stage."""
import argparse
import json
import re
import subprocess


def ensure_tag(repo, tag, sha):
    if not re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", repo):
        raise ValueError("Invalid repository")
    if not re.fullmatch(r"app-[A-Za-z0-9_.-]+", tag) or not re.fullmatch(r"[0-9a-f]{40}", sha):
        raise ValueError("Invalid release identity")
    endpoint = f"repos/{repo}/git/ref/tags/{tag}"
    result = subprocess.run(["gh", "api", endpoint], capture_output=True, text=True)
    if result.returncode:
        if "(HTTP 404)" not in result.stderr:
            raise RuntimeError("Unable to verify release tag; refusing publication")
        subprocess.run(["gh", "api", f"repos/{repo}/git/refs", "-X", "POST",
                        "-f", f"ref=refs/tags/{tag}", "-f", f"sha={sha}"],
                       check=True, capture_output=True, text=True)
    verified = subprocess.run(["gh", "api", endpoint], check=True, capture_output=True, text=True)
    obj = json.loads(verified.stdout)["object"]
    if obj.get("type") != "commit" or obj.get("sha") != sha:
        raise RuntimeError("Existing release tag does not match the tested commit")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    for name in ("repo", "tag", "sha"):
        parser.add_argument("--" + name, required=True)
    args = parser.parse_args()
    ensure_tag(args.repo, args.tag, args.sha)
