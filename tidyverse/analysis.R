# One row per person -> one row per recall day -> one density per person.
build_cohort <- function(demo, day1, day2) {
  for (x in list(demo, day1, day2)) {
    stopifnot("SEQN" %in% names(x), !anyNA(x$SEQN), !anyDuplicated(x$SEQN))
  }

  paired <- day1 |>
    select(SEQN, WTDR2D, DR1DRSTZ, DR1TKCAL, DR1TFIBE, DR1TSODI) |>
    full_join(select(day2, SEQN, DR2DRSTZ, DR2TKCAL, DR2TFIBE, DR2TSODI),
              by = "SEQN", relationship = "one-to-one")

  intake <- paired |>
    pivot_longer(matches("^DR[12]"), names_to = c("day", ".value"),
                 names_pattern = "^DR([12])(DRSTZ|TKCAL|TFIBE|TSODI)$") |>
    group_by(SEQN, WTDR2D) |>
    summarise(
      reliable = all(DRSTZ %in% 1),
      # CDC permits a reliable zero-energy day. Keep zeros as zeros, not epsilons.
      complete = all(is.finite(TKCAL) & TKCAL >= 0 & is.finite(TFIBE) & is.finite(TSODI)) &
        sum(TKCAL, na.rm = TRUE) > 0,
      positive_each_day = all(is.finite(TKCAL) & TKCAL > 0),
      # A ratio of two-day means, NOT an unweighted mean of daily ratios.
      fiber = if (complete) 1000 * sum(TFIBE) / sum(TKCAL) else NA_real_,
      sodium = if (complete) 1000 * sum(TSODI) / sum(TKCAL) else NA_real_,
      .groups = "drop"
    )

  demo |>
    select(SEQN, RIDAGEYR, RIAGENDR, RIDEXPRG, SDMVSTRA, SDMVPSU) |>
    left_join(intake, by = "SEQN", relationship = "one-to-one") |>
    mutate(
      age_group = as.character(cut(RIDAGEYR, c(20, 40, 60, Inf), right = FALSE,
                                   labels = c("20-39", "40-59", "60+"))),
      sex = case_when(RIAGENDR == 1 ~ "Male", RIAGENDR == 2 ~ "Female"),
      eligible = is.finite(WTDR2D) & WTDR2D > 0 & coalesce(reliable, FALSE) &
        !is.na(age_group) & !(RIDEXPRG %in% 1) & coalesce(complete, FALSE),
      strict = eligible & coalesce(positive_each_day, FALSE)
    )
}

measure_labels <- c(fiber = "Fiber (g per 1,000 kcal)", sodium = "Sodium (mg per 1,000 kcal)")

estimate_table <- function(d) {
  # Preserve the positive-weight sampling design before defining adult domains.
  frame <- d |> filter(is.finite(WTDR2D), WTDR2D > 0)
  stopifnot(!anyNA(frame$SDMVSTRA), !anyNA(frame$SDMVPSU))
  design <- survey::svydesign(
    ids = ~SDMVPSU, strata = ~SDMVSTRA, weights = ~WTDR2D, nest = TRUE, data = frame
  )
  adults <- subset(design, eligible)
  domains <- list(
    "All adults" = adults,
    "Male" = subset(adults, sex == "Male"),
    "Female" = subset(adults, sex == "Female"),
    "20-39" = subset(adults, age_group == "20-39"),
    "40-59" = subset(adults, age_group == "40-59"),
    "60+" = subset(adults, age_group == "60+")
  )

  purrr::imap(domains, function(domain, label) {
    fit <- survey::svymean(~fiber + sodium, design = domain)
    df <- survey::degf(domain)
    stopifnot(df > 0)
    w <- weights(domain, type = "sampling")
    tibble(
      group_type = case_when(label == "All adults" ~ "Overall",
                             label %in% c("Male", "Female") ~ "Sex",
                             TRUE ~ "Age group"),
      group = label,
      measure = unname(measure_labels[names(coef(fit))]),
      estimate = as.numeric(coef(fit)),
      standard_error = as.numeric(survey::SE(fit)),
      lower_95 = estimate - qt(.975, df) * standard_error,
      upper_95 = estimate + qt(.975, df) * standard_error,
      unweighted_n = length(w),
      effective_n = sum(w)^2 / sum(w^2),
      design_df = df
    )
  }) |> purrr::list_rbind()
}
