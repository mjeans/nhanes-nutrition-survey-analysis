#!/usr/bin/env Rscript
# From the repository root: Rscript --vanilla tidyverse/run.R
suppressPackageStartupMessages({
  library(dplyr)
  library(tidyr)
  library(ggplot2)
})
options(survey.lonely.psu = "fail", timeout = max(180, getOption("timeout")))
source("tidyverse/sources.R")
source("tidyverse/analysis.R")
source("tidyverse/compare.R")
source("tidyverse/plot.R")
source("tidyverse/report.R")

cache <- Sys.getenv("NHANES_CACHE", unset = "data/raw")
d <- do.call(build_cohort, read_inputs(cache))
estimates <- estimate_table(d)
strict_estimates <- d |> mutate(eligible = strict) |> estimate_table()
stopifnot(strict_estimates$unweighted_n[strict_estimates$group == "All adults"] == 4092)

# No published estimate is used to select observations or fit the survey models.
reference <- readr::read_csv("outputs/nutrient_density_by_group.csv", show_col_types = FALSE)
checks <- verify_table(estimates, reference)
strict_reference <- readr::read_csv("outputs/nutrient_density_strict.csv", show_col_types = FALSE)
strict_checks <- verify_table(strict_estimates, strict_reference)
source("tidyverse/tests.R")
message("Primary: ", sum(checks$match), "/", nrow(checks), " cells matched. Strict: ",
        sum(strict_checks$match), "/", nrow(strict_checks), " cells matched.")

plot <- density_plot(estimates)
layers <- ggplot_build(plot)$data
stopifnot(nrow(layers[[4]]) == 12L,
          isTRUE(all.equal(sort(layers[[4]]$x), sort(estimates$estimate))),
          isTRUE(all.equal(sort(layers[[3]]$xmin), sort(estimates$lower_95))),
          isTRUE(all.equal(sort(layers[[3]]$xmax), sort(estimates$upper_95))))

out <- "tidyverse/outputs"
dir.create(out, showWarnings = FALSE)
estimates |>
  mutate(across(c(estimate, standard_error, lower_95, upper_95, effective_n),
                ~sprintf("%.8f", .x))) |>
  readr::write_csv(file.path(out, "estimates.csv"))
writeLines(report_lines(estimates, strict_estimates, checks, strict_checks),
           file.path(out, "replication.md"))
ggsave(file.path(out, "nutrient-density.svg"), plot, width = 10.6, height = 6.4,
       device = svglite::svglite)
message("Wrote aggregate outputs in ", out)
print(sessionInfo())
