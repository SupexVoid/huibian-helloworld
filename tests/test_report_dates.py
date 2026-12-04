"""Integration regression: fresh DOS runs must not overwrite an old dated summary.

Set DOSBOX_EXE to a DOSBox Staging executable before running this test.
All programs execute in a separate ignored workspace copy.
"""
from datetime import datetime, timedelta, timezone
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import unittest
import uuid

ROOT = Path(__file__).resolve().parents[1]


@unittest.skipUnless(os.environ.get('DOSBOX_EXE'), 'Set DOSBOX_EXE for real DOS integration tests')
class ReportDateTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.stage = ROOT / '.run' / ('report-date-' + uuid.uuid4().hex[:10])
        cls.stage.mkdir(parents=True)
        for relative in ('scripts', '05_fibonacci/bin', '05_fibonacci/results', 'docs/debugging'):
            (cls.stage / relative).mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / 'scripts/run_advanced.py', cls.stage / 'scripts/run_advanced.py')
        for name in ('fib.exe', 'fib_c.exe'):
            shutil.copyfile(ROOT / '05_fibonacci/bin' / name, cls.stage / '05_fibonacci/bin' / name)
        cls.historical = cls.stage / 'docs/debugging/2026-11-27-advanced-run.json'
        cls.original = b'{"historical_record": "keep this exact content"}\n'
        cls.historical.write_bytes(cls.original)
        before = datetime.now(timezone(timedelta(hours=8))).date().isoformat()
        cls.process = subprocess.run(
            [sys.executable, str(cls.stage / 'scripts/run_advanced.py'), '--only', '5',
             '--dosbox', os.environ['DOSBOX_EXE']], cwd=cls.stage,
            capture_output=True, text=True, encoding='utf-8', timeout=120)
        if cls.process.returncode:
            raise AssertionError(cls.process.stdout + cls.process.stderr)
        after = datetime.now(timezone(timedelta(hours=8))).date().isoformat()
        cls.possible_dates = {before, after}
        summary_line = next(line for line in reversed(cls.process.stdout.splitlines())
                            if line.startswith('{'))
        cls.summary = json.loads(summary_line)

    def test_summary_uses_the_current_shanghai_date(self):
        self.assertIn(self.summary['date'], self.possible_dates)
        self.assertEqual(self.summary['executed_programs'], 216)

    def test_new_record_is_written_under_its_own_date(self):
        self.assertIn(self.summary['date'], self.possible_dates, 'Summary uses an unrelated date')
        path = self.stage / 'docs/debugging' / (self.summary['date'] + '-advanced-run.json')
        self.assertTrue(path.exists(), 'Missing summary for the actual run date')
        self.assertEqual(json.loads(path.read_text(encoding='utf-8')), self.summary)

    def test_historical_record_is_unchanged(self):
        self.assertEqual(self.historical.read_bytes(), self.original)


if __name__ == '__main__':
    unittest.main(verbosity=2)
