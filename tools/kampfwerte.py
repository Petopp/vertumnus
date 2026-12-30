#!/usr/bin/env python3
"""Eigene Kampfwerte und Tooltip-Hinweise: schreibt in data/units.json hp, attack, range, speed, vision,
splash_radius, splash_friendly und special, dazu den Abschnitt special in tools/sprachen/tr_other.txt.

Aufruf: python3 -B tools/kampfwerte.py [--zeigen], danach tools/spielwerte.py (Kosten) und tools/sprachen/build_names.py.

Regel: Grundkurve des Bereichs (Land, See, Luft, Laeufer) je Epoche x Faktor der Einheit. Reichweite und Tempo folgen dem
Vorbild in der Wirklichkeit, zusammengestaucht auf Spielmass: Schleuder < Bogen < Langbogen, Muskete kurz, Gewehr weiter,
Scharfschuetze, Moerser, Geschuetz, schwere Artillerie am weitesten; Reiter sind schneller als Fussvolk, Elefanten nicht.
Wer gegen wen stark ist, steht in scripts/game/combat/combat_system.gd (_damage_multiplier).
Drohnen und Stoersender haben schon eigene Werte (drone_system.gd) und bekommen hier nur ihren Hinweis."""
from pathlib import Path
import json
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
import spielwerte

ROOT = Path(__file__).resolve().parents[1]
UNITS = ROOT / "data/units.json"
TABLE = ROOT / "tools/sprachen/tr_other.txt"
# Bereich: (Leben, Zuwachs, Angriff, Zuwachs, erste Epoche der Kurve)
CURVES = {"land": (90, 1.17, 9, 1.155, 1), "see": (160, 1.24, 10, 1.2, 1), "luft": (400, 1.2, 22, 1.8, 10), "laeufer": (1400, 1.2, 75, 1.2, 13)}

# Kennung | Leben | Angriff | Reichweite | Tempo | Flaeche (Radius, 0 = Einzelziel) | Hinweis
VALUES = {"land": """
citizen .7 .45 1.5 5.2 0 citizen
club_man 1.35 1 1.6 4.9 0 sword
rock_thrower .95 .95 6 4.9 0 thrower
spear_man .95 1.45 1.8 4.9 0 spear
wall_breaker 1.3 4.3 1.8 4 1.5 breaker
mace_man 1.4 1.2 1.6 4.9 0 sword
short_sword 1.45 1.15 1.6 5 0 sword
phalanx 1.15 1.35 2.2 4.6 0 spear
javelin_thrower .85 1.05 6.5 5.2 0 thrower
barbarian 1.35 1.2 1.6 5.3 0 sword
viking 1.35 1.3 1.6 5.2 0 sword
pilum 1 1.05 6 5 0 thrower
long_sword 1.6 1.35 1.7 4.8 0 sword
pike_man 1.15 1.65 2.4 4.7 0 spear
halberdier 1.2 1.6 2.2 4.8 0 spear
slinger .7 .85 8 5.1 0 bow
simple_bowman 0.9 1.1 9 5.1 0 bow
composite_bow 0.85 1.01 9.5 5.1 0 bow
cross_bow .8 2.1 9 4.9 0 bow
long_bow .9 1.15 11 5 0 bow
arquebus 1.1 1.9 7.5 4.9 0 musket
carabineer 1.6 2.3 7.5 4.8 0 musket
musketeer 1.15 1.75 8 5 0 musket
elite_guard 1.4 1.75 8 5 0 musket
hand_cannoneer 1 1.75 7 4.6 2.5 blast
grenadier 1.2 1.6 7.5 5 0 musket
partisan .95 1.15 9 5.4 0 musket
doughboy 1 1.4 10 5.2 0 rifle
sharpshooter 0.8 4.2 13 5.1 0 sniper
machine_gun 1.25 2.15 11 4.5 2.5 machinegun
grenade_launcher 1.1 .7 9 4.8 2.5 antitank
marine 1.1 1.35 10.5 5.4 0 rifle
flame_thrower 1 1 4.5 4.8 2.5 flame
bazooka 1.05 .8 9 4.9 2.5 antitank
stinger_soldier .6 1.25 15 4.9 3 antiair
heavy_mortar .8 2.5 15 4.2 5 blast
sentinel 1.05 1.25 11 5.4 0 laser_foot
guardian 1.15 1.25 11.5 5.4 0 laser_foot
horseman 2.15 1.55 2 6.8 0 rider
bronze_cavalry 2.15 1.7 2.2 6.8 0 lancer
war_elephant 4.2 2.3 2 4.4 0 elephant
chariot_archer 1.4 1.3 8 6.6 0 horse_archer
elephant_archer 4 1.7 9 4.3 0 elephant_archer
cataphract 2.8 1.65 2 6.4 0 rider
persian_cavalry 1.93 1.66 2.2 7.2 0 lancer
knight 2.45 2 2.4 6.6 0 lancer
cavalry_archer 1.5 1.65 8.5 7.2 0 horse_archer
cuirassier 2.75 2.05 2 6.6 0 rider
dragoon 1.65 2.1 7 6.9 0 horse_gun
imperial_cuirassier 2.6 2.3 2 6.7 0 rider
ram 2.6 7.5 2.2 3.3 1.5 ram
heavy_ram 2.7 8.5 2.2 3.3 1.5 ram
stone_thrower 1.1 4 13.5 3.6 3 blast
catapult 1.1 5.8 13 3.4 3 wrecker
ballista 1 3.5 12.5 3.6 2.5 blast
trebuchet 1.1 7.8 17 3 3.5 wrecker
culverin_cannon .95 3.7 14 3.7 3 blast
basilisk_cannon 1.4 6.8 14 3.5 3.5 wrecker
bombard .8 5.8 15 3.4 4 wrecker
bronze_cannon .9 3.3 14.5 3.9 3.5 blast
serpentine_cannon 1.25 8 15 3.7 3.5 wrecker
57mm_at_gun 1 1.7 13 3.8 2 antitank
howitzer_cannon 1.25 7.2 17 3.8 5 wrecker
artillery .65 4.8 18 3.8 6 blast
trench_mortar .85 2.6 13 4.2 4 blast
120mm_at_gun .9 1.6 14 3.9 2 antitank
siege_howitzer 1.3 8 18 4.4 5 wrecker
heavy_artillery 0.75 4.8 19 4.2 6 blast
pulse_at_gun .9 1.5 14.5 4.1 2 antitank
anti_aircraft_tank 1 1.9 15 6.6 4 antiair
plasma_at_gun .9 1.5 15 4.2 2 antitank
a7v 1.3 2.6 9.5 4 2.5 tank_ap
mkv 1.2 2.3 9 3.8 3 tank_he
halftrack 1.1 1.5 12 6.2 0 antiair
panzer 1.3 2.7 11 5.9 2.5 tank_ap
sherman 1.1 2.4 10.5 6.2 3 tank_he
leopard 1.25 2.6 13 7.2 2.5 tank_ap
m1 1.3 2.6 13 7.2 3 tank_he
laser_tank 1.45 2.8 13.5 7.4 0 laser
heavy_laser_tank 1.6 3.2 14 7 0 laser
""", "see": """
fishing_raft .6 0 0 5 0 fishing
fishing_boat_bronze .9 0 0 5.4 0 fishing
fishing_boat_imperial .55 0 0 5.6 0 fishing
fishing_boat_trawler .5 0 0 5.8 0 fishing
fishing_boat_digital .45 0 0 6.2 0 fishing
transport_raft .75 0 0 5 0 transport
transport_copper .95 0 0 5.2 0 transport
transport_bronze 1.15 0 0 5.4 0 transport
transport_imperial .75 0 0 5.8 0 transport
transport_atomic .7 0 0 6 0 transport
heavy_transport_ship .45 0 0 6.2 0 transport
war_raft 1.1 1 7 5 0 frigate
frigate_copper 1.15 1.1 8 5.8 0 frigate
frigate_bronze 1.15 1.1 8.5 6 0 frigate
frigate_byzantine 1.15 1.1 9 6 0 frigate
frigate_middle 1.2 1.1 9.5 6 0 frigate
frigate_renaissance 1.2 1.25 11 6.2 0 frigate
frigate_imperial 1.25 1.3 11.5 6.4 0 frigate
frigate_royal 1.3 1.35 12 6.5 0 frigate
good_hope 1.2 1.05 14 6.8 0 frigate
frigate_world_war 1.15 1.1 15 7.2 0 destroyer
missile_frigate 1.1 1.3 18 7.4 0 destroyer
galley_copper 1.4 1.2 6 7 0 galley
galley_bronze 1.4 1.2 6.5 7 0 galley
galley_byzantine 1.4 1.2 7 7 0 galley
galley_middle 1.4 1.2 7.5 7 0 galley
galleon_renaissance 1.45 1.1 10.5 5.8 0 galleon
galleon_imperial 1.45 1.1 11 5.9 0 galleon
galleon_royal 1.5 1.1 11.5 6 0 galleon
battleship_copper 2.5 2.3 9 4.9 3 battleship
battleship_bronze 2.5 2.3 9.5 5 3 battleship
battleship_byzantine 2.5 2.3 10 5 3 battleship
battleship_middle 2.6 2.3 10.5 5 3 battleship
battleship_imperial 2.9 2.5 13 5.3 3.5 battleship
battleship_royal 3.4 2.5 13.5 5.4 3.5 battleship
dreadnought 3.4 2.4 18 5.6 4 battleship
bismarck 3.4 2.4 20 6 4.5 battleship
capital_ship 2.8 2.3 22 6.4 5 battleship
gunboat_cruiser 1.9 1 12 6.6 2 cruiser
dardo_cruiser 1.7 1.2 15 7 2.5 cruiser_sub
air_defense_cruiser 1.5 1.1 18 7.2 3 cruiser_sub
u_boat .8 2.4 10 5 0 submarine
nautilus .75 2.6 11 5.8 0 submarine
hunter_submarine .7 2.4 12 6.4 0 submarine
trident .47 10 20 5.6 0 missile_sub
missile_submarine .47 10.8 22 6 0 missile_sub
enterprise_carrier 4.4 0 0 6 0 carrier
supercarrier 3.1 0 0 6.4 0 carrier
""", "luft": """
fokker_dr_1 .8 .85 7 9.8 0 fighter
sopwith .85 .85 7 9.8 0 fighter
me_109 .9 .7 8 9.8 0 fighter
spitfire .95 .7 8 9.8 0 fighter
p_51 1 .75 8 9.8 0 fighter
me_262 1.05 .85 8 9.8 0 fighter
typhoon 1 .95 8 9.8 0 striker
corsair .95 .6 8 9.8 2.5 carrier_plane
f_15 1.15 2.5 11 9.8 0 fighter
f_14 1.05 1.6 11 9.8 2.5 carrier_plane
a_10 1.45 1.7 8 9.8 2 striker
multirole_fighter 1 1.6 11 9.8 0 striker
supersonic_fighter 1.1 1.9 12 9.8 0 fighter
carrier_fighter 1 1 12 9.8 2.5 carrier_plane
plasma_fighter 1.05 1.05 12 9.8 0 striker
space_fighter 1.15 1.35 13 9.8 0 fighter
gotha 1.9 4 8 9.8 5 bomber
he_111 2.2 2.9 8 9.8 6 bomber
b_17 2.7 3.3 8 9.8 6 bomber
f_117 .95 1.35 8 9.8 3 bomber
b_2 2 1.45 8 9.8 7 bomber
stealth_bomber 2 1 8 9.8 7 bomber
b_29 1.1 61 8 9.8 18 atomic
b_52 1 38 8 9.8 18 atomic
heavy_atomic_bomber .9 25 8 9.8 18 atomic
helicopter_transport .95 0 8 6.6 0 air_transport
heavy_transport_helicopter .95 0 8 7 0 air_transport
helicopter_gunship .85 .55 10 9.4 2 gunship
helicopter_at 1.2 1 12 9.4 0 gunship
battle_helicopter .8 .33 11 9.6 2 gunship
tank_hunter_helicopter 1.3 .8 13 9.4 0 gunship
sea_king .6 2.2 10 7 0 sub_hunter
submarine_hunter_helicopter .6 1 11 7.4 0 sub_hunter
""", "laeufer": """
hover_walker .95 1.05 9 8 2.5 walker
assault_walker .7 1.25 10 7.6 2 walker_light
amphibious_walker 1.5 1.3 11 6 2.5 walker_heavy
tank_hunter_walker 1.05 1.5 13 7 0 walker
repair_walker 1.6 0.8 9 7 0 walker_heavy
demolition_walker .7 2 5 6.6 5 walker_close
antimatter_walker .6 1.4 13 7 3 walker_air
hover_walker_ii .95 1.05 9.5 8.2 2.5 walker
assault_walker_ii .7 1.25 10.5 7.8 2 walker_light
amphibious_walker_ii 1.5 1.3 11.5 6.2 2.5 walker_heavy
tank_hunter_walker_ii 1.05 1.5 13.5 7.2 0 walker
heavy_battle_walker 1.4 3.4 12 5.4 4 walker_heavy
time_walker 1 1.1 11 8 0 walker
cloaked_walker 1.4 1.2 10 6.8 0 walker_heavy
"""}
OWN_HINT = {"scout_drone": "drone_scout", "interceptor_drone": "drone_hunter", "kamikaze_drone": "drone_ram",
    "attack_drone": "drone_rocket", "swarm_drone": "drone_swarm", "transport_drone": "drone_cargo", "jammer": "jammer", "geologist": "geologist", "survey_ship": "survey_ship", "oil_tanker": "tanker"}
# Muss zu TRANSPORTS und CARRIER_SLOTS in scripts/game/world.gd passen (geprueft in tests/t_kampf.gd)
CARRY = {"transport_raft": 8, "transport_copper": 12, "transport_bronze": 14, "transport_imperial": 18, "transport_atomic": 24,
    "heavy_transport_ship": 30, "helicopter_transport": 5, "heavy_transport_helicopter": 10, "enterprise_carrier": 10, "supercarrier": 10}

# Hinweis | Englisch | Deutsch | Franzoesisch | Spanisch. Nur was die Kampfregeln wirklich tun.
HINTS = """
citizen|Gathers, builds and repairs|Sammelt, baut und repariert|Récolte, construit et répare|Recolecta, construye y repara
sword|Close combat: strong against foot soldiers|Nahkampf: stark gegen Fußsoldaten|Corps à corps : fort contre les fantassins|Cuerpo a cuerpo: fuerte contra la infantería
spear|Close combat: strong against cavalry|Nahkampf: stark gegen Reiter|Corps à corps : fort contre la cavalerie|Cuerpo a cuerpo: fuerte contra la caballería
thrower|Throws over a short distance|Wirft auf kurze Entfernung|Lance à courte distance|Lanza a corta distancia
breaker|Smashes walls and buildings at close range|Zertrümmert Mauern und Gebäude aus der Nähe|Démolit murs et bâtiments de près|Derriba muros y edificios de cerca
bow|Ranged: strong against foot soldiers, nearly useless against armour and buildings|Fernkampf: stark gegen Fußsoldaten, fast wirkungslos gegen Panzer und Gebäude|À distance : fort contre les fantassins, presque sans effet sur blindés et bâtiments|A distancia: fuerte contra la infantería, casi inútil contra blindados y edificios
musket|Firearm with a short range, strong against soldiers and cavalry|Feuerwaffe mit kurzer Reichweite, stark gegen Soldaten und Reiter|Arme à feu à courte portée, forte contre soldats et cavaliers|Arma de fuego de corto alcance, fuerte contra soldados y jinetes
rifle|Rifle: strong against soldiers, weak against armour; also hits drones|Gewehr: stark gegen Soldaten, schwach gegen Panzer; trifft auch Drohnen|Fusil : fort contre les soldats, faible contre les blindés ; touche aussi les drones|Fusil: fuerte contra soldados, débil contra blindados; también alcanza drones
sniper|Hits single soldiers from very far away; also hits drones|Trifft einzelne Soldaten aus sehr großer Entfernung; trifft auch Drohnen|Touche des soldats isolés de très loin ; touche aussi les drones|Alcanza a soldados aislados desde muy lejos; también alcanza drones
machinegun|Hits several soldiers standing close together; also hits drones|Trifft mehrere Soldaten, die dicht beieinander stehen; trifft auch Drohnen|Touche plusieurs soldats groupés ; touche aussi les drones|Alcanza a varios soldados agrupados; también alcanza drones
flame|Very short range: strong against soldiers and buildings|Sehr kurze Reichweite: stark gegen Soldaten und Gebäude|Très courte portée : fort contre soldats et bâtiments|Alcance muy corto: fuerte contra soldados y edificios
antitank|Pierces armour, weak against soldiers|Durchschlägt Panzer, schwach gegen Soldaten|Perce les blindages, faible contre les soldats|Perfora blindajes, débil contra soldados
antiair|Air defence: strong against aircraft, weak against everything else|Flugabwehr: stark gegen Flugzeuge, schwach gegen alles andere|Défense antiaérienne : forte contre les avions, faible contre le reste|Defensa aérea: fuerte contra aviones, débil contra lo demás
laser_foot|Laser weapon: equally strong against every target; also hits drones|Laserwaffe: gegen jedes Ziel gleich stark; trifft auch Drohnen|Arme laser : aussi forte contre toute cible ; touche aussi les drones|Arma láser: igual de fuerte contra todo; también alcanza drones
laser|Laser cannon: equally strong against every target|Laserkanone: gegen jedes Ziel gleich stark|Canon laser : aussi fort contre toute cible|Cañón láser: igual de fuerte contra todo
rider|Fast in close combat, vulnerable to spears|Schnell im Nahkampf, anfällig für Speere|Rapide au corps à corps, vulnérable aux lances|Rápido cuerpo a cuerpo, vulnerable a las lanzas
lancer|Fast lancer: strong against other cavalry, vulnerable to spears|Schneller Lanzenreiter: stark gegen andere Reiter, anfällig für Speere|Lancier rapide : fort contre la cavalerie, vulnérable aux lances|Lancero rápido: fuerte contra la caballería, vulnerable a las lanzas
horse_archer|Shoots from a distance and gets away quickly|Schießt aus der Entfernung und ist schnell wieder weg|Tire à distance et s'éloigne vite|Dispara a distancia y se aleja rápido
horse_gun|Mounted gunner with a short range|Berittener Schütze mit kurzer Reichweite|Tireur monté à courte portée|Tirador montado de corto alcance
elephant|Slow, but takes a great deal of damage; vulnerable to spears|Langsam, hält aber sehr viel aus; anfällig für Speere|Lent mais très résistant ; vulnérable aux lances|Lento pero muy resistente; vulnerable a las lanzas
elephant_archer|Archers on an elephant: slow, but takes a great deal of damage|Bogenschützen auf dem Elefanten: langsam, hält aber sehr viel aus|Archers sur éléphant : lent mais très résistant|Arqueros en elefante: lento pero muy resistente
ram|Must get up close: very strong against walls and buildings|Muss dicht heran: sehr stark gegen Mauern und Gebäude|Doit s'approcher : très fort contre murs et bâtiments|Debe acercarse: muy fuerte contra muros y edificios
wrecker|Long range: strong against walls and buildings|Große Reichweite: stark gegen Mauern und Gebäude|Longue portée : fort contre murs et bâtiments|Largo alcance: fuerte contra muros y edificios
blast|Hits an area: strong against groups of soldiers, weak against buildings|Trifft eine Fläche: stark gegen Gruppen von Soldaten, schwach gegen Gebäude|Touche une zone : fort contre les groupes de soldats, faible contre les bâtiments|Daña un área: fuerte contra grupos de soldados, débil contra edificios
tank_ap|Armour-piercing shells: strong against tanks|Panzerbrechende Granaten: stark gegen Panzer|Obus perforants : fort contre les chars|Proyectiles perforantes: fuerte contra tanques
tank_he|High-explosive shells: strong against soldiers|Sprenggranaten: stark gegen Soldaten|Obus explosifs : fort contre les soldats|Proyectiles explosivos: fuerte contra soldados
fishing|Catches fish|Fängt Fische|Pêche du poisson|Captura peces
transport|Carries up to N units across the water|Bringt bis zu N Einheiten über das Wasser|Transporte jusqu'à N unités sur l'eau|Lleva hasta N unidades por el agua
frigate|Versatile warship|Vielseitiges Kriegsschiff|Navire de guerre polyvalent|Buque de guerra versátil
destroyer|Fast warship that finds and fights submarines|Schnelles Kriegsschiff, findet und bekämpft U-Boote|Navire rapide qui repère et combat les sous-marins|Buque rápido que detecta y combate submarinos
galley|Fast rowing ship with a short range|Schnelles Ruderschiff mit kurzer Reichweite|Navire à rames rapide à courte portée|Barco de remos rápido de corto alcance
galleon|Sturdy sailing ship with many guns|Robustes Segelschiff mit vielen Geschützen|Voilier robuste aux nombreux canons|Velero robusto con muchos cañones
battleship|Slow, heavily armoured, hits hard and over a wide area|Langsam, stark gepanzert, trifft hart und in der Fläche|Lent, très blindé, frappe fort et sur une zone|Lento, muy blindado, golpea fuerte y en área
cruiser|Also shoots at aircraft|Schießt auch auf Flugzeuge|Tire aussi sur les avions|También dispara a aviones
cruiser_sub|Also shoots at aircraft and finds submarines|Schießt auch auf Flugzeuge und findet U-Boote|Tire aussi sur les avions et repère les sous-marins|También dispara a aviones y detecta submarinos
submarine|Dives: only submarine hunters can find it|Taucht: nur U-Boot-Jäger finden es|Plonge : seuls les chasseurs de sous-marins le trouvent|Se sumerge: solo los cazasubmarinos lo encuentran
missile_sub|Dives and fires powerful missiles over a long distance|Taucht und feuert starke Raketen auf große Entfernung|Plonge et tire de puissants missiles à longue distance|Se sumerge y lanza potentes misiles a larga distancia
carrier|Carries up to N fighters|Trägt bis zu N Jäger|Emporte jusqu'à N chasseurs|Lleva hasta N cazas
fighter|Fights aircraft and ground targets; fuel is limited|Bekämpft Flugzeuge und Bodenziele; Treibstoff ist begrenzt|Combat avions et cibles au sol ; carburant limité|Combate aviones y objetivos en tierra; combustible limitado
striker|Fighter with heavy weapons for ground targets; fuel is limited|Jäger mit schweren Waffen für Bodenziele; Treibstoff ist begrenzt|Chasseur lourdement armé contre le sol ; carburant limité|Caza con armas pesadas contra tierra; combustible limitado
carrier_plane|Can take off from aircraft carriers|Kann von Flugzeugträgern starten|Peut décoller d'un porte-avions|Puede despegar de portaaviones
bomber|Bombs ground targets, defenceless against fighters|Bombardiert Bodenziele, wehrlos gegen Jäger|Bombarde le sol, sans défense contre les chasseurs|Bombardea objetivos en tierra, indefenso ante cazas
atomic|Drops an atomic bomb with devastating effect over a wide area|Wirft eine Atombombe mit verheerender Wirkung im weiten Umkreis|Largue une bombe atomique dévastatrice sur une vaste zone|Lanza una bomba atómica devastadora en una amplia zona
air_transport|Flies up to N units anywhere|Fliegt bis zu N Einheiten an jeden Ort|Transporte jusqu'à N unités partout|Lleva hasta N unidades a cualquier lugar
gunship|Attack helicopter: stays in the air without refuelling|Kampfhubschrauber: bleibt ohne Auftanken in der Luft|Hélicoptère d'attaque : reste en l'air sans ravitaillement|Helicóptero de ataque: permanece en el aire sin repostar
sub_hunter|Finds and fights submarines from the air|Findet und bekämpft U-Boote aus der Luft|Repère et combat les sous-marins depuis les airs|Detecta y combate submarinos desde el aire
walker|Fighting machine: equally strong against every target|Kampfmaschine: gegen jedes Ziel gleich stark|Machine de combat : aussi forte contre toute cible|Máquina de combate: igual de fuerte contra todo
walker_light|Light, fast fighting machine|Leichte, schnelle Kampfmaschine|Machine de combat légère et rapide|Máquina de combate ligera y rápida
walker_heavy|Heavily armoured fighting machine|Schwer gepanzerte Kampfmaschine|Machine de combat lourdement blindée|Máquina de combate muy blindada
walker_close|Causes heavy damage around itself at close range|Richtet aus der Nähe großen Schaden im Umkreis an|Cause de près de lourds dégâts alentour|Causa de cerca grandes daños a su alrededor
walker_air|Fighting machine that also shoots at aircraft|Kampfmaschine, schießt auch auf Flugzeuge|Machine de combat qui tire aussi sur les avions|Máquina de combate que también dispara a aviones
drone_scout|Scouts from the air; the battery is limited|Klärt aus der Luft auf; der Akku ist begrenzt|Éclaire depuis les airs ; batterie limitée|Explora desde el aire; batería limitada
drone_hunter|Hunts drones; the battery is limited|Jagt Drohnen; der Akku ist begrenzt|Chasse les drones ; batterie limitée|Caza drones; batería limitada
drone_ram|Dives into its target and is destroyed; strong against vehicles|Stürzt sich ins Ziel und wird dabei zerstört; stark gegen Fahrzeuge|Plonge sur sa cible et se détruit ; fort contre les véhicules|Se lanza contra el objetivo y se destruye; fuerte contra vehículos
drone_rocket|Fires rockets at vehicles; the battery is limited|Schießt Raketen auf Fahrzeuge; der Akku ist begrenzt|Tire des roquettes sur les véhicules ; batterie limitée|Dispara cohetes a vehículos; batería limitada
drone_swarm|Seven small drones against soldiers; the battery is limited|Sieben kleine Drohnen gegen Soldaten; der Akku ist begrenzt|Sept petits drones contre les soldats ; batterie limitée|Siete drones pequeños contra soldados; batería limitada
drone_cargo|Flies goods from workshops to the nearest warehouse by itself; the workshop runs faster|Bringt Waren von Betrieben selbstständig ins nächste Lager; der Betrieb arbeitet schneller|Livre seul les marchandises des ateliers à l'entrepôt le plus proche ; l'atelier travaille plus vite|Lleva solo las mercancías de los talleres al almacén más cercano; el taller trabaja más rápido
geologist|Finds gold, iron and coal in the ground|Findet Gold, Eisen und Kohle im Boden|Trouve or, fer et charbon dans le sol|Encuentra oro, hierro y carbón en el suelo
survey_ship|Finds oil under the sea|Findet Öl unter dem Meer|Trouve du pétrole sous la mer|Encuentra petróleo bajo el mar
tanker|Brings oil from rigs to the harbour by itself|Bringt Öl von Bohrinseln selbstständig in den Hafen|Transporte seul le pétrole des plateformes au port|Lleva solo el petróleo de las plataformas al puerto
jammer|Disrupts enemy drones nearby|Stört gegnerische Drohnen in der Nähe|Brouille les drones ennemis proches|Interfiere con los drones enemigos cercanos
"""
# Sichtweite je Bereich; Schuetzen und Spaeher sehen weiter. Schwere Waffen schiessen weiter, als sie sehen.
VISION = {"infantry": 8.5, "ranged": 9.5, "cavalry": 9.5, "citizen": 8, "siege": 9.5, "armor": 9, "naval": 10, "cyber": 9.5, "air": 12}


def step(value, size):
    return max(1, int(round(value / size)) * size)


def build(units):
    texts = {row.split("|")[0]: row.split("|")[1:] for row in HINTS.strip().split("\n")}
    hints, done = {}, {}
    for area, block in VALUES.items():
        life, life_up, hit, hit_up, first = CURVES[area]
        for row in block.strip().split("\n"):
            key, hp, attack, reach, speed, splash, hint = row.split()
            unit = units[key]
            age = unit["epoch"] - first
            strike = hit * hit_up ** age * float(attack)
            done[key] = {
                "hp": step(life * life_up ** age * float(hp), 5), "attack": step(strike, 1 if strike < 60 else 5) if strike else 0,
                "range": float(reach) if float(reach) else unit["range"], "speed": float(speed),
                "vision": 11.0 if key == "sharpshooter" else float(VISION[unit["role"]]),
                "splash_radius": float(splash), "splash_friendly": 0.5 if float(splash) and key != "machine_gun" else 0.0,  # Kugeln treffen nicht die eigene Reihe
            }
            hints[key] = hint
    hints.update(OWN_HINT)
    assert set(hints) == set(units), set(hints) ^ set(units)
    assert set(hints.values()) == set(texts), set(hints.values()) ^ set(texts)
    for key, hint in hints.items():
        done.setdefault(key, {})["special"] = texts[hint][0].replace("N ", "%s " % CARRY[key]) if key in CARRY else texts[hint][0]
    return done, ["|".join(row) for row in texts.values()]


def main():
    units = json.loads(UNITS.read_text(encoding="utf-8"))
    done, rows = build(units)
    if "--zeigen" in sys.argv:
        for key, unit in sorted(units.items(), key=lambda x: (x[1]["role"], x[1]["epoch"])):
            new = done[key]
            print(unit["role"], unit["epoch"], key, "Leben %s->%s Angriff %s->%s Reichweite %s->%s Tempo %s->%s" % tuple(
                v for f in ("hp", "attack", "range", "speed") for v in (unit[f], new.get(f, unit[f]))), "|", new["special"])
        return
    for key, new in done.items():
        units[key].update(new)
    spielwerte.save("units", units, UNITS)
    TABLE.write_text(spielwerte.replace_sections(TABLE.read_text(encoding="utf-8"), {"special": rows}), encoding="utf-8")
    print("geschrieben:", len(done), "Einheiten,", len(rows), "Hinweise")


if __name__ == "__main__":
    main()
