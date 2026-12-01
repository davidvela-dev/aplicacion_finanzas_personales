import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:aplicacion_finanzas_personales/services/estado_cuenta.dart';

void main() {
  Uint8List bytes(String s) => Uint8List.fromList(utf8.encode(s));
  test('CSV con BOM, comillas, salto de línea y monedas', () {
    final datos = bytes(
      '\uFEFFFecha,Descripción,Monto,Categoría\r\n02/11/2026,"Super,\nmercado","-1,200.30",Alimentación\r\n',
    );
    final m = EstadoCuenta.leerCsv(datos).single;
    expect(m.monto, 1200.30);
    expect(m.titulo, 'Super,\nmercado');
    expect(m.esIngreso, false);
    expect(m.fecha, DateTime(2026, 11, 2));
    expect(EstadoCuenta.leerCsv(datos).single.id, m.id);
    expect(
      EstadoCuenta.leerCsv(bytes(EstadoCuenta.exportar([m]))).single.monto,
      m.monto,
    );
  });
  test('Cargo y abono, separador punto y coma y coma decimal', () {
    final datos = bytes(
      'Fecha;Concepto;Cargo;Abono\n2026-11-10;Beca;;1250,50\n10/11/2026;Bus;10;',
    );
    final filas = EstadoCuenta.leerCsv(datos);
    expect(filas.first.esIngreso, true);
    expect(filas.first.monto, 1250.50);
    expect(filas.last.esIngreso, false);
  });
  test(
      'Rechaza fechas imposibles y filas incompletas sin promover un lote parcial',
      () {
    for (final fila in [
      '2026-02-30,Bus,-2',
      '2026-02-28,Bus',
      '2026-02-28,Bus,NaN',
    ]) {
      expect(
        () => EstadoCuenta.leerCsv(
          bytes('Fecha,Concepto,Monto\n2026-11-01,Beca,100\n$fila'),
        ),
        throwsFormatException,
      );
    }
  });
  test('PDF de texto reconoce signos y rechaza una fila con saldo ambiguo', () {
    final filas = EstadoCuenta.leerTextoPdf(
      'ESTADO DE CUENTA\r\n01/11/2026 Beca +2,500.00\r\n02/11/2026 Transporte -50.00',
      bytes('pdf'),
    );
    expect(filas.map((m) => m.esIngreso), [true, false]);
    expect(
      () => EstadoCuenta.leerTextoPdf(
        '01/11/2026 Bus -50.00 +900.00',
        bytes('pdf'),
      ),
      throwsFormatException,
    );
  });
  test('Dos renglones iguales del mismo documento conservan ids distintos', () {
    const fila = '01/11/2026,Bus,-10';
    final datos = bytes('Fecha,Concepto,Monto\n$fila\n$fila');
    final filas = EstadoCuenta.leerCsv(datos);
    expect(filas.first.id, isNot(filas.last.id));
  });
}
