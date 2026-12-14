# NHANES Nutrition Survey Analysis

[![Validate NHANES nutrition analysis](https://github.com/mjeans/nhanes-nutrition-survey-analysis/actions/workflows/validate.yml/badge.svg)](https://github.com/mjeans/nhanes-nutrition-survey-analysis/actions/workflows/validate.yml)

A reproducible nutritional-epidemiology analysis of public-use NHANES 2017–2018 data. The project estimates two-day fiber and sodium density among U.S. adults while accounting for dietary sample weights, masked strata, and primary sampling units.

> This is a portfolio analysis of deidentified public-use data, not clinical guidance. Estimates describe population dietary intake and do not identify causes or individual health needs.

## R and the tidyverse

[Reproduce the nutrient-density table in R](tidyverse/README.md) · [View the ggplot2 figure](tidyverse/outputs/nutrient-density.svg) · [Compare the estimates](tidyverse/outputs/replication.md)

The R workflow joins the original public files with `dplyr`, reshapes dietary recalls with `tidyr` and uses `survey` for design-based inference. The [primary](outputs/nutrient_density_by_group.csv) and [stricter](outputs/nutrient_density_strict.csv) Python tables each match all 84 numeric cells in R at the published precision.

**What the replication caught:** The Python reader treated zeros as tiny positive numbers. Correcting the import reduced the count of positive two-day weights from 7,641 to 6,639. The primary cohort remains 4,095 adults; requiring positive energy on each day instead of over both days gives 4,092. [Compare the two rules](outputs/report.md#sensitivity-to-the-daily-energy-rule) · [Correction history](CHANGELOG.md)

## Why this project

Nutrition analyses built from national surveys require more than downloading a spreadsheet. This repository makes the analytic decisions visible:

- two reliable recalls are combined before energy adjustment, with nonnegative daily energy and a positive two-day total;
- the NHANES two-day dietary weight (`WTDR2D`) defines the represented population;
- Taylor linearization accounts for stratification and clustering;
- subgroup estimates are calculated as domains rather than treating each subgroup as a simple random sample;
- missingness and cohort exclusions are reported explicitly;
- survey-weighted regression is presented as descriptive adjustment, not causal evidence.

## Research questions

1. What are survey-weighted mean fiber and sodium densities among U.S. adults?
2. How do these descriptive estimates vary across age and sex domains?
3. Are age, sex, and family income-to-poverty ratio associated with nutrient density after mutual adjustment?

## Results at a glance

![Survey-weighted fiber density by age group](assets/fiber-density-by-age.svg)

![Survey-weighted sodium density by age group with 95% confidence intervals](assets/sodium-density-by-age.svg)

Read the [executed analysis report](outputs/report.md) for cohort flow, adjusted associations, source verification, and missing-income sensitivity scenarios. A [short summary](outputs/summary.md), [domain estimates](outputs/nutrient_density_by_group.csv), [regression estimates](outputs/regression_coefficients.csv), and [cohort flow](outputs/analytic_cohort_flow.csv) are also available. Intervals use a t reference with explicitly reported survey degrees of freedom.

## Repository map

```text
.
├── .github/workflows/   Automated validation
├── assets/              Deterministically generated figures
├── data/                Data provenance and governance notes
├── docs/                Estimands, design, and limitations
├── outputs/             Reproducible results
├── scripts/             CDC download, cohort construction, and analysis
├── src/                 Inspectable survey-statistics functions
├── tests/               Unit and regression tests
└── tidyverse/           Independent R reproduction, checks and ggplot2 figure
```

## Reproduce the analysis

For the [R reproduction](tidyverse/README.md#run-from-the-repository-root), run `Rscript --vanilla tidyverse/run.R` after installing the listed R packages. For the full Python analysis, Python 3.12 is recommended.

```bash
python -m pip install -r requirements.txt
python -m unittest discover -s tests -v
python scripts/run_analysis.py
```

The analysis downloads three static CDC/NCHS XPT files into `data/raw/`, which is excluded from version control:

- [Demographic variables and sample design](https://wwwn.cdc.gov/nchs/data/nhanes/public/2017/datafiles/DEMO_J.htm)
- [Day 1 total nutrient intakes](https://wwwn.cdc.gov/nchs/data/nhanes/public/2017/datafiles/DR1TOT_J.htm)
- [Day 2 total nutrient intakes](https://wwwn.cdc.gov/nchs/data/nhanes/public/2017/datafiles/DR2TOT_J.htm)

For dependency updates, follow the [maintenance checklist](docs/dependency-updates.md). It explains how to regenerate the report's runtime metadata, review any numerical changes, and retain the strict reproducibility check.

## Interpretation boundaries

Two 24-hour recalls improve on a single recall but do not identify each participant's long-term usual intake. The public data suppress some design information, dietary recalls are subject to day-to-day variation and measurement error, complete-case regression can remain sensitive to missingness, and cross-sectional associations are not causal effects. See [Methods and limitations](docs/methods.md).

## Citation

Citation metadata are available in [`CITATION.cff`](CITATION.cff). The underlying NHANES files remain governed and cited by CDC/NCHS.

## License

Code and documentation are available under the [MIT License](LICENSE). The underlying CDC/NCHS public-use data remain governed by their source terms.
