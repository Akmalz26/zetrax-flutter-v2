#!/usr/bin/env python3
"""
Local HTTP bridge for coordinating iOS Simulator screenshots, video recordings,
and appearance toggles from a Flutter integration_test running inside the simulator.
"""

import argparse
import json
import os
import signal
import subprocess
import sys
import time
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.parse import parse_qs, urlparse


class CaptureState:
    def __init__(self, udid: str, output_dir: str):
        self.udid = udid
        self.output_dir = output_dir
        self.screenshots_dir = os.path.join(output_dir, "screenshots")
        self.videos_dir = os.path.join(output_dir, "videos")
        os.makedirs(self.screenshots_dir, exist_ok=True)
        os.makedirs(self.videos_dir, exist_ok=True)
        self.video_proc: subprocess.Popen | None = None
        self.video_path: str | None = None

    def stop_active_video(self) -> dict:
        if self.video_proc is None:
            return {"status": "idle"}
        proc = self.video_proc
        path = self.video_path
        self.video_proc = None
        self.video_path = None
        try:
            proc.send_signal(signal.SIGINT)
            proc.wait(timeout=15)
        except subprocess.TimeoutExpired:
            proc.terminate()
            try:
                proc.wait(timeout=5)
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.wait(timeout=3)
        # Allow simctl a brief moment to flush the moov atom
        time.sleep(0.4)
        size = os.path.getsize(path) if path and os.path.exists(path) else 0
        print(f"[bridge] Video saved: {path} ({size} bytes)", flush=True)
        return {"status": "stopped", "path": path, "bytes": size}


def make_handler(state: CaptureState):
    class Handler(BaseHTTPRequestHandler):
        def _send_json(self, code: int, payload: dict):
            body = json.dumps(payload).encode("utf-8")
            self.send_response(code)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def log_message(self, fmt, *args):
            # Keep stdout focused on capture events
            pass

        def do_GET(self):
            parsed = urlparse(self.path)
            if parsed.path == "/health":
                self._send_json(200, {"status": "ok", "udid": state.udid})
                return
            self._send_json(404, {"error": "not found"})

        def do_POST(self):
            parsed = urlparse(self.path)
            params = parse_qs(parsed.query)

            if parsed.path == "/screenshot":
                name = (params.get("name") or ["shot"])[0]
                safe_name = "".join(c for c in name if c.isalnum() or c in ("_", "-"))
                out_path = os.path.join(state.screenshots_dir, f"{safe_name}.png")
                res = subprocess.run(
                    ["xcrun", "simctl", "io", state.udid, "screenshot", "--type=png", out_path],
                    capture_output=True,
                    text=True,
                )
                if res.returncode != 0:
                    print(f"[bridge] Screenshot failed: {res.stderr}", flush=True)
                    self._send_json(500, {"error": res.stderr})
                    return
                size = os.path.getsize(out_path) if os.path.exists(out_path) else 0
                print(f"[bridge] Screenshot saved: {out_path} ({size} bytes)", flush=True)
                self._send_json(200, {"status": "ok", "path": out_path, "bytes": size})
                return

            if parsed.path == "/video/start":
                state.stop_active_video()
                name = (params.get("name") or ["clip"])[0]
                safe_name = "".join(c for c in name if c.isalnum() or c in ("_", "-"))
                out_path = os.path.join(state.videos_dir, f"{safe_name}.mp4")
                if os.path.exists(out_path):
                    os.remove(out_path)
                proc = subprocess.Popen(
                    [
                        "xcrun",
                        "simctl",
                        "io",
                        state.udid,
                        "recordVideo",
                        "--codec=h264",
                        "--force",
                        out_path,
                    ],
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.PIPE,
                )
                state.video_proc = proc
                state.video_path = out_path
                # Brief warmup so recording has definitely started before UI moves
                time.sleep(0.5)
                print(f"[bridge] Recording started: {out_path}", flush=True)
                self._send_json(200, {"status": "recording", "path": out_path})
                return

            if parsed.path == "/video/stop":
                info = state.stop_active_video()
                self._send_json(200, info)
                return

            if parsed.path == "/appearance":
                mode = (params.get("mode") or ["light"])[0]
                if mode not in ("light", "dark"):
                    self._send_json(400, {"error": "mode must be light or dark"})
                    return
                res = subprocess.run(
                    ["xcrun", "simctl", "ui", state.udid, "appearance", mode],
                    capture_output=True,
                    text=True,
                )
                if res.returncode != 0:
                    self._send_json(500, {"error": res.stderr})
                    return
                print(f"[bridge] Appearance set to: {mode}", flush=True)
                self._send_json(200, {"status": "ok", "mode": mode})
                return

            self._send_json(404, {"error": "unknown endpoint"})

    return Handler


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--udid", required=True)
    parser.add_argument("--out", required=True)
    parser.add_argument("--port", type=int, default=48999)
    args = parser.parse_args()

    state = CaptureState(udid=args.udid, output_dir=args.out)
    server = HTTPServer(("127.0.0.1", args.port), make_handler(state))

    def shutdown_handler(signum, frame):
        state.stop_active_video()
        sys.exit(0)

    signal.signal(signal.SIGTERM, shutdown_handler)
    signal.signal(signal.SIGINT, shutdown_handler)

    print(f"[bridge] Listening on http://127.0.0.1:{args.port} for UDID {args.udid}", flush=True)
    server.serve_forever()


if __name__ == "__main__":
    main()
