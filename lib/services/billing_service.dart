import 'dart:async';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

class BillingService {
  static const String proProductId = 'snapdoc_pro_lifetime';
  static const String _proKey = 'snapdoc_is_pro';

  final InAppPurchase _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _sub;

  ProductDetails? proProduct;
  bool isAvailable = false;

  final _proController = StreamController<bool>.broadcast();
  final _errorController = StreamController<String>.broadcast();

  Stream<bool> get proStream => _proController.stream;
  Stream<String> get errorStream => _errorController.stream;

  Future<bool> loadSavedProStatus() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_proKey) ?? false;
  }

  Future<void> _saveProStatus(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_proKey, value);
    _proController.add(value);
  }

  Future<void> initialize() async {
    isAvailable = await _iap.isAvailable();
    if (!isAvailable) {
      _errorController.add('متجر Google Play غير متاح على هذا الجهاز.');
      return;
    }

    _sub = _iap.purchaseStream.listen(
      _handlePurchases,
      onError: (e) => _errorController.add('خطأ في الفوترة: $e'),
    );

    final res = await _iap.queryProductDetails({proProductId});
    if (res.productDetails.isNotEmpty) {
      proProduct = res.productDetails.first;
    }
  }

  Future<void> buyPro() async {
    if (!isAvailable || proProduct == null) {
      _errorController.add('المنتج غير متوفر حالياً. تأكد من إعداده في Play Console.');
      return;
    }
    final param = PurchaseParam(productDetails: proProduct!);
    await _iap.buyNonConsumable(purchaseParam: param);
  }

  Future<void> restore() async {
    if (!isAvailable) return;
    await _iap.restorePurchases();
  }

  Future<void> _handlePurchases(List<PurchaseDetails> purchases) async {
    for (final p in purchases) {
      if (p.productID != proProductId) continue;

      if (p.status == PurchaseStatus.error) {
        _errorController.add(p.error?.message ?? 'فشلت عملية الشراء.');
      } else if (p.status == PurchaseStatus.purchased ||
          p.status == PurchaseStatus.restored) {
        await _saveProStatus(true);
      }

      if (p.pendingCompletePurchase) {
        await _iap.completePurchase(p);
      }
    }
  }

  void dispose() {
    _sub?.cancel();
    _proController.close();
    _errorController.close();
  }
}
