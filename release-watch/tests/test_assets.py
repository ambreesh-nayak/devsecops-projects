import json
import runpy
import unittest
from pathlib import Path


class Assets(unittest.TestCase):
    def test_imports(self):
        generator = runpy.run_path("logging/dashboards.py")
        for name in ("compute", "health", "traffic"):
            saved = json.loads(Path(f"logging/{name}.json").read_text())
            self.assertEqual(saved, generator["dashboard"](name))
            panels = saved["panels"]
            self.assertEqual(len({panel["id"] for panel in panels}), 2)
            for panel in panels:
                self.assertTrue(panel["targets"][0]["expr"])

    def test_index(self):
        view = json.loads(Path("logging/view.json").read_text())["data_view"]
        self.assertIn(view["title"].rstrip("*"), Path("logging/release.conf").read_text())

    def test_gate_before_upload(self):
        pipeline = Path("Jenkinsfile").read_text()
        self.assertLess(pipeline.index("waitForQualityGate abortPipeline: true"),
                        pipeline.index("bash ops/publish.sh"))
        self.assertIn("when { branch 'main' }", pipeline)
