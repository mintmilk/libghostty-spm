"""Retry a missed hosted Mac allocation, never a compilation or test failure."""
import json
import os
import subprocess
from datetime import datetime, timezone


def get(path):
    repo = os.environ["GITHUB_REPOSITORY"]
    return json.loads(subprocess.check_output(["gh", "api", f"repos/{repo}/{path}"]))


def capacity_failure(run_id, api=get):
    jobs = api(f"actions/runs/{run_id}/jobs")["jobs"]
    for job in jobs:
        if (job["name"] != "verify" or job["conclusion"] != "cancelled"
                or job["runner_name"] or job["steps"] or "macos-26" not in job["labels"]):
            continue
        notes = api(f"check-runs/{job['id']}/annotations")
        return any("not acquired by Runner of type hosted" in note["message"] for note in notes)
    return False


def eligible(runs, current, now, failed=capacity_failure):
    monday = now.date().toordinal() - now.weekday()
    for run in runs:
        if run["id"] >= current or run["event"] != "schedule":
            continue
        day = datetime.fromisoformat(run["created_at"].replace("Z", "+00:00")).date()
        if day.toordinal() < monday or run["conclusion"] != "failure":
            return False
        return failed(run["id"])
    return False


if __name__ == "__main__":
    history = get("actions/workflows/release.yml/runs?event=schedule&branch=main&per_page=5")
    retry = eligible(history["workflow_runs"], int(os.environ["GITHUB_RUN_ID"]), datetime.now(timezone.utc))
    print("true" if retry else "false")
