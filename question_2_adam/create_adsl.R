library(admiral)
library(dplyr, warn.conflicts = FALSE)
library(pharmaversesdtm)
library(lubridate)
library(stringr)

dm <- pharmaversesdtm::dm
vs <- pharmaversesdtm::vs
ex <- pharmaversesdtm::ex
ds <- pharmaversesdtm::ds 
ae <- pharmaversesdtm::ae

dm <- convert_blanks_to_na(dm)
vs <- convert_blanks_to_na(vs)
ex <- convert_blanks_to_na(ex)
ds <- convert_blanks_to_na(ds)
ae <- convert_blanks_to_na(ae)

# Use DM domain as the basis for ADSL:
adsl <- dm %>%
  select(-DOMAIN)

# 1 - AGEGR9 & AGEGR9N ------------------------
# Age grouping into the following categories: “<18”, “18 - 50”, “>50”
# Create lookup tables
agegr9_lookup <- exprs(
  ~condition,           ~AGEGR9,    ~AGEGR9N,
  AGE < 18,               "<18",    1,
  between(AGE, 18, 50), "18 - 50",  2,
  AGE > 50,               ">50",    3
)

#use derive_vars_cat() to create group variables
adsl <- adsl %>%
  derive_vars_cat(
    definition = agegr9_lookup
  ) 



# 2 - TRTSDTM & TRTSTMF ----------------------------------
# Impute start of exposure,
# Do not impute date,  impute completely missing time with 00:00:00,
# partially missing time with 00 for missing hours, 00 for missing minutes, 00 for missing seconds.
# If only seconds are missing then do not populate the imputation flag (TRTSTMF).
ex_ext <- ex %>%
  derive_vars_dtm(
    dtc = EXSTDTC,
    new_vars_prefix = "EXST",
    highest_imputation = "h",
    date_imputation = "last",
    time_imputation = "first",
    flag_imputation = "auto",
    ignore_seconds_flag = TRUE
    #00:00:00 invisible? 
    #R still stores the 00:00:00 time—it just drops it when printing POSIXct objects at midnight to save space
  ) %>%
  #added for the use of LSTAVLDT derivation
  derive_vars_dtm(
    dtc = EXENDTC,
    new_vars_prefix = "EXEN",
    time_imputation = "last"
  )


# Set TRTSDTM to datetime of patients first exposure [EX.EXSTDTC] 
# only includes where[EX.EXDOSE] greater than 0 or ([EX.EXDOSE] equal to 0 and [EX.EXTRT] contains 'PLACEBO' )).
# and [EX.EXSTDTC] is complete. 
adsl <- adsl %>%
  derive_vars_merged(
    dataset_add = ex_ext,
    filter_add = (EXDOSE > 0 |
                    (EXDOSE == 0 &
                       str_detect(EXTRT, "PLACEBO"))) & !is.na(EXSTDTM),
    new_vars = exprs(TRTSDTM = EXSTDTM, TRTSTMF = EXSTTMF),
    order = exprs(EXSTDTM, EXSEQ),
    mode = "first",
    by_vars = exprs(STUDYID, USUBJID)
  )  %>%
  #added for the use of LSTAVLDT derivation
  derive_vars_merged(
    dataset_add = ex_ext,
    filter_add = (EXDOSE > 0 |
                    (EXDOSE == 0 &
                       str_detect(EXTRT, "PLACEBO"))) & !is.na(EXENDTM),
    new_vars = exprs(TRTEDTM = EXENDTM, TRTETMF = EXENTMF),
    order = exprs(EXENDTM, EXSEQ),
    mode = "last",
    by_vars = exprs(STUDYID, USUBJID)
  )

# The datetime variables returned can be converted to dates using the derive_vars_dtm_to_dt() function.
adsl <- adsl %>%
  derive_vars_dtm_to_dt(source_vars = exprs(TRTSDTM, TRTEDTM))


# 3 - ITTFL ------------------------
# Set to "Y" if [DM.ARM] not equal to missing Else set to "N"
adsl <- adsl %>%
  derive_var_merged_exist_flag(
    dataset_add = dm,
    by_vars = exprs(STUDYID, USUBJID),
    new_var = ITTFL,
    false_value = "N",
    missing_value = "N",
    condition = (ARM != "Screen Failure")
  )
# Note that all DM.ARM has a value, ARM = "screen failure" should not be in Intent-To-Treat Population per ADaMIG


# 4 - LSTAVLDT ------------------------------
adsl <- adsl %>%
  derive_vars_extreme_event(
    by_vars = exprs(STUDYID, USUBJID),
    events = list(
      event(
        dataset_name = "vs",
        order = exprs(VSDTC, VSSEQ),
        condition = (!is.na(VSSTRESN) | !is.na(VSSTRESC)) & !is.na(VSDTC),
        set_values_to = exprs(
          LSTALVDT = convert_dtc_to_dt(VSDTC, highest_imputation = "M"),
          seq = VSSEQ
        ),
      ),
      event(
        dataset_name = "ae",
        order = exprs(AESTDTC, AESEQ),
        condition = !is.na(AESTDTC),
        set_values_to = exprs(
          LSTALVDT = convert_dtc_to_dt(AESTDTC, highest_imputation = "M"),
          seq = AESEQ
        ),
      ),
      event(
        dataset_name = "ds",
        order = exprs(DSSTDTC, DSSEQ),
        condition = !is.na(DSSTDTC),
        set_values_to = exprs(
          LSTALVDT = convert_dtc_to_dt(DSSTDTC, highest_imputation = "M"),
          seq = DSSEQ
        ),
      ),
      event(
        dataset_name = "adsl",
        condition = !is.na(TRTEDT),
        set_values_to = exprs(LSTALVDT = TRTEDT, seq = 0),
      )
    ),
    source_datasets = list(vs = vs, ae = ae, ds = ds, adsl = adsl),
    tmp_event_nr_var = event_nr,
    order = exprs(LSTALVDT, seq, event_nr),
    mode = "last",
    new_vars = exprs(LSTALVDT)
  ) %>%
dplyr::select("STUDYID", "USUBJID", "SUBJID", "SITEID", "BRTHDTC", "AGE", "AGEU",
              "AGEGR9", "AGEGR9N", "ARMCD", "ARM", "ACTARMCD", "ACTARM", "ITTFL",
              "TRTSDT", "TRTSDTM", "TRTSTMF", "TRTEDT", "TRTEDTM",
              "RFSTDTC", "RFENDTC", "RFXSTDTC", "RFXENDTC", "RFPENDTC", "LSTALVDT"
              ) #only save additional derived variables and some variables applicable to ADSL

saveRDS(adsl, file = "ADSL.rds")




