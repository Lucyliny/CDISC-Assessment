
library(sdtm.oak)
library(pharmaverseraw)
library(dplyr)

ds_raw <- pharmaverseraw::ds_raw

# read in the DM domain
dm <- pharmaversesdtm::dm

# read in CT
study_ct <- read.csv("metadata/sdtm_ct.csv")

#create oak_id_vars 
ds_raw <- ds_raw %>%
  generate_oak_id_vars(
    pat_var = "PATNUM",
    raw_src = "ds_raw"
  )

#adding some temporary sdtm variables per acrf in ds_raw for later mapping use
ds_raw <- ds_raw %>%
  mutate(temp_DSTERM = ifelse(!is.na(OTHERSP), OTHERSP, IT.DSTERM)) %>%
  mutate(temp_DSDECOD = ifelse(!is.na(OTHERSP), OTHERSP, IT.DSDECOD)) %>%
  mutate(temp_DSCAT = case_when(
        !is.na(OTHERSP) ~ "OTHER EVENT",
        IT.DSDECOD == "Randomized" ~ "PROTOCOL MILESTONE",
        TRUE ~ "DISPOSITION EVENT" # Catch-all for NA or missing values
        ))
  
ds <-
  # Derive topic variable DSTERM
  # if OTHERSP is not null then map OTHERSP to DSTERM
  # else if OTHERSP is null then map IT.DSTERM to DSTERM
  # Map DSTERM using assign_no_ct, raw_var=temp_DSTERM, tgt_var=DSTERM
  assign_no_ct(
    raw_dat = ds_raw,
    raw_var = "temp_DSTERM",
    tgt_var = "DSTERM",
    id_vars = oak_id_vars()
  ) %>%
  # Derive DSDECOD
  # if OTHERSP is not null then map OTHERSP to DSDECOD
  # else if OTHERSP is null then map IT.DSDECOD to DSDECOD
  # Map DSDECOD using assign_ct, raw_var=temp_DSDECOD, tgt_var=DSDECOD
  assign_ct(
    raw_dat = ds_raw,
    raw_var = "temp_DSDECOD",
    tgt_var = "DSDECOD",
    ct_spec = study_ct,
    ct_clst = "C66727",
    id_vars = oak_id_vars()
  ) %>%
  # Derive DSCAT
  # Map DSCAT using assign_ct, raw_var=temp_DSCAT, tgt_var=DSCAT
  assign_ct(
    raw_dat = ds_raw,
    raw_var = "temp_DSCAT",
    tgt_var = "DSCAT",
    ct_spec = study_ct,
    ct_clst = "C74558",
    id_vars = oak_id_vars()
  ) %>%
  # Map DSSTDTC using assign_datetime, raw_var=IT.DSSTDAT
  assign_datetime(
    raw_dat = ds_raw,
    raw_var = "IT.DSSTDAT",
    tgt_var = "DSSTDTC",
    raw_fmt = c("m-d-y")
  ) %>%
  # Map DSDTC using assign_datetime, raw_var= DSDTCOL, DSTMCOL
  assign_datetime(
    raw_dat = ds_raw,
    raw_var = c("DSDTCOL", "DSTMCOL"),
    tgt_var = "DSDTC",
    raw_fmt = c("m-d-y", "H:M"),
    id_vars = oak_id_vars()
  )  %>%
  # Map VISIT from INSTANCE using assign_ct, note some INSTANCE not in CT
  assign_ct(
    raw_dat = ds_raw,
    raw_var = "INSTANCE",
    tgt_var = "VISIT",
    ct_spec = study_ct,
    ct_clst = "VISIT",
    id_vars = oak_id_vars()
  ) %>%
  # Map VISITNUM from INSTANCE using assign_ct, note some INSTANCE not in CT
  assign_ct(
    raw_dat = ds_raw,
    raw_var = "INSTANCE",
    tgt_var = "VISITNUM",
    ct_spec = study_ct,
    ct_clst = "VISITNUM",
    id_vars = oak_id_vars()
  )


ds <- ds %>%
  # assign STUDYID, DOMAIN, USUBJID
  dplyr::mutate(
    STUDYID = ds_raw$STUDY,
    DOMAIN = "DS",
    USUBJID = paste0("01", "-", ds_raw$PATNUM)
  ) %>%
  # derive sequence number
  derive_seq(
    tgt_var = "DSSEQ",
    rec_vars= c("USUBJID", "DSTERM")) %>%
  # derive study day
  derive_study_day(
    sdtm_in = .,
    dm_domain = dm,
    tgdt = "DSSTDTC",
    refdt = "RFSTDTC",
    study_day_var = "DSSTDY"
  ) %>%
  dplyr::select("STUDYID", "DOMAIN", "USUBJID", "DSSEQ", "DSTERM", "DSDECOD", "DSCAT",
                "VISITNUM", "VISIT", "DSDTC", "DSSTDTC", "DSSTDY")

saveRDS(ds, file = "DS_Disposition.rds")