"""One-shot independent UDP peer for the isolated Linux link fixture only."""

import json
import selectors
import shutil
import socket
import struct
import subprocess
import sys
import time
from contextlib import ExitStack
from pathlib import Path


V4, V6 = socket.AF_INET, socket.AF_INET6
LOCAL = {V4: "192.0.2.11", V6: "2001:db8:1::11"}
CLIENT = {V4: "192.0.2.10", V6: "2001:db8:1::10"}
TAIL = bytes(range(60))


def require(condition, reason):
    if not condition:
        raise RuntimeError(reason)


def ip(*args):
    command = shutil.which("ip")
    require(command, "ip utility required")
    return json.loads(subprocess.check_output([command, "-j", *args], env={}, timeout=2))


def check_network():
    require(sys.platform == "linux", "Linux required")
    status = Path("/proc/self/status").read_text().splitlines()
    caps = [int(line.split()[1], 16) for line in status if line.startswith("CapEff:")]
    require(caps == [0], "drop all capabilities")
    names = sorted(name for _, name in socket.if_nameindex())
    require(names == ["eth0", "lo"], "isolated interfaces required")
    [link] = ip("addr", "show", "dev", "eth0")
    addrs = [a["local"] for a in link["addr_info"] if a["scope"] == "global"]
    require(sorted(addrs) == sorted(LOCAL.values()), "wrong peer addresses")
    for flag, network in [("-4", "192.0.2.0/24"), ("-6", "2001:db8:1::/64")]:
        routes = ip(flag, "route")
        require(
            all(r["dev"] == "eth0" and "gateway" not in r for r in routes),
            "unexpected gateway",
        )
        destinations = sorted(r["dst"] for r in routes)
        allowed = [[network]] if flag == "-4" else [[network], [network, "fe80::/64"]]
        require(destinations in allowed, "unexpected route")


def run():
    check_network()
    with ExitStack() as stack:
        events = stack.enter_context(selectors.DefaultSelector())

        def receiver(case, family, address, port, scope=0):
            peer = stack.enter_context(socket.socket(family, socket.SOCK_DGRAM))
            if family == V6:
                peer.setsockopt(socket.IPPROTO_IPV6, socket.IPV6_V6ONLY, 1)
            peer.setblocking(False)
            peer.bind((address, port, 0, scope) if family == V6 else (address, port))
            events.register(peer, selectors.EVENT_READ, case)
            return peer

        senders = {
            V4: receiver(1, V4, LOCAL[V4], 49191),
            V6: receiver(2, V6, LOCAL[V6], 49191),
        }
        receiver(3, V4, "192.0.2.255", 49192)
        group4 = "239.253.0.9"
        member4 = receiver(4, V4, group4, 49193)
        member4.setsockopt(
            socket.IPPROTO_IP,
            socket.IP_ADD_MEMBERSHIP,
            socket.inet_aton(group4) + socket.inet_aton(LOCAL[V4]),
        )
        index = socket.if_nametoindex("eth0")
        group6 = "ff02::109"
        member6 = receiver(5, V6, group6, 49193, index)
        member6.setsockopt(
            socket.IPPROTO_IPV6,
            socket.IPV6_JOIN_GROUP,
            socket.inet_pton(V6, group6) + struct.pack("@I", index),
        )

        print("ready", flush=True)
        deadline = time.monotonic() + 60
        seen = set()
        while len(seen) < 5:
            ready = events.select(max(0, deadline - time.monotonic()))
            require(ready and time.monotonic() < deadline, "incomplete UDP exchange")
            for key, _ in ready:
                peer, case = key.fileobj, key.data
                data, _, flags, source = peer.recvmsg(64)
                client = (CLIENT[peer.family], 49190)
                require(case not in seen and source[:2] == client, "unexpected sender")
                require(
                    flags == 0 and data == b"WTU" + bytes([case]) + TAIL,
                    "unexpected request",
                )
                seen.add(case)
                # Only a fixed reply to the fixed, verified client, once per case.
                reply = bytes([255, case, 0, 1]) + TAIL
                for packet in [reply, b"", reply + b"\x00", bytes([case])]:
                    count = senders[peer.family].sendto(packet, client)
                    require(count == len(packet), "incomplete send")
                print(
                    f"case={case} source={client[0]} port={client[1]} "
                    f"request={data.hex()} replies=64,0,65,1",
                    flush=True,
                )

        require(seen == set(range(1, 6)), "missing UDP case")
        require(not events.select(0.1), "unexpected extra UDP request")
        print("quiet_ms=100", flush=True)


if __name__ == "__main__":
    run()
