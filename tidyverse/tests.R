# Run from run.R after producing the estimates; no files written.
local({
  near <- function(x, y, tol = 0.0000501) {
    stopifnot(length(x) == length(y), all(is.finite(x)), all(is.finite(y)),
              all(abs(x - y) <= tol))
  }
  reject <- function(expr) {
    stopifnot(inherits(tryCatch({ force(expr); NULL }, error = identity), "error"))
  }
  # IDs 1:5 qualify under both rules; ID 11 has a zero-energy day.
  # Unequal daily calories distinguish a ratio of means
  # from an average of daily densities (17.5 vs 15 g/1,000 kcal).
  syn_demo <- tibble(SEQN = 1:16, RIDAGEYR = c(20,39,40,59,60,19,rep(45,9),NA),
                     RIAGENDR = rep(1:2, 8), RIDEXPRG = NA_real_,
                     SDMVSTRA = rep(1:4, each = 4), SDMVPSU = rep(1:2, 8))
  syn_demo$RIDEXPRG[7] <- 1
  syn_day1 <- tibble(SEQN = 1:16, WTDR2D = 1, DR1DRSTZ = 1,
                     DR1TKCAL = 1000, DR1TFIBE = 10, DR1TSODI = 1000)
  syn_day2 <- tibble(SEQN = 1:16, DR2DRSTZ = 1,
                     DR2TKCAL = 3000, DR2TFIBE = 60, DR2TSODI = 6000)
  syn_day2$DR2DRSTZ[8] <- 2; syn_day2$DR2TFIBE[10] <- NA
  syn_day1$DR1TKCAL[11] <- 0; syn_day1$DR1TFIBE[11] <- 0
  syn_day2$DR2TKCAL[12] <- -100
  syn_day1$WTDR2D[13:14] <- c(0, NA); syn_day1$DR1DRSTZ[15] <- 2
  syn_day2 <- filter(syn_day2, SEQN != 9)
  inputs <- list(syn_demo, syn_day1, syn_day2)
  tiny <- do.call(build_cohort, inputs) |> arrange(SEQN)
  stopifnot(nrow(tiny) == 16, is.logical(tiny$eligible), !anyNA(tiny$eligible),
            identical(as.integer(tiny$SEQN[tiny$eligible]), c(1:5, 11L)),
            identical(as.integer(tiny$SEQN[tiny$strict]), 1:5),
            tiny$fiber[11] == 20,
            identical(as.character(tiny$age_group[1:5]), c("20-39","20-39","40-59","40-59","60+")),
            identical(as.character(tiny$sex[1:2]), c("Male", "Female")),
            is.na(tiny$fiber[9]), is.na(tiny$sodium[9]), is.na(tiny$fiber[10]))
  near(tiny$fiber[1:5], rep(17.5, 5)); near(tiny$sodium[1:5], rep(1750, 5))
  no_energy <- inputs
  no_energy[[3]]$DR2TKCAL[no_energy[[3]]$SEQN == 11] <- 0
  stopifnot(!do.call(build_cohort, no_energy)$eligible[11])
  shuffled <- lapply(inputs, function(x) x[rev(seq_len(nrow(x))), ])
  stopifnot(isTRUE(all.equal(tiny, do.call(build_cohort, shuffled) |> arrange(SEQN))))
  for (i in seq_along(inputs)) {
    bad <- inputs; bad[[i]] <- bind_rows(bad[[i]], bad[[i]][1, ])
    reject(do.call(build_cohort, bad))
    bad <- inputs; bad[[i]]$SEQN[1] <- NA; reject(do.call(build_cohort, bad))
  }
  bad <- inputs; bad[[2]]$DR1TKCAL <- NULL; reject(do.call(build_cohort, bad))
  bad <- inputs; bad[[2]]$WTDR2D[1] <- -1
  bad_cohort <- do.call(build_cohort, bad)
  stopifnot(!bad_cohort$eligible[match(1, bad_cohort$SEQN)])
  # Actual NHANES cohort and published values, independent of
  # the incoming reference object. Published CSV values are rounded to 4 places.
  stopifnot(nrow(d) == 9254, sum(d$WTDR2D > 0, na.rm = TRUE) == 6639,
            sum(d$WTDR2D == 0, na.rm = TRUE) == 1002, sum(d$strict) == 4092,
            is.logical(d$eligible), !anyNA(d$eligible), sum(d$eligible) == 4095,
            nrow(estimates) == 12, !anyDuplicated(select(estimates, group_type, group, measure)))
  overall <- estimates |> filter(group_type == "Overall") |> arrange(measure)
  near(overall$estimate, c(8.2923, 1668.2304))
  near(overall$standard_error, c(0.1304, 11.3731))
  near(overall$lower_95, c(8.0142, 1643.9893)); near(overall$upper_95, c(8.5703, 1692.4715))
  near(overall$unweighted_n, c(4095, 4095)); near(overall$effective_n, rep(1445.9051, 2))
  stopifnot(all(estimates$design_df == 15), all(estimates$standard_error > 0),
            all(estimates$lower_95 <= estimates$estimate),
            all(estimates$upper_95 >= estimates$estimate),
            all(estimates$effective_n > 0), all(estimates$effective_n <= estimates$unweighted_n))
  # Point estimates and Kish effective n do not require a survey package call.
  for (i in seq_len(nrow(estimates))) {
    row <- estimates[i, ]; keep <- d$eligible
    if (row$group_type == "Sex") keep <- keep & !is.na(d$sex) & d$sex == row$group
    if (row$group_type == "Age group") keep <- keep & !is.na(d$age_group) & d$age_group == row$group
    variable <- if (row$measure == "Fiber (g per 1,000 kcal)") "fiber" else "sodium"
    w <- d$WTDR2D[keep]; x <- d[[variable]][keep]
    near(row$estimate, weighted.mean(x, w)); near(row$unweighted_n, length(x))
    near(row$effective_n, sum(w)^2 / sum(w^2))
  }
  # Reordering is harmless; missing/duplicated keys and numerical drift are not.
  verify_table(estimates, reference)
  verify_table(estimates[rev(seq_len(nrow(estimates))), ], reference)
  verify_table(estimates, reference[rev(seq_len(nrow(reference))), ])
  verify_table(estimate_table(d[rev(seq_len(nrow(d))), ]), reference)
  reject(verify_table(estimates, reference[-1, ]))
  reject(verify_table(estimates, bind_rows(reference, reference[1, ])))
  bad <- reference; bad$group[1] <- "Unknown domain"; reject(verify_table(estimates, bad))
  bad <- reference; bad$standard_error <- NULL; reject(verify_table(estimates, bad))
  bad <- reference; bad$estimate[1] <- bad$estimate[1] + 1; reject(verify_table(estimates, bad))
  bad <- reference; bad$estimate[1] <- NA_real_; reject(verify_table(estimates, bad))
  cat("PASS: cohort safeguards, density arithmetic, published oracles, domain checks, and table verification.\n")
})
