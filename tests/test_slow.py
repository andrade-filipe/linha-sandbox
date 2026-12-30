import os, time, unittest
class Slow(unittest.TestCase):
    def test_takes_longer_than_the_job_may(self):
        if os.environ.get("CI"): time.sleep(180)
