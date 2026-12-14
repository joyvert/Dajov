enum LayoutMode { mobile, tablet, desktop }

abstract final class AppBreakpoints {
  static const double mobileMaxWidth = 720.0;
  static const double desktopMinWidth = 1100.0;

  static const double sidebarExpandedWidth = 256.0;
  static const double sidebarCompactWidth = 80.0;

  static const double desktopPlayerBarHeight = 104.0;
  static const double mobileBottomNavHeight = 68.0;
  static const double mobileMiniPlayerHeight = 66.0;

  static LayoutMode fromWidth(double width) {
    if (width < mobileMaxWidth) {
      return LayoutMode.mobile;
    }
    if (width < desktopMinWidth) {
      return LayoutMode.tablet;
    }
    return LayoutMode.desktop;
  }
}
