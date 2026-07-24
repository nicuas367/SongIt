# GitHub Upload

## Repository

1. Create a new GitHub repository named `SongIt`.
2. From this project folder, run:

```powershell
git remote add origin https://github.com/YOUR_USER/SongIt.git
git branch -M main
git push -u origin main
```

Do not commit or upload:
- `.godot/`
- `.import/`
- `export_credentials.cfg`
- private keystores
- passwords or API keys

## Release

If GitHub CLI is installed and authenticated:

```powershell
gh release create v0.13.0 `
  dist/SongIt-windows.zip `
  dist/SongIt-android.apk `
  --title "Song it Prototype v0.13.0" `
  --notes "Playable Windows and Android builds. Godot is not required."
```

If GitHub CLI is not available:

1. Open the GitHub repository in a browser.
2. Go to Releases.
3. Create a new release named `Song it Prototype v0.13.0`.
4. Upload:
   - `dist/SongIt-windows.zip`
   - `dist/SongIt-android.apk`
5. Publish the release.
