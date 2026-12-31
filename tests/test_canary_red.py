import unittest
class Red(unittest.TestCase):
    def test_red(self): self.fail("\x1b[31mcolours\x1b[0m of the canary")
