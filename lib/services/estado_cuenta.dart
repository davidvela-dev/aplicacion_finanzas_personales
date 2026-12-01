import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:csv/csv.dart';

import '../models/movimiento.dart';

class EstadoCuenta {
  static const maximo = 250;

  static List<Movimiento> leerCsv(Uint8List bytes) {
    String contenido;
    try {
      contenido = utf8.decode(bytes);
    } on FormatException {
      contenido = latin1.decode(bytes);
    }
    final texto = contenido
        .replaceFirst('\uFEFF', '')
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .trim();
    final separador = texto.split('\n').first.contains(';') ? ';' : ',';
    final tabla = CsvToListConverter(
      fieldDelimiter: separador,
      eol: '\n',
      shouldParseNumbers: false,
      allowInvalid: false,
    ).convert(texto);
    if (tabla.isEmpty) throw const FormatException('El CSV está vacío.');
    final columnas = tabla.first
        .map(
          (c) => c
              .toString()
              .trim()
              .toLowerCase()
              .replaceAll('ó', 'o')
              .replaceAll('í', 'i'),
        )
        .toList();
    int columna(List<String> opciones) =>
        columnas.indexWhere(opciones.contains);
    final fecha = columna(['fecha']);
    final concepto = columna(['concepto', 'descripcion', 'titulo']);
    final importe = columna(['monto', 'importe']);
    final cargo = columna(['cargo', 'retiro', 'cargos']);
    final abono = columna(['abono', 'deposito', 'abonos']);
    final categoria = columna(['categoria']);
    if (fecha < 0 ||
        concepto < 0 ||
        (importe < 0 && (cargo < 0 || abono < 0))) {
      throw const FormatException(
        'Se necesitan Fecha, Concepto y Monto, o las columnas Cargo y Abono.',
      );
    }
    final filas = <Movimiento>[];
    for (var i = 1; i < tabla.length; i++) {
      final fila = tabla[i];
      if (fila.every((c) => c.toString().trim().isEmpty)) continue;
      String leer(int col) => col < 0 ? '' : fila[col].toString().trim();
      try {
        if (fila.length != columnas.length) {
          throw const FormatException('Número de columnas incorrecto.');
        }
        double cantidad;
        if (importe >= 0) {
          cantidad = _monto(leer(importe));
        } else {
          final retiro = leer(cargo).isEmpty ? 0.0 : _monto(leer(cargo));
          final deposito = leer(abono).isEmpty ? 0.0 : _monto(leer(abono));
          if (retiro < 0 || deposito < 0 || (retiro > 0 && deposito > 0)) {
            throw const FormatException('Revisa las columnas Cargo y Abono.');
          }
          cantidad = deposito - retiro;
        }
        filas.add(
          _movimiento(
            leer(fecha),
            leer(concepto),
            cantidad,
            leer(categoria),
          ),
        );
      } on FormatException catch (e) {
        throw FormatException('Fila ${i + 1}. ${e.message}');
      }
    }
    return _identificar(filas, bytes);
  }

  static List<Movimiento> leerTextoPdf(String texto, Uint8List bytes) {
    final filas = <Movimiento>[];
    final fechaInicial = RegExp(r'^\d{1,4}[-/]\d{1,2}[-/]\d{1,4}\b');
    final patron = RegExp(r'^(\S+)\s+(.+?)\s+([+-]\s*\$?\s*[\d.,]+)\s*$');
    for (final linea
        in const LineSplitter().convert(texto).map((s) => s.trim())) {
      if (!fechaInicial.hasMatch(linea)) continue;
      final partes = patron.firstMatch(linea);
      if (partes == null ||
          RegExp(r'\d[.,]\d{2}$').hasMatch(partes[2]!.trim())) {
        throw const FormatException(
          'El PDF tiene columnas de importes ambiguas. Usa el CSV de tu banco.',
        );
      }
      filas.add(_movimiento(partes[1]!, partes[2]!, _monto(partes[3]!), ''));
    }
    if (filas.isEmpty) {
      throw const FormatException(
        'No se encontraron filas con fecha, concepto e importe con signo. Usa un PDF con texto o un CSV.',
      );
    }
    return _identificar(filas, bytes);
  }

  static List<Movimiento> _identificar(
    List<Movimiento> filas,
    Uint8List bytes,
  ) {
    if (filas.isEmpty || filas.length > maximo) {
      throw const FormatException(
        'Selecciona un estado con 1 a 250 movimientos.',
      );
    }
    final archivo = sha256.convert(bytes);
    return [
      for (var i = 0; i < filas.length; i++)
        filas[i].copyWith(id: 'imp_${archivo}_$i'),
    ];
  }

  static double _monto(String valor) {
    final limpio = valor.replaceAll(RegExp(r'[\s$]'), '');
    final mx = RegExp(r'^[+-]?(?:\d+|\d{1,3}(?:,\d{3})+)(?:\.\d{1,2})?$');
    if (mx.hasMatch(limpio)) return double.parse(limpio.replaceAll(',', ''));
    if (RegExp(r'^[+-]?\d+,\d{1,2}$').hasMatch(limpio)) {
      return double.parse(limpio.replaceAll(',', '.'));
    }
    throw const FormatException('Importe inválido.');
  }

  static Movimiento _movimiento(
    String dia,
    String concepto,
    double monto,
    String categoria,
  ) {
    final iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(dia);
    final local = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(dia);
    if (iso == null && local == null) {
      throw const FormatException('Usa AAAA-MM-DD o DD/MM/AAAA.');
    }
    final partes = iso ?? local!;
    final anio = int.parse(partes[iso != null ? 1 : 3]!);
    final mes = int.parse(partes[2]!);
    final d = int.parse(partes[iso != null ? 3 : 1]!);
    final fecha = DateTime(anio, mes, d);
    if (fecha.year != anio ||
        fecha.month != mes ||
        fecha.day != d ||
        anio < 1900) {
      throw const FormatException('Fecha inválida.');
    }
    if (concepto.isEmpty || !monto.isFinite || monto == 0) {
      throw const FormatException(
        'Se necesita un concepto y un importe distinto de cero.',
      );
    }
    return Movimiento(
      titulo: concepto,
      categoria: categoria.isNotEmpty
          ? categoria
          : (monto > 0 ? 'Ingreso' : 'Sin categoría'),
      monto: monto.abs(),
      fecha: fecha,
      esIngreso: monto > 0,
    );
  }

  static String exportar(Iterable<Movimiento> movimientos) {
    String celda(String s) =>
        RegExp(r'^\s*[=+@\-\t\r]').hasMatch(s) ? "'$s" : s;
    return '\uFEFF${const ListToCsvConverter().convert([
          ['Fecha', 'Concepto', 'Monto', 'Categoría'],
          for (final m in movimientos)
            [
              m.fecha.toIso8601String().split('T').first,
              celda(m.titulo),
              (m.esIngreso ? m.monto : -m.monto).toStringAsFixed(2),
              celda(m.categoria),
            ],
        ])}';
  }
}
