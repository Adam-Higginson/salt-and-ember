"""Fetches the models Kimodo needs (about 25 GB); waits up to 12 hours for access to Llama 3.

    C:/Tools/kimodo/venv/Scripts/python.exe tools/kimodo/fetch_models.py

The steps before it are in docs/kimodo.md, "Installing it".
"""
import time

from huggingface_hub import HfApi, snapshot_download
from huggingface_hub.errors import GatedRepoError

LLAMA = "meta-llama/Meta-Llama-3-8B-Instruct"
for repo in ("nvidia/Kimodo-SOMA-RP-v1.2", "McGill-NLP/LLM2Vec-Meta-Llama-3-8B-Instruct-mntp",
             "McGill-NLP/LLM2Vec-Meta-Llama-3-8B-Instruct-mntp-supervised"):
    snapshot_download(repo)
    print("have", repo, flush=True)
last = ""
end = time.time() + 12 * 3600
while True:
    try:
        HfApi().auth_check(LLAMA)
        break
    except GatedRepoError as e:
        said = str(e).strip().splitlines()[-1][:250]
    except Exception as e:  # a network blip: try again
        said = type(e).__name__
    if said != last:
        print("waiting:", said, flush=True)
        last = said
    if time.time() > end:
        raise SystemExit("gave up waiting for Llama 3 access")
    time.sleep(120)
print("access granted, downloading", flush=True)
snapshot_download(LLAMA, allow_patterns=["*.json", "*.safetensors"], ignore_patterns=["original/*"])
print("have", LLAMA, flush=True)
