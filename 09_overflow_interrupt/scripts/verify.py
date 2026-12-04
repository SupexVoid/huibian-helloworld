"""Check real DOS captures for INT 4, flags, vector restoration and repaired results."""
import json
from pathlib import Path
import re
import unittest

BASE = Path(__file__).resolve().parents[1]


def cases():
    path = BASE / 'results/cases.json'
    if not path.exists():
        raise AssertionError('Missing captured INT 4 results')
    return json.loads(path.read_text(encoding='utf-8'))


def fields(line):
    return dict(re.findall(r'(\w+)=([^\s]+)', line))


class OverflowResults(unittest.TestCase):
    def test_arithmetic_cf_of_and_exact_repair(self):
        data = cases()
        self.assertGreaterEqual(len(data), 100)
        pairs = set()
        for item in data:
            a, b, op = item['a'], item['b'], item['op']
            line = next(x for x in item['output'].splitlines() if x.startswith('CASE '))
            row = fields(line)
            expected = a + b if op == 'add' else a - b
            unsigned_a, unsigned_b = a & 65535, b & 65535
            cf = int(unsigned_a + unsigned_b > 65535) if op == 'add' else int(unsigned_a < unsigned_b)
            of = int(expected < -32768 or expected > 32767)
            self.assertEqual((row['op'], int(row['a']), int(row['b'])), (op, a, b))
            self.assertEqual(int(row['result']), expected)
            self.assertEqual(int(row['raw'], 16), expected & 65535)
            self.assertEqual((int(row['cf']), int(row['of']), int(row['hits'])), (cf, of, of))
            pairs.add((cf, of))
        self.assertEqual(pairs, {(0, 0), (0, 1), (1, 0), (1, 1)})

    def test_iret_restores_flags_and_stack(self):
        for item in cases():
            row = fields(next(x for x in item['output'].splitlines() if x.startswith('CASE ')))
            before, after = int(row['before'], 16), int(row['after'], 16)
            self.assertEqual(before, after)
            self.assertEqual(row['sp_before'], row['sp_after'])
            if int(row['hits']):
                self.assertEqual(int(row['saved'], 16), before)
                self.assertEqual(int(row['entry'], 16) & 0x0300, 0)
                self.assertEqual(int(row['frame_sp'], 16), (int(row['sp_before'], 16) - 6) & 65535)

    def test_original_vector_is_restored(self):
        for item in cases():
            text = item['output']
            vector = fields(next(x for x in text.splitlines() if x.startswith('VECTOR ')))
            restored = fields(next(x for x in text.splitlines() if x.startswith('RESTORE ')))
            self.assertEqual(vector['active'], '1')
            self.assertNotEqual(vector['old'], vector['new'])
            self.assertEqual(restored['ok'], '1')
            self.assertEqual(restored['current'], vector['old'])
            self.assertIn('STATUS=PASS', text)

    def test_machine_code_uses_into_and_iret(self):
        generated = (BASE / 'results/overflow_c.generated.asm').read_text(encoding='utf-8')
        mnemonics = [line.strip().split()[0].lower() for line in generated.splitlines() if line.strip()]
        self.assertEqual(mnemonics.count('into'), 2)
        self.assertNotIn('jo', mnemonics)
        self.assertNotIn('jno', mnemonics)
        handler = (BASE / 'results/isr.disasm.txt').read_text(encoding='utf-8')
        self.assertRegex(handler.lower(), r'\biret\b')
        self.assertNotRegex(handler.lower(), r'\bint\s+0x21\b|\bcall\s+')

    def test_invalid_input_is_rejected_before_hooking(self):
        invalid = json.loads((BASE / 'results/invalid_cases.json').read_text(encoding='utf-8'))
        self.assertEqual(len(invalid), 16)
        for item in invalid:
            self.assertEqual(item['exit_code'], 2)
            self.assertIn('Invalid input', item['output'])
            self.assertNotIn('VECTOR ', item['output'])

    def test_default_demo_has_all_eight_cases(self):
        text = (BASE / 'results/demo.txt').read_text(encoding='ascii')
        rows = [fields(line) for line in text.splitlines() if line.startswith('CASE ')]
        self.assertEqual(len(rows), 8)
        self.assertEqual([int(row['result']) for row in rows],
                         [32768, -32769, 0, 579, -32769, 32768, -2, -1])
        self.assertEqual(sum(int(row['hits']) for row in rows), 4)
        self.assertIn('RESTORE ok=1', text)
        self.assertIn('STATUS=PASS', text)


if __name__ == '__main__':
    unittest.main(verbosity=2)
