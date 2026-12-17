import os
import os
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'logo'))
# Régénère tous les fichiers de logo : python docs/brand/generer-logo.py
NUIT, SAFRAN, SABLE, BLANC = '#15131D', '#FFB020', '#F6F1E7', '#FFFFFF'
SW = 8  # épaisseur unique du trait, pour le symbole comme pour les lettres

BOWL = 'M10 20 C10 34 19 40 32 40 C45 40 54 34 54 20'
def symbol(ink, dot, tx=0, ty=0, s=1):
    g = f'transform="translate({tx} {ty}) scale({s})"' if (tx or ty or s != 1) else ''
    return (f'<g {g}><path d="{BOWL}" fill="none" stroke="{ink}" stroke-width="{SW}" stroke-linecap="round"/>'
            f'<circle cx="32" cy="54" r="6" fill="{dot}"/></g>')

# Logotype « blasa » : traits monolignes de même épaisseur que le symbole.
def word(ink):
    p = lambda d: f'<path d="{d}" fill="none" stroke="{ink}" stroke-width="{SW}" stroke-linecap="round" stroke-linejoin="round"/>'
    circle = lambda cx: f'<circle cx="{cx}" cy="40" r="16" fill="none" stroke="{ink}" stroke-width="{SW}"/>'
    parts = [
        p('M4 4 V56'), circle(20),                       # b
        p('M52 4 V56'),                                  # l
        circle(84), p('M100 24 V56'),                    # a
        p('M136 27 C131 21 118 21 118 31 C118 40 138 41 138 50 C138 60 123 60 116 53'),  # s
        circle(170), p('M186 24 V56'),                   # a
    ]
    return ''.join(parts)

def svg(w, h, body, vb=None, title=''):
    vb = vb or f'0 0 {w} {h}'
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{vb}" width="{w}" height="{h}" role="img" aria-label="{title}">'
            f'<title>{title}</title>{body}</svg>\n')

def write(name, content):
    open(name, 'w', encoding='utf8').write(content)

# Symbole seul : boîte serrée centrée sur (32, 38)
V = '4 12 56 52'
write('symbole.svg',        svg(112, 104, symbol(NUIT, SAFRAN), V, 'Blasa'))
write('symbole-blanc.svg',  svg(112, 104, symbol(BLANC, SAFRAN), V, 'Blasa'))
write('symbole-mono.svg',   svg(112, 104, symbol(NUIT, NUIT), V, 'Blasa'))
write('symbole-mono-blanc.svg', svg(112, 104, symbol(BLANC, BLANC), V, 'Blasa'))

# Logo horizontal : le point du symbole repose sur la ligne de base des lettres.
def lockup(ink, dot):
    return symbol(ink, dot, -6, 2) + f'<g transform="translate(74 2)">{word(ink)}</g>'
write('logo.svg',        svg(268, 66, lockup(NUIT, SAFRAN), '-2 0 268 66', 'Blasa'))
write('logo-blanc.svg',  svg(268, 66, lockup(BLANC, SAFRAN), '-2 0 268 66', 'Blasa'))
write('logo-mono.svg',   svg(268, 66, lockup(NUIT, NUIT), '-2 0 268 66', 'Blasa'))
write('logo-mono-blanc.svg', svg(268, 66, lockup(BLANC, BLANC), '-2 0 268 66', 'Blasa'))

# Icône Android adaptative : toile 108, zone sûre = cercle de 66 au centre.
fg = lambda ink, dot: symbol(ink, dot, 54, 54, 0.8).replace('translate(54 54) scale(0.8)', 'translate(54 54) scale(0.8) translate(-32 -38)')
write('icone-premier-plan.svg', svg(108, 108, fg(BLANC, SAFRAN), None, 'Blasa'))
write('icone-monochrome.svg',   svg(108, 108, fg('#000000', '#000000'), None, 'Blasa'))
write('icone-fond.svg',         svg(108, 108, f'<rect width="108" height="108" fill="{NUIT}"/>', None, ''))
# Icône complète (Play Store, 1024 px, coins arrondis par le magasin : carré plein)
full = f'<rect width="108" height="108" fill="{NUIT}"/>' + fg(BLANC, SAFRAN)
write('icone.svg', svg(1024, 1024, full, '0 0 108 108', 'Blasa'))
print(sorted(os.listdir('.')))

def lum(h):
    c = [int(h[i:i+2], 16)/255 for i in (1, 3, 5)]
    c = [x/12.92 if x <= .03928 else ((x+.055)/1.055)**2.4 for x in c]
    return .2126*c[0] + .7152*c[1] + .0722*c[2]
def ratio(a, b):
    la, lb = sorted((lum(a), lum(b)), reverse=True); return (la+.05)/(lb+.05)
for a, b, n in [(NUIT, SABLE, 'nuit sur sable'), (BLANC, NUIT, 'blanc sur nuit'), (SAFRAN, NUIT, 'safran sur nuit'),
                (SAFRAN, SABLE, 'safran sur sable'), (SAFRAN, BLANC, 'safran sur blanc'), (NUIT, SAFRAN, 'nuit sur safran')]:
    print(f'{n}: {ratio(a,b):.2f}')
