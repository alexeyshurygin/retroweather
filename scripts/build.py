#!/usr/bin/env python3
"""Build RetroWeather with free Open-Meteo data or run the Connect IQ tests."""

import argparse
import getpass
import json
import os
from pathlib import Path
import re
import shutil
import signal
import socket
import subprocess
import sys
import tempfile
import time
from urllib.parse import urlsplit
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
LOCAL = ROOT / ".local"
BUILD = ROOT / "build"
UNITS = {"auto": 0, "metric": 1, "imperial": 2}
PRESSURE_UNITS = {"mmhg": 0, "hpa": 1, "inhg": 2}
DEVICES = [p.attrib["id"] for p in ET.parse(ROOT / "manifest.xml").iterfind(".//{*}product")]
TIMING_DEVICES = ("fr935", "fr965")
SUFFIX = ".bat" if os.name == "nt" else ""
# Keep the private beta updatable without changing the public app's identity.
BETA_APP_ID = "c2a11e8347e8407e905fc3b886a500bc"
TEST_APP_ID = "e553bee0ace54cf4868dff0dab2afee4"
TIMING_APP_ID = "0f9316df463f454383bf5292395475ae"
BENCHMARK_APP_ID = "c965ad533fdd4197a1a792f130623af4"


def sdk_bin():
    """Find the SDK Manager selection, a local SDK, or an SDK on PATH."""
    home = Path.home()
    candidates = []
    if os.getenv("CIQ_HOME"):
        candidates.append(Path(os.environ["CIQ_HOME"]).expanduser())
    candidates.append(LOCAL / "garmin/sdk")
    for parent in [home / "Library/Application Support/Garmin/ConnectIQ",
                   home / ".Garmin/ConnectIQ", home / "AppData/Roaming/Garmin/ConnectIQ"]:
        cfg = parent / "current-sdk.cfg"
        if cfg.is_file():
            candidates.append(Path(cfg.read_text().strip()))
    executable = "monkeyc" + SUFFIX
    for candidate in candidates:
        for folder in [candidate / "bin", candidate]:
            if (folder / executable).is_file():
                return folder.resolve()
    if shutil.which(executable):
        return Path(shutil.which(executable)).resolve().parent
    sys.exit("Install the Connect IQ SDK and device profiles, or set CIQ_HOME to the SDK directory.")


def signing_key():
    if os.getenv("CIQ_DEVELOPER_KEY"):
        path = Path(os.environ["CIQ_DEVELOPER_KEY"]).expanduser().resolve()
        if not path.is_file():
            sys.exit("CIQ_DEVELOPER_KEY must point to an existing PKCS#8 DER signing key.")
        return path
    LOCAL.mkdir(mode=0o700, exist_ok=True)
    path = LOCAL / "developer_key.der"
    if not path.exists():
        pem = subprocess.check_output(["openssl", "genrsa", "4096"])
        der = subprocess.check_output(["openssl", "pkcs8", "-topk8", "-inform", "PEM",
                                       "-outform", "DER", "-nocrypt"], input=pem)
        with path.open("xb") as out:
            out.write(der)
        print("Created .local/developer_key.der. Keep this signing key private and back it up.")
    return path


def options(args):
    # Never use the provider credential for another host, or pass either
    # environment secret to the compiler or simulator.
    key = os.environ.pop("ACCUWEATHER_API_KEY", "").strip()
    token = os.environ.pop("WEATHER_RELAY_TOKEN", "").strip()
    common = {"demo": args.demo, "units": UNITS[args.units], "city": args.city,
              "pressureUnit": PRESSURE_UNITS[args.pressure_unit]}
    if not args.accuweather:
        point = "" if args.latitude is None else f"{args.latitude:.2f},{args.longitude:.2f}"
        if args.benchmark:
            point = "benchmark"
        return {**common, "coordinates": point}
    if args.test:
        key = ""
    elif not args.relay_url:
        path = LOCAL / "accuweather.key"
        if not key and path.is_file():
            key = path.read_text(encoding="utf-8").strip()
        if not key and sys.stdin.isatty():
            key = getpass.getpass("AccuWeather API key (hidden, not saved): ").strip()
        if not re.fullmatch(r"[!-~]{1,160}", key):
            sys.exit("Save only your AccuWeather API key in .local/accuweather.key "
                     "or set ACCUWEATHER_API_KEY. No build was created.")
    if args.relay_url:
        path = LOCAL / "relay.token"
        if not token and path.is_file():
            token = path.read_text(encoding="utf-8").strip()
        if not re.fullmatch(r"[a-zA-Z0-9_-]{32,160}", token):
            sys.exit("Set WEATHER_RELAY_TOKEN or .local/relay.token to a private relay token.")
        if token == key:
            sys.exit("Use an independent relay token, separate from the AccuWeather key.")
    else:
        token = ""
    return {**common, "apiKey": "" if args.relay_url else key, "locationKey": args.location_key,
            "relayUrl": args.relay_url, "relayToken": token}


def compile_widget(args, sdk, settings):
    key = signing_key()
    mode = ""
    if args.test:
        mode = "tests/accuweather" if args.accuweather else "tests"
    elif args.benchmark:
        mode = "benchmark"
    elif args.relay_url:
        mode = "relay"
    elif args.accuweather:
        mode = "private"
    elif args.demo:
        mode = "demo"
    elif args.latitude is not None:
        mode = "fixed"
    if args.timing:
        mode = Path("timing") / mode
    beta = args.package == "beta"
    if beta and args.timing:
        package_name = "RetroWeatherLab.iq"
        destination = BUILD / "timing" / "beta"
    else:
        package_name = "RetroWeatherBeta.iq" if beta else "RetroWeather.iq"
        destination = BUILD / args.package if args.package else BUILD / mode / args.device
    destination.mkdir(parents=True, exist_ok=True)
    # monkeyc writes settings JSON, generated resources and debugging metadata
    # alongside its output. Only the signed program should leave this directory.
    with tempfile.TemporaryDirectory(dir=BUILD) as tmp:
        work = Path(tmp)
        overlay = work / "overrides"
        overlay.mkdir()
        resources = "resources-accuweather" if args.accuweather else "resources-openmeteo"
        xml = ET.parse(ROOT / resources / "settings/properties.xml")
        for prop in xml.getroot():
            value = settings[prop.attrib["id"]]
            prop.text = str(value).lower() if isinstance(value, bool) else str(value)
        xml.write(overlay / "properties.xml", encoding="utf-8", xml_declaration=True)
        jungle = work / "private.jungle"
        config = "base.resourcePath = $(base.resourcePath);overrides\n"
        projects = ["monkey.jungle"]
        if args.accuweather:
            projects.append("accuweather.jungle")
        if args.test or beta or args.timing or args.benchmark:
            # Keep experiments, tests and the private beta out of the live
            # widget's settings and cache. Only modify a temporary project.
            ET.register_namespace("iq", "http://www.garmin.com/xml/connectiq")
            manifest = ET.parse(ROOT / "manifest.xml")
            application = manifest.find("{*}application")
            application.set("id", BETA_APP_ID if beta else TEST_APP_ID)
            if args.benchmark:
                application.set("id", BENCHMARK_APP_ID)
                application.set("entry", "BenchmarkApp")
                # Benchmark the full widget, skipping the glance entry point.
                config += "fr965.excludeAnnotations = $(fr965.excludeAnnotations);glanceEntry\n"
            elif args.timing:
                application.set("id", TIMING_APP_ID)
                application.set("entry", "TimingApp")
                if beta:
                    # Export the same standalone Lab as the USB build. Only
                    # the two watches tested with the timing view belong here.
                    products = application.find("{*}products")
                    for product in list(products):
                        if product.get("id") not in TIMING_DEVICES:
                            products.remove(product)
            elif beta:
                application.set("entry", "BetaApp")
            manifest.write(work / "manifest.xml", encoding="utf-8")
            for name in projects:
                shutil.copyfile(ROOT / name, work / name)
            projects = [str((work / name).relative_to(ROOT)) for name in projects]
            for folder in [ROOT / "tests", *ROOT.glob("source*"), *ROOT.glob("resources*")]:
                if folder.is_dir():
                    shutil.copytree(folder, work / folder.name)
            if args.timing or args.benchmark:
                shutil.copyfile(ROOT / "scripts/timing/Timing.mc", work / "source/Timing.mc")
                if args.benchmark:
                    shutil.copyfile(ROOT / "scripts/timing/Benchmark.mc", work / "source/Benchmark.mc")
                for folder in ("resources", "resources-fr965"):
                    path = work / folder / "strings/strings.xml"
                    strings = ET.parse(path)
                    name = "RetroWeather Bench" if args.benchmark else "RetroWeather Lab"
                    strings.find("./string[@id='AppName']").text = name
                    strings.write(path, encoding="utf-8")
            elif beta:
                # The ordinary beta keeps its ID, settings, cache and glance.
                # Add a timing menu only on the two watches under test.
                for group, sources in (("measured", ("Timing.mc", "Beta.mc")),
                                       ("basic", ("BasicBeta.mc",))):
                    (work / group).mkdir()
                    for filename in sources:
                        shutil.copyfile(ROOT / "scripts/timing" / filename, work / group / filename)
                for device in DEVICES:
                    group = "measured" if device in TIMING_DEVICES else "basic"
                    config += f"{device}.sourcePath = $({device}.sourcePath);{group}\n"
        jungle.write_text(config)
        projects.append(str(jungle.relative_to(ROOT)))
        # A store export signs all the hardware variants in the manifest.
        # The .iq contains their settings, so no per-watch JSON is emitted.
        program = work / (package_name if args.package else "WEATHER.prg")
        target = ["-e"] if args.package else ["-d", args.device]
        command = [sdk / ("monkeyc" + SUFFIX), *target, "-f",
                   ";".join(projects), "-o", program, "-y", key,
                   "-w", "-O", "3z", "-t" if args.test else "-r"]
        result = subprocess.run(command, cwd=ROOT, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, text=True)
        output = result.stdout
        for secret in (settings.get("apiKey"), settings.get("relayToken")):
            if secret:
                output = output.replace(secret, "[redacted]")
        print(output.rstrip())
        if result.returncode or not program.is_file():
            sys.exit("Connect IQ build failed.")
        if not args.package:
            actual = json.loads((work / "WEATHER-settings.json").read_text())["settings"]
            visible = {k: v for k, v in settings.items() if k not in ("relayUrl", "relayToken")}
            if {s["key"]: s["defaultValue"] for s in actual} != visible:
                sys.exit("Compiler output did not match the selected widget settings.")
        program.chmod(0o600)
        filename = "WXTIME.PRG" if args.timing else "WEATHER.PRG"
        if args.benchmark:
            filename = "WXBENCH.PRG"
        final = program.replace(destination / (package_name if args.package else filename))
    name = "Connect IQ " + args.package.title() if args.package else args.device
    print(f"{name}  {final.relative_to(ROOT)}  ({final.stat().st_size:,} bytes)", flush=True)
    if beta and args.timing:
        print("Use a separate 'Beta App' listing for RetroWeather Lab (935 and 965).")
    elif beta:
        print("Select 'Beta App' on Garmin's upload page to keep this listing private.")
    if settings.get("apiKey"):
        print("This file includes your API key. Install it only on your own watch.")
    if args.relay_url:
        print("This file includes your relay token. Install it only on your own watch.")
    return final


def simulator_ready():
    # The SDK uses localhost port 1234 for monkeydo.
    if shutil.which("lsof"):
        return subprocess.run(["lsof", "-nP", "-iTCP:1234", "-sTCP:LISTEN"],
                              capture_output=True).returncode == 0
    with socket.socket() as sock:
        return sock.connect_ex(("127.0.0.1", 1234)) == 0


def run_benchmark(cmd, folder):
    # monkeydo stays attached to the widget. Stop our own launcher when
    # the measured sequence ends so subsequent runs can start immediately.
    log = Path(folder) / "timings.log"
    with log.open("wb") as output:
        launcher = subprocess.Popen(cmd, stdout=output, stderr=subprocess.STDOUT,
                                    start_new_session=True)
        try:
            deadline = time.monotonic() + 45
            while time.monotonic() < deadline:
                result = log.read_text(errors="replace")
                if launcher.poll() is not None or any(marker in result for marker in (
                        "Benchmark complete", "Invalid fixture", "Error:", "app crash")):
                    break
                time.sleep(0.1)
        finally:
            if launcher.poll() is None:
                if os.name == "posix":
                    os.killpg(launcher.pid, signal.SIGTERM)
                else:
                    launcher.terminate()
                launcher.wait(timeout=10)
    result = log.read_text(errors="replace")
    print(result.rstrip())
    if "Benchmark complete" not in result or "Error:" in result:
        sys.exit("The simulator did not finish the benchmark.")


def run_simulator(sdk, program, args):
    # Use a fresh simulator for tests when possible, without stopping a user's session.
    process = None
    with tempfile.TemporaryDirectory(dir=BUILD) as tmp:
        try:
            if not simulator_ready():
                simulator = sdk / ("simulator.exe" if os.name == "nt" else "simulator")
                if sys.platform == "darwin":
                    simulator = sdk / "ConnectIQ.app/Contents/MacOS/simulator"
                env = os.environ.copy()
                if args.test or args.benchmark:
                    env.update(TMPDIR=tmp + os.sep, TMP=tmp, TEMP=tmp)
                process = subprocess.Popen([simulator], env=env)
                for _ in range(100):
                    if simulator_ready():
                        break
                    if process.poll() is not None:
                        sys.exit("The Connect IQ Simulator closed before it was ready.")
                    time.sleep(0.1)
                else:
                    sys.exit("Could not start the Connect IQ Simulator.")
            cmd = [sdk / ("monkeydo" + SUFFIX), program, args.device]
            if args.benchmark:
                run_benchmark(cmd, tmp)
            elif args.test:
                result = subprocess.run(cmd + ["-t"], text=True, stdout=subprocess.PIPE,
                                        stderr=subprocess.STDOUT, timeout=90)
                print(result.stdout.rstrip())
                # SDK 9.3.1 on macOS can exit with code 1 after passing tests.
                if not re.search(r"PASSED \(passed=[1-9]\d*, failed=0, errors=0\)", result.stdout):
                    sys.exit("Connect IQ tests did not pass.")
            else:
                subprocess.run(cmd)
        finally:
            if (args.test or args.benchmark) and process and process.poll() is None:
                process.terminate()
                process.wait(timeout=10)


def main():
    os.umask(0o077)
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("device", nargs="?", choices=DEVICES, help="watch target (default fr935)")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--live", action="store_true", help="use Open-Meteo with no key (default)")
    mode.add_argument("--store", dest="package", action="store_const", const="store",
                      help="export the public Open-Meteo .iq for all models locally")
    mode.add_argument("--beta", dest="package", action="store_const", const="beta",
                      help="export a separate .iq for private Connect IQ beta testing")
    mode.add_argument("--relay-url", default="", help="use a personal HTTPS forecast relay")
    mode.add_argument("--demo", action="store_true", help="open directly in offline preview mode")
    mode.add_argument("--test", action="store_true", help="run the native simulator test suite")
    mode.add_argument("--benchmark", action="store_true", help="time a cached launch and 12 page turns in the simulator")
    parser.add_argument("--accuweather", action="store_true", help="opt in to the separate AccuWeather build")
    parser.add_argument("--simulate", action="store_true", help="open the build in the simulator")
    parser.add_argument("--timing", action="store_true",
                        help="build RetroWeather Lab for a 935 or 965, or add --beta to package both")
    parser.add_argument("--units", choices=UNITS, default="auto")
    parser.add_argument("--pressure-unit", type=str.lower, choices=PRESSURE_UNITS, default="mmhg",
                        help="initial pressure unit, independent of --units (default mmHg)")
    parser.add_argument("--latitude", type=float, help="fixed Open-Meteo latitude in degrees")
    parser.add_argument("--longitude", type=float, help="fixed Open-Meteo longitude in degrees")
    parser.add_argument("--location-key", default="", help="fixed AccuWeather location key instead of GPS")
    parser.add_argument("--city", default="", help="display label for the fixed location")
    args = parser.parse_args()
    if args.package and (args.device or args.simulate or args.accuweather or args.location_key or
                         args.latitude is not None or args.longitude is not None or args.city or
                         args.units != "auto" or args.pressure_unit != "mmhg"):
        parser.error(f"--{args.package} exports a multi-device package with Open-Meteo, automatic location, watch units and mmHg")
    if not args.device and not args.package:
        args.device = "fr935"
    if args.timing and args.package != "beta" and (
            args.device not in TIMING_DEVICES or args.test or args.package or args.benchmark):
        parser.error("--timing requires fr935, fr965 or a separate --beta export")
    if args.benchmark and (args.device not in TIMING_DEVICES or args.accuweather or
                           args.location_key or args.latitude is not None or args.city or args.simulate):
        parser.error("--benchmark runs an offline simulator fixture on fr935 or fr965")
    if args.relay_url:
        args.accuweather = True
        url = urlsplit(args.relay_url)
        if (url.scheme != "https" or not url.hostname or url.username is not None or
                url.path not in ("", "/") or url.query or url.fragment or
                not re.fullmatch(r"[A-Za-z0-9.-]+(:[0-9]+)?", url.netloc)):
            parser.error("--relay-url must be an HTTPS origin such as https://weather.example.org")
        args.relay_url = "https://" + url.netloc
    if args.accuweather and (args.live or args.demo):
        parser.error("--live and --demo are Open-Meteo builds")
    if args.location_key and not args.accuweather:
        parser.error("--location-key requires --accuweather or --relay-url")
    if (args.latitude is None) != (args.longitude is None):
        parser.error("use --latitude and --longitude together")
    if args.latitude is not None:
        if args.accuweather or args.test or args.demo:
            parser.error("coordinates are only used for live Open-Meteo builds")
        if not -90 <= args.latitude <= 90 or not -180 <= args.longitude <= 180:
            parser.error("invalid latitude or longitude")
    if args.city and not args.location_key and args.latitude is None:
        parser.error("--city requires fixed coordinates or an AccuWeather location key")
    if len(args.city) > 40 or len(args.location_key) > 40:
        parser.error("Keep the location key and city label to 40 characters each.")
    if args.test and (args.simulate or args.location_key or args.units != "auto" or args.pressure_unit != "mmhg"):
        parser.error("--test already starts the simulator and uses default settings")
    if args.demo and args.location_key:
        parser.error("--demo uses offline sample data with no location")
    settings = options(args)
    sdk = sdk_bin()
    program = compile_widget(args, sdk, settings)
    if args.test or args.simulate or args.benchmark:
        run_simulator(sdk, program, args)


if __name__ == "__main__":
    try:
        main()
    except (OSError, subprocess.SubprocessError) as exc:
        sys.exit(f"Build tool error: {exc}")
