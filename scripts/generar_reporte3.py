"""Genera el reporte de Saldo. Requiere reportlab. Ejecutar desde cualquier carpeta."""
import argparse
import json
from pathlib import Path
from urllib.parse import urlparse
from xml.sax.saxutils import escape

from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.utils import ImageReader
from reportlab.pdfgen import canvas
from reportlab.platypus import Paragraph

BASE = Path(__file__).resolve().parents[1] / "entrega3"
REPO = "https://github.com/davidvela-dev/aplicacion_finanzas_personales"
W, H = A4
M = 43
INK = "#162F2A"
GREEN = "#146953"
MUTED = "#506760"
LINE = "#C7D6CF"
LIGHT = "#ECF4EF"
WHITE = "#FFFFFF"
DARK = "#103B30"


def color(value):
    return colors.HexColor(value)


def fill(value):
    pdf.setFillColor(color(value))


def label(x, y, text, size=11, face="Helvetica", shade=INK):
    fill(shade)
    pdf.setFont(face, size)
    pdf.drawString(x, H-y, text)


def block(x, y, width, text, size=11, leading=16, shade=INK, bold=False):
    style = ParagraphStyle("texto", fontName="Helvetica-Bold" if bold else "Helvetica",
                           fontSize=size, leading=leading, textColor=color(shade))
    content = Paragraph(escape(text), style)
    _, height = content.wrap(width, H)
    content.drawOn(pdf, x, H-y-height)
    return y+height


def rect(x, y, width, height, shade, radius=0):
    fill(shade)
    pdf.roundRect(x, H-y-height, width, height, radius, fill=1, stroke=0)


def rule(y):
    pdf.setStrokeColor(color(LINE))
    pdf.line(M, H-y, W-M, H-y)


def shot(name, center, top, height):
    image = ImageReader(str(BASE / "evidencias" / (name+".png")))
    iw, ih = image.getSize()
    width = height*iw/ih
    rect(center-width/2-1, top-1, width+2, height+2, LINE, 3)
    pdf.drawImage(image, center-width/2, H-top-height, width, height, mask="auto")


def header(section, title, intro):
    label(M, 48, "saldo", 20, "Helvetica-Bold", GREEN)
    label(M+64, 46, "PROYECTO FINAL  /  ENTREGA 3", 9, "Helvetica-Bold", MUTED)
    rule(63)
    label(M, 96, section.upper(), 9, "Helvetica-Bold", GREEN)
    label(M, 137, title, 31, "Helvetica-Bold")
    block(M, 153, W-2*M, intro, 12, 17, MUTED)


def end(page):
    rule(786)
    label(M, 805, "Saldo  /  Desarrollo de aplicaciones móviles", 9, shade=MUTED)
    pdf.setFont("Helvetica", 9)
    pdf.drawRightString(W-M,H-805,f"{page} / 7")
    pdf.showPage()


def item(x,y,width,title,text):
    y = block(x,y,width,title,13,17,GREEN,True)
    return block(x,y+6,width,text,11,16)+18


def row(y, title, content):
    label(M+10, y+16, title, 11, "Helvetica-Bold", GREEN)
    bottom = block(M+143, y+4, W-2*M-153, content, 10.5, 15)
    rule(bottom+12)
    return bottom+22


def evidence_pair(left,right,labels,notes,top=215):
    centers=(W*0.285,W*0.715)
    for center, image, heading, note in zip(centers,(left,right),labels,notes):
        shot(image, center, top, 409)
        x=center-105
        label(x, top+440, heading, 12, "Helvetica-Bold", GREEN)
        block(x, top+453, 207, note, 10.4, 15)


def make(video):
    # Portada y acceso directo al material que evalúa el profesor.
    rect(0,0,W,286,DARK)
    label(M,58,"DESARROLLO DE APLICACIONES MÓVILES",10,"Helvetica-Bold","#BDE3D2")
    label(M,151,"Saldo",74,"Helvetica-Bold",WHITE)
    label(M,194,"Finanzas personales en Flutter",24,"Helvetica",WHITE)
    label(M,248,"Entrega 3   /   Presentación final",14,"Helvetica","#C7E8D9")
    y=block(M,319,279,"Del estado de cuenta al balance",24,28,INK,True)
    y=block(M,y+14,255,"Saldo reúne ingresos, gastos y presupuestos en un mismo historial. Una persona puede importar un archivo, revisar cada operación y comprobar cómo cambia su saldo.",12,18)
    label(M,y+42,"EQUIPO",9,"Helvetica-Bold",GREEN)
    for i,name in enumerate(["Vittorio Catino","David Valdez Martinez","David Vela"]):
        label(M,y+68+21*i,name,13)
    shot("04-inicio",452,303,294)
    rect(M,622,W-2*M,97,LIGHT,10)
    if video:
        label(M+15,649,"Video de presentación del equipo",14,"Helvetica-Bold",GREEN)
        label(M+15,674,"Abrir la presentación con las tres voces",12,"Helvetica-Bold")
        pdf.linkURL(video,(M+12,H-685,W-M-12,H-637),relative=0)
        tail = block(M+15,684,W-2*M-30,video,8,10,MUTED)
        if tail>717:
            raise ValueError("Usa una liga compartida más corta para que quepa en la portada.")
    else:
        label(M+15,651,"Borrador para revisión del equipo",14,"Helvetica-Bold",GREEN)
        block(M+15,665,W-2*M-30,"Falta incorporar la liga al video narrado por los tres integrantes. La versión para Canvas debe llevar el enlace que abre la presentación terminada.",11,16)
    label(M,754,"Ver el repositorio del equipo en GitHub",11,"Helvetica-Bold",GREEN)
    pdf.linkURL(REPO,(M,H-757,M+220,H-741),relative=0)
    end(1)

    header("Acceso y perfil","Una cuenta por persona","La sesión identifica al dueño del historial. El perfil reúne sus preferencias, la foto elegida y el estado de registro del dispositivo.")
    evidence_pair("01-acceso","02-foto-perfil",("Acceso a Saldo","Foto elegida desde el iPhone"),
                  ("El registro por correo pide nombre y contraseña. La pantalla también ofrece el acceso con Google.",
                   "Tocar Cambiar foto abre la galería. En la prueba se eligió la imagen de flores. Más abajo se ve el dispositivo registrado."))
    end(2)

    header("Integración técnica","De Flutter a Firestore","Así llega una operación de la pantalla al historial de la cuenta y al balance que se muestra en Inicio.")
    y=216
    for num,title,content in [
        ("01","La pantalla recoge los datos","El formulario valida fecha, descripción e importe. En una importación, cada fila se presenta primero como un Movimiento que el usuario puede revisar."),
        ("02","La sesión determina la ruta","Firebase Authentication entrega un UID. FinanzasProvider lo usa al leer o escribir bajo usuarios/{uid}. Los movimientos de otras cuentas tienen rutas distintas."),
        ("03","Firestore confirma la escritura","Un alta manual escribe un documento. La importación usa una transacción que consulta los identificadores antes de crear las filas nuevas."),
        ("04","La pantalla recibe el cambio","El proveedor escucha snapshots de Firestore y notifica a los widgets. Inicio suma ingresos y gastos. Movimientos, Categorías y Alertas también admiten actualizar deslizando hacia abajo.")]:
        label(M,y+15,num,13,"Helvetica-Bold",GREEN)
        y=item(M+41,y,W-2*M-41,title,content)
    rule(y+5)
    label(M,y+34,"Qué se guarda",16,"Helvetica-Bold")
    y+=51
    for k,v in [("Perfil de usuario","Nombre, preferencias, referencia a la foto local y token FCM cuando el dispositivo completa el registro."),
                ("Movimientos","Fecha, título, categoría, monto y tipo de operación. El signo del archivo define si es ingreso o gasto."),
                ("Otras colecciones","Categorías personalizadas y presupuestos por categoría. Las reglas del repositorio comprueban el UID de la sesión.")]:
        y=row(y,k,v)
    end(3)

    header("Factor WOW","Importar y revisar","El usuario selecciona un archivo real desde el teléfono. Puede corregir una fila o excluirla antes de confirmar el guardado.")
    evidence_pair("07-revision-csv","10-revision-pdf",("CSV de noviembre","PDF de diciembre"),
                  ("La beca y tres gastos se presentan como cuatro operaciones. El lápiz abre la revisión y la casilla determina qué se importa.",
                   "Se reconocieron dos operaciones con texto seleccionable. Al confirmar, se guardaron la venta de libros y el gasto de material escolar."))
    block(M,735,W-2*M,"El CSV admite monto o cargo y abono. El PDF requiere texto con una operación por línea. Se admiten hasta 250 filas y 12 MB por archivo. Para un escaneo se necesita el CSV original.",9.5,13,MUTED)
    end(4)

    header("Presupuesto y salida de datos","Del gasto a la alerta","Una vez guardadas las operaciones, el mismo historial alimenta las alertas, las gráficas y la exportación.")
    evidence_pair("05-alerta","06-exportacion",("Presupuesto de Alimentación","Exportación desde Reportes"),
                  ("En noviembre, el supermercado sumó $320.50 de un presupuesto de $400. El umbral de aviso estaba en 80%.",
                   "Saldo generó un CSV del historial y abrió el menú nativo de iOS para guardarlo o compartirlo. Ajustes ofrece la misma acción."))
    end(5)

    header("Validación y modelo de negocio","Comprobar el resultado","La prueba utilizó una cuenta de clase, un simulador de iPhone y operaciones ficticias guardadas en el proyecto Firebase del equipo.")
    for i,(t,v) in enumerate([("Ingresos","$2,850.00"),("Gastos","$595.50"),("Balance","$2,254.50")]):
        x=M+i*174
        rect(x,212,161,74,LIGHT,8)
        label(x+12,236,t,10,"Helvetica-Bold",GREEN)
        label(x+12,268,v,20,"Helvetica-Bold")
    y=312
    y=row(y,"Cómo cuadra","Beca $2,500 y venta de libros $350. Se descontaron supermercado $320.50, transporte $85, cine $120 y material escolar $70.")
    y=row(y,"Pruebas de código","Se verificaron lectura de archivos, fechas, importes y exportación. En emuladores de Firebase se comprobó la lectura exclusiva por usuario con dos cuentas.")
    y=row(y,"Reimportación","Repetir el mismo archivo conserva las filas que ya existen, incluso si después se les cambió el monto o la categoría. Dos archivos distintos pueden contener la misma operación.")
    y=row(y,"Alcance probado","El registro por correo, la foto, el alta de token FCM, la importación, la alerta y la exportación se observaron en iOS. La lectura de PDF requiere texto seleccionable.")
    y+=16
    label(M,y+8,"Cómo podría generar ingresos",18,"Helvetica-Bold")
    block(M,y+26,W-2*M,"Proponemos captura y presupuestos gratuitos para estudiantes y personas que hoy usan una hoja de cálculo. Una suscripción opcional podría cubrir importaciones frecuentes y reportes avanzados. La hipótesis es que ahorrar tiempo cada mes justifique el pago. Para validarla mediríamos tiempo ahorrado, uso recurrente y costo de servicio por usuario.",11.5,17)
    end(6)

    intro="Reflexiones de los tres integrantes sobre los resultados de la entrega y las pruebas que quedan por hacer." if video else "Propuestas basadas en las reflexiones de la entrega 2. Cada integrante debe revisar su texto antes de presentar la versión final."
    header("Cierre del equipo","Conclusiones individuales",intro)
    y=218
    for conclusion in json.loads((BASE/"conclusiones.json").read_text()):
        y=item(M,y,W-2*M,conclusion["nombre"],conclusion["texto"])
        rule(y)
        y+=28
    end(7)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--video", help="Liga pública o compartida del video narrado y revisado por el equipo.")
    args = parser.parse_args()
    if args.video and (urlparse(args.video).scheme != "https" or not urlparse(args.video).hostname):
        parser.error("Usa la liga HTTPS completa del video.")
    filename = "reporte_entrega3.pdf" if args.video else "reporte_entrega3_borrador.pdf"
    pdf = canvas.Canvas(str(BASE/filename), pagesize=A4, pageCompression=1)
    pdf.setTitle("Saldo · Reporte del proyecto final")
    pdf.setAuthor("Vittorio Catino, David Valdez Martinez y David Vela")
    make(args.video)
    pdf.save()
    print(BASE/filename)
