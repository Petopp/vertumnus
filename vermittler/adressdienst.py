#!/usr/bin/env python3
"""Nennt einem Spieler die Adresse, unter der ihn das Internet sieht (wie STUN). Gebraucht fuer die direkte Verbindung.

    python3 vermittler/adressdienst.py --port 27159 [--bind 0.0.0.0]

Eigener kleiner Dienst, weil der Vermittler hinter Docker die echten UDP-Adressen nicht sieht: Er laeuft ohne Container.
Frage: "VTMR" "W", 16 Byte Kennung, mit Nullen auf 40 Byte. Antwort: "VTMR" "w", dieselbe Kennung, 4 Byte IPv4, 2 Byte Port.
Die Antwort ist kuerzer als die Frage, der Dienst taugt also nicht zum Verstaerken fremder Pakete. Er merkt sich nichts und
protokolliert keine Adressen. Unter Linux sperrt er sich beim Start selbst von allen Dateien aus (Landlock).
"""
import argparse
import asyncio
import ctypes
import os
import signal
import socket
import sys

ASK = b"VTMRW"
ANSWER = b"VTMRw"
TOKEN_BYTES = 16
ASK_BYTES = 40


def answer(data: bytes, addr) -> bytes:
    """Antwort auf eine gueltige Frage, sonst b""."""
    if len(data) != ASK_BYTES or not data.startswith(ASK):
        return b""
    return ANSWER + data[len(ASK):len(ASK) + TOKEN_BYTES] + socket.inet_aton(addr[0]) + addr[1].to_bytes(2, "big")


class Echo(asyncio.DatagramProtocol):
    def connection_made(self, transport):
        self.transport = transport

    def datagram_received(self, data, addr):
        reply = answer(data, addr)
        if reply:
            self.transport.sendto(reply, addr)


def lock_files() -> bool:
    """Ab jetzt keinerlei Dateizugriff mehr, auch nicht lesend. False, wenn das System das nicht kann."""
    if not sys.platform.startswith("linux"):
        return False
    libc = ctypes.CDLL(None, use_errno=True)
    every = ctypes.c_uint64((1 << 13) - 1)  # alle Dateirechte der ersten Landlock-Fassung
    rules = libc.syscall(444, ctypes.byref(every), ctypes.c_size_t(8), 0)
    if rules < 0:
        return False
    done = libc.prctl(38, 1, 0, 0, 0) == 0 and libc.syscall(446, rules, 0) == 0
    os.close(rules)
    return done


async def run(args) -> None:
    loop = asyncio.get_running_loop()
    await loop.create_datagram_endpoint(Echo, local_addr=(args.bind, args.port))
    stop = asyncio.Event()
    for name in (signal.SIGTERM, signal.SIGINT):
        loop.add_signal_handler(name, stop.set)
    locked = lock_files()
    if args.gesperrt and not locked:
        sys.exit("ADRESSDIENST Dateisperre nicht moeglich")
    print("ADRESSDIENST bereit: UDP %d, Dateien gesperrt: %s" % (args.port, "ja" if locked else "nein"), flush=True)
    await stop.wait()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--port", type=int, default=27159)
    parser.add_argument("--bind", default="0.0.0.0")
    parser.add_argument("--gesperrt", action="store_true", help="nur starten, wenn die Dateisperre gelingt")
    asyncio.run(run(parser.parse_args()))
