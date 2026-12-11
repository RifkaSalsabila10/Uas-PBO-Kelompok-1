import 'package:flutter/material.dart';

import 'measurement.dart';

class EditMeasurementDialog extends StatefulWidget {
  const EditMeasurementDialog({
    super.key,
    required this.measurement,
    required this.onSave,
  });

  final Measurement measurement;
  final void Function(Measurement updated) onSave;

  @override
  State<EditMeasurementDialog> createState() => _EditMeasurementDialogState();
}

class _EditMeasurementDialogState extends State<EditMeasurementDialog> {
  late final TextEditingController _kwhController;
  late final TextEditingController _teganganController;
  late final TextEditingController _arusController;
  late final TextEditingController _perangkatController;
  late String _status;

  @override
  void initState() {
    super.initState();
    _kwhController = TextEditingController(text: widget.measurement.kwh.toString());
    _teganganController =
        TextEditingController(text: widget.measurement.tegangan.toString());
    _arusController = TextEditingController(text: widget.measurement.arus.toString());
    _perangkatController = TextEditingController(text: widget.measurement.perangkat);
    _status = widget.measurement.status;
  }

  @override
  void dispose() {
    _kwhController.dispose();
    _teganganController.dispose();
    _arusController.dispose();
    _perangkatController.dispose();
    super.dispose();
  }

  double? _parse(String text) => double.tryParse(text.trim().replaceAll(',', '.'));

  @override
  Widget build(BuildContext context) {
    const TextInputType numberType = TextInputType.numberWithOptions(decimal: true);
    return AlertDialog(
      title: const Text('Edit Pengukuran'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextFormField(
              controller: _kwhController,
              decoration: const InputDecoration(labelText: 'kWh'),
              keyboardType: numberType,
            ),
            TextFormField(
              controller: _teganganController,
              decoration: const InputDecoration(labelText: 'Tegangan (V)'),
              keyboardType: numberType,
            ),
            TextFormField(
              controller: _arusController,
              decoration: const InputDecoration(labelText: 'Arus (A)'),
              keyboardType: numberType,
            ),
            TextFormField(
              controller: _perangkatController,
              decoration: const InputDecoration(labelText: 'Perangkat'),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _status,
              decoration: const InputDecoration(labelText: 'Status'),
              items: const <DropdownMenuItem<String>>[
                DropdownMenuItem<String>(value: 'normal', child: Text('Normal')),
                DropdownMenuItem<String>(value: 'warning', child: Text('Peringatan')),
                DropdownMenuItem<String>(value: 'error', child: Text('Error')),
              ],
              onChanged: (String? value) {
                if (value != null) setState(() => _status = value);
              },
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        TextButton(
          onPressed: () {
            final Measurement updated = widget.measurement.copyWith(
              kwh: _parse(_kwhController.text) ?? widget.measurement.kwh,
              tegangan: _parse(_teganganController.text) ?? widget.measurement.tegangan,
              arus: _parse(_arusController.text) ?? widget.measurement.arus,
              perangkat: _perangkatController.text.trim().isEmpty
                  ? widget.measurement.perangkat
                  : _perangkatController.text.trim(),
              status: _status,
            );
            Navigator.pop(context);
            widget.onSave(updated);
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
