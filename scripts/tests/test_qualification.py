import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import qualification as q  # noqa: E402


class QualificationTests(unittest.TestCase):
    def games(self):
        return q.load()

    def test_real_file_is_valid_and_round_trips(self):
        g = self.games()
        self.assertEqual(q.problems(g), [])
        self.assertEqual(q.parse(q.dump(g)), g)
        self.assertEqual((q.ROOT / "registry" / "qualification.yaml").read_text(), q.dump(g))

    def test_initial_state(self):
        g = self.games()
        self.assertEqual(q.overall(g["door_runner"]), "testing")
        others = [k for k, v in g.items() if k != "door_runner" and q.overall(v) != "not_yet"]
        self.assertEqual(others, [])
        self.assertIn("match_the_following", g)
        for gid in (p.name for p in (q.ROOT / "games").iterdir() if p.is_dir()):
            self.assertIn(gid, g, f"game package {gid} has no qualification entry")

    def test_overall_is_weakest(self):
        g = self.games()
        q.set_state(g, "balloon_pop", "multiple_choice", "qualified", today="2026-12-19")
        self.assertEqual(q.overall(g["balloon_pop"]), "not_yet")
        q.set_state(g, "balloon_pop", "number", "testing", today="2026-12-19")
        self.assertEqual(q.overall(g["balloon_pop"]), "testing")
        q.set_state(g, "balloon_pop", "all", "qualified", evidence="ok", today="2026-12-19")
        self.assertEqual(q.overall(g["balloon_pop"]), "qualified")
        self.assertEqual(g["balloon_pop"]["types"]["number"]["since"], "2026-12-19")

    def test_bad_names_are_refused(self):
        g = self.games()
        for args in (("nope", "all", "testing"), ("door_runner", "all", "done"), ("door_runner", "word", "testing"),
                     ("door_runner", "series", "testing", "CS9"), ("sudoku", "all", "qualified")):
            with self.assertRaises(q.QualError, msg=args):
                q.set_state(g, *args)

    def test_new_type_needs_set(self):
        g = self.games()
        q.set_state(g, "sudoku", "number", "not_yet", "CS1", today="2026-12-19")
        self.assertIn("number", g["sudoku"]["types"])

    def test_new_game_needs_title_type_and_set(self):
        g = self.games()
        with self.assertRaises(q.QualError):
            q.set_state(g, "new_game", "number", "testing", "CS3")
        with self.assertRaises(q.QualError):
            q.set_state(g, "new_game", "all", "testing", "CS3", title="New game")
        with self.assertRaises(q.QualError):
            q.set_state(g, "new_game", "number", "testing", title="New game")
        with self.assertRaises(q.QualError):
            q.set_state(g, "New-Game", "number", "testing", "CS3", title="New game")
        q.set_state(g, "new_game", "number", "testing", "CS3", "new", "2026-12-22", title="New game")
        self.assertEqual(g["new_game"]["title"], "New game")
        self.assertEqual(g["new_game"]["types"]["number"]["state"], "testing")
        self.assertEqual(q.parse(q.dump(g))["new_game"], g["new_game"])

    def test_cli_writes_file_and_date(self):
        with tempfile.TemporaryDirectory() as t:
            f = Path(t) / "q.yaml"
            f.write_text(q.FILE.read_text())
            self.assertEqual(q.main(["--file", str(f), "set", "door_runner", "all", "qualified", "--date", "2026-12-20",
                                     "--evidence", "owner said yes"]), 0)
            g = q.load(f)
            self.assertEqual(q.overall(g["door_runner"]), "qualified")
            self.assertEqual(g["door_runner"]["types"]["series"]["since"], "2026-12-20")
            self.assertEqual(q.main(["--file", str(f), "set", "door_runner", "all", "bogus"]), 1)
            self.assertEqual(q.main(["--file", str(f), "check"]), 0)

    def test_table_and_doc_update(self):
        g = self.games()
        tb = q.table(g)
        self.assertIn("| Door runner | multiple choice (CS1), series (CS1) | testing |", tb)
        self.assertIn("| Ball sort,", tb)
        with tempfile.TemporaryDirectory() as t:
            d = Path(t) / "d.md"
            d.write_text("Prose above.\n\n| Game | x |\n|---|---|\n| old | row |\n\nProse below.\n")
            q.update_doc(d, g)
            q.update_doc(d, g)
            s = d.read_text()
            self.assertTrue(s.startswith("Prose above.\n\n" + q.MARK_START))
            self.assertEqual(s.count(q.MARK_START), 1)
            self.assertNotIn("| old |", s)
            self.assertTrue(s.endswith("Prose below.\n"))


if __name__ == "__main__":
    unittest.main()
