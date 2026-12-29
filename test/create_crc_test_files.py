"""Make one presentation with damaged media and one with damaged slide text."""

import sys
from io import BytesIO
from pathlib import Path
from zipfile import ZipFile

from pptx import Presentation
from pptx.util import Inches


def main() -> None:
    output_dir = Path(sys.argv[1])
    presentation = Presentation()
    slide = presentation.slides.add_slide(presentation.slide_layouts[6])
    origin, size = Inches(0), Inches(1)
    slide.shapes.add_textbox(origin, origin, size, size).text = "Slide text"
    slide.shapes.add_movie(
        BytesIO(b"Fake video"), origin, size, size, size, mime_type="video/mp4"
    )
    original = BytesIO()
    presentation.save(original)

    # Store entries uncompressed so changing a byte leaves the ZIP readable
    # with a CRC mismatch only in the selected member.
    stored = BytesIO()
    with ZipFile(original) as source, ZipFile(stored, "w") as target:
        for name in source.namelist():
            target.writestr(name, source.read(name))
    data = stored.getvalue()
    for filename, marker in (
        ("media.pptx", b"Fake video"),
        ("slide.pptx", b"Slide text"),
    ):
        damaged = bytearray(data)
        damaged[data.index(marker)] ^= 1
        (output_dir / filename).write_bytes(damaged)


if __name__ == "__main__":
    main()
