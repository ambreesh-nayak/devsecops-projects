import io
import json
import unittest
from contextlib import redirect_stdout, redirect_stderr
from watch import decide, main


def batch(n, ms=210, status=200):
    return [{"ms": ms, "status": status} for _ in range(n)]


class Decisions(unittest.TestCase):
    def test_percentile_boundary(self):
        for slow, expected in [(1, "promote"), (2, "hold")]:
            result = decide("prod", batch(slow, 251) + batch(20-slow, 250))
            self.assertEqual(result["decision"], expected)

    def test_budget(self):
        rows = batch(98) + batch(2, status=503)
        self.assertEqual(decide("staging", rows)["decision"], "promote")
        self.assertEqual(decide("prod", rows)["decision"], "hold")
        self.assertEqual(decide("dev", rows)["errors"], 2)

    def test_reject_bad_input(self):
        for rows in [batch(19), batch(20, True), batch(20, -1), batch(20, status=600)]:
            with self.assertRaises(ValueError):
                decide("prod", rows)

    def test_cli(self):
        for args, data, code in [([], "", 2), (["qa"], "", 2), (["dev"], "{", 2),
                                 (["prod"], json.dumps(batch(1, 501)[0])+"\n", 1),
                                 (["prod"], json.dumps(batch(1)[0])+"\n", 0)]:
            out = io.StringIO()
            with redirect_stdout(out), redirect_stderr(io.StringIO()):
                self.assertEqual(main(args, io.StringIO(data*20)), code)
            if code != 2:
                self.assertEqual(json.loads(out.getvalue())["requests"], 20)
