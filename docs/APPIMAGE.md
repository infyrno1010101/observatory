# Standalone Linux build

The x86_64 AppImage bundles CPython, PySide6/Qt 6.12.0, shiboken6, psutil 7.2.2 and supporting shared libraries. No Python installation or pip command is needed on the destination machine. Graphics drivers and glibc remain system requirements.

Run `chmod +x Observatory-0.31.2-preview.4-x86_64.AppImage`, then open the file or run it from a terminal. If FUSE is unavailable, use `--appimage-extract-and-run`. To inspect or replace bundled libraries, use `--appimage-extract`; the ordinary shared libraries and Python runtime are under `squashfs-root/usr/observatory/_internal`. Replacing the AppImage does not remove your settings.

## Build

Build on Ubuntu 24.04 x86_64 with Python 3.12, libpython3.12, binutils, file, Qt's system graphics dependencies (including libgssapi-krb5-2), PyInstaller 6.22.3, PySide6-Essentials 6.12.0, PySide6-Addons 6.12.0 and psutil 7.2.2. Obtain appimagetool 1.9.1 from its official GitHub release, then run:

```bash
python tools/build_appimage.py --appimagetool /path/to/appimagetool-x86_64.AppImage --runtime-file /path/to/verified-runtime-x86_64 --work /tmp/observatory-appimage-build
```

The build uses the explicit release inventory and excludes private recordings, preferences, captures and development logs. PyInstaller collects Qt's runtime plugins and QML modules. The executable AppRun wrapper forwards application arguments and clears external Python path overrides.

The workflow pins appimagetool 1.9.1 and the dated AppImage runtime 20251108 by SHA-256. The runtime must be passed explicitly; the build refuses to replace an existing AppImage. This is not a claim of bit-for-bit reproducibility: apt packages and transitive pip dependencies can still change.

## Version-aware validation and releases

`VERSION`, validated through `release_package.version`, is the source of truth. PRs, main pushes and manual runs build and validate only. Version-tag pushes also stage the same tested artifact in a **draft** GitHub release. A tag must exactly equal `v` plus `VERSION`. Only that staging job has repository write permission, and its token is exposed only to the upload step. It never runs the downloaded executable or repository scripts.

All candidates pass unit tests, an exact runtime version check, offscreen software-renderer smoke tests for every bundled theme, and SHA-256 verification. A uniquely named, non-overwriting Actions artifact carries the tested bytes to the staging job. Published releases and duplicate asset names are rejected; uploads never use `--clobber`. A partial two-file upload requires explicit inspection and recovery; reruns do not replace assets automatically. Leave existing published assets unchanged.

The `appimage-release` environment is named in the workflow. Maintainers should configure its required reviewers and permitted protected tags in GitHub Settings; naming an environment does not activate protections. Protect version tags against modification/deletion. Actions are pinned to commit IDs; review and update those pins deliberately.

### Validate a change

```bash
actionlint .github/workflows/appimage.yml
python3 -m unittest discover -s tests
git diff --check
python3 -c 'from tools.appimage_checks import metadata; print(metadata(".", "branch", "main"))'
```

Check that a version bump changes the image name, a mismatching tag fails before building, and failed/empty smoke results fail validation. Published releases, existing image or checksum names, malformed checksums and corrupted downloads must fail without replacing anything. Normal branch/manual runs must skip release staging. The focused regression tests cover version and smoke gates; the workflow additionally checks the candidate manifest and draft assets.

### Release procedure

1. Merge changes, update `VERSION` and release notes for a new version, and get a successful main validation run on the intended commit.
2. Create and push an annotated tag matching that version:

   ```bash
   version="$(python3 -c 'from release_package import version; print(version("."))')"
   git tag -a "v$version" -m "Observatory $version"
   git push origin "v$version"
   ```

3. Review the tag build and approve staging if the environment requires review. The job creates or uses the matching draft and uploads the already-tested image and checksum. It does not publish the draft.
4. Download both files from the draft, then verify and test the exact candidate:

   ```bash
   gh release download "v$version" --repo infyrno1010101/observatory \
     --pattern "Observatory-$version-x86_64.AppImage*" --dir /tmp/observatory-release-review
   cd /tmp/observatory-release-review
   sha256sum -c "Observatory-$version-x86_64.AppImage.sha256"
   chmod +x "Observatory-$version-x86_64.AppImage"
   "./Observatory-$version-x86_64.AppImage" --appimage-extract-and-run
   ```

5. Verify all themes, live readings and GPU animation on a Wayland desktop. CI's offscreen software checks do not establish GPU performance. Finalize the notes and publish the draft. Mark prerelease versions as prereleases rather than Latest. Never move an existing version tag to repair a release; use a new version.

## Bundled component notices and sources

Observatory source and build script: https://github.com/infyrno1010101/observatory

- CPython (PSF license): https://www.python.org/downloads/source/
- Qt and PySide6/shiboken6 (LGPLv3/GPL or other module-specific licenses): https://www.qt.io/qt-for-python and https://download.qt.io/official_releases/qt/6.12/6.12.0/submodules/
- PySide6 sources: https://download.qt.io/official_releases/QtForPython/pyside6/PySide6-6.12.0-src/
- psutil (BSD-3-Clause): https://github.com/giampaolo/psutil/tree/release-7.2.2
- PyInstaller bootloader (GPL with distribution exception): https://pyinstaller.org/en/stable/license.html
- AppImage runtime (MIT): https://github.com/AppImage/type2-runtime
- Supporting Ubuntu shared-library source packages and copyright notices: https://packages.ubuntu.com/noble/

Qt libraries are dynamically linked and can be replaced in an extracted AppDir. The component authors retain their copyrights. Package metadata and available license files are included alongside the bundled libraries.
