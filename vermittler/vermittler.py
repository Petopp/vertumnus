#!/usr/bin/env python3
"""Vermittler fuer Internetpartien von "Vertumnus - Reiche im Wandel".

    python3 vermittler/vermittler.py --zertifikat fullchain.pem --schluessel privkey.pem [--port 27110] [--udp 27120-27319]

Der Gastgeber meldet ueber TCP einen Raum an und bekommt einen Code. Ein Gast nennt den Code und bekommt einen eigenen
UDP-Port. Ueber diesen einen Port laufen beide Seiten: Pakete des Gastes gehen an den Gastgeber, Pakete des Gastgebers
an den Gast. Weil jeder Gast einen anderen Port hat, unterscheidet ENet beim Gastgeber die Gaeste wie im LAN.

Beide Seiten weisen sich am UDP-Port aus (KENNUNG + Rolle + Zaehler + Pruefwert), geschickt ueber denselben Socket wie die
Spieldaten. So oeffnet sich der Router, und der Vermittler lernt die Adresse. Der Pruefwert braucht den geheimen Schluessel,
der Zaehler verhindert, dass ein mitgelesener Ausweis noch einmal gilt. Ohne gueltigen Ausweis wird nichts
weitergeleitet, und der Vermittler antwortet ueber UDP nie auf fremde Pakete.

Die Anmeldung laeuft ueber TLS. Die Spieldaten verschluesseln Gastgeber und Gast untereinander (DTLS) mit dem Zertifikat, das
der Gastgeber mit dem Raum anmeldet; der Vermittler leitet nur unlesbare Pakete weiter.

Sobald es geht, sprechen Gastgeber und Gast direkt miteinander. Dafuer bekommen beide einen gemeinsamen Schluessel ("pair") und
den Port des Adressdienstes ("echo", adressdienst.py); ihre Adressen tauschen sie danach selbst ueber den UDP-Port aus.

Spielinhalte werden nicht gespeichert. Das Protokoll nennt nur Anzahlen, nie Codes, Schluessel oder IP-Adressen.
Beschreibung der Nachrichten: vermittler/README.md
"""
import argparse
import asyncio
import collections
import hashlib
import hmac
import ipaddress
import json
import logging
import os
import secrets
import signal
import socket
import ssl
import time

PROTOCOL = 2
MAGIC = b"VTMR"
KEY_BYTES = 16
COUNTER_BYTES = 8
PROOF_BYTES = 16
PUNCH_BYTES = len(MAGIC) + 1 + COUNTER_BYTES + PROOF_BYTES
# Ohne 0/O, 1/I/L: laesst sich am Telefon durchsagen
ALPHABET = "23456789ABCDEFGHJKMNPQRSTUVWXYZ"
CODE_LENGTH = 6
MAX_LINE = 4096
MAX_CERT = 3000
MAX_PACKET = 2048


class Limits:
    rooms = 50               # Raeume insgesamt
    rooms_per_ip = 4         # gleichzeitige Raeume je Anschluss
    opens_per_ip = 20        # neue Raeume je Anschluss und Zeitfenster
    misses_per_ip = 20       # falsche Codes je Anschluss und Zeitfenster
    joins_per_ip = 60        # Beitritte je Anschluss und Zeitfenster
    window = 600.0           # Zeitfenster in Sekunden
    guests = 12              # Ports je Raum (7 Gaeste und Platz fuer Wiedereinsteiger)
    connections = 300        # offene TCP-Verbindungen insgesamt
    connections_per_ip = 16
    hello = 10.0             # so schnell muessen TLS und danach die erste Nachricht fertig sein
    control_idle = 180.0     # Gastgeber meldet sich alle 10 s; beim Kartenaufbau steht das Spiel laenger
    room_life = 12 * 3600.0  # danach laeuft ein Code spaetestens ab
    room_idle = 120.0        # Gastgeber weder ueber TCP noch ueber UDP da: Raum schliessen
    unclaimed = 30.0         # Port, an dem sich nicht beide Seiten ausgewiesen haben
    guest_idle = 120.0       # Port ohne Pakete des Gastes
    rest = 60.0              # freigegebener Port ruht, bevor ihn jemand anderes bekommt
    down = 2_000_000.0       # Byte je Sekunde vom Gastgeber zu einem Gast
    up = 250_000.0           # Byte je Sekunde von einem Gast zum Gastgeber
    total = 25_000_000.0     # Byte je Sekunde insgesamt


def origin(address: str) -> str:
    """Anschluss fuer die Grenzen: IPv4-Adresse, bei IPv6 das /64-Netz."""
    ip = ipaddress.ip_address(address.split("%")[0])
    if ip.version == 6:
        if ip.ipv4_mapped:
            return str(ip.ipv4_mapped)
        return str(ipaddress.ip_network((ip, 64), strict=False))
    return str(ip)


class Bucket:
    """Datenmenge begrenzen; kurze Spitzen (Partiebeginn) bis zu drei Sekunden sind erlaubt."""

    def __init__(self, rate: float):
        self.rate = rate
        self.level = rate * 3.0
        self.at = time.monotonic()

    def take(self, size: int) -> bool:
        now = time.monotonic()
        self.level = min(self.rate * 3.0, self.level + (now - self.at) * self.rate)
        self.at = now
        if self.level < size:
            return False
        self.level -= size
        return True


class Counter:
    """Ereignisse je Anschluss im Zeitfenster."""

    def __init__(self, window: float):
        self.window = window
        self.seen = {}

    def _recent(self, who: str):
        times = self.seen.get(who)
        if times is None:
            return ()
        while times and times[0] < time.monotonic() - self.window:
            times.popleft()
        if not times:
            del self.seen[who]
        return times

    def count(self, who: str) -> int:
        return len(self._recent(who))

    def add(self, who: str) -> None:
        self.seen.setdefault(who, collections.deque()).append(time.monotonic())

    def tidy(self) -> None:
        for who in list(self.seen):
            self._recent(who)


def punch(role: bytes, port: int, counter: int, key: bytes) -> bytes:
    """Ausweis fuer einen UDP-Port; der Pruefwert gilt nur fuer diese Rolle, diesen Port und diesen Zaehler."""
    head = MAGIC + role + counter.to_bytes(COUNTER_BYTES, "big")
    return head + hmac.digest(key, head + port.to_bytes(2, "big"), hashlib.sha256)[:PROOF_BYTES]


def encrypted(data: bytes) -> bool:
    """Sieht das Paket nach DTLS aus? Nur fuer Pruefungen."""
    return len(data) >= 13 and 20 <= data[0] <= 23 and data[1] == 0xFE


class Slot(asyncio.DatagramProtocol):
    """Ein UDP-Port fuer genau einen Gast."""

    def __init__(self, relay: "Relay", room: "Room", port: int):
        self.relay = relay
        self.room = room
        self.port = port
        self.host_key = secrets.token_bytes(KEY_BYTES)
        self.guest_key = secrets.token_bytes(KEY_BYTES)
        self.pair_key = secrets.token_bytes(KEY_BYTES)  # fuer die direkte Verbindung der beiden Seiten
        self.counters = {b"H": 0, b"G": 0}
        self.host_addr = None
        self.guest_addr = None
        self.born = self.guest_seen = time.monotonic()
        self.down = Bucket(relay.limits.down)
        self.up = Bucket(relay.limits.up)
        self.transport = None

    def connection_made(self, transport):
        self.transport = transport
        sock = transport.get_extra_info("socket")
        for option in (socket.SO_RCVBUF, socket.SO_SNDBUF):
            try:
                sock.setsockopt(socket.SOL_SOCKET, option, 1 << 20)
            except OSError:
                pass

    def datagram_received(self, data, addr):
        if len(data) == PUNCH_BYTES and data.startswith(MAGIC):
            self._punch(data, addr)
        elif addr == self.host_addr:
            self.room.host_seen = time.monotonic()
            self._forward(data, self.guest_addr, self.down)
        elif addr == self.guest_addr:
            self.guest_seen = time.monotonic()
            self._forward(data, self.host_addr, self.up)
        else:
            self.relay.refused += 1

    def error_received(self, exc):
        pass

    def _punch(self, data, addr):
        """Ausweis: gilt auch spaeter noch, falls der Router einer Seite die Adresse wechselt."""
        role = data[len(MAGIC):len(MAGIC) + 1]
        counter = int.from_bytes(data[len(MAGIC) + 1:len(MAGIC) + 1 + COUNTER_BYTES], "big")
        key = {b"H": self.host_key, b"G": self.guest_key}.get(role)
        if key is None or counter <= self.counters[role] or not hmac.compare_digest(data, punch(role, self.port, counter, key)):
            self.relay.refused += 1
            return
        self.counters[role] = counter
        if role == b"H":
            self.host_addr = addr
            self.room.host_seen = time.monotonic()
        else:
            self.guest_addr = addr
            self.guest_seen = time.monotonic()

    def _forward(self, data, target, bucket):
        if target is None or len(data) > MAX_PACKET:
            return
        if not bucket.take(len(data)) or not self.relay.total.take(len(data)):
            self.relay.throttled += 1
            return
        self.relay.bytes += len(data)
        self.transport.sendto(data, target)

    def stale(self, now: float) -> bool:
        if self.host_addr is None or self.guest_addr is None:
            return now - self.born > self.relay.limits.unclaimed
        return now - self.guest_seen > self.relay.limits.guest_idle


class Room:
    def __init__(self, code: str, game: str, cert: str, who: str):
        self.code = code
        self.game = game
        self.cert = cert         # oeffentliches Zertifikat der Partie, geht mit dem Ticket an die Gaeste
        self.who = who
        self.key = secrets.token_hex(KEY_BYTES)
        self.born = self.host_seen = time.monotonic()
        self.writer = None       # Steuerverbindung des Gastgebers, None = gerade getrennt
        self.slots = {}
        self.pending = 0         # Ports, die gerade geoeffnet werden


class Relay:
    def __init__(self, ports, bind: str = "0.0.0.0", limits: Limits = None, echo: int = 0):
        self.limits = limits or Limits()
        self.bind = bind
        self.echo = echo         # Port des Adressdienstes, 0 = keiner
        self.free = collections.deque((port, 0.0) for port in ports)
        self.rooms = {}
        self.connections = collections.Counter()
        self.opens = Counter(self.limits.window)
        self.misses = Counter(self.limits.window)
        self.joins = Counter(self.limits.window)
        self.total = Bucket(self.limits.total)
        self.bytes = self.refused = self.throttled = 0

    # ------------------------------------------------------------ TCP

    async def listen(self, bind: str, port: int, tls: ssl.SSLContext = None) -> int:
        """Lauschen; liefert den Port. Die Grenzen je Anschluss gelten schon vor dem TLS-Handschlag."""
        self.server = socket.create_server((bind, port), backlog=100)
        self.server.setblocking(False)
        self.acceptor = asyncio.create_task(self._accept(tls))
        return self.server.getsockname()[1]

    def stop_listening(self) -> None:
        self.acceptor.cancel()
        self.server.close()

    async def _accept(self, tls) -> None:
        loop = asyncio.get_running_loop()
        tasks = set()
        while True:
            try:
                sock, address = await loop.sock_accept(self.server)
            except OSError:  # z. B. zu viele offene Dateien, Gegenstelle schon weg
                await asyncio.sleep(0.1)
                continue
            who = origin(address[0])
            if self.connections.total() >= self.limits.connections or self.connections[who] >= self.limits.connections_per_ip:
                sock.close()
                continue
            self.connections[who] += 1
            task = asyncio.create_task(self._welcome(sock, who, tls))
            tasks.add(task)
            task.add_done_callback(tasks.discard)

    async def _welcome(self, sock, who: str, tls) -> None:
        loop = asyncio.get_running_loop()
        reader = asyncio.StreamReader(limit=MAX_LINE, loop=loop)
        try:
            transport, protocol = await loop.connect_accepted_socket(
                lambda: asyncio.StreamReaderProtocol(reader, loop=loop), sock, ssl=tls,
                ssl_handshake_timeout=self.limits.hello if tls else None)
            await self._serve(reader, asyncio.StreamWriter(transport, protocol, reader, loop), who)
        except (OSError, asyncio.TimeoutError):  # auch ssl.SSLError: Gegenstelle spricht kein TLS
            sock.close()
        finally:
            self.connections[who] -= 1
            if self.connections[who] <= 0:
                del self.connections[who]

    async def _serve(self, reader, writer, who: str) -> None:
        try:
            hello = await self._read(reader, self.limits.hello)
            if hello is None:
                return
            if hello.get("v") != PROTOCOL:
                self._say(writer, op="error", why="protocol")
            elif hello.get("op") == "host":
                await self._host(reader, writer, who, hello)
            elif hello.get("op") == "join":
                self._say(writer, **await self._join(who, hello))
            else:
                self._say(writer, op="error", why="protocol")
            await asyncio.wait_for(writer.drain(), 5.0)
            # Die Gegenseite schliesst nach der Antwort selbst; so geht die Antwort nicht im Verbindungsende unter
            await asyncio.wait_for(reader.read(1), 1.0)
        except (OSError, asyncio.TimeoutError):
            pass
        finally:
            writer.close()

    async def _read(self, reader, limit: float):
        """Eine Zeile JSON; None bei Ende, Zeitgrenze oder Unsinn."""
        try:
            line = await asyncio.wait_for(reader.readline(), limit)
            data = json.loads(line) if line.endswith(b"\n") else None
        except (ValueError, RecursionError, OSError, asyncio.TimeoutError):
            return None
        return data if isinstance(data, dict) else None

    def _say(self, writer, **message) -> None:
        if writer is not None and not writer.is_closing():
            writer.write((json.dumps(message) + "\n").encode())

    async def _host(self, reader, writer, who: str, hello: dict) -> None:
        room = self._resume(hello) if hello.get("code") else self._open(who, hello)
        if isinstance(room, str):
            self._say(writer, op="error", why=room)
            return
        old, room.writer = room.writer, writer
        if old is not None:
            old.close()
        self._say(writer, op="room", code=room.code, key=room.key)
        for slot in room.slots.values():
            self._say(writer, **self._guest(slot))
        while True:
            message = await self._read(reader, self.limits.control_idle)
            if message is None or room.writer is not writer:
                break
            room.host_seen = time.monotonic()
            if message.get("op") == "ping":
                self._say(writer, op="pong")
            elif message.get("op") == "close":
                # Kurz warten, damit die Abmeldung des Spiels noch bei den Gaesten ankommt
                self.rooms.pop(room.code, None)
                asyncio.get_running_loop().call_later(2.0, self._close_room, room)
                return
        if room.writer is writer:
            room.writer = None
            room.host_seen = time.monotonic()

    def _open(self, who: str, hello: dict):
        game = hello.get("game")
        if not isinstance(game, str) or not 0 < len(game) <= 64:
            return "protocol"
        cert = hello.get("cert")
        if not isinstance(cert, str) or not len(cert) <= MAX_CERT or not cert.startswith("-----BEGIN CERTIFICATE-----"):
            return "protocol"
        if len(self.rooms) >= self.limits.rooms:
            return "busy"
        if sum(room.who == who for room in self.rooms.values()) >= self.limits.rooms_per_ip \
                or self.opens.count(who) >= self.limits.opens_per_ip:
            return "limit"
        self.opens.add(who)
        while True:
            code = "".join(secrets.choice(ALPHABET) for _ in range(CODE_LENGTH))
            if code not in self.rooms:
                break
        room = self.rooms[code] = Room(code, game, cert, who)
        return room

    def _resume(self, hello: dict):
        """Gastgeber war kurz getrennt und weist sich mit dem Schluessel seines Raums aus."""
        room = self.rooms.get(str(hello["code"]))
        if room is None or not hmac.compare_digest(str(hello.get("key", "")).encode(), room.key.encode()):
            return "unknown"
        return room

    async def _join(self, who: str, hello: dict) -> dict:
        if self.misses.count(who) >= self.limits.misses_per_ip or self.joins.count(who) >= self.limits.joins_per_ip:
            return {"op": "error", "why": "limit"}
        room = self.rooms.get(str(hello.get("code", "")))
        if room is None:
            self.misses.add(who)
            return {"op": "error", "why": "unknown"}
        self.joins.add(who)
        if hello.get("game") != room.game:
            return {"op": "error", "why": "version"}
        if room.writer is None:
            return {"op": "error", "why": "away"}
        if len(room.slots) + room.pending >= self.limits.guests:
            return {"op": "error", "why": "full"}
        room.pending += 1
        try:
            slot = await self._slot(room)
        finally:
            room.pending -= 1
        if slot is None:
            return {"op": "error", "why": "busy"}
        if self.rooms.get(room.code) is not room:
            slot.transport.close()
            self.free.append((slot.port, 0.0))
            return {"op": "error", "why": "unknown"}
        room.slots[slot.port] = slot
        self._say(room.writer, **self._guest(slot))
        return {"op": "ticket", "port": slot.port, "key": slot.guest_key.hex(), "cert": room.cert,
                "pair": slot.pair_key.hex(), "echo": self.echo}

    def _guest(self, slot: Slot) -> dict:
        return {"op": "guest", "port": slot.port, "key": slot.host_key.hex(), "pair": slot.pair_key.hex(), "echo": self.echo}

    async def _slot(self, room: Room):
        loop = asyncio.get_running_loop()
        for _ in range(len(self.free)):
            port, ready = self.free.popleft()
            if ready > time.monotonic():
                # Ports kommen in der Reihenfolge der Freigabe zurueck: die folgenden ruhen noch laenger
                self.free.appendleft((port, ready))
                return None
            try:
                _, slot = await loop.create_datagram_endpoint(lambda: Slot(self, room, port), local_addr=(self.bind, port))
                return slot
            except OSError:
                self.free.append((port, time.monotonic() + self.limits.rest))
        return None

    # ------------------------------------------------------------ Aufraeumen

    def _close_slot(self, room: Room, slot: Slot) -> None:
        room.slots.pop(slot.port, None)
        slot.transport.close()
        self.free.append((slot.port, time.monotonic() + self.limits.rest))
        self._say(room.writer, op="gone", port=slot.port)

    def _close_room(self, room: Room) -> None:
        for slot in list(room.slots.values()):
            self._close_slot(room, slot)
        if self.rooms.get(room.code) is room:
            del self.rooms[room.code]
        if room.writer is not None:
            room.writer.close()

    def tidy(self) -> None:
        now = time.monotonic()
        for room in list(self.rooms.values()):
            away = room.writer is None and now - room.host_seen > self.limits.room_idle
            if away or now - room.born > self.limits.room_life:
                self._close_room(room)
                continue
            for slot in list(room.slots.values()):
                if slot.stale(now):
                    self._close_slot(room, slot)
        for counter in (self.opens, self.misses, self.joins):
            counter.tidy()

    async def housekeeping(self, every: float = 5.0, report: float = 600.0) -> None:
        last = time.monotonic()
        while True:
            await asyncio.sleep(every)
            self.tidy()
            if time.monotonic() - last >= report:
                last = time.monotonic()
                print(self.status(), flush=True)

    def status(self) -> str:
        return "STAND Räume=%d Gäste=%d weitergeleitet=%.1f MB abgewiesen=%d gebremst=%d" % (
            len(self.rooms), sum(len(room.slots) for room in self.rooms.values()), self.bytes / 1e6, self.refused, self.throttled)


class Certificate:
    """TLS-Zertifikat der Anmeldung; nach einer Erneuerung der Dateien gilt fuer neue Verbindungen das neue."""

    def __init__(self, chain: str, key: str):
        self.files = (chain, key)
        self.context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        self.context.minimum_version = ssl.TLSVersion.TLSv1_2
        self.context.load_cert_chain(chain, key)
        self.stamp = self._stamp()

    def _stamp(self):
        return [os.stat(name).st_mtime_ns for name in self.files]

    def refresh(self) -> bool:
        try:
            stamp = self._stamp()
            if stamp == self.stamp:
                return False
            self.stamp = stamp
            # Erst pruefen, damit ein halb geschriebenes Paar das gueltige nicht ersetzt
            ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER).load_cert_chain(*self.files)
            self.context.load_cert_chain(*self.files)
        except OSError:
            print("ZERTIFIKAT nicht lesbar, das bisherige bleibt", flush=True)
            return False
        print("ZERTIFIKAT neu geladen", flush=True)
        return True


async def renew(certificate: Certificate, every: float = 60.0) -> None:
    while True:
        await asyncio.sleep(every)
        certificate.refresh()


def port_range(text: str):
    first, last = (int(part) for part in text.split("-"))
    if not 0 < first <= last < 65536:
        raise argparse.ArgumentTypeError("Portbereich, z. B. 27120-27319")
    return range(first, last + 1)


async def run(args) -> None:
    # asyncio nennt in Fehlermeldungen Gegenstellen; Adressen gehoeren nicht ins Protokoll
    logging.getLogger("asyncio").setLevel(logging.CRITICAL + 1)
    relay = Relay(args.udp, args.bind, echo=args.adressport)
    certificate = Certificate(args.zertifikat, args.schluessel) if args.zertifikat else None
    await relay.listen(args.bind, args.port, certificate.context if certificate else None)
    print("VERMITTLER bereit: TCP %d, UDP %d-%d" % (args.port, args.udp[0], args.udp[-1]), flush=True)
    stop = asyncio.Event()
    for name in ("SIGTERM", "SIGINT"):
        try:
            asyncio.get_running_loop().add_signal_handler(getattr(signal, name), stop.set)
        except NotImplementedError:  # Windows
            pass
    chores = [asyncio.create_task(relay.housekeeping())]
    if certificate:
        chores.append(asyncio.create_task(renew(certificate)))
    await stop.wait()
    for chore in chores:
        chore.cancel()
    relay.stop_listening()
    for room in list(relay.rooms.values()):
        relay._close_room(room)
    print(relay.status().replace("STAND", "ENDE"), flush=True)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--port", type=int, default=27110, help="TCP-Port fuer Raeume und Codes")
    parser.add_argument("--udp", type=port_range, default=port_range("27120-27319"), help="UDP-Ports, einer je Gast")
    parser.add_argument("--bind", default="0.0.0.0")
    parser.add_argument("--adressport", type=int, default=0, help="UDP-Port, auf dem adressdienst.py unter derselben Adresse laeuft")
    parser.add_argument("--zertifikat", help="TLS-Zertifikat mit Kette (PEM), gueltig fuer den Namen, den die Spieler eintragen")
    parser.add_argument("--schluessel", help="zugehoeriger privater Schluessel (PEM)")
    parser.add_argument("--tls-davor", action="store_true", help="TLS beendet ein vorgeschalteter Dienst (z. B. Traefik)")
    args = parser.parse_args()
    if bool(args.zertifikat) != bool(args.schluessel):
        parser.error("--zertifikat und --schluessel gehoeren zusammen")
    if not args.zertifikat and not args.tls_davor and args.bind != "127.0.0.1":
        parser.error("ohne Zertifikat nur mit --bind 127.0.0.1 (Tests) oder --tls-davor")
    try:
        asyncio.run(run(args))
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
