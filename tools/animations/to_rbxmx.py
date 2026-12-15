"""Turns a pose-data JSON (exported from Studio) into a KeyframeSequence .rbxmx for upload as an Animation.

Usage: python to_rbxmx.py <input.json> <output.rbxmx>

JSON shape: {name, loop, priority, easingStyle, easingDir, frames: [{name, t, root: Pose}]},
Pose = {n: part name, w: weight, c: 12 CFrame components (x y z R00..R22), k: [child poses]}.
A pose's CFrame is the joint Transform for the part it is named after.
"""

import json
import sys
from xml.sax.saxutils import escape

COMPONENTS = ["X", "Y", "Z", "R00", "R01", "R02", "R10", "R11", "R12", "R20", "R21", "R22"]


class Writer:
    def __init__(self):
        self.parts = []
        self.ref = 0

    def next_ref(self):
        self.ref += 1
        return f"RBX{self.ref}"

    def pose(self, p, style, direction):
        cf = "".join(f"<{k}>{v}</{k}>" for k, v in zip(COMPONENTS, p["c"]))
        self.parts.append(
            f'<Item class="Pose" referent="{self.next_ref()}"><Properties>'
            f'<CoordinateFrame name="CFrame">{cf}</CoordinateFrame>'
            f'<token name="EasingDirection">{direction}</token>'
            f'<token name="EasingStyle">{style}</token>'
            f'<string name="Name">{escape(p["n"])}</string>'
            f'<float name="Weight">{p["w"]}</float>'
            "</Properties>"
        )
        for child in p["k"]:
            self.pose(child, style, direction)
        self.parts.append("</Item>")

    def build(self, data):
        self.parts.append(
            '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
            'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
            'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">'
        )
        self.parts.append(
            f'<Item class="KeyframeSequence" referent="{self.next_ref()}"><Properties>'
            f'<bool name="Loop">{"true" if data["loop"] else "false"}</bool>'
            f'<string name="Name">{escape(data["name"])}</string>'
            f'<token name="Priority">{data["priority"]}</token>'
            "</Properties>"
        )
        for frame in data["frames"]:
            self.parts.append(
                f'<Item class="Keyframe" referent="{self.next_ref()}"><Properties>'
                f'<string name="Name">{escape(frame["name"])}</string>'
                f'<float name="Time">{frame["t"]}</float>'
                "</Properties>"
            )
            self.pose(frame["root"], data["easingStyle"], data["easingDir"])
            self.parts.append("</Item>")
        self.parts.append("</Item></roblox>")
        return "".join(self.parts)


def main():
    src, dst = sys.argv[1], sys.argv[2]
    with open(src, encoding="utf-8") as f:
        data = json.load(f)
    with open(dst, "w", encoding="utf-8") as f:
        f.write(Writer().build(data))
    print(f"wrote {dst}: {len(data['frames'])} keyframes")


if __name__ == "__main__":
    main()
