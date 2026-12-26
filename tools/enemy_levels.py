from pathlib import Path

LEVELS = [
    "Canes Venatici|Canis Minor|Vulpecula",
    "Antlia|Circinus|Coma Berenices|Crux|Fornax|Pictor|Pyxis|Sextans|Telescopium",
    "Aries|Caelum|Horologium|Hydrus|Leo Minor|Mensa|Microscopium|Octans|Sagitta|Sculptor|Triangulum|Triangulum Australe",
    "Apus|Cancer|Cassiopeia|Corona Australis|Equuleus|Indus|Norma|Reticulum|Scutum",
    "Auriga|Camelopardalis|Chamaeleon|Columba|Corona Borealis|Corvus|Delphinus|Lacerta|Libra|Musca|Taurus",
    "Andromeda|Aquila|Ara|Capricornus|Carina|Cepheus|Cygnus|Dorado|Grus|Lynx|Lyra|Monoceros|Phoenix|Piscis Austrinus|Puppis|Tucana|Ursa Minor|Vela|Volans",
    "Aquarius|Boötes|Canis Major|Crater|Eridanus|Gemini|Hydra|Leo|Lepus|Lupus|Ophiuchus|Pavo|Perseus|Pisces|Scorpius|Serpens|Virgo",
    "Centaurus|Cetus|Draco|Hercules|Orion|Pegasus|Sagittarius|Ursa Major",
]

if __name__ == "__main__":
    import runpy
    existing = {row[0] for row in runpy.run_path(str(Path(__file__).with_name("build_constellations.py")))["DATA"]}
    names = [n for level in LEVELS for n in level.split("|")]
    print(len(names), "listed;", len(existing), "existing")
    print("Missing diagrams:", ", ".join(n for n in names if n not in existing))
