import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../domain/fixed.dart';
import '../domain/grader.dart';
import '../domain/lot.dart';
import 'scope.dart';
import 'widgets.dart';

/// Measure a sample and grade it: a new lot, or — given [regradeLotId] — a
/// re-grade of an existing lot after a dispute.
///
/// The result updates as each number is typed, so the farmer standing at the
/// table sees the same tests the grader does before anything is saved.
class GradeScreen extends StatefulWidget {
  const GradeScreen({this.regradeLotId, super.key});

  final String? regradeLotId;

  @override
  State<GradeScreen> createState() => _GradeScreenState();
}

class _GradeScreenState extends State<GradeScreen> {
  final _lotId = TextEditingController();
  final _farmer = TextEditingController();
  final _point = TextEditingController();
  final _weight = TextEditingController();
  final _sizes = TextEditingController();
  final _moisture = TextEditingController();
  final _units = TextEditingController();
  final _defective = TextEditingController();
  final _defectNote = TextEditingController();
  final _grader = TextEditingController();
  final _reason = TextEditingController();

  String? _standardId;
  Uint8List? _photo;
  String? _photoError;
  bool _saving = false;

  bool get _isRegrade => widget.regradeLotId != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_standardId != null) return;
    final register = StoreScope.read(context).register;
    final lot = _isRegrade ? register.lotById(widget.regradeLotId!) : null;
    final previous = lot?.current.standard.id;
    _standardId = register.standardById(previous ?? '') != null
        ? previous
        : (register.standards.isEmpty ? null : register.standards.first.id);
    if (lot != null) _grader.text = lot.current.grader;
  }

  @override
  void dispose() {
    for (final c in [
      _lotId, _farmer, _point, _weight, _sizes, _moisture, _units, //
      _defective, _defectNote, _grader, _reason,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _takePhoto() async {
    try {
      final file = await ImagePicker().pickImage(
        // A browser has no camera API here; it offers its own file picker.
        source: kIsWeb ? ImageSource.gallery : ImageSource.camera,
        maxWidth: 1280,
        imageQuality: 70,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      setState(() {
        _photo = bytes;
        _photoError = null;
      });
    } on Exception catch (e) {
      setState(() => _photoError = 'Could not take a photo: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final register = store.register;
    final standard = register.standardById(_standardId ?? '');
    final lot = _isRegrade ? register.lotById(widget.regradeLotId!) : null;

    final grams = parseScaled(_weight.text, 3);
    final sizes = parseScaledList(_sizes.text, 0);
    final moisture = parseScaledList(_moisture.text, 1);
    final units = _units.text.trim().isEmpty
        ? null
        : parseScaled(_units.text, 0);
    final defective = _defective.text.trim().isEmpty
        ? 0
        : parseScaled(_defective.text, 0);

    final weightError = _isRegrade || _weight.text.trim().isEmpty
        ? null
        : (grams == null || grams <= 0 ? 'Weight in kg, e.g. 412.5' : null);
    final idTaken = !_isRegrade && register.lotIdTaken(_lotId.text);
    final inputErrors =
        sizes == null ||
        moisture == null ||
        (_units.text.trim().isNotEmpty && units == null) ||
        defective == null;

    GradeResult? result;
    Sample? sample;
    if (standard != null && !inputErrors) {
      sample = Sample(
        sizesMm: sizes,
        moistureTenths: moisture,
        sampleUnits: units ?? sizes.length,
        defectiveUnits: defective,
        defectNote: _defectNote.text.trim(),
      );
      result = gradeSample(standard, sample);
    }
    final netGrams = lot?.netGrams ?? grams ?? 0;
    final price = (standard != null && result != null)
        ? priceBand(standard, result, netGrams)
        : null;

    final identityOk =
        _isRegrade ||
        (_lotId.text.trim().isNotEmpty &&
            !idTaken &&
            _farmer.text.trim().isNotEmpty &&
            grams != null &&
            grams > 0);
    final canSave =
        !_saving &&
        identityOk &&
        sample != null &&
        result != null &&
        result.outcome != Outcome.incomplete &&
        _grader.text.trim().isNotEmpty &&
        (!_isRegrade || _reason.text.trim().isNotEmpty);

    String? blocker;
    if (standard == null) {
      blocker = 'Choose a standard.';
    } else if (!identityOk) {
      blocker = idTaken
          ? 'Lot number ${_lotId.text.trim()} is already in the register.'
          : 'Enter the lot number, farmer and net weight.';
    } else if (inputErrors) {
      blocker = 'Fix the measurements marked in red.';
    } else if (result?.outcome == Outcome.incomplete) {
      blocker = 'Measure the sample before saving.';
    } else if (_grader.text.trim().isEmpty) {
      blocker = 'Enter the grader\'s name.';
    } else if (_isRegrade && _reason.text.trim().isEmpty) {
      blocker = 'Say why the lot is being re-graded.';
    }

    void changed(String _) => setState(() {});

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isRegrade ? 'Re-grade lot ${lot?.id ?? ''}' : 'Grade a lot',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_isRegrade && lot != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                '${lot.farmer} · ${formatScaled(lot.netGrams, 3)} kg · '
                'stands at ${lot.current.result.label}. The earlier grade '
                'stays in the register; this adds a new one on a fresh sample.',
              ),
            ),
          DropdownButtonFormField<String>(
            initialValue: _standardId,
            decoration: const InputDecoration(labelText: 'Standard'),
            items: [
              for (final s in register.standards)
                DropdownMenuItem(value: s.id, child: Text(s.commodity)),
            ],
            onChanged: (v) => setState(() => _standardId = v),
          ),
          if (standard != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Rules: ${standard.source}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          if (!_isRegrade) ...[
            const _Heading('Lot'),
            _field(
              _lotId,
              'Lot number (bag tag / receipt)',
              changed,
              error: idTaken ? 'Already in the register' : null,
            ),
            _field(_farmer, 'Farmer', changed),
            _field(_point, 'Collection point', changed),
            _field(
              _weight,
              'Net weight (kg)',
              changed,
              number: true,
              error: weightError,
            ),
          ],
          const _Heading('Sample'),
          if (standard?.testsSize ?? true)
            _field(
              _sizes,
              'Unit sizes in mm, one per unit (e.g. 52 48 55)',
              changed,
              error: sizes == null
                  ? 'Whole millimetres, separated by spaces'
                  : null,
              lines: 2,
            ),
          if (standard?.testsMoisture ?? true)
            _field(
              _moisture,
              'Moisture readings in % (e.g. 13.8 14.1)',
              changed,
              error: moisture == null
                  ? 'Percent with at most one decimal'
                  : null,
            ),
          _field(
            _units,
            'Units inspected for defects',
            changed,
            number: true,
            hint: 'Blank = number of sizes entered',
            error: _units.text.trim().isNotEmpty && units == null
                ? 'A whole number'
                : null,
          ),
          _field(
            _defective,
            'Defective units',
            changed,
            number: true,
            error: defective == null ? 'A whole number' : null,
          ),
          _field(
            _defectNote,
            'Defects seen (bruised, sprouted, insect…)',
            changed,
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: _takePhoto,
                icon: const Icon(Icons.photo_camera),
                label: Text(_photo == null ? 'Sample photo' : 'Retake photo'),
              ),
              const SizedBox(width: 12),
              if (_photo != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.memory(
                    _photo!,
                    height: 64,
                    width: 64,
                    fit: BoxFit.cover,
                  ),
                ),
              if (_photo != null)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Text(
                      'SHA-256 ${sha256Hex(_photo!).substring(0, 16)}…',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ),
            ],
          ),
          if (_photoError != null)
            Text(
              _photoError!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          const _Heading('Grader'),
          _field(_grader, 'Graded by', changed),
          if (_isRegrade) _field(_reason, 'Reason for re-grade', changed),
          const SizedBox(height: 8),
          if (result != null && standard != null)
            ResultCard(
              result: result,
              price: price,
              currency: standard.currency,
            ),
          const SizedBox(height: 12),
          if (blocker != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(blocker),
            ),
          FilledButton(
            onPressed: canSave ? () => _save(standard!.id, sample!) : null,
            child: Text(
              _isRegrade ? 'Save re-grade' : 'Save grade to register',
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Future<void> _save(String standardId, Sample sample) async {
    setState(() => _saving = true);
    final store = StoreScope.read(context);
    final saved = _isRegrade
        ? await store.regrade(
            lotId: widget.regradeLotId!,
            standardId: standardId,
            sample: sample,
            grader: _grader.text,
            reason: _reason.text,
            photo: _photo,
          )
        : await store.gradeNewLot(
            lotId: _lotId.text,
            farmer: _farmer.text,
            collectionPoint: _point.text,
            netGrams: parseScaled(_weight.text, 3)!,
            standardId: standardId,
            sample: sample,
            grader: _grader.text,
            photo: _photo,
          );
    if (!mounted) return;
    setState(() => _saving = false);
    if (saved == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Not saved: check the lot details.')),
      );
      return;
    }
    Navigator.of(context).pop();
  }

  Widget _field(
    TextEditingController c,
    String label,
    ValueChanged<String> onChanged, {
    bool number = false,
    String? error,
    String? hint,
    int lines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        onChanged: onChanged,
        minLines: lines,
        maxLines: lines,
        keyboardType: number || label.contains('mm') || label.contains('%')
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          errorText: error,
          helperText: hint,
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 8),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
}
