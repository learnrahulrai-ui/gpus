"""Download technical PDFs into a local study folder (not committed automatically)."""
from pathlib import Path
from urllib.request import Request, urlopen
import hashlib
import shutil

root = Path(__file__).resolve().parent
out = root / "pdfs-local"
out.mkdir(exist_ok=True)
results = []
for line in (root / "pdf-download-manifest.tsv").read_text(encoding="utf-8").splitlines():
    if not line.strip():
        continue
    number, url = line.split("\t", 1)
    target = out / (number + ".pdf")
    temporary = out / (number + ".part")
    try:
        with urlopen(Request(url, headers={"User-Agent": "TechnicalStudyArchive/1.0"}), timeout=45) as response:
            with temporary.open("wb") as handle:
                shutil.copyfileobj(response, handle)
        with temporary.open("rb") as handle:
            if b"%PDF-" not in handle.read(1024):
                raise ValueError("Response is not a PDF")
        temporary.replace(target)
        digest = hashlib.sha256(target.read_bytes()).hexdigest()
        result = f"{number}\tOK\t{target.stat().st_size}\t{digest}\t{url}"
    except Exception as exc:
        temporary.unlink(missing_ok=True)
        result = f"{number}\tFAILED\t{type(exc).__name__}: {exc}\t{url}"
    results.append(result)
    print(result, flush=True)
    (out / "download-results.tsv").write_text("\n".join(results)+"\n", encoding="utf-8")
