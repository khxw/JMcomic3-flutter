import 'package:flutter_test/flutter_test.dart';
import 'package:jmcomic3/basic/entities.dart';

void main() {
  test('JM Plus profile state is parsed from the official login fields', () {
    final active = ProInfoAll.fromJson({
      'logged_in': true,
      'username': 'reader',
      'uid': 42,
      'pro_info_af': {
        'is_pro': true,
        'expire': 0,
        'expire_text': '2027-06-01 12:00:00',
      },
      'pro_info_pat': <String, dynamic>{},
    });
    expect(active.loggedIn, isTrue);
    expect(active.username, 'reader');
    expect(active.uid, 42);
    expect(active.proInfoAf.isPro, isTrue);
    expect(active.proInfoAf.expireText, '2027-06-01 12:00:00');

    final expired = ProInfoAll.fromJson({
      'logged_in': true,
      'username': 'reader',
      'uid': 42,
      'pro_info_af': {
        'is_pro': 0,
        'expire': 0,
        'expire_text': '2026-01-01 12:00:00',
      },
      'pro_info_pat': <String, dynamic>{},
    });
    expect(expired.proInfoAf.isPro, isFalse);
  });

  test('official payment response exposes plans, methods and orders', () {
    final info = JmPlusPaymentInfo.fromJson({
      'plans': [
        {
          'key': 'JM07233M',
          'name': 'JM Plus 三个月',
          'months': 3,
          'days': 90,
          'price': 23,
          'total': 69,
          'popular': 1,
          'features': ['无广告阅读', '赠送经验值'],
        },
      ],
      'pay_methods': [
        {
          'pid': 57,
          'name': '支付宝',
          'type': 'alipay',
          'min_price': 10,
          'max_price': 500,
        },
        {
          'pid': 2003,
          'name': '信用卡',
          'type': 'union',
          'min_price': 0,
          'max_price': 0,
        },
      ],
      'orders': [
        {
          'oid': 9,
          'name': 'JM Plus 三个月',
          'pid_name': '支付宝',
          'amount': '69',
          'ctime_fmt': '2026-12-31 12:00',
          'status_text': '已完成',
        },
      ],
      'uid': 42,
      'web_host': 'https://18comic.vip',
      'checkout': 'https://18comic.vip/payment/{key}/{pid}?uid={uid}&mod=app',
    });

    expect(info.plans.single.key, 'JM07233M');
    expect(info.plans.single.total, 69);
    expect(info.plans.single.popular, isTrue);
    expect(info.payMethods.first.supports(69), isTrue);
    expect(info.payMethods.last.supports(69), isTrue);
    expect(info.orders.single.statusText, '已完成');
  });

  test('checkout URL resolves the exact official template', () {
    final url = resolveJmPlusCheckoutUrl(
      'https://18comic.vip/payment/{key}/{pid}?uid={uid}&amp;mod=app',
      key: 'JM07233M',
      pid: 57,
      uid: 42,
    );
    expect(
      url,
      'https://18comic.vip/payment/JM07233M/57?uid=42&mod=app',
    );
  });

  test('checkout URL accepts the official dynamic mirror host', () {
    final url = resolveJmPlusCheckoutUrl(
      'https://jmcomic-zzz.one/payment/{key}/{pid}?uid={uid}&mod=app',
      key: 'JM07233M',
      pid: 57,
      uid: 42,
    );
    expect(
      url,
      'https://jmcomic-zzz.one/payment/JM07233M/57?uid=42&mod=app',
    );
  });

  test('checkout URL rejects incomplete or insecure templates', () {
    expect(
      () => resolveJmPlusCheckoutUrl(
        'http://18comic.vip/payment/{key}',
        key: 'JM07233M',
        pid: 57,
        uid: 42,
      ),
      throwsFormatException,
    );
    expect(
      () => resolveJmPlusCheckoutUrl(
        'https://18comic.vip/payment/{key}/{pid}',
        key: '',
        pid: 57,
        uid: 42,
      ),
      throwsFormatException,
    );
  });
}
