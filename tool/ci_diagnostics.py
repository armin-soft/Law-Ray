"""Expose failed command output through checks API when log hosts are blocked."""
import pathlib
import sys

text = pathlib.Path(sys.argv[1]).read_text(errors="replace")
lines = [line for line in text.splitlines() if " info • " not in line]
text = "\n".join(lines)[-22000:]
for start in range(0, len(text), 750):
    chunk = text[start:start + 750]
    escaped = chunk.replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")
    print(f"::error title=Flutter command failed ({start // 750 + 1})::{escaped}")
