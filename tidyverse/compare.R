# The published CSV has four decimal places. Compare by keys, never row order.
verify_table <- function(estimates, reference) {
  keys <- c("group_type", "group", "measure")
  fields <- c("estimate", "standard_error", "lower_95", "upper_95",
              "unweighted_n", "effective_n", "design_df")
  long <- function(x, value) {
    stopifnot(nrow(x) == 12L, !anyDuplicated(x[keys]), !anyNA(x[keys]),
              all(vapply(x[fields], is.numeric, logical(1))),
              all(is.finite(as.matrix(x[fields]))))
    x |>
      select(all_of(c(keys, fields))) |>
      pivot_longer(all_of(fields), names_to = "field", values_to = value)
  }
  comparison <- inner_join(
    long(estimates, "r_value"), long(reference, "published"),
    by = c(keys, "field"), relationship = "one-to-one", unmatched = "error"
  ) |>
    mutate(abs_error = abs(r_value - published),
           tolerance = if_else(field %in% c("unweighted_n", "design_df"), 0, 0.00005 + 1e-10),
           match = abs_error <= tolerance)
  if (any(!comparison$match)) {
    row <- filter(comparison, !match) |> slice_head(n = 1)
    stop("First discrepancy: ", row$group, ", ", row$measure, ", ", row$field,
         "; R = ", row$r_value, ", published = ", row$published)
  }
  comparison
}
