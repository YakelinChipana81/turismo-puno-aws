"""Genera un manual en Word con formato APA 7 a partir de un archivo de contenido con marcas.

Uso:  python manuales/generar_manual.py manuales/contenido-uso.txt "Manual-de-Uso"

Marcas (una por línea):
  @TT título de portada · @C línea centrada de portada · @PB salto de página
  @H1 / @H2 / @H3 títulos APA (niveles 1 a 3) · @P párrafo con sangría · @N ítem numerado (texto con "1.<tab>")
  @B viñeta · @NOTA párrafo sin sangría · @CODE ... @END bloque de código
  @TABLE Tabla N|Título  (filas "a | b | c", primera = encabezado; @NOTE texto) @END
  @FIG Figura N|Título|archivo.png|Nota · @REF referencia con sangría francesa
  Dentro del texto: **negrita** y *cursiva*.
"""
import re
import sys
from pathlib import Path

from docx import Document
from docx.enum.section import WD_SECTION
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_LINE_SPACING
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt, RGBColor
from PIL import Image

AQUI = Path(__file__).resolve().parent
CAPTURAS = AQUI / 'capturas'
FUENTE = 'Times New Roman'


def estilo_base(doc):
    st = doc.styles['Normal']
    st.font.name = FUENTE
    st.font.size = Pt(12)
    st.element.rPr.rFonts.set(qn('w:eastAsia'), FUENTE)
    pf = st.paragraph_format
    pf.line_spacing_rule = WD_LINE_SPACING.DOUBLE
    pf.space_before = Pt(0)
    pf.space_after = Pt(0)
    for nivel, (centro, cursiva) in {1: (True, False), 2: (False, False), 3: (False, True)}.items():
        h = doc.styles['Heading %d' % nivel]
        h.font.name = FUENTE
        h.font.size = Pt(12)
        h.font.bold = True
        h.font.italic = cursiva
        h.font.color.rgb = RGBColor(0, 0, 0)
        rpr = h.element.get_or_add_rPr()
        fonts = rpr.find(qn('w:rFonts'))
        if fonts is None:
            fonts = OxmlElement('w:rFonts'); rpr.append(fonts)
        for a in ('w:ascii', 'w:hAnsi', 'w:eastAsia', 'w:cs'):
            fonts.set(qn(a), FUENTE)
        for a in ('w:asciiTheme', 'w:hAnsiTheme', 'w:eastAsiaTheme', 'w:cstheme'):   # el tema pisa la fuente
            if fonts.get(qn(a)) is not None:
                del fonts.attrib[qn(a)]
        hp = h.paragraph_format
        hp.alignment = WD_ALIGN_PARAGRAPH.CENTER if centro else WD_ALIGN_PARAGRAPH.LEFT
        hp.line_spacing_rule = WD_LINE_SPACING.DOUBLE
        hp.space_before = Pt(0)
        hp.space_after = Pt(0)
        hp.keep_with_next = True


def numero_pagina(seccion):
    p = seccion.header.paragraphs[0]
    p.alignment = WD_ALIGN_PARAGRAPH.RIGHT
    run = p.add_run()
    for tipo, texto in (('begin', None), (None, 'PAGE'), ('end', None)):
        if tipo:
            f = OxmlElement('w:fldChar'); f.set(qn('w:fldCharType'), tipo); run._r.append(f)
        else:
            t = OxmlElement('w:instrText'); t.set(qn('xml:space'), 'preserve'); t.text = texto; run._r.append(t)
    run.font.name = FUENTE
    run.font.size = Pt(12)


def runs(p, texto, tam=None, fuente=None):
    for parte in re.split(r'(\*\*[^*]+\*\*|\*[^*]+\*)', texto):
        if not parte:
            continue
        if parte.startswith('**') and parte.endswith('**'):
            r = p.add_run(parte[2:-2]); r.bold = True
        elif parte.startswith('*') and parte.endswith('*') and len(parte) > 2:
            r = p.add_run(parte[1:-1]); r.italic = True
        else:
            r = p.add_run(parte)
        if tam:
            r.font.size = Pt(tam)
        if fuente:
            r.font.name = fuente


def parrafo(doc, texto='', sangria=False, centro=False, sangria_francesa=False, keep=False, tam=None, simple=False, justificar=False):
    p = doc.add_paragraph()
    pf = p.paragraph_format
    if justificar:
        pf.alignment = WD_ALIGN_PARAGRAPH.JUSTIFY
    if sangria:
        pf.first_line_indent = Cm(1.27)
    if centro:
        pf.alignment = WD_ALIGN_PARAGRAPH.CENTER
    if sangria_francesa:
        pf.left_indent = Cm(1.27); pf.first_line_indent = Cm(-1.27)
    if keep:
        pf.keep_with_next = True
    if simple:
        pf.line_spacing_rule = WD_LINE_SPACING.SINGLE
    runs(p, texto, tam)
    return p


def borde(celda, lados):
    tcPr = celda._tc.get_or_add_tcPr()
    bordes = tcPr.find(qn('w:tcBorders'))
    if bordes is None:
        bordes = OxmlElement('w:tcBorders'); tcPr.append(bordes)
    for lado in lados:
        b = OxmlElement('w:' + lado)
        b.set(qn('w:val'), 'single'); b.set(qn('w:sz'), '8'); b.set(qn('w:color'), '000000')
        bordes.append(b)


def tabla(doc, etiqueta, titulo, filas, nota):
    parrafo(doc, '**' + etiqueta + '**', keep=True)
    parrafo(doc, '*' + titulo + '*', keep=True)
    celdas = [[c.strip() for c in re.split(r'\s\|\s', f)] for f in filas]
    nc = max(len(f) for f in celdas)
    t = doc.add_table(rows=len(celdas), cols=nc)
    t.alignment = WD_TABLE_ALIGNMENT.CENTER
    largo = [max(6, max(min(45, len(f[i])) if i < len(f) else 0 for f in celdas)) for i in range(nc)]
    total = sum(largo)
    for i, col in enumerate(t.columns):
        ancho = Cm(max(2.0, 16.0 * largo[i] / total))
        for c in col.cells:
            c.width = ancho
    for r, fila in enumerate(celdas):
        for c in range(nc):
            celda = t.cell(r, c)
            p = celda.paragraphs[0]
            p.paragraph_format.line_spacing_rule = WD_LINE_SPACING.SINGLE
            p.paragraph_format.space_before = Pt(2); p.paragraph_format.space_after = Pt(2)
            if r < len(celdas) - 1:
                p.paragraph_format.keep_with_next = True
            runs(p, fila[c] if c < len(fila) else '', tam=10.5)
            if r == 0:
                for run in p.runs:
                    run.bold = True
                borde(celda, ['top', 'bottom'])
            if r == len(celdas) - 1:
                borde(celda, ['bottom'])
    tr = t.rows[0]._tr.get_or_add_trPr()
    th = OxmlElement('w:tblHeader'); th.set(qn('w:val'), 'true'); tr.append(th)
    if nota:
        parrafo(doc, '*Nota.* ' + nota, justificar=True)
    parrafo(doc)


def figura(doc, etiqueta, titulo, archivo, nota):
    ruta = CAPTURAS / archivo if (CAPTURAS / archivo).exists() else AQUI / archivo
    parrafo(doc, '**' + etiqueta + '**', keep=True)
    parrafo(doc, '*' + titulo + '*', keep=True)
    ancho_px, alto_px = Image.open(ruta).size
    ancho, alto_max = 15.5, 13.0          # cm
    if ancho_px / alto_px < 0.75:         # capturas de celular
        ancho = 6.5
    if ancho * alto_px / ancho_px > alto_max:
        ancho = alto_max * ancho_px / alto_px
    p = doc.add_paragraph()
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p.paragraph_format.line_spacing_rule = WD_LINE_SPACING.SINGLE
    p.paragraph_format.keep_with_next = True
    p.add_run().add_picture(str(ruta), width=Cm(ancho))
    nota_p = parrafo(doc, '*Nota.* ' + nota, justificar=True)
    nota_p.paragraph_format.space_after = Pt(12)


def codigo(doc, lineas):
    for i, l in enumerate(lineas):
        p = doc.add_paragraph()
        pf = p.paragraph_format
        pf.left_indent = Cm(1.27)
        pf.line_spacing_rule = WD_LINE_SPACING.SINGLE
        if i < len(lineas) - 1:
            pf.keep_with_next = True
        else:
            pf.space_after = Pt(10)
        sh = OxmlElement('w:shd'); sh.set(qn('w:val'), 'clear'); sh.set(qn('w:fill'), 'F0F0F0')
        p._p.get_or_add_pPr().append(sh)
        r = p.add_run(l if l else ' ')
        r.font.name = 'Consolas'; r.font.size = Pt(9.5)


def copiar_caratula(doc, origen: Path, tipo: str):
    """Copia la carátula institucional (hasta el primer salto de página) desde otro .docx,
    con el logo, y cambia el nombre del documento por `tipo`."""
    import copy
    from docx.opc.constants import RELATIONSHIP_TYPE as RT
    fuente = Document(str(origen))
    W = '{http://schemas.openxmlformats.org/wordprocessingml/2006/main}'
    R = '{http://schemas.openxmlformats.org/officeDocument/2006/relationships}'
    cuerpo = doc.element.body
    fin = cuerpo[-1]                                     # sectPr del documento nuevo
    for el in fuente.element.body.iterchildren():
        if el.tag == W + 'sectPr':
            break
        nuevo = copy.deepcopy(el)
        for blip in nuevo.iter('{http://schemas.openxmlformats.org/drawingml/2006/main}blip'):
            rid = blip.get(R + 'embed')
            parte = fuente.part.related_parts[rid]
            blip.set(R + 'embed', doc.part.relate_to(parte, RT.IMAGE))
        fin.addprevious(nuevo)
        texto = ''.join(t.text or '' for t in nuevo.iter(W + 't'))
        if texto.strip().lower().startswith('manual de'):
            ts = list(nuevo.iter(W + 't'))
            ts[0].text = tipo
            for t in ts[1:]:
                t.text = ''
        if nuevo.findall('.//' + W + 'br[@' + W + 'type="page"]'):
            break


def generar(contenido: Path, salida: Path, caratula: Path = None, tipo: str = ''):
    lineas = contenido.read_text(encoding='utf-8').splitlines()
    doc = Document()
    sec = doc.sections[0]
    sec.page_width, sec.page_height = Cm(21.0), Cm(29.7)
    for m in ('left_margin', 'right_margin', 'top_margin', 'bottom_margin'):
        setattr(sec, m, Cm(2.54))
    estilo_base(doc)
    numero_pagina(sec)
    doc.core_properties.author = 'Yakelin Madeleine Chipana Larico; Birgilio Ronald Yanqui Escarcena'
    doc.core_properties.language = 'es-PE'
    if caratula:
        copiar_caratula(doc, caratula, tipo)
        doc.core_properties.title = tipo

    i = 0
    while i < len(lineas):
        l = lineas[i]; i += 1
        if not l.strip():
            continue
        marca, _, texto = l.partition(' ')
        if marca == '@TT':
            for _ in range(3):
                parrafo(doc)
            p = parrafo(doc, '**' + texto + '**', centro=True)
            doc.core_properties.title = texto
            parrafo(doc)
        elif marca == '@C':
            parrafo(doc, texto, centro=True)
        elif marca == '@PB':
            doc.add_page_break()
        elif marca in ('@H1', '@H2', '@H3'):
            doc.add_heading(texto, level=int(marca[2]))
        elif marca == '@P':
            parrafo(doc, texto, sangria=True, justificar=True)
        elif marca == '@NOTA':
            parrafo(doc, texto, justificar=True)
        elif marca == '@N':
            p = parrafo(doc, texto, justificar=True)
            p.paragraph_format.left_indent = Cm(1.9); p.paragraph_format.first_line_indent = Cm(-0.63)
            p.paragraph_format.tab_stops.add_tab_stop(Cm(1.9))
        elif marca == '@B':
            p = parrafo(doc, '•\t' + texto, justificar=True)
            p.paragraph_format.left_indent = Cm(1.9); p.paragraph_format.first_line_indent = Cm(-0.63)
            p.paragraph_format.tab_stops.add_tab_stop(Cm(1.9))
        elif marca == '@REF':
            parrafo(doc, texto, sangria_francesa=True)
        elif marca == '@CODE':
            bloque = []
            while lineas[i] != '@END':
                bloque.append(lineas[i]); i += 1
            i += 1
            codigo(doc, bloque)
        elif marca == '@TABLE':
            etiqueta, titulo = texto.split('|', 1)
            filas, nota = [], None
            while lineas[i] != '@END':
                if lineas[i].startswith('@NOTE '):
                    nota = lineas[i][6:]
                elif lineas[i].strip():
                    filas.append(lineas[i])
                i += 1
            i += 1
            tabla(doc, etiqueta, titulo, filas, nota)
        elif marca == '@FIG':
            etiqueta, titulo, archivo, nota = texto.split('|', 3)
            figura(doc, etiqueta, titulo, archivo, nota)
        else:
            raise ValueError('Marca desconocida en la línea %d: %s' % (i, l))
    doc.save(salida)
    print('Generado:', salida)


if __name__ == '__main__':
    # python generar_manual.py contenido.txt Nombre [caratula.docx "Manual de ..."]
    entrada = Path(sys.argv[1])
    nombre = sys.argv[2]
    caratula = Path(sys.argv[3]) if len(sys.argv) > 3 else None
    tipo = sys.argv[4] if len(sys.argv) > 4 else ''
    generar(entrada, AQUI / (nombre + '.docx'), caratula, tipo)
