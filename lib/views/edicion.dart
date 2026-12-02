import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../constants/rutas.dart';
import '../models/movimiento.dart';
import '../viewmodels/finanzas_provider.dart';
import '../widgets/componentes.dart';

class EdicionView extends StatefulWidget {
  const EdicionView({super.key, this.borrador});
  final Movimiento? borrador;
  @override
  State<EdicionView> createState() => _EdicionViewState();
}

class _EdicionViewState extends State<EdicionView> {
  final _formulario = GlobalKey<FormState>();
  final _monto = TextEditingController();
  final _nota = TextEditingController();
  bool _esIngreso = false;
  String _categoria = 'Alimentación';
  DateTime _fecha = DateTime.now();
  Movimiento? _anterior;
  bool _cargado = false;
  bool _guardando = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_cargado) return;
    _anterior = widget.borrador ??
        ModalRoute.of(context)?.settings.arguments as Movimiento?;
    final anterior = _anterior;
    if (anterior != null) {
      _monto.text = anterior.monto.toStringAsFixed(2);
      _nota.text = anterior.titulo;
      _categoria = anterior.categoria;
      _fecha = anterior.fecha;
      _esIngreso = anterior.esIngreso;
    }
    _cargado = true;
  }

  @override
  void dispose() {
    _monto.dispose();
    _nota.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (_guardando || !_formulario.currentState!.validate()) return;
    final m = Movimiento(
      id: _anterior?.id,
      titulo: _nota.text.trim(),
      categoria: _esIngreso ? 'Ingreso' : _categoria,
      monto: double.parse(_monto.text.replaceAll(',', '.')),
      fecha: _fecha,
      esIngreso: _esIngreso,
    );
    if (widget.borrador != null) {
      Navigator.pop(context, m);
      return;
    }
    setState(() => _guardando = true);
    try {
      await context.read<FinanzasProvider>().guardarMovimiento(m);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) aviso(context, 'No se pudo guardar. Revisa tu conexión.');
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Future<void> _borrar() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Eliminar movimiento?'),
        content: const Text('Se borrará de tu cuenta permanentemente.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;
    await context.read<FinanzasProvider>().eliminarMovimiento(_anterior!.id!);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final datos = context.watch<FinanzasProvider>();
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.borrador != null
              ? 'Revisar movimiento'
              : _anterior == null
                  ? 'Nuevo movimiento'
                  : 'Editar movimiento',
        ),
        actions: [
          if (_anterior != null && widget.borrador == null)
            IconButton(
              tooltip: 'Eliminar',
              onPressed: _borrar,
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(24, 12, 24, 12),
        child: FilledButton.icon(
          onPressed: _guardando ? null : _guardar,
          icon: const Icon(Icons.check),
          label: Text(
            widget.borrador == null ? 'Guardar' : 'Aplicar a la revisión',
          ),
        ),
      ),
      body: Form(
        key: _formulario,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Row(
              children: [
                for (final ingreso in [false, true])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(ingreso ? 'Ingreso' : 'Gasto'),
                        selected: _esIngreso == ingreso,
                        onSelected: (_) => setState(() => _esIngreso = ingreso),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _monto,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
              decoration: const InputDecoration(
                labelText: 'Monto en MXN',
                prefixText: '\$ ',
              ),
              validator: (v) {
                final monto = double.tryParse((v ?? '').replaceAll(',', '.'));
                return monto == null || !monto.isFinite || monto <= 0
                    ? 'Escribe un monto válido'
                    : null;
              },
            ),
            const SizedBox(height: 24),
            const Text(
              'CATEGORÍA',
              style: TextStyle(fontSize: 11, letterSpacing: 1.4),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final categoria in datos.categorias.where(
                  (c) => _esIngreso
                      ? c.nombre == 'Ingreso'
                      : c.nombre != 'Ingreso',
                ))
                  ChoiceChip(
                    avatar:
                        Icon(categoria.icono, size: 17, color: categoria.color),
                    label: Text(categoria.nombre),
                    selected: _esIngreso || _categoria == categoria.nombre,
                    onSelected: (_) =>
                        setState(() => _categoria = categoria.nombre),
                  ),
                ActionChip(
                  label: const Text('+ Nueva'),
                  onPressed: () =>
                      Navigator.pushNamed(context, Rutas.categorias),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Tarjeta(
              padding: EdgeInsets.zero,
              child: ListTile(
                leading: const Icon(Icons.calendar_month_outlined),
                title: const Text('Fecha'),
                subtitle: Text('${_fecha.day}/${_fecha.month}/${_fecha.year}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  final fecha = await showDatePicker(
                    context: context,
                    initialDate: _fecha,
                    firstDate:
                        DateTime(_fecha.year < 1900 ? _fecha.year : 1900),
                    lastDate: DateTime(
                      _fecha.year > 2100 ? _fecha.year : 2100,
                      12,
                      31,
                    ),
                  );
                  if (fecha != null && mounted) setState(() => _fecha = fecha);
                },
              ),
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _nota,
              maxLength: 60,
              decoration: const InputDecoration(
                labelText: 'Descripción',
                hintText: 'Ej. Café con amigos',
                prefixIcon: Icon(Icons.edit_note),
              ),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'Agrega una descripción' : null,
            ),
          ],
        ),
      ),
    );
  }
}
