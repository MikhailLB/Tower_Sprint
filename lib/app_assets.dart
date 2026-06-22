/// Centralised asset paths so the rest of the app never hard-codes strings.
class AppAssets {
  AppAssets._();

  static const String _additional =
      'assets/TowerSprint_additional_assets_webp';
  static const String _gameplay = 'assets/gameplay_assets';

  // Branding / screens.
  static const String gameName = '$_additional/Game_name.webp';
  static const String icon = '$_additional/icon.webp';
  static const String verticalLoading =
      '$_additional/Vertical_Loading_Screen.webp';
  static const String horizontalLoading =
      '$_additional/Horizontal_Loading_Screen.webp';
  static const String verticalNoWifi =
      '$_additional/Vertical_Nowifi_Screen.webp';
  static const String horizontalNoWifi =
      '$_additional/Horizontal_Nowifi_Screen.webp';

  // Gameplay building blocks (tower floors).
  static const List<String> blocks = <String>[
    '$_gameplay/block_asset_01.webp',
    '$_gameplay/block_asset_02.webp',
    '$_gameplay/block_asset_03.webp',
    '$_gameplay/block_asset_04.webp',
    '$_gameplay/block_asset_05.webp',
  ];
}
