import 'package:games_admin/core/widgets/app_network_image.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/services/service_locator.dart';

class AdminDepositMethodFormPage extends StatefulWidget {
  final Map<String, dynamic>? existingMethod;

  const AdminDepositMethodFormPage({super.key, this.existingMethod});

  @override
  State<AdminDepositMethodFormPage> createState() =>
      _AdminDepositMethodFormPageState();
}

class _AdminDepositMethodFormPageState
    extends State<AdminDepositMethodFormPage> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _titleController;
  late TextEditingController _imageUrlController;
  late TextEditingController _accountController;
  late TextEditingController _addressController;
  late TextEditingController _feeController;
  late TextEditingController _minDepositController;
  late TextEditingController _maxDepositController;
  late TextEditingController _instructionsController;
  late TextEditingController _currencyUnitController;
  late TextEditingController _ratePerUsdController;
  final TextEditingController _newFieldCtrl = TextEditingController();

  List<Map<String, dynamic>> _customFields = [];
  bool _newFieldIsRequired = true;
  late String _receiptImageMode; // 'hidden', 'optional', 'required'
  late String _selectedCurrency;
  late String _selectedIcon;
  late bool _isEnabled;
  late bool _requiresVerification;
  bool _isSaving = false;
  bool _isUploadingImage = false;

  bool get isEdit => widget.existingMethod != null;

  final List<Map<String, dynamic>> _iconOptions = const [
    {
      'key': 'sham',
      'label': 'شام كاش',
      'icon': Icons.account_balance_rounded,
      'color': Color(0xFF0D9488),
    },
    {
      'key': 'syriatel',
      'label': 'سيريتل كاش',
      'icon': Icons.bolt_rounded,
      'color': Color(0xFFEF4444),
    },
    {
      'key': 'binance',
      'label': 'بينانس Pay',
      'icon': Icons.currency_bitcoin_rounded,
      'color': Color(0xFFF59E0B),
    },
    {
      'key': 'usdt',
      'label': 'USDT كريبتو',
      'icon': Icons.stream_rounded,
      'color': Color(0xFF10B981),
    },
    {
      'key': 'haram',
      'label': 'شركة الهرم',
      'icon': Icons.store_rounded,
      'color': Color(0xFF8B5CF6),
    },
    {
      'key': 'bank',
      'label': 'حساب بنكي',
      'icon': Icons.account_balance_rounded,
      'color': Color(0xFF3B82F6),
    },
    {
      'key': 'card',
      'label': 'بطاقة بنكية',
      'icon': Icons.credit_card_rounded,
      'color': Color(0xFF0284C7),
    },
  ];

  @override
  void initState() {
    super.initState();
    final m = widget.existingMethod;
    _titleController = TextEditingController(text: m?['title'] ?? '');
    _imageUrlController = TextEditingController(
      text: m?['imageUrl'] ?? m?['iconUrl'] ?? '',
    );
    _accountController = TextEditingController(text: m?['account'] ?? '');
    _addressController = TextEditingController(text: m?['address'] ?? '');
    _feeController = TextEditingController(text: (m?['fee'] ?? 0).toString());
    _minDepositController = TextEditingController(
      text: (m?['minDeposit'] ?? 1).toString(),
    );
    _maxDepositController = TextEditingController(
      text: (m?['maxDeposit'] ?? 100000).toString(),
    );
    _instructionsController = TextEditingController(
      text: m?['instructions'] ?? '',
    );
    _currencyUnitController = TextEditingController(
      text: m?['currencyUnit'] ?? '',
    );
    _ratePerUsdController = TextEditingController(
      text: (m?['ratePerUsd'] != null && (m?['ratePerUsd'] as num) > 0)
          ? m!['ratePerUsd'].toString()
          : '1310',
    );

    _selectedCurrency =
        m?['currencyType'] ??
        (m?['isCustomCurrency'] == true ? 'OTHER' : (m?['currency'] ?? 'USD'));
    _selectedIcon = m?['iconKey'] ?? 'card';
    _isEnabled = m?['isEnabled'] ?? true;
    _requiresVerification = m?['requiresVerification'] ?? false;

    final reqImg = m?['requiresReceiptImage'] == true;
    final allowImg = reqImg || m?['allowReceiptImage'] == true;
    if (m == null) {
      _receiptImageMode = 'hidden';
    } else if (reqImg) {
      _receiptImageMode = 'required';
    } else if (allowImg) {
      _receiptImageMode = 'optional';
    } else {
      _receiptImageMode = 'hidden';
    }

    if (m?['customFields'] is List && (m!['customFields'] as List).isNotEmpty) {
      _customFields = (m!['customFields'] as List)
          .map<Map<String, dynamic>>((e) {
            if (e is Map) {
              return <String, dynamic>{
                'name': e['name']?.toString().trim() ?? '',
                'required': e['required'] != false,
              };
            }
            return <String, dynamic>{
              'name': e.toString().trim(),
              'required': true,
            };
          })
          .where((e) => (e['name'] as String).isNotEmpty)
          .toList();
    } else if (m?['requiredFields'] is List &&
        (m!['requiredFields'] as List).isNotEmpty) {
      _customFields = (m!['requiredFields'] as List)
          .map<Map<String, dynamic>>(
            (e) => <String, dynamic>{
              'name': e.toString().trim(),
              'required': true,
            },
          )
          .where((e) => (e['name'] as String).isNotEmpty)
          .toList();
    } else if (m == null) {
      _customFields = <Map<String, dynamic>>[
        <String, dynamic>{
          'name': 'رقم العملية / إشعار التحويل',
          'required': true,
        },
      ];
    } else {
      _customFields = <Map<String, dynamic>>[];
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _imageUrlController.dispose();
    _accountController.dispose();
    _addressController.dispose();
    _feeController.dispose();
    _minDepositController.dispose();
    _maxDepositController.dispose();
    _instructionsController.dispose();
    _currencyUnitController.dispose();
    _ratePerUsdController.dispose();
    _newFieldCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadImage() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (picked == null) return;

      setState(() => _isUploadingImage = true);

      final bytes = await picked.readAsBytes();
      final base64String = 'data:image/jpeg;base64,${base64Encode(bytes)}';

      final res = await sl<ApiClient>().post(
        '/banners/upload',
        data: {'file': base64String, 'uploadPreset': 'ml_default'},
      );

      if (res.data != null && res.data['data'] != null && mounted) {
        final uploadedUrl = res.data['data']['url'] as String;
        setState(() {
          _imageUrlController.text = uploadedUrl;
          _isUploadingImage = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم رفع صورة وسيلة الشحن بنجاح ✅'),
            backgroundColor: Color(0xFF10B981),
            duration: Duration(seconds: 1),
          ),
        );
      } else {
        if (mounted) setState(() => _isUploadingImage = false);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isUploadingImage = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('حدث خطأ أثناء رفع الصورة'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Color _getIconColor(String key) {
    final opt = _iconOptions.firstWhere(
      (e) => e['key'] == key,
      orElse: () => _iconOptions.last,
    );
    return opt['color'] as Color;
  }

  IconData _getIconData(String key) {
    final opt = _iconOptions.firstWhere(
      (e) => e['key'] == key,
      orElse: () => _iconOptions.last,
    );
    return opt['icon'] as IconData;
  }

  String _normalizeNumericInput(String raw) {
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    const persian = '۰۱۲۳۴۵۶۷۸۹';
    var out = raw
        .trim()
        .replaceAll('٫', '.')
        .replaceAll('٬', '')
        .replaceAll(',', '.');
    for (var i = 0; i < 10; i++) {
      out = out.replaceAll(arabic[i], '$i').replaceAll(persian[i], '$i');
    }
    return out;
  }

  Future<void> _saveMethod() async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى مراجعة الحقول الإلزامية قبل الحفظ'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final title = _titleController.text.trim();
    final address = _addressController.text.trim();

    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى إدخال اسم طريقة الإيداع'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final isCustom = _selectedCurrency == 'OTHER';
    final currencyUnit = _currencyUnitController.text.trim();
    final ratePerUsd =
        double.tryParse(_normalizeNumericInput(_ratePerUsdController.text)) ??
        1.0;

    if (isCustom && (currencyUnit.isEmpty || ratePerUsd <= 0)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'يرجى تحديد اسم الوحدة وسعر التحويل مقابل الدولار بشكل صحيح',
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    final payload = {
      'title': title,
      'imageUrl': _imageUrlController.text.trim(),
      'currency': isCustom ? currencyUnit : _selectedCurrency,
      'currencyType': _selectedCurrency,
      'isCustomCurrency': isCustom,
      'currencyUnit': isCustom ? currencyUnit : '',
      'ratePerUsd': isCustom ? ratePerUsd : 1.0,
      'iconKey': _selectedIcon,
      'account': _accountController.text.trim(),
      'address': address,
      'fee': double.tryParse(_normalizeNumericInput(_feeController.text)) ?? 0,
      'minDeposit':
          double.tryParse(_normalizeNumericInput(_minDepositController.text)) ??
          1,
      'maxDeposit':
          double.tryParse(_normalizeNumericInput(_maxDepositController.text)) ??
          100000,
      'instructions': _instructionsController.text.trim(),
      'isEnabled': _isEnabled,
      'allowReceiptImage': _receiptImageMode != 'hidden',
      'requiresReceiptImage': _receiptImageMode == 'required',
      'requiresVerification': _requiresVerification,
      'customFields': _customFields,
      'requiredFields': _customFields
          .where((f) => f['required'] == true)
          .map((f) => f['name'].toString().trim())
          .toList(),
    };

    try {
      if (isEdit) {
        final id =
            widget.existingMethod!['_id'] ?? widget.existingMethod!['id'];
        await sl<ApiClient>().put('/deposits/admin/methods/$id', data: payload);
      } else {
        await sl<ApiClient>().post('/deposits/admin/methods', data: payload);
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isEdit
                ? 'تم تحديث وسيلة الإيداع بنجاح ✅'
                : 'تمت إضافة وسيلة الإيداع بنجاح ✅',
          ),
          backgroundColor: const Color(0xFF10B981),
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('حدث خطأ'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeColor = _getIconColor(_selectedIcon);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFF0A0E1A),
        appBar: AppBar(
          backgroundColor: const Color(0xFF0F172A),
          elevation: 0,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_forward_ios_rounded,
              color: Colors.white,
              size: 20,
            ),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(
            isEdit ? 'تعديل وسيلة الإيداع ⚙️' : 'إضافة وسيلة إيداع جديدة ✨',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
              color: Colors.white,
            ),
          ),
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 100),
            children: [
              // Live Card Preview
              _buildLiveCardPreview(activeColor),
              const SizedBox(height: 24),

              // Section 1: Basic Info
              _buildSectionHeader(
                '1. البيانات الأساسية ونوع الوسيلة',
                Icons.badge_outlined,
              ),
              const SizedBox(height: 12),
              _buildCardContainer([
                // Title
                TextFormField(
                  controller: _titleController,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  decoration: _inputDecoration(
                    label:
                        'اسم طريقة الإيداع * (مثال: شام كاش، سيريتل كاش، USDT BEP20)',
                    icon: Icons.title_rounded,
                  ),
                  onChanged: (_) => setState(() {}),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'اسم الطريقة مطلوب'
                      : null,
                ),
                const SizedBox(height: 16),

                // Currency Selection (Chips)
                const Text(
                  'عملة الإيداع المعتمدة:',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _buildCurrencyChip(
                      code: 'USD',
                      title: 'دولار أمريكي (USD) 💵',
                      color: const Color(0xFF10B981),
                    ),
                    const SizedBox(width: 8),
                    _buildCurrencyChip(
                      code: 'SYP',
                      title: 'ليرة سورية (SYP) 🏛️',
                      color: const Color(0xFFEF4444),
                    ),
                    const SizedBox(width: 8),
                    _buildCurrencyChip(
                      code: 'OTHER',
                      title: 'عملة أخرى 🌍',
                      color: const Color(0xFF8B5CF6),
                    ),
                  ],
                ),
                if (_selectedCurrency == 'OTHER') ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF8B5CF6).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFF8B5CF6).withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(
                              Icons.currency_exchange_rounded,
                              color: Color(0xFFA78BFA),
                              size: 18,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'إعدادات العملة المخصصة وسعر الصرف مقابل الدولار',
                              style: TextStyle(
                                color: Color(0xFFA78BFA),
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: TextFormField(
                                controller: _currencyUnitController,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                ),
                                decoration: _inputDecoration(
                                  label:
                                      'اسم العملة / رمز الوحدة (مثال: دينار عراقي أو IQD) *',
                                  icon: Icons.title_rounded,
                                ),
                                onChanged: (_) => setState(() {}),
                                validator: (v) =>
                                    (_selectedCurrency == 'OTHER' &&
                                        (v == null || v.trim().isEmpty))
                                    ? 'يرجى إدخال اسم الوحدة'
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: TextFormField(
                                controller: _ratePerUsdController,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                style: const TextStyle(
                                  color: Color(0xFF38BDF8),
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                                decoration: _inputDecoration(
                                  label: 'كم وحدة = 1 دولار؟ *',
                                  icon: Icons.calculate_outlined,
                                ),
                                onChanged: (_) => setState(() {}),
                                validator: (v) {
                                  if (_selectedCurrency != 'OTHER') return null;
                                  final numVal = double.tryParse(
                                    v?.trim() ?? '',
                                  );
                                  if (numVal == null || numVal <= 0)
                                    return 'قيمة غير صالحة';
                                  return null;
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        // Live formula preview explanation
                        Builder(
                          builder: (context) {
                            final unit =
                                _currencyUnitController.text.trim().isNotEmpty
                                ? _currencyUnitController.text.trim()
                                : 'الوحدة';
                            final rate =
                                double.tryParse(
                                  _ratePerUsdController.text.trim(),
                                ) ??
                                1310.0;
                            final exampleDeposit = (rate * 10).round();
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0F172A),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.white12),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.info_outline_rounded,
                                    size: 16,
                                    color: Color(0xFF38BDF8),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '💡 المعادلة: كل $rate $unit = 1.00 \$ دولار. عندما يدخل الزبون $exampleDeposit $unit، سيتم تحويل 10.00 \$ لحسابه (أو ما يعادلها بالليرة السورية حسب سعر صرف النظام إذا كان حسابه ليرة).',
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 11,
                                        height: 1.35,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),

                // Icon / Type Selection
                const Text(
                  'نوع الأيقونة والوسيلة:',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: _iconOptions.map((opt) {
                    final isSel = _selectedIcon == opt['key'];
                    final optColor = opt['color'] as Color;
                    return InkWell(
                      onTap: () => setState(() => _selectedIcon = opt['key']),
                      borderRadius: BorderRadius.circular(12),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isSel
                              ? optColor.withValues(alpha: 0.25)
                              : const Color(0xFF1E293B),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSel ? optColor : Colors.white12,
                            width: isSel ? 1.8 : 1.0,
                          ),
                          boxShadow: isSel
                              ? [
                                  BoxShadow(
                                    color: optColor.withValues(alpha: 0.3),
                                    blurRadius: 10,
                                    offset: const Offset(0, 2),
                                  ),
                                ]
                              : null,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              opt['icon'] as IconData,
                              size: 18,
                              color: isSel ? optColor : Colors.white70,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              opt['label'] as String,
                              style: TextStyle(
                                color: isSel ? Colors.white : Colors.white70,
                                fontWeight: isSel
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ]),

              const SizedBox(height: 24),

              // Section 2: Image / Logo
              _buildSectionHeader(
                '2. صورة وشعار طريقة الشحن 🖼️',
                Icons.image_rounded,
              ),
              const SizedBox(height: 12),
              _buildCardContainer([
                const Text(
                  'يمكنك إدخال رابط مباشر لصورة الشعار أو رفع صورة مباشرة من جهازك:',
                  style: TextStyle(color: Colors.white70, fontSize: 12.5),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _imageUrlController,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontFamily: 'monospace',
                  ),
                  decoration:
                      _inputDecoration(
                        label: 'رابط صورة الشعار (URL)',
                        icon: Icons.link_rounded,
                      ).copyWith(
                        suffixIcon: _imageUrlController.text.trim().isNotEmpty
                            ? IconButton(
                                icon: const Icon(
                                  Icons.clear_rounded,
                                  color: Colors.white60,
                                  size: 18,
                                ),
                                onPressed: () {
                                  _imageUrlController.clear();
                                  setState(() {});
                                },
                              )
                            : null,
                      ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF38BDF8),
                          side: const BorderSide(color: Color(0xFF0284C7)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: _isUploadingImage
                            ? null
                            : _pickAndUploadImage,
                        icon: _isUploadingImage
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  color: Color(0xFF38BDF8),
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.photo_library_rounded, size: 18),
                        label: Text(
                          _isUploadingImage
                              ? 'جارٍ الرفع...'
                              : 'رفع صورة من المعرض 📷',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (_imageUrlController.text.trim().isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          width: 60,
                          height: 60,
                          color: const Color(0xFF0F172A),
                          child: AppNetworkImage(
                            _imageUrlController.text.trim(),
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                const Icon(
                                  Icons.broken_image_rounded,
                                  color: Colors.redAccent,
                                  size: 28,
                                ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'معاينة صورة طريقة الإيداع المعتمدة. ستظهر هذه الصورة للزبائن عند اختيار طريقة الشحن.',
                          style: TextStyle(
                            color: Color(0xFF34D399),
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ]),

              const SizedBox(height: 24),

              // Section 3: Account & Address Details
              _buildSectionHeader(
                '3. بيانات التحويل واستلام الأموال',
                Icons.account_balance_wallet_rounded,
              ),
              const SizedBox(height: 12),
              _buildCardContainer([
                const Text(
                  'يمكنك إدخال اسم المستلم فقط، أو الرقم/العنوان فقط، أو كليهما معاً — أي حقل تتركه فارغاً لن يظهر للزبون.',
                  style: TextStyle(
                    color: Colors.white60,
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _accountController,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  decoration: _inputDecoration(
                    label: 'اسم صاحب الحساب / المستلم (اختياري)',
                    icon: Icons.person_outline_rounded,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _addressController,
                  style: const TextStyle(
                    color: Color(0xFF38BDF8),
                    fontSize: 14,
                    fontFamily: 'monospace',
                  ),
                  decoration: _inputDecoration(
                    label:
                        'رقم الحساب / رقم الهاتف / عنوان المحفظة أو الآيبان (اختياري)',
                    icon: Icons.qr_code_rounded,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ]),

              const SizedBox(height: 24),

              // Section 4: Financial Rules & Fees
              _buildSectionHeader(
                '4. العمولات والحدود المالية',
                Icons.tune_rounded,
              ),
              const SizedBox(height: 12),
              _buildCardContainer([
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _feeController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                        ),
                        decoration: _inputDecoration(
                          label: 'العمولة المقتطعة %',
                          icon: Icons.percent_rounded,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _minDepositController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                        ),
                        decoration: _inputDecoration(
                          label: 'الحد الأدنى',
                          icon: Icons.arrow_downward_rounded,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _maxDepositController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                        ),
                        decoration: _inputDecoration(
                          label: 'الحد الأقصى',
                          icon: Icons.arrow_upward_rounded,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
              ]),

              const SizedBox(height: 24),

              // Section 5: Verification & Status Options
              _buildSectionHeader(
                '5. خيارات التحقق والتفعيل',
                Icons.verified_user_rounded,
              ),
              const SizedBox(height: 12),
              _buildCardContainer([
                // Receipt Image Mode Selector
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.add_a_photo_rounded,
                          color: Color(0xFF38BDF8),
                          size: 20,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'صورة إشعار التحويل (وصل / سكرين شوت 📷):',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'تحكم بما إذا كانت خانة إرفاق الصورة تظهر للزبون عند الدفع، وهل هي إجبارية أم اختيارية:',
                      style: TextStyle(color: Colors.white60, fontSize: 11),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _buildReceiptModeOption(
                          mode: 'hidden',
                          title: 'مخفية (معطلة)',
                          desc: 'لا تظهر للزبون نهائياً',
                          icon: Icons.visibility_off_rounded,
                          color: const Color(0xFFEF4444),
                        ),
                        const SizedBox(width: 8),
                        _buildReceiptModeOption(
                          mode: 'optional',
                          title: 'اختيارية',
                          desc: 'تظهر مع إمكانية التخطي',
                          icon: Icons.photo_library_outlined,
                          color: const Color(0xFF38BDF8),
                        ),
                        const SizedBox(width: 8),
                        _buildReceiptModeOption(
                          mode: 'required',
                          title: 'إجبارية *',
                          desc: 'لا يكتمل الطلب بدونها',
                          icon: Icons.lock_clock_rounded,
                          color: const Color(0xFF10B981),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Requires Account Verification Switch
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _requiresVerification
                        ? const Color(0xFF38BDF8).withValues(alpha: 0.15)
                        : const Color(0xFF1E293B).withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _requiresVerification
                          ? const Color(0xFF38BDF8)
                          : Colors.white12,
                      width: 1.2,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color:
                              (_requiresVerification
                                      ? const Color(0xFF38BDF8)
                                      : Colors.white24)
                                  .withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.verified_user_rounded,
                          color: _requiresVerification
                              ? const Color(0xFF38BDF8)
                              : Colors.white60,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'تتطلب توثيق الحساب (مخصصة للموثقين فقط) 🛡️',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'إذا تم تفعيلها، ستظهر مقفلة 🔒 عند الحسابات غير الموثقة ولا يمكن استخدامها حتى يتم التوثيق',
                              style: TextStyle(
                                color: Colors.white54,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Checkbox(
                        value: _requiresVerification,
                        activeColor: const Color(0xFF38BDF8),
                        checkColor: Colors.black,
                        onChanged: (v) =>
                            setState(() => _requiresVerification = v ?? false),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Enable / Disable Switch
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _isEnabled
                        ? const Color(0xFF10B981).withValues(alpha: 0.12)
                        : const Color(0xFF1E293B).withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _isEnabled
                          ? const Color(0xFF10B981)
                          : Colors.white12,
                      width: 1.2,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color:
                              (_isEnabled
                                      ? const Color(0xFF10B981)
                                      : Colors.grey)
                                  .withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          _isEnabled
                              ? Icons.check_circle_rounded
                              : Icons.pause_circle_rounded,
                          color: _isEnabled
                              ? const Color(0xFF10B981)
                              : Colors.grey,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _isEnabled
                                  ? 'طريقة الدفع مفعلة ومتاحة للزبائن الآن'
                                  : 'طريقة الدفع معطلة ومخفية عن الزبائن',
                              style: TextStyle(
                                color: _isEnabled
                                    ? const Color(0xFF10B981)
                                    : Colors.grey.shade400,
                                fontWeight: FontWeight.bold,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'يمكنك تفعيل أو إيقاف الوسيلة مؤقتاً بأي وقت دون حذف بياناتها.',
                              style: TextStyle(
                                color: Colors.white60,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: _isEnabled,
                        activeThumbColor: const Color(0xFF10B981),
                        onChanged: (v) => setState(() => _isEnabled = v),
                      ),
                    ],
                  ),
                ),
              ]),

              const SizedBox(height: 24),

              // Section 6: Instructions
              _buildSectionHeader(
                '6. تعليمات التحويل للعميل',
                Icons.notes_rounded,
              ),
              const SizedBox(height: 12),
              _buildCardContainer([
                TextFormField(
                  controller: _instructionsController,
                  maxLines: 3,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: _inputDecoration(
                    label:
                        'اكتب تعليمات واضحة تظهر للعميل (مثال: يرجى التحويل كـ USDT BEP20 حصراً وتصوير رقم العملية)',
                    icon: Icons.info_outline_rounded,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ]),

              const SizedBox(height: 24),

              // Section 7: Required Fields
              _buildSectionHeader(
                '7. الحقول المطلوبة من الزبون عند الإيداع 📋',
                Icons.playlist_add_check_rounded,
              ),
              const SizedBox(height: 12),
              _buildRequiredFieldsSection(),

              const SizedBox(height: 32),

              // Save Button
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0284C7),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 6,
                  shadowColor: const Color(0xFF0284C7).withValues(alpha: 0.5),
                ),
                onPressed: _isSaving ? null : _saveMethod,
                icon: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(Icons.save_rounded, size: 22),
                label: Text(
                  _isSaving
                      ? 'جارٍ الحفظ والاعتماد...'
                      : (isEdit
                            ? 'حفظ التعديلات على طريقة الإيداع'
                            : 'إضافة واعتماد وسيلة الإيداع الآن'),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFF38BDF8), size: 18),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
      ],
    );
  }

  Widget _buildCardContainer(List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF131D2E),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _buildReceiptModeOption({
    required String mode,
    required String title,
    required String desc,
    required IconData icon,
    required Color color,
  }) {
    final isSel = _receiptImageMode == mode;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _receiptImageMode = mode),
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          decoration: BoxDecoration(
            color: isSel
                ? color.withValues(alpha: 0.18)
                : const Color(0xFF1E293B).withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSel ? color : Colors.white12,
              width: isSel ? 1.5 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(icon, color: isSel ? color : Colors.white54, size: 22),
              const SizedBox(height: 6),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isSel ? Colors.white : Colors.white70,
                  fontSize: 12,
                  fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                desc,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isSel ? color.withValues(alpha: 0.9) : Colors.white38,
                  fontSize: 9.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool _isOperationFieldName(String name) {
    final lower = name.toLowerCase();
    return lower.contains('عملية') ||
        lower.contains('إشعار') ||
        lower.contains('اشعار') ||
        lower.contains('مرجع') ||
        lower.contains('txid') ||
        lower.contains('hash');
  }

  bool _isSenderNameFieldName(String name) {
    final lower = name.toLowerCase();
    return lower.contains('اسم');
  }

  String _getQuickFieldMode(bool Function(String) matcher) {
    final idx = _customFields.indexWhere(
      (f) => matcher(f['name']?.toString() ?? ''),
    );
    if (idx == -1) return 'hidden';
    return _customFields[idx]['required'] == true ? 'required' : 'optional';
  }

  void _setQuickFieldMode({
    required bool Function(String) matcher,
    required String defaultLabel,
    required String mode,
  }) {
    setState(() {
      if (mode == 'hidden') {
        _customFields.removeWhere((f) => matcher(f['name']?.toString() ?? ''));
      } else {
        final isReq = mode == 'required';
        final idx = _customFields.indexWhere(
          (f) => matcher(f['name']?.toString() ?? ''),
        );
        if (idx != -1) {
          _customFields[idx]['required'] = isReq;
        } else {
          _customFields.add(<String, dynamic>{
            'name': defaultLabel,
            'required': isReq,
          });
        }
      }
    });
  }

  Widget _buildQuickFieldControlRow({
    required String title,
    required String subtitle,
    required IconData icon,
    required String currentMode,
    required ValueChanged<String> onSelect,
  }) {
    Widget modePill(String mode, String label, Color color) {
      final isSel = currentMode == mode;
      return Expanded(
        child: InkWell(
          onTap: () => onSelect(mode),
          borderRadius: BorderRadius.circular(8),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
            decoration: BoxDecoration(
              color: isSel
                  ? color.withValues(alpha: 0.22)
                  : const Color(0xFF0F172A),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isSel ? color : Colors.white12,
                width: isSel ? 1.4 : 1,
              ),
            ),
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  color: isSel ? Colors.white : Colors.white60,
                  fontSize: 11,
                  fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF131D31),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: const Color(0xFF38BDF8)),
              const SizedBox(width: 7),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              modePill('hidden', 'مخفي (لا يظهر)', const Color(0xFFEF4444)),
              const SizedBox(width: 6),
              modePill('optional', 'اختياري', const Color(0xFF38BDF8)),
              const SizedBox(width: 6),
              modePill('required', 'إجباري *', const Color(0xFF10B981)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRequiredFieldsSection() {
    final opMode = _getQuickFieldMode(_isOperationFieldName);
    final nameMode = _getQuickFieldMode(_isSenderNameFieldName);

    return _buildCardContainer([
      const Row(
        children: [
          Icon(
            Icons.playlist_add_check_rounded,
            color: Color(0xFF38BDF8),
            size: 20,
          ),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'الحقول والبيانات المطلوبة من الزبون عند التحويل:',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 13.5,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 6),
      const Text(
        'تحكم بحرية تامة بما يظهر للزبون: رقم العملية فقط، اسم المرسل فقط، كليهما، أو حقول مخصصة أخرى (أو إخفاء الكل ليظهر المبلغ فقط).',
        style: TextStyle(color: Colors.white60, fontSize: 11, height: 1.4),
      ),
      const SizedBox(height: 12),

      // Quick Controls for Operation Number & Sender Name
      _buildQuickFieldControlRow(
        title: 'حقل رقم العملية / إشعار التحويل',
        subtitle: 'تحكم بإظهاره أو إخفائه للزبون عند الإيداع',
        icon: Icons.receipt_long_rounded,
        currentMode: opMode,
        onSelect: (mode) => _setQuickFieldMode(
          matcher: _isOperationFieldName,
          defaultLabel: 'رقم العملية / إشعار التحويل',
          mode: mode,
        ),
      ),
      const SizedBox(height: 8),
      _buildQuickFieldControlRow(
        title: 'حقل اسم المرسل / صاحب الحساب',
        subtitle: 'تحكم بإظهاره أو إخفائه للزبون عند الإيداع',
        icon: Icons.person_rounded,
        currentMode: nameMode,
        onSelect: (mode) => _setQuickFieldMode(
          matcher: _isSenderNameFieldName,
          defaultLabel: 'اسم صاحب الحساب المحول منه',
          mode: mode,
        ),
      ),
      const SizedBox(height: 14),
      const Text(
        'الحقول المفعّلة حالياً (ستظهر للزبون بالترتيب التالي):',
        style: TextStyle(
          color: Colors.white70,
          fontSize: 11.5,
          fontWeight: FontWeight.bold,
        ),
      ),
      const SizedBox(height: 8),

      // Active Fields List
      if (_customFields.isEmpty)
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF38BDF8).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: const Color(0xFF38BDF8).withValues(alpha: 0.3),
            ),
          ),
          child: const Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                color: Color(0xFF38BDF8),
                size: 18,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'لا توجد حقول إضافية مطلوبة (سيُطلب من الزبون فقط إدخال المبلغ وتأكيد الإيداع). يمكنك إضافة حقول من الأسفل عند الحاجة.',
                  style: TextStyle(color: Color(0xFFBAE6FD), fontSize: 11.5),
                ),
              ),
            ],
          ),
        )
      else
        Column(
          children: _customFields.asMap().entries.map((entry) {
            final idx = entry.key;
            final field = entry.value;
            final name = field['name']?.toString() ?? '';
            final isReq = field['required'] == true;

            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isReq
                      ? const Color(0xFF0284C7).withValues(alpha: 0.4)
                      : Colors.white12,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    (name.contains('عملية') ||
                            name.contains('إشعار') ||
                            name.contains('كود'))
                        ? Icons.receipt_long_rounded
                        : (name.contains('اسم') || name.contains('حساب'))
                        ? Icons.person_rounded
                        : Icons.edit_note_rounded,
                    size: 18,
                    color: isReq ? const Color(0xFF38BDF8) : Colors.white54,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () {
                      setState(() {
                        _customFields[idx]['required'] = !isReq;
                      });
                    },
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isReq
                            ? const Color(0xFF10B981).withValues(alpha: 0.2)
                            : Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: isReq
                              ? const Color(0xFF10B981).withValues(alpha: 0.5)
                              : Colors.white24,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isReq
                                ? Icons.lock_rounded
                                : Icons.check_circle_outline_rounded,
                            size: 12,
                            color: isReq
                                ? const Color(0xFF34D399)
                                : Colors.white60,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isReq ? 'إجباري *' : 'اختياري',
                            style: TextStyle(
                              color: isReq
                                  ? const Color(0xFF34D399)
                                  : Colors.white70,
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: Color(0xFFEF4444),
                    ),
                    tooltip: 'حذف الحقل',
                    onPressed: () {
                      setState(() {
                        _customFields.removeAt(idx);
                      });
                    },
                  ),
                ],
              ),
            );
          }).toList(),
        ),

      const SizedBox(height: 14),
      const Divider(color: Colors.white12),
      const SizedBox(height: 10),

      // Input for custom field (full-width text input + clean action row below)
      TextField(
        controller: _newFieldCtrl,
        style: const TextStyle(color: Colors.white, fontSize: 13),
        decoration: _inputDecoration(
          label: 'اسم حقل مخصص جديد',
          hint: 'مثال: رقم الحساب المحول منه، اسم المستلم، كود البطاقة...',
          icon: Icons.edit_note_rounded,
        ),
        onSubmitted: (_) => _addNewField(),
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          InkWell(
            onTap: () =>
                setState(() => _newFieldIsRequired = !_newFieldIsRequired),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              decoration: BoxDecoration(
                color: _newFieldIsRequired
                    ? const Color(0xFF10B981).withValues(alpha: 0.2)
                    : Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _newFieldIsRequired
                      ? const Color(0xFF10B981).withValues(alpha: 0.5)
                      : Colors.white12,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _newFieldIsRequired
                        ? Icons.lock_rounded
                        : Icons.lock_open_rounded,
                    size: 15,
                    color: _newFieldIsRequired
                        ? const Color(0xFF34D399)
                        : Colors.white60,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _newFieldIsRequired ? 'الحقل إجباري *' : 'الحقل اختياري',
                    style: TextStyle(
                      color: _newFieldIsRequired
                          ? const Color(0xFF34D399)
                          : Colors.white70,
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0284C7),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: _addNewField,
              icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
              label: const Text(
                'إضافة الحقل',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),

      // Quick Presets
      const Text(
        'اختصارات سريعة للحقول المقترحة (اضغط للإضافة السريعة):',
        style: TextStyle(color: Colors.white38, fontSize: 11),
      ),
      const SizedBox(height: 6),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          _presetChip('رقم العملية / إشعار التحويل'),
          _presetChip('اسم صاحب الحساب المحول منه'),
          _presetChip('كود البطاقة / الكوبون'),
          _presetChip('رقم الهاتف المحول منه'),
          _presetChip('معرف الحساب / الآيدي'),
          _presetChip('الرقم المرجعي (TxID / Hash)'),
          _presetChip('ملاحظات إضافية للتحويل'),
        ],
      ),
    ]);
  }

  Widget _presetChip(String label) {
    final alreadyAdded = _customFields.any((f) => f['name'] == label);
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () {
        if (!alreadyAdded) {
          setState(() {
            _customFields.add(<String, dynamic>{
              'name': label,
              'required': true,
            });
          });
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: alreadyAdded
              ? const Color(0xFF10B981).withValues(alpha: 0.15)
              : Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: alreadyAdded
                ? const Color(0xFF10B981).withValues(alpha: 0.4)
                : Colors.white12,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              alreadyAdded
                  ? Icons.check_circle_rounded
                  : Icons.add_circle_outline_rounded,
              size: 13,
              color: alreadyAdded ? const Color(0xFF10B981) : Colors.white60,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: alreadyAdded ? const Color(0xFF34D399) : Colors.white70,
                fontSize: 11,
                fontWeight: alreadyAdded ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _addNewField() {
    final text = _newFieldCtrl.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى كتابة اسم الحقل الجديد أولاً'),
          backgroundColor: Color(0xFFF59E0B),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }
    if (_customFields.any((f) => (f['name']?.toString().trim() ?? '') == text)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('هذا الحقل مضاف مسبقاً'),
          backgroundColor: Color(0xFFF59E0B),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }
    setState(() {
      _customFields.add(<String, dynamic>{
        'name': text,
        'required': _newFieldIsRequired,
      });
      _newFieldCtrl.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('تمت إضافة الحقل "$text" ✅'),
        backgroundColor: const Color(0xFF10B981),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  Widget _buildCurrencyChip({
    required String code,
    required String title,
    required Color color,
  }) {
    final isSel = _selectedCurrency == code;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _selectedCurrency = code),
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
          decoration: BoxDecoration(
            color: isSel
                ? color.withValues(alpha: 0.2)
                : const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSel ? color : Colors.white12,
              width: isSel ? 1.8 : 1.0,
            ),
          ),
          child: Center(
            child: Text(
              title,
              style: TextStyle(
                color: isSel ? Colors.white : Colors.white70,
                fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                fontSize: 12.5,
              ),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
    String? hint,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      hintStyle: const TextStyle(color: Colors.white24, fontSize: 12),
      prefixIcon: Icon(icon, color: const Color(0xFF38BDF8), size: 20),
      filled: true,
      fillColor: const Color(0xFF162032),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.white10),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.white10),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF0284C7), width: 1.5),
      ),
    );
  }

  Widget _buildLiveCardPreview(Color activeColor) {
    final title = _titleController.text.trim().isNotEmpty
        ? _titleController.text.trim()
        : 'اسم طريقة الإيداع';
    final account = _accountController.text.trim();
    final address = _addressController.text.trim();
    final fee = _feeController.text.trim().isNotEmpty
        ? _feeController.text.trim()
        : '0';

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            activeColor.withValues(alpha: 0.35),
            const Color(0xFF1E1B4B).withValues(alpha: 0.6),
            const Color(0xFF0F172A),
          ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: activeColor.withValues(alpha: 0.5),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: activeColor.withValues(alpha: 0.25),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Chip, Icon, Currency Badge
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: activeColor.withValues(alpha: 0.25),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: activeColor.withValues(alpha: 0.6),
                        ),
                      ),
                      child: ClipOval(
                        child: _imageUrlController.text.trim().isNotEmpty
                            ? AppNetworkImage(
                                _imageUrlController.text.trim(),
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) =>
                                    Icon(
                                      _getIconData(_selectedIcon),
                                      color: Colors.white,
                                      size: 24,
                                    ),
                              )
                            : Icon(
                                _getIconData(_selectedIcon),
                                color: Colors.white,
                                size: 24,
                              ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: Colors.white,
                          ),
                        ),
                        if (account.isNotEmpty)
                          Text(
                            account,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Colors.white70,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _selectedCurrency == 'USD'
                        ? const Color(0xFF10B981).withValues(alpha: 0.25)
                        : _selectedCurrency == 'SYP'
                        ? const Color(0xFFEF4444).withValues(alpha: 0.25)
                        : const Color(0xFF8B5CF6).withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _selectedCurrency == 'USD'
                          ? const Color(0xFF10B981)
                          : _selectedCurrency == 'SYP'
                          ? const Color(0xFFEF4444)
                          : const Color(0xFF8B5CF6),
                    ),
                  ),
                  child: Text(
                    _selectedCurrency == 'OTHER'
                        ? (_currencyUnitController.text.isNotEmpty
                              ? _currencyUnitController.text
                              : 'عملة أخرى')
                        : _selectedCurrency,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),

            if (address.isNotEmpty) ...[
              const SizedBox(height: 18),

              // Address display in monospace
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white12),
                ),
                child: Text(
                  address,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF38BDF8),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],

            const SizedBox(height: 14),

            // Bottom Badges: Fee, Receipt image required badge, Status
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'عمولة: $fee%',
                        style: const TextStyle(
                          color: Color(0xFFFCD34D),
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (_receiptImageMode == 'required') ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFF10B981,
                          ).withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.camera_alt_rounded,
                              color: Color(0xFF34D399),
                              size: 12,
                            ),
                            SizedBox(width: 4),
                            Text(
                              'إشعار إلزامي 📷',
                              style: TextStyle(
                                color: Color(0xFF34D399),
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else if (_receiptImageMode == 'optional') ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFF0284C7,
                          ).withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.camera_alt_rounded,
                              color: Color(0xFF38BDF8),
                              size: 12,
                            ),
                            SizedBox(width: 4),
                            Text(
                              'إشعار اختياري 📷',
                              style: TextStyle(
                                color: Color(0xFF38BDF8),
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (_requiresVerification) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFF38BDF8,
                          ).withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.verified_user_rounded,
                              color: Color(0xFF38BDF8),
                              size: 12,
                            ),
                            SizedBox(width: 4),
                            Text(
                              'يتطلب توثيق 🛡️',
                              style: TextStyle(
                                color: Color(0xFF38BDF8),
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
                Text(
                  _isEnabled ? '● مفعلة للزبائن' : '○ معطلة مؤقتاً',
                  style: TextStyle(
                    color: _isEnabled ? const Color(0xFF34D399) : Colors.grey,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
