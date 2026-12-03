"""Assemble the actual Blender renders and filtered Godot views of the Midas props."""

from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont


CAPTURES = Path(__file__).resolve().parents[1] / "captures/gilded_midas_landscape"
STAGES = ("Original", "Veios", "Incrustação", "Expansão", "Deformação", "Assimilação")
OBJECTS = [("ponte", "A travessia solidificada"), ("fonte", "A fonte invertida")]


def load(name):
    with Image.open(CAPTURES / f"{name}.png") as image:
        if image.size != (720, 450):
            raise ValueError(f"{name}: {image.size}")
        return image.convert("RGB")


def labels(font_size):
    return ImageFont.truetype("C:/Windows/Fonts/arial.ttf", font_size)


def main():
    title = labels(24)
    label = labels(16)
    final = Image.new("RGB", (1122, 390), "#171310")
    final_headline = ImageDraw.Draw(final)
    for index, (code, theme) in enumerate(OBJECTS):
        stages = [load(f"{code}_{i}") for i in range(1, 7)]
        pairs = [ImageChops.difference(a, b).getbbox() for a, b in zip(stages, stages[1:])]
        if not all(pairs):
            raise ValueError(f"Repeated scene capture in {code}")
        start = load(f"{code}_1_pov_filtered")
        end = load(f"{code}_6_pov_filtered")
        if ImageChops.difference(start, end).getbbox() is None:
            raise ValueError(f"Repeated POV capture in {code}")
        board = Image.new("RGB", (1122, 938), "#171310")
        draw = ImageDraw.Draw(board)
        draw.text((10, 11), theme, font=title, fill="#f5dec0")
        for i, (step, image) in enumerate(zip(STAGES, stages)):
            x, y = 10 + i % 3 * 370, 48 + i // 3 * 255
            draw.text((x, y), step, font=label, fill="#e9cc99")
            board.paste(image.resize((360, 225), Image.Resampling.LANCZOS), (x, y + 22))
        for i, (name, image) in enumerate((("Exploração original", start), ("Exploração após assimilação", end))):
            x = 10 + i * 556
            draw.text((x, 575), name + " · filtro do jogo", font=label, fill="#e9cc99")
            board.paste(image.resize((546, 341), Image.Resampling.LANCZOS), (x, 597))
        board.save(CAPTURES / f"estudo_{code}.png")
        x = 10 + index * 556
        final_headline.text((x, 10), theme, font=title, fill="#f5dec0")
        final.paste(end.resize((546, 341), Image.Resampling.LANCZOS), (x, 45))
        print(f"MIDAS LANDSCAPE SHEET {code}: 6 distinct stages and 2 POVs")
    final.save(CAPTURES / "midas_ambiente.png")


if __name__ == "__main__":
    main()
