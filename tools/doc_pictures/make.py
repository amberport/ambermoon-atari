"""Writes the pictures of docs/developer/ from the scripts beside this file.

python3 tools/doc_pictures/make.py          all of them
Each script draws one picture with svgkit.py, in the style of
architecture.svg; architecture.svg and st-caches.svg are drawn by hand.
"""
import os, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
DOCS = os.path.join(HERE, '..', '..', 'docs', 'developer')
PICTURES = {
    'c1.py': 'five-planes.svg', 'c2.py': 'colour-banks.svg', 'c3.py': 'files-at-run-time.svg',
    'c4.py': '3d-fast-paths.svg', 'c4_forms.py': '3d-forms.svg', 'c5.py': 'music-without-paula.svg',
    'c6.py': 'st-colours.svg', 'c8_caches.py': 'caches.svg', 'c9_mono.py': 'mono-patterns.svg',
    'ch01.py': 'getting-started.svg', 'ch03.py': 'entry-flow.svg', 'ch04.py': 'interface.svg',
    'ch05.py': 'our-layer.svg', 'ch07.py': '3d-frame.svg', 'ch08.py': 'music.svg',
    'ch09.py': 'build.svg', 'ch10.py': 'amiga-layer.svg', 'ch11.py': 'tools.svg',
    'ch09_packages.py': 'packages.svg',
    'ch12.py': '3d-measurements.svg', 'ch13.py': 'deviations.svg',
    'g1_stack.py': 'module-stack.svg', 'g1_tree.py': 'module-tree.svg',
    'g2_mapfile.py': 'map-file.svg', 'g2_step.py': 'map-step.svg',
    'g3_round.py': 'combat-round.svg', 'g3_field.py': 'combat-field.svg',
    'w1_tile.py': 'walk-tile.svg', 'w2_wall.py': 'walk-wall.svg',
    'w3_monster.py': 'walk-monster.svg',
}
for script, svg in PICTURES.items():
    subprocess.run([sys.executable, os.path.join(HERE, script), os.path.normpath(os.path.join(DOCS, svg))], check=True)
    print(svg)
