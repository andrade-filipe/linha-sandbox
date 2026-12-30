import pathlib
import unittest


class Unique(unittest.TestCase):
    def test_no_two_units_share_a_number(self):
        units = [p.read_text() for p in pathlib.Path("src").glob("unit_*.py")]
        self.assertEqual(len(units), len(set(units)))
