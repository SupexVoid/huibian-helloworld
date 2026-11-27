"""Verify the binary table emitted by the real-mode DOS dump harness."""
from pathlib import Path
import struct

ROOT = Path(__file__).resolve().parents[1]
REVENUE = [16, 22, 382, 1356, 2390, 8000, 16000, 24486, 50065, 97479,
           140417, 197514, 345980, 590827, 803530, 1183000, 1843000,
           2759000, 3753000, 4649000, 5937000]
STAFF = [3, 7, 9, 13, 28, 38, 130, 220, 476, 778, 1001, 1442, 2258,
         2793, 4037, 5635, 8226, 11542, 14430, 15257, 17800]


def main():
    path = ROOT / 'results/table.bin'
    assert path.exists(), 'Missing captured DOS TABLE segment'
    table = path.read_bytes()
    assert len(table) == 21 * 16, len(table)
    for i, (revenue, staff) in enumerate(zip(REVENUE, STAFF)):
        row = table[i * 16:(i + 1) * 16]
        assert row[:4] == str(1975 + i).encode('ascii'), (i, row)
        assert [row[j] for j in (4, 9, 12, 15)] == [32] * 4, (i, row)
        assert struct.unpack_from('<I', row, 5)[0] == revenue, i
        assert struct.unpack_from('<H', row, 10)[0] == staff, i
        assert struct.unpack_from('<H', row, 13)[0] == revenue // staff, i
    print('PASS: 21 binary records, 336 bytes, all fields and separators verified')
    numbers_path = ROOT / 'results/numbers.txt'
    assert numbers_path.exists(), 'Missing captured DOS decimal boundary output'
    numbers = numbers_path.read_text().splitlines()
    expected = [0, 65535, 65536, 5937000, 4294967295]
    assert numbers == [f'{number:12d}' for number in expected], numbers
    print('PASS: unsigned 32-bit decimal output including 0 and 4294967295')


if __name__ == '__main__':
    main()
