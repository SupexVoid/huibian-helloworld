"""Independent checks for captured DOS results of experiments 5 through 8."""
from pathlib import Path
import calendar
import json
import re
import struct
import unittest

ROOT = Path(__file__).resolve().parents[1]


def load(folder, name):
    path = ROOT / folder / 'results' / name
    if not path.exists():
        raise AssertionError('Missing captured DOS result: ' + str(path))
    return json.loads(path.read_text(encoding='utf-8'))


def check_calendar(test, item):
    year, month = item['year'], item['month']
    lines = item['output'].replace('\r', '').splitlines()
    title = f'{year} {calendar.month_name[month]}'
    positions = [i for i, line in enumerate(lines) if line.strip() == title]
    test.assertEqual(len(positions), 1, item)
    lines = lines[positions[0] + 1:]
    test.assertEqual(lines[0].strip(), 'Su Mo Tu We Th Fr Sa')
    expected = [' '.join(f'{day:2d}' if day else '  ' for day in week).rstrip()
                for week in calendar.Calendar(firstweekday=6).monthdayscalendar(year, month)]
    actual = [line.rstrip() for line in lines[1:] if line.strip()]
    test.assertEqual(actual, expected, (year, month, actual, expected))


class AdvancedResults(unittest.TestCase):
    def test_fibonacci_all_inputs_and_large_value(self):
        a, b = 0, 1
        expected = {}
        for n in range(1, 101):
            a, b = b, a + b
            expected[n] = a
        self.assertEqual(expected[100], 354224848179261915075)
        for name in ('fib_asm_cases.json', 'fib_c_cases.json'):
            cases = load('05_fibonacci', name)
            self.assertEqual({x['n'] for x in cases}, set(range(1, 101)))
            for item in cases:
                match = re.search(r'F\((\d+)\)\s*=\s*(\d+)', item['output'])
                self.assertIsNotNone(match, item)
                self.assertEqual(int(match[1]), item['n'])
                self.assertEqual(int(match[2]), expected[item['n']], item['n'])

    def test_fibonacci_invalid_input(self):
        cases = load('05_fibonacci', 'invalid_cases.json')
        self.assertGreaterEqual(len(cases), 6)
        for item in cases:
            self.assertIn('Invalid input', item['output'])
            self.assertRegex(item['output'], r'F\(10\)\s*=\s*55')

    def test_calendar_single_and_c(self):
        for name in ('calendar_asm_cases.json', 'calendar_c_cases.json'):
            cases = load('06_calendar', name)
            self.assertIn((1900, 2), {(x['year'], x['month']) for x in cases})
            self.assertIn((2000, 2), {(x['year'], x['month']) for x in cases})
            self.assertIn((2026, 11), {(x['year'], x['month']) for x in cases})
            for item in cases:
                check_calendar(self, item)

    def test_calendar_modular(self):
        for item in load('07_calendar_modules', 'calendar_cases.json'):
            check_calendar(self, item)

    def test_calendar_full_range_and_invalid_input(self):
        for folder in ('06_calendar', '07_calendar_modules'):
            report = load(folder, 'calendar_validation.json')
            self.assertEqual(report['tested_months'], 2400)
            self.assertEqual(report['failures'], [])
            for item in load(folder, 'invalid_cases.json'):
                self.assertIn('Invalid input', item['output'])
                check_calendar(self, dict(item, year=2026, month=11))

    def test_salary_all_rows(self):
        revenues = [16, 22, 382, 1356, 2390, 8000, 16000, 24486, 50065,
                    97479, 140417, 197514, 345980, 590827, 803530, 1183000,
                    1843000, 2759000, 3753000, 4649000, 5937000]
        staff = [3, 7, 9, 13, 28, 38, 130, 220, 476, 778, 1001, 1442,
                 2258, 2793, 4037, 5635, 8226, 11542, 14430, 15257, 17800]
        path = ROOT / '08_salary/results/salary.txt'
        self.assertTrue(path.exists(), 'Missing captured salary output')
        rows = [list(map(int, line.split())) for line in path.read_text().splitlines()
                if re.match(r'^\s*\d{4}\s+\d+', line)]
        self.assertEqual(len(rows), 21)
        for i, row in enumerate(rows):
            self.assertEqual(row, [1975 + i, revenues[i], staff[i], revenues[i] // staff[i]])

    def test_salary_binary_layout(self):
        data = (ROOT / '08_salary/results/table.bin').read_bytes()
        self.assertEqual(len(data), 336)
        rows = [list(map(int, line.split())) for line in
                (ROOT / '08_salary/results/salary.txt').read_text().splitlines()
                if re.match(r'^\s*\d{4}\s+\d+', line)]
        for i, row in enumerate(rows):
            record = data[i * 16:(i + 1) * 16]
            self.assertEqual(record[:4].decode('ascii'), str(1975 + i))
            self.assertEqual([record[j] for j in (4, 9, 12, 15)], [32] * 4)
            actual = [struct.unpack_from('<I', record, 5)[0],
                      struct.unpack_from('<H', record, 10)[0],
                      struct.unpack_from('<H', record, 13)[0]]
            self.assertEqual(actual, row[1:])

    def test_real_near_far_stack_trace(self):
        states = load('07_calendar_modules', 'call_trace_states.json')
        start = states[0]
        initial = int(start['sp'], 16)
        self.assertTrue(any(int(s['sp'], 16) == initial - 2 and s['cs'] == start['cs']
                            for s in states))
        self.assertTrue(any(int(s['sp'], 16) == initial - 4 and s['cs'] != start['cs']
                            for s in states))
        self.assertEqual(states[-1]['sp'], start['sp'])
        self.assertEqual(states[-1]['cs'], start['cs'])


if __name__ == '__main__':
    unittest.main(verbosity=2)
