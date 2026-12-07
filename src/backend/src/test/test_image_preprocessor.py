"""Tests for preprocessing mobile photos."""

from io import BytesIO
from os import PathLike
from typing import IO

import pytest
from PIL import Image

from AI.errors import ImagePreprocessingError
from AI.extraction.ocr.image_preprocessor import preprocess_image_bytes


@pytest.mark.parametrize(
    "orientation,expected,point",
    [(6, (20, 40), (18, 1)), (3, (40, 20), (38, 18)), (8, (20, 40), (1, 38))],
)
def test_preprocess_transposes_exif_orientations_and_strips_exif(
    orientation: int, expected: tuple[int, int], point: tuple[int, int]
) -> None:
    image = Image.new("RGB", (40, 20), "white")
    for x in range(8):
        for y in range(8):
            image.putpixel((x, y), (255, 0, 0))
    exif = image.getexif()
    exif[274] = orientation
    source = BytesIO()
    image.save(source, "JPEG", exif=exif, quality=100)
    result, _ = preprocess_image_bytes(source.getvalue(), enhance_contrast=False)
    with Image.open(BytesIO(result)) as output:
        assert output.size == expected
        assert not output.getexif()
        pixel = output.getpixel(point)
        assert isinstance(pixel, tuple) and pixel[0] > 200 and pixel[1] < 80


@pytest.mark.parametrize("mode", ["RGBA", "P"])
def test_preprocess_composites_png_alpha_onto_white(mode: str) -> None:
    image = Image.new("RGBA", (10, 10), (0, 0, 0, 0))
    if mode == "P":
        image = image.convert("P", palette=Image.Palette.ADAPTIVE)
    source = BytesIO()
    image.save(source, "PNG")
    result, _ = preprocess_image_bytes(source.getvalue(), enhance_contrast=False)
    with Image.open(BytesIO(result)) as output:
        pixel = output.convert("RGB").getpixel((5, 5))
        assert isinstance(pixel, tuple) and min(pixel) > 245


def test_preprocess_respects_enhance_contrast_false() -> None:
    image = Image.new("RGB", (10, 10), (100, 100, 100))
    image.paste((150, 150, 150), (5, 0, 10, 10))
    source = BytesIO()
    image.save(source, "PNG")
    plain, _ = preprocess_image_bytes(source.getvalue(), enhance_contrast=False)
    enhanced, _ = preprocess_image_bytes(source.getvalue(), enhance_contrast=True)
    with Image.open(BytesIO(plain)) as a, Image.open(BytesIO(enhanced)) as b:
        plain_pixel = a.convert("RGB").getpixel((1, 1))
        enhanced_pixel = b.convert("RGB").getpixel((1, 1))
        assert isinstance(plain_pixel, tuple) and abs(plain_pixel[0] - 100) < 10
        assert isinstance(enhanced_pixel, tuple) and enhanced_pixel[0] < 20


def test_preprocess_jpeg_fallback_reports_jpeg_mime(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    source = BytesIO()
    Image.new("RGB", (10, 10)).save(source, "PNG")
    save = Image.Image.save

    def patched(
        self: Image.Image,
        fp: str | bytes | PathLike[str] | PathLike[bytes] | IO[bytes],
        format: str | None = None,
        **params: object,
    ) -> None:
        if format == "WEBP":
            raise OSError("unavailable")
        save(self, fp, format=format, **params)

    monkeypatch.setattr(Image.Image, "save", patched)
    _, stats = preprocess_image_bytes(source.getvalue())
    assert stats["mime_type"] == "image/jpeg"


def test_preprocess_strict_rejects_corrupt_bytes() -> None:
    with pytest.raises(ImagePreprocessingError):
        preprocess_image_bytes(b"not-an-image", strict=True)
    result, stats = preprocess_image_bytes(b"not-an-image", strict=False)
    assert result == b"not-an-image"
    assert stats["mime_type"] == "image/webp"
