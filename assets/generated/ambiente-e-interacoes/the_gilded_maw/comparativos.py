"""Create review sheets and experimental filters from the actual Blender renders."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent
CAPTURES = ROOT / "capturas"
PRESETS = ("Gilded Decay", "Metallic Fever", "Black Gold")
STUDIES = ("Impossible Brutalism", "The Monetary Flood",
           "The Architecture of Possession", "The Gilded Maw")


def sheet(items, columns, filename, width=350):
    source_height = round(width * 495 / 880)
    gap, label_height = 9, 28
    rows = (len(items) + columns - 1) // columns
    canvas = Image.new("RGB", (columns * (width+gap)+gap, rows * (source_height+label_height+gap)+gap), "#11100e")
    draw = ImageDraw.Draw(canvas)
    font_path = Path("C:/Windows/Fonts/arial.ttf")
    font = ImageFont.truetype(str(font_path), 15) if font_path.is_file() else ImageFont.load_default()
    for i,(label,img) in enumerate(items):
        x = gap + (i%columns)*(width+gap)
        y = gap + (i//columns)*(source_height+label_height+gap)
        draw.text((x+3,y+5), label, font=font, fill="#e2d6b7")
        canvas.paste(img.resize((width,source_height),Image.Resampling.LANCZOS),(x,y+label_height))
    canvas.save(ROOT / filename)


def filter_preview(image, name):
    # Experimental image grades. The engine shader is a separate reference.
    width, height = image.size
    pixels = np.asarray(image.resize((288,176),Image.Resampling.BILINEAR), dtype=float)/255
    yy,xx = np.indices(pixels.shape[:2])
    lum = pixels @ np.array([.2126,.7152,.0722])
    noise = np.random.default_rng(17103).normal(0,.012,lum.shape)[...,None]
    if name == "Gilded Decay":
        color = .72*pixels + .28*lum[...,None]*np.array([1.02,.93,.78])
        color = (color*.98)**1.13 + noise
    elif name == "Metallic Fever":
        wave = np.rint(np.sin(yy*.12)*1.2*np.exp(-((xx-142)/94)**2)).astype(int)
        red = pixels[yy,np.clip(xx+wave,0,287),0]
        blue = pixels[yy,np.clip(xx-wave,0,287),2]
        color = np.stack((red,pixels[...,1],blue),-1)*1.04
        color += np.clip(lum-.36,0,.64)[...,None]*np.array([.21,.11,.05])
    elif name == "Black Gold":
        color = ((.83*pixels+.17*lum[...,None])*.97)**1.35
        color *= 1-.25*np.clip(((xx-144)/144)**2+((yy-88)/88)**2,0,1)[...,None]
        color += noise*.33
    else:
        raise ValueError(name)
    color = np.rint(np.clip(color,0,1)*31)/31
    color[::3] *= .95
    filtered = Image.fromarray(np.uint8(color*255))
    return filtered.resize((width,height),Image.Resampling.NEAREST)


def main():
    overview, technical, wires = [], [], []
    for label, title in zip("ABCD",STUDIES):
        for view, detail in (("pov","Primeira pessoa"),("overall","Vista geral"),("detail","Detalhe"),("top","Vista superior")):
            path=CAPTURES/f"{label}_{view}.png"
            with Image.open(path) as src:
                overview.append((f"{label} / {title} - {detail}",src.convert("RGB")))
        for view, detail in (("overall","Vista geral sem materiais"),("top","Vista superior sem materiais")):
            path=CAPTURES/f"{label}_clay_{view}.png"
            if path.exists():
                with Image.open(path) as src:
                    technical.append((f"{label} / {detail}",src.convert("RGB")))
        path=CAPTURES/f"{label}_wire.png"
        if path.exists():
            with Image.open(path) as src:
                wires.append((f"{label} / Malha triangulada",src.convert("RGB")))
    sheet(overview[::4],2,"Primeira_pessoa.png",540)
    sheet(overview,4,"Vistas.png",360)
    if technical:
        sheet(technical,4,"Sem_materiais.png",320)
    if wires:
        sheet(wires,2,"Malhas.png",420)
    radius_samples=[]
    for sample, label in (("small","Raio 0,055"),("large","Raio 0,230")):
        path=CAPTURES/f"B_radius_{sample}.png"
        if path.exists():
            with Image.open(path) as src:
                radius_samples.append((label,src.convert("RGB")))
    if len(radius_samples) == 2:
        sheet(radius_samples,2,"Raio_instancias.png",460)
    raw=overview[12][1]
    comparisons=[("Render direto",raw)]
    for preset in PRESETS:
        filtered=filter_preview(raw,preset)
        filtered.save(CAPTURES/f"D_{preset.lower().replace(' ','_')}.png")
        comparisons.append((preset,filtered))
    sheet(comparisons,2,"Filtros_experimentais.png",520)


if __name__=="__main__":
    main()
