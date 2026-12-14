"""Synthetic regressions for XPT zero decoding and two-day eligibility.

Only download_file and pandas.read_sas are mocked: source selection, joins,
density calculations, and eligibility use the actual analysis functions.
"""
from importlib.util import module_from_spec, spec_from_file_location
from pathlib import Path
import unittest
from unittest.mock import patch

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
SPEC = spec_from_file_location("analysis_xpt_zero_tests", ROOT / "scripts" / "run_analysis.py")
analysis = module_from_spec(SPEC)
SPEC.loader.exec_module(analysis)
XPT_ZERO = 5.397605346934028e-79


def synthetic_sources():
    ids = np.arange(1, 22)
    demo = pd.DataFrame({
        "SEQN": ids, "RIDAGEYR": 45.0, "RIAGENDR": 1.0,
        "RIDEXPRG": np.nan, "INDFMPIR": 2.0,
        "SDMVSTRA": 1.0, "SDMVPSU": 1.0 + ids % 2,
    }, index=ids)
    day1 = pd.DataFrame({
        "SEQN": ids, "WTDR2D": 1.0, "DR1DRSTZ": 1.0,
        "DR1TKCAL": 1000.0, "DR1TFIBE": 10.0, "DR1TSODI": 1000.0,
    }, index=ids)
    day2 = pd.DataFrame({
        "SEQN": ids, "DR2DRSTZ": 1.0,
        "DR2TKCAL": 3000.0, "DR2TFIBE": 60.0, "DR2TSODI": 6000.0,
    }, index=ids)
    demo.loc[1, "INDFMPIR"] = XPT_ZERO  # Observed zero income is not missing.
    day1.loc[2, "WTDR2D"] = XPT_ZERO
    day1.loc[3, ["DR1TKCAL", "DR1TFIBE", "DR1TSODI"]] = XPT_ZERO
    day2.loc[4, ["DR2TKCAL", "DR2TFIBE", "DR2TSODI"]] = 0.0
    day1.loc[5, ["DR1TKCAL", "DR1TFIBE", "DR1TSODI"]] = XPT_ZERO
    day2.loc[5, ["DR2TKCAL", "DR2TFIBE", "DR2TSODI"]] = 0.0
    day1.loc[6, "DR1TKCAL"] = -100.0  # Positive sum cannot repair a negative day.
    day2 = day2.drop(index=7)  # A missing recall cannot become a one-day estimate.
    day1.loc[8, "DR1TFIBE"] = np.nan
    demo.loc[9, "RIDAGEYR"] = 19.0
    demo.loc[10, "RIDAGEYR"] = 20.0
    demo.loc[11, "RIDEXPRG"] = 1.0
    demo.loc[12, ["RIDAGEYR", "RIAGENDR", "RIDEXPRG"]] = [60.0, 2.0, np.nan]
    day1.loc[13, "DR1DRSTZ"] = 2.0
    day2.loc[14, "DR2DRSTZ"] = 2.0
    demo.loc[15, "INDFMPIR"] = np.nan
    demo.loc[16, "RIDAGEYR"] = XPT_ZERO
    day1.loc[17, "WTDR2D"] = 0.0
    day2.loc[18, "DR2TKCAL"] = -100.0
    day1.loc[19, ["DR1TFIBE", "DR1TSODI"]] = XPT_ZERO
    day2.loc[19, ["DR2TFIBE", "DR2TSODI"]] = XPT_ZERO
    day1.loc[20, "WTDR2D"] = np.nan
    day1.loc[21, "WTDR2D"] = 1e-100  # An ordinary positive near-zero stays positive.
    return {"DEMO_J.XPT": demo, "DR1TOT_J.XPT": day1, "DR2TOT_J.XPT": day2}


class XptZeroRegressionTests(unittest.TestCase):
    def build(self, sources=None):
        sources = synthetic_sources() if sources is None else sources
        with patch.object(analysis, "download_file", side_effect=lambda filename, *a, **k: Path(filename)), \
             patch.object(analysis.pd, "read_sas", side_effect=lambda path, *a, **k: sources[Path(path).name].copy(deep=True)):
            frame = analysis.build_analysis_frame()
        return frame, analysis.eligibility_masks(frame)

    def test_read_source_decodes_only_the_exact_numeric_artifact(self):
        values = np.array([XPT_ZERO, np.nextafter(XPT_ZERO, 0),
                           np.nextafter(XPT_ZERO, np.inf), -XPT_ZERO,
                           1e-100, 1e-12, 0.0, np.nan, 17.5])
        raw = pd.DataFrame({"value": values, "second": XPT_ZERO,
                            "integer": np.arange(len(values)),
                            "label": [str(XPT_ZERO)] * len(values), "unrequested": 123})
        columns = ["value", "second", "integer", "label"]
        with patch.object(analysis, "download_file", return_value=Path("DEMO_J.XPT")), \
             patch.object(analysis.pd, "read_sas", return_value=raw.copy(deep=True)):
            result = analysis.read_source("DEMO_J.XPT", columns)
        expected = values.copy()
        expected[[0, 3]] = 0.0
        np.testing.assert_array_equal(result["value"].to_numpy(), expected)
        np.testing.assert_array_equal(result["second"].to_numpy(), np.zeros(len(values)))
        np.testing.assert_array_equal(result["integer"].to_numpy(), raw["integer"].to_numpy())
        self.assertEqual(result["label"].tolist(), raw["label"].tolist())
        self.assertEqual(result.columns.tolist(), columns)

    def test_primary_and_strict_cohorts_use_the_correct_daily_energy_rules(self):
        frame, masks = self.build()
        expected = {1, 3, 4, 10, 12, 15, 19, 21}
        self.assertEqual(len(frame), 21)
        self.assertEqual(set(frame.loc[masks["analytic"], "SEQN"]), expected)
        self.assertEqual(set(frame.loc[masks["strict"], "SEQN"]), expected - {3, 4})
        self.assertEqual(set(frame.loc[masks["regression"], "SEQN"]), expected - {15})
        pd.testing.assert_series_equal(
            masks["strict"], masks["analytic"] & frame["DR1TKCAL"].gt(0) & frame["DR2TKCAL"].gt(0),
            check_names=False,
        )
        for key in ("analytic", "strict", "regression"):
            self.assertTrue(pd.api.types.is_bool_dtype(masks[key]))
            self.assertFalse(masks[key].isna().any())
            self.assertTrue(masks[key].index.equals(frame.index))

    def test_import_preserves_observed_zeros_without_imputing_missing_values(self):
        frame, masks = self.build()
        indexed = frame.set_index("SEQN")
        self.assertEqual(indexed.loc[1, "INDFMPIR"], 0.0)
        self.assertTrue(np.isnan(indexed.loc[15, "INDFMPIR"]))
        self.assertEqual(indexed.loc[2, "WTDR2D"], 0.0)
        self.assertEqual(indexed.loc[16, "RIDAGEYR"], 0.0)
        self.assertEqual(indexed.loc[21, "WTDR2D"], 1e-100)
        self.assertEqual(indexed.loc[19, "fiber_g_per_1000_kcal"], 0.0)
        self.assertEqual(indexed.loc[19, "sodium_mg_per_1000_kcal"], 0.0)
        self.assertTrue(np.isnan(indexed.loc[7, "DR2TKCAL"]))
        self.assertTrue(np.isnan(indexed.loc[5, "fiber_g_per_1000_kcal"]))
        self.assertTrue(np.isnan(indexed.loc[5, "sodium_mg_per_1000_kcal"]))
        self.assertTrue(np.isnan(indexed.loc[7, "fiber_g_per_1000_kcal"]))
        self.assertTrue(np.isnan(indexed.loc[8, "fiber_g_per_1000_kcal"]))
        self.assertEqual(indexed.loc[10, "age_group"], "20-39")
        self.assertEqual(indexed.loc[12, "age_group"], "60+")
        self.assertEqual(indexed.loc[12, "sex"], "Female")

    def test_density_is_a_ratio_of_two_day_means_not_a_mean_of_daily_ratios(self):
        frame, _ = self.build()
        indexed = frame.set_index("SEQN")
        self.assertAlmostEqual(indexed.loc[1, "fiber_g_per_1000_kcal"], 17.5)
        self.assertNotAlmostEqual(indexed.loc[1, "fiber_g_per_1000_kcal"], 15.0)
        self.assertAlmostEqual(indexed.loc[1, "sodium_mg_per_1000_kcal"], 1750.0)
        self.assertAlmostEqual(indexed.loc[3, "fiber_g_per_1000_kcal"], 20.0)
        self.assertAlmostEqual(indexed.loc[4, "fiber_g_per_1000_kcal"], 10.0)

    def test_source_row_order_does_not_change_joined_results_or_eligibility(self):
        original, masks = self.build()
        reversed_sources = {name: table.iloc[::-1].reset_index(drop=True)
                            for name, table in synthetic_sources().items()}
        reordered, reordered_masks = self.build(reversed_sources)
        pd.testing.assert_frame_equal(original.sort_values("SEQN").reset_index(drop=True),
                                      reordered.sort_values("SEQN").reset_index(drop=True))
        for key in ("analytic", "strict", "regression"):
            self.assertEqual(set(original.loc[masks[key], "SEQN"]),
                             set(reordered.loc[reordered_masks[key], "SEQN"]))

    def test_actual_join_path_rejects_duplicate_and_missing_person_ids(self):
        for name in synthetic_sources():
            with self.subTest(source=name, defect="duplicate"):
                sources = synthetic_sources()
                sources[name] = pd.concat([sources[name], sources[name].iloc[[0]]], ignore_index=True)
                with self.assertRaises(ValueError):
                    self.build(sources)
            with self.subTest(source=name, defect="missing"):
                sources = synthetic_sources()
                sources[name]["SEQN"] = sources[name]["SEQN"].astype(float)
                sources[name].iloc[0, sources[name].columns.get_loc("SEQN")] = np.nan
                with self.assertRaises(ValueError):
                    self.build(sources)


if __name__ == "__main__":
    unittest.main()
