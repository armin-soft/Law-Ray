"""Expose failed command output through checks API when log hosts are blocked."""
import pathlib
import re
import sys

text = pathlib.Path(sys.argv[1]).read_text(errors="replace")
lines = [line for line in text.splitlines() if " info • " not in line
         and not (re.match(r"^\d+:\d+ \+\d+", line) and "[E]" not in line)]
remaining = "\n".join(lines)[-30000:]
chunks = []
while remaining:
    chunk = remaining.encode("utf-8")[:3200].decode("utf-8", errors="ignore")
    chunks.append(chunk)
    remaining = remaining[len(chunk):]
# GitHub retains ten error annotations per step; prioritize the final output.
for index in reversed(range(len(chunks))):
    escaped = chunks[index].replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")
    print(f"::error title=Flutter command failed ({index + 1})::{escaped}")
