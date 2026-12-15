#!/usr/bin/env python3
"""Record the app on a simulator and compare recordings frame by frame.

  scripts/demo.py record ios|watchos|messages|pair OUT_DIR [--repo CHECKOUT] [--udid UDID]
      Runs DemoRecordingTests (which taps and swipes through the app) on a
      headless simulator while recording it. Writes demo.mp4, events.txt and
      a captioned demo.gif to OUT_DIR. The Simulator app is kept closed, so
      nothing takes over your screen. `messages` instead plays a match in
      the Simulator's Messages app, and `pair` plays one between two people
      side by side in the app's debug harness, on an iPad.

  scripts/demo.py compare BEFORE_DIR AFTER_DIR OUT_DIR
      For each demo step, writes a PNG with a row of frames from each
      recording (every 0.2s, from just before the step), BEFORE above AFTER.
      Use it to check that animations and timing still match.

  scripts/demo.py gif ios|watchos|messages|pair DIR
      Rebuilds DIR/demo.gif from an existing recording.

Needs Xcode and ffmpeg. To get a BEFORE recording, run `record` against a
checkout of main (e.g. a `git worktree`) with --repo.
"""
import argparse
import json
import os
import signal
import subprocess
import sys
import time

DEVELOPER_DIR = "/Applications/Xcode.app/Contents/Developer"
FONT = "/System/Library/Fonts/SFNS.ttf"
MONO_FONT = "/System/Library/Fonts/SFNSMono.ttf"
PLATFORMS = {
    "ios": dict(scheme="Simply Coinflip", destination="iOS Simulator", runtime="iOS",
                device="iPhone", ui_target="Simply Coinflip UITests", gif_width=320, caption_scale=22),
    "messages": dict(scheme="Simply Coinflip", destination="iOS Simulator", runtime="iOS",
                     device="iPhone", ui_target="Simply Coinflip UITests", gif_width=320, caption_scale=22,
                     test="MessagesDemoTests/testMessagesDemo", install="Simply Coinflip.app",
                     speedup={"Open Simply Coinflip from the + menu": 3, "Or start a match": 2.5}),
    "pair": dict(scheme="Simply Coinflip", destination="iOS Simulator", runtime="iOS",
                 device="iPad Pro 13", ui_target="Simply Coinflip UITests", gif_width=720, caption_scale=30,
                 crop="1640:1700:212:640",  # the two phones, in iPad Pro 13" pixels
                 test="MessagesDemoTests/testTwoPeopleDemo", speedup={"You start a match, taking turns": 3}),
    "watchos": dict(scheme="Simply Coinflip Watch App", destination="watchOS Simulator", runtime="watchOS",
                    device="Apple Watch", ui_target="Simply Coinflip Watch AppUITests", gif_width=280, caption_scale=18),
}
# xcodebuild otherwise opens the Simulator app (and steals focus) for UI tests.
SIM_APP_DEFAULT = ("com.apple.dt.xcodebuild", "IDELaunchSimulatorApplicationForTestSessions")


def run(cmd, **kwargs):
    return subprocess.run(cmd, check=True, **kwargs)


def pick_simulator(runtime, device):
    devices = json.loads(subprocess.check_output(
        ["xcrun", "simctl", "list", "devices", "available", "--json"]))["devices"]
    matches = [d["udid"] for key in sorted(devices) if f"SimRuntime.{runtime}-" in key
               for d in devices[key] if d["name"].startswith(device)]
    if not matches:
        sys.exit(f"No available {device} simulator")
    return matches[-1]


def suppress_simulator_app():
    """Sets the default for this run; returns a function that undoes it."""
    domain, key = SIM_APP_DEFAULT
    had = subprocess.run(["defaults", "read", domain, key], capture_output=True).returncode == 0
    if had:
        return lambda: None
    run(["defaults", "write", domain, key, "-bool", "NO"])
    return lambda: subprocess.run(["defaults", "delete", domain, key], capture_output=True)


def record(args):
    os.environ.setdefault("DEVELOPER_DIR", DEVELOPER_DIR)
    p = PLATFORMS[args.platform]
    out = os.path.abspath(args.out_dir)
    repo = os.path.abspath(args.repo)
    os.makedirs(out, exist_ok=True)
    udid = args.udid or pick_simulator(p["runtime"], p["device"])
    derived = os.path.join(out, "DerivedData")
    xcodebuild = ["xcodebuild", "-project", "Simply Coinflip.xcodeproj", "-scheme", p["scheme"],
                  "-destination", f"platform={p['destination']},id={udid}", "-derivedDataPath", derived]

    subprocess.run(["xcrun", "simctl", "boot", udid], capture_output=True)
    run(["xcrun", "simctl", "bootstatus", udid, "-b"], capture_output=True)
    subprocess.run(["xcrun", "simctl", "status_bar", udid, "override", "--time", "9:41",
                    "--batteryState", "charged", "--batteryLevel", "100"], capture_output=True)

    print(f"Building {p['scheme']} for {udid}…", flush=True)
    with open(os.path.join(out, "build.log"), "w") as log:
        run(xcodebuild + ["build-for-testing"], cwd=repo, stdout=log, stderr=subprocess.STDOUT)
    if "install" in p:
        # The test only drives Messages, so xcodebuild doesn't install the app
        # (and its extension) by itself.
        run(["xcrun", "simctl", "install", udid,
             os.path.join(derived, "Build", "Products", "Debug-iphonesimulator", p["install"])])

    restore = suppress_simulator_app()
    try:
        video = os.path.join(out, "demo.mp4")
        recorder = subprocess.Popen(["xcrun", "simctl", "io", udid, "recordVideo", "--codec=h264", "--force", video],
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        # Step times count from when the recorder says it has started, so
        # they match the video's own times.
        for line in recorder.stdout:
            if "Recording started" in line:
                break
        else:
            sys.exit("The simulator's screen recorder didn't start")
        start = time.time()
        time.sleep(2)
        print("Recording…", flush=True)
        env = dict(os.environ, TEST_RUNNER_DEMO_RECORDING="1")
        with open(os.path.join(out, "test.log"), "w") as log:
            result = subprocess.run(xcodebuild + ["-parallel-testing-enabled", "NO", "test-without-building",
                                                  f"-only-testing:{p['ui_target']}/{p.get('test', 'DemoRecordingTests/testDemoRecording')}"],
                                    cwd=repo, env=env, stdout=log, stderr=subprocess.STDOUT)
        time.sleep(1)
        stopped = time.time() - start
        recorder.send_signal(signal.SIGINT)
        recorder.communicate()
    finally:
        restore()
    if result.returncode != 0:
        sys.exit(f"Demo test failed; see {out}/test.log")

    events = []
    for line in open(os.path.join(out, "test.log")):
        _, marker, event = line.strip().partition("DEMO_EVENT|")
        if marker:
            label, stamp = event.split("|")
            events.append((label, round(float(stamp) - start, 3)))
    # On a busy simulator the video comes out shorter than the time it was
    # recording for, so map the clock onto it from both ends.
    recorded = float(subprocess.check_output(["ffprobe", "-v", "error", "-show_entries", "format=duration",
                                              "-of", "csv=p=0", video]))
    if stopped - recorded > 0.3:
        print(f"The video is {stopped - recorded:.1f}s shorter than the recording; matching the steps to it",
              flush=True)
        events = [(label, round(t * recorded / stopped, 3)) for label, t in events]
    events = sorted(set(events), key=lambda e: e[1])
    if not events:
        sys.exit(f"The demo test didn't run (no DEMO_EVENT lines); see {out}/test.log")
    with open(os.path.join(out, "events.txt"), "w") as f:
        f.writelines(f"{t}\t{label}\n" for label, t in events)
    make_gif(video, events, os.path.join(out, "demo.gif"), p)
    print(f"Wrote {out}/demo.gif")


def read_events(directory):
    events = []
    for line in open(os.path.join(directory, "events.txt")):
        t, label = line.rstrip("\n").split("\t")
        events.append((label, float(t)))
    if not events:
        sys.exit(f"No demo steps in {directory}/events.txt")
    return events


def gif(args):
    directory = os.path.abspath(args.dir)
    make_gif(os.path.join(directory, "demo.mp4"), read_events(directory),
             os.path.join(directory, "demo.gif"), PLATFORMS[args.platform])
    print(f"Wrote {directory}/demo.gif")


def make_gif(video, events, gif, platform):
    """Captions each step until the next one. Steps in the platform's
    `speedup` play faster, so slow typing or loading doesn't drag on."""
    times = dict((label, t) for label, t in events if label in ("start", "end"))
    t0, t1 = times["start"], times["end"]
    steps = [(label, t) for label, t in events if label not in ("start", "end")]
    captions, pieces = [], [(0, steps[0][1] - t0, 1)]
    for i, (label, t) in enumerate(steps):
        until = steps[i + 1][1] if i + 1 < len(steps) else t1
        captions.append(f"drawtext=fontfile={FONT}:text='{label}':enable='between(t,{t - t0:.2f},{until - t0:.2f})'"
                        f":x=(w-tw)/2:y=h-th-h/25:fontsize=w/{platform['caption_scale']}:fontcolor=white:box=1:boxcolor=black@0.6:boxborderw=12")
        pieces.append((t - t0, until - t0, platform.get("speedup", {}).get(label, 1)))
    filters = ([f"crop={platform['crop']}"] if "crop" in platform else []) + captions
    filters += [retime(pieces)] if any(speed != 1 for *_, speed in pieces) else []
    filters.append(f"fps=12,scale={platform['gif_width']}:-1:flags=lanczos")
    run(["ffmpeg", "-v", "error", "-y", "-ss", f"{t0:.2f}", "-t", f"{t1 - t0:.2f}", "-i", video,
         "-filter_complex", f"[0:v]{','.join(filters)},split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=bayer",
         gif])


def retime(pieces):
    """A setpts filter that plays each (start, end, speed) piece of the input
    at its speed. Simulator recordings only have a frame when the screen
    changes, so this keeps the input's timeline rather than cutting it up."""
    at, mapped = 0.0, []
    for start, end, speed in pieces:
        mapped.append((start, end, speed, at))
        at += (end - start) / speed
    expr = None
    for start, end, speed, at in reversed(mapped):
        here = f"{at:.3f}+(T-{start:.3f})/{speed}"
        expr = here if expr is None else f"if(lt(T,{end:.3f}),{here},{expr})"
    return f"setpts='({expr})/TB'"


def compare(args):
    os.makedirs(args.out_dir, exist_ok=True)
    before, after = read_events(args.before), read_events(args.after)
    for i, ((label, tb), (label_after, ta)) in enumerate(zip(before, after)):
        if label != label_after:
            sys.exit(f"Recordings have different steps: {label!r} vs {label_after!r}")
        if label in ("start", "end"):
            continue
        rows = []
        for name, directory, t in (("BEFORE", args.before, tb), ("AFTER", args.after, ta)):
            row = os.path.join(args.out_dir, f".{i}-{name}.png")
            vf = (f"fps=5,scale=110:-1,"
                  f"drawtext=fontfile={MONO_FONT}:text='%{{eif\\:t*1000-500\\:d}}ms':x=4:y=h-22:fontsize=14:fontcolor=yellow:box=1:boxcolor=black,"
                  f"tile=15x1,pad=iw+130:ih:130:0:black,"
                  f"drawtext=fontfile={MONO_FONT}:text='{name}':x=8:y=h/2:fontsize=20:fontcolor=white")
            run(["ffmpeg", "-v", "error", "-y", "-ss", f"{t - 0.5:.3f}", "-copyts", "-i", os.path.join(directory, "demo.mp4"),
                 "-vf", f"setpts=PTS-{t:.3f}/TB+0.5/TB,{vf}", "-frames:v", "1", row])
            rows.append(row)
        sheet = os.path.join(args.out_dir, f"{i:02d}-{label.replace(' ', '-')}.png")
        run(["ffmpeg", "-v", "error", "-y", "-i", rows[0], "-i", rows[1], "-filter_complex", "vstack", sheet])
        for row in rows:
            os.remove(row)
        print(f"Wrote {sheet}")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command", required=True)
    rec = sub.add_parser("record")
    rec.add_argument("platform", choices=PLATFORMS)
    rec.add_argument("out_dir")
    rec.add_argument("--repo", default=os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    rec.add_argument("--udid")
    rec.set_defaults(func=record)
    cmp_ = sub.add_parser("compare")
    cmp_.add_argument("before")
    cmp_.add_argument("after")
    cmp_.add_argument("out_dir")
    cmp_.set_defaults(func=compare)
    gif_ = sub.add_parser("gif")
    gif_.add_argument("platform", choices=PLATFORMS)
    gif_.add_argument("dir")
    gif_.set_defaults(func=gif)
    args = parser.parse_args()
    args.func(args)


if __name__ == "__main__":
    main()
