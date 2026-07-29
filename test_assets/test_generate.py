import importlib.util
import json
import sys
import tempfile
import unittest
from pathlib import Path


SCRIPT = Path(__file__).with_name("generate.py")
SPEC = importlib.util.spec_from_file_location("fixture_generator", SCRIPT)
assert SPEC is not None and SPEC.loader is not None
GENERATOR = importlib.util.module_from_spec(SPEC)
sys.modules[SPEC.name] = GENERATOR
SPEC.loader.exec_module(GENERATOR)


class GenerateSafetyTests(unittest.TestCase):
    def test_import_is_inert_and_default_output_is_relative_to_script(self):
        self.assertEqual(GENERATOR.DEFAULT_OUTPUT, SCRIPT.parent / "audio")
        self.assertFalse(hasattr(GENERATOR, "generated_files"))

    def test_existing_managed_files_require_force(self):
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / "audio"
            output.mkdir()
            (output / "track_01_low_pulse.wav").write_bytes(b"existing")
            with self.assertRaises(GENERATOR.FixtureError):
                GENERATOR.ensure_generation_targets_available(output, force=False)
            GENERATOR.ensure_generation_targets_available(output, force=True)

    def test_verify_only_missing_output_is_read_only(self):
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / "audio"
            result = GENERATOR.main(["--verify-only", "--out", str(output)])
            self.assertEqual(result, 2)
            self.assertFalse(output.exists())

    def test_scenario_mapping_reuses_only_declared_files(self):
        with (SCRIPT.parent / "audio" / "manifest.json").open(encoding="utf-8") as handle:
            manifest = json.load(handle)
        self.assertEqual(len(manifest["player_scenarios"]["8"]), 8)
        self.assertEqual(manifest["player_scenarios"]["8"][-2:], [
            "track_01_low_pulse.wav",
            "track_02_warm_pad.m4a",
        ])


if __name__ == "__main__":
    unittest.main()
