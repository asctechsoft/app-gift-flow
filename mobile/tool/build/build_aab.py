"""Build the Play Store bundle (product flavor, release). Run from anywhere:

    python tool/build/build_aab.py

Needs android/key.properties for the store key (see android/app/build.gradle.kts);
without it the bundle is signed with the debug key and Play will reject it.
"""
import os
import shutil
import subprocess
import sys

PROJECT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
os.chdir(PROJECT_DIR)
sys.path.insert(0, os.path.dirname(__file__))

import build_helper  # noqa: E402


SAMPLE_ADMOB_APP_ID = "ca-app-pub-3940256099942544~3347511713"


def admob_app_id():
    """App ID AdMob thật: biến môi trường ADMOB_APP_ID hoặc dòng ADMOB_APP_ID=... trong android/gradle.properties."""
    value = os.environ.get("ADMOB_APP_ID", "").strip()
    props = os.path.join("android", "gradle.properties")
    if not value and os.path.exists(props):
        for line in open(props, encoding="utf-8"):
            if line.strip().startswith("ADMOB_APP_ID="):
                value = line.split("=", 1)[1].strip()
    return value


def build_aab():
    app_id = admob_app_id()
    if not app_id or app_id == SAMPLE_ADMOB_APP_ID or "~" not in app_id:
        sys.exit("Thiếu AdMob App ID thật (ca-app-pub-XXXX~YYYY): đặt ADMOB_APP_ID=... trong android/gradle.properties "
                 "hoặc biến môi trường ADMOB_APP_ID. Không build bản store với App ID mẫu.")
    if not os.path.exists(os.path.join("android", "key.properties")):
        sys.exit("Thiếu android/key.properties (khóa ký store): bundle ký khóa debug sẽ bị Play từ chối.")
    os.environ["ORG_GRADLE_PROJECT_ADMOB_APP_ID"] = app_id  # gradle đọc qua findProperty("ADMOB_APP_ID")
    build = build_helper.Build()
    build_helper.bump_version(build)
    flutter = shutil.which("flutter")
    if not flutter:
        sys.exit("'flutter' not found in PATH")
    cmd = [
        flutter, "build", "appbundle", "--flavor", "product", "--release",
        "--build-name", build.version_name, "--build-number", build.build_number,
        # Google Sign-In cần Web client ID; thiếu thì nút đăng nhập Google không hoạt động.
        "--dart-define=GOOGLE_SERVER_CLIENT_ID=" + os.environ.get(
            "GOOGLE_SERVER_CLIENT_ID", "589252278901-39mqs38nko59hgab3qmj4vlsoaut8p8u.apps.googleusercontent.com"),
    ]
    print("Building AAB:", " ".join(cmd))
    if subprocess.run(cmd).returncode != 0:
        sys.exit("AAB build failed")
    folder = os.path.realpath(os.path.join("build", "app", "outputs", "bundle", "productRelease"))
    print(f"AAB ready: {folder}")


if __name__ == "__main__":
    build_aab()
