#!/usr/bin/env python3
"""Minimal nbfc-linux daemon stub for testing the MATE applet.

Speaks the nbfc unix-socket protocol: requests are a JSON object followed
by a literal "\nEND"; responses are a JSON object followed by "\nEND".
Every request is logged to stdout so the test can assert on it.
"""
import json
import os
import socket
import threading

SOCKET = os.environ.get("NBFC_TEST_SOCKET", "/tmp/nbfc-test-stub.sock")
N_FANS = int(os.environ.get("NBFC_TEST_FANS", "2"))


def status_response():
    fans = []
    for i in range(N_FANS):
        fans.append({
            "RequestedSpeed": 45.0 if i == 0 else 0.0,
            "AutoMode": i == 1,
        })
    return {"Fans": fans}


def handle(conn):
    print("connection", flush=True)
    buf = b""
    try:
        while True:
            data = conn.recv(65536)
            if not data:
                break
            buf += data
            while b"\nEND" in buf:
                line, _, buf = buf.partition(b"\nEND")
                try:
                    req = json.loads(line)
                except ValueError:
                    req = {}
                print("request:", req, flush=True)
                resp = status_response() if req.get("Command") == "status" else {}
                conn.sendall((json.dumps(resp) + "\nEND").encode())
    except OSError:
        pass
    finally:
        conn.close()
        print("disconnected", flush=True)


def main():
    try:
        os.unlink(SOCKET)
    except FileNotFoundError:
        pass
    srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    srv.bind(SOCKET)
    srv.listen(8)
    print(f"stub listening on {SOCKET}", flush=True)
    while True:
        conn, _ = srv.accept()
        threading.Thread(target=handle, args=(conn,), daemon=True).start()


if __name__ == "__main__":
    main()