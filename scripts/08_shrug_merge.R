library(haven)
library(dplyr)
library(tidyr)
library(stringdist)
library(ggplot2)
library(patchwork)

OUTPUT_DIR <- "figs"
dir.create(OUTPUT_DIR, showWarnings = FALSE, recursive = TRUE)

cat("REDS-SHRUG MERGE AND VALIDATION\n")
cat(strrep("=", 60), "\n\n")

cat("1. LOADING REDS VILLAGE DATA\n")
cat(strrep("-", 40), "\n")

# Only Uttar Pradesh overlaps the available LGD files and SEPRI2.
# Exclude repeated serials because the HH file cannot disambiguate them.
reds_vill <- read_dta("data/Sepri2/Village/VILLAGE_CODE.dta") %>%
  add_count(village_sr_no, name = "serial_count") %>%
  filter(state %in% c("UTTAR PRADESH", "UTTAR PRDESH", "U.P"),
         !is.na(village_sr_no), serial_count == 1) %>%
  mutate(
    village_name_clean = toupper(trimws(village_name)),
    district_clean = toupper(trimws(district))
  ) %>%
  filter(!is.na(village_name_clean), village_name_clean != "",
         !is.na(district_clean), district_clean != "")

cat(sprintf("Eligible UP serials: %d\n", nrow(reds_vill)))

lgd_up <- read.csv("../quota/data/lgd/up_village_gp_mapping_2024.csv") %>%
  select(
    lgd_district_name = District.Name,
    lgd_subdistrict_name = Subdistrict.Name,
    lgd_village_name = Village.Name,
    lgd_village_code = Village.Code,
    census_2011_code = Village.Census.2011.Code,
    lgd_gp_name = Local.Body.Name
  ) %>%
  mutate(
    state = "UP",
    village_name_clean = toupper(trimws(lgd_village_name)),
    district_clean = toupper(trimws(lgd_district_name))
  )

# Keep only a unique nearest village within an exact district. A short
# edit distance still needs manual review, even without a tie.
reds_matched <- reds_vill %>%
  inner_join(
    lgd_up %>% distinct(district_clean, lgd_village_code, village_name_clean,
                        lgd_village_name, lgd_district_name, census_2011_code),
    by = "district_clean", suffix = c("", "_lgd"), relationship = "many-to-many"
  ) %>%
  filter(!is.na(village_name_clean_lgd), village_name_clean_lgd != "") %>%
  mutate(match_distance = stringdist(village_name_clean, village_name_clean_lgd, method = "lv"),
         lgd_state = "UP") %>%
  filter(match_distance <= 3) %>%
  group_by(village_sr_no) %>%
  slice_min(match_distance, with_ties = TRUE) %>%
  filter(n() == 1) %>%
  ungroup() %>%
  mutate(census_2011_code = as.numeric(census_2011_code)) %>%
  filter(!is.na(census_2011_code), census_2011_code > 0) %>%
  group_by(census_2011_code) %>%
  filter(n() == 1) %>%
  ungroup()

cat(sprintf("District-constrained candidates: %d\n", nrow(reds_matched)))
print(table(reds_matched$match_distance))

cat("\n\n4. LOADING SHRUG DATA\n")
cat(strrep("-", 40), "\n")

shrug_pca <- read.csv("../quota/data/shrug/shrug-pca11-csv/pc11_pca_clean_shrid.csv") %>%
  select(
    shrid2,
    shrug_pop = pc11_pca_tot_p,
    shrug_hh = pc11_pca_no_hh,
    shrug_sc = pc11_pca_p_sc,
    shrug_st = pc11_pca_p_st,
    shrug_lit = pc11_pca_p_lit,
    shrug_workers = pc11_pca_tot_work_p
  ) %>%
  mutate(
    shrug_sc_st_pct = 100 * (shrug_sc + shrug_st) / shrug_pop,
    shrug_lit_rate = 100 * shrug_lit / shrug_pop,
    shrug_worker_rate = 100 * shrug_workers / shrug_pop
  )

cat(sprintf("SHRUG villages loaded: %d\n", nrow(shrug_pca)))

shrug_keys <- read.csv("../quota/data/shrug/shrug-pc-keys-csv/pc11r_shrid_key.csv") %>%
  select(shrid2, pc11_state_id, pc11_district_id, pc11_subdistrict_id, pc11_village_id)

cat(sprintf("SHRUG keys loaded: %d\n", nrow(shrug_keys)))

cat("\n\n5. MATCHING TO SHRUG VIA VILLAGE ID\n")
cat(strrep("-", 40), "\n")

# Census state 9 and survey state 10 both denote Uttar Pradesh.
up_keys <- shrug_keys %>%
  filter(pc11_state_id == 9, !is.na(shrid2), !is.na(pc11_village_id)) %>%
  add_count(pc11_village_id, name = "key_count") %>%
  add_count(shrid2, name = "village_count") %>%
  filter(key_count == 1, village_count == 1)

reds_shrug <- reds_matched %>%
  inner_join(up_keys, by = c("census_2011_code" = "pc11_village_id"),
             relationship = "one-to-one") %>%
  inner_join(shrug_pca, by = "shrid2", relationship = "one-to-one")

cat("\n\n6. LOADING REDS HH DATA FOR VALIDATION\n")
cat(strrep("-", 40), "\n")

reds_hh <- read_dta("data/Sepri2/HH/SECTION01.dta") %>%
  filter(state == 10) %>%
  mutate(village_sr_no = village) %>%
  group_by(village_sr_no) %>%
  filter(n_distinct(district) == 1, !anyNA(district)) %>%
  summarise(
    reds_n_obs = n(),
    reds_sc_st_pct = 100 * sum(q1_8 %in% c(1, 2), na.rm = TRUE) / sum(!is.na(q1_8)),
    reds_avg_land = mean(q1_10, na.rm = TRUE),
    .groups = "drop"
  )

cat(sprintf("REDS HH aggregates: %d villages\n", nrow(reds_hh)))

validation <- reds_shrug %>%
  inner_join(reds_hh, by = "village_sr_no", relationship = "one-to-one") %>%
  filter(!is.na(shrug_pop) & !is.na(reds_n_obs))

cat(sprintf("Villages for validation: %d\n", nrow(validation)))

cat("\n\n7. VALIDATION ANALYSIS\n")
cat(strrep("-", 40), "\n")

if (nrow(validation) > 5) {
  cat("\nCorrelations:\n")

  cor_pop <- cor(validation$reds_n_obs, validation$shrug_hh, use = "complete.obs")
  cat(sprintf("  REDS sample size vs SHRUG households: r = %.3f\n", cor_pop))

  cor_caste <- cor(validation$reds_sc_st_pct, validation$shrug_sc_st_pct, use = "complete.obs")
  cat(sprintf("  REDS SC/ST household %% vs SHRUG SC/ST population %%: r = %.3f\n", cor_caste))

  cat("\nSummary of candidate links:\n")
  cat(sprintf("  SHRUG population: median %.0f, mean %.0f\n",
              median(validation$shrug_pop, na.rm = TRUE),
              mean(validation$shrug_pop, na.rm = TRUE)))
  cat(sprintf("  SHRUG SC/ST population %%: median %.1f, mean %.1f\n",
              median(validation$shrug_sc_st_pct, na.rm = TRUE),
              mean(validation$shrug_sc_st_pct, na.rm = TRUE)))
  cat(sprintf("  REDS SC/ST household %%: median %.1f, mean %.1f\n",
              median(validation$reds_sc_st_pct, na.rm = TRUE),
              mean(validation$reds_sc_st_pct, na.rm = TRUE)))

  p1 <- ggplot(validation, aes(x = shrug_hh, y = reds_n_obs)) +
    geom_point(alpha = 0.6, color = "#4a7c9b") +
    geom_smooth(method = "lm", se = TRUE, color = "#d62728", linetype = "dashed") +
    labs(
      x = "SHRUG Households (Census 2011)",
      y = "REDS Sample Size",
      title = sprintf("Sample Size vs Village Size (r=%.2f)", cor_pop)
    ) +
    theme_minimal()

  p2 <- ggplot(validation, aes(x = shrug_sc_st_pct, y = reds_sc_st_pct)) +
    geom_point(alpha = 0.6, color = "#4a7c9b") +
    geom_abline(slope = 1, intercept = 0, linetype = "dotted", color = "gray50") +
    geom_smooth(method = "lm", se = TRUE, color = "#d62728", linetype = "dashed") +
    labs(
      x = "SHRUG SC/ST population % (Census 2011)",
      y = "REDS SC/ST household %",
      title = sprintf("SC/ST shares (households vs people) (r=%.2f)", cor_caste)
    ) +
    theme_minimal()

  p3 <- ggplot(validation, aes(x = shrug_pop)) +
    geom_histogram(bins = 30, fill = "#4a7c9b", color = "white", alpha = 0.85) +
    labs(
      x = "Village Population (Census 2011)",
      y = "Frequency",
      title = "Population Distribution of Candidates"
    ) +
    theme_minimal()

  p4 <- ggplot(validation, aes(x = shrug_lit_rate)) +
    geom_histogram(bins = 30, fill = "#d4a574", color = "white", alpha = 0.85) +
    labs(
      x = "Literacy Rate % (Census 2011)",
      y = "Frequency",
      title = "Literacy Rate of Candidates"
    ) +
    theme_minimal()

  combined <- (p1 | p2) / (p3 | p4) +
    plot_annotation(
      title = "UP candidate links to SHRUG",
      subtitle = sprintf("N = %d candidate links", nrow(validation)),
      theme = theme(plot.title = element_text(size = 16, face = "bold"))
    )

  ggsave(file.path(OUTPUT_DIR, "shrug_validation.png"), combined, width = 12, height = 10, dpi = 150)
  cat(sprintf("\nSaved: %s\n", file.path(OUTPUT_DIR, "shrug_validation.png")))

} else {
  cat("\nInsufficient matches for validation plots.\n")
}

cat("\n\n8. EXPORT MATCHED DATA\n")
cat(strrep("-", 40), "\n")

export_data <- validation %>%
  select(
    village_sr_no, village_name, lgd_village_name, lgd_district_name, lgd_state,
    match_distance, shrid2, census_2011_code,
    reds_n_obs, reds_sc_st_pct, reds_avg_land,
    shrug_pop, shrug_hh, shrug_sc_st_pct, shrug_lit_rate, shrug_worker_rate
  )

write.csv(export_data, "data/reds_shrug_matched.csv", row.names = FALSE)
cat(sprintf("Exported matched data: data/reds_shrug_matched.csv (%d rows)\n", nrow(export_data)))

cat("\n\nDONE\n")
