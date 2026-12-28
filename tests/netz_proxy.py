#!/usr/bin/env python3
"""Schlechte Netzverbindung nachstellen, nur fuer Tests: ein UDP-Vermittler zwischen Gast und Gastgeber.

Der Gast verbindet sich mit dem Vermittler (Standard Port 27101), dieser leitet an den Gastgeber
(Standard 127.0.0.1:27100) weiter und kann dabei Pakete verzoegern, verwerfen oder die Leitung
zeitweise ganz unterbrechen. Systemeinstellungen werden nicht veraendert.

    python3 tests/netz_proxy.py --delay 40 --jitter 20 --loss 3 --cut 30:5 --dauer 120

--delay ist die Verzoegerung je Richtung (einfache Laufzeit); die Hin- und Rueckzeit steigt also um das Doppelte.
--jitter: zusaetzliche zufaellige Verzoegerung 0..jitter ms je Paket (dadurch auch vertauschte Reihenfolge).
--loss: Prozent verworfener Pakete je Richtung. --cut START:DAUER (Sekunden, mehrfach): alles verwerfen.
"""
import argparse
import asyncio
import json
import random
import sys
import time


class Stats:
    def __init__(self):
        self.data = {"zum_gastgeber": [0, 0, 0], "zum_gast": [0, 0, 0]}  # Pakete, verworfen, Bytes

    def count(self, way: str, size: int, dropped: bool):
        entry = self.data[way]
        entry[0] += 1
        entry[1] += int(dropped)
        entry[2] += 0 if dropped else size


class Link:
    def __init__(self, args, stats: Stats, start: float):
        self.args = args
        self.stats = stats
        self.start = start
        self.rng = random.Random(args.seed)

    def blocked(self) -> bool:
        now = time.monotonic() - self.start
        for begin, length in self.args.cut:
            if begin <= now < begin + length:
                return True
        return False

    def send_later(self, way: str, data: bytes, send):
        dropped = self.blocked() or self.rng.random() * 100.0 < self.args.loss
        self.stats.count(way, len(data), dropped)
        if dropped:
            return
        wait = (self.args.delay + self.rng.random() * self.args.jitter) / 1000.0
        if wait <= 0.0:
            send(data)
        else:
            asyncio.get_running_loop().call_later(wait, send, data)


class Upstream(asyncio.DatagramProtocol):
    """Eine Verbindung je Gast zum Gastgeber."""

    def __init__(self, front, client, link: Link):
        self.front = front
        self.client = client
        self.link = link
        self.transport = None

    def connection_made(self, transport):
        self.transport = transport

    def datagram_received(self, data, addr):
        self.link.send_later("zum_gast", data, lambda d: self.front.transport.sendto(d, self.client))


class Front(asyncio.DatagramProtocol):
    def __init__(self, args, link: Link):
        self.args = args
        self.link = link
        self.transport = None
        self.clients = {}
        self.waiting = {}

    def connection_made(self, transport):
        self.transport = transport

    def datagram_received(self, data, addr):
        up = self.clients.get(addr)
        if up is None:
            self.waiting.setdefault(addr, []).append(data)
            if len(self.waiting[addr]) == 1:
                asyncio.ensure_future(self._open(addr))
            return
        self.link.send_later("zum_gastgeber", data, lambda d: up.transport.sendto(d) if up.transport else None)

    async def _open(self, addr):
        host, port = self.args.target.rsplit(":", 1)
        loop = asyncio.get_running_loop()
        _, up = await loop.create_datagram_endpoint(lambda: Upstream(self, addr, self.link), remote_addr=(host, int(port)))
        self.clients[addr] = up
        for data in self.waiting.pop(addr, []):
            self.datagram_received(data, addr)


def parse_cut(text: str):
    begin, length = text.split(":")
    return float(begin), float(length)


async def main_async(args):
    stats = Stats()
    start = time.monotonic()
    link = Link(args, stats, start)
    loop = asyncio.get_running_loop()
    transport, _ = await loop.create_datagram_endpoint(lambda: Front(args, link), local_addr=("0.0.0.0", args.listen))
    print("PROXY bereit: Port %d -> %s, Verzoegerung %d ms (+0..%d), Verlust %.1f %%, Unterbrechungen %s"
          % (args.listen, args.target, args.delay, args.jitter, args.loss, args.cut), flush=True)
    try:
        await asyncio.sleep(args.dauer)
    finally:
        transport.close()
        print("PROXY Statistik " + json.dumps(stats.data), flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--listen", type=int, default=27101)
    parser.add_argument("--target", default="127.0.0.1:27100")
    parser.add_argument("--delay", type=float, default=0.0)
    parser.add_argument("--jitter", type=float, default=0.0)
    parser.add_argument("--loss", type=float, default=0.0)
    parser.add_argument("--cut", type=parse_cut, action="append", default=[])
    parser.add_argument("--dauer", type=float, default=600.0)
    parser.add_argument("--seed", type=int, default=1)
    args = parser.parse_args()
    try:
        asyncio.run(main_async(args))
    except KeyboardInterrupt:
        sys.exit(0)


if __name__ == "__main__":
    main()
