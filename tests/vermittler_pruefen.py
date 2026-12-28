#!/usr/bin/env python3
"""Prueft den Vermittler (vermittler/vermittler.py) ohne Spiel: Raeume, Weiterleitung, Ausweise, Grenzen, Ablauf.
Aufruf: python3 tests/run.py vermittler   (wenige Sekunden)"""
import asyncio
import contextlib
import io
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "vermittler"))
import vermittler as v  # noqa: E402

bad = 0
CERT = "-----BEGIN CERTIFICATE-----\nTEST\n-----END CERTIFICATE-----\n"


def check(label, ok, extra=""):
    global bad
    bad += not ok
    print("T %s %s %s" % ("ok    " if ok else "FEHLER", label, extra))


class Talk:
    def __init__(self, port):
        self.port = port

    async def open(self, **hello):
        self.reader, self.writer = await asyncio.open_connection("127.0.0.1", self.port)
        self.send(**dict({"v": v.PROTOCOL, "cert": CERT}, **hello))
        return await self.read()

    def send(self, **message):
        self.writer.write((json.dumps(message) + "\n").encode())

    async def read(self, limit=2.0):
        line = await asyncio.wait_for(self.reader.readline(), limit)
        return json.loads(line) if line else None


class Udp(asyncio.DatagramProtocol):
    def __init__(self):
        self.got = asyncio.Queue()

    def connection_made(self, transport):
        self.transport = transport

    def datagram_received(self, data, addr):
        self.got.put_nowait((data, addr))

    def send(self, data, port):
        self.transport.sendto(data, ("127.0.0.1", port))

    async def next(self, limit=0.4):
        try:
            return await asyncio.wait_for(self.got.get(), limit)
        except asyncio.TimeoutError:
            return None


async def udp():
    return (await asyncio.get_running_loop().create_datagram_endpoint(Udp, local_addr=("127.0.0.1", 0)))[1]


async def start(limits, ports=range(28120, 28140)):
    relay = v.Relay(ports, "127.0.0.1", limits)
    return relay, await relay.listen("127.0.0.1", 0)


async def forwarding():
    relay, port = await start(v.Limits())
    host = Talk(port)
    room = await host.open(op="host", game="A")
    check("Raum mit Code", room["op"] == "room" and len(room["code"]) == 6 and set(room["code"]) <= set(v.ALPHABET))
    check("falscher Code", (await Talk(port).open(op="join", code="222222", game="A")) == {"op": "error", "why": "unknown"})
    check("andere Spielversion", (await Talk(port).open(op="join", code=room["code"], game="B"))["why"] == "version")
    check("anderes Protokoll", (await Talk(port).open(v=1, op="join", code=room["code"], game="A"))["why"] == "protocol")
    tickets, notes = [], []
    for _ in range(2):
        tickets.append(await Talk(port).open(op="join", code=room["code"], game="A"))
        notes.append(await host.read())
    check("je Gast ein eigener Port", tickets[0]["port"] != tickets[1]["port"] and [n["port"] for n in notes] == [t["port"] for t in tickets])
    check("Gast bekommt das Zertifikat der Partie", tickets[0]["cert"] == CERT)
    check("Raum ohne Zertifikat abgelehnt", (await Talk(port).open(op="host", game="A", cert=None))["why"] == "protocol")
    check("Schluessel von Gast und Gastgeber verschieden", tickets[0]["key"] != notes[0]["key"])
    h, g1, g2, stranger = await udp(), await udp(), await udp(), await udp()
    p1, p2 = tickets[0]["port"], tickets[1]["port"]
    g1.send(b"zu frueh", p1)
    stranger.send(v.punch(b"G", p1, 1, bytes(16)), p1)
    stranger.send(b"fremd", p1)
    check("ohne Ausweis keine Weiterleitung und keine Antwort", await h.next() is None and await stranger.next(0.1) is None and await g1.next(0.1) is None)
    for sock, slot, role, key in ((h, p1, b"H", notes[0]["key"]), (h, p2, b"H", notes[1]["key"]),
                                  (g1, p1, b"G", tickets[0]["key"]), (g2, p2, b"G", tickets[1]["key"])):
        sock.send(v.punch(role, slot, 1, bytes.fromhex(key)), slot)
    await asyncio.sleep(0.1)
    g1.send(b"von eins", p1)
    g2.send(b"von zwei", p2)
    got = {await h.next(), await h.next()}
    check("Gastgeber unterscheidet die Gaeste am Port", got == {(b"von eins", ("127.0.0.1", p1)), (b"von zwei", ("127.0.0.1", p2))}, got)
    h.send(b"an zwei", p2)
    check("Antwort nur an den richtigen Gast", await g2.next() == (b"an zwei", ("127.0.0.1", p2)) and await g1.next(0.1) is None)
    stranger.send(b"fremd", p1)
    h.send(b"x" * 3000, p1)
    check("fremde und zu grosse Pakete verworfen", await h.next(0.2) is None and await g1.next(0.1) is None)
    moved = await udp()
    key1 = bytes.fromhex(tickets[0]["key"])
    stranger.send(v.punch(b"G", p1, 1, key1), p1)
    stranger.send(v.punch(b"H", p1, 9, key1), p1)
    stranger.send(v.punch(b"G", p2, 9, key1), p1)
    await asyncio.sleep(0.05)
    stranger.send(b"fremd", p1)
    check("Ausweis wiederholt, falsche Rolle, falscher Port: abgelehnt", await h.next(0.2) is None)
    moved.send(v.punch(b"G", p1, 2, key1), p1)
    await asyncio.sleep(0.05)
    moved.send(b"neue Adresse", p1)
    check("Adresswechsel des Routers mit Ausweis", (await h.next())[0] == b"neue Adresse")
    # Gastgeber verliert die Steuerverbindung: Partie laeuft weiter, er meldet sich mit seinem Schluessel zurueck
    host.writer.close()
    await asyncio.sleep(0.1)
    check("Gastgeber getrennt: kein neuer Beitritt", (await Talk(port).open(op="join", code=room["code"], game="A"))["why"] == "away")
    h.send(b"weiter", p2)
    check("Partie laeuft ohne Steuerverbindung weiter", (await g2.next())[0] == b"weiter")
    check("falscher Raumschluessel", (await Talk(port).open(op="host", game="A", code=room["code"], key="0" * 32))["why"] == "unknown")
    back = Talk(port)
    again = await back.open(op="host", game="A", code=room["code"], key=room["key"])
    known = {(await back.read())["port"], (await back.read())["port"]}
    check("Gastgeber zurueck, gleicher Code und gleiche Gaeste", again["code"] == room["code"] and known == {p1, p2})
    back.send(op="close")
    await asyncio.sleep(0.1)
    check("geschlossen: Code gilt sofort nicht mehr", (await Talk(port).open(op="join", code=room["code"], game="A"))["why"] == "unknown")
    await asyncio.sleep(2.1)
    check("geschlossen: Ports frei", not relay.rooms and len(relay.free) == 20)


async def limits():
    small = v.Limits()
    small.rooms, small.rooms_per_ip, small.guests, small.misses_per_ip = 3, 2, 2, 3
    small.room_idle = small.unclaimed = 0.3
    small.down, small.connections_per_ip = 1000.0, 6
    relay, port = await start(small, range(28150, 28153))
    hosts = [Talk(port) for _ in range(3)]
    rooms = [await host.open(op="host", game="A") for host in hosts]
    check("Raeume je Anschluss begrenzt", [r["op"] for r in rooms] == ["room", "room", "error"], rooms[2])
    joins = [await Talk(port).open(op="join", code=rooms[0]["code"], game="A") for _ in range(3)]
    check("Gaeste je Raum begrenzt", joins[2] == {"op": "error", "why": "full"})
    slot = next(iter(relay.rooms[rooms[0]["code"]].slots.values()))
    sent = [slot.down.take(100) for _ in range(40)]
    check("Datenmenge begrenzt", sent[0] and not sent[-1] and sum(sent) in (30, 31), sum(sent))
    await asyncio.sleep(0.4)
    relay.tidy()
    check("ungenutzte Ports verfallen", not relay.rooms[rooms[0]["code"]].slots)
    third = await Talk(port).open(op="join", code=rooms[1]["code"], game="A")
    fourth = await Talk(port).open(op="join", code=rooms[1]["code"], game="A")
    check("freigegebene Ports ruhen", third["op"] == "ticket" and fourth["why"] == "busy", fourth)
    hosts[0].writer.close()
    await asyncio.sleep(0.4)
    relay.tidy()
    check("Raum ohne Gastgeber verfaellt", rooms[0]["code"] not in relay.rooms and rooms[1]["code"] in relay.rooms)
    small.room_life = 0.0
    relay.tidy()
    check("Code laeuft ab", not relay.rooms)
    why = [(await Talk(port).open(op="join", code="ZZZZZZ", game="A"))["why"] for _ in range(4)]
    check("Raten von Codes gebremst", why == ["unknown"] * 3 + ["limit"], why)
    many = [await asyncio.open_connection("127.0.0.1", port) for _ in range(12)]
    await asyncio.sleep(0.2)
    check("Verbindungen je Anschluss begrenzt", sum(reader.at_eof() for reader, _ in many) >= 6)
    for _, writer in many:
        writer.close()
    await asyncio.sleep(0.2)
    for junk in (b"\xff\xfe\n", b"[]\n", b"{}\n", b'{"v":2,"op":"host","game":5}\n', b"[" * 900 + b"\n", b"x" * 9000 + b"\n",
                 b'{"v":2,"op":"host","code":"\\ud800","key":"\\ud800"}\n', b'{"v":2,"op":"join","code":{"a":1}}\n'):
        reader, writer = await asyncio.open_connection("127.0.0.1", port)
        writer.write(junk)
        with contextlib.suppress(OSError):
            await asyncio.wait_for(reader.read(), 2.0)
        writer.close()
    await asyncio.sleep(0.1)
    check("Unsinn ueberstanden", (await Talk(port).open(op="join", code="ZZZZZZ", game="A"))["why"] == "limit" and relay.connections.total() <= 1)
    text = relay.status()
    check("Stand ohne Code und Adresse", "127.0.0.1" not in text and all(r.get("code", "?") not in text for r in rooms), text)


async def main():
    problems = []
    asyncio.get_running_loop().set_exception_handler(lambda _loop, context: problems.append(context.get("exception") or context["message"]))
    await forwarding()
    await limits()
    check("keine unbehandelten Fehler im Vermittler", not problems, problems)


asyncio.run(main())
print("T Fehler gesamt", bad)
sys.exit(1 if bad else 0)
