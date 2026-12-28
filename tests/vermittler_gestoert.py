#!/usr/bin/env python3
"""Nur fuer Tests: der echte Vermittler (vermittler/vermittler.py) auf 127.0.0.1 mit nachgestellter schlechter Leitung.

    python3 tests/vermittler_gestoert.py --delay 40 --jitter 40 --loss 2 --dauer 120

Optionen wie netz_proxy.py (Verzoegerung und Verlust gelten je Richtung). --trennen S: S Sekunden nach dem Oeffnen eines
Raums einmal die TCP-Verbindung des Gastgebers kappen. Zusaetzlich alle 2 s die Datenmenge (Zeile DATEN)."""
import argparse
import asyncio
import json
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent / "vermittler")]
import adressdienst  # noqa: E402
import netz_proxy  # noqa: E402
import vermittler as v  # noqa: E402


async def main_async(args):
    stats = netz_proxy.Stats()
    link = netz_proxy.Link(args, stats, time.monotonic())

    plain = [0]

    class Slot(v.Slot):
        def datagram_received(self, data, addr):
            plain[0] += not v.encrypted(data) and not data.startswith(v.MAGIC)
            way = "zum_gast" if addr == self.host_addr else "zum_gastgeber"
            link.send_later(way, data, lambda d: super(Slot, self).datagram_received(d, addr))

    v.Slot = Slot
    relay = v.Relay(range(args.udp, args.udp + 20), "127.0.0.1", echo=args.udp + 20)
    await asyncio.get_running_loop().create_datagram_endpoint(adressdienst.Echo, local_addr=("127.0.0.1", args.udp + 20))
    await relay.listen("127.0.0.1", args.listen, v.Certificate(args.zertifikat, args.schluessel).context if args.zertifikat else None)
    print("VERMITTLER bereit", flush=True)
    chores = asyncio.create_task(relay.housekeeping(1.0))
    cut = set()
    start = time.monotonic()
    last = [0, 0, start]
    while time.monotonic() - start < args.dauer:
        await asyncio.sleep(2.0)
        for room in list(relay.rooms.values()):
            if args.trennen and room.code not in cut and room.writer and time.monotonic() - room.born > args.trennen:
                cut.add(room.code)
                room.writer.close()
                print("GETRENNT", flush=True)
        down, up, now = stats.data["zum_gast"][2], stats.data["zum_gastgeber"][2], time.monotonic()
        print("DATEN t=%d gaeste=%d ab=%.0f auf=%.0f kB/s klartext=%d" % (now - start, sum(len(r.slots) for r in relay.rooms.values()),
              (down - last[0]) / (now - last[2]) / 1000, (up - last[1]) / (now - last[2]) / 1000, plain[0]), flush=True)
        last = [down, up, now]
    chores.cancel()
    relay.stop_listening()
    print("PROXY Statistik " + json.dumps(stats.data) + " gebremst=%d" % relay.throttled, flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--listen", type=int, default=28110)
    parser.add_argument("--udp", type=int, default=28120)
    parser.add_argument("--delay", type=float, default=0.0)
    parser.add_argument("--jitter", type=float, default=0.0)
    parser.add_argument("--loss", type=float, default=0.0)
    parser.add_argument("--cut", type=netz_proxy.parse_cut, action="append", default=[])
    parser.add_argument("--dauer", type=float, default=600.0)
    parser.add_argument("--trennen", type=float, default=0.0)
    parser.add_argument("--zertifikat")
    parser.add_argument("--schluessel")
    parser.add_argument("--seed", type=int, default=1)
    asyncio.run(main_async(parser.parse_args()))


if __name__ == "__main__":
    main()
