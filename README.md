# Artificial Intelligence and Institutional Legitimacy

Replication materials for:

> Fatima, M., & Ali, M. A. (2026). *Artificial Intelligence and Institutional Legitimacy: How Americans Evaluate AI's Effects on Elections, the Economy, and Criminal Justice.* Manuscript under review.

The study uses Pew Research Center's American Trends Panel (ATP) Wave 152 (August 12–18, 2024; Form 1, *n* = 2,701) to examine whether Americans expect artificial intelligence to have positive, mixed, negative, or uncertain effects on elections, the economy, and the criminal justice system, and which political, technological, and demographic factors shape those expectations. All estimates use the Pew weight `WEIGHT_W152`.

## Repository structure

```
codes/
  python/step00_build_master_file.py          Build analysis file from the Pew download
  step01_import_clean_validate.m              Import, recode, validate; Form 1 cohort
  step02_weighted_outcome_descriptives.m      Weighted outcome distributions (Table 2, Figure 1)
  step03_within_person_comparisons.m          Paired comparisons, correlations, profiles (Figure 2)
  step04_weighted_bivariate_analysis.m        Weighted cross-tabulations, Cramér's V (Table 3)
  step05_weighted_multinomial_models.m        Nested weighted multinomial models (Table 4)
  step06_adjusted_predicted_probabilities.m   Average marginal predictions
  step07_sensitivity_analysis.m               Unweighted, three-category, ordinal models
  step08_manuscript_figures.m                 Figures 1-5 (original, without CIs)
  python/step09_revision_analyses.py          Model 5 (general AI expectations), bootstrap CIs,
                                              robust SEs, gender sensitivity, MATLAB replication check
  python/step10_figures_with_ci.py            Figures 3-5 with bootstrap 95% CIs
output/                                       All aggregated results (CSV, XLSX, PNG, PDF, TIFF)
  manuscript_figures/                         Figures 1-5 from step08
  python_revision/                            Step 09 results and run log
  python_revision/figures/                    Figures 3-5 with CIs (used in the manuscript)
W152_Aug24/                                   Place the Pew data here (not included; see below)
```

## Data access

The Pew ATP Wave 152 data are **not redistributed** here, in line with Pew Research Center's terms of use. To reproduce the analysis:

1. Create a free account and download *American Trends Panel Wave 152* from Pew Research Center (https://www.pewresearch.org/datasets/).
2. Place the release files in `W152_Aug24/` so that `W152_Aug24/ATP W152.csv` exists.

Respondent-level files produced by the pipeline (the master file, the cleaned cohort, and fitted MATLAB model objects) are also excluded via `.gitignore`.

## Software

| Software | Version used | Needed for |
|---|---|---|
| MATLAB | R2024a, Statistics and Machine Learning Toolbox (`fitmnr`) | Steps 01–08 |
| Python | 3.14.7 (3.9+ should work) | Steps 00, 09, 10 |
| Python packages | numpy 2.5.5, pandas 3.1.2, matplotlib 3.11, pillow | see `requirements.txt` |

## Reproducing the results

From the repository root:

```bash
pip install -r requirements.txt
python codes/python/step00_build_master_file.py
```

Then, in MATLAB, run the scripts in order (each script locates the project root from its own location):

```matlab
run codes/step01_import_clean_validate.m
run codes/step02_weighted_outcome_descriptives.m
run codes/step03_within_person_comparisons.m
run codes/step04_weighted_bivariate_analysis.m
run codes/step05_weighted_multinomial_models.m
run codes/step06_adjusted_predicted_probabilities.m
run codes/step07_sensitivity_analysis.m
run codes/step08_manuscript_figures.m
```

Finally:

```bash
python codes/python/step09_revision_analyses.py --boot 1000 --seed 20241
python codes/python/step10_figures_with_ci.py
```

Step 09 needs the cleaned cohort from step 01 and the coefficients from step 05. With 1,000 bootstrap replicates it takes roughly 10–25 minutes on a standard laptop. The seed `20241` reproduces the reported intervals exactly.

## Correspondence between outputs and the manuscript

| Manuscript | Output |
|---|---|
| Table 1 | Weighted characteristics of the cleaned Form 1 cohort (step 01) |
| Table 2, Figure 1 | `Step02_Four_Category_Weighted_Distribution.csv` |
| Paired comparisons, Figure 2 | `Step03_*.csv` |
| Table 3 | `Step04_Bivariate_Association_Summary.csv` |
| Table 4 | `Step05_Full_Model_Coefficients.csv`, `Step05_Model_Fit_Summary.csv` |
| Adjusted probabilities | `Step06_All_Adjusted_Predicted_Probabilities.csv` |
| Sensitivity analyses | `Step07_*.csv` |
| Model 5, bootstrap CIs, robust SEs (Supplemental S5–S7) | `python_revision/Step09_*.csv` |
| Figures 3–5 (with CIs) | `python_revision/figures/` |

## Notes

- Outcome coding: positive (very or somewhat positive), mixed (equally positive and negative; reference), negative (somewhat or very negative), and "not sure". Refusals are missing.
- The public-use file has no strata, cluster, or replicate-weight variables; standard errors and bootstrap intervals are therefore approximations.
- The Python models reproduce every identified MATLAB Model 4 coefficient (maximum absolute difference < 10⁻⁶; see `Step09_Replication_Check_vs_MATLAB.csv`).

## License

Code is released under the MIT License (see `LICENSE`). Pew Research Center data remain subject to Pew's terms of use. Pew Research Center bears no responsibility for the analyses or interpretations presented here.

## Contact

Midhah Fatima, Department of International Relations, National Defence University, Islamabad, Pakistan (midhahf2005@gmail.com)
