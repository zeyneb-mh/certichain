import os
import sys
import tempfile
from pathlib import Path

_tmp = tempfile.mkdtemp()
os.environ["DATABASE_URL"] = f"sqlite:///{_tmp}/test.db"
os.environ["CHAIN_MODE"] = "mock"
os.environ["LLM_PROVIDER"] = "offline"
sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

# blockchain simulée dans un dossier temporaire
from app import config  # noqa: E402

config.BASE_DIR = Path(_tmp)
