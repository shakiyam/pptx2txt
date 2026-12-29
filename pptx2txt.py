#!/usr/bin/env python3
__version__ = "2026-12-29"

import argparse
import sys
from datetime import datetime
from io import BytesIO
from pathlib import Path
from zipfile import ZipFile, is_zipfile

from pptx import Presentation
from pptx.exc import PackageNotFoundError
from pptx.shapes.autoshape import Shape
from pptx.shapes.base import BaseShape
from pptx.shapes.graphfrm import GraphicFrame
from pptx.shapes.group import GroupShape


def log(message: str) -> None:
    timestamp = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    print(f"{timestamp} {message}", file=sys.stderr)


def without_media(pptx_file: str) -> BytesIO:
    # python-pptx reads every ZIP member, even media not needed for text.
    package = BytesIO()
    with ZipFile(pptx_file) as source, ZipFile(package, "w") as target:
        for entry in source.infolist():
            if not entry.filename.startswith("ppt/media/"):
                target.writestr(entry.filename, source.read(entry))
    package.seek(0)
    return package


def extract_lines_from_shape(shape: BaseShape) -> list[str]:
    shape_lines = []
    if isinstance(shape, Shape):
        for paragraph in shape.text_frame.paragraphs:
            stripped = paragraph.text.strip()
            if stripped:
                shape_lines.append(stripped)
    elif isinstance(shape, GraphicFrame) and shape.has_table:
        for row in shape.table.rows:
            for cell in row.cells:
                stripped = cell.text.strip()
                if stripped:
                    shape_lines.append(stripped)
    elif isinstance(shape, GroupShape):
        for child_shape in shape.shapes:
            shape_lines += extract_lines_from_shape(child_shape)
    return shape_lines


def main() -> None:
    log(f"pptx2txt - version {__version__} by Shinichi Akiyama")

    parser = argparse.ArgumentParser(prog="pptx2txt", allow_abbrev=False)
    parser.add_argument(
        "--skip-media",
        action="store_true",
        help="skip embedded media when extracting text from a damaged presentation",
    )
    parser.add_argument("files", nargs="*", metavar="file.pptx")
    args = parser.parse_args()
    if not args.files:
        log("ERROR: No input files specified")
        log("Usage: pptx2txt [--skip-media] <file1.pptx> [file2.pptx] ...")
        sys.exit(1)

    for pptx_file in args.files:
        pptx_path = Path(pptx_file)
        if not pptx_path.exists():
            log(f"ERROR: File not found: {pptx_file}")
            sys.exit(1)

        try:
            if args.skip_media and is_zipfile(pptx_file):
                presentation = Presentation(without_media(pptx_file))
            else:
                presentation = Presentation(pptx_file)
            log(f"{pptx_file} was opened.")
        except PackageNotFoundError:
            log(f"ERROR: Invalid PPTX file: {pptx_file}")
            sys.exit(1)
        except Exception as e:
            log(f"ERROR: Failed to open {pptx_file}: {e}")
            sys.exit(1)

        lines = []
        for slide_index, slide in enumerate(presentation.slides):
            lines.append(f"--- Slide {slide_index + 1} ---")
            for shape in slide.shapes:
                lines += extract_lines_from_shape(shape)

        text = "\n".join(lines) + "\n"
        text_path = pptx_path.with_suffix(".txt")
        try:
            text_path.write_text(text, encoding="utf-8")
            log(f"{text_path} was saved.")
        except OSError as e:
            log(f"ERROR: Cannot write to {text_path}: {e}")
            sys.exit(1)

    log("All files were processed.")


if __name__ == "__main__":
    main()
