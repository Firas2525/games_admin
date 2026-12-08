import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:games_admin/core/widgets/app_network_image.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/services/service_locator.dart';

class AdminSalaryExternalMethodFormPage extends StatefulWidget {
  final dynamic method;

  const AdminSalaryExternalMethodFormPage({super.key, this.method});

  @override
  State<AdminSalaryExternalMethodFormPage> createState() =>
      _AdminSalaryExternalMethodFormPageState();
}

class _AdminSalaryExternalMethodFormPageState
    extends State<AdminSalaryExternalMethodFormPage> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameCtrl;
  late TextEditingController _descCtrl;
  late TextEditingController _sortOrderCtrl;
  final TextEditingController _newFieldCtrl = TextEditingController();

  bool _isEdit = false;
  bool _isActive = true;
  bool _isSaving = false;
  bool _isUploadingImage = false;

  Uint8List? _pickedImageBytes;
  String? _existingImageUrl;
  List<String> _requiredFields = [];

  static const _kBg = Color(0xFF080C16);
  static const _kBar = Color(0xFF07111F);
  static const _kCard = Color(0xFF0F172A);
  static const _kInner = Color(0xFF131D31);
  static const _kAccent = Color(0xFF38BDF8);
  static const _kBlue = Color(0xFF0284C7);
  static const _kPurple = Color(0xFF8B5CF6);
  static const _kGreen = Color(0xFF10B981);

  static const _quickFieldSuggestions = [
    'الاسم الثلاثي',
    'رقم الهاتف',
    'المحافظة / المدينة',
    'عنوان المحفظة (USDT TRC20)',
    'رقم حساب شام كاش',
    'رقم الحساب / الآيبان',
  ];

  @override
  void initState() {
    super.initState();
    _isEdit = widget.method != null;
    final m = widget.method;

    _nameCtrl = TextEditingController(text: _isEdit ? (m['name'] ?? '') : '');
    _descCtrl = TextEditingController(
      text: _isEdit ? (m['description'] ?? '') : '',
    );
    _sortOrderCtrl = TextEditingController(
      text: _isEdit ? (m['sortOrder']?.toString() ?? '0') : '0',
    );
    _isActive = _isEdit ? (m['isActive'] ?? true) : true;
    _existingImageUrl = _isEdit ? (m['imageUrl'] as String?) : null;

    if (_isEdit && m['requiredFields'] is List) {
      _requiredFields = List<String>.from(
        (m['requiredFields'] as List).map((e) => e.toString()),
      );
    } else {
      _requiredFields = ['الاسم الثلاثي', 'رقم الهاتف'];
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _sortOrderCtrl.dispose();
    _newFieldCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final picker = ImagePicker();
      final XFile? file = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (mounted) {
        setState(() => _pickedImageBytes = bytes);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تعذر اختيار الصورة: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<String?> _uploadImage(Uint8List bytes) async {
    try {
      final base64String = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      final dio = sl<ApiClient>().dio;
      final uploadRes = await dio.post(
        '/banners/upload',
        data: {'file': base64String, 'uploadPreset': 'ml_default'},
      );
      if (uploadRes.data != null && uploadRes.data['data'] != null) {
        final url = uploadRes.data['data']['url'] as String?;
        if (url != null && url.isNotEmpty) return url;
      }
    } catch (_) {}
    return 'data:image/jpeg;base64,${base64Encode(bytes)}';
  }

  void _addRequiredField([String? preset]) {
    final text = (preset ?? _newFieldCtrl.text).trim();
    if (text.isEmpty) return;
    if (_requiredFields.contains(text)) {
      if (preset == null) _newFieldCtrl.clear();
      return;
    }
    setState(() {
      _requiredFields.add(text);
      if (preset == null) _newFieldCtrl.clear();
    });
  }

  Future<void> _submitForm() async {
    if (_formKey.currentState?.validate() != true) {
      return;
    }

    if (_requiredFields.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى إضافة حقل واحد على الأقل لاستلام بيانات المستخدم'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    String finalImageUrl = _existingImageUrl ?? '';
    if (_pickedImageBytes != null) {
      setState(() => _isUploadingImage = true);
      final uploaded = await _uploadImage(_pickedImageBytes!);
      if (uploaded != null && uploaded.isNotEmpty) {
        finalImageUrl = uploaded;
      }
      if (mounted) setState(() => _isUploadingImage = false);
    }

    final body = {
      'name': _nameCtrl.text.trim(),
      'description': _descCtrl.text.trim(),
      'imageUrl': finalImageUrl,
      'requiredFields': _requiredFields,
      'isActive': _isActive,
      'sortOrder': int.tryParse(_sortOrderCtrl.text.trim()) ?? 0,
    };

    try {
      final dio = sl<ApiClient>().dio;
      if (_isEdit) {
        await dio.put(
          '/salary-withdrawals/admin/external-methods/${widget.method['_id']}',
          data: body,
        );
      } else {
        await dio.post(
          '/salary-withdrawals/admin/external-methods',
          data: body,
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isEdit
                  ? 'تم تحديث طريقة السحب الخارجي بنجاح'
                  : 'تمت إضافة طريقة السحب الخارجي بنجاح',
            ),
            backgroundColor: _kGreen,
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('فشل الحفظ: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _kBg,
        appBar: AppBar(
          backgroundColor: _kBar,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: Text(
            _isEdit ? 'تعديل طريقة سحب خارجي' : 'إضافة طريقة سحب خارجي',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_forward_ios_rounded,
              color: Colors.white,
              size: 20,
            ),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 32),
            children: [
              // Info banner
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _kPurple.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _kPurple.withValues(alpha: 0.35)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.outbox_rounded, color: _kPurple, size: 22),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'تظهر هذه الطريقة للمستخدم عندما يختار "السحب خارج التطبيق". عند قبول الإدارة للطلب يتم تأكيده كسحب خارجي ولا يُضاف أي مبلغ لرصيد التطبيق.',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 11.5,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Image & Name Card
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _kCard,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'البيانات الأساسية والشعار',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        InkWell(
                          onTap: _pickImage,
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(
                              color: _kInner,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: _kPurple.withValues(alpha: 0.4),
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(13),
                              child: _pickedImageBytes != null
                                  ? Image.memory(
                                      _pickedImageBytes!,
                                      fit: BoxFit.cover,
                                    )
                                  : (_existingImageUrl != null &&
                                          _existingImageUrl!.isNotEmpty)
                                      ? AppNetworkImage(
                                          _existingImageUrl!,
                                          fit: BoxFit.cover,
                                        )
                                      : const Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              Icons.add_photo_alternate_rounded,
                                              color: _kPurple,
                                              size: 26,
                                            ),
                                            SizedBox(height: 3),
                                            Text(
                                              'شعار',
                                              style: TextStyle(
                                                color: Colors.white60,
                                                fontSize: 10,
                                              ),
                                            ),
                                          ],
                                        ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextFormField(
                                controller: _nameCtrl,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                ),
                                decoration: InputDecoration(
                                  labelText: 'اسم وسيلة السحب *',
                                  labelStyle: const TextStyle(
                                    color: Colors.white60,
                                    fontSize: 12.5,
                                  ),
                                  hintText: 'مثال: شام كاش / الهرم / USDT',
                                  hintStyle: const TextStyle(
                                    color: Colors.white24,
                                    fontSize: 12,
                                  ),
                                  filled: true,
                                  fillColor: _kInner,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                                validator: (v) => v == null || v.trim().isEmpty
                                    ? 'اسم الوسيلة مطلوب'
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _descCtrl,
                      maxLines: 2,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      decoration: InputDecoration(
                        labelText: 'ملاحظات أو تعليمات للمستخدم (اختياري)',
                        labelStyle: const TextStyle(
                          color: Colors.white60,
                          fontSize: 12,
                        ),
                        hintText: 'مثال: يتم التحويل خلال ساعة من قبول الطلب...',
                        hintStyle: const TextStyle(
                          color: Colors.white24,
                          fontSize: 11.5,
                        ),
                        filled: true,
                        fillColor: _kInner,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _sortOrderCtrl,
                            keyboardType: TextInputType.number,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                            ),
                            decoration: InputDecoration(
                              labelText: 'ترتيب الظهور',
                              labelStyle: const TextStyle(
                                color: Colors.white60,
                                fontSize: 12,
                              ),
                              filled: true,
                              fillColor: _kInner,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _kInner,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Text(
                                'مفعّلة',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Switch(
                                value: _isActive,
                                activeThumbColor: Colors.white,
                                activeTrackColor: _kGreen,
                                onChanged: (val) =>
                                    setState(() => _isActive = val),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Required fields builder
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _kCard,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.list_alt_rounded, color: _kAccent, size: 18),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'الحقول التي سيملؤها المستخدم لاستلام المبلغ:',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _newFieldCtrl,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                            ),
                            onSubmitted: (_) => _addRequiredField(),
                            decoration: InputDecoration(
                              hintText: 'اكتب اسم حقل جديد (مثال: رقم الحساب)...',
                              hintStyle: const TextStyle(
                                color: Colors.white38,
                                fontSize: 12,
                              ),
                              filled: true,
                              fillColor: _kInner,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _kBlue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () => _addRequiredField(),
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text(
                            'إضافة',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'اقتراحات سريعة:',
                      style: TextStyle(color: Colors.white54, fontSize: 11),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final preset in _quickFieldSuggestions)
                          ActionChip(
                            backgroundColor: _kInner,
                            side: BorderSide(
                              color: _requiredFields.contains(preset)
                                  ? _kGreen.withValues(alpha: 0.6)
                                  : Colors.white12,
                            ),
                            label: Text(
                              '+ $preset',
                              style: TextStyle(
                                color: _requiredFields.contains(preset)
                                    ? _kGreen
                                    : Colors.white70,
                                fontSize: 11,
                              ),
                            ),
                            onPressed: () => _addRequiredField(preset),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_requiredFields.isEmpty)
                      const Text(
                        'لم يتم إضافة حقول بعد',
                        style: TextStyle(color: Colors.orangeAccent, fontSize: 12),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (int i = 0; i < _requiredFields.length; i++)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: _kBlue.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: _kAccent.withValues(alpha: 0.4),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _requiredFields[i],
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  InkWell(
                                    onTap: () => setState(
                                      () => _requiredFields.removeAt(i),
                                    ),
                                    child: const Icon(
                                      Icons.close_rounded,
                                      size: 16,
                                      color: Colors.redAccent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _kPurple,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _isSaving ? null : _submitForm,
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.save_rounded, size: 20),
                label: Text(
                  _isUploadingImage
                      ? 'جاري رفع الشعار...'
                      : _isSaving
                          ? 'جاري الحفظ...'
                          : (_isEdit
                              ? 'حفظ التعديلات'
                              : 'حفظ وإضافة طريقة السحب'),
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
