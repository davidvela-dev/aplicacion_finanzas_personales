import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../constants/tema.dart';
import '../models/movimiento.dart';
import 'edicion.dart';
import '../services/archivos_service.dart';
import '../viewmodels/finanzas_provider.dart';
import '../widgets/componentes.dart';

class SubirView extends StatefulWidget {
  const SubirView({super.key});
  @override
  State<SubirView> createState() => _SubirViewState();
}

class _SubirViewState extends State<SubirView> {
  String _archivo = '';
  String _mensaje = '';
  bool _ocupado = false;
  List<Movimiento> _filas = [];
  final _seleccion = <String>{};

  Future<void> _seleccionar() async {
    setState(() {
      _ocupado = true;
      _mensaje = '';
    });
    try {
      final resultado = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv', 'pdf'],
        withData: true,
      );
      if (resultado == null || !mounted) return;
      final archivo = resultado.files.single;
      if (archivo.bytes == null) {
        throw const FormatException('No se pudo leer el archivo.');
      }
      final filas = await leerArchivo(archivo.name, archivo.bytes!);
      if (!mounted) return;
      setState(() {
        _archivo = archivo.name;
        _filas = filas;
        _seleccion
          ..clear()
          ..addAll(filas.map((m) => m.id!));
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _filas = [];
          _archivo = '';
          _seleccion.clear();
          _mensaje = e is FormatException
              ? e.message
              : 'No se pudo abrir el archivo. Revisa que sea legible y esté sin contraseña.';
        });
      }
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _editar(Movimiento fila) async {
    final cambio = await Navigator.push<Movimiento>(
      context,
      MaterialPageRoute(
        builder: (_) => EdicionView(borrador: fila),
      ),
    );
    if (cambio == null || !mounted) return;
    setState(() => _filas[_filas.indexOf(fila)] = cambio);
  }

  Future<void> _confirmar() async {
    setState(() => _ocupado = true);
    try {
      final cantidad = await context.read<FinanzasProvider>().importar(
            _filas.where((m) => _seleccion.contains(m.id)).toList(),
          );
      if (!mounted) return;
      setState(() {
        _mensaje = cantidad == 0
            ? 'Estos movimientos ya estaban guardados.'
            : 'Movimientos guardados: $cantidad. Ya puedes verlos en tu historial.';
        _filas = [];
        _archivo = '';
        _seleccion.clear();
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _mensaje =
              'No se confirmó la importación. Revisa tu conexión y vuelve a intentarlo.',
        );
      }
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Estados de cuenta')),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Encabezado(
              titulo: 'Importar movimientos',
              subtitulo:
                  'Elige un estado de cuenta y revisa las filas antes de guardarlas.',
            ),
            const Text(
              'CSV: Fecha, Concepto y Monto con signo, o Cargo y Abono. Categoría es opcional. PDF con texto: una operación por línea con fecha, concepto e importe con signo.',
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _ocupado ? null : _seleccionar,
              icon: const Icon(Icons.upload_file),
              label: const Text('Seleccionar archivo'),
            ),
            if (_ocupado) const LinearProgressIndicator(),
            if (_mensaje.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(_mensaje),
              ),
            if (_filas.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(_archivo, style: Theme.of(context).textTheme.titleMedium),
              Text('${_seleccion.length} de ${_filas.length} seleccionados'),
              for (final m in _filas)
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Revisar ${m.titulo}',
                      onPressed: _ocupado ? null : () => _editar(m),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    Expanded(
                      child: CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _seleccion.contains(m.id),
                        title: Text(m.titulo),
                        subtitle: Text(
                          '${m.esIngreso ? '+' : '-'}${dinero(m.monto)} · ${m.categoria}\n${fechaLarga(m.fecha)}',
                        ),
                        onChanged: _ocupado
                            ? null
                            : (v) => setState(() {
                                  if (v == true) {
                                    _seleccion.add(m.id!);
                                  } else {
                                    _seleccion.remove(m.id);
                                  }
                                }),
                      ),
                    ),
                  ],
                ),
            ],
          ],
        ),
        bottomNavigationBar: _filas.isEmpty
            ? null
            : SafeArea(
                minimum: const EdgeInsets.all(16),
                child: FilledButton(
                  onPressed: _ocupado || _seleccion.isEmpty ? null : _confirmar,
                  child: const Text('Confirmar importación'),
                ),
              ),
      );
}
