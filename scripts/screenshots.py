#!/usr/bin/env python3
"""Take the App Store screenshots and frame them like the designed ones.

  scripts/screenshots.py capture iphone|ipad [--out DIR]
      Plays a match in the Simulator's Messages app (MarketingScreenshotTests)
      and saves its screenshots as DIR/raw/<device>/<name>.png. It uses a
      simulator of its own, "Coinflip Screenshots <device>", which it creates
      and erases each time, in dark mode at 9:41. The Simulator app is kept closed.

  scripts/screenshots.py compose [--out DIR] [--spec FILE]
      Frames the raw screenshots on the gradient, with a headline, as the
      pages in the spec say (scripts/screenshots/imessage.json by default),
      and writes them to fastlane/screenshots/<folder>/en-US with the names
      fastlane expects. Also writes DIR/preview.png, all pages side by side.

  scripts/screenshots.py preview [--out DIR]
      Records the Messages demo (scripts/demo.py record messages) on the
      iPhone simulator above and encodes it as an App Store app preview:
      DIR/preview/app-preview.mp4, 886x1920, 30 fps, H.264 with a silent
      AAC track, captioned. App Store Connect takes it by upload only:
      fastlane can't upload previews.

  scripts/screenshots.py all
      capture iphone, capture ipad, then compose.

DIR defaults to build/screenshots. Needs Xcode and ffmpeg.
"""
import argparse
import json
import os
import shutil
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import demo  # noqa: E402
from demo import DEVELOPER_DIR, run, suppress_simulator_app  # noqa: E402

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HERE = os.path.join(REPO, "scripts", "screenshots")
DEVICES = {
    # The device type each listing size is taken on.
    "iphone": "com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro-Max",
    "ipad": "com.apple.CoreSimulator.SimDeviceType.iPad-Pro-13-inch-M5-12GB",
}
TEST = "Simply Coinflip UITests/MarketingScreenshotTests/testMessagesScreenshots"
def simulator(device):
    """The udid of this script's own simulator for `device`, made if missing."""
    name = f"Coinflip Screenshots {device}"
    devices = json.loads(subprocess.check_output(
        ["xcrun", "simctl", "list", "devices", "available", "--json"]))["devices"]
    runtimes = sorted(key for key in devices if "SimRuntime.iOS-" in key)
    for key in runtimes:
        for d in devices[key]:
            if d["name"] == name:
                return d["udid"]
    runtime = runtimes[-1].rsplit(".", 1)[-1]
    return subprocess.check_output(["xcrun", "simctl", "create", name, DEVICES[device],
                                    f"com.apple.CoreSimulator.SimRuntime.{runtime}"], text=True).strip()


def prepare(udid):
    """A clean simulator that looks the same every time."""
    subprocess.run(["xcrun", "simctl", "shutdown", udid], capture_output=True)
    run(["xcrun", "simctl", "erase", udid])
    run(["xcrun", "simctl", "boot", udid])
    run(["xcrun", "simctl", "bootstatus", udid, "-b"], capture_output=True)
    run(["xcrun", "simctl", "ui", udid, "appearance", "dark"])
    run(["xcrun", "simctl", "status_bar", udid, "override", "--time", "9:41",
         "--dataNetwork", "wifi", "--wifiMode", "active", "--wifiBars", "3",
         "--cellularMode", "active", "--cellularBars", "4", "--operatorName", "",
         "--batteryState", "charged", "--batteryLevel", "100"])


def capture(args):
    os.environ.setdefault("DEVELOPER_DIR", DEVELOPER_DIR)
    out = os.path.abspath(args.out)
    work = os.path.join(out, "work", args.device)
    raw = os.path.join(out, "raw", args.device)
    shutil.rmtree(work, ignore_errors=True)
    os.makedirs(work)
    udid = simulator(args.device)
    derived = os.path.join(out, "DerivedData")
    xcodebuild = ["xcodebuild", "-project", "Simply Coinflip.xcodeproj", "-scheme", "Simply Coinflip",
                  "-destination", f"platform=iOS Simulator,id={udid}", "-derivedDataPath", derived]

    print(f"Setting up {args.device} simulator {udid}…", flush=True)
    prepare(udid)
    print("Building…", flush=True)
    with open(os.path.join(work, "build.log"), "w") as log:
        run(xcodebuild + ["build-for-testing"], cwd=REPO, stdout=log, stderr=subprocess.STDOUT)
    # The test only drives Messages, so xcodebuild wouldn't install the app.
    run(["xcrun", "simctl", "install", udid,
         os.path.join(derived, "Build", "Products", "Debug-iphonesimulator", "Simply Coinflip.app")])

    print("Taking screenshots…", flush=True)
    results = os.path.join(work, "results.xcresult")
    restore = suppress_simulator_app()
    try:
        env = dict(os.environ, TEST_RUNNER_MARKETING_SCREENSHOTS="1")
        with open(os.path.join(work, "test.log"), "w") as log:
            result = subprocess.run(xcodebuild + ["-parallel-testing-enabled", "NO", "test-without-building",
                                                  f"-only-testing:{TEST}", "-resultBundlePath", results],
                                    cwd=REPO, env=env, stdout=log, stderr=subprocess.STDOUT)
    finally:
        restore()
    if result.returncode != 0:
        sys.exit(f"The screenshot test failed; see {work}/test.log")

    exported = os.path.join(work, "attachments")
    run(["xcrun", "xcresulttool", "export", "attachments", "--path", results, "--output-path", exported],
        capture_output=True)
    shutil.rmtree(raw, ignore_errors=True)
    os.makedirs(raw)
    manifest = json.load(open(os.path.join(exported, "manifest.json")))
    for test in manifest:
        for attachment in test["attachments"]:
            # Named "<name>_<n>_<uuid>.png" after the attachment's name.
            name = attachment["suggestedHumanReadableName"].split("_")[0]
            if attachment["exportedFileName"].endswith(".png"):
                shutil.copy(os.path.join(exported, attachment["exportedFileName"]),
                            os.path.join(raw, f"{name}.png"))
    print("Saved", ", ".join(sorted(os.listdir(raw))), "to", raw)


def compose(args):
    out = os.path.abspath(args.out)
    spec = json.load(open(args.spec))
    dest = os.path.join(REPO, "fastlane", "screenshots", spec["folder"])
    run(["swift", os.path.join(HERE, "Compose.swift"), os.path.abspath(args.spec),
         os.path.join(out, "raw"), dest], env=dict(os.environ, DEVELOPER_DIR=os.environ.get("DEVELOPER_DIR", DEVELOPER_DIR)))
    # Every page of each size in a row, to check them together.
    for size in spec["sizes"]:
        count = sum(1 for page in spec["pages"] if size["device"] in page.get("devices", [size["device"]]))
        files = [os.path.join(dest, size["files"][0].replace("{n}", str(n))) for n in range(count)]
        preview = os.path.join(out, f"preview-{size['device']}.png")
        inputs = [arg for f in files for arg in ("-i", f)]
        run(["ffmpeg", "-v", "error", "-y", *inputs, "-filter_complex",
             f"hstack=inputs={len(files)},scale=-1:900" if len(files) > 1 else "scale=-1:900", preview])
        print("Preview:", preview)


# App previews must be 15 to 30 seconds.
PREVIEW_SIZE, PREVIEW_MAX = (886, 1920), 29.5


def preview(args):
    os.environ.setdefault("DEVELOPER_DIR", DEVELOPER_DIR)
    out = os.path.join(os.path.abspath(args.out), "preview")
    udid = simulator("iphone")
    print(f"Setting up iphone simulator {udid}…", flush=True)
    prepare(udid)
    # Messages' first launch on a fresh simulator keeps it so busy that the
    # screen recorder loses time, and the captions fall behind. Get it over with.
    run(["xcrun", "simctl", "launch", udid, "com.apple.MobileSMS"], capture_output=True)
    time.sleep(15)
    subprocess.run(["xcrun", "simctl", "terminate", udid, "com.apple.MobileSMS"], capture_output=True)
    demo.record(argparse.Namespace(platform="messages", out_dir=out, repo=REPO, udid=udid))
    encode_preview(os.path.join(out, "demo.mp4"), demo.read_events(out), os.path.join(out, "app-preview.mp4"))


def encode_preview(video, events, dest):
    """The demo, captioned, with its slow steps sped up, at App Store
    preview size, and a silent audio track, which App Store Connect needs."""
    platform = demo.PLATFORMS["messages"]
    times = dict((label, t) for label, t in events if label in ("start", "end"))
    t0, t1 = times["start"], times["end"]
    steps = [(label, t) for label, t in events if label not in ("start", "end")]
    width, height = PREVIEW_SIZE
    captions, pieces = [], [(0, steps[0][1] - t0, 1)]
    for i, (label, t) in enumerate(steps):
        until = steps[i + 1][1] if i + 1 < len(steps) else t1
        captions.append(f"drawtext=fontfile={demo.FONT}:text='{label}':enable='between(t,{t - t0:.2f},{until - t0:.2f})'"
                        f":x=(w-tw)/2:y=h-th-h/14:fontsize=w/17:fontcolor=white"
                        f":box=1:boxcolor=black@0.55:boxborderw=28")
        pieces.append((t - t0, until - t0, platform["speedup"].get(label, 1)))
    length = sum((end - start) / speed for start, end, speed in pieces)
    if length > PREVIEW_MAX:
        # Speed the whole thing up to fit.
        factor = length / PREVIEW_MAX
        pieces = [(start, end, speed * factor) for start, end, speed in pieces]
        length = PREVIEW_MAX
    filters = (captions + [demo.retime(pieces), "fps=30",
               f"scale={width}:{height}:force_original_aspect_ratio=increase:flags=lanczos",
               f"crop={width}:{height}", "format=yuv420p"])
    run(["ffmpeg", "-v", "error", "-y", "-ss", f"{t0:.2f}", "-t", f"{t1 - t0:.2f}", "-i", video,
         "-f", "lavfi", "-i", "anullsrc=channel_layout=stereo:sample_rate=44100",
         "-filter_complex", f"[0:v]{','.join(filters)}[v]", "-map", "[v]", "-map", "1:a",
         "-t", f"{length:.2f}", "-c:v", "libx264", "-profile:v", "high", "-crf", "16",
         "-maxrate", "10M", "-bufsize", "20M", "-c:a", "aac", "-b:a", "128k", "-movflags", "+faststart", dest])
    print(f"Wrote {dest} ({length:.1f}s)")
    if length < 15:
        print("App previews must be at least 15 seconds long")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command", required=True)
    c = sub.add_parser("capture")
    c.add_argument("device", choices=DEVICES)
    c.add_argument("--out", default=os.path.join(REPO, "build", "screenshots"))
    c.set_defaults(func=capture)
    c = sub.add_parser("compose")
    c.add_argument("--out", default=os.path.join(REPO, "build", "screenshots"))
    c.add_argument("--spec", default=os.path.join(HERE, "imessage.json"))
    c.set_defaults(func=compose)
    c = sub.add_parser("preview")
    c.add_argument("--out", default=os.path.join(REPO, "build", "screenshots"))
    c.set_defaults(func=preview)
    c = sub.add_parser("all")
    c.add_argument("--out", default=os.path.join(REPO, "build", "screenshots"))
    c.add_argument("--spec", default=os.path.join(HERE, "imessage.json"))
    c.set_defaults(func=lambda a: [capture(argparse.Namespace(device=d, out=a.out)) for d in DEVICES] and compose(a))
    args = parser.parse_args()
    args.func(args)


if __name__ == "__main__":
    main()
