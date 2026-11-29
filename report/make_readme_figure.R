# Renders the README figure from the committed walk-forward metrics.
# Run from the repository root: Rscript report/make_readme_figure.R
library(ggplot2)

m <- read.csv("results/horse_race/metrics.csv")
base <- m[m$model == "HAR_RV", c("horizon", "QLIKE")]
names(base)[2] <- "har"
m <- merge(m, base, by = "horizon")
m$rel <- 100 * (m$QLIKE / m$har - 1)
m <- m[m$model != "HAR_RV", ]

labels <- c(REALGARCH = "Realized-GARCH", HARQ = "HARQ", HARQ_F = "HARQ-F",
            HEAVY_RM = "HEAVY-RM", HAR_J = "HAR-J", GARCH_11 = "GARCH(1,1)")
m$model <- factor(labels[m$model], levels = labels)
m$horizon <- factor(paste0(m$horizon, "-day"), levels = c("1-day", "5-day", "10-day"))

p <- ggplot(m, aes(model, rel, fill = rel < 0)) +
  geom_col(width = 0.7) +
  geom_hline(yintercept = 0, colour = "grey30") +
  facet_wrap(~horizon) +
  scale_fill_manual(values = c(`TRUE` = "#1b7f6b", `FALSE` = "#b0b7bf"), guide = "none") +
  labs(title = "Out-of-sample QLIKE relative to HAR-RV (608 walk-forward origins)",
       subtitle = "Negative = lower forecast loss than HAR-RV",
       x = NULL, y = "QLIKE change vs HAR-RV (%)") +
  theme_minimal(base_size = 11) +
  theme(axis.text.x = element_text(angle = 40, hjust = 1), panel.grid.major.x = element_blank())

dir.create("report/figures", showWarnings = FALSE)
ggsave("report/figures/qlike_vs_har.png", p, width = 9, height = 4.2, dpi = 150, bg = "white")
