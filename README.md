# Mountain hydroclimatic stress analysis

Code and processed data used to analyse the Hydroclimatic Stress Index (HCSI) reconstruction and its instrumental and CMIP6 comparisons.

## Reproduce the analysis

The paired risk ratios are calculated in R (4.3.3, gbm 2.2.2). Run `Rscript scripts/06_paired_attribution.R` from the repository root to reproduce [the estimates and intervals](results/paired_attribution.csv). The separate Python comparison uses the versions in `requirements.txt`.

```r
install.packages(c("ggplot2", "jsonlite", "zoo", "gbm"))
```

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
Rscript scripts/run_all.R
```

The scripts write summary tables to `results/` and figures to `figures/`.

The four edited manuscript figures are stored as vector PDFs in `figures/final/`. They are the publication versions and are not overwritten by the plotting scripts.

## Repository contents

- `data/input/proxy_components.csv`: standardized proxy components used to calculate the HCSI.
- `data/input/hcsi.csv`: archived Composite_A and its uncertainty interval, used by scripts 02 and 03. This series differs from the attribution target.
- `data/input/instrumental_pyrenees.csv`: annual Pyrenean precipitation, temperature and vapour-pressure deficit.
- `data/input/spei12.csv`: annual 12-month SPEI series used for the independent validation.
- `data/input/climate_drivers.csv`: annual natural and external drivers used in the attribution models.
- `data/processed/cmip6_trajectories.csv`: regional CMIP6 analogue trajectories shown in the manuscript analysis.
- `scripts/01_hcsi_decomposition.R`: fixed-weight supply and demand decomposition, instrumental comparison, uncertainty estimates and sensitivity tests.
- `scripts/02_extreme_events.R`: dry-warm and cool-wet years based on the ±1.5 standard-deviation threshold.
- `scripts/03_cmip6_baseline.R`: common-baseline sensitivity test for the reconstruction and CMIP6 analogue.
- `scripts/04_make_figures.R`: figures based on the calculated results.
- `scripts/05_attribution_models.py`: linear and gradient-boosting models for the factual and resampled-forcing experiments.
- `scripts/README_attribution.md`: inputs, model settings, counterfactual experiments and outputs for the attribution analysis.
- `scripts/06_paired_attribution.R`: buffered cross-validation, paired counterfactual, risk ratios and sensitivity to proxy weights and exclusions.
- `scripts/run_all.R`: runs the R analyses and the Python model comparison.
- `figures/final/`: edited vector PDFs of the four manuscript figures.

## HCSI definition

Script 01 uses the following three-decimal approximation to the calibration weights for the component decomposition:

```text
supply = -0.291 × Z(precipitation)
demand = 0.419 × Z(Tmax)
       + 0.179 × Z(VPD JFMAM)
       + 0.111 × Z(VPD 5-year)
HCSI raw = supply + demand
```

Script 06 calculates the Eq1 reconstruction from the unrounded ratios of squared calibration correlations. The reported risk ratio of 10.6 used a different, archived set of coefficients. Neither set is fitted to post-1980 event probabilities.

## Attribution analysis

For 1980–2022, the estimated risk ratio for HCSI ≥ 1.5 SD is 10.6 (95% CI 7.3–13.4) for the archived target and 12.9 (7.7–17.6) for the calibration-weighted reconstruction. See [Attribution methods](scripts/README_attribution.md).

The Python script adapted from Ivan Alfaro’s `Script_ML_Python.py` compares linear regression and gradient boosting with shuffled years and refitted counterfactual models. Its predictions are not inputs to the paired risk ratios.

## Data provenance

The files in `data/input/` are processed inputs from the manuscript analysis. The source publications and data products are cited in the manuscript.
