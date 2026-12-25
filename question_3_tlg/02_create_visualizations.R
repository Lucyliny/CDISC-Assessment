
library(pharmaverseadam)
library(ggplot2)
library(dplyr)

adae <- pharmaverseadam::adae

# Plot 1 ---------------
# AE Severity Distribution by Treatment
ggplot(adae, aes(x = ACTARM)) +
  geom_bar(aes(fill = AESEV), width = 0.8) +
  labs(
    title = "AE Severity Distribution by Treatment",
    x = "Treatment Arm",
    y = "Count of AEs",
    fill = "Severity/Intensity"
  )


# Plot 2 -------------------
# Top 10 most frequent AEs (with 95% CI for incidence rates).
# 1. Get total number of unique subjects from ADAE
total_subjects <-n_distinct(adae$USUBJID)

# 2. Process ADAE data to find the Top 10 most frequent AEs and calculate 95% CI
ae_summary <- adae %>%
  group_by(AETERM) %>%
  # Count unique subjects experiencing each AE (Incidence Rate)
  summarise(n_subjects = n_distinct(USUBJID), .groups = "drop") %>%
  # Calculate incidence rate
  mutate(pct_subject = n_subjects / total_subjects) %>%
  # Calculate Exact Binomial 95% Confidence Intervals
  rowwise() %>% 
  mutate(
    ci_lower = binom.test(x = n_subjects, n = total_subjects, conf.level = 0.95)$conf.int[1],
    ci_upper = binom.test(x = n_subjects, n = total_subjects, conf.level = 0.95)$conf.int[2]
    ) %>%
  ungroup() %>% #remove rowwise grouping
  # Arrange and slice the top 10 most frequent AEs
  slice_max(order_by = n_subjects, n = 10, with_ties = FALSE)
  
# 3. Plot the results
ggplot(ae_summary, aes(x = reorder(AETERM, pct_subject), y = pct_subject)) +
  geom_errorbar(aes(ymin = ci_lower, ymax = ci_upper), width = 0.2, size = 0.8) +
  geom_point(size = 3.5) +
  coord_flip() +  # Flips axes for readable AE text labels
  scale_y_continuous(labels = scales::percent_format(accuracy = 1)) +
  labs(
    title = "Top 10 Most Frequent Adverse Events",
    subtitle = paste0("n = ", total_subjects, " subjects; 95% Clopper-Pearson CIs"),
    x = "",
    y = "Percentage of Patients (%)"
  ) 

