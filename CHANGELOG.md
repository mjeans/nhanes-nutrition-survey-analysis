# Changelog

## 2026-12-14 — Correct XPT zeros and clarify two-day eligibility

The [independent R replication](tidyverse/README.md) exposed two consequences of the same [pandas XPORT decoding issue](https://github.com/pandas-dev/pandas/pull/70523). Compare the [previous report](https://github.com/mjeans/nhanes-nutrition-survey-analysis/blob/e644a3e49298c66f487c56e570d3342a95473361/outputs/report.md) with the [corrected report](outputs/report.md).

- **Import:** For the three checksum-verified CDC files, the Python reader converts the exact numeric artifacts `2.0 ** -260` and its negative to zero. Nearby values and missing data are preserved. Zero income-to-poverty ratios remain observed.
- **Cohort flow:** The count with positive two-day weights fell from 7,641 to 6,639, in agreement with the [CDC codebook](https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/2017/DataFiles/DR1TOT_J.htm#WTDR2D). The 1,002 zero-weight records already failed the next recall-quality check.
- **Energy rule:** The former code required positive energy each day but admitted three zero-energy recalls because of the reader error. The primary analysis now explicitly requires nonnegative daily energy and positive combined energy across two reliable, complete days. The [strict analysis](outputs/nutrient_density_strict.csv) applies the former intended daily requirement separately.

| Result | Before | Corrected primary | Strict sensitivity |
|:---|---:|---:|---:|
| Eligible adults | 4,095 | 4,095 | 4,092 |
| Fiber (g per 1,000 kcal) | 8.2923 | 8.2923 | 8.2928 |
| Sodium (mg per 1,000 kcal) | 1,668.2304 | 1,668.2304 | 1,668.1367 |

**Membership check:** Comparing the old and corrected selections by participant key found no additions or removals in the primary cohort, the 3,644-person regression subset or the 451-person missing-income subset. The 30 distinct stratum–PSU combinations also remained the same. Of the 91 observed zero income ratios in the demographics file, 30 belonged to eligible adults; all 30 remain in the regression. Only aggregate counts are reported here.

**Verification:** Python and R agreed on zero, positive, negative and missing status for all 18 selected file columns when aligned by participant key. The [R comparison](tidyverse/outputs/replication.md) matches 84 numeric cells per table at the published precision. The primary descriptive CSV, regression coefficients (3,644 adults), income-response and missing-income scenario CSVs, and figures were regenerated without changes. Source files, checksums and dependency pins are unchanged.

[Regression tests](tests/test_xpt_zeros.py) cover the exact artifact, adjacent floats, zero and missing values, and both energy rules. The public-data run also checks weight counts, zero income ratios and both cohort sizes.
