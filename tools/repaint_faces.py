"""Makes only the painted heads again, after a change in tools/people/painted.py
or the hair (hair_styles.py, simple_hair.py, simple_beard.py). Needs .godot/faces/plain.*; takes one to two minutes.
Then: godot --headless --path . --script res://tools/make_people.gd, then --import.
"""
import json

from people import painted
from people.measure import FOLDER
from people.numbers import Store

# Names from painted.PEOPLE; empty = all. A trial with a few leaves the others out.
ONLY = []

if ONLY:
    painted.PEOPLE = {name: one for name, one in painted.PEOPLE.items() if name in ONLY}
table = json.loads((FOLDER / "plain.json").read_text())
store = Store()
store.data = bytearray((FOLDER / "plain.bin").read_bytes())
painted.add(table, store)
(FOLDER / "people.bin").write_bytes(bytes(store.data))
(FOLDER / "people.json").write_text(json.dumps(table))
