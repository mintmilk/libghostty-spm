import unittest
from datetime import datetime, timezone
from retry import capacity_failure, eligible


class RetryTests(unittest.TestCase):
    def test_only_unassigned_mac_with_capacity_annotation(self):
        job = dict(id=8, name="verify", conclusion="cancelled", labels=["macos-26"], steps=[], runner_name="")
        notes = [{"message": "The job was not acquired by Runner of type hosted even after multiple attempts"}]

        def api(path):
            return {"actions/runs/7/jobs": {"jobs": [job]}, "check-runs/8/annotations": notes}[path]

        self.assertTrue(capacity_failure(7, api))
        job["steps"] = [{"name": "Build", "conclusion": "failure"}]
        self.assertFalse(capacity_failure(7, api))
        job["steps"] = []
        notes.clear()
        self.assertFalse(capacity_failure(7, api))

    def test_only_last_schedule_in_current_week(self):
        now = datetime(2026, 12, 31, tzinfo=timezone.utc)
        previous = dict(id=3, event="schedule", created_at="2026-12-28T04:37:00Z", conclusion="failure")
        current = dict(previous, id=5, conclusion=None)
        runs = [current, dict(previous, id=4, event="workflow_dispatch"), previous]
        self.assertTrue(eligible(runs, 5, now, lambda n: n == 3))
        self.assertFalse(eligible(runs, 5, now, lambda n: False))
        previous["conclusion"] = "success"
        self.assertFalse(eligible(runs, 5, now, lambda n: True))
        previous.update(conclusion="failure", created_at="2026-12-27T23:12:00Z")
        self.assertFalse(eligible(runs, 5, now, lambda n: True))
        self.assertFalse(eligible([], 5, now, lambda n: True))
