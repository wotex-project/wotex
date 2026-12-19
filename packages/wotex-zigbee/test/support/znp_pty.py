"""An isolated MT peer. Never enumerate or open a host serial device."""

import errno
import functools
import operator
import os
import pty
import select
import sys
import time
import tty

# Independent, literal host requests from the MT wire layout.
VERSION = bytes.fromhex("fe 00 21 02 23")
ACTIVE_EP = bytes.fromhex("fe 04 25 05 34 12 34 12 24")


def frame(command, payload):
    data = bytes([len(payload)]) + command + payload
    return b"\xfe" + data + bytes([functools.reduce(operator.xor, data)])


def read_ready(fd, deadline):
    if not select.select([fd], [], [], max(0, deadline - time.monotonic()))[0]:
        raise TimeoutError("peer deadline")


def expect(fd, expected):
    end = time.monotonic() + 8
    while expected:
        read_ready(fd, end)
        data = os.read(fd, len(expected))
        if not data or not expected.startswith(data):
            raise ValueError("unexpected MT sequence")
        expected = expected[len(data) :]


def emit(fd, data):
    while data:
        count = os.write(fd, data)
        if count <= 0:
            raise OSError("no write progress")
        data = data[count:]


def released(fd):
    read_ready(fd, time.monotonic() + 8)
    try:
        extra = os.read(fd, 1)
    except OSError as err:
        if err.errno != errno.EIO:
            raise
    else:
        if extra:
            raise ValueError("unexpected extra request")
    print("released")


def run(master, scenario):
    version = bytes.fromhex("02 00 03 02 00")
    if scenario == "drift":
        emit(master, frame(b"\x61\x02", version[:-1] + b"\x01"))
        return released(master)

    packet = frame(b"\x61\x02", version)
    emit(master, packet[:3])
    emit(master, packet[3:])
    if scenario == "owner_exit":
        return released(master)

    expect(master, ACTIVE_EP)
    print("active_ep")

    if scenario == "reorder":
        # Hold admission while the client checks its second request is refused.
        expect(sys.stdin.fileno(), b"+")
        first = frame(b"\x45\x85", bytes.fromhex("34 12 00 34 12 02 01 f0"))
        second = frame(b"\x45\x85", bytes.fromhex("78 56 84 78 56 00"))
        noise = bytes.fromhex("00 01 02 fe 00 45 85 00")
        emit(master, noise + first + second + first + frame(b"\x65\x05", b"\x00"))
    elif scenario == "disconnect":
        expect(sys.stdin.fileno(), b"+")
        print("hangup")
        return
    elif scenario == "wrong_reply":
        emit(master, frame(b"\x65\x04", b"\x00"))
    elif scenario != "silence":
        raise ValueError("unknown scenario")

    released(master)


def main():
    master, slave = pty.openpty()
    try:
        try:
            tty.setraw(slave)
            print(os.ttyname(slave))
            expect(master, VERSION)
        finally:
            # From here, only the real UART holds the slave. Verify its release.
            os.close(slave)
        print("version")
        run(master, sys.argv[1])
    finally:
        os.close(master)


if __name__ == "__main__":
    main()
