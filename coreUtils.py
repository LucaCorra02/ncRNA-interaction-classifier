import os
import sys
import zipfile
import importlib

GROUP_TYPE = "lncRNA-snoRNA"   # Imposta il tuo gruppo
DATA_ROOT = "/content/drive/MyDrive/bioinf2026_project/data"    # Punta a Drive
WORK_DIR = "/content/drive/MyDrive/bioinf2026_project/work"     # Punta a Drive
NEG_RATIO = 1                 # 1, or 10 for the optional point (pairs_1to10.csv)
IN_COLAB = "google.colab" in sys.modules
PAIRS_PATH = os.path.join(DATA_ROOT, GROUP_TYPE, "pairs.csv" if NEG_RATIO == 1 else f"pairs_1to{NEG_RATIO}.csv")


def get_data_from_drive():
    # every notebook runs on its own Colab machine: to keep files between notebooks use Drive
    if IN_COLAB and (WORK_DIR.startswith("/content/drive") or DATA_ROOT.startswith("/content/drive")):
        drive = importlib.import_module("google.colab.drive")
        drive.mount("/content/drive", force_remount=True)

    # zip_path = os.path.join("/content", GROUP_TYPE + ".zip")
    zip_path = os.path.join("/content/drive/MyDrive/bioinf2026_project", GROUP_TYPE + ".zip")  # or drop the zip in the Files panel
    if not os.path.exists(PAIRS_PATH) and IN_COLAB:
        if os.path.exists(zip_path):
            zips = [zip_path]
        else:
            files = importlib.import_module("google.colab.files")
            print(f"Upload {GROUP_TYPE}.zip")
            zips = [name for name in files.upload() if name.endswith(".zip")]
        os.makedirs(DATA_ROOT, exist_ok=True)
        for name in zips:
            zipfile.ZipFile(name).extractall(DATA_ROOT)

    os.makedirs(WORK_DIR, exist_ok=True)
    assert os.path.exists(PAIRS_PATH), f"{PAIRS_PATH} not found: check GROUP_TYPE and the zip you uploaded"
    print(PAIRS_PATH, "found")