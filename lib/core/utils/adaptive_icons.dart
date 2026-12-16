import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Maps SF Symbol identifiers used in Zetrax Figma & database records
/// to CupertinoIcons and Material Icons for cross-platform rendering.
abstract final class AdaptiveIcons {
  static IconData resolve(String symbol) {
    final isApple = PlatformInfo.isIOS || PlatformInfo.isMacOS;
    switch (symbol) {
      case 'house':
        return isApple ? CupertinoIcons.house : Icons.home_outlined;
      case 'house.fill':
        return isApple ? CupertinoIcons.house_fill : Icons.home_rounded;
      case 'arrow.left.arrow.right':
        return isApple
            ? CupertinoIcons.arrow_right_arrow_left
            : Icons.swap_horiz_rounded;
      case 'timer':
        return isApple ? CupertinoIcons.timer : Icons.pie_chart_outline_rounded;
      case 'timer.fill':
        return isApple ? CupertinoIcons.timer_fill : Icons.pie_chart_rounded;
      case 'wallet.pass':
        return isApple
            ? CupertinoIcons.creditcard
            : Icons.account_balance_wallet_outlined;
      case 'wallet.pass.fill':
        return isApple
            ? CupertinoIcons.creditcard_fill
            : Icons.account_balance_wallet_rounded;
      case 'fork.knife':
      case 'eyedropper.full':
        return isApple ? CupertinoIcons.cart : Icons.restaurant_rounded;
      case 'cart':
      case 'bag':
        return isApple ? CupertinoIcons.cart : Icons.shopping_cart_outlined;
      case 'car.fill':
      case 'arrow.trianglehead.turn.up.right.diamond':
        return isApple ? CupertinoIcons.car_detailed : Icons.directions_car_outlined;
      case 'film':
      case 'music.note':
        return isApple ? CupertinoIcons.music_note_2 : Icons.movie_outlined;
      case 'bolt.fill':
      case 'doc.text':
        return isApple ? CupertinoIcons.bolt : Icons.receipt_long_outlined;
      case 'heart.fill':
        return isApple ? CupertinoIcons.heart : Icons.favorite_border_rounded;
      case 'book.fill':
        return isApple ? CupertinoIcons.book : Icons.school_outlined;
      case 'banknote':
      case 'banknote.fill':
        return isApple
            ? CupertinoIcons.money_dollar_circle
            : Icons.payments_outlined;
      case 'briefcase':
      case 'folder':
        return isApple ? CupertinoIcons.folder : Icons.work_outline_rounded;
      case 'gift':
      case 'gift.fill':
        return isApple ? CupertinoIcons.gift : Icons.card_giftcard_rounded;
      case 'plus.circle.fill':
        return isApple
            ? CupertinoIcons.add_circled_solid
            : Icons.add_circle_rounded;
      case 'building.columns':
        return isApple
            ? CupertinoIcons.building_2_fill
            : Icons.account_balance_rounded;
      case 'iphone':
        return isApple
            ? CupertinoIcons.device_phone_portrait
            : Icons.smartphone_rounded;
      case 'creditcard':
        return isApple ? CupertinoIcons.creditcard : Icons.credit_card_rounded;
      case 'shield.fill':
        return isApple ? CupertinoIcons.shield_fill : Icons.savings_outlined;
      case 'laptopcomputer':
        return isApple
            ? CupertinoIcons.desktopcomputer
            : Icons.laptop_mac_rounded;
      case 'calendar':
        return isApple ? CupertinoIcons.calendar : Icons.calendar_today_rounded;
      case 'eye':
        return isApple ? CupertinoIcons.eye : Icons.visibility_outlined;
      case 'eye.slash':
        return isApple ? CupertinoIcons.eye_slash : Icons.visibility_off_outlined;
      case 'arrow.down':
        return isApple ? CupertinoIcons.arrow_down : Icons.south_rounded;
      case 'arrow.up':
        return isApple ? CupertinoIcons.arrow_up : Icons.north_rounded;
      case 'slider.horizontal.3':
        return isApple ? CupertinoIcons.slider_horizontal_3 : Icons.tune_rounded;
      case 'trash':
        return isApple ? CupertinoIcons.trash : Icons.delete_outline_rounded;
      case 'pencil':
        return isApple ? CupertinoIcons.pencil : Icons.edit_outlined;
      case 'doc.on.doc':
        return isApple ? CupertinoIcons.doc_on_doc : Icons.copy_rounded;
      case 'bell.fill':
        return isApple ? CupertinoIcons.bell_fill : Icons.notifications_rounded;
      case 'ellipsis':
        return isApple ? CupertinoIcons.ellipsis : Icons.more_horiz_rounded;
      default:
        return isApple ? CupertinoIcons.circle_grid_hex : Icons.category_outlined;
    }
  }
}

extension on Type {
  // ignore: unused_element
}

/// Small helper to avoid missing Material icon constant names across Flutter versions
abstract final class MenuBookOutlinedHelper {
  static const IconData icon = Icons.school_outlined;
}
