#!/usr/bin/env python3
"""
Genera el ícono de la app a partir del logo del municipio.

    python3 tool/iconos.py assets/imagenes/municipio-logo.png
    dart run flutter_launcher_icons      # solo Android (ver flutter_launcher_icons.yaml)

iPhone (iOS 18+): tres versiones que el sistema elige solo.
  - claro:  el logo sobre blanco.
  - oscuro: el logo con fondo transparente; el iPhone pone su fondo oscuro.
  - teñido: el logo en grises; el iPhone lo pinta del color que elija la persona.
  Se escriben directo en AppIcon.appiconset (formato de un solo tamaño: Xcode
  genera los demás al compilar). flutter_launcher_icons NO toca iOS, porque
  reescribiría el catálogo y se perderían el modo oscuro y el teñido.

Android: capa de frente, capa de un solo color (íconos temáticos de Android 13+)
y fondo blanco. flutter_launcher_icons les añade un margen de 16 %, por eso
aquí el logo va más grande que en iOS.

Para otro municipio: cambiar el logo y volver a correr los dos comandos.
Requiere Pillow (pip install pillow).
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageOps

RAIZ = Path(__file__).resolve().parent.parent
IMAGENES = RAIZ / 'assets' / 'imagenes'
APPICON = RAIZ / 'ios' / 'Runner' / 'Assets.xcassets' / 'AppIcon.appiconset'
TAM = 1024

# Proporción del lado mayor del logo respecto al ícono.
ESCALA_IOS = 0.78
ESCALA_ANDROID = 0.72
# El corazón de Teocaltiche carga peso a la derecha (la curva verde): se corre
# un poco a la izquierda para que se vea centrado. 0 para logos simétricos.
CORRIMIENTO_X = -0.015


def colocar(logo: Image.Image, fondo, escala: float, dx: float = CORRIMIENTO_X) -> Image.Image:
    lienzo = Image.new('RGBA', (TAM, TAM), fondo)
    f = escala * TAM / max(logo.size)
    chico = logo.resize((round(logo.width * f), round(logo.height * f)), Image.LANCZOS)
    x = (TAM - chico.width) // 2 + int(dx * TAM)
    y = (TAM - chico.height) // 2
    lienzo.alpha_composite(chico, (x, y))
    return lienzo


def en_grises(logo: Image.Image) -> Image.Image:
    """Grises con buen contraste: lo claro se ve más intenso al teñirse."""
    g = ImageOps.autocontrast(ImageOps.grayscale(logo.convert('RGB')))
    g = g.point(lambda v: int(90 + v * 165 / 255))  # sin negros: se perderían al teñir
    return Image.merge('RGBA', (g, g, g, logo.split()[3]))


def silueta(logo: Image.Image) -> Image.Image:
    blanco = Image.new('RGBA', logo.size, (255, 255, 255, 255))
    blanco.putalpha(logo.split()[3])
    return blanco


def main(ruta_logo: str) -> None:
    logo = Image.open(ruta_logo).convert('RGBA')
    logo = logo.crop(logo.getbbox())
    transparente = (0, 0, 0, 0)

    # iOS
    for viejo in APPICON.glob('*.png'):
        viejo.unlink()
    colocar(logo, '#FFFFFF', ESCALA_IOS).convert('RGB').save(APPICON / 'icono-claro.png')
    colocar(logo, transparente, ESCALA_IOS).save(APPICON / 'icono-oscuro.png')
    colocar(en_grises(logo), transparente, ESCALA_IOS).save(APPICON / 'icono-tenido.png')
    base = {'idiom': 'universal', 'platform': 'ios', 'size': '1024x1024'}
    contenido = {
        'images': [
            {**base, 'filename': 'icono-claro.png'},
            {**base, 'filename': 'icono-oscuro.png',
             'appearances': [{'appearance': 'luminosity', 'value': 'dark'}]},
            {**base, 'filename': 'icono-tenido.png',
             'appearances': [{'appearance': 'luminosity', 'value': 'tinted'}]},
        ],
        'info': {'author': 'xcode', 'version': 1},
    }
    (APPICON / 'Contents.json').write_text(json.dumps(contenido, indent=2) + '\n')

    # Android (lo instala flutter_launcher_icons)
    colocar(logo, transparente, ESCALA_ANDROID, CORRIMIENTO_X * 0.72).save(IMAGENES / 'icono-app-android.png')
    colocar(silueta(logo), transparente, ESCALA_ANDROID, CORRIMIENTO_X * 0.72).save(IMAGENES / 'icono-app-monocromo.png')
    # Versión plana (Android viejito y tiendas).
    colocar(logo, '#FFFFFF', ESCALA_IOS).convert('RGB').save(IMAGENES / 'icono-app.png')
    print('Listo: iOS en', APPICON.relative_to(RAIZ), '· Android en', IMAGENES.relative_to(RAIZ))


if __name__ == '__main__':
    if len(sys.argv) != 2:
        sys.exit('Uso: python3 tool/iconos.py ruta/al/logo.png')
    main(sys.argv[1])
