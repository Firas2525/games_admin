import 'package:games_admin/core/widgets/app_network_image.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/services/service_locator.dart';

class AdminReceivingField {
  final TextEditingController labelCtrl;
  final TextEditingController valueCtrl;

  AdminReceivingField({String label = '', String value = ''})
      : labelCtrl = TextEditingController(text: label),
        valueCtrl = TextEditingController(text: value);

  void dispose() {
    labelCtrl.dispose();
    valueCtrl.dispose();
  }
}

class AdminSalaryServiceFormPage extends StatefulWidget {
  final dynamic service;

  const AdminSalaryServiceFormPage({super.key, this.service});

  @override
  State<AdminSalaryServiceFormPage> createState() =>
      _AdminSalaryServiceFormPageState();
}

class _AdminSalaryServiceFormPageState
    extends State<AdminSalaryServiceFormPage> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameCtrl;
  late TextEditingController _descCtrl;
  late TextEditingController _adminReceiverIdCtrl;
  late TextEditingController _minCtrl;
  late TextEditingController _maxCtrl;
  late TextEditingController _unitNameCtrl;
  late TextEditingController _feePercentageCtrl;
  late TextEditingController _coinsPerUnitCtrl;
  late TextEditingController _dollarsPerUnitCtrl;
  final TextEditingController _newFieldCtrl = TextEditingController();
  final TextEditingController _testQtyCtrl = TextEditingController(
    text: '10000',
  );

  final List<AdminReceivingField> _adminReceivingFields = [];

  double _exchangeRateUsdToSyp = 15000.0;
  bool _isEdit = false;
  bool _isActive = true;
  String _withdrawalType = 'coins'; // 'coins' or 'dollars'
  bool _isSaving = false;
  bool _isUploadingImage = false;

  Uint8List? _pickedImageBytes;
  String? _existingImageUrl;
  List<String> _requiredFields = [];

  @override
  void initState() {
    super.initState();
    _loadExchangeRate();
    _isEdit = widget.service != null;
    final s = widget.service;

    _nameCtrl = TextEditingController(text: _isEdit ? (s['name'] ?? '') : '');
    _descCtrl = TextEditingController(
      text: _isEdit ? (s['description'] ?? '') : '',
    );
    _adminReceiverIdCtrl = TextEditingController(
      text: _isEdit ? (s['adminReceiverId'] ?? '') : '',
    );
    _minCtrl = TextEditingController(
      text: _isEdit ? (s['minQuantity']?.toString() ?? '1') : '1',
    );
    _maxCtrl = TextEditingController(
      text: _isEdit ? (s['maxQuantity']?.toString() ?? '10000') : '10000',
    );
    _withdrawalType = 'coins';
    _unitNameCtrl = TextEditingController(
      text: _isEdit ? (s['unitName'] ?? 'كوينز') : 'كوينز',
    );
    _feePercentageCtrl = TextEditingController(
      text: _isEdit ? (s['feePercentage']?.toString() ?? '0') : '0',
    );
    _coinsPerUnitCtrl = TextEditingController(
      text: _isEdit ? (s['coinsPerUnit']?.toString() ?? '1000') : '1000',
    );
    _dollarsPerUnitCtrl = TextEditingController(
      text: _isEdit ? (s['dollarsPerUnit']?.toString() ?? '1.0') : '1.0',
    );
    _isActive = _isEdit ? (s['isActive'] ?? true) : true;
    _existingImageUrl = _isEdit ? (s['imageUrl'] as String?) : null;

    if (_isEdit && s['requiredFields'] is List) {
      _requiredFields = List<String>.from(s['requiredFields']);
    } else {
      _requiredFields = ['معرف الحساب / الآيدي'];
    }

    if (_isEdit && s != null) {
      if (s['adminFields'] is List && (s['adminFields'] as List).isNotEmpty) {
        for (final f in (s['adminFields'] as List)) {
          if (f is Map) {
            _adminReceivingFields.add(AdminReceivingField(
              label: (f['label'] ?? '').toString(),
              value: (f['value'] ?? '').toString(),
            ));
          }
        }
      } else if (s['adminReceiverId'] != null &&
          s['adminReceiverId'].toString().trim().isNotEmpty) {
        _adminReceivingFields.add(AdminReceivingField(
          label: 'ID حساب الآدمن للاستلام',
          value: s['adminReceiverId'].toString().trim(),
        ));
      }
    }
    if (_adminReceivingFields.isEmpty) {
      _adminReceivingFields.add(AdminReceivingField(
        label: 'ID حساب الآدمن للاستلام',
        value: '',
      ));
    }
  }

  Future<void> _loadExchangeRate() async {
    try {
      final dio = sl<ApiClient>().dio;
      final res = await dio.get('/settings');
      if (res.data != null && res.data['data'] != null) {
        final buyRate = (res.data['data']['exchangeRateUsdToSypBuy'] as num?)
            ?.toDouble();
        final baseRate = (res.data['data']['exchangeRateUsdToSyp'] as num?)
            ?.toDouble();
        final rate = buyRate ?? baseRate;
        if (rate != null && rate > 0 && mounted) {
          setState(() {
            _exchangeRateUsdToSyp = rate;
          });
        }
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _adminReceiverIdCtrl.dispose();
    for (final f in _adminReceivingFields) {
      f.dispose();
    }
    _minCtrl.dispose();
    _maxCtrl.dispose();
    _unitNameCtrl.dispose();
    _feePercentageCtrl.dispose();
    _coinsPerUnitCtrl.dispose();
    _dollarsPerUnitCtrl.dispose();
    _newFieldCtrl.dispose();
    _testQtyCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImageFromGallery() async {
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
      setState(() {
        _pickedImageBytes = bytes;
      });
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
        if (url != null && url.isNotEmpty) {
          return url;
        }
      }
    } catch (e) {
      debugPrint('Cloudinary/Backend upload error: $e');
    }
    // Fallback: If upload endpoint fails, use base64 data URI directly
    return 'data:image/jpeg;base64,${base64Encode(bytes)}';
  }

  double? _parseNum(String? raw) {
    if (raw == null) return null;
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    const persian = '۰۱۲۳۴۵۶۷۸۹';
    var normalized = raw.trim().replaceAll('٫', '.').replaceAll('،', '.').replaceAll(',', '');
    for (int i = 0; i < 10; i++) {
      normalized = normalized.replaceAll(arabic[i], '$i').replaceAll(persian[i], '$i');
    }
    return double.tryParse(normalized);
  }

  Future<void> _submitForm() async {
    if (_formKey.currentState?.validate() != true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى مراجعة الحقول المطلوبة المحددة باللون الأحمر بالأعلى'),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (!_isEdit &&
        _pickedImageBytes == null &&
        (_existingImageUrl == null || _existingImageUrl!.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى اختيار صورة للتطبيق من الاستديو'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    String finalImageUrl = _existingImageUrl ?? '';

    // Upload new image if chosen
    if (_pickedImageBytes != null) {
      setState(() => _isUploadingImage = true);
      final uploaded = await _uploadImage(_pickedImageBytes!);
      if (uploaded != null && uploaded.isNotEmpty) {
        finalImageUrl = uploaded;
      }
      if (mounted) setState(() => _isUploadingImage = false);
    }

    final minQ = _parseNum(_minCtrl.text) ?? 1.0;
    final maxQ = _parseNum(_maxCtrl.text) ?? 10000.0;
    final coinsUnit = _parseNum(_coinsPerUnitCtrl.text) ?? 1000.0;
    final dollarsUnit = _parseNum(_dollarsPerUnitCtrl.text) ?? 1.0;
    final feePercentage = _parseNum(_feePercentageCtrl.text) ?? 0.0;
    final unitName = _unitNameCtrl.text.trim().isNotEmpty
        ? _unitNameCtrl.text.trim()
        : 'كوينز';

    final validAdminFields = _adminReceivingFields
        .where((f) => f.valueCtrl.text.trim().isNotEmpty)
        .map((f) => {
              'label': f.labelCtrl.text.trim().isNotEmpty
                  ? f.labelCtrl.text.trim()
                  : 'بيانات الاستلام',
              'value': f.valueCtrl.text.trim(),
            })
        .toList();

    final primaryReceiverId =
        validAdminFields.isNotEmpty ? validAdminFields.first['value']! : '';

    final body = {
      'name': _nameCtrl.text.trim(),
      'description': _descCtrl.text.trim(),
      'imageUrl': finalImageUrl,
      'adminReceiverId': primaryReceiverId,
      'adminFields': validAdminFields,
      'withdrawalType': 'coins',
      'coinsPerUnit': coinsUnit,
      'dollarsPerUnit': dollarsUnit,
      'unitName': unitName,
      'feePercentage': feePercentage,
      'minQuantity': minQ,
      'maxQuantity': maxQ,
      'requiredFields': _requiredFields,
      'isActive': _isActive,
    };

    try {
      final dio = sl<ApiClient>().dio;
      if (_isEdit) {
        final serviceId = widget.service['_id'] ?? widget.service['id'];
        await dio.put(
          '/salary-withdrawals/admin/services/$serviceId',
          data: body,
        );
      } else {
        await dio.post('/salary-withdrawals/admin/services', data: body);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isEdit
                  ? 'تم تحديث تطبيق السحب بنجاح'
                  : 'تم إضافة تطبيق السحب بنجاح ✅',
            ),
            backgroundColor: const Color(0xFF10B981),
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('حدث خطأ أثناء الحفظ: $e'),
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
        backgroundColor: const Color(0xFF0B1322),
        appBar: AppBar(
          backgroundColor: const Color(0xFF0F172A),
          elevation: 2,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_forward_ios_rounded,
              color: Colors.white,
              size: 20,
            ),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(
            _isEdit ? 'تعديل تطبيق سحب' : 'إضافة تطبيق سحب',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 17,
              color: Colors.white,
            ),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Image Upload Box (from Gallery)
                _buildImagePickerBox(),
                const SizedBox(height: 18),

                // 2. Name
                TextFormField(
                  controller: _nameCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: _inputDecoration(
                    'اسم تطبيق السحب *',
                    'مثال: ببجي موبايل، فودافون كاش، سيرياتيل كاش، تيك توك...',
                    icon: Icons.apps_rounded,
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'يرجى كتابة اسم التطبيق أو الخدمة';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),

                // 3. Description
                TextFormField(
                  controller: _descCtrl,
                  maxLines: 2,
                  style: const TextStyle(color: Colors.white),
                  decoration: _inputDecoration(
                    'وصف مختصر أو شروط السحب',
                    'اكتب أي تعليمات تظهر للمستخدم (مثال: يتم تنفيذ السحب خلال ساعتين، تأكد من صحة الآيدي...)',
                    icon: Icons.notes_rounded,
                  ),
                ),
                const SizedBox(height: 14),

                // 3.1 Admin Receiving Accounts & Dynamic Methods (بيانات وحسابات الاستلام للأدمن)
                _buildAdminReceivingAccountsSection(),
                const SizedBox(height: 16),

                // 3.2 Currency & Conversion Section (تفعيل الكوينزات أو الدولار)
                _buildWithdrawalTypeSection(),
                const SizedBox(height: 16),

                // 4. Quantities
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _minCtrl,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(color: Colors.white),
                        decoration: _inputDecoration('أقل كمية *', '1'),
                        validator: (val) {
                          final numVal = _parseNum(val);
                          if (numVal == null || numVal <= 0)
                            return 'أدخل رقماً صحيحاً';
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _maxCtrl,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(color: Colors.white),
                        decoration: _inputDecoration('أكبر كمية *', '10000'),
                        validator: (val) {
                          final numVal = _parseNum(val);
                          if (numVal == null || numVal <= 0)
                            return 'أدخل رقماً صحيحاً';
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // 5. Dynamic Required Fields Builder
                _buildRequiredFieldsSection(),
                const SizedBox(height: 20),

                // 6. Active Toggle
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF131F35),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 4,
                    ),
                    title: const Text(
                      'تفعيل التطبيق',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: const Text(
                      'يظهر مباشرة للمستخدمين في قسم سحب الرواتب',
                      style: TextStyle(color: Colors.white60, fontSize: 12),
                    ),
                    value: _isActive,
                    activeThumbColor: const Color(0xFF10B981),
                    onChanged: (val) => setState(() => _isActive = val),
                  ),
                ),
                const SizedBox(height: 24),

                // 7. Submit Button
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0284C7),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 3,
                  ),
                  onPressed: _isSaving ? null : _submitForm,
                  child: _isSaving
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              _isUploadingImage
                                  ? 'جاري رفع الصورة...'
                                  : 'جاري الحفظ...',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                          ],
                        )
                      : Text(
                          _isEdit
                              ? 'حفظ التعديلات ✅'
                              : 'نشر تطبيق السحب الآن 🚀',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                ),
                const SizedBox(height: 30),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildImagePickerBox() {
    final hasPicked = _pickedImageBytes != null;
    final hasExisting =
        _existingImageUrl != null && _existingImageUrl!.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF131F35),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: (hasPicked || hasExisting)
              ? const Color(0xFF10B981).withValues(alpha: 0.5)
              : const Color(0xFF0284C7).withValues(alpha: 0.3),
          width: 1.5,
        ),
      ),
      child: Column(
        children: [
          if (hasPicked) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.memory(
                _pickedImageBytes!,
                width: 90,
                height: 90,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF38BDF8),
                    side: const BorderSide(color: Color(0xFF38BDF8)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: _pickImageFromGallery,
                  icon: const Icon(Icons.sync_rounded, size: 16),
                  label: const Text('تغيير الصورة'),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.redAccent,
                  ),
                  onPressed: () {
                    setState(() {
                      _pickedImageBytes = null;
                    });
                  },
                  icon: const Icon(Icons.delete_outline, size: 16),
                  label: const Text('حذف'),
                ),
              ],
            ),
          ] else if (hasExisting) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: AppNetworkImage(
                _existingImageUrl!,
                width: 90,
                height: 90,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => const Icon(
                  Icons.broken_image_rounded,
                  size: 40,
                  color: Colors.orange,
                ),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF38BDF8),
                side: const BorderSide(color: Color(0xFF38BDF8)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: _pickImageFromGallery,
              icon: const Icon(Icons.photo_library_rounded, size: 16),
              label: const Text('تغيير الصورة من الاستديو'),
            ),
          ] else ...[
            InkWell(
              onTap: _pickImageFromGallery,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 20,
                  horizontal: 16,
                ),
                child: Column(
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: const Color(0xFF0284C7).withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFF0284C7).withValues(alpha: 0.4),
                        ),
                      ),
                      child: const Icon(
                        Icons.add_photo_alternate_rounded,
                        color: Color(0xFF38BDF8),
                        size: 32,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'رفع صورة التطبيق من الاستديو 🖼️',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'اضغط هنا لاختيار صورة اللعبة أو التطبيق من الهاتف',
                      style: TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildWithdrawalTypeSection() {
    final uName = _unitNameCtrl.text.trim().isNotEmpty
        ? _unitNameCtrl.text.trim()
        : 'وحدة';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF131F35),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF0284C7).withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.currency_exchange_rounded,
                color: Color(0xFF38BDF8),
                size: 18,
              ),
              SizedBox(width: 8),
              Text(
                'معادلة التحويل وعمولة السحب *',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'جميع الخدمات تعتمد على نظام الوحدات (نقاط / كوينزات). إذا كان التطبيق يتعامل بالدولار المباشر، اكتب اسم الوحدة "دولار" واجعل كل 1 دولار = 1 دولار.',
            style: TextStyle(color: Colors.white60, fontSize: 11, height: 1.4),
          ),
          const SizedBox(height: 14),

          // Custom Unit Name Input
          TextFormField(
            controller: _unitNameCtrl,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
            decoration: _inputDecoration(
              'اسم الوحدة * (يكتب يدوياً)',
              'مثال: كوينزات، توكنز، نقاط، ماسات، دولار...',
              icon: Icons.label_important_rounded,
            ),
            validator: (val) {
              if (val == null || val.trim().isEmpty) {
                return 'يرجى تحديد اسم الوحدة (مثل: كوينزات، نقاط، دولار...)';
              }
              return null;
            },
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 14),

          Text(
            'معادلة التحويل (كل كمية من $uName كم تساوي بالدولار):',
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: TextFormField(
                  controller: _coinsPerUnitCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: const TextStyle(color: Colors.white),
                  decoration: _inputDecoration('كمية $uName', 'مثال: 1000'),
                  validator: (val) {
                    final v = _parseNum(val);
                    if (v == null || v <= 0) return 'أدخل كمية صحيحة';
                    return null;
                  },
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  '=',
                  style: TextStyle(
                    color: Color(0xFF38BDF8),
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: TextFormField(
                  controller: _dollarsPerUnitCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: const TextStyle(color: Colors.white),
                  decoration: _inputDecoration(
                    'المقابل بالدولار (\$)',
                    'مثال: 1.0',
                  ),
                  validator: (val) {
                    final v = _parseNum(val);
                    if (v == null || v <= 0) return 'أدخل قيمة صالحة';
                    return null;
                  },
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Commission / Fee percentage
          TextFormField(
            controller: _feePercentageCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
            decoration: _inputDecoration(
              'نسبة عمولة السحب (%) - تخصم من التحويل وتضاف لأرباح المنصة',
              'مثال: 5 (أي خصم 5% عمولة، اكتب 0 إذا كانت بدون عمولة)',
              icon: Icons.percent_rounded,
            ),
            validator: (val) {
              if (val != null && val.trim().isNotEmpty) {
                final v = _parseNum(val);
                if (v == null || v < 0 || v > 100)
                  return 'النسبة يجب أن تكون بين 0 و 100';
              }
              return null;
            },
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 14),

          // Live Simulator & Tester Box
          Builder(
            builder: (_) {
              final cUnit =
                  double.tryParse(_coinsPerUnitCtrl.text.trim()) ?? 1000.0;
              final dUnit =
                  double.tryParse(_dollarsPerUnitCtrl.text.trim()) ?? 1.0;
              final fee =
                  double.tryParse(_feePercentageCtrl.text.trim()) ?? 0.0;

              final testQty = double.tryParse(_testQtyCtrl.text.trim()) ?? 0.0;
              final validCUnit = cUnit > 0 ? cUnit : 1.0;
              final validDUnit = dUnit > 0 ? dUnit : 1.0;
              final testGross = (testQty / validCUnit) * validDUnit;
              final testFee = (testGross * fee) / 100.0;
              final testNet = (testGross - testFee).clamp(0.0, double.infinity);
              final testNetSyp = (testNet * _exchangeRateUsdToSyp).round();

              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF0B1322),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF38BDF8).withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.science_rounded,
                          color: Color(0xFF38BDF8),
                          size: 17,
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          'أداة اختبار ومحاكاة الحسابات للمدير',
                          style: TextStyle(
                            color: Color(0xFF38BDF8),
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFF38BDF8,
                            ).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '1\$ = ${_exchangeRateUsdToSyp.toStringAsFixed(0)} ل.س',
                            style: const TextStyle(
                              color: Color(0xFF38BDF8),
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'المعادلة المعتمدة: كل ${_coinsPerUnitCtrl.text.trim().isNotEmpty ? _coinsPerUnitCtrl.text.trim() : "1000"} $uName = \$${_dollarsPerUnitCtrl.text.trim().isNotEmpty ? _dollarsPerUnitCtrl.text.trim() : "1.0"} | عمولة: $fee%',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Test input
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _testQtyCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                            decoration: InputDecoration(
                              labelText: 'كمية تجريبية للاختبار',
                              labelStyle: const TextStyle(
                                color: Colors.white60,
                                fontSize: 11,
                              ),
                              suffixText: uName,
                              suffixStyle: const TextStyle(
                                color: Color(0xFF38BDF8),
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                              ),
                              isDense: true,
                              filled: true,
                              fillColor: const Color(0xFF131F35),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.15),
                                ),
                              ),
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Simulation Results
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF131F35),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'القيمة الإجمالية قبل الخصم:',
                                style: TextStyle(
                                  color: Colors.white60,
                                  fontSize: 11,
                                ),
                              ),
                              Text(
                                '\$${testGross.toStringAsFixed(2)} USD',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'أرباح المنصة المخصومة ($fee%):',
                                style: const TextStyle(
                                  color: Color(0xFFF59E0B),
                                  fontSize: 11,
                                ),
                              ),
                              Text(
                                '-\$${testFee.toStringAsFixed(2)} USD',
                                style: const TextStyle(
                                  color: Color(0xFFF59E0B),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const Divider(color: Colors.white12, height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'صافي رصيد المستخدم بالدولار:',
                                style: TextStyle(
                                  color: Color(0xFF34D399),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                '\$${testNet.toStringAsFixed(2)} USD',
                                style: const TextStyle(
                                  color: Color(0xFF34D399),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'المقابل للمستخدم السوري (ل.س):',
                                style: TextStyle(
                                  color: Color(0xFF38BDF8),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '${testNetSyp.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')} ل.س',
                                style: const TextStyle(
                                  color: Color(0xFF38BDF8),
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildAdminReceivingAccountsSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF131F35),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF0284C7).withValues(alpha: 0.35),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF0284C7).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_rounded,
                  color: Color(0xFF38BDF8),
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'بيانات وحسابات الاستلام الخاصة بك (للأدمن) *',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'أضف الحسابات أو العناوين التي سيحول الزبون الرصيد إليها (USDT, ايباي, رابط, ID...)',
                      style: TextStyle(color: Colors.white54, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Dynamic fields list
          ...List.generate(_adminReceivingFields.length, (index) {
            final field = _adminReceivingFields[index];
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF0B1424),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0284C7).withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'حساب استلام #${index + 1}',
                              style: const TextStyle(
                                color: Color(0xFF38BDF8),
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_adminReceivingFields.length > 1)
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            color: Colors.redAccent,
                            size: 20,
                          ),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          tooltip: 'حذف هذا الحساب',
                          onPressed: () {
                            setState(() {
                              final removed = _adminReceivingFields.removeAt(index);
                              removed.dispose();
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: field.labelCtrl,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: _inputDecoration(
                      'اسم أو عنوان الحقل (يظهر للزبون)',
                      'مثال: USDT (BEP-20)، حساب eBay، رابط التحويل، معرف الحساب...',
                      icon: Icons.title_rounded,
                    ),
                    validator: (val) {
                      if (field.valueCtrl.text.trim().isNotEmpty &&
                          (val == null || val.trim().isEmpty)) {
                        return 'يرجى كتابة عنوان لطريقة الاستلام';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: field.valueCtrl,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                    decoration: _inputDecoration(
                      'الآيدي / الرابط / العنوان / الحساب',
                      'مثال: 0x71C... أو https://... أو اسم الحساب أو 987654321',
                      icon: Icons.copy_rounded,
                    ),
                    validator: (val) {
                      if (!_isEdit && index == 0 && (val == null || val.trim().isEmpty)) {
                        return 'يرجى إدخال عنوان أو رقم الحساب للاستلام';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            );
          }),

          const SizedBox(height: 4),

          // Quick Preset Suggestions
          const Text(
            'نماذج جاهزة للاختيار السريع:',
            style: TextStyle(color: Colors.white38, fontSize: 11),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _buildQuickPresetChip('USDT (BEP-20)'),
              _buildQuickPresetChip('USDT (TRC-20)'),
              _buildQuickPresetChip('حساب eBay للاستلام'),
              _buildQuickPresetChip('رابط التحويل المباشر'),
              _buildQuickPresetChip('ID حساب الأدمن للاستلام'),
              _buildQuickPresetChip('ايميل PayPal'),
            ],
          ),

          const SizedBox(height: 12),

          // Add field button
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF38BDF8),
                side: const BorderSide(color: Color(0xFF38BDF8)),
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
              label: const Text(
                '+ إضافة طريقة أو حساب استلام إضافي',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12.5,
                ),
              ),
              onPressed: () {
                setState(() {
                  _adminReceivingFields.add(AdminReceivingField(
                    label: '',
                    value: '',
                  ));
                });
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickPresetChip(String label) {
    return InkWell(
      onTap: () {
        setState(() {
          final lastField =
              _adminReceivingFields.isNotEmpty ? _adminReceivingFields.last : null;
          if (lastField != null && lastField.labelCtrl.text.trim().isEmpty) {
            lastField.labelCtrl.text = label;
          } else {
            _adminReceivingFields.add(AdminReceivingField(label: label, value: ''));
          }
        });
      },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: const Color(0xFF38BDF8).withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.flash_on_rounded, size: 12, color: Color(0xFF38BDF8)),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRequiredFieldsSection() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF131F35),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.playlist_add_check_rounded,
                color: Color(0xFF38BDF8),
                size: 20,
              ),
              SizedBox(width: 8),
              Text(
                'البيانات المطلوبة من المستخدم لتنفيذ السحب:',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Active Fields Chips
          if (_requiredFields.isEmpty)
            const Text(
              'لم تقم بإضافة أي حقول مطلوبة بعد (يُنصح بإضافة حقل الآيدي أو الحساب)',
              style: TextStyle(color: Colors.orange, fontSize: 12),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _requiredFields.map((f) {
                return Chip(
                  backgroundColor: const Color(0xFF0F172A),
                  side: BorderSide(
                    color: const Color(0xFF0284C7).withValues(alpha: 0.4),
                  ),
                  label: Text(
                    f,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                  deleteIcon: const Icon(
                    Icons.close,
                    size: 16,
                    color: Colors.redAccent,
                  ),
                  onDeleted: () {
                    setState(() {
                      _requiredFields.remove(f);
                    });
                  },
                );
              }).toList(),
            ),

          const SizedBox(height: 12),
          const Divider(color: Colors.white12),
          const SizedBox(height: 8),

          // Input for custom field
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _newFieldCtrl,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: _inputDecoration(
                    'اسم حقل مخصص',
                    'مثال: رقم الحساب، معرف اللعبة...',
                  ),
                  onSubmitted: (_) => _addNewField(),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0284C7),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: _addNewField,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('إضافة'),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Quick Presets
          const Text(
            'اختصارات سريعة:',
            style: TextStyle(color: Colors.white38, fontSize: 11),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _presetChip('معرف الحساب / الآيدي'),
              _presetChip('الاسم الكامل'),
              _presetChip('رقم الواتساب'),
              _presetChip('الاسم داخل التطبيق'),
              _presetChip('رقم المحفظة / الحساب البنكي'),
            ],
          ),
        ],
      ),
    );
  }

  void _addNewField() {
    final text = _newFieldCtrl.text.trim();
    if (text.isNotEmpty && !_requiredFields.contains(text)) {
      setState(() {
        _requiredFields.add(text);
        _newFieldCtrl.clear();
      });
    }
  }

  Widget _presetChip(String label) {
    final already = _requiredFields.contains(label);
    return ActionChip(
      backgroundColor: already
          ? const Color(0xFF0284C7).withValues(alpha: 0.3)
          : const Color(0xFF0F172A),
      side: BorderSide(
        color: already ? const Color(0xFF38BDF8) : Colors.white12,
      ),
      label: Text(
        '+ $label',
        style: TextStyle(
          color: already ? const Color(0xFF38BDF8) : Colors.white70,
          fontSize: 11,
        ),
      ),
      onPressed: already
          ? null
          : () {
              setState(() {
                _requiredFields.add(label);
              });
            },
    );
  }

  InputDecoration _inputDecoration(
    String label,
    String hint, {
    IconData? icon,
  }) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Colors.white70, fontSize: 13),
      hintText: hint,
      hintStyle: const TextStyle(color: Colors.white24, fontSize: 12),
      prefixIcon: icon != null
          ? Icon(icon, color: const Color(0xFF38BDF8), size: 18)
          : null,
      filled: true,
      fillColor: const Color(0xFF0F172A),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF38BDF8)),
      ),
    );
  }
}
