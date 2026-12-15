# Attribution analysis

## Paired risk ratios in R

Run `Rscript scripts/06_paired_attribution.R`. The script reads `proxy_components.csv` and `climate_drivers.csv` and writes `results/paired_attribution.csv`. The four components are tree-ring width, maximum latewood density, lake calcite thickness and cave oxygen isotopes, in that order.

- Archived: coefficients −0.24, +0.38, +0.12 and +0.24 before standardization. The script checks the reconstructed series against Composite_z_clipped and uses that stored target for the fit.
- Equal, Raw_r2 and Detrended_r2 use equal magnitudes or squared correlations from the original or linearly detrended calibration pairs. Those correlations are stored in the script; raw calibration pairs are not distributed here. Exclusions retain the relative archived coefficients of the remaining proxies.

The CSV reports the original signed coefficients for the reference and exclusion tests. Normalizing by the sum of absolute weights before final standardization leaves the index unchanged. Each index has zero mean and unit sample standard deviation over 1602–2022. The model uses log(1 + volcanic forcing) scaled to [−1, 1] and replaces missing solar values with the pre-1900 median. Twenty folds hold out five-year blocks with a five-year buffer. Each fold uses one fitted gradient-boosting model for both predictions.

During 1980–2022 the counterfactual replaces greenhouse-gas and aerosol forcing together using circular five-year blocks from 1602–1899. All other predictors retain their historical values. Each of 4,000 paired simulations adds the same resampled pre-1900 out-of-fold residuals to both predictions. RR divides the historical mean annual probability of HCSI ≥ 1.5 SD by the counterfactual probability over the same 43 years. The 95% intervals use 4,000 paired circular five-year block bootstrap samples of annual probabilities. They do not include uncertainty across weighting schemes. Without MXD, cross-validated R² is negative; that RR is diagnostic only.

`paired_annual.csv` gives annual probabilities and `paired_controls.csv` reports tests with extensions set to zero, fitting through 2002, evaluation through 2002, selected predictors omitted and individual forcing substitutions. Only the extension test sets each contribution to zero after its final proxy year (2015, 2020, 2002 and 2013, respectively), retaining the original scale.

## Separate Python comparison

The following sections describe `05_attribution_models.py`, developed from `Script_ML_Python.py` by Ivan Alfaro.

## Inputs

The response variable is the standardized HCSI reconstruction. The predictors are the North Atlantic Oscillation, Atlantic Multidecadal Oscillation, El Niño–Southern Oscillation, total solar irradiance, well-mixed greenhouse-gas forcing, volcanic forcing and anthropogenic aerosol forcing. Input series are read from `data/input/climate_drivers.csv` and `data/input/proxy_components.csv`.

Volcanic forcing is represented by the annual value plus lagged contributions from the following three years, weighted by 0.7, 0.5 and 0.3. Aerosol values after 2019 are held at the 2019 value.

## Models and cross-validation

The script compares linear regression with gradient-boosting regression. Model performance is evaluated using 20-fold shuffled cross-validation with a fixed random seed of 42. Predictions for each year are generated only when that year belongs to the held-out fold.

The gradient-boosting model uses 100 estimators, a learning rate of 0.1, maximum tree depth of 3, subsampling of 0.8 and a maximum-feature fraction of 0.8. Python package versions are specified in `requirements.txt`.

## Counterfactual experiments

Two counterfactual experiments are evaluated from 1901 onwards:

1. Greenhouse-gas and aerosol values are independently sampled from their values during 1602–1900.
2. Greenhouse-gas values are sampled from 1602–1900 while aerosol forcing retains its observed history.

The climate modes, solar forcing and volcanic forcing retain their historical values. Models are refitted for each factual and counterfactual predictor set using the same cross-validation structure.

## Outputs

`results/attribution_predictions.csv` contains the observed HCSI and out-of-fold predictions from the linear and gradient-boosting models for the factual and counterfactual experiments.

`results/attribution_model_metrics.json` contains the mean fold-level R², mean-squared error and mean absolute error for each model and experiment.

The script generates prediction series and cross-validation statistics. It does not calculate event probabilities, confidence intervals or risk ratios.
