# Render the R estimates only. Two independent x scales keep the units clear.
density_plot <- function(estimates) {
  rows <- c("All adults", "Male", "Female", "20-39", "40-59", "60+")
  labels <- c("All adults", "Male", "Female", "Age 20\u201339", "Age 40\u201359", "Age 60+")
  chart <- estimates |>
    mutate(
      nutrient = if_else(measure == measure_labels[["fiber"]], "Fiber  /  g", "Sodium  /  mg"),
      value = if_else(nutrient == "Fiber  /  g", sprintf("%.2f", estimate),
                      formatC(estimate, format = "f", big.mark = ",", digits = 0)),
      row = factor(group, levels = rev(rows))
    ) |>
    group_by(nutrient) |>
    mutate(label_at = max(upper_95) + .38 * (max(upper_95) - min(lower_95))) |>
    ungroup()
  navy <- "#132F48"
  ggplot(chart, aes(x = estimate, y = row)) +
    facet_grid(cols = vars(nutrient), scales = "free_x") +
    geom_hline(yintercept = c(3.5, 5.5), linewidth = .45, colour = "#CBD9E4") +
    geom_vline(data = filter(chart, group_type == "Overall"),
               aes(xintercept = estimate), colour = "#8497A5", linetype = 2, linewidth = .5) +
    geom_errorbar(aes(xmin = lower_95, xmax = upper_95, colour = nutrient),
                  orientation = "y", width = .18, linewidth = .9) +
    geom_point(aes(fill = nutrient), colour = "white", stroke = .8, shape = 21, size = 4) +
    geom_text(aes(x = label_at, label = value, colour = nutrient),
              hjust = 1, size = 4.6, fontface = "bold") +
    scale_colour_manual(values = c("#006E63", "#884575"), aesthetics = c("colour", "fill")) +
    scale_y_discrete(labels = rev(labels), expand = expansion(add = .6)) +
    scale_x_continuous(
      breaks = function(limits) if (limits[1] < 100) seq(7.5, 9.5, .5) else seq(1600, 1750, 50),
      labels = scales::label_number(big.mark = ","), expand = expansion(mult = c(.07, .02))
    ) +
    labs(title = "Fiber and sodium per 1,000 kcal",
         subtitle = "NHANES 2017\u20132018   /   Adults aged 20+   /   Two dietary recalls",
         caption = "Dots show survey-weighted means. Lines show 95% confidence intervals.\nDashed lines mark the overall means. Each panel has its own scale.",
         x = NULL, y = NULL) +
    theme_minimal(base_size = 13, base_family = "sans") +
    theme(
      legend.position = "none", text = element_text(colour = navy),
      plot.background = element_rect(fill = "white", colour = NA),
      plot.margin = margin(18, 23, 16, 22), plot.title.position = "plot",
      plot.title = element_text(size = 22, face = "bold"),
      plot.subtitle = element_text(size = 13, colour = "#456175", margin = margin(4, 0, 16, 0)),
      strip.text = element_text(face = "bold", size = 14, hjust = 0, margin = margin(7, 8, 7, 8)),
      strip.background = element_rect(fill = "#EAF1F4", colour = NA),
      panel.spacing.x = grid::unit(22, "pt"),
      axis.text.y = element_text(size = 12, hjust = 0, colour = navy, margin = margin(r = 10)),
      axis.text.x = element_text(size = 11, colour = "#456175"),
      panel.grid.major.x = element_line(colour = "#E6EDF1", linewidth = .35),
      panel.grid.minor = element_blank(), panel.grid.major.y = element_blank(),
      plot.caption.position = "plot",
      plot.caption = element_text(hjust = 0, size = 11, colour = "#456175",
                                  margin = margin(t = 17), lineheight = 1.2)
    )
}
