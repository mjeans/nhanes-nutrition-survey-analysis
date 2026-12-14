# NHANES in R: reproducing a nutrition table with the tidyverse

**Can an independent R analysis reproduce a published Python table from the original survey files?** For the 2017–2018 NHANES nutrient-density table, all **84 numeric cells** match at the published precision. The comparison also uncovered a difference in how two readers handle zeros.

[Analysis code](analysis.R) · [ggplot2 code](plot.R) · [Results and audit](outputs/replication.md) · [R estimates](outputs/estimates.csv) · [Python reference](../outputs/nutrient_density_by_group.csv)

![Survey-weighted nutrient densities and 95% confidence intervals for all adults and by sex and age. Fiber is highest in the oldest age group and sodium highest in the youngest.](outputs/nutrient-density.svg)

Among 4,095 adults, the weighted mean per 1,000 kcal was **8.29 g of fiber** (95% CI 8.01–8.57) and **1,668 mg of sodium** (1,644–1,692). Adults aged 60+ reported more fiber per 1,000 kcal than those aged 20–39 (8.93 vs 8.01 g). These are descriptive estimates from two recalls, not usual intake, a formal test between groups, or evidence of an effect of aging.

## Follow the analysis

1. [Read the source files](sources.R). Verify SHA-256 hashes against the [shared manifest](../data/source-manifest.json) and import the three public SAS transport files with `foreign::read.xport()`.
2. [Build the cohort](analysis.R). Check unique participant keys, join both days with `dplyr`, and reshape paired fields with `tidyr::pivot_longer()`. For each person, divide total nutrient over both days by total energy and multiply by 1,000. Equal weighting of daily ratios would give a low-energy day disproportionate influence.
3. [Estimate the six domains](analysis.R). Define the design on all positive two-day weights (`WTDR2D`) with PSUs (`SDMVPSU`) nested within strata (`SDMVSTRA`). Use [survey design subsets](https://wwwn.cdc.gov/nchs/nhanes/tutorials/varianceestimation.aspx) for adults and their age and sex groups. Apply `survey::svymean()` to individual densities, then use Taylor standard errors and a t critical value with 15 design degrees of freedom.
4. [Verify the result](compare.R). Only after estimation does `readr` open the Python CSV. Match keys, counts, means, standard errors, confidence limits, Kish effective sample sizes and degrees of freedom. [Tests](tests.R) also check unequal daily calories, incomplete records, reordered rows and deliberately corrupted reference values.
5. [Report the estimates](report.R). Use `pivot_wider()` for the side-by-side table and [ggplot2](plot.R) for the dot-and-interval chart. The plot uses the R estimates directly.

## Why three records matter

In a comparison of these files, pandas 3.0.6 returned approximately `5.4e-79` for values that R read as zero. This changes two eligibility checks in the [original analysis](../scripts/run_analysis.py):

- **Two-day weights.** The [CDC Day 1 codebook](https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/2017/DataFiles/DR1TOT_J.htm#WTDR2D) lists 6,639 positive weights and 1,002 zeros. The Python flow counts 7,641 as positive. R uses 6,639. Both retain 6,491 reliable pairs, then 4,139 adults aged 20+ and 4,095 not identified as pregnant. Income is not required for this table.
- **Energy.** The [Day 2 documentation](https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/2017/DataFiles/DR2TOT_J.htm) explains how a reliable recall can have zero energy. Three otherwise eligible adults had one such day. The Python filter requires positive energy each day, but the tiny positive readings pass that test. To reproduce the published cohort, R keeps actual zeros, requires nonnegative daily energy and a positive two-day total, and requires complete energy, fiber and sodium on both days.

Requiring strictly positive energy **each day** in R yields 4,092 adults. The overall sodium estimate changes by −0.094 mg per 1,000 kcal. See [all 12 sensitivity comparisons](outputs/replication.md#sensitivity-to-a-zero-energy-day). Agreement on this table does not validate every step in the original report.

## Run from the repository root

Install once in R:

~~~r
install.packages(c("dplyr", "tidyr", "purrr", "tibble", "readr", "ggplot2",
                   "scales", "svglite", "survey", "foreign", "digest", "jsonlite"))
~~~

Then run:

~~~sh
Rscript --vanilla tidyverse/run.R
~~~

[The script](run.R) downloads missing files to the ignored `data/raw/` folder. Set `NHANES_CACHE` to reuse another verified cache. Only aggregate results are written to `tidyverse/outputs/`. No Python installation is required.

Reference run: R 4.6.2, dplyr 1.2.1, tidyr 1.3.2, ggplot2 4.0.3 and survey 4.5. [GitHub Actions](https://github.com/mjeans/nhanes-nutrition-survey-analysis/actions/workflows/tidyverse.yml) reruns the analysis, checks the numeric outputs and tests the plotted estimates and interval limits. Font metrics can vary by platform, so the SVG is not compared byte for byte.
