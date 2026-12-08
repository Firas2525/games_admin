import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/services/service_locator.dart';

class AdminApiRequestsPage extends StatefulWidget {
  const AdminApiRequestsPage({super.key});

  @override
  State<AdminApiRequestsPage> createState() => _AdminApiRequestsPageState();
}

class _AdminApiRequestsPageState extends State<AdminApiRequestsPage> {
  bool _isLoading = true;
  String _selectedStatus = 'pending'; // pending, approved, rejected, revoked, all
  final TextEditingController _searchController = TextEditingController();

  List<dynamic> _requests = [];
  Map<String, int> _counts = {
    'all': 0,
    'pending': 0,
    'approved': 0,
    'rejected': 0,
    'revoked': 0,
  };
  final Set<String> _busyUserIds = <String>{};

  static const Color _kBg = Color(0xFF07111F);
  static const Color _kCard = Color(0xFF0F172A);
  static const Color _kInner = Color(0xFF131F35);
  static const Color _kCyan = Color(0xFF06B6D4);
  static const Color _kGreen = Color(0xFF10B981);
  static const Color _kAmber = Color(0xFFF59E0B);
  static const Color _kRed = Color(0xFFEF4444);

  @override
  void initState() {
    super.initState();
    _loadRequests();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadRequests() async {
    setState(() => _isLoading = true);
    try {
      final q = <String, dynamic>{};
      if (_selectedStatus != 'all') q['status'] = _selectedStatus;
      if (_searchController.text.trim().isNotEmpty) {
        q['search'] = _searchController.text.trim();
      }

      final res = await sl<ApiClient>().get(
        '/partner/admin/requests',
        queryParameters: q,
      );
      final d = res.data?['data'];
      if (d is Map && mounted) {
        setState(() {
          _requests = (d['requests'] as List?) ?? [];
          if (d['counts'] is Map) {
            final c = d['counts'] as Map;
            _counts = {
              'all': (c['all'] as num?)?.toInt() ?? 0,
              'pending': (c['pending'] as num?)?.toInt() ?? 0,
              'approved': (c['approved'] as num?)?.toInt() ?? 0,
              'rejected': (c['rejected'] as num?)?.toInt() ?? 0,
              'revoked': (c['revoked'] as num?)?.toInt() ?? 0,
            };
          }
          _isLoading = false;
        });
        return;
      }
      if (mounted) setState(() => _isLoading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تعذر تحميل طلبات الـ API: $e'),
          backgroundColor: _kRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _approveUser(String userId, String userName) async {
    setState(() => _busyUserIds.add(userId));
    try {
      await sl<ApiClient>().post('/partner/admin/requests/$userId/approve');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تم تفعيل الـ API وتوليد المفتاح لـ $userName ✅'),
          backgroundColor: _kGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
      await _loadRequests();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('فشل التفعيل: $e'),
            backgroundColor: _kRed,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busyUserIds.remove(userId));
    }
  }

  Future<void> _regenerateUserKey(String userId, String userName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: _kCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: _kAmber),
          ),
          title: const Text(
            'تجديد مفتاح API؟',
            style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: Text(
            'سيتم توليد مفتاح API جديد لـ $userName وإلغاء المفتاح القديم فوراً.',
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء', style: TextStyle(color: Colors.white60)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _kAmber, foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('تأكيد التجديد'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busyUserIds.add(userId));
    try {
      await sl<ApiClient>().post('/partner/admin/requests/$userId/regenerate-key');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تم تجديد مفتاح API لـ $userName 🔑'),
          backgroundColor: _kGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
      await _loadRequests();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('فشل تجديد المفتاح: $e'),
            backgroundColor: _kRed,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busyUserIds.remove(userId));
    }
  }

  Future<void> _promptRejectOrRevoke({
    required String userId,
    required String userName,
    required bool isRevoke,
  }) async {
    final reasonCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: _kCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: _kRed),
          ),
          title: Text(
            isRevoke ? 'إيقاف صلاحية الـ API' : 'رفض طلب الـ API',
            style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isRevoke
                    ? 'سيتم إيقاف مفتاح API الخاص بـ $userName فوراً.'
                    : 'رفض طلب الـ API للمستخدم $userName.',
                style: const TextStyle(color: Colors.white70, fontSize: 12.5),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonCtrl,
                maxLines: 2,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'السبب (اختياري)...',
                  hintStyle: const TextStyle(color: Colors.white38, fontSize: 12),
                  filled: true,
                  fillColor: _kInner,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: Colors.white12),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء', style: TextStyle(color: Colors.white60)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _kRed, foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(isRevoke ? 'إيقاف الصلاحية' : 'تأكيد الرفض'),
            ),
          ],
        ),
      ),
    );

    final reason = reasonCtrl.text.trim();
    reasonCtrl.dispose();
    if (confirmed != true || !mounted) return;

    setState(() => _busyUserIds.add(userId));
    try {
      final endpoint = isRevoke
          ? '/partner/admin/requests/$userId/revoke'
          : '/partner/admin/requests/$userId/reject';
      await sl<ApiClient>().post(endpoint, data: {'reason': reason});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isRevoke ? 'تم إيقاف صلاحية الـ API' : 'تم رفض الطلب'),
          backgroundColor: _kAmber,
          behavior: SnackBarBehavior.floating,
        ),
      );
      await _loadRequests();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تعذر تنفيذ العملية: $e'),
            backgroundColor: _kRed,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busyUserIds.remove(userId));
    }
  }

  String _formatGmt3(dynamic rawDate) {
    if (rawDate == null) return '';
    final dt = DateTime.tryParse(rawDate.toString());
    if (dt == null) return '';
    final g = dt.toUtc().add(const Duration(hours: 3));
    return '${g.year}/${g.month.toString().padLeft(2, '0')}/${g.day.toString().padLeft(2, '0')} ${g.hour.toString().padLeft(2, '0')}:${g.minute.toString().padLeft(2, '0')}';
  }

  void _copy(String value, String label) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('تم نسخ $label ✅'),
        backgroundColor: _kGreen,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _kBg,
        appBar: AppBar(
          backgroundColor: _kBg,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: const Text(
            'طلبات الـ API والربط البرمجي',
            style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded, color: _kCyan),
              onPressed: _loadRequests,
            ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
              child: TextField(
                controller: _searchController,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                onSubmitted: (_) => _loadRequests(),
                decoration: InputDecoration(
                  hintText: 'ابحث باسم المستخدم، البريد، أو كود الحساب...',
                  hintStyle: const TextStyle(color: Colors.white38, fontSize: 12),
                  prefixIcon: const Icon(Icons.search_rounded, color: Colors.white54),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, color: Colors.white54, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            _loadRequests();
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: _kCard,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                  ),
                ),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  _filterChip('pending', 'قيد الانتظار', _counts['pending'] ?? 0, _kAmber),
                  const SizedBox(width: 8),
                  _filterChip('approved', 'مفعّل', _counts['approved'] ?? 0, _kGreen),
                  const SizedBox(width: 8),
                  _filterChip('rejected', 'مرفوض', _counts['rejected'] ?? 0, _kRed),
                  const SizedBox(width: 8),
                  _filterChip('revoked', 'موقوف', _counts['revoked'] ?? 0, Colors.grey),
                  const SizedBox(width: 8),
                  _filterChip('all', 'الكل', _counts['all'] ?? 0, _kCyan),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator(color: _kCyan))
                  : _requests.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.api_rounded, size: 58, color: Colors.white.withValues(alpha: 0.2)),
                          const SizedBox(height: 12),
                          const Text(
                            'لا توجد طلبات API في هذا القسم حالياً',
                            style: TextStyle(color: Colors.white70, fontSize: 13.5, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      color: _kCyan,
                      onRefresh: _loadRequests,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                        itemCount: _requests.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, idx) => _buildRequestCard(
                          Map<String, dynamic>.from(_requests[idx] as Map),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(String key, String label, int count, Color color) {
    final selected = _selectedStatus == key;
    return ChoiceChip(
      label: Text('$label ($count)'),
      selected: selected,
      selectedColor: color.withValues(alpha: 0.22),
      backgroundColor: _kCard,
      side: BorderSide(color: selected ? color : Colors.white12),
      labelStyle: TextStyle(
        color: selected ? color : Colors.white70,
        fontSize: 11.5,
        fontWeight: FontWeight.bold,
      ),
      onSelected: (_) {
        setState(() => _selectedStatus = key);
        _loadRequests();
      },
    );
  }

  Widget _buildRequestCard(Map<String, dynamic> req) {
    final userId = (req['id'] ?? '').toString();
    final name = (req['name'] ?? 'مستخدم').toString();
    final email = (req['email'] ?? '').toString();
    final userCode = (req['userCode'] ?? '').toString();
    final currency = (req['currency'] ?? 'USD').toString();
    final balance = (req['balance'] as num?)?.toDouble() ?? 0.0;
    final customProfit = (req['customProfitPercentage'] as num?)?.toDouble();
    final status = (req['apiAccessStatus'] ?? 'none').toString();
    final apiKey = (req['apiKey'] ?? '').toString();
    final note = (req['apiRequestNote'] ?? '').toString();
    final reason = (req['apiRejectionReason'] ?? '').toString();
    final requestedAt = _formatGmt3(req['apiRequestedAt']);
    final approvedAt = _formatGmt3(req['apiApprovedAt']);
    final lastUsedAt = _formatGmt3(req['apiLastUsedAt']);
    final reqCount = (req['apiRequestsCount'] as num?)?.toInt() ?? 0;
    final isBusy = _busyUserIds.contains(userId);

    Color statusColor;
    String statusText;
    switch (status) {
      case 'approved':
        statusColor = _kGreen;
        statusText = 'مفعّل';
        break;
      case 'rejected':
        statusColor = _kRed;
        statusText = 'مرفوض';
        break;
      case 'revoked':
        statusColor = Colors.grey;
        statusText = 'موقوف';
        break;
      default:
        statusColor = _kAmber;
        statusText = 'قيد الانتظار';
    }

    final currSymbol = currency == 'SYP' ? 'ل.س' : '\$';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _kCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: statusColor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: statusColor.withValues(alpha: 0.16),
                child: const Icon(Icons.api_rounded, color: _kCyan, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$name (#$userCode)',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5),
                    ),
                    if (email.isNotEmpty)
                      Text(
                        email,
                        style: const TextStyle(color: Colors.white54, fontSize: 11),
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  statusText,
                  style: TextStyle(color: statusColor, fontSize: 10.5, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _kInner,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _infoLine('العملة والرصيد:', '${balance.toStringAsFixed(currency == 'SYP' ? 0 : 2)} $currSymbol ($currency)'),
                if (customProfit != null)
                  _infoLine('نسبة الربح المخصصة:', '${customProfit.toStringAsFixed(2)}%'),
                if (requestedAt.isNotEmpty)
                  _infoLine('تاريخ الطلب:', requestedAt),
                if (approvedAt.isNotEmpty)
                  _infoLine('تاريخ التفعيل:', approvedAt),
                if (status == 'approved')
                  _infoLine('عدد الطلبات البرمجية:', '$reqCount${lastUsedAt.isNotEmpty ? ' • آخر استخدام: $lastUsedAt' : ''}'),
                if (note.isNotEmpty)
                  _infoLine('ملاحظة المستخدم:', note),
                if (reason.isNotEmpty && (status == 'rejected' || status == 'revoked'))
                  _infoLine('السبب:', reason, valueColor: _kRed),
              ],
            ),
          ),
          if (status == 'approved' && apiKey.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: _kGreen.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _kGreen.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.vpn_key_rounded, color: _kGreen, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      apiKey,
                      style: const TextStyle(color: _kGreen, fontFamily: 'monospace', fontSize: 11),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.copy_rounded, color: _kGreen, size: 17),
                    onPressed: () => _copy(apiKey, 'مفتاح API'),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (isBusy)
            const Center(child: CircularProgressIndicator(color: _kCyan))
          else
            Row(
              children: [
                if (status != 'approved') ...[
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _kGreen,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () => _approveUser(userId, name),
                      icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                      label: const Text('موافقة وتوليد Key', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    ),
                  ),
                  if (status == 'pending') ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _kRed,
                          side: const BorderSide(color: _kRed),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () => _promptRejectOrRevoke(userId: userId, userName: name, isRevoke: false),
                        icon: const Icon(Icons.cancel_outlined, size: 18),
                        label: const Text('رفض الطلب', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                      ),
                    ),
                  ],
                ] else ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _kAmber,
                        side: const BorderSide(color: _kAmber),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () => _regenerateUserKey(userId, name),
                      icon: const Icon(Icons.autorenew_rounded, size: 17),
                      label: const Text('تجديد المفتاح', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _kRed,
                        side: const BorderSide(color: _kRed),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () => _promptRejectOrRevoke(userId: userId, userName: name, isRevoke: true),
                      icon: const Icon(Icons.block_rounded, size: 17),
                      label: const Text('إيقاف الـ API', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    ),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Widget _infoLine(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white54, fontSize: 11.5),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: valueColor ?? Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
