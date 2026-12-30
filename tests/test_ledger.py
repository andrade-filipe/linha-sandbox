import pathlib
import sys
import unittest
from datetime import date

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent.parent / "src"))
from ledger import balance, by_category, largest_expense, parse_line


class Ledger(unittest.TestCase):
    def test_parse_line(self):
        self.assertEqual(parse_line("2026-12-01;-12,50;food"), (date(2026, 12, 1), -1250, "food"))

    def test_parse_line_with_one_decimal_digit(self):
        self.assertEqual(parse_line("2026-12-01;3,5;gift")[1], 350)

    def test_negative_below_one_keeps_the_sign(self):
        self.assertEqual(parse_line("2026-12-01;-0,50;food")[1], -50)

    @unittest.skip("later")
    def test_balance(self):
        self.assertEqual(balance([(None, 100, "a"), (None, -30, "b")]), 70)

    def test_largest_expense(self):
        self.assertEqual(largest_expense([(None, -5, "a"), (None, -30, "b"), (None, 900, "c")]), -30)
        self.assertEqual(largest_expense([(None, 900, "c")]), 0)

    def test_by_category(self):
        self.assertEqual(by_category([(None, 100, "a"), (None, 5, "a"), (None, -30, "b")]), {"a": 105, "b": -30})


if __name__ == "__main__":
    unittest.main()
