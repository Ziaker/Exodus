"""Verify the Blender/Godot captures and assemble one review sheet per study."""

from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont, ImageOps


OUT = Path(__file__).resolve().parents[1] / "captures/gilded_study_matrix"
TITLES = {
    "A": ("Impossible Brutalism", "Deslocamento lateral das lajes"),
    "B": ("The Monetary Flood", "Raio das moedas instanciadas"),
    "C": ("The Architecture of Possession", "Altura dos dentes superiores"),
    "D": ("The Gilded Maw", "Compressão vertical das massas suspensas"),
}
VIEWS = [
    ("filtered", "Exploração · com o filtro do jogo"),
    ("raw", "Exploração · sem pós-processamento"),
    ("overall", "Vista geral"),
    ("detail", "Vista aproximada"),
    ("clay", "Sem materiais"),
    ("wire", "Wireframe triangulado"),
    ("procedural", "Elementos procedurais"),
]


def load_png(code, view):
    path = OUT / f"{code}_{view}.png"
    with Image.open(path) as file:
        file.load()
        result = file.convert("RGB")
    if result.width < 480 or result.height < 270:
        raise ValueError(f"Unexpected frame size in {path}: {result.size}")
    if not all(high > low for low, high in result.getextrema()):
        raise ValueError(f"Flat image in {path}")
    return result


def changed_fraction(a, b):
    delta = ImageChops.difference(a, b).convert("L")
    return sum(delta.histogram()[10:]) / (delta.width * delta.height)


def main():
    font_path = Path("C:/Windows/Fonts/arial.ttf")
    body = ImageFont.truetype(font_path, 16)
    title_font = ImageFont.truetype(font_path, 25)
    width, height, gap, header = 440, 248, 10, 50
    column_step, row_step = width + gap, height + 32
    started = 0
    for code, (title, variable) in TITLES.items():
        frames = [(label, load_png(code, key)) for key, label in VIEWS]
        base = load_png(code, "parameter_base")
        variant = load_png(code, "parameter_variant")
        delta = changed_fraction(base, variant)
        filter_delta = changed_fraction(frames[0][1], frames[1][1])
        if delta <= 0.001 or filter_delta <= 0.01:
            raise ValueError(f"Insufficient change for {code}: geometry {delta}, filter {filter_delta}")

        board = Image.new("RGB", (2 * column_step + gap, header + 4 * row_step), "#171310")
        draw = ImageDraw.Draw(board)
        draw.text((gap, 12), f"{code}   {title}", fill="#f5dec0", font=title_font)
        for index, (label, frame) in enumerate(frames):
            x = gap + index % 2 * column_step
            y = header + index // 2 * row_step
            draw.text((x, y), label, fill="#e5cfaa", font=body)
            board.paste(ImageOps.contain(frame, (width, height)), (x, y + 23))

        x, y = gap + column_step, header + 3 * row_step
        draw.text((x, y), variable, fill="#e5cfaa", font=body)
        # The two samples share the full camera frame and aspect ratio.
        tile_width = (width - 4) // 2
        for i, (name, frame) in enumerate((("Base", base), ("Variação", variant))):
            tile_x = x + i * (tile_width + 4)
            panel = ImageOps.contain(frame, (tile_width, height))
            board.paste(panel, (tile_x, y + 23))
            draw.text((tile_x, y + 28 + panel.height), name, fill="#e5cfaa", font=body)
        board.save(OUT / f"estudo_{code}.png")
        started += len(frames) + 2
        print(f"STUDY {code}: 9 source captures, change {delta:.1%}, filter {filter_delta:.1%}")
    print(f"STUDY_MATRIX audit: {started} captures, {len(TITLES)} sheets")


if __name__ == "__main__":
    main()
