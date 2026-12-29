"""Read the small Mermaid flowchart subset used by MYVU's paired diagrams."""

import re

NODE = r'([A-Za-z]\w*)(?:\[(?:"[^"]+"|[^"\[\]]+)\])?'
EDGE = re.compile(rf"{NODE}\s+(-->|<-->)(?:\|[^|]+\|)?\s+{NODE}")


def topology(chart):
    """Compare connections by role ID, independent of instance-specific labels."""
    header, *lines = chart.strip().splitlines()
    if header != "flowchart LR":
        raise ValueError(f"Expected a left-to-right flowchart, got {header!r}")
    edges = []
    for line in lines:
        match = EDGE.fullmatch(line.strip())
        if not match:
            raise ValueError(f"Unsupported diagram edge: {line!r}")
        edges.append(match.groups())
    return sorted(edges)
