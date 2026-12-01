import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:share_plus/share_plus.dart';

import '../models/movimiento.dart';
import '../widgets/componentes.dart';
import 'estado_cuenta.dart';

Future<List<Movimiento>> leerArchivo(String nombre, Uint8List bytes) async {
  if (bytes.length > 12 * 1024 * 1024) {
    throw const FormatException('Elige un archivo de hasta 12 MB.');
  }
  if (nombre.toLowerCase().endsWith('.csv')) return EstadoCuenta.leerCsv(bytes);
  if (!nombre.toLowerCase().endsWith('.pdf')) {
    throw const FormatException('Elige un PDF o CSV.');
  }
  await pdfrxFlutterInitialize();
  final pdf = await PdfDocument.openData(bytes);
  try {
    final texto = StringBuffer();
    for (final pagina in pdf.pages) {
      texto.writeln((await pagina.loadText())?.fullText ?? '');
    }
    return EstadoCuenta.leerTextoPdf(texto.toString(), bytes);
  } finally {
    await pdf.dispose();
  }
}

Future<void> compartirHistorial(
  BuildContext context,
  List<Movimiento> movimientos,
) async {
  if (movimientos.isEmpty) {
    aviso(context, 'Aún no hay movimientos para exportar.');
    return;
  }
  final caja = context.findRenderObject() as RenderBox;
  try {
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            utf8.encode(EstadoCuenta.exportar(movimientos)),
            mimeType: 'text/csv',
          ),
        ],
        fileNameOverrides: ['saldo-movimientos.csv'],
        sharePositionOrigin: caja.localToGlobal(Offset.zero) & caja.size,
      ),
    );
  } catch (_) {
    if (context.mounted) aviso(context, 'No se pudo compartir el archivo.');
  }
}
