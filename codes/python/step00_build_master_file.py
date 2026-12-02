"""
step00_build_master_file.py
---------------------------------------------------------------------------
Builds the analysis master file used by step01_import_clean_validate.m from
the public Pew Research Center ATP Wave 152 release.

Input  (download from Pew; not redistributed in this repository):
    W152_Aug24/ATP W152.csv
Output:
    ATP_W152_AI_Elections_Economy_Justice_Master.csv   (project root)

The master file keeps the 18 variables used in the analysis, unchanged.
Requirements: Python 3.9+, pandas
Run:  python codes/python/step00_build_master_file.py
---------------------------------------------------------------------------
"""
from pathlib import Path
import sys

import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / "W152_Aug24" / "ATP W152.csv"
MASTER = ROOT / "ATP_W152_AI_Elections_Economy_Justice_Master.csv"

VARIABLES = [
    "QKEY", "FORM_W152",
    "AIFUTRIMPCT_c_W152", "AIFUTRIMPCT_d_W152", "AIFUTRIMPCT_e_W152",
    "AI_HEARD_W152", "USEAI_W152", "CNCEXC_W152", "PERSBENHRM_W152", "TRSTAIPRS_W152",
    "F_AGECAT", "F_GENDER", "F_EDUCCAT2", "F_RACETHNMOD", "F_INC_TIER2",
    "F_PARTYSUM_FINAL", "F_IDEO",
    "WEIGHT_W152",
]


def main():
    if not RAW.exists():
        sys.exit(f"Pew file not found: {RAW}\n"
                 "Download ATP Wave 152 from Pew Research Center and place the CSV "
                 "in the W152_Aug24 folder (see W152_Aug24/README.md).")
    raw = pd.read_csv(RAW, dtype={"QKEY": str})
    missing = [v for v in VARIABLES if v not in raw.columns]
    if missing:
        sys.exit(f"Variables missing from the Pew file: {missing}")
    master = raw[VARIABLES]
    master.to_csv(MASTER, index=False)
    print(f"Wrote {MASTER} ({len(master):,} respondents, {len(VARIABLES)} variables)")
    print("Form counts:", master["FORM_W152"].value_counts().sort_index().to_dict())


if __name__ == "__main__":
    main()
