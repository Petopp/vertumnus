#!/usr/bin/env python3
"""Verschluesselung der Internetpartien ohne Spiel: echter Vermittler, echte Netzdateien des Spiels, eigene Zertifikate.
Geprueft: abgelaufenes, fremdes und unbekanntes Zertifikat, Vermittler ohne TLS, vertauschtes Zertifikat der Partie, Mitschnitt
beider Wege ohne Klartext, erneuertes Zertifikat, Verbindung ohne Handschlag.
Aufruf: python3 tests/run.py krypto   (rund eine halbe Minute)"""
import asyncio
import os
import shutil
import ssl
import subprocess
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "vermittler"))
import adressdienst  # noqa: E402
import vermittler as v  # noqa: E402

bad = 0


def check(label, ok, extra=""):
    global bad
    bad += not ok
    print("T %s %s %s" % ("ok    " if ok else "FEHLER", label, extra), flush=True)


def project(folder: Path) -> Path:
    """Leeres Godot-Projekt nur mit den Netzdateien."""
    shutil.rmtree(folder, ignore_errors=True)
    (folder / "scripts" / "net").mkdir(parents=True)
    (folder / "project.godot").write_text('config_version=5\n[application]\nconfig/name="VertumnusKrypto"\n', encoding="utf-8")
    for name in ("relay_client.gd", "relay_tunnel.gd"):
        shutil.copy(HERE.parent / "scripts" / "net" / name, folder / "scripts" / "net" / name)
    shutil.copy(HERE / "t_krypto.gd", folder / "t_krypto.gd")
    return folder


def certificates(godot: str, folder: Path) -> Path:
    """Testzertifikate einmal anlegen: gut, abgelaufen, fremder_name (je .crt und .key)."""
    target = folder / "zertifikate"
    if not (target / "fremder_name.crt").exists():
        target.mkdir(parents=True, exist_ok=True)
        subprocess.run([godot, "--headless", "--path", str(project(folder / "projekt")), "-s", "t_krypto.gd", "--", "zertifikate", str(target)],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=60, check=True)
    return target


class Tap:
    """TCP-Weg mitschneiden: 28220 -> 28210."""

    def __init__(self):
        self.seen = bytearray()

    async def serve(self, reader, writer):
        far_reader, far_writer = await asyncio.open_connection("127.0.0.1", 28210)

        async def pump(source, target):
            try:
                while data := await source.read(4096):
                    self.seen += data
                    target.write(data)
                    await target.drain()
            except OSError:
                pass
            target.close()
        await asyncio.gather(pump(reader, far_writer), pump(far_reader, writer))


async def main(godot: str, folder: Path):
    certs = certificates(godot, folder)
    udp = []

    class Slot(v.Slot):
        def datagram_received(self, data, addr):
            udp.append(data)
            super().datagram_received(data, addr)
    v.Slot = Slot

    def tls(name):
        return v.Certificate(str(certs / (name + ".crt")), str(certs / (name + ".key"))).context

    class Swapped(v.Relay):
        async def _join(self, who, hello):
            answer = await super()._join(who, hello)
            if "cert" in answer:
                answer["cert"] = (certs / "gut.crt").read_text()
            return answer
    relays = []
    for port, name, kind in ((28210, "gut", v.Relay), (28211, "abgelaufen", v.Relay), (28212, "fremder_name", v.Relay), (28213, "", v.Relay), (28214, "gut", Swapped)):
        relay = kind(range(28230 + (port - 28210) * 10, 28240 + (port - 28210) * 10), "127.0.0.1")
        await relay.listen("127.0.0.1", port, tls(name) if name else None)
        relays.append(relay)
    # Direkte Verbindung: eigener Vermittler mit Adressdienst, zaehlt die Spieldaten, die noch ueber ihn laufen
    loop = asyncio.get_running_loop()
    passed = [0]

    class Counted(v.Slot):
        def _forward(self, data, target, bucket):
            passed[0] += v.encrypted(data)
            super()._forward(data, target, bucket)

    class Direct(v.Relay):
        async def _slot(self, room):
            v.Slot = Counted
            try:
                return await super()._slot(room)
            finally:
                v.Slot = Slot
    relay = Direct(range(28280, 28288), "127.0.0.1", echo=28289)
    await loop.create_datagram_endpoint(adressdienst.Echo, local_addr=("127.0.0.1", 28289))
    await relay.listen("127.0.0.1", 28215, tls("gut"))
    marks = {}
    for label in ("direkt_an", "direkt_aus", "vermittler_weg"):
        (certs / label).unlink(missing_ok=True)

    async def watch():
        for label in ("direkt_an", "direkt_aus", "vermittler_weg"):
            while not (certs / label).exists():
                await asyncio.sleep(0.02)
            marks[label] = passed[0]
        # Wie ein Neustart: Raum, Ports und Anmeldung sind weg
        relay.stop_listening()
        for room in list(relay.rooms.values()):
            relay._close_room(room)
    watching = asyncio.create_task(watch())
    tap = Tap()
    await asyncio.start_server(tap.serve, "127.0.0.1", 28220)
    (certs / "code").unlink(missing_ok=True)
    proc = await asyncio.create_subprocess_exec(godot, "--headless", "--path", str(project(folder / "projekt")), "-s", "t_krypto.gd", "--", "pruefen", str(certs),
                                                stdout=asyncio.subprocess.PIPE, stderr=asyncio.subprocess.STDOUT)
    try:
        text = (await asyncio.wait_for(proc.communicate(), 90))[0].decode("utf-8", "replace")
    except asyncio.TimeoutError:
        proc.kill()
        text = ""
    # Meldungen zu abgelehnten Zertifikaten sind hier gewollt, Skriptfehler nicht
    print("\n".join(line for line in text.splitlines() if line.startswith("T ") or "SCRIPT ERROR" in line or "Parse Error" in line))
    check("Spielseite ohne Fehler durchgelaufen", "T Fehler gesamt 0" in text and "SCRIPT ERROR" not in text, "" if text else "Zeitgrenze")
    watching.cancel()
    check("direkte Spieldaten gehen am Vermittler vorbei", marks.get("direkt_aus", 9999) - marks.get("direkt_an", 0) < 10, marks)
    check("bei Stoerung uebernimmt der Vermittler", marks.get("vermittler_weg", 0) - marks.get("direkt_aus", 0) > 50, marks)
    code = (certs / "code").read_text() if (certs / "code").exists() else "??????"
    leaks = [word for word in (code.encode(), b"GEHEIM", b"ticket", b"CERTIFICATE", b'"key"') if word in tap.seen or any(word in data for data in udp)]
    check("Mitschnitt ohne Code, Schluessel und Klartext", len(tap.seen) > 5000 and not leaks, "%d Byte TCP, %d UDP-Pakete %s" % (len(tap.seen), len(udp), leaks))
    odd = [data[:4] for data in udp if not v.encrypted(data) and not data.startswith(v.MAGIC)]
    check("ueber UDP nur DTLS und Ausweise", len(udp) > 300 and not odd, odd[:3])

    # Verbindung ohne Handschlag zaehlt zu den Grenzen und wird beendet
    small = v.Limits()
    small.hello, small.connections_per_ip = 1.0, 2
    relay = v.Relay(range(28290, 28292), "127.0.0.1", small)
    chain, key = folder / "wechsel.crt", folder / "wechsel.key"
    shutil.copy(certs / "gut.crt", chain)
    shutil.copy(certs / "gut.key", key)
    certificate = v.Certificate(str(chain), str(key))
    port = await relay.listen("127.0.0.1", 0, certificate.context)
    silent = [await asyncio.open_connection("127.0.0.1", port) for _ in range(3)]
    begin = time.monotonic()
    await asyncio.wait_for(silent[2][0].read(), 0.5)
    check("stumme Verbindungen begrenzt", time.monotonic() - begin < 0.5 and relay.connections.total() == 2)
    await asyncio.wait_for(silent[0][0].read(), 3.0)
    await asyncio.sleep(0.2)
    check("ohne Handschlag nach der Frist beendet", relay.connections.total() == 0)

    # Erneuertes Zertifikat gilt ohne Neustart; ein kaputtes ersetzt das gueltige nicht
    async def shown():
        context = ssl.create_default_context()
        context.check_hostname, context.verify_mode = False, ssl.CERT_NONE
        _, writer = await asyncio.open_connection("127.0.0.1", port, ssl=context)
        der = writer.get_extra_info("ssl_object").getpeercert(True)
        writer.close()
        return ssl.DER_cert_to_PEM_cert(der).split()

    def swap(name):
        for end, target in ((".crt", chain), (".key", key)):
            target.write_text((certs / (name + end)).read_text())
            os.utime(target, ns=(time.time_ns(), time.time_ns()))
        return certificate.refresh()
    swap("fremder_name")
    check("erneuertes Zertifikat ohne Neustart", await shown() == (certs / "fremder_name.crt").read_text().split())
    key.write_text("kaputt")
    certificate.refresh()
    check("kaputte Datei: bisheriges Zertifikat bleibt", await shown() == (certs / "fremder_name.crt").read_text().split())


if __name__ == "__main__":
    asyncio.run(main(sys.argv[1], Path(sys.argv[2])))
    print("T Fehler gesamt", bad)
    sys.exit(1 if bad else 0)
