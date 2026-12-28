# REDS Data Analysis

Analysis scripts for REDS (Rural Economic and Demographic Survey) data quality assessment.

## Data Coverage

| Dataset | States | Districts | Village clusters | Observations |
|---------|--------|-----------|----------|--------------|
| SEPRI1 | 8 (MP, RJ, HR, BR, JH, CG, AP, TN) | 44 | 102 | 53,229 |
| SEPRI2 | 5 (MH, GJ, UP, WB, OR) | 39 | 91 | 39,767 |
| **Combined** | **13** | **83** | **193** | **92,996** |

No state overlap between SEPRI1 and SEPRI2. The 192 distinct village codes give 193 clusters when grouped by source, state, district and village. One SEPRI2 code occurs in two states with 221 and 2 records. The small group needs geographic verification before interpreting this count as distinct settlements.

## Key Findings

### Sample Structure
[Script](scripts/02_obs_per_village_full.R) | [Figure](figs/obs_per_village_full_hist.png)

Village sample sizes range from 2 to 5,134 HH (2,567x ratio). This variation matters for weighting and clustered inference.

**Cluster structure:** 92,996 obs across 193 village clusters, 83 districts, 13 states

### Panel Attrition (SEPRI2 only)
[Script](scripts/07_panel_attrition.R) | [Figure](figs/panel_attrition.png)

- Only 2.4% of households are panel HH
- 0.3% locked houses overall
- Non-interview reasons: 69% travelling, 24% migrated out

### Data Quality Issues
[Script](scripts/04_data_quality.R) | [Figure](figs/data_quality.png)

**Duration flags:**
- 990 interviews (1.06%) with recorded duration below 5 minutes or above 4 hours
- Mostly in SEPRI2 (779 vs 211 in SEPRI1)
- No duplicates found

**Missing Data:**
- Land ownership (q1_10): 6.6% missing overall
- Caste/religion: <0.2% missing
- Many "3rd choice" variables 99%+ missing (by design)

### Interviewer Patterns
[Script](scripts/03_interviewer_analysis.R) | [Figure](figs/interviewer_time_analysis.png)

**Name Sharing:**
- SEPRI1: 3,530 names, 130 represent 2+ people, 12 represent 4+ people
- SEPRI2: 2,171 names, 112 represent 2+ people, 10 represent 4+ people

**Productivity:**
- Median 3 interviews/interviewer-day (both datasets)
- After time-overlap adjustment, max ~17 interviews/person/day

**Duration:**
- SEPRI1: median 105 min
- SEPRI2: median 120 min
- End-of-day rushing: duration drops to ~60 min after 5pm

### Digit Heaping (Land Ownership)
[Script](scripts/06_interviewer_effects.R) | [Figure](figs/interviewer_effects.png)

Strong evidence of rounding:
- **40.4% whole numbers** (expected ~10%)
- **48.8% multiples of 0.5 acres** (expected ~20%)
- 36.6% of interviewers have >60% whole number responses

### Duration vs Quality
[Script](scripts/06_interviewer_effects.R) | [Figure](figs/interviewer_effects.png)

Shorter recorded interviews have more missing land responses:
- SEPRI1 <60 min: 15.2% missing land; 90-120 min: 4.6%
- SEPRI2 <60 min: 8.5% missing land; 90-120 min: 2.1%
- Correlation: r = -0.37 (SEPRI1), r = -0.19 (SEPRI2)

### Interviewer Fixed Effects (Variance Decomposition)
[Script](scripts/09_interviewer_fe.R) | [Figure](figs/interviewer_fe.png)

The ICC is the share of variance attributed to interviewer names in a model with village and name random intercepts. The last column gives the increase in sample R² from adding names to village indicators, after excluding groups with fewer than five records (villages first, then names). Land here is log(1 + acres) for holdings above zero and below 100 acres.

| Variable | ICC (Interviewer) | R² Added After Village FE |
|----------|-------------------|---------------------------|
| Land (SEPRI1) | 4.1% | 3.4% |
| Land (SEPRI2) | 1.8% | 2.1% |
| **SC/ST (SEPRI1)** | **14.5%** | **10.5%** |
| **SC/ST (SEPRI2)** | **16.5%** | **8.9%** |
| OBC (SEPRI1) | 11.7% | 7.8% |
| OBC (SEPRI2) | 10.4% | 7.6% |

Interviewer names account for a larger variance share for SC/ST than for land. Names can be shared and household assignment can vary by neighborhood. The differences alone cannot identify interviewer behavior. Possible explanations include
- Caste boundaries are subjective (esp. OBC vs General)
- Non-random HH assignment within villages (caste-segregated hamlets)
- Differences in classification, recording or household assignment that require record-level follow-up

### Inference Robustness (Clustering Sensitivity)
[Script](scripts/10_inference_robustness.R) | [Figure](figs/inference_robustness.png)

With 193 village clusters across 13 states and highly unequal cluster sizes, proper clustering is critical.

| Regression | t(HC1) | t(Vill) | t(State) | p(Vill Boot) | p(State Boot) |
|------------|--------|---------|----------|--------------|---------------|
| Land ~ SC/ST | -54.27 | -5.87 | -3.64 | <0.001 | 0.005 |
| Has Land ~ SC/ST | -41.24 | -5.15 | -3.38 | <0.001 | 0.007 |
| SC/ST ~ Land | -55.29 | -6.77 | -4.33 | <0.001 | 0.007 |
| Has Land ~ OBC | 32.46 | 4.03 | 3.23 | <0.001 | 0.015 |
| Land ~ Hindu | 26.24 | 2.71 | 2.39 | 0.008 | 0.055 |
| Land ~ OBC | 29.43 | 3.17 | 2.11 | 0.001 | 0.068 |
| OBC ~ Land | 29.47 | 3.41 | 2.16 | 0.001 | 0.075 |
| Land ~ General | 15.16 | 1.74 | 1.06 | 0.096 | 0.325 |
| Land ~ Muslim | -20.50 | -1.95 | -1.61 | 0.062 | 0.209 |
| SC/ST ~ Hindu | 32.99 | 2.11 | 1.44 | 0.060 | 0.206 |
| Has Land ~ Hindu | 14.55 | 1.34 | 0.92 | 0.213 | 0.410 |

These unweighted regressions use complete responses for the variables in each row. Land is log(1 + agricultural acres), including zeros. Missing group responses are excluded from caste comparisons in scripts 09 and 10.

All 11 absolute HC1 statistics exceed 1.96. Seven village and four state bootstrap p-values fall below 0.05 (9,999 Webb draws, both seeds 42, fwildclusterboot 0.14.3). The land contrast by Hindu status is close to that cutoff and sensitive to simulation noise. The appropriate grouping depends on which observations share shocks.

### SHRUG Census Linkage
[Script](scripts/08_shrug_merge.R) | [Figure](figs/shrug_validation.png)

Only Uttar Pradesh overlaps SEPRI2 and the available local government directory (LGD) extracts. Of 90 village roster entries, 30 are in that state. Two share a serial and are excluded. Script 08 requires an exact district, a unique nearest village name within three edits, and unique census and SHRUG identifiers. It uses only Uttar Pradesh household records.

With the 2024 LGD file and SHRUG 2.2, 15 candidates remain (9 exact names, 4 one edit away, 2 two edits away). Across these candidates the correlation between survey counts and Census households is 0.99. The correlation between survey SC/ST household shares and Census SC/ST population shares is 0.93. The denominators differ. These selected comparisons cannot establish linkage accuracy or coverage elsewhere. Check candidates against local records before reuse.

## Reanalyses of replication data

Re-analysis of published papers using wild cluster bootstrap to assess inference robustness with few clusters.

### Jensenius (2015)
[Script](scripts/11_jensenius_replication.R) | [Figure](figs/jensenius_replication.png)

Re-analyzed "Development from Representation? A Study of Quotas for the Scheduled Castes in India" (AEJ:Applied, Vol. 7, No. 3, pp. 196-220) with wild cluster bootstrap. Unlike the published comparison matched on 1971 characteristics, script 11 compares raw means for SC-reserved and general constituencies. Six of the ten contrasts with absolute HC1 statistics above 1.96 have state bootstrap p-values above 0.05. These are descriptive differences and cannot identify the effect of reservation.

| Outcome | Coef | t(HC1) | t(State) | p(Boot) |
|---------|------|--------|----------|---------|
| % SC population | 7.7 | 17.5 | 6.9 | <0.001 |
| Literacy rate | -2.4 | -3.9 | -2.1 | 0.062 |
| Electricity in village | -2.6 | -2.6 | -2.2 | 0.070 |
| School in village | -1.1 | -2.6 | -2.4 | 0.018 |
| Literacy gap | -1.9 | -4.4 | -3.3 | 0.002 |
| Agri laborer gap | 1.3 | 3.5 | 2.8 | 0.008 |
| Agricultural laborers | 0.7 | 2.1 | 1.7 | 0.111 |
| Medical facility | -3.2 | -2.5 | -2.0 | 0.060 |
| Communication channel | -3.3 | -2.9 | -2.3 | 0.060 |
| Employment gap | 0.6 | 3.0 | 1.8 | 0.099 |
| Employment rate | 0.2 | 0.4 | 0.3 | 0.770 |

Scripts 11 and 12 use 9,999 Webb draws with both random generators seeded (42 and 999 respectively). Values near 0.05 remain sensitive to simulation noise.

### Munshi & Rosenzweig (2016)
[Script](scripts/12_munshi_rosenzweig_replication.R) | [Figure](figs/munshi_rosenzweig_replication.png)

Re-analyzed "Networks and Misallocation: Insurance, Migration, and the Rural-Urban Wage Gap" (AER, 2016). Script 12 fits the specifications below using the replication data. The reported bootstrap p-values come from this reanalysis.

Table 8a (15 state clusters):

| Specification | Coef | t(HC1) | t(State) | p(Boot) |
|--------------|------|--------|----------|---------|
| Outmig10 ~ own inc | 0.0000 | 1.3 | 3.3 | 0.095 |
| Outmig10 ~ jati inc | -0.0000 | -2.0 | -3.6 | 0.055 |
| Outmig5 ~ own inc | 0.0000 | 1.2 | 2.0 | 0.056 |
| Outmig5 ~ jati inc | -0.0000 | -1.4 | -2.5 | 0.031 |

Table 6 (148 caste clusters):

| Specification | Coef | t(HC1) | t(Caste) | p(Boot) |
|--------------|------|--------|----------|---------|
| Mig ~ own inc (1) | 0.006 | 2.2 | 3.2 | 0.061 |
| Mig ~ jati inc (1) | -0.016 | -6.9 | -3.8 | 0.014 |
| Mig ~ own inc (2) | 0.005 | 1.9 | 2.6 | 0.108 |
| Mig ~ jati inc (2) | -0.018 | -7.6 | -3.9 | 0.013 |
| Mig ~ own inc + vill FE | 0.002 | 0.8 | 0.7 | 0.515 |
| Mig ~ jati inc + vill FE | -0.017 | -1.4 | -1.5 | 0.172 |

The jati income coefficient is negative across the Table 6 specifications. With village fixed effects and the extra control, its bootstrap p-value is 0.172.

## Geographic Identifiers

**For linking to census/SHRUG:**

| Variable | Type | Notes |
|----------|------|-------|
| `state` | Numeric | Survey codes (10=Uttar Pradesh, Census 2011 code 9) |
| `district` | Numeric | REDS-internal codes (not census codes) |
| `village` | Numeric | REDS-internal codes (not census codes) |
| `village_name` | String | Available in Village-level files (SEPRI2/Village/) |

**Matching strategy:**
1. Crosswalk state codes before merging
2. Fuzzy match village names within state and district to LGD village names
3. Or use REDS documentation for district/village code crosswalk if available

## Scripts

| Script | Description | Output |
|--------|-------------|--------|
| `01_obs_per_village.R` | Village-level counts (clean_reds.csv) | `figs/obs_per_village_hist.png` |
| `02_obs_per_village_full.R` | Village/panchayat distributions | `figs/obs_per_village_full_hist.png`, `figs/obs_per_panchayat_full_hist.png` |
| `03_interviewer_analysis.R` | Interviewer patterns, times, durations | `figs/interviewer_time_analysis.png` |
| `04_data_quality.R` | Missing data, impossible values, duplicates | `figs/data_quality.png` |
| `05_temporal_patterns.R` | Fieldwork timeline, daily volume, rushing | `figs/temporal_patterns.png` |
| `06_interviewer_effects.R` | Heaping, caste distributions, quality | `figs/interviewer_effects.png` |
| `07_panel_attrition.R` | Panel attrition (SEPRI2 only) | `figs/panel_attrition.png` |
| `08_shrug_merge.R` | UP candidate links to SHRUG | `figs/shrug_validation.png`, `data/reds_shrug_matched.csv` |
| `09_interviewer_fe.R` | Interviewer fixed effects / variance decomposition | `figs/interviewer_fe.png` |
| `10_inference_robustness.R` | HC1 vs cluster SE comparison, wild bootstrap | `figs/inference_robustness.png` |
| `11_jensenius_replication.R` | Reanalysis of Jensenius (2015) with wild bootstrap | `figs/jensenius_replication.png` |
| `12_munshi_rosenzweig_replication.R` | Reanalysis of Munshi & Rosenzweig (2016) with wild bootstrap | `figs/munshi_rosenzweig_replication.png` |

## Dependencies

```r
library(haven)
library(dplyr)       # 1.1.1 or newer for join checks
library(purrr)
library(tibble)
library(broom)
library(dqrng)
library(tidyr)
library(ggplot2)
library(patchwork)
library(stringdist)  # for SHRUG fuzzy matching
library(lme4)        # for interviewer FE analysis
library(fixest)      # for fast FE estimation
library(fwildclusterboot)  # for wild cluster bootstrap
library(sandwich)    # for robust SEs
library(lmtest)      # for coefficient tests
```

## Usage

```bash
cd reds
Rscript scripts/02_obs_per_village_full.R
Rscript scripts/03_interviewer_analysis.R
Rscript scripts/04_data_quality.R
Rscript scripts/05_temporal_patterns.R
Rscript scripts/06_interviewer_effects.R
Rscript scripts/07_panel_attrition.R
Rscript scripts/08_shrug_merge.R  # requires ../quota/data/lgd/ and ../quota/data/shrug/
Rscript scripts/09_interviewer_fe.R
Rscript scripts/10_inference_robustness.R
```

Outputs saved to `figs/` and `data/`.
