import argparse
import json
import os
import sys
import time
import urllib.parse
import urllib.request
import jwt
import requests

sys.stdout.reconfigure(encoding='utf-8')

DEFAULT_KEY_PATH = os.environ.get(
    "GOOGLE_PLAY_SERVICE_ACCOUNT_JSON",
    os.path.join(os.path.expanduser("~"), "Downloads", "prende-3dd30-e5aab36c257d.json"),
)
DEFAULT_AAB_PATH = os.path.abspath(
    os.path.join(
        os.path.dirname(__file__),
        "..",
        "app",
        "build",
        "app",
        "outputs",
        "bundle",
        "release",
        "app-release.aab",
    )
)

parser = argparse.ArgumentParser(description="Upload Minesweeper AAB to Google Play Internal Testing")
parser.add_argument("--aab", default=DEFAULT_AAB_PATH, help="Path to the release .aab file")
parser.add_argument("--key", default=DEFAULT_KEY_PATH, help="Path to Google Play Service Account JSON key")
parser.add_argument("--pkg", default="com.sendallc.minesweeper", help="Android package name")
# Las notas van POR BUILD. Antes estaban escritas aquí dentro con lo que traía
# la 14, y cualquier subida posterior se las habría colgado a otro binario.
parser.add_argument("--notes-es", help="Novedades de ESTA build (es-419); sin ella, solo la versión")
parser.add_argument("--notes-en", help="What's new in THIS build (en-US); without it, just the version")
args = parser.parse_args()

KEY_PATH = args.key
PKG = args.pkg
AAB_PATH = os.path.abspath(args.aab)

# El nombre de versión sale del AAB archivado (minesweeper-<versión>-<build>.aab)
# o, si se sube el de app/build, del pubspec. Estuvo escrito a mano como «1.0.0»
# hasta la 21 (17-12-2026), que es la 1.0.1: la release y sus notas habrían
# dicho una versión que el binario no es.
import re
_m = re.match(r"minesweeper-(\d+\.\d+\.\d+)-\d+\.aab$", os.path.basename(AAB_PATH))
if _m:
    VERSION_NAME = _m.group(1)
else:
    _pubspec = os.path.join(os.path.dirname(__file__), "..", "app", "pubspec.yaml")
    with open(_pubspec, encoding="utf-8") as _f:
        VERSION_NAME = re.search(r"^version:\s*([\d.]+)\+", _f.read(), re.M).group(1)

if not os.path.isfile(AAB_PATH):
    print(f"Error: AAB not found at {AAB_PATH}!")
    sys.exit(1)

if not os.path.isfile(KEY_PATH):
    print(
        f"Error: Service account key not found at {KEY_PATH}!\n"
        "Pass --key /path/to/key.json or set GOOGLE_PLAY_SERVICE_ACCOUNT_JSON."
    )
    sys.exit(1)

print(f"Starting upload process for {PKG}...")
with open(KEY_PATH) as f:
    key = json.load(f)

now = int(time.time())
claims = {
    "iss": key["client_email"],
    "scope": "https://www.googleapis.com/auth/androidpublisher",
    "aud": key["token_uri"],
    "iat": now,
    "exp": now + 3600,
}
assertion = jwt.encode(claims, key["private_key"], algorithm="RS256")
data = urllib.parse.urlencode({
    "grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer",
    "assertion": assertion,
}).encode()
token_resp = json.loads(urllib.request.urlopen(urllib.request.Request(key["token_uri"], data=data), timeout=30).read())
token = token_resp["access_token"]
print("✓ OAuth token acquired")

BASE = f"https://androidpublisher.googleapis.com/androidpublisher/v3/applications/{PKG}"
UP = f"https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications/{PKG}"
headers = {"Authorization": f"Bearer {token}"}

# 1. Create edit
r = requests.post(f"{BASE}/edits", headers=headers, json={})
if r.status_code not in (200, 201):
    print("Error creating edit:", r.status_code, r.text)
    sys.exit(1)
eid = r.json()["id"]
print(f"✓ Edit created: {eid}")

try:
    # 2. Upload bundle
    size_mb = os.path.getsize(AAB_PATH) / (1024 * 1024)
    print(f"Uploading {AAB_PATH} ({size_mb:.1f} MB)...")
    upload_url = f"{UP}/edits/{eid}/bundles?uploadType=media"
    upload_headers = {
        "Authorization": f"Bearer {token}",
        "Content-Type": "application/octet-stream",
    }
    with open(AAB_PATH, "rb") as f:
        up_res = requests.post(upload_url, headers=upload_headers, data=f, timeout=600)
    
    if up_res.status_code not in (200, 201):
        raise RuntimeError(f"Error uploading bundle: {up_res.status_code} {up_res.text}")
    
    bundle_data = up_res.json()
    version_code = bundle_data.get("versionCode")
    sha1 = bundle_data.get("sha1")
    print(f"✓ Bundle uploaded successfully: versionCode={version_code}, sha1={sha1}")
    
    # 3. Assign to internal track
    track_body = {
        "track": "internal",
        "releases": [
            {
                "name": f"{VERSION_NAME} ({version_code})",
                "versionCodes": [str(version_code)],
                "status": "completed",
                "releaseNotes": [
                    {
                        "language": "es-419",
                        "text": f"Buscaminas {VERSION_NAME} ({version_code})"
                        + (f":\n{args.notes_es}" if args.notes_es else ""),
                    },
                    {
                        "language": "en-US",
                        "text": f"Minesweeper {VERSION_NAME} ({version_code})"
                        + (f":\n{args.notes_en}" if args.notes_en else ""),
                    }
                ]
            }
        ]
    }
    t_res = requests.put(f"{BASE}/edits/{eid}/tracks/internal", headers=headers, json=track_body)
    if t_res.status_code not in (200, 201):
        raise RuntimeError(f"Error updating internal track: {t_res.status_code} {t_res.text}")
    print("✓ Configured internal track")
    
    # 4. Commit edit
    print("Committing edit to Google Play Console...")
    commit_res = requests.post(f"{BASE}/edits/{eid}:commit", headers=headers)
    if commit_res.status_code not in (200, 201):
        raise RuntimeError(f"Error committing edit: {commit_res.status_code} {commit_res.text}")
    print(f"🎉 Edit committed successfully! Minesweeper {VERSION_NAME} ({version_code}) is live on Internal Testing!")

except Exception as e:
    print(f"\nERROR: {e}")
    print("Deleting edit...")
    requests.delete(f"{BASE}/edits/{eid}", headers=headers)
    sys.exit(1)
