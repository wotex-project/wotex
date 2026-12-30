"""An isolated MT peer. Never enumerate or open a host serial device."""

import errno
import functools
import hashlib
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


def zdo(master, command, payload):
    # Deliver the callback before host admission. Neither substitutes for the other.
    response = frame(bytes([0x45, 0x80 + command]), bytes.fromhex(payload))
    admission = frame(bytes([0x65, command]), b"\x00")
    emit(master, response + admission)


def incoming(endpoint, secured, data, route=b"\x34\x12", cluster=0):
    # The AF transaction byte (0x78) is independent of the ZCL sequence.
    header = bytes(2) + cluster.to_bytes(2, "little") + route + bytes([endpoint, 2, 0, 200, secured])
    header += bytes.fromhex("00 00 00 00 78")
    return frame(b"\x44\x81", header + bytes([len(data)]) + data)


def read_basic(master, scenario, endpoint=None):
    admission = frame(b"\x64\x01", b"\x00")
    confirmed = frame(b"\x44\x80", b"\x00\x02\x00")
    if scenario == "interview_subset":
        # ModelIdentifier succeeds. ManufacturerName is unsupported.
        expect(master, bytes.fromhex("fe 11 24 01 34 12 03 02 00 00 00 50 05 07 00 00 00 05 00 04 00 40"))
        records = bytes.fromhex("08 00 01 05 00 00 42 03 6c 75 78 04 00 86")
        emit(master, admission + confirmed + incoming(3, 0, records))
        return

    first = 3 if endpoint is None else endpoint
    header = b"\x34\x12" + bytes([first]) + bytes.fromhex("02 00 00 00 50 05 0b")
    read = bytes.fromhex("00 00 00 00 00 04 00 05 00 fd ff")
    expect(master, frame(b"\x24\x01", header + read))
    records = bytes.fromhex(
        "fd ff 00 21 03 00 05 00 00 42 03 6c 75 78 "
        "00 00 00 20 08 04 00 00 42 04 64 65 6d 6f"
    )
    reply = incoming(first, 0, b"\x08\x00\x01" + records)
    emit(master, reply[:7])
    emit(master, reply[7:] + confirmed + admission)
    if endpoint is not None:
        return

    expect(master, bytes.fromhex(
        "fe 15 24 01 34 12 0b 02 00 00 01 50 05 0b "
        "00 01 00 00 00 04 00 05 00 fd ff 42"
    ))
    # A report and an old sequence stay observable independently of the read.
    report = incoming(3, 0, bytes.fromhex("08 19 0a 00 00 20 08"))
    stale = incoming(11, 0, b"\x08\x00\x01" + records)
    current = incoming(11, 1, b"\x08\x01\x01" + records)
    confirmed = frame(b"\x44\x80", b"\x00\x02\x01")
    emit(master, admission + report + stale + current + confirmed)


def interview(master, scenario, selector=None):
    expect(master, bytes.fromhex("fe 04 25 01 34 12 00 00 06"))
    zdo(master, 1, "00 08 07 06 05 04 03 02 01 34 12 00 00")
    if scenario == "interview_mismatch":
        return

    expect(master, bytes.fromhex("fe 04 25 02 34 12 34 12 23"))
    zdo(master, 2, "34 12 00 34 12 02 40 80 34 12 50 80 00 00 00 80 00 00")
    expect(master, ACTIVE_EP)
    if selector is not None:
        return selected_server(master, *selector[:3])
    if scenario == "interview_restricted":
        zdo(master, 5, "34 12 00 34 12 01 f2")
        return

    endpoints = "01 03" if scenario == "interview_subset" else "04 03 04 05 0b"
    zdo(master, 5, "34 12 00 34 12 " + endpoints)
    expect(master, bytes.fromhex("fe 05 25 04 34 12 34 12 03 27"))
    zdo(master, 4, "34 12 00 34 12 0a 03 04 01 00 01 01 01 00 00 00")

    if scenario in ("interview", "interview_reset", "interview_headers"):
        # Basic on another profile, Basic client only, second Basic server.
        expect(master, bytes.fromhex("fe 05 25 04 34 12 34 12 04 20"))
        zdo(master, 4, "34 12 00 34 12 0a 04 ff ff 00 01 02 01 00 00 00")
        expect(master, bytes.fromhex("fe 05 25 04 34 12 34 12 05 21"))
        zdo(master, 4, "34 12 00 34 12 0a 05 04 01 00 01 03 00 01 00 00")
        expect(master, bytes.fromhex("fe 05 25 04 34 12 34 12 0b 2f"))
        zdo(master, 4, "34 12 00 34 12 0c 0b 04 01 00 01 04 02 06 00 00 00 00")

    read_basic(master, scenario)


def selected_server(master, endpoint, profile, cluster):
    # One server. Only a Home Automation Basic server requires a Basic read.
    address = bytes.fromhex("34 12 00 34 12")
    ep = bytes([endpoint])
    zdo(master, 5, (address + b"\x01" + ep).hex())
    expect(master, frame(b"\x25\x04", b"\x34\x12\x34\x12" + ep))
    early = incoming(endpoint, 1, bytes.fromhex("08 01 0a 00 00 20 08"))
    emit(master, early * 2)
    descriptor = ep + profile.to_bytes(2, "little") + bytes.fromhex("00 01 01 01")
    descriptor += cluster.to_bytes(2, "little") + b"\x00"
    zdo(master, 4, (address + bytes([len(descriptor)]) + descriptor).hex())
    if profile == 0x0104 and cluster == 0:
        read_basic(master, "selected", endpoint)


def sample_bytes(kind):
    if kind == 0x10:
        return b"\x01"
    if kind in (0x41, 0x42):
        return b"\x03abc"
    if 0x18 <= kind <= 0x31:
        size = kind % 8 + 1
        if 0x28 <= kind <= 0x2F:
            return (-17).to_bytes(size, "little", signed=True)
        if kind < 0x20:
            return b"\xff" * size
        return ((1 << (8 * size - 2)) + 3).to_bytes(size, "little")
    raise ValueError("unsupported scalar")


def selected_reports(master, endpoint, profile, cluster, attribute, kind, code):
    attr = attribute.to_bytes(2, "little") + bytes([kind])
    record = attr + sample_bytes(kind)
    tag = b"\x00" if code is None else b"\x01" + code.to_bytes(2, "little")
    raw = bytes([endpoint]) + profile.to_bytes(2, "little") + cluster.to_bytes(2, "little")
    header = b"\x08" if code is None else b"\x0c" + tag[1:]
    wrong = b"\x0c\x00\x00" if code is None else b"\x08"
    other = b"\xfc\x0a" + record
    emit(master, incoming(endpoint % 240 + 1, 1, header + other, cluster=cluster))
    emit(master, incoming(endpoint, 1, header + other, cluster=cluster ^ 1))
    emit(master, incoming(endpoint, 1, wrong + other, cluster=cluster))
    for seq in (254, 255, 255, 0, 1):
        time.sleep(0.01)
        report = header + bytes([seq, 10]) + record
        emit(master, incoming(endpoint, 1, report, cluster=cluster))
    print("selector " + hashlib.sha256(raw + attr + tag).hexdigest())


def configuration(master):
    # Basic server on 3, Basic client on 5. The reporting record's
    # receive direction stays fixed while the ZCL header direction changes.
    for request, endpoint, transaction, reply, reflected, wrong_code, stale in (
        ("fe 12 24 01 34 12 03 02 00 00 21 50 05 08 04 42 10 3d 08 01 34 12 28",
         3, 0x21, "0c 42 10 3d", "04 42 10 3d", "0c 43 10 3d", "0c 42 10 3c"),
        ("fe 12 24 01 34 12 05 02 00 00 22 50 05 08 0c 42 10 3e 08 01 34 12 26",
         5, 0x22, "04 42 10 3e", "0c 42 10 3e", "04 43 10 3e", "04 42 10 3d"),
    ):
        expect(master, bytes.fromhex(request))
        callback = bytes.fromhex("09 00 01 34 12 3c 00")
        for header in (reflected, wrong_code, stale, reply):
            emit(master, incoming(endpoint, 1, bytes.fromhex(header) + callback))
        emit(master, frame(b"\x44\x80", bytes([0, 2, transaction])))
        emit(master, frame(b"\x64\x01", b"\x00"))


def reporting(master, scenario):
    expect(master, bytes.fromhex("fe 00 27 00 27"))
    if scenario == "report_loss":
        # Back up the queue before the caller can start its first drain.
        emit(master, incoming(3, 1, bytes.fromhex("08 10 0a 00 00 20 08")) * 12)
    device = bytes.fromhex("00 01 02 03 04 05 06 07 08 00 00 07 09 00")
    emit(master, frame(b"\x67\x00", device))

    expect(master, bytes.fromhex("fe 00 25 50 75"))
    network = bytes.fromhex("00 00 09 34 12 00 00 a1 a2 a3 a4 a5 a6 a7 a8 01 02 03 04 05 06 07 08 0f")
    emit(master, frame(b"\x65\x50", network))
    if scenario == "report_network_drift":
        return released(master)

    selector = None
    if scenario.startswith("report_route:"):
        selector = [None if x == "-" else int(x) for x in scenario.split(":")[1:]]
    interview(master, "interview", selector)
    if scenario == "report_client":
        return released(master)

    # A private control channel separates the interview from the sample.
    expect(sys.stdin.fileno(), b"+")
    if selector is not None:
        selected_reports(master, *selector)
        return released(master)
    report = bytes.fromhex("08 0f 0a 00 00 20 08")
    if scenario == "report_invalid":
        invalid = incoming(3, 0, report) + incoming(3, 1, report, b"\x35\x12")
        invalid += incoming(3, 1, report[:-1] + b"\xff")
        invalid += incoming(3, 1, report + report[3:])
        invalid += incoming(3, 1, report[:-2] + b"\x10\x01")
        packet = incoming(3, 1, report)
        emit(master, invalid + packet[:-1] + bytes([packet[-1] ^ 1]))
    if scenario != "report_silent":
        emit(master, incoming(11, 1, report))
        for seq in (254, 255, 255, 0, 1):
            time.sleep(0.01)
            emit(master, incoming(3, 1, bytes([8, seq, 10, 0, 0, 32, 8])))
    released(master)


def run(master, scenario):
    version = bytes.fromhex("02 00 03 02 00")
    if scenario == "drift":
        emit(master, frame(b"\x61\x02", version[:-1] + b"\x01"))
        return released(master)

    packet = frame(b"\x61\x02", version)
    emit(master, packet[:3])
    emit(master, packet[3:])
    if scenario.startswith("report_"):
        return reporting(master, scenario)
    if scenario in ("interview", "interview_subset", "interview_restricted",
                    "interview_mismatch", "interview_reset", "interview_headers"):
        interview(master, scenario)
        print("interviewed")
        if scenario == "interview_headers":
            configuration(master)
        elif scenario == "interview_reset":
            expect(master, ACTIVE_EP)
            # Keep the UART connected. A matching SRSP follows the reset.
            reset = frame(b"\x41\x80", bytes.fromhex("01 02 00 03 02 00"))
            emit(master, reset[:4])
            emit(master, reset[4:] + frame(b"\x65\x05", b"\x00"))
        return released(master)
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
    elif scenario == "abrupt_exit":
        # Exit while the command is pending, bypassing normal peer teardown.
        expect(sys.stdin.fileno(), b"+")
        os._exit(17)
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
