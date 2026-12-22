#!/usr/bin/env python3
"""Compares the external display wiring of our device tree with ChromeOS's own one for the same board.

  compare-dt.py <chromeos.dtb> <ours.dtb>

Phandles are followed, node names may differ. Prints every property that is not the same; exits with 1 if there is any.
"""
import re
import subprocess
import sys

# ChromeOS path -> ours
NODES = {
    "/soc/i2c@11d73000/ite61620@58": "/soc/i2c@11d73000/hdmi-bridge@58",
    "/soc/i2c@11d73000": "/soc/i2c@11d73000",
    "/connector-hdmi": "/hdmi-connector",
    "/regulator-pp1000-hdmi-x": "/regulator-pp1000-hdmi-x",
    "/soc/mipi-tx-config@11b40000": "/soc/dsi-phy@11b40000",
    "/soc/dsi@14016000": "/soc/dsi@14016000",
    "/soc/dvo@14018000": "/soc/dvo@14018000",
    "/soc/dp-tx@11b60000": "/soc/dp-tx@11b60000",
    "/soc/ovl@14003000": "/soc/ovl@14003000",
    "/soc/rdma@14007000": "/soc/rdma@14007000",
}
SUPPLIES = ("ivdd-supply", "ovdd-supply", "ovdd1833-supply")
# The last ones are described differently by mainline: power domains sit on each block, the drivers know the rest
SKIP = {"phandle", "status", "remote-endpoint", "power-domains", "phys", "phy-names", "dispsys-sel-offset"}


def load(path):
    text = subprocess.run(["dtc", "-q", "-s", "-I", "dtb", "-O", "dts", path], capture_output=True, text=True, check=True).stdout
    nodes, stack, handles = {}, [], {}
    for line in text.splitlines():
        s = line.strip()
        if s.endswith("{"):
            stack.append(s[:-1].strip())
            nodes["/" + "/".join(stack[1:])] = {}
        elif s == "};":
            stack.pop()
        elif stack and s and not s.startswith("/dts-v1/"):
            name, _, value = s.rstrip(";").partition(" = ")
            nodes["/" + "/".join(stack[1:])][name] = value
            if name == "phandle":
                handles[int(value.strip("<>"), 16)] = "/" + "/".join(stack[1:])
    return nodes, handles


def cells(value):
    return [int(x, 16) for x in re.findall(r"0x[0-9a-f]+", value or "")]


def last(path):
    """The address of a node, or its name when it has none."""
    name = path.rsplit("/", 1)[-1]
    return name.split("@")[1] if "@" in name else re.sub(r"[-_]", "", name)


def main():
    (cros, ch), (ours, oh) = load(sys.argv[1]), load(sys.argv[2])
    bad = 0

    def differ(where, a, b):
        nonlocal bad
        bad += 1
        print(f"DIFFERENT {where}\n    ChromeOS {a}\n    ours     {b}")

    for a, b in NODES.items():
        if a not in cros or b not in ours:
            differ(a, a in cros, b in ours)
            continue
        for prop in sorted((set(cros[a]) | set(ours[b])) - SKIP):
            x, y = cros[a].get(prop), ours[b].get(prop)
            # A zero timing offset is the default
            if x == y or (y is None and prop.startswith("mediatek,phy-timing") and not any(cells(x))):
                continue
            cx, cy = cells(x), cells(y)
            # A phandle has another number in each tree: compare what it points to
            # Clock controllers are cut up differently, the clock numbers are the same
            if x and y and len(cx) == len(cy) and all(
                    p == q or (p in ch and q in oh and (prop == "clocks" or last(ch[p]) == last(oh[q]))) for p, q in zip(cx, cy)):
                continue
            differ(f"{a} : {prop}", x, y)
    for supply in SUPPLIES:
        volts = []
        for nodes, handles, path in ((cros, ch, "/soc/i2c@11d73000/ite61620@58"), (ours, oh, "/soc/i2c@11d73000/hdmi-bridge@58")):
            reg = handles[cells(nodes[path][supply])[0]]
            volts.append((last(reg), *(cells(nodes[reg].get(f"regulator-{m}-microvolt"))[0] / 1e6 for m in ("min", "max"))))
        print(f"{supply}: {volts[0][0]} {volts[0][1]} - {volts[0][2]} V in ChromeOS, {volts[1][0]} {volts[1][1]} - {volts[1][2]} V in ours")
        if volts[0] != volts[1]:
            differ(supply, *volts)
    print(f"##### {bad} difference(s)")
    sys.exit(bad > 0)


main()
