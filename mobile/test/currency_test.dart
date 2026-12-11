import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:gift_flow/configs/currency_config.dart';
import 'package:gift_flow/utils/money.dart';

void main() {
  group('CurrencyConfig', () {
    test('tiền mặc định theo ngôn ngữ', () {
      expect(CurrencyConfig.forLocale(const Locale('vi', 'VN')), 'VND');
      expect(CurrencyConfig.forLocale(const Locale('ko', 'KR')), 'KRW');
      expect(CurrencyConfig.forLocale(const Locale('ja', 'JP')), 'JPY');
      expect(CurrencyConfig.forLocale(const Locale('zh', 'CN')), 'CNY');
      expect(CurrencyConfig.forLocale(const Locale('zh', 'TW')), 'TWD');
      expect(CurrencyConfig.forLocale(const Locale('en', 'US')), 'USD');
      expect(CurrencyConfig.forLocale(const Locale('de', 'DE')), 'EUR');
      expect(CurrencyConfig.forLocale(null), 'USD');
    });
    test('normalize / trần', () {
      expect(CurrencyConfig.normalize(null), 'VND');
      expect(CurrencyConfig.normalize('xyz'), 'VND');
      expect(CurrencyConfig.normalize('krw'), 'KRW');
      expect(CurrencyConfig.maxAmount('USD'), 50000);
      expect(CurrencyConfig.maxAmount('VND'), 1000000000);
    });
  });

  group('Money theo tiền tệ', () {
    setUp(() {
      Get.clearTranslations();
      Get.addTranslations({
        'vi_VN': {'unit_million': 'triệu', 'unit_thousand': 'nghìn', 'unit_billion': 'tỷ'},
        'en_US': {'unit_million': 'M', 'unit_thousand': 'K', 'unit_billion': 'B'},
      });
      Money.current = 'VND';
    });
    tearDown(() {
      Get.locale = null;
      Money.current = 'VND';
    });

    test('vi + VND giữ định dạng cũ', () {
      Get.locale = const Locale('vi', 'VN');
      expect(Money.format(2000000), '2.000.000 đ');
      expect(Money.format(2000000, currency: 'VND'), '2.000.000 đ');
      expect(Money.format(0, symbol: false), '0');
    });
    test('en: các tiền', () {
      Get.locale = const Locale('en', 'US');
      expect(Money.format(20, currency: 'USD'), r'$20');
      expect(Money.format(30000, currency: 'KRW'), '₩30,000');
      expect(Money.format(5000, currency: 'JPY'), '¥5,000');
      expect(Money.format(30000, symbol: false, currency: 'KRW'), '30,000');
    });
    test('Money.current làm mặc định', () {
      Get.locale = const Locale('en', 'US');
      Money.current = 'USD';
      expect(Money.format(15), r'$15');
    });
    test('compact theo hệ đếm của ngôn ngữ', () {
      Get.locale = const Locale('vi', 'VN');
      expect(Money.compact(2500000), '2,5 triệu');
      Get.locale = const Locale('en', 'US');
      expect(Money.compact(2500000, currency: 'USD'), '2.5 M');
      Get.locale = const Locale('ko', 'KR');
      expect(Money.compact(30000, currency: 'KRW'), '3만');
      Get.locale = const Locale('ja', 'JP');
      expect(Money.compact(250000000, currency: 'JPY'), '2.5億');
    });
  });
}
