"""월드에서 읽을 주소와 QR 모듈을 한 묶음으로 만든다."""
import json
from pathlib import Path
from urllib.parse import urlsplit
import re
import sys
import qrcode


def build(source, output, config):
    keys = [f"{i:02}" for i in range(1, 7)]
    if not isinstance(config, dict) or config.keys() - set(keys):
        raise ValueError("links.json 키는 01~06만 허용합니다.")
    lines = ["BP1"]
    for key in keys:
        images = [p for p in source.iterdir() if p.stem == key and
                  p.suffix.lower() in (".png", ".jpg", ".jpeg")]
        if len(images) > 1:
            raise ValueError(f"{key} 이미지가 두 개 이상입니다.")
        entry = config.get(key)
        if not images or entry is None or entry == "":
            lines.extend(["", "", ""])
            continue
        if isinstance(entry, str):
            entry = {"url": entry}
        url = entry["url"]
        title = entry.get("title", "")
        parts = urlsplit(url)
        if (not re.fullmatch(r'https://[!-~]{1,184}', url) or not parts.hostname
                or not re.fullmatch(r'[a-zA-Z0-9.-]+\.[a-zA-Z0-9-]+(:[0-9]+)?', parts.netloc)
                or parts.port == 0 or any(c in url for c in '\\<>"')):
            raise ValueError(f"{key} 공개 HTTPS 주소를 확인하세요 (192자 이내).")
        if len(title) > 36 or not title.isprintable():
            raise ValueError(f"{key} 제목은 한 줄 36자 이내입니다.")
        qr = qrcode.QRCode(border=4, box_size=8)
        qr.add_data(url)
        qr.make(fit=True)
        rows = qr.get_matrix()
        bits = "".join("1" if cell else "0" for row in reversed(rows) for cell in row)
        lines.extend([title or parts.hostname, url, bits])
        qr.make_image().save(output / f"{key}.png")
    lines.append("END")
    (output / "links.txt").write_bytes("\n".join(lines).encode("utf-8"))


if __name__ == "__main__":
    build(Path(sys.argv[1]), Path(sys.argv[2]),
          json.loads(Path(sys.argv[3]).read_text(encoding="utf-8-sig")))
