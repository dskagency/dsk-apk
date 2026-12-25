# GitHub Repository, APK Release & Website Download Setup

Your project is fully prepared for:
- **GitHub Repository:** `https://github.com/dskagency/dsk-agency-billing-app`
- **APK Workflow:** [`.github/workflows/build_apk.yml`](.github/workflows/build_apk.yml)
- **Download Page:** [`website/download/index.html`](website/download/index.html) (already wired to `dskagency/dsk-agency-billing-app`)
- **Official Logo:** `assets/images/dsk_logo.png` & `website/download/dsk_logo.png`

## Why Manual GitHub Sign-In Is Required

`gh auth status` currently shows GitHub CLI is signed in as **`abineshrajendiran`**, which does **not** have admin/push permission to the **`dskagency`** GitHub account (`dskagency/dskagency`).

To create `https://github.com/dskagency/dsk-agency-billing-app` and update `https://dskagency.github.io/dskagency/download/`, sign in to **`dskagency`** first:

```powershell
gh auth login
# Choose: GitHub.com -> HTTPS -> Login with a web browser -> sign in as dskagency
gh auth status
```

## Push Project & Trigger Real APK Release

From `c:\Users\acer\OneDrive\Desktop\DSK Bill Apk`:

```powershell
# 1. Create the new public repository under dskagency
gh repo create dskagency/dsk-agency-billing-app --public --source=. --remote=origin --push

# 2. Tag v1.0.0 to build and attach app-release.apk to GitHub Releases automatically
git tag v1.0.0
git push origin v1.0.0
```

Once the **Build Android Release APK** workflow completes in GitHub Actions:
- **Releases Page:** `https://github.com/dskagency/dsk-agency-billing-app/releases`
- **Direct APK Download URL:** `https://github.com/dskagency/dsk-agency-billing-app/releases/latest/download/app-release.apk`

## Publish the Download Page on `dskagency.github.io/dskagency/`

While signed into `dskagency`:

```powershell
gh repo clone dskagency/dskagency ..\dskagency-website
New-Item -ItemType Directory -Force -Path ..\dskagency-website\download
Copy-Item .\website\download\index.html ..\dskagency-website\download\index.html -Force
Copy-Item .\website\download\dsk_logo.png ..\dskagency-website\download\dsk_logo.png -Force
cd ..\dskagency-website
git add download\index.html download\dsk_logo.png
git commit -m "Add DSK Agency Billing App mobile download page"
git push origin main
```

Also add a link/button on your main `index.html` pointing to `./download/` labeled **DOWNLOAD DSK AGENCY BILLING APP** (keep your existing website intact).

Once deployed, open on Android Chrome:
**`https://dskagency.github.io/dskagency/download/`**
