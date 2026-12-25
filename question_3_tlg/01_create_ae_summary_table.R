
library(dplyr)
library(gtsummary)

adsl <- pharmaverseadam::adsl
adae <- pharmaverseadam::adae

# Pre-processing --------------------------------------------
adae <- adae %>%
  filter(
    # Treatment-emergent AE record
    TRTEMFL == "Y"
  )

# ae summary table
tbl <- adae %>%
  tbl_hierarchical(
    variables = c(AESOC, AETERM),
    by = ACTARM,
    id = USUBJID,
    denominator = adsl,
    overall_row = TRUE,
    label = "..ard_hierarchical_overall.." ~ "Treatment-emergent AEs"
  )


# Sort the ae table by descending frequency
sorted_tbl <- tbl %>% 
  sort_hierarchical(sort = everything() ~ "descending")


ard <- gtsummary::gather_ard(tbl)

tbl
sorted_tbl

