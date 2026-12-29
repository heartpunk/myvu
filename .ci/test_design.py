"""Check the published design, without requiring external UFDA sources."""

import re
import unittest
from pathlib import Path
from urllib.parse import urlsplit

from diagrams import topology

ROOT = Path(__file__).resolve().parents[1]
README = (ROOT / "README.md").read_text(encoding="utf-8")


class DesignTests(unittest.TestCase):
    def test_gdb_instantiates_the_construction(self):
        charts = re.findall(r"^```mermaid\n(.*?)^```$", README, re.MULTILINE | re.DOTALL)
        self.assertEqual(len(charts), 2)
        construction, gdb = map(topology, charts)
        self.assertEqual(construction, sorted([
            ("O", "-->", "U"), ("Q", "-->", "U"), ("U", "-->", "R"),
            ("R", "<-->", "S"), ("R", "-->", "V"),
        ]))
        self.assertEqual(gdb, construction)

    def test_local_inline_links(self):
        targets = [urlsplit(url) for url in re.findall(r"\]\(([^)]+)\)", README)]
        paths = [t.path for t in targets if t.path and not t.scheme and not t.netloc]
        self.assertIn("LICENSE", paths)
        for path in paths:
            self.assertTrue((ROOT / path).is_file(), path)

    def test_rejects_invalid_diagrams(self):
        for chart in ("graph LR\nO --> U", "flowchart LR\nO -->"):
            with self.subTest(chart=chart), self.assertRaises(ValueError):
                topology(chart)
